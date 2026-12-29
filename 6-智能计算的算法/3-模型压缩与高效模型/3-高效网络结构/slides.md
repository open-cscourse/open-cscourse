# 高效网络结构

## 深度可分离卷积的空间与通道解耦
<!-- 大纲 轻量卷积与倒置残差 -->

![](fig/depthwise_separable.svg){width=64%}

- 事后剪枝与量化受限于重型骨干拓扑，而单纯削减理论乘加量若导致算术强度跌落与片外访存膨胀，真机推理延迟反而难以降低。
- MobileNetV1 将多通道卷积拆解为单通道空间滤波与 $1 \times 1$ 逐点通道投影，将参数与乘加量压缩至标准卷积的 $\frac{1}{C_{\text{out}}} + \frac{1}{K^2}$。

## 倒置残差线性瓶颈与通用倒置瓶颈

![](fig/inverted_residual.svg){width=64%}

- MobileNetV2 先按倍率 $t$ 升维至高维空间施加 ReLU6 并做逐通道滤波，降回窄瓶颈 $C$ 时保持纯线性输出，避免负半轴截断损毁低维兴趣流形。
- 窄瓶颈跨块残差将片外驻留激活内存缩减为 $\frac{1}{t}$；MobileNetV4 进一步用升维前后的双可选深度卷积槽位平衡矩阵 NPU 算术强度。

## 轻量卷积参数量与乘加量核算

::: {.并排 left=43%}
| 模块（$56 \times 56, K=3$） | 参数量 | 乘加量 |
|---|---|---|
| 标准卷积（64 维） | 36864 | $1.16 \times 10^8$ |
| 深度可分离（64 维） | 4672 | $1.47 \times 10^7$ |
| 倒置残差（24 升 144） | 8208 | $2.57 \times 10^7$ |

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
:::

深度可分离卷积将算力压缩近 8 倍，倒置残差进一步将跨块驻留的窄瓶颈激活内存削减 $62.5\%$。

## 分组卷积通道混洗与硬件访存准则
<!-- 大纲 通道混洗与结构重参数化 -->

![](fig/channel_shuffle_mem.svg){width=64%}

- 通道混洗将 $(G, M)$ 通道维转置为 $(M, G)$ 后展平，无需附加参数与乘加运算即可消除连续分组卷积的跨组信息隔绝。
- ShuffleNetV2 证明固定乘加量 $B$ 下进出等宽 $C_1 = C_2$ 可令访存代价取下界 $2\sqrt{H W B} + \frac{B}{H W}$，并通过通道二分切分消除分支碎片与残差逐元素加。

## 无参数通道混洗跨组交换实现

::: {.并排 left=43%}
| 设计项 | 访存与特征效应 |
|---|---|
| 连续分组卷积 | 各组隔绝于单一源组 |
| $(G, M) \to (M, G)$ | 新组均匀含全部 $G$ 组 |
| 等宽 $C_1 = C_2$ | 最小访存 $2\sqrt{H W B} + \frac{B}{H W}$ |
| 增大组数 $G$ | 访存按 $2\sqrt{H W B G}$ 膨胀 |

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
:::

通道混洗凭纯下标转置打通跨组特征，而过大分组数 $G$ 会令特征图片外访存随 $\sqrt{G}$ 单调增长。

## 训练多分支向推理单路的结构重参数化

![](fig/repvgg_reparam.svg){width=64%}

- 训练期并行叠加 $3 \times 3$、$1 \times 1$ 与恒等映射三路分支配批归一化，相当于隐式子网络集成，可有效平滑损失曲面并加速梯度收敛。
- 推理导出期利用外部 ReLU 之前的纯线性性质，经批归一化折叠、$1 \times 1$ 与单位核四周补零及逐元素相加，零误差合并为单一密集 $3 \times 3$ 卷积。

## 三分支卷积核离线等价合并实现

::: {.并排 left=43%}
| 训练态支路 | 推理态合并位置 |
|---|---|
| $3 \times 3$ 卷积 + BN | 全部 9 个空间核坐标 |
| $1 \times 1$ 卷积 + BN | 补零加至中心 $(1, 1)$ |
| 恒等映射 + BN | 对角元加至中心 $(1, 1)$ |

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

