# 多模态模型

自然语言分词器输出的离散子词天然沿着一维序列排列，单个词元即可浓缩高度抽象的语义概念；现实物理世界中的数字图像、连续语音波形与动态视频则驻留在高维连续欧氏空间中，相邻采样点之间存在强烈的局部冗余，单个像素或音频采样点几乎不携带独立语义。若把高维连续信号直接铺平并强行注入 6.2.1 的标准自回归 Transformer，计算复杂度会立刻撞上二次方悬崖。以一张分辨率仅为 $224 \times 224$ 的三通道彩色图像为例，逐像素展平后的序列长度已达 $N = 50176$，单层单个注意力头需要处理 $50176^2 \approx 2.52 \times 10^9$ 个成对相关性得分，仅单头注意力矩阵按 32 位浮点数计就占据约 10.1 GB 存储开销；一旦输入扩展至 $1792 \times 1792$ 的高清双栏论文扫描件（逾 $3.21 \times 10^6$ 个像素）或一段 10 分钟的 16 kHz 连续语音波形（$9.6 \times 10^6$ 个采样点），未经压缩的原始序列便彻底超出现代加速器的显存容量与算力预算。

要在统一的 Transformer 框架下打通物理世界的感知、推理与创造，算法设计必须依次化解四重递进矛盾。第一重矛盾是空间维度压缩，需要把二维图像与三维视频转化为长度可控的一维词元序列，兼顾局部几何拓扑与全图感受野。第二重矛盾是跨模态语义对齐，需要摆脱封闭固定类别表的束缚，将连续视觉表征与开放自然语言投射到同一度量空间。第三重矛盾是高分辨率多模态推理，需要在不损毁细小印刷文字与时空方位的前提下，把视觉与音视频特征高效接入自回归大语言模型。第四重矛盾是理解与生成的统一建模，需要在离散符号因果预测与连续潜空间高保真迭代生成之间弥合目标函数分歧。

## 图像分块词元化与分层视觉骨干

为了在不改动标准 Transformer 主干的前提下消解逐像素展平带来的 $O(N^2)$ 复杂度爆炸，2020 年 Alexey Dosovitskiy 等人提出的视觉变换器（Vision Transformer，简称 ViT，一种将二维图像切分为固定大小无重叠局部子块并线性映射为一维词元序列送入自注意力编码器的视觉骨干架构）确立了“无重叠图像分块即词元”的序列映射准则[^626-dosovitskiy-2021]。

[^626-dosovitskiy-2021]: 视觉变换器 ViT 由 Alexey Dosovitskiy、Lucas Beyer、Alexander Kolesnikov 等人于 2020 年（发表于 ICLR 2021）在论文《An Image is Worth 16x16 Words: Transformers for Image Recognition at Scale》中提出，证明在超大规模图像预训练下纯标准 Transformer 可全面超越深度卷积网络。

设输入二维图像张量为 $X \in \mathbb{R}^{H \times W \times C}$，其中 $(H, W)$ 为像素高度与宽度，$C$ 为通道数。选定边长为 $P$（典型取 16 或 14，整除 $H$ 与 $W$）的正方形网格，把整幅图像切分为互不重叠的局部图像分块，分块总数为

$$N = \frac{H}{P} \times \frac{W}{P} = \frac{H W}{P^2}$$

仍以 $H = W = 224, P = 16$ 为例，五万余个像素被浓缩为 $N = 14 \times 14 = 196$ 个图像分块，单头自注意力矩阵元素数从 $2.52 \times 10^9$ 骤降至 $196^2 = 38416$，计算与访存规模缩减了 $256^2 = 65536$ 倍。将第 $i$ 个形状为 $P \times P \times C$ 的图像分块按行优先拉直为一维向量 $x_p^{(i)} \in \mathbb{R}^{P^2 C}$，再右乘跨分块共享的可学习线性投影矩阵 $E \in \mathbb{R}^{(P^2 C) \times d}$，即映射为 $d$ 维块嵌入向量。在底层算子执行上，无重叠 $P \times P$ 切块乘共享矩阵 $E$ 完全等价于卷积核与步长均为 $P$、输入通道 $C$、输出通道 $d$ 的二维跨步卷积。当输入推广至三维视频片段 $X_{\text{vid}} \in \mathbb{R}^{T_f \times H \times W \times C}$ 时，只需扩展为尺寸 $p_t \times P \times P$ 的三维时空小管块（spatiotemporal tubelet，将连续 $p_t$ 帧的同一 $P \times P$ 局部空间区域打包为单个三维体素块的视频切分单元），经三维跨步卷积即可转化为长度为 $(T_f / p_t)(H / P)(W / P)$ 的时空词元序列。

