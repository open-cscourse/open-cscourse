"""6.1.6 生成模型与隐式模型教学示意实现（纯 Python 标准库）。"""
import math


def vae_reparam_grad_estimate(mu, sigma, target, eps_list):
    """计算高斯先验 KL 散度，并用重参数化采样估计平方重构期望对 (mu, sigma) 的梯度。"""
    kl_div = 0.5 * (mu * mu + sigma * sigma - 1.0 - math.log(sigma * sigma))
    n = len(eps_list)
    grad_mu = 0.0
    grad_sigma = 0.0
    for eps in eps_list:
        z = mu + sigma * eps
        diff = 2.0 * (z - target)
        grad_mu += diff / n
        grad_sigma += (diff * eps) / n
    return kl_div, grad_mu, grad_sigma


def critic_gradient_comparison(separation, sigma=0.25):
    """对比真伪高斯分布间距为 separation 时饱和判别器梯度与 1-Lipschitz 评论家梯度。"""
    x_fake = separation
    logit = (separation * separation - 2.0 * separation * x_fake) / (2.0 * sigma * sigma)
    d_star = 1.0 / (1.0 + math.exp(-logit)) if logit >= -500.0 else 0.0
    # 极小极大生成器目标 ln(1 - D*(x)) 在伪造分布中心 x = separation 处的梯度模长
    js_grad_norm = abs(d_star * separation / (sigma * sigma))
    wgan_grad_norm = 1.0
    return {"d_star": d_star, "js_grad_norm": js_grad_norm, "wgan_grad_norm": wgan_grad_norm}


def make_alpha_bars(betas):
    """由前向加噪方差序列 beta_1..beta_T 预计算累积信号保留系数 alpha_bar_t。"""
    alpha_bars = []
    prod = 1.0
    for b in betas:
        prod *= 1.0 - b
        alpha_bars.append(prod)
    return alpha_bars


def diffusion_forward_closed_form(x0, eps, alpha_bar_t):
    """利用高斯可加性一步闭式采样第 t 步加噪状态 x_t。"""
    signal_scale = math.sqrt(alpha_bar_t)
    noise_scale = math.sqrt(1.0 - alpha_bar_t)
    return [signal_scale * v + noise_scale * e for v, e in zip(x0, eps)]


def diffusion_forward_stepwise(x0, betas, step_noises):
    """按前向马尔可夫链逐步执行 t 次单步高斯加噪，用于核验闭式公式等价性。"""
    xt = list(x0)
    for b, eps_step in zip(betas, step_noises):
        s_keep = math.sqrt(1.0 - b)
        s_noise = math.sqrt(b)
        xt = [s_keep * v + s_noise * e for v, e in zip(xt, eps_step)]
    return xt


def ddim_cfg_reverse_step(xt, eps_uncond, eps_cond, ab_t, ab_prev, guidance_w=1.0):
    """结合无分类器引导（CFG）与确定性 DDIM 公式执行单步反向去噪更新。"""
    eps_hat = [
        eu + guidance_w * (ec - eu) for eu, ec in zip(eps_uncond, eps_cond)
    ]
    inv_sqrt_ab = 1.0 / math.sqrt(ab_t)
    noise_t = math.sqrt(1.0 - ab_t)
    x0_pred = [(x - noise_t * e) * inv_sqrt_ab for x, e in zip(xt, eps_hat)]
    sig_prev = math.sqrt(ab_prev)
    noise_prev = math.sqrt(1.0 - ab_prev)
    return [sig_prev * x0 + noise_prev * e for x0, e in zip(x0_pred, eps_hat)]


