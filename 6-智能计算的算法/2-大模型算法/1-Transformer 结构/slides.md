# Transformer 结构

## 本节逻辑脉络与核心问题

<!-- 大纲 从循环网络到自注意力 -->

![](fig/roadmap.svg){width=73%}

循环网络受困于线性步进依赖与长程信息衰减。本节依次剖析缩放点积多头自注意力、现代残差块与三类架构、旋转位置编码外推以及分词与采样解码。

## 缩放点积自注意力与下三角因果掩码

```python
def scaled_dot_product_attention(Q, K, V, causal=False, scale=True):
    """计算缩放点积注意力 Softmax(Q K^T / sqrt(d_k) + M) V，支持下三角因果掩码。"""
    seq_q, d_k, seq_k, d_v = len(Q), len(Q[0]), len(K), len(V[0])
    inv_s = (1.0 / math.sqrt(d_k)) if scale else 1.0
    out = []
    for i in range(seq_q):
        scores = [-float("inf") if (causal and j > i)
                  else sum(Q[i][c] * K[j][c] for c in range(d_k)) * inv_s for j in range(seq_k)]
        row_max = max(scores)
        exps = [0.0 if s == -float("inf") else math.exp(s - row_max) for s in scores]
        probs = [e / sum(exps) for e in exps]
        out.append([sum(probs[j] * V[j][c] for j in range(seq_k)) for c in range(d_v)])
    return out
```

高维原始点积方差随 $d_k$ 线性膨胀，乘以 $1 / \sqrt{d_k}$ 可恢复单位方差并阻止 Softmax 梯度饱和；上三角置 $-\infty$ 则杜绝自回归训练期的未来词元泄漏。

## 多头子空间并行与现代 Pre-Norm 解码器块

<!-- 大纲 Transformer 块与三类架构 -->

![](fig/mha_prenorm_block.svg){width=70%}

多头机制在多个低维子空间同步捕获句法与指代关联；前置均方根归一化护航畅通残差恒等梯度主干，结合 SwiGLU 门控前馈将单层参数汇聚为 $12 d_{\text{model}}^2$。

## 均方根层归一化与 SwiGLU 门控前馈实现

::: {.并排 left=48%}
```python
def rmsnorm(vec, gamma, eps=1e-6):
    """均方根层归一化 RMSNorm，省去均值中心化，仅按均方根缩放并乘可学习增益。"""
    ms = sum(v * v for v in vec) / len(vec)
    inv_rms = 1.0 / math.sqrt(ms + eps)
    return [v * inv_rms * g for v, g in zip(vec, gamma)]
```

```python
def swiglu_ffn(x_rows, W_gate, W_up, W_down):
    """门控前馈网络 SwiGLU，计算 (SiLU(X W_gate) * (X W_up)) W_down。"""
    gate_proj = linear_map(x_rows, W_gate)
    up_proj = linear_map(x_rows, W_up)
    hidden = []
    for g_row, u_row in zip(gate_proj, up_proj):
        silu_g = [g / (1.0 + math.exp(-g)) for g in g_row]
        hidden.append([a * b for a, b in zip(silu_g, u_row)])
    return linear_map(hidden, W_down)
```
:::

RMSNorm 省去减均值归约以降低访存同步开销；SwiGLU 取扩展宽度 $d_{\text{ff}} = \frac{8}{3} d_{\text{model}}$，通过双路乘性门控提升非线性表达力。

## 编码器与解码器三类宏观架构对比

![](fig/three_architectures.svg){width=73%}

仅编码器靠双向掩码填空提取全局表征，编码器加解码器双塔以交叉注意力衔接条件转换，仅解码器凭借 100% 词元监督密度与单一因果骨干统一生成与上下文学习。

## 旋转位置编码与长上下文分频波长扩展

<!-- 大纲 位置编码与上下文扩展 -->

![](fig/rope_extrapolation.svg){width=72%}

纯自注意力具有置换等变性；RoPE 以复平面正交旋转令点积仅取决于相对距离 $m - n$，NTK-aware 与 YaRN 则保持高频局部步长并拉伸低频长波长以突破训练窗口。

## 二维复平面旋转与 NTK 动态基底换算

::: {.并排 left=55%}
```python
def apply_rope(vec, pos, base=10000.0, pos_scale=1.0):
    """对偶数维向量施加二维复平面旋转位置编码 RoPE，支持线性位置内插缩放因子 pos_scale。"""
    dim = len(vec)
    eff_pos = pos / pos_scale
    out = [0.0] * dim
    for i in range(dim // 2):
        theta = base ** (-2.0 * i / dim)
        angle = eff_pos * theta
        cos_a, sin_a = math.cos(angle), math.sin(angle)
        x0, x1 = vec[2 * i], vec[2 * i + 1]
        out[2 * i] = x0 * cos_a - x1 * sin_a
        out[2 * i + 1] = x0 * sin_a + x1 * cos_a
    return out
```

```python
def ntk_scaled_base(base, dim, scale_factor):
    """计算 NTK-aware 动态基底放大后的新旋转基底，保留高频邻近分辨力并拉伸低频波长。"""
    return base * (scale_factor ** (dim / (dim - 2.0)))


def perplexity_from_logprobs(log_probs):
    """由真实下一词元的自然对数概率序列计算平均交叉熵损失与困惑度 Perplexity。"""
    nll = -sum(log_probs) / len(log_probs)
    return {"nll": nll, "ppl": math.exp(nll)}
```
:::

奇偶配对旋转严格满足 $\langle R_m q, R_n k \rangle = \langle R_{m-n} q, k \rangle$ 且模长守恒；放大基底 $B' = B \cdot s^{d_k/(d_k-2)}$ 可规避线性内插的高频挤压。

## 子词分词、自回归建模与采样解码闭环

<!-- 大纲 分词、语言建模与解码 -->

![](fig/bpe_sampling_pipeline.svg){width=73%}

字节级 BPE 从 256 个基础字节出发迭代合并高频相邻对以平衡压缩率与词表规模；自回归训练最小化下一词元交叉熵，推理解码串联温度缩放与核采样。

## BPE 子词编码与核采样截断策略

```python
def bpe_encode_word(word, merges):
    """按已学得的 BPE 合并规则顺序将单个词切分为子词序列。"""
    syms = list(word) + ["</w>"]
    for a, b in merges:
        merged, i = [], 0
        while i < len(syms):
            if i < len(syms) - 1 and syms[i] == a and syms[i + 1] == b:
                merged.append(a + b)
                i += 2
            else:
                merged.append(syms[i])
                i += 1
        syms = merged
    return syms
```

编码阶段严格依照词表训练记录的合并优先级顺序折叠相邻符号；推理期 Top-$p$ 核采样按降序累加概率至阈值 $p$ 截除长尾低概率噪声，兼顾准确性与多样性。
