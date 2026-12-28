# 神经网络与训练

## 本节逻辑脉络与核心问题

<!-- 大纲 多层感知机与非线性激活 -->

![](fig/roadmap.svg){width=74%}

单层线性模型无法切分异或边界，纯粹串联线性层又会坍缩回单层仿射映射。本节依次剖析多层感知机与非线性激活、反向传播与方差守恒初始化，以及归一化、残差与随机失活训练机制。

## 异或隐藏空间折叠与激活函数的三代演进

![](fig/mlp_activation.svg){width=75%}

隐藏层借助仿射变换配合非线性弯折将对角交错的异或正类样本折叠重合至线性可分位置；激活函数从两端饱和的 Sigmoid / Tanh 演进至正半轴导数恒为 $1$ 的 ReLU，再到现代大模型广泛采用的平滑 GELU 与门控 SwiGLU。

## 平滑激活 GELU 与双分支门控 SwiGLU 实现

::: {.并排 left=48%}
```python
def sigmoid(z):
    """计算标量 Sigmoid 激活值，对大负值分支作防溢出保护。"""
    if z >= 0.0:
        return 1.0 / (1.0 + math.exp(-z))
    ez = math.exp(z)
    return ez / (1.0 + ez)


def gelu(z):
    """利用标准正态误差函数精确计算标量 GELU 激活值 z * Phi(z)。"""
    return 0.5 * z * (1.0 + math.erf(z / math.sqrt(2.0)))
```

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
:::

GELU 用正态累积分布 $\Phi(z)$ 软化零点折角并保留微弱负区梯度；SwiGLU 并行计算内容与门控两条线性投影分支，动态筛选隐藏特征通道。

## 前向激活缓存与误差信号反向递推数据流

<!-- 大纲 反向传播、训练流程与权重初始化 -->

![](fig/backprop_flow.svg){width=75%}

定义误差信号 $\delta^{(l)} = \partial \mathcal{L} / \partial z^{(l)}$ 后，层间反向递推满足 $\delta^{(l-1)} = ((W^{(l)})^\top \delta^{(l)}) \odot \sigma_{l-1}'(z^{(l-1)})$，权重梯度为外积 $\delta^{(l)} (a^{(l-1)})^\top$；训练期须驻留各层前向激活缓存，导致训练显存显著高于纯推理。

## 两层感知机前向求值与解析反向传播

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

输出层 Sigmoid 配二元交叉熵的起始误差精确化简为 $\hat{y} - y$，与中心差商有限差分核验误差小于 $10^{-9}$。

## 方差守恒初始化与残差恒等梯度通路

![](fig/init_residual.svg){width=75%}

Kaiming 初始化取 $\text{Var}(W) = 2 / d_{\text{in}}$，用因子 $2$ 精确补偿 ReLU 负半轴置零折损的一半能量以防止梯度消失或爆炸；残差连接 $x + F(x)$ 在雅可比矩阵中引入单位阵 $I$，开辟跨百层的恒等梯度通路。

## 归一化统计切片维度与倒数缩放随机失活

<!-- 大纲 归一化、残差连接与随机失活 -->

![](fig/norm_dropout.svg){width=75%}

批归一化沿批维跨样本统计并维护滑动平均，层归一化在单样本内跨特征维统计，RMSNorm 进一步省去减均值；倒数缩放随机失活在训练期按概率 $p$ 置零并除以 $1 - p$，使推理期零开销恒等直通且期望严格对齐。

## 层归一化、RMSNorm 与倒数缩放随机失活实现

::: {.并排 left=52%}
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
:::

单样本归一化摆脱了批大小限制且训练推理算术逻辑完全一致；倒数缩放随机失活将放大补偿留在训练期，消除神经元共适应过拟合。
