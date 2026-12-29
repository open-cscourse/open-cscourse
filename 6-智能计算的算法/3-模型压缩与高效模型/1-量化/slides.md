# 量化

## 对称线性量化与带零点非对称仿射映射

<!-- 大纲 线性量化与误差权衡 -->

![](fig/linear_affine_map.svg){width=64%}

片外显存读取 32 位数据的能耗（约 $640\text{ pJ}$）比 8 位定点乘加（约 $0.23\text{ pJ}$）高出两个数量级，低比特量化直接削减权重访存流量并启用高吞吐张量核心。非对称仿射映射借助整数零点 $z$ 贴合单侧偏态激活区间并实现实数 $0.0$ 无损对零，而权重取对称量化 $z_w = 0$ 可彻底消去内积中依赖动态激活在线求和的交叉项，配合定点高位乘法与右移完成纯整数重量化。

## 动态范围截断误差与阶梯舍入误差权衡

![](fig/clipping_rounding_u.svg){width=64%}

覆盖区间 $[-\alpha, +\alpha]$ 内部的常规元素承受均方期望为 $s^2 / 12$ 的阶梯舍入误差（位宽每减 1 比特均方误差放大 4 倍），超出边界的尾部元素则承受 $|x| - \alpha$ 的饱和截断失真。按全局极值定标会被极少数离群毛刺撑宽步长 $s$，过度收紧阈值又会削平高响应特征，离线校准的核心任务正是定位两股反向误差叠加的 U 型总误差谷底 $\alpha^*$。

## 均匀线性量化与截断比例控制实现

::: {.并排 left=55%}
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

在 $[0.0, 6.0]$ 单侧偏态激活序列上做 4 比特量化时，非对称仿射映射严格保持零点无偏，并将重构均方误差压低至对称映射的 $1 / 4.59$。

在千点正弦样本混入单个 $8.5$ 毛刺的重尾序列上，将 `clip_ratio` 从 $1.0$ 收紧至 $0.16$ 使均方误差由 $0.1571$ 降至谷底 $0.0547$，继续收紧至 $0.04$ 则因大面积饱和截断反弹至 $0.1883$。
:::

## 三级量化粒度与张量核心步长外提边界

<!-- 大纲 量化粒度与低比特浮点 -->

![](fig/granularity_grid.svg){width=64%}

对激活采用逐词元步长 $s_i^X$、对权重采用逐输出通道步长 $s_j^W$ 时，二者均独立于归约下标 $k$，可直接提至内积求和号外，使硬件沿整个隐藏维连续执行原生 INT8 张量核心归约。当位宽下探至 4 比特时，沿归约维每 32 至 128 列切块的逐分组量化（配合 QLoRA 双重量化压缩步长元数据）在片上寄存器分段缩放，显著抑制单行内部的局部峰值干扰。

## 多级粒度矩阵对称量化重构实现

::: {.并排 left=55%}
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

在同时包含跨行尺度差异与行内 16 列局部峰值的 $8 \times 64$ 矩阵上执行 4 比特量化时，逐张量粒度（`group_size=0`）均方误差高达 $0.26718$。

切换为逐输出通道（`group_size=-1`）后误差降至 $0.09370$，进一步细化为 `group_size=16` 的逐分组量化后更骤降至 $0.02153$，仅以每参数 $0.125$ 至 $0.5$ 比特元数据即换取逾十倍精度改善。
:::

## 低比特浮点 FP8 与微缩放块浮点谱系

![](fig/lowbit_formats.svg){width=64%}

面向钟形权重分布，QLoRA 提出的 4 比特正态浮点 NF4 按标准正态等概率分位数预置 16 项寄存器常量表；硬件原生 FP8 则以 3 位尾数的 E4M3 保障前向权重激活精度，以 5 位指数的 E5M2 对齐 FP16 动态范围承载反向梯度。新一代微缩放块浮点 MXFP4 与 NVFP4 进一步在矩阵算术硅片内令每 32 或 16 个 E2M1 微浮点元素共享块级尺度，单指令周期内同步完成微块对阶与内积归约。

## 训练后校准、伪量化与直通估计器

<!-- 大纲 离线校准与伪量化训练 -->

![](fig/qat_ste.svg){width=64%}

