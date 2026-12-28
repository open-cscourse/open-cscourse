"""验证 6.3.6 高效视频、三维与生成模型配套代码与正文一致性：python3 test.py"""
import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import spatiotemporal_gen as sg

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 零参数时间移位模块 TSM：离线双向融合过去未来 vs 在线单向严格防未来信息泄露
frames = [
    [1.0, 10.0, 100.0, 1000.0],
    [2.0, 20.0, 200.0, 2000.0],
    [3.0, 30.0, 300.0, 3000.0],
]
bi_shifted = sg.temporal_shift_module(frames, fold_div=4, bidirectional=True)
uni_shifted = sg.temporal_shift_module(frames, fold_div=4, bidirectional=False)
# 离线模式下第 1 帧同时拿到第 0 帧通道 0 (1.0) 与第 2 帧通道 1 (30.0)
bi_ok = bi_shifted[1] == [1.0, 30.0, 200.0, 2000.0]
# 在线因果模式下改动未来第 2 帧绝不影响第 1 帧输出
frames_future_changed = [frames[0], frames[1], [99.0, 999.0, 9999.0, 99999.0]]
uni_changed = sg.temporal_shift_module(frames_future_changed, fold_div=4, bidirectional=False)
mix_w = [[1.0, 1.0, 1.0, 1.0]]
mixed_t1 = sg.framewise_channel_mix(bi_shifted, mix_w)[1][0]
report(
    "tsm_shift_and_causality",
    bi_ok and uni_shifted[1] == uni_changed[1] and abs(mixed_t1 - 2231.0) < 1e-12,
    f"bi_t1={bi_shifted[1]} causal_t1={uni_shifted[1]} mixed={mixed_t1}",
)

# 2. 局部图像编辑稀疏增量更新 SIGE：线性卷积零误差数值等价且跳过静态背景分块
N = 64
orig_x = [((i * 7 + 3) % 13 - 6) * 0.25 for i in range(N)]
edited_x = list(orig_x)
# 仅编辑下标 21..22 的局部小区域
edited_x[21] += 1.5
edited_x[22] -= 0.75
kernel = [0.25, -0.5, 0.75]
cached_out = sg.conv1d_stencil3(orig_x, kernel)
full_ref = sg.conv1d_stencil3(edited_x, kernel)
inc_out, active_blks, saved_ratio = sg.sige_sparse_conv1d_update(
    orig_x, edited_x, kernel, cached_out, block_size=4
)
max_err = max(abs(a - b) for a, b in zip(inc_out, full_ref))
report(
    "sige_incremental_equivalence",
    max_err < 1e-12 and active_blks == 1 and saved_ratio > 0.90,
    f"max_err={max_err:.2e} active_blocks={active_blks}/16 saved={saved_ratio:.2%}",
)

# 3. 视觉多尺度下一尺度自回归 VAR：串行解码步数对比传统光栅逐词元解码
scales = (1, 2, 3, 4, 6, 8, 10, 13, 16)
var_stat = sg.var_multiscale_schedule(scales)
report(
    "var_multiscale_steps",
    var_stat["var_steps"] == 9 and var_stat["raster_steps"] == 256 and var_stat["step_reduction"] > 28.0,
    f"var_steps={var_stat['var_steps']} raster={var_stat['raster_steps']} speedup={var_stat['step_reduction']}x",
)

# 4. 三维因果 VAE (1 + 4k 帧, 4x8x8 压缩) 与时空分解注意力的词元对缩减核算
# 65 帧 512x512 视频，patch_hw=2：潜帧数 1 + 64/4 = 17，空间潜词元 (512/16)^2 = 1024
v_stat = sg.video_vae_attention_budget(65, 512, 512, vae_t=4, vae_hw=8, patch_hw=2)
report(
    "causal_3d_vae_and_factorized_attn",
    v_stat["lat_tokens"] == 17408
    and v_stat["token_compression"] > 240.0
    and v_stat["vae_attn_reduction"] > 59000.0
    and v_stat["factorized_saving"] > 16.5,
    f"lat_tokens={v_stat['lat_tokens']} vae_attn_red={v_stat['vae_attn_reduction']}x factor_save={v_stat['factorized_saving']}x",
)

# 5. 邻近去噪步特征复用缓存：首尾剧变区刷新、中段平缓区复用且相对误差可控
mod_seq = []
cur = [1.0, -0.8, 0.5, 1.2]
for s in range(20):
    # 前 3 步与末 3 步变化较大 (0.12)，中间 14 步平缓变化 (0.025)
    rate = 0.12 if (s < 4 or s >= 17) else 0.025
    cur = [v * (1.0 - rate) for v in cur]
    mod_seq.append(list(cur))
deep_fn = lambda vec, mod: [0.05 * u + 0.1 * m for u, m in zip(vec, mod)]
x0 = [0.2, -0.1, 0.4, 0.3]
x_full, exec_full, _, _ = sg.adaptive_step_cache_denoise(x0, mod_seq, deep_fn, rel_thresh=0.0)
x_cache, exec_c, skip_c, sp_c = sg.adaptive_step_cache_denoise(x0, mod_seq, deep_fn, rel_thresh=0.06)
rel_err = sum(abs(a - b) for a, b in zip(x_full, x_cache)) / sum(abs(a) for a in x_full)
report(
    "adaptive_timestep_feature_cache",
    exec_full == 20 and skip_c >= 8 and sp_c >= 1.6 and rel_err < 0.035,
    f"executed={exec_c}/20 skipped={skip_c} speedup={sp_c}x rel_err={rel_err:.4f}",
)

# 6. 正文和幻灯片中的多行 Python 代码必须逐字出现在 code/*.py 中
srcs = [open(f, encoding="utf-8").read() for f in glob.glob("*.py")]
srcs += [re.sub(r"(\S)[ \t]+#.*$", r"\1", s, flags=re.M) for s in srcs]
for md in ("../content.md", "../slides.md"):
    if not os.path.exists(md):
        continue
    for blk in re.findall(r"```python\n(.*?)\n```", open(md, encoding="utf-8").read(), re.S):
        if "\n" in blk and not any(blk in s for s in srcs):
            report("verbatim_" + os.path.basename(md), False, blk.split("\n")[0])
print("代码一致性检查完成")
sys.exit(0 if ok else 1)
