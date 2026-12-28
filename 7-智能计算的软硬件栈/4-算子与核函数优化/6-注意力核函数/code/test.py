"""验证 7.4.6 注意力核函数配套代码与正文一致性 python3 test.py"""
import glob
import math
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import attention_kernels as ak

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


def make_mat(rows, cols, seed_a, seed_b):
    return [
        [((r * seed_a + c * seed_b) % 19 - 9) * 0.15 for c in range(cols)]
        for r in range(rows)
    ]


# 1. 非整除边界（Nq=77, Nkv=93, d=32, Br=16, Bc=24）无掩码 FlashAttention 精度与显存访存对比
Q1 = make_mat(77, 32, 7, 3)
K1 = make_mat(93, 32, 5, 11)
V1 = make_mat(93, 32, 13, 2)
O_ref1, st_ref1 = ak.standard_attention_with_io(Q1, K1, V1, causal=False)
O_fa1, st_fa1 = ak.flash_attention_tiled(Q1, K1, V1, br=16, bc=24, causal=False)
err1 = max(abs(O_ref1[i][j] - O_fa1[i][j]) for i in range(77) for j in range(32))

# 同时核验长序列比例下（N=256, d=16, Br=64, Bc=64）片外显存读写元素显著下降
Q_long = make_mat(256, 16, 3, 7)
_, st_std_long = ak.standard_attention_with_io(Q_long, Q_long, Q_long, causal=False)
_, st_fa_long = ak.flash_attention_tiled(Q_long, Q_long, Q_long, br=64, bc=64, causal=False)
io_ratio = st_std_long["hbm_elems"] / st_fa_long["hbm_elems"]
report(
    "flash_attention_noncausal_io",
    err1 < 1e-12 and io_ratio > 6.0,
    f"max_err={err1:.2e} io_saving={io_ratio:.2f}x",
)

# 2. 因果掩码注意力（N=128, d=32, Br=16, Bc=16，共 8x8=64 个分块，严格上三角整块跳过 28 块）
N2, D2 = 128, 32
Q2 = make_mat(N2, D2, 11, 5)
K2 = make_mat(N2, D2, 3, 17)
V2 = make_mat(N2, D2, 7, 9)
O_ref2, st_ref2 = ak.standard_attention_with_io(Q2, K2, V2, causal=True)
O_fa2, st_fa2 = ak.flash_attention_tiled(Q2, K2, V2, br=16, bc=16, causal=True)
err2 = max(abs(O_ref2[i][j] - O_fa2[i][j]) for i in range(N2) for j in range(D2))
report(
    "flash_attention_causal_skip",
    err2 < 1e-12 and st_fa2["skipped_tiles"] == 28 and st_fa2["hbm_elems"] < st_ref2["hbm_elems"],
    f"max_err={err2:.2e} skipped={st_fa2['skipped_tiles']}/64",
)

# 3. 单查询长上下文解码 Flash-Decoding 沿键值序列维切分（Nkv=350, splits=7, bc=16）合并等价性
q_dec = make_mat(1, 32, 9, 4)
K_dec = make_mat(350, 32, 6, 13)
V_dec = make_mat(350, 32, 15, 7)
O_dec_ref, _ = ak.standard_attention_with_io(q_dec, K_dec, V_dec, causal=False)
o_dec_split = ak.flash_decoding_split_kv(q_dec[0], K_dec, V_dec, num_splits=7, bc=16)
err_dec = max(abs(O_dec_ref[0][p] - o_dec_split[p]) for p in range(32))
report("flash_decoding_split_kv", err_dec < 1e-12, f"max_err={err_dec:.2e}")

# 4. 分组查询注意力 GQA 头组打包算术强度核算（Hq=32, Hkv=4 -> G=8, Bc=128, d=128）
gqa_info = ak.gqa_packed_arithmetic_intensity(32, 4, bc=128, d=128, elem_bytes=2)
ai_gain = gqa_info["packed_ai"] / gqa_info["unpacked_ai"]
report(
    "gqa_head_group_packing",
    gqa_info["group_size"] == 8 and ai_gain > 7.5,
    f"unpacked={gqa_info['unpacked_ai']} packed={gqa_info['packed_ai']} gain={ai_gain:.2f}x",
)

# 5. 变长序列与因果掩码的按工作量降序动态调度负载均衡
sched = ak.schedule_causal_work_tiles([64, 256, 128, 512], br=64, bc=64, num_sms=6)
report(
    "causal_varlen_load_balance",
    sched["dynamic_max"] < sched["naive_max"] and sched["dynamic_max"] <= math.ceil(sched["ideal_avg"]) + 1,
    f"naive_max={sched['naive_max']} dynamic_max={sched['dynamic_max']} ideal={sched['ideal_avg']:.1f}",
)

# 6. 跨归约边界延迟 RMSNorm 线性融合与有限域概率指纹等价校验
x_f = [((i * 7) % 13 - 6) * 0.25 for i in range(48)]
W_f = make_mat(48, 16, 5, 9)
rms = math.sqrt(sum(v * v for v in x_f) / 48 + 1e-6)
x_norm = [v / rms for v in x_f]
y_two_pass = [sum(x_norm[k] * W_f[k][j] for k in range(48)) for j in range(16)]
y_fused = ak.fused_rmsnorm_linear_tiled(x_f, W_f, tile_k=16, eps=1e-6)
err_fuse = max(abs(a - b) for a, b in zip(y_two_pass, y_fused))

x_mod = [(i * 31 + 17) % 65521 for i in range(48)]
W_mod = [[(k * 13 + j * 29 + 5) % 65521 for j in range(16)] for k in range(48)]
fp_res = ak.verify_fusion_fingerprint_mod_p(x_mod, W_mod, inv_rms_int=12345, tile_k=16, prime=65521)
report(
    "superopt_fusion_and_fingerprint",
    err_fuse < 1e-12 and fp_res["valid_match"] and (not fp_res["buggy_match"]),
    f"fuse_err={err_fuse:.2e} valid_fp={fp_res['valid_match']} buggy_fp={fp_res['buggy_match']}",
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