![视觉变换器将二维图像无重叠切分为局部子块，经共享线性投影与位置编码构造一维词元序列并送入全局自注意力编码器的流程。](fig/vit_patch.svg){width=92%}

如上图所示，标准 ViT 在 $N$ 个块嵌入前端拼接一个可学习的全局汇聚词元 $x_{\text{cls}} \in \mathbb{R}^d$（或省去该词元改用末端全局平均池化）。由于点积自注意力对输入集合的排列顺序具备置换不变性，模型必须在进入首层前逐元素加上位置嵌入矩阵 $E_{\text{pos}} \in \mathbb{R}^{(N + 1) \times d}$ 以注入二维网格几何方位，构造初始序列

$$Z_0 = \left[ x_{\text{cls}};\; x_p^{(1)} E;\; x_p^{(2)} E;\; \dots;\; x_p^{(N)} E \right] + E_{\text{pos}} \in \mathbb{R}^{(N + 1) \times d}$$

随后，$Z_0$ 依次穿过 $L$ 层由前置层归一化（Pre-Layer Normalization，简称 Pre-LN，将层归一化置于子层输入端以稳定深层梯度回传的残差结构）、多头自注意力（multi-head self-attention，简称 MSA，并行在多个投影子空间计算全局成对交互的注意力模块）与多层感知机（multilayer perceptron，简称 MLP，逐词元施加带非线性激活的双层全连接前馈模块）组成的标准编码器层

$$Z'_\ell = \text{MSA}(\text{LN}(Z_{\ell - 1})) + Z_{\ell - 1}, \qquad Z_\ell = \text{MLP}(\text{LN}(Z'_\ell)) + Z'_\ell \quad (\ell = 1, \dots, L)$$

对比 ViT 与 6.1.4 的卷积神经网络（convolutional neural network，简称 CNN，通过局部滑动卷积核与下采样逐层提取局部特征的深度网络），两者的本质差异在于架构内建的归纳偏置（inductive bias，学习算法在未观测样本上泛化时预先固化于网络拓扑中的结构假设）强弱及其随数据规模的缩放规律。CNN 将空间局部性与二维平移等变性硬编码进窄卷积核中，浅层仅感知邻近像素，强先验大幅收缩了假设空间，使残差网络在百万级中小数据集（如含 $1.28 \times 10^6$ 张训练图的 ImageNet-1K）上从零训练时收敛快且不易过拟合。相比之下，ViT 仅在切分 $P \times P$ 子块时保留微弱局部性，进入首层自注意力后任意两分块即可一步直连交互，首层便具备全图动态感受野，二维拓扑完全靠数据驱动习得。在小数据集上缺乏强正则化时 ViT 略逊于同规模 CNN；一旦预训练规模跨入亿级至十亿级图像，人工局部先验反而限制长程关系表达，ViT 则展现出与 6.2.2 语言模型一致的幂律缩放特性，随参数与算力扩展持续刷新识别上限。

面对目标检测与语义分割等高分辨率多尺度密集预测任务，柱状 ViT 的分块数 $N$ 随图像面积成倍增长，二次方项 $O(N^2)$ 再度构成瓶颈。Ze Liu 等人提出的移位窗口变换器（Shifted Window Transformer，简称 Swin Transformer，通过逐级合并相邻分块构建多尺度金字塔并在局部与移位窗口内交替计算注意力的分层视觉架构）为此引入两项改进[^626-liu-2021]。一是分层块合并，从 $4 \times 4$ 细块起步，逐阶段将相邻 $2 \times 2$ 词元拼接并线性降维至 $2 d$ 维，产出原图 $\frac{1}{4}, \frac{1}{8}, \frac{1}{16}, \frac{1}{32}$ 多尺度特征金字塔。二是局部窗口与移位窗口交替注意力，将特征图划分为无重叠的 $M \times M$ 小窗口（常取 $M = 7$），奇数层仅在固定窗口内计算自注意力，使单层复杂度从总块数二次方降至随像素面积严格线性增长

$$\Omega(\text{MSA}_{\text{global}}) = 4 N d^2 + 2 N^2 d, \qquad \Omega(\text{W-MSA}_{\text{window}}) = 4 N d^2 + 2 M^2 N d$$

