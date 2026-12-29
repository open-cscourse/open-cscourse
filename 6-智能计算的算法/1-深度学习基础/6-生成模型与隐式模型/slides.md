# 生成模型与隐式模型

## 高维配分函数瓶颈与深度生成谱系

<!-- 大纲 潜变量变分推断与对抗博弈 -->

![](fig/gen_taxonomy.svg){width=64%}

判别模型仅需做有限类别的指数归一化求和，而生成模型直接定义高维玻尔兹曼密度时会遭遇数百万维配分函数积分 $Z_\theta = \int \exp(-E_\theta(x))\,\mathrm{d}x$ 的指数级难解性。显式密度分支通过链式分解、可逆双射或变分下界计算似然，隐式与向量场分支则直接学习从高斯先验到数据流形的采样传输映射。

## 变分自编码器证据下界与重参数化穿透

![](fig/vae_elbo_reparam.svg){width=64%}

摊销编码器 $q_\phi(z \mid x)$ 利用 KL 散度非负性构造证据下界 $\mathcal{L}_{\text{ELBO}} = \mathbb{E}_{q_\phi}[\ln p_\theta(x \mid z)] - D_{\text{KL}}(q_\phi(z \mid x) \parallel p(z))$，兼顾高重构精度与标准正态潜空间规整性。重参数化变换 $z = \mu_\phi(x) + \sigma_\phi(x) \odot \epsilon$ 将随机抽样剥离为外生噪声输入，使梯度沿确定性仿射路径低方差无偏回传。

## 重参数化梯度估计实现与无偏性核验

::: {.并排 left=55%}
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

对角高斯后验与标准正态先验之间的散度拥有精确解析闭式解

$$D_{\text{KL}} = \frac{1}{2}\sum_{j=1}^d \left(\mu_j^2 + \sigma_j^2 - 1 - \ln \sigma_j^2\right)$$

外生噪声 $\epsilon \sim \mathcal{N}(0, 1)$ 仅作为常数因子参与前向合成，对 $(\mu, \sigma)$ 的采样梯度收敛于解析偏导 $2(\mu - c)$ 与 $2\sigma$。
:::

## 生成对抗博弈、流形分离饱和与梯度惩罚

![](fig/gan_mechanics.svg){width=64%}

生成器与判别器的极小极大博弈在最优判别器 $D^\star = p_{\text{data}} / (p_{\text{data}} + p_g)$ 下等价于最小化 JS 散度，但高维空间内真伪低维流形分离会使判别器落入零斜率饱和区并诱发模式坍塌。瓦瑟斯坦评论家利用推土机距离对偶形式与梯度范数惩罚 $(\|\nabla_{\hat{x}} f_\phi(\hat{x})\|_2 - 1)^2$，在流形分离区持续输出平滑牵引梯度。

## 饱和判别器梯度消失与利普希茨评论家对比

::: {.并排 left=55%}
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

设一维真伪窄高斯分布标准差为 $0.25$，当中心间距从 $0.3$ 拉大至 $3.0$ 时，经典博弈下 $D^\star(x_{\text{fake}})$ 下溢至 $10^{-31}$ 量级，生成器梯度从 $1.57$ 衰减至 $10^{-30}$ 以下。

施加 1-利普希茨约束的瓦瑟斯坦评论家则不受分布间距影响，始终维持模长为 $1.0$ 的稳定更新信号。
:::

## 去噪扩散马尔可夫链与对数密度分数匹配

<!-- 大纲 扩散模型、流匹配与可控生成 -->

![](fig/ddpm_markov.svg){width=64%}

依托独立高斯变量可加性，前向马尔可夫加噪链在任意时刻 $t$ 均可一步闭式采样 $x_t = \sqrt{\bar{\alpha}_t} x_0 + \sqrt{1 - \bar{\alpha}_t} \epsilon$。时间条件网络预测所加白噪声的均方误差目标在缩放系数 $-\sqrt{1 - \bar{\alpha}_t}$ 下等价于估计数据对数密度分数场 $\nabla_{x_t} \ln q(x_t)$，因 $\nabla_x \ln Z_\theta = 0$ 自然消除了配分函数依赖。

## 无分类器引导与确定性跳步去噪实现

::: {.并排 left=55%}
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

无分类器引导在同一网络中联合训练有条件与空条件分支，采样阶段按尺度 $w > 1$ 外推语义方向

$$\hat{\epsilon}_\theta = \epsilon_\theta(x_t, \varnothing) + w\big(\epsilon_\theta(x_t, c) - \epsilon_\theta(x_t, \varnothing)\big)$$

配合确定性非马尔可夫 DDIM 跳步更新，仅需 20 至 50 步即可完成高质量条件采样与图像潜空间反演。
:::

## 连续时间直线流匹配与潜空间条件引导

![](fig/flow_matching.svg){width=64%}

流匹配与修正流直接在噪声 $z_0$ 与样本 $x_1$ 间架设直线插值 $x_t = (1 - t) z_0 + t x_1$ 并回归恒定速度向量 $x_1 - z_0$，显著降低了常微分方程离散欧拉积分的轨迹曲率与截断误差。结合 8 倍空间下采样的潜空间感知压缩架构，自注意力单步计算开销可降低 4096 倍并支撑多模态高清合成。

## 隐式神经表示坐标网络与能量平衡态动力学

<!-- 大纲 隐式表示、均衡不动点与可微优化 -->

![](fig/inr_ebm_dynamics.svg){width=64%}

隐式神经表示利用配傅里叶位置编码的多层感知机将连续空间坐标 $(x, y, z)$ 直接映射为密度、辐射或有向距离场，以不足 2 MiB 的网络权重替代 16 GiB 的稠密三维体素网格。能量模型则借助对比散度与沿 $-\nabla_x E_\theta(x)$ 游走的朗之万动力学压低真样本势能并抬高伪样本势能，隐式塑造低能平衡流形。

## 显式多层激活缓存与深度均衡层常数显存求导

![](fig/deq_implicit.svg){width=64%}

传统显式展开 $L$ 层网络必须常驻全部中间激活张量以供链式法则逐层回传，激活显存随深度按 $O(L)$ 线性增长。深度均衡层在前向脱离自动微分调用拟牛顿求根器寻找不动点 $z^\star = f_\theta(z^\star, x)$，反向仅依托隐函数定理在唯一暂存点 $z^\star$ 处解一次线性系统，将激活显存降至常数级 $O(1)$。

## 深度均衡不动点求根与隐函数一步线性求导

::: {.并排 left=55%}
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

对平衡方程 $z^\star = f_\theta(z^\star, x)$ 施加隐函数定理后，反向传播归结为利用单步向量与雅可比乘积求解伴随向量

$$\left(I - J_{f, z^\star}^\top\right) u^\star = \nabla_{z^\star} \mathcal{L}$$

所得梯度与显式展开 80 层的逐层反向传播在 $10^{-12}$ 精度内一致；同一隐函数求导机制同样适用于对凸二次规划 KKT 最优性条件端到端求导。
:::
