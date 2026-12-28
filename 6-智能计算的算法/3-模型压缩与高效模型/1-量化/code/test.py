"""验证 6.3.1 量化配套代码与正文及幻灯片逐字一致性：python3 test.py"""
import glob
import math
import os
import random
import re
import sys

sys.dont_write_bytecode = True
os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import quant_sim as qs

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 非对称仿射量化对偏态激活的步长收益与精确对零，以及截断误差与舍入误差的 U 型权衡
relu_acts = [0.0] + [0.03 * i for i in range(1, 201)]  # [0.0, 6.0] 单侧偏态分布
hat_sym, s_sym, _ = qs.linear_quant_dequant(relu_acts, bits=4, symmetric=True)
hat_asym, s_asym, z_asym = qs.linear_quant_dequant(relu_acts, bits=4, symmetric=False)
mse_sym = qs.mse_1d(relu_acts, hat_sym)
mse_asym = qs.mse_1d(relu_acts, hat_asym)

# 1000 个正常样本加 1 个极端离群点：验证适度截断优于极值全包络，过度截断又恶化误差
heavy_tail = [math.sin(i * 0.37) * 0.9 for i in range(1000)] + [8.5]
mse_full = qs.mse_1d(heavy_tail, qs.linear_quant_dequant(heavy_tail, bits=4, clip_ratio=1.0)[0])
mse_opt = qs.mse_1d(heavy_tail, qs.linear_quant_dequant(heavy_tail, bits=4, clip_ratio=0.16)[0])
mse_tight = qs.mse_1d(heavy_tail, qs.linear_quant_dequant(heavy_tail, bits=4, clip_ratio=0.04)[0])
report(
    "linear_affine_and_clipping",
    abs(hat_asym[0]) == 0.0 and mse_sym > 3.5 * mse_asym and mse_opt < mse_full * 0.55 and mse_opt < mse_tight * 0.5,
    f"asym_gain={mse_sym / mse_asym:.2f}x u_curve=({mse_full:.4f} -> {mse_opt:.4f} -> {mse_tight:.4f})",
)