为打通窗口边界，偶数层将窗口网格沿高宽同步循环平移 $(\lfloor M / 2 \rfloor, \lfloor M / 2 \rfloor)$ 个分块，使相邻旧窗口边缘词元归入同一新窗口交互。此外，在无标注视觉自监督预训练中，Kaiming He 等人提出的掩码自编码器（Masked Autoencoder，简称 MAE，随机遮盖高比例图像块并仅对少量可见块编码以重构缺失像素的自监督预训练框架）随机掩盖 75% 的图像块，仅将 25% 可见块送入重型 ViT 编码器，在节省 3 倍以上编码算力的同时赋予骨干扎实的局部几何与整体语义表征。

[^626-liu-2021]: Swin Transformer 由 Ze Liu、Yutong Lin、Yue Cao 等人于 2021 年（ICCV）提出；掩码自编码器 MAE 由 Kaiming He、Xinlei Chen、Saining Xie 等人于 2022 年（CVPR）提出，分别确立了分层线性复杂度视觉骨干与高掩码率视觉自监督预训练范式。

## 双塔跨模态对比学习与零样本迁移

纯视觉骨干提取的特征向量尚未与自然语言符号建立统一坐标映射。传统分类器依赖人工预定义的 $K$ 类封闭标签表，分类头每列仅对应一个孤立整数编号，既抹去了类别名称间的语义关联，也无法在测试期识别训练表之外的第 $K + 1$ 类新概念。利用互联网上数以十亿计带描述文本的图文配对样本，2021 年 Alec Radford 等人提出对比语言图像预训练（Contrastive Language-Image Pre-training，简称 CLIP，通过拉近配对图文嵌入并推远错配图文嵌入来构建跨模态共享语义空间的双塔对比模型），在 4 亿对网页图文上打通了视觉与语言的度量边界[^626-radford-2021]。

[^626-radford-2021]: CLIP 由 Alec Radford、Jong Wook Kim、Chris Hallacy 等人于 2021 年（ICML）提出；将全局双向 Softmax 对比损失解耦为成对独立二元逻辑回归的 SigLIP 由 Xiaohua Zhai 等人于 2023 年（ICCV）提出，现已成为开源视觉语言模型的标准视觉编码底座。

在双塔架构中，图像编码器 $f_\theta$ 与文本编码器 $g_\phi$ 各自独立前向计算。给定含 $B$ 对真实图文的小批次 $\{(x_i, y_i)\}_{i=1}^B$，双塔分别提取特征并投影至同维共享空间 $\mathbb{R}^{d_e}$，随即施加 $L_2$ 范数归一化，将所有向量约束在单位超球面 $\mathbb{S}^{d_e - 1}$ 上

$$\hat{u}_i = \frac{f_\theta(x_i)}{\|f_\theta(x_i)\|_2} \in \mathbb{R}^{d_e}, \qquad \hat{v}_j = \frac{g_\phi(y_j)}{\|g_\phi(y_j)\|_2} \in \mathbb{R}^{d_e} \quad (i, j \in \{1, \dots, B\})$$

单位向量的内积 $\hat{u}_i^\top \hat{v}_j \in [-1, 1]$ 即为余弦相似度。除以可学习正标量温度系数 $\tau > 0$（参数化为 $\ln(1/\tau)$ 并限制放大上界为 100 以防初期梯度失稳）后，一次矩阵乘法便构造出如下图所示的相似度方阵 $S \in \mathbb{R}^{B \times B}$，其中 $S_{ij} = (\hat{u}_i^\top \hat{v}_j) / \tau$。

![双塔对比学习将图文嵌入归一化至单位超球面构造余弦相似度方阵，分别通过全局双向交叉熵或成对独立二元损失拉近对角正样本。](fig/clip_matrix.svg){width=92%}

方阵主对角线上的 $B$ 项 $S_{ii}$ 对应配对图文正样本，其余 $B^2 - B$ 个非对角项自动充当批内错配负样本。CLIP 沿每一行计算“以图搜文”交叉熵，沿每一列计算“以文搜图”交叉熵，取均值构成对称形式的信息噪声对比估计（InfoNCE，将正样本对从一批噪声负样本中区分出来以最大化互信息下界的对比损失函数）目标

$$\mathcal{L}_{\text{CLIP}} = -\frac{1}{2 B} \sum_{i=1}^B \ln \frac{\exp(\hat{u}_i^\top \hat{v}_i / \tau)}{\sum_{j=1}^B \exp(\hat{u}_i^\top \hat{v}_j / \tau)} - \frac{1}{2 B} \sum_{j=1}^B \ln \frac{\exp(\hat{u}_j^\top \hat{v}_j / \tau)}{\sum_{i=1}^B \exp(\hat{u}_i^\top \hat{v}_j / \tau)}$$

