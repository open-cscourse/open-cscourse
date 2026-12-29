# 优化器

## 病态曲率峡谷与动量滑动阻尼

<!-- 大纲 一阶动量与自适应演进 -->

![](fig/canyon_momentum.svg){width=64%}

海森矩阵条件数 $\kappa = \lambda_{\max} / \lambda_{\min} \gg 1$ 将普通梯度下降步长上限压制在 $\eta < 2 / \lambda_{\max}$，导致陡壁方向剧烈锯齿弹跳、平缓谷底每步仅缩减约 $2 / \kappa$。经典动量法通过指数滑动平均抵消正负交替的法向分量，并将同向切向梯度累加放大 $(1 - \beta_1)^{-1}$ 倍，把二次峡谷最优收敛步数压缩至 $O(\sqrt{\kappa})$。

## 狭长二次峡谷上的一阶优化器定量对比

::: {.并排 left=55%}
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

在条件数 $\kappa = 100$ 的峡谷 $f(x, y) = 0.5 x^2 + 50 y^2$ 上从 $(10, 1)$ 迭代 160 步，普通 SGD 取近临界步长 $0.018$ 后残余损失仍达 $0.150$。

涅斯捷罗夫前瞻梯度先沿历史惯性滑行至 $\theta_{t-1} - \eta \beta_1 m_{t-1}$ 再求导制动，与经典动量一道在 160 步内将残余损失压低至 $10^{-12}$ 以下。
:::

## 高维鞍点随机逃逸与平坦极小值泛化

![](fig/landscape_minima.svg){width=64%}

高维非凸空间中绝大多数零梯度驻点均为含负曲率主轴的鞍点，小批量随机采样噪声能持续激发负特征值方向扰动并驱动轨迹迅速滑离停滞区。适度的随机梯度噪声温度 $\eta / B$ 还会阻止参数滞留在陡窄的尖锐极小值内，引导模型沉降到对测试分布偏移稳健的宽阔平坦极小盆地。

## 二阶梯度平方统计与 Adam 零偏置校正

![](fig/adaptive_adam.svg){width=64%}

RMSProp 以窗口长度约 $(1 - \beta_2)^{-1}$ 的指数滑动平均取代 AdaGrad 的无界累加，消除非凸长周期训练后期步幅停滞的缺陷。Adam 同时维护一阶与二阶矩并显式除以 $(1 - \beta_1^t)$ 与 $(1 - \beta_2^t)$，校正零初值引发的首步 $3.16$ 倍异常步长放大，按梯度信噪比逐坐标对齐各层更新尺度。

## 解耦权重衰减 AdamW 与 16 字节显存账本

![](fig/adamw_decoupled.svg){width=64%}

将 $L_2$ 正则项混入梯度会被自适应分母 $\sqrt{\hat{v}_t}$ 除掉而使高梯度活跃权重衰减失灵，AdamW 绕开自适应分母直接施加独立比例收缩 $-\eta \lambda \theta_{t-1}$。混合精度训练为防微小步进在 7 位尾数 BF16 上对阶舍入归零，每参数须常驻 12 B 单精度主权重与矩状态，连同半精度权重和梯度共占 16 B（70 亿参数模型静态占 112 GB）。

## 耦合正则稀释与解耦权重衰减单步实现

::: {.并排 left=55%}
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

当 `decoupled=True` 时，仅纯损失梯度流入 $m, v$，在 $w = 2.0, \eta = 0.01, \lambda = 0.1$ 下高低二阶矩通道均保持恒定 $0.002$ 衰减量，而耦合正则在 $v = 100$ 通道被稀释至 $6 \times 10^{-6}$。

工程配置参数组时，仅对二维及以上线性权重矩阵启用正衰减系数，一维层归一化增益与偏置必须显式设为零衰减。
:::

## 矩阵预条件与 Muon 牛顿-舒尔茨谱白化

<!-- 大纲 矩阵预条件与谱白化 -->

![](fig/matrix_muon.svg){width=64%}

逐元素对角缩放把二维权重展平而忽略跨行列协方差耦合，Shampoo 双侧克罗内克因子预条件 $L_t^{-1/4} G_t R_t^{-1/4}$ 虽降至 $O(m^2 + n^2)$ 存储但仍需周期性矩阵求根。Muon 在矩阵谱范数约束下求解最速下降，把二维动量 $M_t = U \Sigma V^\top$ 映射为极分解正交因子 $U V^\top$，将分化奇异值统一拉平至 1 附近以提速稀有特征子空间收敛。

## 五次牛顿-舒尔茨无求逆正交化迭代

::: {.并排 left=55%}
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

先按弗罗贝尼乌斯范数将全体奇异值缩入 $(0, 1]$，再执行 5 步纯 BF16 矩阵乘多项式递推，额外算力不足前反向总量的 1% 且省去每参数 4 B 的二阶矩 $v$。

参数按几何结构分工，Muon 专用于隐藏层稠密二维线性权重，词嵌入表、末端分类头与一维归一化参数仍交由 AdamW 更新。
:::

## 批量梯度方差折中与数据并行临界批量

<!-- 大纲 批量缩放与超参数迁移 -->

![](fig/batch_noise_tradeoff.svg){width=64%}

适中小批量在按 $\Sigma / B$ 压低采样方差的同时把输入拼成稠密矩阵，充分发挥硬件张量核心吞吐。梯度噪声尺度界定了临界批大小 $B_{\text{crit}} \approx \operatorname{tr}(\Sigma) / \|g\|_2^2$，欠临界区扩批配线性（SGD）或平方根（AdamW）学习率缩放可成比例减少收敛步数，超临界区噪声已耗尽，继续扩批只会令总算力开销倍增。

## 线性预热余弦退火日程与全局梯度裁剪

![](fig/warmup_cosine_clip.svg){width=64%}

初期线性预热在低样本阶段限制步幅，防止方差极大的早期二阶矩 $\hat{v}_t$ 制造失控巨步，随后衔接余弦退火平滑压低末期随机稳态振荡半径。在梯度流入优化器前按 $\min(1, c / \|g_t\|_2)$ 执行全局二范数保向裁剪，并配合较短记忆窗口 $\beta_2 = 0.95$，可阻断突发脏数据损失尖峰长期污染二阶矩状态。

## 最大更新参数化跨宽度零样本超参数迁移

::: {.并排 left=55%}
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

| 参数层角色 | $\mu\text{P}$ 初始化 | $\mu\text{P}$ 学习率（$m = d / d_0$） |
|---|---|---|
| 词嵌入层 | $\sigma_0$ | $\eta_{\text{base}}$ |
| 隐藏线性层 | $\sigma_0 / \sqrt{m}$ | $\eta_{\text{base}} / m$ |
| 输出读出层 | $\sigma_0 / m$ | $\eta_{\text{base}} / m$ |

隐藏层与读出层按宽度比 `base_width / target_width` 反比缩放以抵消 $d$ 项相干内积放大，实现从宽度 256 窄模型向宽度 4096（70 亿参数，8 卡 ZeRO 分片后单卡占 $38.5$ GB）的零样本学习率迁移。
:::
