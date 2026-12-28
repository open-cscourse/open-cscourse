# 高效网络结构

## 本节逻辑脉络与核心问题

<!-- 大纲 轻量卷积与倒置残差 -->

![](fig/roadmap.svg){width=74%}

事后量化与剪枝受限于重型骨干的固有瓶颈。本节依次剖析轻量卷积与倒置残差、通道混洗与重参数化及复合缩放、卷积注意力混合骨干和动态词元合并。

## 深度可分离卷积与倒置残差线性瓶颈

![](fig/mobilenet_blocks.svg){width=74%}

深度可分离卷积把空间滤波与跨通道投影解耦，将乘加量降至 $\frac{1}{C_{\text{out}}} + \frac{1}{K^2}$；倒置残差在高维空间做逐通道滤波，并在窄瓶颈端省去非线性激活以保护低维流形。

## 轻量卷积算力核算与通用倒置瓶颈演进

```python
def conv_cost_profile(h, w, c_in, c_out, k=3, expand_ratio=6):
    """核算标准卷积、深度可分离卷积与倒置残差块的参数量及乘加量。"""
    std_params = c_in * c_out * k * k
    std_macs = h * w * std_params
    dsc_params = c_in * k * k + c_in * c_out
    dsc_macs = h * w * dsc_params
    c_mid = c_in * expand_ratio
    mb_params = c_in * c_mid + c_mid * k * k + c_mid * c_out
    mb_macs = h * w * mb_params
    return {"std": (std_params, std_macs), "dsc": (dsc_params, dsc_macs),
            "mbconv": (mb_params, mb_macs), "dsc_ratio": dsc_macs / std_macs}
```

当 $K = 3, C_{\text{out}} = 64$ 时深度可分离卷积压缩近 $8$ 倍算力；MobileNetV3 与 V4 进一步融入挤压激励注意力和双可选深度卷积槽位（UIB）以平衡新型芯片算术强度。

## 分组逐点卷积混洗与真机访存重参数化

<!-- 大纲 通道混洗、重参数化与复合缩放 -->

![](fig/shuffle_reparam.svg){width=73%}

通道混洗以零参数消除分组卷积信息隔绝；ShuffleNetV2 依据真机访存代价确立等宽通道与削减碎片分支四准则，RepVGG 则将训练三分支零误差合并为推理单路 $3 \times 3$ 卷积。

## 无参数通道混洗与三分支结构重参数化实现

::: {.并排 left=48%}
```python
def channel_shuffle(channels, groups):
    """将长度为 G * M 的通道序列按 (G, M) 转置为 (M, G) 实现无参数跨组混洗。"""
    total = len(channels)
    assert total % groups == 0, "channel count must be divisible by groups"
    per_group = total // groups
    shuffled = []
    for m in range(per_group):
        for g in range(groups):
            shuffled.append(channels[g * per_group + m])
    return shuffled
```

```python
def repvgg_fuse_3branch(w3, b3, w1, b1, use_identity=True):
    """将已折叠批归一化的 3x3、1x1 与恒等三分支合并为单个等价 3x3 卷积核。"""
    c_out, c_in = len(w3), len(w3[0])
    w_eq = [
        [[[w3[o][i][r][c] for c in range(3)] for r in range(3)] for i in range(c_in)]
        for o in range(c_out)
    ]
    b_eq = [b3[o] + b1[o] for o in range(c_out)]
    for o in range(c_out):
        for i in range(c_in):
            w_eq[o][i][1][1] += w1[o][i]
        if use_identity and c_out == c_in:
            w_eq[o][o][1][1] += 1.0
    return w_eq, b_eq
```
:::

通道混洗靠纯下标转置打通跨组特征；重参数化将补零后的 $1 \times 1$ 核与单位对角核累加至 $3 \times 3$ 核中心以消除推理分支。

## 深度宽度分辨率协同的三维复合缩放定律

![](fig/compound_scaling.svg){width=75%}

孤立放大单一维度易因感受野与通道容量失配而迅速饱和；EfficientNet 令 $d = \alpha^\phi, w = \beta^\phi, r = \gamma^\phi$ 协同增长，EfficientNetV2 则在浅层改用融合倒置瓶颈加快训练。

## 复合缩放算力预算核算

```python
def compound_scale_cost(phi, alpha=1.2, beta=1.1, gamma=1.15):
    """按复合缩放系数 phi 计算网络深度、宽度、分辨率倍率与相对算力倍率。"""
    depth_mul = alpha ** phi
    width_mul = beta ** phi
    res_mul = gamma ** phi
    flops_mul = depth_mul * (width_mul ** 2) * (res_mul ** 2)
    return {"d": depth_mul, "w": width_mul, "r": res_mul, "flops_mul": flops_mul}
```

网络层数线性放大算力，通道宽度与图像宽高各自平方级放大算力；施加归一化约束 $\alpha \beta^2 \gamma^2 \approx 2$ 后，复合系数 $\phi$ 每增加 $1$ 则整网理论乘加量近似翻倍。

## 卷积注意力分阶段混合与动态词元合并

<!-- 大纲 卷积注意力混合与动态词元合并 -->

![](fig/hybrid_vit_tome.svg){width=73%}

混合骨干在浅层高分辨率用卷积提取局部偏置并下采样，仅在深层紧凑网格启用折叠注意力或 $O(N D)$ 可分离自注意力；推理期还可按背景冗余度动态剪除或合并词元。

## 奇偶二分软匹配合并与比例注意力修正

```python
def tome_merge_step(tokens, sizes, r):
    """利用奇偶二分软匹配合并最相似的 r 个源词元并同步更新词元覆盖权重。"""
    idx_a = list(range(0, len(tokens), 2))
    idx_b = list(range(1, len(tokens), 2))
    edges = [max((cosine_sim(tokens[a], tokens[b]), a, b) for b in idx_b) for a in idx_a]
    edges.sort(key=lambda item: item[0], reverse=True)
    w_sum = {i: [v * sizes[i] for v in tokens[i]] for i in range(len(tokens))}
    new_s = list(sizes)
    dropped = set()
    for _, a, b in edges[: min(r, len(edges))]:
        w_sum[b] = [u + v for u, v in zip(w_sum[b], w_sum[a])]
        new_s[b] += new_s[a]
        dropped.add(a)
    out_toks = [[v / new_s[i] for v in w_sum[i]] for i in range(len(tokens)) if i not in dropped]
    out_sizes = [new_s[i] for i in range(len(tokens)) if i not in dropped]
    return out_toks, out_sizes
```

奇偶二分单向匹配构造无链冲突星形子图并行合并相似背景词元；后续注意力对数加上 $\log s_j$ 比例偏置即可免重训保持注意力分布一致。
