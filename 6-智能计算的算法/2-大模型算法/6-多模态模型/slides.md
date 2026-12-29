# 多模态模型

## 视觉分块词元化与分层窗口注意力
<!-- 大纲 视觉 Transformer 与对比学习 -->

![](fig/vit_patch.svg){width=64%}

- 视觉变换器将 $H \times W \times C$ 图像无重叠切分为 $N = H W / P^2$ 个子块并线性投影为一维词元序列，使首层自注意力即具备覆盖全图的全局感受野。
- 卷积网络依托强局部归纳偏置在中小数据集上收敛更快，而视觉变换器在亿级以上图像预训练下展现出持续推高上限的幂律缩放规律。
- 移位窗口变换器通过逐级合并相邻词元并在局部与循环移位窗口内交替计算注意力，将单层复杂度从块数二次方降至随像素面积线性增长的 $O(M^2 N)$。

## 双塔跨模态对比学习与相似度矩阵

![](fig/clip_matrix.svg){width=64%}

- 图像塔与文本塔各自独立提取全局表征并经 $L_2$ 范数归一化投射至单位超球面，通过一次矩阵乘法构造温度缩放余弦相似度方阵 $S_{ij} = (\hat{u}_i^\top \hat{v}_j) / \tau$。
- 方阵主对角线上的 $B$ 个元素对应真实配对的图文正样本，其余 $B^2 - B$ 个非对角元素自动充当批内错配负样本。
- 将全局批大小扩展至 $32768$ 至 $65536$ 可在批内高频涌现外观相近的困难负样本，迫使双塔编码器对齐物体细粒度属性与空间方位。

## 对称 InfoNCE 对比损失的计算实现

::: {.并排 left=55%}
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

- 行方向交叉熵优化以图搜文的检索分布，列方向交叉熵优化以文搜图的检索分布，两者取平均构成对称对比目标。
- 可学习温度系数控制分布锐度，并在训练中限制放大倍数上界以防早期梯度幅值失稳。
- 全局行列 Softmax 分母要求分布式集群每步执行跨设备全收集汇总嵌入向量，通信与显存开销随 $B^2$ 增长。
:::

## 成对二元损失解耦与开放词汇零样本分类

::: {.并排 left=55%}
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

```python
def clip_zeroshot_classify(img_emb, class_txt_embs):
    """通过与各类别提示词文本向量的余弦相似度检索零样本预测类别下标。"""
    u = l2_normalize(img_emb)
    scores = [sum(a * b for a, b in zip(u, l2_normalize(v))) for v in class_txt_embs]
    return max(range(len(scores)), key=lambda k: scores[k]), scores
```

- 成对二元损失引入负初始偏置压低起点假阳性梯度，彻底免除跨卡全局分母同步。
- 提示词模板预先编码开放类别为文本原型向量，借最大余弦内积实现免微调零样本识别。
:::

## 视觉语言理解大模型的三类桥接演进
<!-- 大纲 视觉语言模型 -->

![](fig/vlm_bridge.svg){width=64%}

- 层间门控交叉注意力架构在冻结语言模型层间插入交叉注意力支路，利用零初值 $\tanh(\alpha)$ 门控保障训练起点精确等价于原语言模型。
- 查询变换瓶颈架构利用少量可学习查询向量将单幅图像浓缩为数十个前缀词元，虽显著节省上下文开销，却易丢失密集印刷文字与精确空间坐标。
- 像素重排配合两层多层感知机直接拼接序列的路线完整保留空间块特征，依托全层因果自注意力达成深层图文融合并保持推理引擎算子同构。

## 动态高分辨率切图与多模态时空扩展

![](fig/anyres_vlm.svg){width=64%}

- 动态高分辨率切图按原图宽高比匹配最优 $(g_h, g_w)$ 局部高清子图并附加 1 张全局缩略图，兼顾细小文字清晰度与跨子图宏观构图。
- 无参数像素重排将相邻 $2 \times 2$ 视觉块沿通道折叠使单块词元数从 $1024$ 无损缩减 4 倍至 $256$，总视觉词元数控制在 $(g_h g_w + 1) \times 256$。
- 原生分辨率路线进一步结合时间、高度、宽度三维旋转位置编码，并与对数梅尔连续声学词元、残差向量量化离散音频码本及三维视频小管块统一接入序列。

