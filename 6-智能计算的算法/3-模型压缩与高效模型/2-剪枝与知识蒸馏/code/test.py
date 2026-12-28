"""验证 6.3.2 剪枝与知识蒸馏配套代码与正文一致性：python3 test.py"""
import glob
import math
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import prune_distill as pd

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 硬件原生 2:4 半结构化幅值剪枝：每 4 个连续元素恰好保留幅值最大的 2 个，整体稀疏度 50%
W_demo = [
    [0.10, -0.85, 0.40, -0.25, 0.90, 0.05, -0.60, 0.30],
    [-0.50, 0.15, -0.75, 0.20, -0.10, 0.95, 0.45, -0.80],
]
W_24 = pd.prune_2to4_semistructured(W_demo)
group_counts_ok = all(
    sum(1 for v in row[g : g + 4] if v != 0.0) == 2
    for row in W_24
    for g in range(0, len(row), 4)
)
top2_preserved = (
    W_24[0][:4] == [0.0, -0.85, 0.40, 0.0]
    and W_24[0][4:] == [0.90, 0.0, -0.60, 0.0]
    and W_24[1][:4] == [-0.50, 0.0, -0.75, 0.0]
    and W_24[1][4:] == [0.0, 0.95, 0.0, -0.80]
)
report("semistructured_2to4_prune", group_counts_ok and top2_preserved, "sparsity=50% per-4-group=2")

# 2. 整输入通道结构化剪枝：物理收缩为稠密小矩阵，与原尺寸置零掩码矩阵乘法结果严格等价
X_in = [[1.2, -0.5, 3.0, 0.8], [-0.4, 2.0, -1.5, 1.1], [0.7, 0.3, 2.2, -0.9]]
W_ch = [
    [0.05, 0.80, -0.90, 0.10],
    [-0.04, -0.70, 0.65, 0.08],
    [0.02, 0.55, 0.85, -0.05],
]
W_dense, X_dense, kept_cols = pd.prune_structured_in_channels(W_ch, X_in, keep_k=2)
Y_dense = pd.linear_forward(X_dense, W_dense)
W_masked = [[W_ch[i][j] if j in kept_cols else 0.0 for j in range(4)] for i in range(3)]
Y_masked = pd.linear_forward(X_in, W_masked)
err_struct = max(abs(u - v) for r0, r1 in zip(Y_dense, Y_masked) for u, v in zip(r0, r1))
report(
    "structured_channel_contraction",
    kept_cols == [1, 2] and len(W_dense[0]) == 2 and err_struct < 1e-12,
    f"kept={kept_cols} dense_shape=3x{len(W_dense[0])} err={err_struct:.2e}",
)

# 3. 含激活离群通道时，Wanda 权重乘激活范数准则免微调重构误差显著低于纯权重幅值准则
# 第 3 列为典型大模型高幅值激活离群通道（幅值 ~40），其对应权重虽小（0.18）但对输出起决定作用
calib_X = [
    [1.0, -0.8, 0.9, 42.0],
    [-1.1, 0.9, -0.7, -38.0],
    [0.8, 1.2, -1.0, 40.0],
    [-0.9, -1.0, 1.1, -41.0],
]
W_llm = [
    [0.45, -0.50, 0.35, 0.18],
    [-0.40, 0.55, -0.48, -0.16],
]
comp = pd.wanda_vs_magnitude_prune(W_llm, calib_X, keep_per_row=2)
mse_mag = comp["magnitude"]["mse"]
mse_wanda = comp["wanda"]["mse"]
report(
    "wanda_vs_magnitude_outlier",
    mse_wanda < mse_mag * 0.02,
    f"mse_mag={mse_mag:.3f} mse_wanda={mse_wanda:.3f} ratio={mse_mag / mse_wanda:.1f}x",
)