# 2. 逐张量、逐输出通道与逐分组（group_size=16）4 比特量化的重构误差阶梯下降
W_multi = []
for r in range(8):
    row_scale = 0.2 + 0.6 * r
    row = []
    for c in range(64):
        blk_scale = 3.2 if (c // 16 == r % 4) else 0.45
        row.append(math.cos(r * 1.7 + c * 0.53) * row_scale * blk_scale)
    W_multi.append(row)
mse_tensor = qs.mse_2d(W_multi, qs.quantize_matrix_granularity(W_multi, bits=4, group_size=0))
mse_channel = qs.mse_2d(W_multi, qs.quantize_matrix_granularity(W_multi, bits=4, group_size=-1))
mse_group16 = qs.mse_2d(W_multi, qs.quantize_matrix_granularity(W_multi, bits=4, group_size=16))
report(
    "granularity_hierarchy_mse",
    mse_tensor > 2.5 * mse_channel and mse_channel > 3.0 * mse_group16,
    f"tensor={mse_tensor:.5f} channel={mse_channel:.5f} group16={mse_group16:.5f}",
)

# 3. 量化感知训练伪量化节点、直通估计器 STE 窗口截断与 LSQ 步长梯度寻优验证
xh_in, gx_in, gs_in = qs.fake_quant_ste_lsq(x=0.62, s=0.25, qmin=-7, qmax=7, grad_out=1.5)
xh_sat, gx_sat, gs_sat = qs.fake_quant_ste_lsq(x=3.0, s=0.25, qmin=-7, qmax=7, grad_out=1.5)
expected_gs_in = 1.5 * (qs.half_up_round(0.62 / 0.25) - 0.62 / 0.25)

# 用 LSQ 步长梯度在含离群尾部的样本集上迭代优化步长 s，验证重构误差显著下降
s_learn = 1.20  # 初始过大步长（受离群极值拖累）
lsq_samples = [math.sin(i * 0.29) * 0.9 for i in range(400)] + [8.4]
init_lsq_mse = sum((qs.fake_quant_ste_lsq(v, s_learn, -7, 7, 0.0)[0] - v) ** 2 for v in lsq_samples) / len(lsq_samples)
for _ in range(40):
    g_sum = 0.0
    for v in lsq_samples:
        vh, _, _ = qs.fake_quant_ste_lsq(v, s_learn, -7, 7, 0.0)
        _, _, gs = qs.fake_quant_ste_lsq(v, s_learn, -7, 7, vh - v)
        g_sum += gs
    s_learn -= 0.08 * (g_sum / len(lsq_samples))
final_lsq_mse = sum((qs.fake_quant_ste_lsq(v, s_learn, -7, 7, 0.0)[0] - v) ** 2 for v in lsq_samples) / len(lsq_samples)
report(
    "qat_ste_and_lsq_grad",
    gx_in == 1.5 and gx_sat == 0.0 and abs(gs_in - expected_gs_in) < 1e-12 and final_lsq_mse < init_lsq_mse * 0.6,
    f"gx_in={gx_in} gx_sat={gx_sat} lsq_mse=({init_lsq_mse:.4f}->{final_lsq_mse:.4f}, s={s_learn:.3f})",
)

# 4. 含 100x 单通道激活离群值矩阵乘法下：朴素静态 W8A8 崩塌 vs SmoothQuant vs 哈达玛正交旋转
rng = random.Random(42)
M_tok, N_out, K_hid = 16, 16, 256
X_act = []
for i in range(M_tok):
    row = [rng.gauss(0.0, 0.8) for _ in range(K_hid)]
    row[3] = 110.0 if i == 0 else rng.gauss(0.0, 12.0)  # 固定通道涌现百倍激活尖峰
    row[27] = rng.gauss(0.0, 18.0)
    X_act.append(row)
W_lin = [[rng.gauss(0.0, 0.25) for _ in range(K_hid)] for _ in range(N_out)]

Y_ref = qs.matmul_nt(X_act, W_lin)
X_sm, W_sm, _ = qs.smoothquant_transform(X_act, W_lin, alpha=0.5)
X_hd, W_hd = qs.hadamard_rotate_pair(X_act, W_lin, seed=7)

# 验证量化前两种恒等变换的精确代数不变性
inv_err_sm = math.sqrt(qs.mse_2d(Y_ref, qs.matmul_nt(X_sm, W_sm)))
inv_err_hd = math.sqrt(qs.mse_2d(Y_ref, qs.matmul_nt(X_hd, W_hd)))

# 对比静态 W8A8 与更激进的 W4A4 下三种路线的输出重构均方误差
mse_w8_naive = qs.mse_2d(Y_ref, qs.quant_matmul_sim(X_act, W_lin, bits=8))
mse_w8_smooth = qs.mse_2d(Y_ref, qs.quant_matmul_sim(X_sm, W_sm, bits=8))
mse_w8_had = qs.mse_2d(Y_ref, qs.quant_matmul_sim(X_hd, W_hd, bits=8))

mse_w4_naive = qs.mse_2d(Y_ref, qs.quant_matmul_sim(X_act, W_lin, bits=4))
mse_w4_smooth = qs.mse_2d(Y_ref, qs.quant_matmul_sim(X_sm, W_sm, bits=4))
mse_w4_had = qs.mse_2d(Y_ref, qs.quant_matmul_sim(X_hd, W_hd, bits=4))
report(
    "outlier_smoothquant_hadamard",
    inv_err_sm < 1e-11
    and inv_err_hd < 1e-11
    and mse_w8_naive > 30.0 * mse_w8_smooth
    and mse_w8_naive > 50.0 * mse_w8_had
    and mse_w4_had < mse_w4_smooth,
    f"W8A8_gain(SQ={mse_w8_naive / mse_w8_smooth:.1f}x, Had={mse_w8_naive / mse_w8_had:.1f}x) "
    f"W4A4_Had_vs_SQ={mse_w4_smooth / mse_w4_had:.2f}x",
)

# 5. GPTQ 海森逆逐列误差补偿对比直接最近邻取整（RTN）的层输出重构误差
K_g = 16
X_cal = []
for m in range(64):
    z1 = math.sin(m * 0.31) * 1.8
    z2 = math.cos(m * 0.47) * 1.5
    row = [
        z1 * math.cos(k * 0.4) + z2 * math.sin(k * 0.3) + 0.12 * math.sin(m * 1.1 + k * 0.9)
        for k in range(K_g)
    ]
    X_cal.append(row)
U_hinv = qs.build_hessian_inv_upper(X_cal, damp_ratio=0.005)

W_target = [
    [0.7 * math.sin(r * 1.3 + k * 0.65) + 0.3 * math.cos(r * 0.5 - k * 0.8) for k in range(K_g)]
    for r in range(8)
]
W_rtn = [qs.linear_quant_dequant(row, bits=3, symmetric=True)[0] for row in W_target]
W_gptq = [qs.gptq_compensate_row(row, U_hinv, bits=3) for row in W_target]
Y_cal_ref = qs.matmul_nt(X_cal, W_target)
loss_rtn = qs.mse_2d(Y_cal_ref, qs.matmul_nt(X_cal, W_rtn))
loss_gptq = qs.mse_2d(Y_cal_ref, qs.matmul_nt(X_cal, W_gptq))
report(
    "gptq_hessian_compensation",
    loss_rtn > 2.5 * loss_gptq,
    f"rtn_loss={loss_rtn:.5f} gptq_loss={loss_gptq:.5f} gain={loss_rtn / loss_gptq:.2f}x",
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
