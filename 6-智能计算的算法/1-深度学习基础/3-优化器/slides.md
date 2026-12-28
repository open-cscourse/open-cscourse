# 优化器

## 本节逻辑脉络与核心问题

<!-- 大纲 动量与自适应优化器 -->

![](fig/roadmap.svg){width=74%}

反向传播仅给出局部梯度方向，高维损失面还面临悬殊曲率与采样噪声。本节依次剖析动量与自适应更新、矩阵空间谱白化预条件以及临界批大小与跨规模超参数迁移。

## 病态曲率峡谷中的动量阻尼与自适应轨迹

![](fig/canyon_trajectories.svg){width=74%}

海森条件数 $\kappa = \lambda_{\max} / \lambda_{\min} \gg 1$ 迫使朴素 SGD 压低步长并在陡壁间弹跳；动量法靠指数滑动平均抵消横向震荡，Adam 则以二阶矩均方根逐轴重缩放抹平曲率差异。

## 狭长二次峡谷上的一阶优化器迭代实现

```python
    for t in range(1, steps + 1):
        px = x - lr * beta1 * mx if method == "nesterov" else x
        py = y - lr * beta1 * my if method == "nesterov" else y
        gx, gy = px, 100.0 * py
        if method == "sgd":
            x, y = x - lr * gx, y - lr * gy
        elif method in ("momentum", "nesterov"):
            mx, my = beta1 * mx + gx, beta1 * my + gy
            x, y = x - lr * mx, y - lr * my
        elif method == "adam":
            mx, my = beta1 * mx + (1.0 - beta1) * gx, beta1 * my + (1.0 - beta1) * gy
            vx, vy = beta2 * vx + (1.0 - beta2) * gx * gx, beta2 * vy + (1.0 - beta2) * gy * gy
            cb1, cb2 = 1.0 - beta1 ** t, 1.0 - beta2 ** t
            x -= lr * (mx / cb1) / (math.sqrt(vx / cb2) + eps)
            y -= lr * (my / cb1) / (math.sqrt(vy / cb2) + eps)
```

在条件数 $\kappa = 100$ 的峡谷迭代 $160$ 步，朴素 SGD 残余损失仍为 $0.15$，而动量法与经 $(1 - \beta^t)$ 偏置校正的 Adam 均深入谷底。

## 解耦权重衰减 AdamW 与单参数 16 字节显存账本

![](fig/adamw_memory.svg){width=74%}

耦合 $L_2$ 正则会被分母 $\sqrt{\hat{v}_t}$ 稀释导致大梯度参数衰减失灵，AdamW 将比例衰减独立剥离；混合精度下维护单精度主权重与 $m, v$ 状态使每参数占 $16$ 字节（$7\text{B}$ 模型占 $112\text{ GB}$）。

## 耦合正则与解耦权重衰减的单步更新对比

```python
def adam_vs_adamw_step(w, grad, m, v, step, lr, wd, decoupled=True,
                       beta1=0.9, beta2=0.999, eps=1e-8):
    """对比耦合 L2 正则（decoupled=False）与解耦权重衰减 AdamW（decoupled=True）单步更新。"""
    g_eff = grad if decoupled else (grad + wd * w)
    m_new = beta1 * m + (1.0 - beta1) * g_eff
    v_new = beta2 * v + (1.0 - beta2) * g_eff * g_eff
    m_hat = m_new / (1.0 - beta1 ** step)
    v_hat = v_new / (1.0 - beta2 ** step)
    w_decay = (w - lr * wd * w) if decoupled else w
    w_new = w_decay - lr * m_hat / (math.sqrt(v_hat) + eps)
    return w_new, m_new, v_new
```

当 `decoupled=True` 时，仅纯数据损失梯度流入 $m, v$，权重衰减项 `- lr * wd * w` 绕开自适应分母直接施加，令所有参数通道享有均匀相对衰减率。

## 从对角缩放到矩阵谱白化预条件的几何演进

<!-- 大纲 预条件与矩阵优化器 -->

![](fig/matrix_precond.svg){width=74%}

逐元素对角缩放无法解开跨行列旋转耦合；Shampoo 以左右克罗内克因子双侧预条件，Muon 则在谱范数约束下把二维动量矩阵正交化为 $U V^\top$，压平全体奇异值并免存二阶矩。

## 牛顿—舒尔茨无求逆五次多项式正交化

```python
def newton_schulz_orthogonalize(G, steps=5, coeffs=(3.4445, -4.7750, 2.0315), eps=1e-7):
    """利用五次牛顿—舒尔茨无求逆多项式迭代将二维动量矩阵逼近正交白化矩阵。"""
    a, b, c = coeffs
    tall = len(G) > len(G[0])
    X = mat_transpose(G) if tall else [row[:] for row in G]
    norm = math.sqrt(sum(v * v for row in X for v in row)) + eps
    X = [[v / norm for v in row] for row in X]
    for _ in range(steps):
        A = mat_mul(X, mat_transpose(X))
        A2 = mat_mul(A, A)
        B = [[b * A[i][j] + c * A2[i][j] for j in range(len(A))] for i in range(len(A))]
        BX = mat_mul(B, X)
        X = [[a * X[i][j] + BX[i][j] for j in range(len(X[0]))] for i in range(len(X))]
    return mat_transpose(X) if tall else X
```

先按弗罗贝尼乌斯范数将奇异值缩入 $(0, 1]$，再执行 $5$ 步纯半精度矩阵乘多项式迭代即可把分化奇异值统一推至 $1$ 附近，词嵌入层与一维参数仍交由 AdamW 协同更新。

## 临界批大小边界、预热退火与跨宽度超参数迁移

<!-- 大纲 批大小与超参数缩放 -->

![](fig/batch_lr_mup.svg){width=74%}

越过临界批大小 $B_{\text{crit}}$ 后梯度噪声已耗尽，继续扩批只空耗算力；预热期保护初期高方差二阶矩，最大更新参数化 $\mu\text{P}$ 按层角色缩放学习率实现窄模型向大模型零样本迁移。

## 预热余弦退火调度与最大更新参数化实现

::: {.并排 left=50%}
```python
def warmup_cosine_lr(step, total_steps, lr_max, lr_min, warmup_steps):
    """计算线性预热衔接余弦退火在第 step 步（从 1 开始计数）的当前学习率。"""
    if step <= warmup_steps:
        return lr_max * (step / max(1, warmup_steps))
    if step >= total_steps:
        return lr_min
    progress = (step - warmup_steps) / max(1, total_steps - warmup_steps)
    cosine = 0.5 * (1.0 + math.cos(math.pi * progress))
    return lr_min + (lr_max - lr_min) * cosine
```

```python
def mup_layer_lrs_and_memory(base_lr, base_width, target_width, num_params, zero_shards=1):
    """按最大更新参数化缩放各层学习率，并核算混合精度 AdamW 单卡静态显存字节数。"""
    width_ratio = base_width / target_width
    lrs = {
        "embed": base_lr,
        "hidden": base_lr * width_ratio,
        "readout": base_lr * width_ratio,
    }
    param_and_grad_bytes = 4 * num_params
    optim_state_bytes = (12 * num_params) // zero_shards
    return lrs, param_and_grad_bytes + optim_state_bytes
```
:::

隐藏线性层与读出层学习率按宽度比 `base_width / target_width` 反比缩放以抵消相干内积放大，配合分布式状态分片可将 $12$ 字节优化器状态均摊至各数据并行卡。
