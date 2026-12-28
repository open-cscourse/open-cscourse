# 多模态模型

## 本节逻辑脉络与核心问题

<!-- 大纲 视觉 Transformer 与对比学习 -->

![](fig/roadmap.svg){width=74%}

连续高维感知信号与离散自回归语言模型存在表征鸿沟。本节依次剖析视觉分块与双塔对比学习、视觉语言高分桥接与音视频接入、扩散 Transformer 以及理解生成统一架构。

## 视觉分块词元化与双塔对比学习矩阵

![](fig/vit_clip.svg){width=73%}

ViT 将图像无重叠切分为 $N = (H W) / P^2$ 个视觉块经线性投影送入全局自注意力，Swin 借循环移位窗口降至线性复杂度；CLIP 与 SigLIP 在单位超球面图文内积矩阵上对齐跨模态语义。

## 双塔温度缩放余弦矩阵与对称 InfoNCE 损失

```python
def clip_symmetric_infonce(img_embs, txt_embs, temperature=0.07):
    """计算双塔图文嵌入在温度缩放余弦相似度矩阵上的对称 InfoNCE 对比损失。"""
    u_norm = [l2_normalize(u) for u in img_embs]
    v_norm = [l2_normalize(v) for v in txt_embs]
    B = len(u_norm)
    sim = [
        [sum(a * b for a, b in zip(u_norm[i], v_norm[j])) / temperature for j in range(B)]
        for i in range(B)
    ]
    loss_i2t = sum(row_cross_entropy_diag(sim[i], i) for i in range(B)) / B
    loss_t2i = sum(
        row_cross_entropy_diag([sim[i][j] for i in range(B)], j) for j in range(B)
    ) / B
    return 0.5 * (loss_i2t + loss_t2i), sim
```

数万级全局大批次在非对角线提供高密度困难负样本，驱动双塔对齐细粒度语义并支持开放词汇零样本迁移。

## 开放词汇零样本分类与成对二元对数损失

::: {.并排 left=48%}
```python
def clip_zeroshot_classify(img_emb, class_txt_embs):
    """通过与各类别提示词文本向量的余弦相似度检索零样本预测类别下标。"""
    u = l2_normalize(img_emb)
    scores = [sum(a * b for a, b in zip(u, l2_normalize(v))) for v in class_txt_embs]
    return max(range(len(scores)), key=lambda k: scores[k]), scores
```

```python
def siglip_pairwise_loss(img_embs, txt_embs, scale=10.0, bias=-10.0):
    """计算免除跨样本全局分母的 SigLIP 成对二元对数损失。"""
    u_norm = [l2_normalize(u) for u in img_embs]
    v_norm = [l2_normalize(v) for v in txt_embs]
    B, total = len(u_norm), 0.0
    for i in range(B):
        for j in range(B):
            z = 1.0 if i == j else -1.0
            dot = sum(a * b for a, b in zip(u_norm[i], v_norm[j]))
            m = -z * (scale * dot + bias)
            total += max(m, 0.0) + math.log1p(math.exp(-abs(m)))
    return total / (B * B)
```
:::

提示词模板实现免微调零样本识别，SigLIP 以成对独立二元损失免除跨卡全局 Softmax 分母同步。

## 视觉语言理解大模型的桥接与动态高分架构

<!-- 大纲 视觉语言模型 -->

![](fig/vlm_arch.svg){width=75%}

模态桥接从早期门控交叉注意力与 Q-Former 查询瓶颈收敛至像素重排配两层 MLP 直接拼接序列；动态切图兼顾高清局部印刷文字细节与全局缩略图宏观构图。

## 任意宽高比动态切图与多模态时空词元扩展

| 模态与机制 | 词元化与压缩方式 | 核心工程收益 |
|---|---|---|
| 动态高清切图加像素重排 | 匹配 $(g_h, g_w)$ 子图加缩略图，$2 \times 2$ 邻块折叠通道 | 单图词元缩减 4 倍至 $(g_h g_w + 1) \times 256$，保留密集文字 |
| 原生分辨率与 M-RoPE | 任意尺寸自然分块打包，通道拆分为 $(t, h, w)$ 旋转子空间 | 无缝统一一维文本、任意宽高比图像与多帧视频坐标 |
| 连续声学与离散 RVQ 音频 | 对数梅尔频谱跨步卷积降采样，或残差向量量化多层码本 | 每秒语音浓缩为 $12.5$ 至 $50$ 帧，分别支撑听觉理解与原生发声 |
| 长视频三维时空输入 | 三维时空小管块、帧间池化与冗余静态背景剪枝 | 配合分组查询及稀疏注意力支撑数十分钟视频跨时段推理 |

多模态输入前端的核心目标是在严控上下文词元总数的前提下保留高维时空关键细节。

## 扩散 Transformer 零初值调制与双流注意力

<!-- 大纲 多模态生成 -->

![](fig/dit_mmdit.svg){width=73%}

DiT 将 VAE 连续潜图分块送入同构 Transformer 展现幂律生成缩放；MMDiT 为文本与视觉潜块保留专属调制和前馈权重，并在同一自注意力矩阵内拼接双向对齐。

## 零初始化自适应层归一化恒等起步机理

```python
def adaln_zero_block(tokens, cond_vec, w_mod, b_mod, sublayer_fn):
    """扩散 Transformer 的零初始化自适应层归一化残差块（adaLN-Zero）。"""
    d = len(tokens[0])
    mod = [sum(w * c for w, c in zip(row, cond_vec)) + b for row, b in zip(w_mod, b_mod)]
    gamma, beta, alpha = mod[:d], mod[d : 2 * d], mod[2 * d : 3 * d]
    modulated = [
        [(1.0 + gamma[k]) * h[k] + beta[k] for k in range(d)]
        for h in (layer_norm_1d(tok) for tok in tokens)
    ]
    sub_out = sublayer_fn(modulated)
    return [[tok[k] + alpha[k] * sub[k] for k in range(d)] for tok, sub in zip(tokens, sub_out)]
```

回归头权重与偏置全零初始化使第 $0$ 步 $\tilde{\gamma}=0, \beta=0, \alpha=0$，残差块严格退化为恒等映射 $h_{\text{out}} = h$，保障超深层条件生成平稳训练。

## 理解与生成一体化的三条前沿技术路线

![](fig/unified_mm.svg){width=72%}

离散视觉码本纯自回归管线极简但受限于量化失真，自回归文本交叉熵加连续潜块流匹配兼顾推理与高保真生成，原生端到端全模态架构消除级联延迟并引出 6.3 模型压缩需求。