下面的 Python 函数实现了双塔嵌入归一化、温度缩放相似度矩阵构建及行列对称对比损失的数值稳定计算。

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

在上式分母中，全局批大小 $B$ 直接决定负样本密度。批较小时同批图片差异悬殊，模型仅凭背景色彩即可推高对角线概率；唯有将全局批大小拉升至 $B = 32768$ 至 $65536$，批内才会高频涌现外观相近但细部属性或方位有别的困难负样本，迫使双塔对齐细粒度语义。然而在分布式集群上计算全局 $B \times B$ 行列双向 Softmax 分母，每步均需执行跨设备全收集（All-Gather，跨所有计算节点同步广播并汇总局部张量以拼成完整全局张量的集合通信操作），通信流量与方阵显存均随 $B^2$ 急剧攀升。

为消除全局分母同步瓶颈，Xiaohua Zhai 等人提出的 Sigmoid 语言图像预训练（Sigmoid Loss for Language Image Pre-Training，简称 SigLIP，将多分类对比损失拆解为 $B^2$ 个独立成对二元逻辑回归的跨模态对齐方法）令对角正对标签 $z_{ii} = +1$、非对角负对标签 $z_{ij} = -1\ (i \neq j)$，定义损失为

$$\mathcal{L}_{\text{SigLIP}} = \frac{1}{B^2} \sum_{i=1}^B \sum_{j=1}^B \ln\!\left(1 + \exp\!\left(-z_{ij} \left(t \, \hat{u}_i^\top \hat{v}_j + b\right)\right)\right)$$

因负样本占总配对数的 $(B - 1) / B$，SigLIP 引入初值为 $-10$ 的可学习偏置 $b$（对应代码中的 `bias=-10.0` 与缩放因子 `scale=10.0`）在训练起点预先压低预测正概率，避免初期梯度被海量假阳性误差主导而剧烈震荡。各项损失彻底解耦后，各卡仅需环形传递特征块即可分块累加精确梯度。其实现如下。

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

对比预训练完成后，模型无需微调分类头即可执行开放词汇零样本分类（open-vocabulary zero-shot classification，推理期直接以自然语言类别描述文本作为动态分类原型识别未见类别的迁移机制）。用户将任意 $K$ 个类别名填入提示词模板（如 `"A photo of a {class}."` 以贴近图注句式并消解多义词），预先用文本塔编码并缓存 $K$ 个单位原型向量 $\{\hat{v}_{c_k}\}_{k=1}^K$；测试图像经图像塔提取单位向量 $\hat{u}$ 后，检索最大内积项 $\arg\max_k \hat{u}^\top \hat{v}_{c_k}$ 即得预测类别。

```python
def clip_zeroshot_classify(img_emb, class_txt_embs):
    """通过与各类别提示词文本向量的余弦相似度检索零样本预测类别下标。"""
    u = l2_normalize(img_emb)
    scores = [sum(a * b for a, b in zip(u, l2_normalize(v))) for v in class_txt_embs]
    return max(range(len(scores)), key=lambda k: scores[k]), scores
```

## 视觉语言模型的模态桥接与高分时空扩展

双塔模型将整幅图与整段文本各自压缩为单一向量，缺乏词元级深层交互与自回归解码器，无法胜任“解析财报拐点成因”或“将手写公式转为程序”等复杂多步推理。现代视觉语言模型（vision-language model，简称 VLM，将视觉编码器输出的空间特征序列经模态连接器注入自回归大语言模型以统一执行看图理解与推理的多模态架构）保留视觉编码器池化前的空间块特征序列 $Z_{\text{vis}} \in \mathbb{R}^{N_v \times d_v}$，将其映射进隐藏维为 $d_{\text{LLM}}$ 的语言模型，连接器演进经历了如下图所示的三类拓扑[^626-liu-2023]。

[^626-liu-2023]: 层间门控交叉注意力架构 Flamingo 由 Jean-Baptiste Alayrac 等人于 2022 年（NeurIPS）提出；查询变换瓶颈架构 BLIP-2 由 Junnan Li 等人于 2023 年（ICML）提出；采用轻量 MLP 投影直接拼接序列并开展视觉指令微调的 LLaVA 由 Haotian Liu 等人于 2023 年（NeurIPS）提出，动态高分切图与像素重排详见 LLaVA-NeXT 与 InternVL 技术报告（2024 年）。

![视觉语言模型从层间门控交叉注意力与查询变换瓶颈向像素重排配轻量多层感知机直接拼接序列演进的三类桥接拓扑。](fig/vlm_bridge.svg){width=92%}

