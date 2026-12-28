"""验证 6.1.6 生成模型与隐式模型配套代码与正文一致性：python3 test.py"""
import glob
import math
import os
import random
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import gen_implicit as gi

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. VAE 重参数化梯度无偏性核验（对偶对称高斯噪声消除一阶采样偏差，核对解析梯度 2(mu-c) 与 2*sigma）
rng = random.Random(42)
half_eps = [rng.gauss(0.0, 1.0) for _ in range(2000)]
antithetic_eps = half_eps + [-e for e in half_eps]
mu, sigma, target_c = 1.4, 0.7, -0.6
kl, g_mu, g_sig = gi.vae_reparam_grad_estimate(mu, sigma, target_c, antithetic_eps)
exact_g_mu = 2.0 * (mu - target_c)
exact_g_sig = 2.0 * sigma
report(
    "vae_reparameterization_grad",
    kl > 0.0 and abs(g_mu - exact_g_mu) < 1e-12 and abs(g_sig - exact_g_sig) < 2e-2,
    f"kl={kl:.4f} err_mu={abs(g_mu - exact_g_mu):.2e} err_sig={abs(g_sig - exact_g_sig):.2e}",
)

# 2. GAN 判别器饱和梯度消失对比 WGAN 1-Lipschitz 恒定梯度信号
near = gi.critic_gradient_comparison(separation=0.3, sigma=0.25)
far = gi.critic_gradient_comparison(separation=3.0, sigma=0.25)
report(
    "gan_saturation_vs_wasserstein",
    near["js_grad_norm"] > 0.5 and far["js_grad_norm"] < 1e-20 and far["wgan_grad_norm"] == 1.0,
    f"near_js={near['js_grad_norm']:.3f} far_js={far['js_grad_norm']:.2e} wgan={far['wgan_grad_norm']:.1f}",
)

# 3. 扩散模型前向任意步闭式加噪与逐步马尔可夫加噪的均值方差守恒等价核验
betas = [0.02 + 0.015 * i for i in range(10)]
ab = gi.make_alpha_bars(betas)
x0_scalar = [2.5]
n_mc = 4000
closed_samples = [
    gi.diffusion_forward_closed_form(x0_scalar, [rng.gauss(0.0, 1.0)], ab[-1])[0]
    for _ in range(n_mc)
]
step_samples = [
    gi.diffusion_forward_stepwise(x0_scalar, betas, [[rng.gauss(0.0, 1.0)] for _ in betas])[0]
    for _ in range(n_mc)
]
theo_mean = math.sqrt(ab[-1]) * x0_scalar[0]
theo_var = 1.0 - ab[-1]
c_mean = sum(closed_samples) / n_mc
s_mean = sum(step_samples) / n_mc
c_var = sum((v - c_mean) ** 2 for v in closed_samples) / n_mc
s_var = sum((v - s_mean) ** 2 for v in step_samples) / n_mc
report(
    "diffusion_closed_form_stats",
    abs(c_mean - theo_mean) < 0.03 and abs(s_mean - theo_mean) < 0.03
    and abs(c_var - theo_var) < 0.03 and abs(s_var - theo_var) < 0.03,
    f"theo=({theo_mean:.3f},{theo_var:.3f}) closed=({c_mean:.3f},{c_var:.3f}) step=({s_mean:.3f},{s_var:.3f})",
)

# 4. 确定性 DDIM 反向去噪精确还原干净信号与无分类器引导（CFG）方向外推校验
x0_vec = [1.2, -0.8, 0.5]
true_eps = [-0.4, 0.9, -1.1]
xt_vec = gi.diffusion_forward_closed_form(x0_vec, true_eps, ab[6])
for idx in range(6, 0, -1):
    xt_vec = gi.ddim_cfg_reverse_step(xt_vec, true_eps, true_eps, ab[idx], ab[idx - 1], guidance_w=1.0)
x0_rec = gi.ddim_cfg_reverse_step(xt_vec, true_eps, true_eps, ab[0], 1.0, guidance_w=1.0)
rec_err = max(abs(a - b) for a, b in zip(x0_rec, x0_vec))
cfg_step = gi.ddim_cfg_reverse_step([0.0], [0.2], [0.6], 0.5, 1.0, guidance_w=3.0)
report(
    "ddim_reverse_and_cfg",
    rec_err < 1e-12 and cfg_step[0] < -0.9,
    f"rec_err={rec_err:.2e} cfg_x0={cfg_step[0]:.3f}",
)

# 5. 直线流匹配（Rectified Flow）欧拉积分将标准高斯传输至对称双峰混合高斯分布（±2.0）
z0_batch = [rng.gauss(0.0, 1.0) for _ in range(1200)]
x1_gen = gi.rectified_flow_euler_sample(z0_batch, gi.bimodal_exact_velocity, num_steps=25)
pos_ratio = sum(1 for v in x1_gen if v > 0.0) / len(x1_gen)
abs_mean = sum(abs(v) for v in x1_gen) / len(x1_gen)
report(
    "rectified_flow_bimodal_transport",
    0.45 < pos_ratio < 0.55 and abs(abs_mean - 2.0) < 0.08,
    f"pos_ratio={pos_ratio:.3f} mean_|x|={abs_mean:.3f}",
)

# 6. 隐式均衡层 DEQ 隐函数定理 O(1) 显存一步求导与显式展开 80 层反向传播梯度精确等价核验
W_mat = [
    [0.35, -0.20, 0.15],
    [0.10, 0.30, -0.25],
    [-0.18, 0.12, 0.28],
]
x_in = [0.6, -0.4, 0.25]
y_tgt = [0.2, 0.3, -0.5]
z_ift, gW_ift, gx_ift = gi.deq_fixed_point_and_ift_grad(W_mat, x_in, y_tgt, max_iter=80, tol=1e-13)
z_bptt, gW_bptt, gx_bptt = gi.unrolled_bptt_grad(W_mat, x_in, y_tgt, num_layers=80)
err_z = max(abs(a - b) for a, b in zip(z_ift, z_bptt))
err_gW = max(abs(gW_ift[i][j] - gW_bptt[i][j]) for i in range(3) for j in range(3))
err_gx = max(abs(a - b) for a, b in zip(gx_ift, gx_bptt))
report(
    "deq_ift_vs_unrolled_bptt",
    err_z < 1e-12 and err_gW < 1e-11 and err_gx < 1e-11,
    f"err_z={err_z:.2e} err_gW={err_gW:.2e} err_gx={err_gx:.2e}",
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
