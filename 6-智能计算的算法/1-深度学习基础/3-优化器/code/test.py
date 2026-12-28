"""验证 6.1.3 优化器配套代码与正文及幻灯片一致性：python3 test.py"""
import glob
import math
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import optimizers as opt

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 高条件数狭长二次峡谷（kappa=100）上朴素 SGD、Momentum、Nesterov 与 Adam 160 步收敛对比
_, _, loss_sgd = opt.optimize_quadratic_canyon("sgd", steps=160, lr=0.018)
_, _, loss_mom = opt.optimize_quadratic_canyon("momentum", steps=160, lr=0.012, beta1=0.82)
_, _, loss_nag = opt.optimize_quadratic_canyon("nesterov", steps=160, lr=0.012, beta1=0.82)
_, _, loss_adam = opt.optimize_quadratic_canyon("adam", steps=160, lr=0.30)
report(
    "quadratic_canyon_convergence",
    loss_sgd > 0.1 and loss_mom < 1e-8 and loss_nag < loss_mom and loss_adam < 1e-5,
    f"sgd={loss_sgd:.3e} mom={loss_mom:.3e} nag={loss_nag:.3e} adam={loss_adam:.3e}",
)

# 2. 耦合 L2 正则与解耦权重衰减 AdamW 在不同历史梯度幅值通道上的有效衰减率对比
# 设当前步纯损失梯度为 0，仅观察权重 w=2.0 在小二阶矩通道（v=1e-4）与大二阶矩通道（v=100.0）的纯衰减量
w0, lr_t, wd_t = 2.0, 0.01, 0.1
w_l2_small, _, _ = opt.adam_vs_adamw_step(w0, 0.0, 0.0, 1e-4, 100, lr_t, wd_t, decoupled=False)
w_l2_large, _, _ = opt.adam_vs_adamw_step(w0, 0.0, 0.0, 100.0, 100, lr_t, wd_t, decoupled=False)
w_aw_small, _, _ = opt.adam_vs_adamw_step(w0, 0.0, 0.0, 1e-4, 100, lr_t, wd_t, decoupled=True)
w_aw_large, _, _ = opt.adam_vs_adamw_step(w0, 0.0, 0.0, 100.0, 100, lr_t, wd_t, decoupled=True)
decay_l2_small = w0 - w_l2_small
decay_l2_large = w0 - w_l2_large
decay_aw_small = w0 - w_aw_small
decay_aw_large = w0 - w_aw_large
report(
    "decoupled_adamw_uniform_decay",
    abs(decay_aw_small - decay_aw_large) < 1e-12
    and abs(decay_aw_large - lr_t * wd_t * w0) < 1e-12
    and decay_l2_small > 50.0 * decay_l2_large,
    f"adamw=({decay_aw_small:.5f},{decay_aw_large:.5f}) l2=({decay_l2_small:.5f},{decay_l2_large:.6f})",
)

# 3. 牛顿—舒尔茨五次无求逆多项式迭代将奇异值跨两个数量级的病态矩阵白化至近似正交
# 用正交旋转 U, V 构造奇异值为 [10.0, 2.5, 0.5, 0.1] 的 4x4 矩阵 G = U @ diag(s) @ V^T
c_ang, s_ang = 0.8, 0.6
U = [
    [c_ang, -s_ang, 0.0, 0.0],
    [s_ang, c_ang, 0.0, 0.0],
    [0.0, 0.0, c_ang, s_ang],
    [0.0, 0.0, -s_ang, c_ang],
]
S_diag = [[10.0, 0.0, 0.0, 0.0], [0.0, 2.5, 0.0, 0.0], [0.0, 0.0, 0.5, 0.0], [0.0, 0.0, 0.0, 0.1]]
G_ill = opt.mat_mul(opt.mat_mul(U, S_diag), U)  # U^T != U，故 G_ill 为非对称旋转病态矩阵
Q_ns = opt.newton_schulz_orthogonalize(G_ill, steps=5)
QtQ = opt.mat_mul(opt.mat_transpose(Q_ns), Q_ns)
diag_vals = [math.sqrt(QtQ[i][i]) for i in range(4)]
off_diag_max = max(abs(QtQ[i][j]) for i in range(4) for j in range(4) if i != j)
report(
    "newton_schulz_spectral_whitening",
    all(0.65 < d < 1.25 for d in diag_vals) and off_diag_max < 0.05,
    f"col_norms={[round(d, 3) for d in diag_vals]} max_off_diag={off_diag_max:.4f}",
)

# 4. 非方阵（6x3 高瘦矩阵）牛顿—舒尔茨迭代保持列正交性（Q^T Q 逼近 3x3 单位阵）
G_tall = [
    [3.0, 0.2, -0.5],
    [0.5, 1.8, 0.3],
    [-1.0, 0.4, 0.2],
    [2.0, -0.6, 0.4],
    [0.1, 0.9, -0.3],
    [1.5, 0.3, 0.5],
]
Q_tall = opt.newton_schulz_orthogonalize(G_tall, steps=5)
gram_tall = opt.mat_mul(opt.mat_transpose(Q_tall), Q_tall)
tall_diag_ok = all(0.68 < math.sqrt(gram_tall[i][i]) < 1.20 for i in range(3))
tall_off_ok = max(abs(gram_tall[i][j]) for i in range(3) for j in range(3) if i != j) < 0.08
report("newton_schulz_tall_matrix", len(Q_tall) == 6 and len(Q_tall[0]) == 3 and tall_diag_ok and tall_off_ok)

# 5. 线性预热加余弦退火调度边界与中点单调核验
lr_half_warm = opt.warmup_cosine_lr(50, 1000, lr_max=1e-3, lr_min=1e-4, warmup_steps=100)
lr_peak = opt.warmup_cosine_lr(100, 1000, lr_max=1e-3, lr_min=1e-4, warmup_steps=100)
lr_mid = opt.warmup_cosine_lr(550, 1000, lr_max=1e-3, lr_min=1e-4, warmup_steps=100)
lr_end = opt.warmup_cosine_lr(1000, 1000, lr_max=1e-3, lr_min=1e-4, warmup_steps=100)
report(
    "warmup_cosine_schedule",
    abs(lr_half_warm - 5e-4) < 1e-12
    and abs(lr_peak - 1e-3) < 1e-12
    and abs(lr_mid - 5.5e-4) < 1e-12
    and abs(lr_end - 1e-4) < 1e-12,
    f"half_warm={lr_half_warm:.2e} peak={lr_peak:.2e} mid={lr_mid:.2e} end={lr_end:.2e}",
)

# 6. 最大更新参数化 muP 宽度放大 16 倍的学习率缩放与 7B 模型 AdamW 显存账本核算
lrs_mup, mem_1gpu = opt.mup_layer_lrs_and_memory(1.6e-3, base_width=256, target_width=4096, num_params=7_000_000_000, zero_shards=1)
_, mem_8gpu_zero = opt.mup_layer_lrs_and_memory(1.6e-3, base_width=256, target_width=4096, num_params=7_000_000_000, zero_shards=8)
report(
    "mup_scaling_and_adamw_memory",
    abs(lrs_mup["embed"] - 1.6e-3) < 1e-12
    and abs(lrs_mup["hidden"] - 1.0e-4) < 1e-12
    and mem_1gpu == 112_000_000_000
    and mem_8gpu_zero == 38_500_000_000,
    f"hidden_lr={lrs_mup['hidden']:.1e} 1gpu={mem_1gpu / 1e9:.1f}GB 8gpu_sharded={mem_8gpu_zero / 1e9:.1f}GB",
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