第一类是以 Flamingo 为代表的层间门控交叉注意力路线。它先用感知重采样器（Perceiver Resampler，借固定数量可学习潜查询将任意帧数的视觉块浓缩为定长摘要词元的交叉注意力模块）提取如 64 个定长视觉摘要，再于冻结语言模型各层间插入以文本为查询、视觉摘要为键值的交叉注意力层，并在残差支路乘以零初值门控 $\tanh(\alpha)$，确保训练第 0 步精确等价于原语言模型。第二类是以 BLIP-2 为代表的查询变换瓶颈路线，在冻结 ViT 与冻结语言模型间设置查询变换器（Querying Transformer，简称 Q-Former，用如 32 个可学习查询向量萃取文本相关低维视觉前缀的瓶颈桥接模块）；该强瓶颈虽把单图词元压至几十个，却极易丢失细粒度坐标与密集字符，难以支撑高精度光学字符识别（optical character recognition，简称 OCR，从图像像素中定位并转录印刷或手写字符序列的文本识别任务）。

第三类是以 LLaVA、InternVL 与 Qwen-VL 为代表的轻量 MLP 直接拼接路线，也是当前广泛收敛的主流范式。受益于 6.2.3 的分组查询注意力与分块注意力核函数大幅提升了长序列吞吐，模型仅用两层 MLP 将视觉块直接投影为 $\tilde{Z}_{\text{vis}} \in \mathbb{R}^{N_v \times d_{\text{LLM}}}$，与文本嵌入拼接为统一流 $[\tilde{Z}_{\text{vis}};\; E_{\text{text}}]$ 送入仅解码器语言模型，靠全层因果自注意力实现无损融合并维持推理算子同构。训练通常分三步：先冻结双端主干仅在海量图文对上预训练投影器对齐坐标系；再解冻主干在多轮视觉问答、图表解析与指代定位数据上做监督指令微调（衔接 6.2.4）；最后借偏好数据做直接偏好优化或可验证推理强化学习（衔接 6.2.5），抑制脱离图像像素凭语言惯性臆造物体的视觉幻觉。

面对宽幅财报或手机长截图，把图像强制缩放为 $224 \times 224$ 低分辨率方图会令细小文字畸变模糊；若直接把单张 ViT 分辨率拉大至 $1792 \times 1792$（$P = 14$），单图词元数又会增长至 $16384$，令激活显存急剧膨胀。为在不改动基准 ViT 的前提下兼容任意宽高比高清输入并严控词元数，主流模型普遍结合如下图所示的动态高分辨率切图（dynamic high-resolution tiling，简称 AnyRes，按原图宽高比自适应匹配最优网格切出高清局部子图并附加全局缩略图的分块机制）与无参数像素重排（pixel unshuffle，将二维网格上相邻 $r \times r$ 个词元向量沿通道折叠以实现 $r^2$ 倍序列无损压缩的空间转通道操作，代码中记作 `PixelUnshuffle`）。

![动态高分辨率切图将原图拆分为匹配宽高比的局部高清子图与全局缩略图，经共享视觉编码与像素重排四倍压缩后拼接文本送入语言模型。](fig/anyres_vlm.svg){width=92%}

设基准 ViT 输入边长 $S = 448$、分块 $P = 14$，单张子图输出 $32 \times 32 = 1024$ 个原始视觉块。进入 MLP 前施加 $2 \times 2$ 像素重排将相邻 4 个块向量折叠为 $4 d_v$ 维宽向量，单块词元数即无损压缩 4 倍至 `tokens_per_tile=256`。分块与像素重排折叠实现如下。

```python
def vit_patchify_and_unshuffle(image, patch_size, merge_factor=2):
    """将 HxWxC 图像切分为 PxP 视觉块序列，并用像素重排做 r^2 倍词元压缩。"""
    H, W, C = len(image), len(image[0]), len(image[0][0])
    gh, gw = H // patch_size, W // patch_size
    vit_tokens = []
    for br in range(gh):
        for bc in range(gw):
            patch_vec = [
                image[br * patch_size + dr][bc * patch_size + dc][ch]
                for dr in range(patch_size)
                for dc in range(patch_size)
                for ch in range(C)
            ]
            vit_tokens.append(patch_vec)
    # 空间相邻 merge_factor x merge_factor 个视觉块折叠通道，词元数缩减为 1 / merge_factor^2
    merged_tokens = []
    for mr in range(0, gh, merge_factor):
        for mc in range(0, gw, merge_factor):
            merged = []
            for sr in range(merge_factor):
                for sc in range(merge_factor):
                    merged.extend(vit_tokens[(mr + sr) * gw + (mc + sc)])
            merged_tokens.append(merged)
    return vit_tokens, merged_tokens
```

