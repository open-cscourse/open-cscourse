"""验证 7.4.4 访存受限核函数与常用算子配套代码与正文一致性。"""
import glob
import math
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import mem_kernels as mk

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. Brent 定理线程粗化开销与跨线程块加线程束洗牌归约核验
m_naive = mk.brent_reduction_metrics(1024, coarsen_factor=1)
m_coarse = mk.brent_reduction_metrics(1024, coarsen_factor=10)
sample_vec = [((i * 13 + 7) % 29 - 14) * 0.25 for i in range(1000)]
got_sum = mk.multi_block_coarsened_sum(sample_vec, block_threads=64, coarsen_c=4)
ref_sum = sum(sample_vec)
report(
    "brent_coarsened_reduction",
    m_naive["thread_step_slots"] == 10240
    and m_coarse["thread_step_slots"] < 2000
    and abs(got_sum - ref_sum) < 1e-10,
    f"naive_slots={m_naive['thread_step_slots']} coarse_slots={m_coarse['thread_step_slots']} err={abs(got_sum - ref_sum):.2e}",
)

# 2. 持久化网格跨步循环在非整除大数组（固定 8 * 2 * 32 = 512 线程处理 3333 元素）上的精确覆盖
N_pers = 3333
x_p = [i * 0.5 for i in range(N_pers)]
y_p = [(N_pers - i) * 0.125 for i in range(N_pers)]
out_p = [-1.0] * N_pers
mk.persistent_grid_stride_axpby(2.0, x_p, -1.5, y_p, out_p, num_sms=8, blocks_per_sm=2, block_threads=32)
err_pers = max(abs(out_p[i] - (2.0 * x_p[i] - 1.5 * y_p[i])) for i in range(N_pers))
report("persistent_grid_stride", err_pers == 0.0, f"max_err={err_pers:.2e}")

# 3. Welford 单遍在线方差与并行三元组合并在 1e9 大偏移数据上消除灾难性相消
shifted = [1e9 + (i - 50) * 0.1 for i in range(101)]
true_mean = 1e9
true_var = sum(((i - 50) * 0.1) ** 2 for i in range(101)) / 101
_, bad_var = mk.naive_oneshot_variance(shifted)
c_all, w_mean, w_var = mk.welford_online_stats(shifted)
# 同时测试左右两半并行 Welford 三元组合并
c1, m1, v1 = mk.welford_online_stats(shifted[:40])
c2, m2, v2 = mk.welford_online_stats(shifted[40:])
cm, mm, m2_merged = mk.merge_welford_states(c1, m1, v1 * c1, c2, m2, v2 * c2)
merged_var = m2_merged / cm
report(
    "welford_online_and_merge",
    abs(bad_var - true_var) > 8.0
    and abs(w_var - true_var) < 1e-5
    and abs(merged_var - true_var) < 1e-5,
    f"naive_err={abs(bad_var - true_var):.2f} welford_err={abs(w_var - true_var):.2e} merge_err={abs(merged_var - true_var):.2e}",
)

# 4. 残差融合 RMSNorm 与融合 SwiGLU 门控激活精度验证
x_r = [0.4, -1.2, 0.8, 2.0, -0.5, 1.5, -0.3, 0.9]
res_r = [0.1, 0.5, -0.2, -0.4, 0.3, -0.5, 0.7, -0.1]
wt_r = [1.1, 0.9, 1.0, 1.2, 0.8, 1.05, 0.95, 1.0]
norm_out, hid_out = mk.fused_residual_rmsnorm(x_r, res_r, wt_r, eps=1e-6)
ref_hid = [a + b for a, b in zip(x_r, res_r)]
ref_rms = math.sqrt(sum(h * h for h in ref_hid) / len(ref_hid) + 1e-6)
ref_norm = [h / ref_rms * w for h, w in zip(ref_hid, wt_r)]
swiglu_out = mk.fused_swiglu_row(x_r, res_r)
ref_swiglu = [(g / (1.0 + math.exp(-g))) * u for g, u in zip(x_r, res_r)]
err_rms = max(abs(a - b) for a, b in zip(norm_out, ref_norm))
err_swi = max(abs(a - b) for a, b in zip(swiglu_out, ref_swiglu))
report("fused_rmsnorm_and_swiglu", err_rms < 1e-15 and err_swi < 1e-15, f"rms_err={err_rms:.2e}")

# 5. 分块流式在线交叉熵在不实例化完整词表对数几率向量下的损失与隐状态梯度精确等价验证
V, D_h, CHUNK = 257, 16, 32
h_vec = [((d * 7 + 3) % 11 - 5) * 0.15 for d in range(D_h)]
W_vocab = [[((v * 13 + d * 5) % 17 - 8) * 0.08 for d in range(D_h)] for v in range(V)]
target = 173
loss_stream, grad_stream = mk.streaming_chunked_cross_entropy(h_vec, W_vocab, target, chunk_size=CHUNK)
# 参考全量实例化计算
full_logits = [sum(W_vocab[v][d] * h_vec[d] for d in range(D_h)) for v in range(V)]
m_ref = max(full_logits)
exps_ref = [math.exp(z - m_ref) for z in full_logits]
denom_ref = sum(exps_ref)
probs_ref = [e / denom_ref for e in exps_ref]
loss_ref = m_ref + math.log(denom_ref) - full_logits[target]
grad_ref = [
    sum((probs_ref[v] - (1.0 if v == target else 0.0)) * W_vocab[v][d] for v in range(V))
    for d in range(D_h)
]
err_loss = abs(loss_stream - loss_ref)
err_grad = max(abs(a - b) for a, b in zip(grad_stream, grad_ref))
report(
    "streaming_cross_entropy",
    err_loss < 1e-13 and err_grad < 1e-13,
    f"loss_err={err_loss:.2e} grad_err={err_grad:.2e}",
)

# 6. W4A16 字节位打包与 IEEE-754 半精度魔数 0x6400 无分支即时反量化内积核验
K_len, G_size = 32, 8
q_raw = [(k * 5 + 3) % 16 for k in range(K_len)]
scales = [0.125 * (g + 1) for g in range(K_len // G_size)]
acts = [((k * 3 + 1) % 9 - 4) * 0.25 for k in range(K_len)]
packed = mk.pack_uint4_pairs(q_raw)
dot_fused = mk.fused_w4a16_matvec_row(packed, scales, G_size, acts, zero_point=8)
dot_ref = sum(((q_raw[k] - 8) * scales[k // G_size]) * acts[k] for k in range(K_len))
magic_exact = all(mk.fast_fp16_magic_dequant(q, 8) == float(q - 8) for q in range(16))
report(
    "w4a16_pack_and_magic_dequant",
    len(packed) == K_len // 2 and magic_exact and abs(dot_fused - dot_ref) < 1e-12,
    f"packed_bytes={len(packed)} dot_err={abs(dot_fused - dot_ref):.2e}",
)

# 7. 正文和幻灯片中的多行 Python 代码必须逐字出现在 code/*.py 中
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
