# 量化

## 本节逻辑脉络与核心问题

<!-- 大纲 线性量化与误差权衡 -->

![](fig/roadmap.svg){width=74%}

百亿级模型受限于片外显存容量、带宽与访存能耗。本节依次剖析均匀线性量化、多级粒度与低比特变体、离线校准与伪量化训练以及大模型离群值抑制。

## 对称与非对称仿射量化及双重误差权衡

![](fig/linear_quant.svg){width=76%}

非对称仿射映射以零点 $z$ 填满单侧偏态值域并精确对零，权重取对称 $z_w = 0$ 消去动态激活交叉求和；离线范围校准旨在定位截断与舍入误差的 U 型谷底。

## 均匀线性量化与多粒度分组重构实现

::: {.并排 left=50%}
```python
def linear_quant_dequant(xs, bits=8, symmetric=True, clip_ratio=1.0):
    """执行均匀对称线性量化或带零点非对称仿射量化并返回重构序列、步长与零点。"""
    if symmetric:
        qmin, qmax = -(1 << (bits - 1)) + 1, (1 << (bits - 1)) - 1
        amax = max(abs(v) for v in xs) * clip_ratio
        s = amax / qmax if amax > 0.0 else 1.0
        z = 0
    else:
        qmin, qmax = 0, (1 << bits) - 1
        xmin = min(0.0, min(xs) * clip_ratio)
        xmax = max(0.0, max(xs) * clip_ratio)
        s = (xmax - xmin) / (qmax - qmin) if xmax > xmin else 1.0
        z = max(qmin, min(qmax, half_up_round(qmin - xmin / s)))
    qs = [max(qmin, min(qmax, half_up_round(v / s) + z)) for v in xs]
    x_hat = [s * (q - z) for q in qs]
    return x_hat, s, z
```

```python
def quantize_matrix_granularity(mat, bits=4, group_size=0):
    """按逐张量（0）、逐输出通道（-1）或逐分组（>0）粒度执行对称量化重构。"""
    rows, cols = len(mat), len(mat[0])
    if group_size == 0:
        flat = [v for row in mat for v in row]
        rec, _, _ = linear_quant_dequant(flat, bits=bits, symmetric=True)
        return [rec[r * cols : (r + 1) * cols] for r in range(rows)]
    step = cols if group_size < 0 else group_size
    out = []
    for row in mat:
        rec_row = []
        for c0 in range(0, cols, step):
            seg, _, _ = linear_quant_dequant(row[c0 : c0 + step], bits=bits, symmetric=True)
            rec_row.extend(seg)
        out.append(rec_row)
    return out
```
:::

`linear_quant_dequant` 统一对称与仿射映射，`quantize_matrix_granularity` 按组缩窄步长压低 4 比特误差。

## 量化粒度硬件边界与低比特浮点编码谱系

<!-- 大纲 量化粒度与低比特变体 -->

![](fig/granularity_grid.svg){width=75%}

激活逐词元与权重逐输出通道的步长可提至求和号外以复用整数张量核心；`NF4` 分位数查表、`FP8` 双格式与微缩放块浮点 `MXFP4` / `NVFP4` 拓展了低比特表达。

## 训练后校准、伪量化节点与直通估计器

<!-- 大纲 离线校准与伪量化训练 -->

![](fig/qat_ste.svg){width=75%}

训练后量化靠极值、KL 散度或重构误差离线定标；量化感知训练在前向注入伪量化噪声，反向以直通估计器 $\partial \hat{x} / \partial x \approx \mathbb{I}(x_{\min} \le x \le x_{\max})$ 回传梯度。

## 可学习步长梯度与海森逆逐列误差补偿

::: {.并排 left=50%}
```python
def fake_quant_ste_lsq(x, s, qmin, qmax, grad_out):
    """伪量化节点的前向取整重构，以及反向直通估计器（STE）对输入与步长的近似梯度。"""
    u = x / s
    if u < qmin:
        x_hat, grad_x, grad_s = s * qmin, 0.0, grad_out * qmin
    elif u > qmax:
        x_hat, grad_x, grad_s = s * qmax, 0.0, grad_out * qmax
    else:
        u_bar = half_up_round(u)
        x_hat = s * u_bar
        grad_x = grad_out
        grad_s = grad_out * (u_bar - u)
    return x_hat, grad_x, grad_s
```