动态切图给定最大子图上限 $G_{\max}$（如 6 或 12），枚举满足 $1 \le g_h \times g_w \le G_{\max}$ 的候选网格，按保持原图宽高比的最大等比缩放核算真实像素覆盖面积并惩罚黑边填充，将原图切分为最优 $g_h^\star \times g_w^\star$ 张高清子图并行编码，同时附加 1 张 $S \times S$ 降采样全局缩略图提供跨块宏观构图。例如 $448 \times 1792$ 宽幅报表匹配为 $(1, 4)$ 网格加 1 张缩略图，总视觉词元数仅为 $(1 \times 4 + 1) \times 256 = 1280$ 个，不足暴力放大方案的十分之一却完整保留了报表字迹清晰度。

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

另一条并行方案是以 NaViT 与 Qwen2-VL 为代表的原生可变分辨率架构[^626-dehghani-2023]，取消固定子图画框直接按 $P \times P$ 自然切分任意尺寸原图并打包训练，在语言主干引入多模态旋转位置编码（multimodal rotary position embedding，简称 M-RoPE，将注意力头通道拆分为时间、高度与宽度三个正交旋转子空间以统一表征一维文本与多维时空坐标的位置编码机制）：处理一维文本时令 $t = h = w = i$ 精确退化为标准一维旋转位置编码，处理图像时固定 $t$ 赋予二维坐标 $(h, w)$，处理视频时令 $t$ 随帧推进。该词元化框架亦直接覆盖音频与长视频：16 kHz 语音波形在听觉理解侧先提取每秒 100 帧的对数梅尔频谱图（log-Mel spectrogram，模拟人耳非线性频率感知的短时帧级频带对数能量矩阵），经音频编码器与跨步卷积降采样为每秒 12.5 至 25 个连续声学词元；在语音合成侧则经残差向量量化（residual vector quantization，简称 RVQ，借多级串联码本逐层量化残差向量以高精度离散化连续声学潜特征的神经音频编解码方法）转化为多层离散码本下标。对于 10 分钟长视频（每秒抽 2 帧即达 1200 帧），前端联合三维时空小管块、帧间池化与静态背景词元剪枝将单帧压至 16 至 64 个词元，后端配合分组查询及稀疏注意力完成跨时段推理。

[^626-dehghani-2023]: 原生可变分辨率视觉编码与序列打包架构 NaViT 由 Mostafa Dehghani 等人于 2023 年（NeurIPS）提出；结合原生动态分辨率与时间、高度、宽度三维旋转位置编码 M-RoPE 的统一时空接入机制详见 Qwen2-VL 技术报告（2024 年）。

## 扩散 Transformer 与双流多模态条件生成

逆向的多模态条件生成任务要求依照复杂文本描述合成高保真图像或物理运动自洽的视频。回顾 6.1.6，潜空间扩散与直线流匹配模型先借预训练变分自编码器（variational autoencoder，简称 VAE，将高维像素图像压缩为低维连续潜分布张量并支持解码还原像素空间的生成式自编码网络）做 8 倍空间下采样得到连续潜张量 $z_0 \in \mathbb{R}^{h \times w \times c}$，再训练骨干网络 $v_\theta(z_t, t, c_{\text{txt}})$ 预测去噪噪声或速度场。早期异构卷积 U-Net 向数十亿参数扩展时画质增益趋缓且难以统一扩展至三维视频；2023 年 William Peebles 与 Saining Xie 提出扩散变换器（Diffusion Transformer，简称 DiT，将带噪连续潜特征图切分为细粒度潜块词元并在同构自注意力骨干上迭代预测去噪或流匹配速度场的生成架构），按边长 $p = 2$ 将潜张量切分为 $N_z = (h / p)(w / p)$ 个潜块词元，证实生成画质的弗雷歇距离（Fréchet Inception Distance，简称 FID，衡量生成图像集与真实图像集深层特征分布均值与协方差距离的画质指标，越低越真实）随单步前向浮点运算量呈清晰幂律下降[^626-peebles-2023]。

[^626-peebles-2023]: 扩散变换器 DiT 与零初始化自适应层归一化 adaLN-Zero 由 William Peebles 与 Saining Xie 于 2023 年（ICCV）提出；面向复杂长句文生图的双流多模态扩散变换器 MMDiT 与直线流匹配缩放设计由 Patrick Esser 等人于 2024 年（ICML，即 Stable Diffusion 3）确立。