三路线性核与偏置离线合成为单一密集 $3 \times 3$ 卷积，双精度误差小于 $10^{-14}$ 且省去多分支激活驻留。

## 深度宽度分辨率协同的三维复合缩放
<!-- 大纲 复合缩放与混合视觉骨干 -->

![](fig/compound_scaling.svg){width=64%}

- 更高输入分辨率需要更深网络扩大感受野并加宽通道容纳细粒度纹理，孤立放大任意单一维度都会因结构失配而迅速遭遇精度饱和。
- EfficientNet 通过单一复合系数 $\phi$ 同步按幂次放大深度 $d = \alpha^\phi$、宽度 $w = \beta^\phi$ 与空间分辨率 $r = \gamma^\phi$，持续推高准确率与算力的帕累托前沿。

## 复合缩放算力预算核算与融合瓶颈演进

::: {.并排 left=43%}
| 缩放维度 | 倍率公式 | 算力贡献 |
|---|---|---|
| 网络深度 | $d = 1.2^\phi$ | 线性阶 $d$ |
| 通道宽度 | $w = 1.1^\phi$ | 平方阶 $w^2$ |
| 输入分辨率 | $r = 1.15^\phi$ | 平方阶 $r^2$ |
| 整网总算力 | $1.92^\phi \approx 2^\phi$ | 每步翻倍 |

```python
def compound_scale_cost(phi, alpha=1.2, beta=1.1, gamma=1.15):
    """按复合缩放系数 phi 计算网络深度、宽度、分辨率倍率与相对算力倍率。"""
    depth_mul = alpha ** phi
    width_mul = beta ** phi
    res_mul = gamma ** phi
    flops_mul = depth_mul * (width_mul ** 2) * (res_mul ** 2)
    return {"d": depth_mul, "w": width_mul, "r": res_mul, "flops_mul": flops_mul}
```
:::

复合缩放按固定幂次协同放大三维结构；EfficientNetV2 在浅层改用密集融合瓶颈将训练速度提高 5 至 11 倍。

## 卷积与视觉自注意力分阶段混合金字塔

![](fig/hybrid_conv_vit.svg){width=64%}

- 四阶段混合骨干在浅层 $\frac{H}{4}$ 与 $\frac{H}{8}$ 高分辨率阶段采用轻量或重参数化卷积注入平移等变偏置并下采样，仅在深层紧凑网格启用自注意力。
- MobileViTv2 的可分离自注意力通过一维归一化权重归约出唯一全局上下文向量 $c_{\text{ctx}} \in \mathbb{R}^D$ 并做逐元素门控广播乘，将复杂度严格降至线性阶 $O(N D)$。

## 推理期奇偶二分软匹配动态词元合并
<!-- 大纲 动态词元稀疏与合并 -->

![](fig/tome_bipartite.svg){width=64%}

- 自然图像存在大量平滑背景空间冗余，ToMe 直接复用自注意力键向量的余弦相似度，在推理期逐层合并相似词元而无需任何微调重训。
- 奇偶二分软匹配仅允许偶数源集合 $A$ 向奇数目标集合 $B$ 引出单向最高相似度边，保证保留的前 $r$ 条边构成无多跳链冲突的星形子图。

## 二分软匹配合并与比例注意力修正实现

::: {.并排 left=43%}
| 阶段 | 并行操作与性质 |
|---|---|
| 奇偶划集 | 偶集 $A$ 与奇集 $B$ 配对减半 |
| 单向寻优 | 每个 $a \in A$ 指向最相似 $b \in B$ |
| 星形合并 | 取前 $r$ 边按权重 $s$ 加权平均 |
| 比例偏置 | 对数加 $\log s_j$ 保持概率守恒 |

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
:::

奇偶单向星形匹配避免多跳链式冲突，配合 $\log s_j$ 对数偏置即可免重训将视觉推理吞吐提升约 2 倍。