```python
def gptq_compensate_row(w_row, h_inv_upper, bits=4):
    """基于海森逆矩阵的上三角乔列斯基因子逐列量化权重，并将量化误差解析补偿至未量化列。"""
    k_dim = len(w_row)
    qmax = (1 << (bits - 1)) - 1
    amax = max(abs(v) for v in w_row)
    s = amax / qmax if amax > 0.0 else 1.0
    w_work = list(w_row)
    w_quant = [0.0] * k_dim
    for j in range(k_dim):
        q_j = max(-qmax, min(qmax, half_up_round(w_work[j] / s)))
        w_hat_j = s * q_j
        w_quant[j] = w_hat_j
        err = (w_work[j] - w_hat_j) / h_inv_upper[j][j]
        for col in range(j + 1, k_dim):
            w_work[col] -= err * h_inv_upper[j][col]
    return w_quant
```
:::

可学习步长 LSQ 自动平衡舍入与截断；GPTQ 用海森逆乔列斯基因子将量化误差解析补偿至后续列。

## 大模型激活离群值崩塌与等价代数抑制路线

<!-- 大纲 大模型激活离群值抑制 -->

![](fig/outlier_mitigation.svg){width=75%}

百亿级模型在固定特征通道涌现百倍激活尖峰令朴素 `W8A8` 崩塌；AWQ 等价放大显著权重通道，SmoothQuant 与正交哈达玛旋转支撑权重激活同步量化。

## 通道平滑迁移与沃尔什-哈达玛正交旋转实现

::: {.并排 left=50%}
```python
def smoothquant_transform(X, W, alpha=0.5):
    """按激活与权重逐特征通道极值的幂次比计算平滑因子，构造代数等价的平滑激活与权重。"""
    cols = len(X[0])
    scales = []
    for k in range(cols):
        act_max = max(abs(row[k]) for row in X)
        w_max = max(abs(row[k]) for row in W)
        scales.append((act_max ** alpha) / (w_max ** (1.0 - alpha)))
    x_smooth = [[row[k] / scales[k] for k in range(cols)] for row in X]
    w_smooth = [[row[k] * scales[k] for k in range(cols)] for row in W]
    return x_smooth, w_smooth, scales
```

```python
def walsh_hadamard_vec(vec):
    """对二次幂长度向量执行正交归一化沃尔什-哈达玛变换，满足 H = H^T 且 H H^T = I。"""
    h = list(vec)
    n = len(h)
    span = 1
    while span < n:
        for i in range(0, n, span * 2):
            for j in range(i, i + span):
                u, v = h[j], h[j + span]
                h[j], h[j + span] = u + v, u - v
        span *= 2
    inv_norm = 1.0 / math.sqrt(n)
    return [v * inv_norm for v in h]
```
:::

SmoothQuant 离线把激活难度分摊给权重；哈达玛变换以 $O(K \log K)$ 蝴蝶加减将单通道尖峰均摊至全通道。

## 大模型量化方案选型与系统协同全景

| 部署场景与瓶颈 | 典型位宽 | 代表算法 | 核心代数机制与系统衔接 |
|---|---|---|---|
| 单流解码（访存受限） | `W4A16` | GPTQ / AWQ | 海森逆逐列补偿或显著通道放大，配 7.4.4 快速位解包 |
| 低显存参数高效微调 | `NF4` | QLoRA | 16 项正态分位数查表与双重量化，冻结主干训旁路 |
| 长预填充与大并发 | `W8A8` / `FP8` | SmoothQuant | 对角因子融入前序层归一化，启用 8 比特张量核心 |
| 全量化与长键值缓存 | `W4A4` / `KV4` | QuaRot / QServe | 正交旋转 $(X Q)(W Q)^\top$ 打散尖峰，键值分组压缩 |

固定显存预算下，4 比特大模型普遍优于半精度小模型；上线前须完成单层数值、困惑度与长文本推理回归核验。