def bimodal_exact_velocity(xt, t, mode_mu=2.0, data_sigma=0.2):
    """一维对称双峰混合高斯目标分布在直线流匹配路径下的解析最优边缘速度场。"""
    vt = (1.0 - t) ** 2 + (t * data_sigma) ** 2
    cov = t * (data_sigma ** 2) - (1.0 - t)
    logit = max(-500.0, min(500.0, (2.0 * t * mode_mu * xt) / vt))
    w_pos = 1.0 / (1.0 + math.exp(-logit))
    v_pos = mode_mu + (cov / vt) * (xt - t * mode_mu)
    v_neg = -mode_mu + (cov / vt) * (xt + t * mode_mu)
    return w_pos * v_pos + (1.0 - w_pos) * v_neg


def rectified_flow_euler_sample(z0_list, velocity_fn, num_steps):
    """沿常微分方程 dx_t / dt = v(x_t, t) 用欧拉法将先验噪声传输至目标数据分布。"""
    dt = 1.0 / num_steps
    xs = list(z0_list)
    for step in range(num_steps):
        t = step * dt
        xs = [x + dt * velocity_fn(x, t) for x in xs]
    return xs


def solve_linear_system(mat, rhs):
    """用列主元高斯消元法求解小规模稠密线性方程组 mat @ u = rhs。"""
    n = len(rhs)
    aug = [list(mat[i]) + [rhs[i]] for i in range(n)]
    for col in range(n):
        piv = max(range(col, n), key=lambda r: abs(aug[r][col]))
        aug[col], aug[piv] = aug[piv], aug[col]
        inv_diag = 1.0 / aug[col][col]
        for r in range(col + 1, n):
            factor = aug[r][col] * inv_diag
            for c in range(col, n + 1):
                aug[r][c] -= factor * aug[col][c]
    u = [0.0] * n
    for r in range(n - 1, -1, -1):
        s = aug[r][n] - sum(aug[r][c] * u[c] for c in range(r + 1, n))
        u[r] = s / aug[r][r]
    return u


def deq_fixed_point_and_ift_grad(W, x, target, max_iter=80, tol=1e-12):
    """前向不存轨迹迭代求不动点 z* = tanh(W z* + x)，反向用隐函数定理一步求精确梯度。"""
    n = len(x)
    z = [0.0] * n
    for _ in range(max_iter):
        z_next = [math.tanh(sum(W[i][j] * z[j] for j in range(n)) + x[i]) for i in range(n)]
        err = max(abs(a - b) for a, b in zip(z_next, z))
        z = z_next
        if err < tol:
            break
    sech2 = [1.0 - zi * zi for zi in z]
    lhs = [[(1.0 if i == k else 0.0) - sech2[k] * W[k][i] for k in range(n)] for i in range(n)]
    u_star = solve_linear_system(lhs, [zi - ti for zi, ti in zip(z, target)])
    v = [u_star[i] * sech2[i] for i in range(n)]
    grad_W = [[v[i] * z[j] for j in range(n)] for i in range(n)]
    return z, grad_W, v


def unrolled_bptt_grad(W, x, target, num_layers=80):
    """显式展开 num_layers 层并缓存全部中间激活，按链式法则逐层反向回传梯度。"""
    n = len(x)
    history = [[0.0] * n]
    for _ in range(num_layers):
        prev = history[-1]
        cur = [math.tanh(sum(W[i][j] * prev[j] for j in range(n)) + x[i]) for i in range(n)]
        history.append(cur)
    grad_z = [zi - ti for zi, ti in zip(history[-1], target)]
    grad_W = [[0.0] * n for _ in range(n)]
    grad_x = [0.0] * n
    for l in range(num_layers, 0, -1):
        z_cur = history[l]
        z_prev = history[l - 1]
        v = [grad_z[i] * (1.0 - z_cur[i] * z_cur[i]) for i in range(n)]
        for i in range(n):
            grad_x[i] += v[i]
            for j in range(n):
                grad_W[i][j] += v[i] * z_prev[j]
        grad_z = [sum(W[k][i] * v[k] for k in range(n)) for i in range(n)]
    return history[-1], grad_W, grad_x
