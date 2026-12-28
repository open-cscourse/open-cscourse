"""6.1.2 神经网络与训练配套纯 Python 标准库教学示意实现。

涵盖多层感知机（MLP）前向求值与解析反向传播、异或（XOR）非线性分类训练、
深层 ReLU 网络的 Kaiming 方差守恒初始化对比、批归一化（BatchNorm）与
层归一化（LayerNorm）双态统计，以及倒数缩放随机失活（Inverted Dropout）。
"""
import math
import random


def sigmoid(z):
    """计算标量 Sigmoid 激活值，对大负值分支作防溢出保护。"""
    if z >= 0.0:
        return 1.0 / (1.0 + math.exp(-z))
    ez = math.exp(z)
    return ez / (1.0 + ez)


def gelu(z):
    """利用标准正态误差函数精确计算标量 GELU 激活值 z * Phi(z)。"""
    return 0.5 * z * (1.0 + math.erf(z / math.sqrt(2.0)))


def swiglu_vec(x, w_val, w_gate):
    """门控激活 SwiGLU 向量前向运算，即 (x @ W) 逐元素乘以 SiLU(x @ V)。"""
    out = []
    for col in range(len(w_val[0])):
        u = sum(x[i] * w_val[i][col] for i in range(len(x)))
        v = sum(x[i] * w_gate[i][col] for i in range(len(x)))
        silu_v = v * sigmoid(v)
        out.append(u * silu_v)
    return out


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


def train_xor_mlp(steps=1200, lr=0.25, seed=7):
    """使用解析反向传播训练两层 ReLU 多层感知机以拟合非线性可分的异或数据集。"""
    rng = random.Random(seed)
    d_in, d_hid = 2, 4
    std1 = math.sqrt(2.0 / d_in)
    std2 = math.sqrt(1.0 / d_hid)
    W1 = [[rng.gauss(0.0, std1) for _ in range(d_in)] for _ in range(d_hid)]
    b1 = [0.0] * d_hid
    W2 = [rng.gauss(0.0, std2) for _ in range(d_hid)]
    b2 = 0.0
    dataset = [([0.0, 0.0], 0.0), ([0.0, 1.0], 1.0), ([1.0, 0.0], 1.0), ([1.0, 1.0], 0.0)]
    for _ in range(steps):
        gW1 = [[0.0] * d_in for _ in range(d_hid)]
        gb1 = [0.0] * d_hid
        gW2 = [0.0] * d_hid
        gb2 = 0.0
        for x, y in dataset:
            _, _, grads = two_layer_mlp_forward_backward(x, y, W1, b1, W2, b2)
            for j in range(d_hid):
                gb1[j] += grads["db1"][j] / 4.0
                gW2[j] += grads["dW2"][j] / 4.0
                for i in range(d_in):
                    gW1[j][i] += grads["dW1"][j][i] / 4.0
            gb2 += grads["db2"] / 4.0
        for j in range(d_hid):
            b1[j] -= lr * gb1[j]
            W2[j] -= lr * gW2[j]
            for i in range(d_in):
                W1[j][i] -= lr * gW1[j][i]
        b2 -= lr * gb2
    preds = [two_layer_mlp_forward_backward(x, y, W1, b1, W2, b2)[1] for x, y in dataset]
    return preds, (W1, b1, W2, b2)


def simulate_deep_relu_variance(num_layers, width, weight_std, num_samples=64, seed=42):
    """统计零均值单位方差输入穿过 num_layers 层无偏置 ReLU 网络后的逐层预激活方差。"""
    rng = random.Random(seed)
    acts = [[rng.gauss(0.0, 1.0) for _ in range(width)] for _ in range(num_samples)]
    layer_vars = []
    for _ in range(num_layers):
        W = [[rng.gauss(0.0, weight_std) for _ in range(width)] for _ in range(width)]
        pre_all = []
        next_acts = []
        for x in acts:
            z = [sum(W[j][i] * x[i] for i in range(width)) for j in range(width)]
            pre_all.extend(z)
            next_acts.append([v if v > 0.0 else 0.0 for v in z])
        mean_z = sum(pre_all) / len(pre_all)
        var_z = sum((v - mean_z) ** 2 for v in pre_all) / len(pre_all)
        layer_vars.append(var_z)
        acts = next_acts
    return layer_vars


def batch_norm_1d(batch_x, gamma, beta, running_mean, running_var, training=True, momentum=0.1, eps=1e-5):
    """一维批归一化前向计算，训练态使用批统计量并更新滑动平均，推理态使用冻结统计量。"""
    bsz, dim = len(batch_x), len(batch_x[0])
    out = [[0.0] * dim for _ in range(bsz)]
    for c in range(dim):
        if training:
            mu = sum(batch_x[b][c] for b in range(bsz)) / bsz
            var = sum((batch_x[b][c] - mu) ** 2 for b in range(bsz)) / bsz
            running_mean[c] = (1.0 - momentum) * running_mean[c] + momentum * mu
            running_var[c] = (1.0 - momentum) * running_var[c] + momentum * var
        else:
            mu, var = running_mean[c], running_var[c]
        inv_std = 1.0 / math.sqrt(var + eps)
        for b in range(bsz):
            out[b][c] = gamma[c] * (batch_x[b][c] - mu) * inv_std + beta[c]
    return out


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


def inverted_dropout(x, p, training=True, rng=None):
    """倒数缩放随机失活，训练期按概率 p 置零并除以 (1 - p)，推理期零开销恒等直通。"""
    if (not training) or p == 0.0:
        return list(x)
    rng = rng or random
    scale = 1.0 / (1.0 - p)
    return [(v * scale if rng.random() >= p else 0.0) for v in x]