在 DiT 内部注入扩散时间步 $t$ 与条件嵌入 $c$ 最轻量且画质最优的结构是零初始化自适应层归一化（adaptive layer normalization zero，简称 adaLN-Zero，由条件向量动态回归层归一化缩放平移系数与全零初值残差门控系数的条件调制模块），其回路如下图所示。

![扩散变换器的零初始化自适应层归一化回路通过全零初始化回归层截断初始残差支路，使整座深层网络在训练起点精确退化为恒等映射。](fig/adaln_zero.svg){width=92%}

adaLN-Zero 移除层归一化的静态仿射参数，改由条件和向量 $y = \text{Emb}(t) + \text{Emb}(c)$ 经线性回归层动态预测归一化相对缩放偏移 $\tilde{\gamma}(y)$、平移 $\beta(y)$ 以及残差相加前的门控向量 $\alpha(y)$，子层更新方程为

$$h_{\text{out}} = h + \alpha(y) \odot f\!\left(\left(\mathbf{1} + \tilde{\gamma}(y)\right) \odot \text{LN}(h) + \beta(y)\right)$$

将该回归线性层的权重 $W_{\text{mod}}$ 与偏置 $b_{\text{mod}}$ 在训练起点全部显式初始化为 0 后，第 0 步恒有 $\tilde{\gamma} = \mathbf{0}, \beta = \mathbf{0}, \alpha = \mathbf{0}$，残差支路被全零门控精确截断，整座数十层 DiT 在起点严格退化为无损恒等映射 $h_{\text{out}} = h$，保障超深层条件生成平稳收敛。其实现如下。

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

面向包含多主体空间绑定与画面文字渲染的复杂长句文生图及文生视频（如 Stable Diffusion 3、Flux、Sora 与 Wan 系列），生成骨干进一步演进为如下图所示的多模态扩散变换器（Multimodal Diffusion Transformer，简称 MMDiT，为离散文本流与连续视觉潜块流分别维护独立调制及前馈参数并在同一自注意力层拼接序列做双向对齐的双流生成架构）。

![多模态扩散变换器为离散文本流与连续视觉潜块流保留各自独立的调制及前馈参数，并在自注意力层沿序列维拼接执行同层双向对齐。](fig/mmdit_dual.svg){width=92%}

由于离散文本语义特征与连续带噪图像（或经因果三维 VAE 时空压缩的视频潜块）统计分布高度异构，MMDiT 采取“参数双流解耦、注意力同层合一”拓扑：文本流与视觉潜块流各自拥有独立的 adaLN-Zero 调制层、独立的查询键值投影与专属门控前馈层；在自注意力步则沿序列维拼接 $[Q_t;\; Q_z]$、$[K_t;\; K_z]$ 与 $[V_t;\; V_z]$ 执行一次无掩码双向联合自注意力，再拆回双流独立更新，使局部视觉区域与长提示词修饰语在每一层双向动态对齐。

## 多模态理解与生成的一体化架构演进

当感知理解侧的 VLM 与条件生成侧的 MMDiT 双双收敛至 Transformer 骨干后，在单一基础模型内部统一跨模态理解、逻辑推理与高保真生成成为前沿演进焦点，目前形成如下图所示的三类代表性架构范式[^626-zhou-2024]。

[^626-zhou-2024]: 离散视觉码本纯自回归统一路线代表工作包括 Chameleon Team（2024 年）与 Emu3（Xinlong Wang 等，2024 年）；在同一共享骨干内结合自回归交叉熵与连续潜块流匹配的混合路线代表工作为 Transfusion（Chunting Zhou 等，2024 年）及解耦理解与生成双视觉编码器的 Janus（Chengyue Wu 等，2024 年）。

![多模态理解与生成一体化的离散码本纯自回归、混合掩码连续流匹配与统一时间轴原生流式全模态三类架构范式对比。](fig/unified_mm.svg){width=92%}

第一类是以 Chameleon 与 Emu3 为代表的离散视觉码本纯自回归路线。它借助向量量化变分自编码器（vector quantized variational autoencoder，简称 VQ-VAE，将连续局部图像特征替换为有限码本中最近邻离散整数下标的视觉分词网络）把图像块映射为离散视觉码字，与文本词表及 RVQ 语音码字并入单一离散词表，全程仅靠下三角因果掩码与下一词元交叉熵统一训练理解与生成。该路线架构极简，但受制于有损向量量化对微小文字及纹理的高频截断，且生成一张 8 倍下采样的 $512 \times 512$ 图像需串行自回归解码 $64 \times 64 = 4096$ 步。