# 4. 弹性嵌套前馈子网抽取：按重要性选出前 target_dim 个中间神经元，结果与全量保留对应神经元一致
W_up = [[0.5, -0.2, 0.3], [0.1, 0.1, -0.1], [-0.6, 0.8, 0.4], [0.05, -0.02, 0.01]]
W_down = [[0.7, 0.02, -0.9, 0.01], [-0.4, 0.03, 0.6, -0.02]]
scores = [2.4, 0.15, 3.8, 0.05]
sub_up, sub_down, kept_n = pd.extract_nested_ffn_submodel(W_up, W_down, scores, target_dim=2)
x_vec = [[1.0, -0.5, 2.0]]
h_sub = [[max(0.0, v) for v in row] for row in pd.linear_forward(x_vec, sub_up)]
y_sub = pd.linear_forward(h_sub, sub_down)
# 参考计算：仅保留第 2 号与第 0 号神经元
h_ref = [[max(0.0, v) if k in (2, 0) else 0.0 for k, v in enumerate(pd.linear_forward(x_vec, W_up)[0])]]
y_ref = pd.linear_forward(h_ref, W_down)
err_sub = max(abs(u - v) for u, v in zip(y_sub[0], y_ref[0]))
report(
    "elastic_nested_ffn_slice",
    kept_n == [2, 0] and len(sub_up) == 2 and len(sub_down[0]) == 2 and err_sub < 1e-12,
    f"kept={kept_n} err={err_sub:.2e}",
)

# 5. 知识蒸馏温度系数与 T^2 梯度补偿：核验解析梯度与有限差分一致，且高温下未缩放梯度精确按 1/T^2 衰减
z_s = [1.5, -0.3, -1.2, 0.0]
z_t = [2.4, 0.6, -1.8, -1.2]
_, raw_g10, scaled_g10 = pd.kd_kl_loss_and_grad(z_s, z_t, temp=10.0)
_, raw_g20, scaled_g20 = pd.kd_kl_loss_and_grad(z_s, z_t, temp=20.0)
# 中心有限差分校验 T=10 时的解析梯度
eps = 1e-6
fd_err = 0.0
for c in range(len(z_s)):
    zp = z_s[:c] + [z_s[c] + eps] + z_s[c + 1 :]
    zm = z_s[:c] + [z_s[c] - eps] + z_s[c + 1 :]
    lp, _, _ = pd.kd_kl_loss_and_grad(zp, z_t, temp=10.0)
    lm, _, _ = pd.kd_kl_loss_and_grad(zm, z_t, temp=10.0)
    fd_err = max(fd_err, abs((lp - lm) / (2 * eps) - raw_g10[c]))
norm_raw10 = math.sqrt(sum(g * g for g in raw_g10))
norm_raw20 = math.sqrt(sum(g * g for g in raw_g20))
norm_scaled10 = math.sqrt(sum(g * g for g in scaled_g10))
norm_scaled20 = math.sqrt(sum(g * g for g in scaled_g20))
raw_ratio = norm_raw20 / norm_raw10        # 理论极限 (10/20)^2 = 0.25
scaled_ratio = norm_scaled20 / norm_scaled10  # 乘 T^2 补偿后理论极限 = 1.00
report(
    "kd_temperature_t2_scaling",
    fd_err < 1e-8 and abs(raw_ratio - 0.25) < 0.01 and abs(scaled_ratio - 1.0) < 0.04,
    f"fd_err={fd_err:.2e} raw_20_vs_10={raw_ratio:.4f} scaled_20_vs_10={scaled_ratio:.4f}",
)

# 6. 双峰教师分布下前向 KL（均值寻求）与反向 KL（模式寻求）行为对比
p_bimodal = [0.48, 0.02, 0.02, 0.48]
q_broad = [0.26, 0.24, 0.24, 0.26]    # 铺满中间低概率谷区
q_mode = [0.96, 0.02, 0.01, 0.01]     # 锁定左侧高置信单峰
fkl_broad = pd.discrete_kl_divergence(p_bimodal, q_broad, mode="forward")
fkl_mode = pd.discrete_kl_divergence(p_bimodal, q_mode, mode="forward")
rkl_broad = pd.discrete_kl_divergence(p_bimodal, q_broad, mode="reverse")
rkl_mode = pd.discrete_kl_divergence(p_bimodal, q_mode, mode="reverse")
report(
    "forward_vs_reverse_kl",
    fkl_broad < fkl_mode and rkl_mode < rkl_broad,
    f"FKL(broad={fkl_broad:.2f}<mode={fkl_mode:.2f}) RKL(mode={rkl_mode:.2f}<broad={rkl_broad:.2f})",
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
