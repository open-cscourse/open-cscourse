# 神经网络与训练

## 线性坍缩与异或隐藏空间折叠

<!-- 大纲 多层感知机与非线性激活 -->

![](fig/xor_folding.svg){width=64%}

缺少非线性激活的多层仿射变换在矩阵结合律下必然坍缩为单层线性映射 $W_{\text{eq}} x + b_{\text{eq}}$，无法切分对角交错的异或点集。引入 ReLU 隐藏层后，两个正类样本被折叠重合至同一点 $(1, 0)$，使顶层单条超平面即可完成精确分类。

## 激活函数三代演进与门控通道

![](fig/activation_gates.svg){width=64%}

早期 Sigmoid 最大导数仅 $0.25$ 且输出恒正，深层连乘极易触发梯度饱和衰减与之字形低效更新。ReLU 以正半轴恒为 $1$ 的导数打通非饱和通道，现代 GELU 与双分支乘法门控 SwiGLU 进一步兼顾了零点平滑过渡与动态通道筛选。

## 平滑激活 GELU 与门控 SwiGLU 实现

::: {.并排 left=55%}
```python
def swiglu_vec(x, w_val, w_gate):
    """门控激活 SwiGLU 向量前向运算，即 (x @ W) 逐元素乘以 SiLU(x @ V)。"""
    out = []
    for col in range(len(w_val[0])):
        u = sum(x[i] * w_val[i][col] for i in range(len(x)))
        v = sum(x[i] * w_gate[i][col] for i in range(len(x)))
        silu_v = v * sigmoid(v)
        out.append(u * silu_v)
    return out
```

```python
def gelu(z):
    """利用标准正态误差函数精确计算标量 GELU 激活值 z * Phi(z)。"""
    return 0.5 * z * (1.0 + math.erf(z / math.sqrt(2.0)))
```

`gelu` 利用标准误差函数计算正态累积概率加权，消除原点导数跳变折角。`swiglu_vec` 并行求取内容投影与 SiLU 门控投影并逐元素相乘，赋予前馈层动态通道筛选能力。
:::

## 前向激活缓存与反向误差递推

<!-- 大纲 反向传播与方差保持初始化 -->

![](fig/backprop_flow.svg){width=64%}

定义预激活误差信号 $\delta^{(l)} = \nabla_{z^{(l)}} \mathcal{L}$ 后，层间回传满足 $\delta^{(l-1)} = ((W^{(l)})^\top \delta^{(l)}) \odot \sigma_{l-1}'(z^{(l-1)})$，权重梯度为外积 $\delta^{(l)} (a^{(l-1)})^\top$。由于反向求导必须读取各层前向激活与局部导数缓存，训练期激活显存随层数和批大小线性增长。

## 两层感知机前向求值与解析反向传播

::: {.并排 left=55%}
```python
def two_layer_mlp_forward_backward(x, y, W1, b1, W2, b2):
    """单样本两层 ReLU 感知机的前向求值与解析反向传播。"""
    z1 = [sum(W1[j][i] * x[i] for i in range(len(x))) + b1[j] for j in range(len(b1))]
    a1 = [v if v > 0.0 else 0.0 for v in z1]
    z2 = sum(W2[j] * a1[j] for j in range(len(a1))) + b2
    y_hat = sigmoid(z2)
    loss = -(y * math.log(y_hat + 1e-15) + (1.0 - y) * math.log(1.0 - y_hat + 1e-15))
    delta2 = y_hat - y
    dW2 = [delta2 * a1[j] for j in range(len(a1))]
    delta1 = [(W2[j] * delta2) if z1[j] > 0.0 else 0.0 for j in range(len(a1))]
    dW1 = [[delta1[j] * x[i] for i in range(len(x))] for j in range(len(a1))]
    return loss, y_hat, {"dW1": dW1, "db1": list(delta1), "dW2": dW2, "db2": delta2}
```

输出层 Sigmoid 激活与二元交叉熵损失配对求导后分母精确抵消，起始误差信号化简为无数值奇点的 $\hat{y} - y$。

利用步长 $\epsilon = 10^{-6}$ 的中心差商有限差分核验该解析梯度，最大绝对误差低于 $1.3 \times 10^{-10}$，千余步迭代即可完全拟合异或数据集。
:::

## 雅可比连乘与方差保持权重初始化

![](fig/init_variance.svg){width=64%}

零均值独立初始化下预激活方差满足 $\text{Var}(z^{(l)}) = d_{\text{in}} \text{Var}(W^{(l)}) \mathbb{E}[(a^{(l-1)})^2]$，奇对称激活无半轴损耗故取 Xavier 准则 $2 / (d_{\text{in}} + d_{\text{out}})$。ReLU 将负半轴一半分布能量硬截断置零，Kaiming 初始化据此取二倍补偿方差 $2 / d_{\text{in}}$ 以抑制深层信号退化或发散。

## 恒等残差连接与无损梯度直达通路

<!-- 大纲 残差通路、归一化与随机失活 -->

![](fig/residual_highway.svg){width=64%}

残差块令输出等于恒等快捷输入加上非线性增量 $x^{(l)} + F(x^{(l)})$，将层间局部雅可比矩阵改写为含单位矩阵的 $I + \partial F / \partial x^{(l)}$。顶层误差梯度可沿加法恒等主干跨越百层无衰减直达浅层，有效消除极深串联网络的训练退化。

## 批归一化、层归一化与均方根归一化

![](fig/norm_axes.svg){width=64%}

批归一化沿批样本维单通道统计并在推理期切换为冻结滑动平均，在极小微批与变长序列场景下易受统计噪声干扰。层归一化改为单样本内部跨全通道统计，使训练与推理算术完全一致；均方根归一化进一步省去减均值归约以节省显存带宽。

## 倒数缩放随机失活双态期望对齐

![](fig/inverted_dropout.svg){width=64%}

随机失活在训练期按概率 $p$ 随机置零隐藏通道，打破神经元共适应过拟合并隐式集成共享权重的稀疏子网。倒数缩放实现把除以 $1 - p$ 的幅值放大留在训练期，确保线上推理期无需任何附加乘法开销即可恒等直通且期望严格对齐。

## 单样本归一化与倒数缩放随机失活实现

::: {.并排 left=55%}
```python
def layer_and_rms_norm(x, gamma, beta=None, use_rms=False, eps=1e-5):
    """对单个样本特征向量执行层归一化（use_rms=False）或均方根归一化 RMSNorm（use_rms=True）。"""
    dim = len(x)
    if use_rms:
        rms = math.sqrt(sum(v * v for v in x) / dim + eps)
        return [gamma[c] * (x[c] / rms) for c in range(dim)]
    mu = sum(x) / dim
    var = sum((v - mu) ** 2 for v in x) / dim
    inv_std = 1.0 / math.sqrt(var + eps)
    return [gamma[c] * (x[c] - mu) * inv_std + beta[c] for c in range(dim)]
```

```python
def inverted_dropout(x, p, training=True, rng=None):
    """倒数缩放随机失活，训练期按概率 p 置零并除以 (1 - p)，推理期零开销恒等直通。"""
    if (not training) or p == 0.0:
        return list(x)
    rng = rng or random
    scale = 1.0 / (1.0 - p)
    return [(v * scale if rng.random() >= p else 0.0) for v in x]
```

`layer_and_rms_norm` 在单样本内部完成重缩放以平滑损失曲面；`inverted_dropout` 借 `training` 标志兼顾训练正则化与推理零开销。
:::
