# Transformer 结构

## 缩放点积自注意力与下三角因果掩码

<!-- 大纲 自注意力与解码器块 -->

![](fig/scaled_dot_attention.svg){width=64%}

自注意力以 $O(T^2)$ 成对矩阵乘换取 $O(1)$ 最短信号跳数与整句训练并发。除以 $\sqrt{d_k}$ 还原单位方差防梯度饱和，上三角置 $-\infty$ 阻断未来泄漏。

## 多头子空间并行投影与算力参数账本

![](fig/mha_subspace.svg){width=64%}

多头机制将隐藏层均分为 $h$ 个 $d_k = d_{\text{model}} / h$ 子空间，同步追踪句法与指代。四张方阵共占 $4 d_{\text{model}}^2$ 参数，总浮点乘加量与单头全维相等。

## 现代解码器块演进与单层参数构成

![](fig/modern_decoder_block.svg){width=64%}

前置均方根归一化移入残差旁路入口，为百层网络维持含单位阵 $I$ 的恒等梯度主干。SwiGLU 取 $d_{\text{ff}} = \frac{8}{3} d_{\text{model}}$，使单层主体线性参数汇聚为 $12 d_{\text{model}}^2$。

## 均方根层归一化与门控前馈实现

::: {.并排 left=55%}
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

```python
def rmsnorm(vec, gamma, eps=1e-6):
    """均方根层归一化 RMSNorm，省去均值中心化，仅按均方根缩放并乘可学习增益。"""
    ms = sum(v * v for v in vec) / len(vec)
    inv_rms = 1.0 / math.sqrt(ms + eps)
    return [v * inv_rms * g for v, g in zip(vec, gamma)]
```
:::

RMSNorm 省去减均值归约与偏置项，将归一化核函数提速 10% 至 30%。SwiGLU 借 SiLU 软门控动态调制特征通道，显著降低预训练损失。

## 单层参数账本核算与高维饱和定量对比

::: {.并排 left=55%}
```python
def decoder_layer_param_count(d_model, d_ff=None):
    """统计标准多头自注意力与三矩阵 SwiGLU 解码器单层参数量（默认 d_ff = 8/3 d_model）。"""
    if d_ff is None:
        d_ff = (8 * d_model) // 3
    attn_params = 4 * d_model * d_model
    ffn_params = 3 * d_model * d_ff
    norm_params = 2 * d_model
    return {"attn": attn_params, "ffn": ffn_params, "norm": norm_params,
            "linear_total": attn_params + ffn_params}
```

| 缩放配置（$d_k = 256$） | 峰值概率 $p_{\max}$ | 梯度系数 $p_{\max}(1-p_{\max})$ |
| --- | --- | --- |
| 未缩放 `scale=False` | $> 0.99999$ | $6.14 \times 10^{-6}$ |
| 除以 $\sqrt{d_k}$ `scale=True` | 温和分布 | $0.205$ |
:::

在 $d_k = 256$ 下引入 $1/\sqrt{d_k}$ 缩放可将有效梯度系数提升三万倍以上。单层注意力占 $4 d_{\text{model}}^2$，SwiGLU 前馈层占 $8 d_{\text{model}}^2$。

## 编码器与解码器三类形态谱系对比

<!-- 大纲 三类形态与旋转位置编码 -->

![](fig/arch_spectrum.svg){width=64%}

仅编码器凭双向掩码与 15% 掩码填空提取表征，双塔架构靠交叉注意力衔接条件转换。仅解码器以 100% 词元自回归监督与单一因果骨干统一生成与上下文学习。

## 旋转位置编码与相对距离内积不变性

![](fig/rope_rotation.svg){width=64%}

纯自注意力具有置换等变性，旋转位置编码对奇偶坐标配对施加复平面正交旋转。利用 $R_m^\top R_n = R_{n-m}$ 使点积严格仅依赖相对距离 $m - n$ 且兼容缓存追加。

## 长上下文高低频波长缩放与窗口外推

![](fig/rope_extrapolation.svg){width=64%}

越过预训练长度 $L_0$ 直接外推会令低频相位越界，线性内插 $m / s$ 则将高频步长挤压 $s$ 倍。NTK-aware 与 YaRN 保持高频原步长并拉伸低频周期配温度修正。

## 复平面配对旋转与动态基底换算实现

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

奇偶配对旋转仅需四次逐元素乘加且保持向量模长守恒。放大基底至 $B \cdot s^{d_k/(d_k-2)}$ 可保留高频步长并平滑拉伸低频波长。

## 字节级子词合并与自回归采样解码闭环

<!-- 大纲 子词分词与采样解码 -->

![](fig/bpe_sampling.svg){width=64%}

字节级 BPE 从 256 个基础字节迭代合并高频相邻对，消除未知符并平衡序列长度与首尾嵌入参数。解码端串联温度缩放与 Top-$p$ 核截断以动态裁除长尾噪声。

## 困惑度计算与核采样截断重归一化实现

::: {.并排 left=55%}
```python
    kept, cum = [], 0.0
    for idx, prob in ranked:
        kept.append((idx, prob))
        cum += prob
        if cum >= top_p:
            break
    renorm_sum = sum(p for _, p in kept)
    dist = {idx: p / renorm_sum for idx, p in kept}
```

```python
def bpe_decode_tokens(tokens):
    """将带词尾标记 </w> 的 BPE 子词序列无损拼接还原为原始文本。"""
    return "".join(tokens).replace("</w>", " ").strip()
```
:::

核采样按概率降序累加至阈值 `top_p` 后立即截断并重归一化，随上下文确定性动态伸缩候选池。因果掩码与逐词独立 RoPE 令历史键值恒定不变，支撑增量键值缓存复用。