训练后量化（PTQ）无需反向传播，仅凭少量校准样本通过极值、百分位、KL 散度或层输出均方误差离线定标（辅以跨层均衡与 AdaRound 自适应舍入），主导工业界 W8A8 与大模型 W4A16 部署。针对超低位宽紧凑网络，量化感知训练（QAT）先执行批归一化折叠再插入伪量化节点注入阶梯噪声，反向传播利用直通估计器在合法窗口 $[x_{\min}, x_{\max}]$ 内以恒等导数 $1$ 回传梯度更新 FP32 主权重副本。

## 可学习步长自适应梯度与图融合部署

::: {.并排 left=55%}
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

可学习步长 LSQ 在未饱和区内以近似偏导 $\lfloor x / s \rceil - x / s$ 牵引步长收缩压低舍入噪声，在越界区以 $q_{\min}$ 或 $q_{\max}$ 推动步长扩张消除截断，40 步迭代即可将重尾样本集重构误差从 $0.1509$ 压至 $0.0732$。

结合海森平均迹二阶敏感度的整数线性规划可秒级分配逐层混合位宽，导出图中成对标注的 QDQ 节点由推理编译器模式匹配融合为单条定点硬件核函数。
:::

## 仅权重量化下的海森逆补偿与显著通道缩放

<!-- 大纲 大模型离群值抑制 -->

![](fig/gptq_awq_w4a16.svg){width=64%}

跨过 67 亿参数门槛的大语言模型在极少数固定特征通道持续涌现百倍激活尖峰，撑大整行步长令常规通道在朴素 W8A8 下归零崩塌。面向访存带宽受限的自回归解码阶段，仅权重量化（W4A16）保持激活为半精度浮点以换取 3 至 4 倍吞吐加速，其中 GPTQ 利用共享海森逆矩阵的上三角乔列斯基因子逐列将取整误差解析补偿至右侧未量化列，AWQ 则在统一 INT4 量化前等价放大正对大激活的 1% 显著权重列以压低等效误差。

## 海森逆乔列斯基因子逐列误差补偿实现

::: {.并排 left=55%}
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

阻尼海森矩阵 $H = 2 X^\top X + \lambda I$ 仅依赖校准输入激活并被同层全部输出行共享，配合 128 列分块惰性矩阵更新可在单卡数小时内完成千亿参数模型压缩。

在 64 样本相关特征校准集的 3 比特量化对比中，`gptq_compensate_row` 将层输出重构均方误差从直接最近邻取整的 $0.13536$ 压低至 $0.02704$，误差缩减达 $5.00$ 倍。
:::

## 通道平滑迁移与正交哈达玛旋转打散

![](fig/outlier_mitigation.svg){width=64%}

进入算力受限的长上下文预填充与大并发服务后，SmoothQuant 借对角缩放恒等变换 $(X \operatorname{diag}(s)^{-1})(\operatorname{diag}(s) W^\top)$ 将激活离群难度离线分摊至平坦权重并融入前序层归一化，零运行期开销恢复静态 W8A8 精度。面对仅 15 个档位的 W4A4 与 4 比特 KV 缓存，QuaRot 与 SpinQuant 引入满足 $Q Q^\top = I$ 的正交旋转 $(X Q)(W Q)^\top$，将凝聚在单坐标轴上的百倍尖峰能量按 $1 / \sqrt{K}$ 量级均匀打散至全通道。

## 对角通道极值幂次平滑变换实现

::: {.并排 left=55%}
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

取几何平均指数 `alpha=0.5` 时，幅值 $100$ 的激活离群列与幅值 $1$ 的权重列经 $s_k = 10$ 对角缩放后双双收敛至温和的 $10$，量化前浮点矩阵乘积严格恒等。

在 256 维百倍离群通道矩阵乘测试中，SmoothQuant 将静态 W8A8 朴素量化的输出均方误差压低了 $39.2$ 倍，消除了常规特征通道大面积抹零失真。
:::

## 快速哈达玛旋转与大模型量化选型全景

::: {.并排 left=55%}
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

| 场景瓶颈 | 主力位宽 | 代表算法 |
|---|---|---|
| 单流解码（访存受限） | W4A16 | GPTQ / AWQ |
| 单卡参数高效微调 | NF4 | QLoRA |
| 预填充与高并发算力 | W8A8 / FP8 | SmoothQuant |
| 全低位与长键值缓存 | W4A4 / KV4 | QuaRot / KIVI |

分治蝴蝶加减以 $O(K \log_2 K)$ 复杂度免矩阵存储完成在线旋转（W8A8 误差降 $110.8$ 倍）；固定显存预算下 4 比特大模型稳定优于半精度小模型，上线前须执行单层数值、困惑度与长文本推理三级回归校验。
:::
