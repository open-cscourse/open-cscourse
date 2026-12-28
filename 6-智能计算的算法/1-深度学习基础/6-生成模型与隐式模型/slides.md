# 生成模型与隐式模型

## 本节逻辑脉络与核心问题

<!-- 大纲 潜变量模型与生成对抗博弈 -->

![](fig/roadmap.svg){width=74%}

高维密度建模受困于配分函数积分难解，深层显式计算图又受制于线性激活显存。本节依次剖析潜变量与对抗博弈、去噪扩散与直线流匹配、可控生成谱系以及深度均衡隐式求导。

## 四大深度生成建模范式的概率机制版图

![](fig/gen_taxonomy.svg){width=74%}

自回归模型与变分自编码器分别借链式分解和证据下界显式优化对数似然；生成对抗网络与扩散流匹配模型绕开配分函数积分，分别通过双网络零和博弈与多步向量场传输变换先验噪声。

## 变分重参数化梯度估计与对抗判别饱和对比

::: {.并排 left=50%}
```python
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
```

```python
def critic_gradient_comparison(separation, sigma=0.25):
    """对比真伪高斯分布间距为 separation 时饱和判别器梯度与 1-Lipschitz 评论家梯度。"""
    x_fake = separation
    logit = (separation * separation - 2.0 * separation * x_fake) / (2.0 * sigma * sigma)
    d_star = 1.0 / (1.0 + math.exp(-logit)) if logit >= -500.0 else 0.0
    # 极小极大生成器目标 ln(1 - D*(x)) 在伪造分布中心 x = separation 处的梯度模长
    js_grad_norm = abs(d_star * separation / (sigma * sigma))
    wgan_grad_norm = 1.0
    return {"d_star": d_star, "js_grad_norm": js_grad_norm, "wgan_grad_norm": wgan_grad_norm}
```
:::

重参数化 $z = \mu + \sigma \epsilon$ 将随机性剥离为外生输入以实现低方差回传；真伪流形分离时 JS 判别梯度衰减至零，而 1-利普希茨评论家始终保持单位梯度。

## 生成对抗博弈回路与瓦瑟斯坦距离梯度惩罚

![](fig/gan_mechanics.svg){width=74%}

经典极小极大博弈在最优判别器下等价于最小化 Jensen-Shannon 散度，易因低维流形无交集出现判别器饱和与模式坍塌；WGAN-GP 利用推土机距离对偶形式与梯度范数惩罚提供全局平滑梯度。

## 去噪扩散闭式加噪、直线流匹配与潜空间引导

<!-- 大纲 扩散模型、流匹配与可控生成 -->

![](fig/diffusion_flow.svg){width=74%}

前向马尔可夫链可一步闭式采样加噪态 $x_t$，并由网络预测噪声 $\epsilon_\theta(x_t, t)$ 近似对数密度分数场；流匹配沿直线插值直接回归恒定速度 $x_1 - z_0$，配合潜空间压缩与无分类器引导实现高效可控生成。

## 任意步前向闭式加噪与确定性无分类器引导去噪

::: {.并排 left=50%}
```python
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
```

```python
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
```
:::

高斯可加性允许在训练时随机抽取时刻 $t$ 一步合成 $x_t$；采样阶段结合无分类器引导外推条件语义方向，并用确定性 DDIM 公式大幅缩减去噪步数。

## 直线流匹配常微分方程向量场与少步欧拉采样

::: {.并排 left=50%}
```python
def bimodal_exact_velocity(xt, t, mode_mu=2.0, data_sigma=0.2):
    """一维对称双峰混合高斯目标分布在直线流匹配路径下的解析最优边缘速度场。"""
    vt = (1.0 - t) ** 2 + (t * data_sigma) ** 2
    cov = t * (data_sigma ** 2) - (1.0 - t)
    logit = max(-500.0, min(500.0, (2.0 * t * mode_mu * xt) / vt))
    w_pos = 1.0 / (1.0 + math.exp(-logit))
    v_pos = mode_mu + (cov / vt) * (xt - t * mode_mu)
    v_neg = -mode_mu + (cov / vt) * (xt + t * mode_mu)
    return w_pos * v_pos + (1.0 - w_pos) * v_neg
```

```python
def rectified_flow_euler_sample(z0_list, velocity_fn, num_steps):
    """沿常微分方程 dx_t / dt = v(x_t, t) 用欧拉法将先验噪声传输至目标数据分布。"""
    dt = 1.0 / num_steps
    xs = list(z0_list)
    for step in range(num_steps):
        t = step * dt
        xs = [x + dt * velocity_fn(x, t) for x in xs]
    return xs
```
:::

流匹配在噪声 $z_0$ 与样本 $x_1$ 间建立直线路径 $x_t = (1-t)z_0 + t x_1$，大幅减小轨迹曲率与欧拉积分截断误差，与自回归及离散扩散共同支撑现代多模态生成。

## 显式多层展开缓存与隐式深度均衡层显存对照

<!-- 大纲 隐式均衡层与可微凸优化 -->

![](fig/deq_implicit.svg){width=75%}

传统显式展开 $L$ 层网络必须常驻全部中间激活以供链式法则逐层回传；深度均衡层在前向调用黑盒求根器寻找不动点 $z^\star = f_\theta(z^\star, x)$ 而不存轨迹，将激活显存降至常数级 $O(1)$。

## 基于隐函数定理的不动点常数显存反向求导

```python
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
```

对平衡方程施加隐函数定理后，反向传播仅需在唯一暂存点 $z^\star$ 处解一次线性系统 $(I - J_f^\top) u^\star = \nabla_{z^\star}\mathcal{L}$；同一求导法则同样支持对凸二次规划 KKT 最优性条件端到端求导。