第二类是以 Transfusion、Show-o 与 Janus 为代表的自回归加连续流匹配混合路线。Transfusion 在同一共享 Transformer 内施加混合注意力掩码：离散文本段采用下三角因果掩码与交叉熵损失；遇到图像起始边界词元后，一次性填入整幅图的连续带噪 VAE 潜块并切换为块内双向注意力，迭代 20 至 50 步优化直线流匹配速度场损失，兼顾严密语言推理与高保真并行生成。针对理解偏好高层语义抽象而生成依赖低层高频纹理的表征冲突，Janus 进一步在共享主干前端解耦理解侧语义视觉编码器与生成侧潜空间编码器，消除了单编码器多任务折中损耗。

第三类是以 GPT-4o、Gemini 与 Qwen2.5-Omni 为代表的原生端到端流式全模态路线。传统“语音识别、文本推理、语音合成”三级串行级联不仅首字延迟长达数秒，更在转写文本时丢失了说话人语速、情绪起伏与副语言声学线索。原生全模态架构将流式视频帧、连续声学特征与文本按固定物理时间片交错排布在统一时间轴上汇入主干；以“思考者与发声者”双模块协同的 Qwen2.5-Omni 为例，主干持续开展跨模态推理并输出文本流与高层隐藏态，轻量声学解码头同步流式预测多层 RVQ 语音码字合成情感语音，达成低延迟可随时打断的自然交互。

至此，6.2“大模型算法”从 Transformer 基础结构、预训练缩放、高效注意力与混合专家、微调、偏好对齐与强化学习推理一路演进至全模态理解生成统一底座。与此同时，高清多图与长视频对话动辄产生数万至数十万多模态词元，高分辨率流匹配合成更需百亿参数骨干连续迭代数十步稠密运算，给云端服务与边缘端侧部署带来严峻的显存带宽与能耗挑战；如何在保持模型智能品质的前提下通过低比特量化、剪枝蒸馏与轻量化架构设计大幅削减开销，正是下一节 6.3“模型压缩与高效模型”即将展开的主题。

## 参考来源

| 来源 | 文献或技术报告 | 核心对应内容 |
|---|---|---|
| ICLR 2021 | Alexey Dosovitskiy, Lucas Beyer, Alexander Kolesnikov, et al., *An Image is Worth 16x16 Words: Transformers for Image Recognition at Scale* | 图像无重叠分块线性投影词元化、ViT 全局自注意力架构以及卷积网络与视觉变换器跨数据规模的归纳偏置缩放规律 |
| ICCV 2021 / CVPR 2022 | Ze Liu et al., *Swin Transformer: Hierarchical Vision Transformer using Shifted Windows*; Kaiming He et al., *Masked Autoencoders Are Scalable Vision Learners* | 分层块合并多尺度特征金字塔、局部与循环移位窗口线性复杂度自注意力以及高掩码率视觉自监督预训练 |
| ICML 2021 / ICCV 2023 | Alec Radford et al., *Learning Transferable Visual Models From Natural Language Supervision*; Xiaohua Zhai et al., *Sigmoid Loss for Language Image Pre-Training* | 双塔跨模态对比学习 CLIP 对称 InfoNCE 损失、开放词汇提示词零样本分类以及免除全局分母同步的 SigLIP 成对二元损失 |
| NeurIPS 2022–2023 / ICML 2023 | Jean-Baptiste Alayrac et al., *Flamingo*; Junnan Li et al., *BLIP-2*; Haotian Liu et al., *Visual Instruction Tuning* (LLaVA); *InternVL* & *Qwen2-VL* Technical Reports (2024) | 视觉语言模型三类桥接器演进、动态高分辨率网格切图、像素重排四倍词元压缩以及多模态三维旋转位置编码 M-RoPE |
| ICCV 2023 / ICML 2024 | William Peebles and Saining Xie, *Scalable Diffusion Models with Transformers*; Patrick Esser et al., *Scaling Rectified Flow Transformers for High-Resolution Image Synthesis* | 扩散变换器 DiT 潜空间分块幂律缩放、adaLN-Zero 零初始化恒等起步调制以及 MMDiT 参数双流解耦与序列维联合自注意力 |
| arXiv 2024–2025 | Chameleon Team, *Chameleon*; Chunting Zhou et al., *Transfusion: Predict the Next Token and Diffuse Images with One Multi-Modal Model*; Chengyue Wu et al., *Janus*; *Qwen2.5-Omni* Technical Report | 离散视觉码本纯自回归、混合注意力掩码自回归加连续流匹配以及统一时间轴原生流式音视频全模态架构 |