## 最优动态切图网格匹配与词元核算实现

::: {.并排 left=55%}
```python
def select_best_dynamic_grid(height, width, tile_size=448, max_tiles=6, tokens_per_tile=256):
    """为任意宽高比高分辨率图像匹配有效覆盖最高且填充浪费最少的动态切图网格。"""
    best_key = None
    best_grid = (1, 1)
    for gh in range(1, max_tiles + 1):
        for gw in range(1, max_tiles + 1):
            if gh * gw > max_tiles:
                continue
            canvas_h, canvas_w = gh * tile_size, gw * tile_size
            scale = min(canvas_h / height, canvas_w / width)
            scaled_h, scaled_w = height * scale, width * scale
            # 超过原图真实分辨率的放大不计入新增有效信息，同时惩罚黑边填充面积
            eff_area = min(scaled_h, height) * min(scaled_w, width)
            pad_area = canvas_h * canvas_w - scaled_h * scaled_w
            cand_key = (round(eff_area, 4), -round(pad_area, 4))
            if best_key is None or cand_key > best_key:
                best_key = cand_key
                best_grid = (gh, gw)
    gh, gw = best_grid
    # 总视觉词元数包含 gh * gw 张局部高分辨率子图与 1 张全局缩略图
    total_visual_tokens = (gh * gw + 1) * tokens_per_tile
    return gh, gw, total_visual_tokens
```

- 网格评分优先最大化原图真实像素覆盖面积，超出原始分辨率的无效插值放大不重复计分。
- 在有效覆盖面积并列最高时，算法选取黑边填充面积最小的候选画布以消除宽高比浪费。
- 以 $448 \times 1792$ 宽幅报表为例，算法匹配 $(1, 4)$ 网格加 1 张缩略图，仅用 $1280$ 个词元即保留全图印刷细节。
:::

## 扩散变换器与零初始化自适应层归一化
<!-- 大纲 多模态生成 -->

![](fig/adaln_zero.svg){width=64%}

- 扩散变换器将经变分自编码器 8 倍下采样的连续带噪潜图按小步长切分为潜块词元，使生成画质指标随前向浮点运算量呈幂律提升。
- 零初始化自适应层归一化由时间步与条件和向量动态回归通道缩放偏移 $\tilde{\gamma}$、平移 $\beta$ 以及残差门控向量 $\alpha$。
- 回归线性层权重与偏置全零初始化确保第 0 步恒输出全零调制量，截断残差支路使整座深层生成网络在起点严格退化为无损恒等映射。

## 零初始化调制残差块的代码实现

::: {.并排 left=55%}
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

- 无参数层归一化先将每个潜块词元标准化为零均值与单位方差，再按 $(1 + \tilde{\gamma}) \odot \text{LN}(h) + \beta$ 施加条件仿射调制。
- 同一回归头一次前向拆分出 $3 d$ 维调制参数，几乎不增加主干浮点运算负担。
- 随着反向传播推进，门控向量 $\alpha$ 从零平滑打开，逐层注入细粒度时间步与文本语义引导。
:::

## 多模态扩散变换器的双流联合自注意力

![](fig/mmdit_dual.svg){width=64%}

- 离散文本语义嵌入与连续图像或三维视频潜块在数值尺度及频谱分布上高度异构，各自保留独立的调制层、查询键值投影与门控前馈权重。
- 在自注意力层内部，模型将两路查询、键、值沿序列维拼接为 $[Q_t; Q_z]$、$[K_t; K_z]$ 与 $[V_t; V_z]$，执行一次无掩码双向联合自注意力。
- 双向同层对齐令局部画面区域能精确绑定长提示词中的空间修饰与拼写字符，同时让文本表征实时感知去噪画面的空间构图演化。

## 多模态理解与生成的一体化架构演进

![](fig/unified_mm.svg){width=64%}

- 离散视觉码本纯自回归路线将图像量化为词表整数下标统一训练，架构极简但受制于高频量化损耗与数千步串行采样延迟。
- 自回归加连续流匹配混合路线在共享骨干内对文本段用因果掩码算交叉熵、对连续图像潜块用双向注意算流匹配速度场，兼顾严密推理与高保真生成。
- 原生流式全模态路线在统一时间轴交错汇入音视频与文本并并发解码多层语音码字，消除级联转写延迟并引出 6.3 模型压缩与高效部署需求。
