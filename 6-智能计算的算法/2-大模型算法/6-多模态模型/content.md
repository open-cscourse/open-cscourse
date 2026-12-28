# 多模态模型

在 6.2.1 至 6.2.5 中，我们围绕离散文本序列剖析了现代大语言模型的算法支柱，涵盖缩放点积自注意力、预训练缩放定律、键值头共享与稀疏混合专家、参数高效微调以及人类反馈强化学习与推理后训练。然而，人类对物理世界的感知、推理与创造跨越了符号语言之外的广阔连续信号空间。真实智能体既要读懂高分辨率科研图表、双栏论文与数小时的监控视频，也要听懂带有情绪起伏的连续语音波形，还要依照复杂文本指令合成物理规律自洽的图像、语音与动态视频。在 6.1.4 与 6.1.6 中，卷积神经网络与潜空间扩散流匹配模型曾各自针对单一视觉模态设计专用算子与网络拓扑；步入大模型时代后，核心算法命题转向打破模态壁垒，将连续高维感知信号与离散自回归语言模型纳入统一的 Transformer 计算框架。本小节作为 6.2“大模型算法”的收官小节，系统阐明跨模态表征对齐、视觉与音视频语言理解以及多模态条件生成与一体化建模的核心机理。

为保持跨章节概念清晰，本小节在行文中约定，提及“图像分块”（patch）时指从原始像素张量或变分自编码器潜空间特征图切分出的无重叠局部子块，提及“视觉词元”（visual token）时指图像分块经线性投影或空间压缩后送入 Transformer 序列维的连续特征向量；提及“加速器”时指执行大规模稠密张量运算的图形处理器（graphics processing unit，简称 GPU）或专用人工智能加速芯片，提及“主机”时则专指负责调度与运行纯 Python 教学验证程序的中央处理器（central processing unit，简称 CPU）主机。本小节按照“分块对比对齐—桥接高分理解—潜块条件生成—理解生成统一”的四步脉络推进，整体逻辑结构如下图所示。

![本小节的逻辑结构导图。从连续高维感知信号与离散自回归语言模型的跨模态鸿沟出发，依次剖析视觉分块与双塔对比学习、视觉语言大模型高分辨率桥接与音视频接入、扩散 Transformer 零初值调制与双流注意力，以及理解与生成一体化的三条前沿路线。](fig/roadmap.svg){width=94%}

全节第一部分将首先解决二维图像与三维视频如何转化为一维 Transformer 输入序列的基础表示问题，推导视觉 Transformer 的无重叠图像分块投影机制，对比卷积局部平移归纳偏置与全局自注意力感受野在不同数据规模下的缩放规律，介绍局部与移位窗口分层架构 Swin Transformer，随后完整推导基于海量图文对的双塔对比学习模型 CLIP 与成对二元对数损失改进模型 SigLIP，揭示开放词汇零样本分类的几何本质。

第二部分将探讨如何把预训练视觉编码器接入自回归大语言模型以实现复杂多模态推理。该部分将横向对比层间门控交叉注意力、查询变换瓶颈压缩以及轻量多层感知机直接拼接序列三条桥接路线，剖析任意宽高比高分辨率图像的动态网格切图、多模态旋转位置编码与像素重排四倍词元压缩机制，并将多模态词元化范式拓展至连续声学频谱、离散神经音频编解码码本与长视频时空输入。

第三部分与第四部分将承接 6.1.6 的去噪扩散与流匹配原理，转向高保真多模态条件生成以及理解生成一体化前沿。后文将阐明生成骨干从卷积 U-Net 向扩散 Transformer 演进的缩放优势，推导零初始化自适应层归一化的恒等起步机理与双流图文联合自注意力，最后梳理离散视觉码本纯自回归、自回归加连续流匹配混合以及原生端到端音视频全模态三条统一建模路线，收束 6.2 全节并引出 6.3“模型压缩与高效模型”。

读完本小节，读者应当能够推导视觉 Transformer 的图像分块词元序列长度公式，解释卷积网络与视觉 Transformer 在归纳偏置与大规模数据缩放上的差异以及移位窗口分层注意力的复杂度优势；能够写出双塔对比学习在温度缩放余弦相似度矩阵上的对称 InfoNCE 损失与 SigLIP 成对二元损失，说明大批大小负样本密度的作用与零样本开放词汇分类流程；能够对比视觉语言大模型的主流模态桥接结构，定量核算动态高分辨率切图配合像素重排后的视觉词元数；能够推导扩散 Transformer 中零初始化自适应层归一化在训练起点退化为恒等映射的条件，解析双流图文联合注意力，并辨析理解与生成一体化三条前沿架构的核心取舍（正文末尾附有简明参考解答，供学完对照自检）。

## 图像分块词元化与视觉 Transformer 架构

在 6.2.1 中，标准 Transformer 编码器接收一维词元序列矩阵 $Z \in \mathbb{R}^{N \times d}$，自注意力层的时间与激活空间复杂度随序列长度 $N$ 呈二次方 $O(N^2)$ 增长。倘若将一张 $224 \times 224$ 三通道彩色图像逐像素展平，序列长度高达 $N = 50176$，单层单头注意力矩阵便超过 $2.5 \times 10^9$ 个浮点数，难以承受深层训练开销。为了在不改动标准 Transformer 主干的前提下高效处理视觉信号，2020 年 Alexey Dosovitskiy 等人提出的视觉 Transformer（Vision Transformer，简称 ViT）确立了“无重叠图像分块即词元”的映射准则[^vit-origin]。

[^vit-origin]: 视觉 Transformer 由 Alexey Dosovitskiy、Lucas Beyer、Alexander Kolesnikov 等人于 2020 年（发表于 ICLR 2021）在论文《An Image is Worth 16x16 Words, Transformers for Image Recognition at Scale》中提出，证明在超大规模图像预训练下纯标准 Transformer 可全面超越深度卷积网络。

设输入二维图像张量为 $X \in \mathbb{R}^{H \times W \times C}$，其中 $(H, W)$ 为像素高宽，$C$ 为通道数。选定边长为 $P$（典型取 $16$ 或 $14$，整除 $H$ 与 $W$）的正方形网格，把整幅图像切分为互不重叠的小图像块，分块总数为

$$N = \frac{H}{P} \times \frac{W}{P} = \frac{H W}{P^2}$$

以 $H = W = 224, P = 16$ 为例，五万余个像素被浓缩为 $N = 14 \times 14 = 196$ 个图像分块。将第 $i$ 个形状为 $P \times P \times C$ 的分块按行优先拉直为一维向量 $x_p^{(i)} \in \mathbb{R}^{P^2 C}$，再乘以跨块共享的可学习线性投影矩阵 $E \in \mathbb{R}^{(P^2 C) \times d}$，即映射为 $d$ 维块嵌入向量（patch embedding）。在底层算子执行上，无重叠 $P \times P$ 切块乘共享矩阵 $E$ 完全等价于卷积核与滑动步长均为 $P$、输入通道 $C$、输出通道 $d$ 的二维跨步卷积。对于三维视频片段 $X_{\text{vid}} \in \mathbb{R}^{T_f \times H \times W \times C}$，只需推广为尺寸 $p_t \times P \times P$ 的三维时空小管块（spatiotemporal tubelet），经三维跨步卷积即可转化为长度为 $(T_f / p_t)(H / P)(W / P)$ 的时空词元序列。

原始 ViT 在 $N$ 个块嵌入前端拼接一个可学习的全局汇聚词元 $x_{\text{cls}} \in \mathbb{R}^d$（亦可改用序列末端的全局平均池化）。由于自注意力本身具备置换不变性，必须在进入首层前逐元素加上位置嵌入矩阵 $E_{\text{pos}} \in \mathbb{R}^{(N + 1) \times d}$ 以注入空间几何方位，构造初始序列

$$Z_0 = \left[ x_{\text{cls}};\; x_p^{(1)} E;\; x_p^{(2)} E;\; \dots;\; x_p^{(N)} E \right] + E_{\text{pos}} \in \mathbb{R}^{(N + 1) \times d}$$

随后，$Z_0$ 依次穿过 $L$ 层由前置层归一化（Pre-LN）、多头自注意力（MSA）与多层感知机（MLP）组成的标准编码器层

$$Z'_\ell = \text{MSA}(\text{LN}(Z_{\ell - 1})) + Z_{\ell - 1}, \qquad Z_\ell = \text{MLP}(\text{LN}(Z'_\ell)) + Z'_\ell \quad (\ell = 1, \dots, L)$$

对比 ViT 与 6.1.4 的卷积神经网络（CNN），两者的根本差异体现在架构内建先验——归纳偏置（inductive bias）强弱与数据规模缩放曲线的交叉规律上。卷积网络将“空间局部性”与“二维平移等变性”硬编码进窄滑动核与池化层级中，底层仅感知局部邻域，依靠深层堆叠扩大感受野；强先验有效收缩假设空间，使 ResNet 在百万级中小数据集（如 $1.28 \times 10^6$ 张样本的 ImageNet-1K）上从零训练时收敛快且不易过拟合。相比之下，ViT 仅在切分 $P \times P$ 小块时保留微弱局部性，进入第 $1$ 层自注意力后任意两分块均可一步直连交互，首层即具备覆盖全图的动态全局感受野，二维邻接拓扑完全靠数据驱动习得。在小数据集上缺乏强正则化时 ViT 略逊于同规模卷积网络；一旦预训练规模跨入亿级至十亿级图像，人工局部先验反而限制表达上限，而全局灵活路由的 ViT 则展现出与 6.2.2 语言模型一致的幂律缩放特性，随参数与数据放大持续刷新识别上限。

标准柱状 ViT 全程维持单一空间分辨率与全局注意力，面对检测、分割等高分辨率多尺度密集预测任务时仍受制于 $O(N^2)$ 复杂度。为此，Ze Liu 等人提出的 Swin Transformer 引入了两项改进[^swin-ref]。一是分层块合并（patch merging），从 $4 \times 4$ 细块起步，逐阶段将相邻 $2 \times 2$ 词元拼接并线性降维至 $2 d$ 通道，产出 $\frac{1}{4}, \frac{1}{8}, \frac{1}{16}, \frac{1}{32}$ 多尺度特征金字塔。二是局部窗口与移位窗口交替自注意力，将特征图划分为无重叠的 $M \times M$ 小窗口（常取 $M = 7$），奇数层仅在固定窗口内做自注意力，使单层复杂度从块数二次方降至随像素面积严格线性增长

$$\Omega(\text{MSA}_{\text{global}}) = 4 N d^2 + 2 N^2 d, \qquad \Omega(\text{W-MSA}_{\text{window}}) = 4 N d^2 + 2 M^2 N d$$

为打通窗口边界，偶数层将窗口网格沿高宽循环平移 $(\lfloor M / 2 \rfloor, \lfloor M / 2 \rfloor)$ 个分块，让相邻旧窗口边缘词元归入同一新窗口交互。此外，在无标注纯视觉自监督预训练中，除拉近同图多增强视图表征的对比自蒸馏路线（SimCLR、MoCo、DINO）外，Kaiming He 等人提出的掩码自编码器（Masked Autoencoder，简称 MAE）随机掩盖 $75\%$ 的图像分块，仅将 $25\%$ 可见块送入重型 ViT 编码器以节省约 $3$ 倍以上算力，再经轻量解码器重构被遮挡像素，赋予视觉骨干扎实的局部结构表征。

[^swin-ref]: Swin Transformer 由 Ze Liu、Yutong Lin、Yue Cao 等人于 2021 年（ICCV）提出；掩码自编码器 MAE 由 Kaiming He、Xinlei Chen、Saining Xie 等人于 2022 年（CVPR）提出，分别确立了分层多尺度视觉骨干与高掩码率视觉自监督预训练范式。

## 跨模态双塔对比学习与开放词汇零样本迁移

纯视觉预训练模型尚未与自然语言符号建立直接坐标映射。传统分类器依赖人工预定义的 $K$ 类封闭标签表，输出矩阵每列仅对应一个孤立类别编号，既丢弃了类别名称的语义关联，也无法在测试期识别未见过的第 $K + 1$ 类新概念。与此同时，互联网上沉淀着数以十亿计带描述文本的原始“图像—文本”配对样本。2021 年，OpenAI 的 Alec Radford 等人提出对比语言—图像预训练（Contrastive Language-Image Pre-training，简称 CLIP），在 4 亿对网页图文上用双塔对比架构打通了视觉与语言的共享嵌入空间[^clip-siglip]。ViT 分块编码与 CLIP 双塔图文相似度矩阵的联合机制如下图所示。

[^clip-siglip]: CLIP 由 Alec Radford、Jong Wook Kim、Chris Hallacy 等人于 2021 年（ICML）提出；将全局 Softmax 对比损失替换为成对独立 Sigmoid 二元对数损失的 SigLIP 由 Xiaohua Zhai 等人于 2023 年（ICCV）提出，现广泛用作开源视觉语言模型的标准视觉编码底座。

![ViT 图像分块词元化与 CLIP 双塔图文余弦相似度对比矩阵示意图。左图展示二维图像切分为无重叠小块并经线性投影转化为一维词元序列编码为归一化图像向量的过程；右图展示批大小 $B$ 的图文单位向量内积矩阵，主对角线为配对正样本，非对角线为批内错配负样本。](fig/vit_clip.svg){width=94%}

在双塔架构中，图像编码器 $f_\theta$ 与文本编码器 $g_\phi$ 各自独立前向计算。给定含 $B$ 对真实图文的小批次 $\{(x_i, y_i)\}_{i=1}^B$，双塔分别提取特征并投影至同维共享空间 $\mathbb{R}^{d_e}$，随即做 $L_2$ 范数归一化，将所有向量约束在单位超球面 $\mathbb{S}^{d_e - 1}$ 上

$$\hat{u}_i = \frac{f_\theta(x_i)}{\|f_\theta(x_i)\|_2} \in \mathbb{R}^{d_e}, \qquad \hat{v}_j = \frac{g_\phi(y_j)}{\|g_\phi(y_j)\|_2} \in \mathbb{R}^{d_e} \quad (i, j \in \{1, \dots, B\})$$

单位向量的内积 $\hat{u}_i^\top \hat{v}_j \in [-1, 1]$ 即为余弦相似度。除以可学习标量温度系数 $\tau > 0$（参数化为 $\ln(1/\tau)$ 并限制上界为 $100$ 以防梯度失稳）后，一次矩阵乘法便得到相似度方阵 $S \in \mathbb{R}^{B \times B}$，其中 $S_{ij} = (\hat{u}_i^\top \hat{v}_j) / \tau$。主对角线上的 $B$ 项 $S_{ii}$ 为配对正样本，其余 $B^2 - B$ 个非对角项自动充当批内错配负样本。CLIP 沿每一行计算“以图搜文”交叉熵 $\mathcal{L}_{\text{i2t}}$，沿每一列计算“以文搜图”交叉熵 $\mathcal{L}_{\text{t2i}}$，取两者平均构成对称 InfoNCE 损失函数

$$\mathcal{L}_{\text{CLIP}} = -\frac{1}{2 B} \sum_{i=1}^B \ln \frac{\exp(\hat{u}_i^\top \hat{v}_i / \tau)}{\sum_{j=1}^B \exp(\hat{u}_i^\top \hat{v}_j / \tau)} - \frac{1}{2 B} \sum_{j=1}^B \ln \frac{\exp(\hat{u}_j^\top \hat{v}_j / \tau)}{\sum_{i=1}^B \exp(\hat{u}_i^\top \hat{v}_j / \tau)}$$

在上式分母中，全局批大小 $B$ 直接决定负样本密度。批较小时同批图片差异悬殊，模型仅凭粗浅色彩即可推高对角线；唯有将全局批拉升至 $B = 32768$ 至 $65536$，批内才会高频涌现外观或句式相近的困难负样本（hard negatives），迫使编码器对齐细粒度属性。但在大规模分布式集群上计算全局 $B \times B$ 行列双向 Softmax 分母，每步均需跨卡全收集（All-Gather）汇总全部嵌入向量，通信与显存随 $B^2$ 急剧攀升。为此，Xiaohua Zhai 等人提出的 SigLIP 将行列多分类改写为 $B^2$ 个彼此独立的成对二元逻辑回归，令正对标签 $z_{ii} = +1$、负对标签 $z_{ij} = -1\ (i \neq j)$，损失函数定义为

$$\mathcal{L}_{\text{SigLIP}} = \frac{1}{B^2} \sum_{i=1}^B \sum_{j=1}^B \ln\!\left(1 + \exp\!\left(-z_{ij} \left(t \, \hat{u}_i^\top \hat{v}_j + b\right)\right)\right)$$

其中可学习负偏置 $b$（初值取 $-10$）用于在负样本占 $(B-1)/B$ 绝大多数的训练起点预先压低预测正概率，避免首步梯度被海量假阳性误差主导航向震荡。因各项损失彻底解耦、无需全局求和分母，各卡仅需环形分块传递特征即可累加精确梯度。

对比预训练完成后，模型无需微调分类头即可执行开放词汇零样本分类（open-vocabulary zero-shot classification）。用户将任意 $K$ 个类别名填入自然语言提示词模板（如 `"A photo of a {class}."` 以贴近网页图注句式并消解多义词），预先用文本塔编码并缓存 $K$ 个单位原型向量 $\{\hat{v}_{c_k}\}_{k=1}^K$；测试图像经图像塔提取单位向量 $\hat{u}$ 后，检索内积最大项 $\arg\max_k \hat{u}^\top \hat{v}_{c_k}$ 即得预测类别。下面的纯 Python 教学示意代码给出了对称 InfoNCE 损失的核心计算过程（完整代码与测试见配套仓库 `code/multimodal.py` 与 `code/test.py`）。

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

## 视觉语言理解大模型的模态桥接架构演进

双塔对比模型擅长全图级零样本分类与跨模态检索，但缺乏自回归解码器与深层词元交互机制，无法胜任“解析财报拐点成因”“将手写公式转为代码”等复杂视觉问答与多步推理。现代视觉语言大模型（vision-language model，简称 VLM）的主流范式，是在预训练好的强视觉编码器（如 CLIP 或 SigLIP 的 ViT，保留池化前的全部空间块特征序列 $Z_{\text{vis}} \in \mathbb{R}^{N_v \times d_v}$）与预训练自回归大语言模型（隐藏维 $d_{\text{LLM}}$）之间架设轻量模态连接器，把视觉表征映射进语言模型的嵌入空间。围绕连接器形态，演进出三条代表性技术路线。

第一条是层间门控交叉注意力路线（代表模型 Flamingo）[^vlm-connectors]。该路线先用固定查询数的感知重采样器（Perceiver Resampler）将变长图像或视频浓缩为定长摘要词元（如 $64$ 个），再于冻结大语言模型各层之间插入以文本为查询、以视觉摘要为键值的新交叉注意力层。残差相加前乘以严格零初始化的门控标量 $\tanh(\alpha)$，保证训练起点精确等价于原语言模型，随优化逐步混入图文交错上下文。

[^vlm-connectors]: 层间门控交叉注意力架构 Flamingo 由 Jean-Baptiste Alayrac 等人于 2022 年（NeurIPS）提出；查询变换瓶颈架构 BLIP-2 由 Junnan Li 等人于 2023 年（ICML）提出；采用轻量 MLP 投影直接拼接词元序列并开展视觉指令微调的 LLaVA 由 Haotian Liu 等人于 2023 年（NeurIPS）提出。

第二条是查询变换瓶颈压缩前缀路线（代表模型 BLIP-2）。它在冻结 ViT 与冻结语言模型之间设置轻量查询 Transformer（Q-Former），利用一组固定数量的可学习查询向量（如 $K = 32$ 个）通过交叉注意力从 ViT 特征图中萃取与文本相关的视觉信息，仅把这 $32$ 个输出向量线性投影为语言模型输入前缀。该瓶颈虽把每图词元开销压至几十个，却难以无损承载密集光学字符识别（OCR）与细粒度空间坐标。

第三条是轻量多层感知机投影直接拼接序列路线（代表模型 LLaVA、Qwen-VL 与 InternVL），也是当前开源界与工业界广泛收敛的主流架构。受益于分组查询注意力（见 6.2.3）与分块注意力核函数带来的长上下文吞吐提升，模型仅用含两层线性变换加 GELU 激活的轻量 MLP 投影器，将视觉块特征直接映射为 $\tilde{Z}_{\text{vis}} \in \mathbb{R}^{N_v \times d_{\text{LLM}}}$，与文本子词嵌入沿序列维拼接为统一流 $[ \tilde{Z}_{\text{vis}};\; E_{\text{text}} ]$ 送入标准仅解码器 Transformer，依靠语言模型全层因果自注意力完成深层图文融合，兼顾细粒度空间保真度与推理引擎同构性。

训练流程普遍分三阶段递进。第一阶段冻结视觉塔与语言模型，仅在百万至千万级图文描述对上训练 MLP 投影器，最小化文本词元的自回归交叉熵损失以快速对齐特征坐标系；第二阶段解冻语言模型（及高分任务下的视觉编码器），在多轮看图问答、文档图表解析、指代定位与多图对话指令集上做监督指令微调（衔接 6.2.4）；第三阶段利用对比偏好对开展直接偏好优化或可验证看图推理强化学习（衔接 6.2.5），抑制脱离图像像素凭语言先验臆造物体的“视觉幻觉”（visual hallucination）。

## 任意宽高比高分辨率输入与音视频多模态扩展

早期视觉语言模型把所有输入图像强制拉伸为固定低分辨率方图（如 $224 \times 224$ 或 $336 \times 336$），遇到宽屏财报、学术论文截图或手机竖长图时，严重的宽高比畸变与下采样模糊会彻底损毁细小印刷文字。反之，若直接将单张 ViT 分辨率拉大至 $1792 \times 1792$（$P = 14$），单图词元数即飙升至 $16384$，导致注意力显存暴涨。为在不改动基准 ViT 的前提下支持任意宽高比高清输入并严控词元数，现代模型普遍采用“动态高分辨率切图加全局缩略图”配合“像素重排词元压缩”（见于 LLaVA-NeXT 与 InternVL），完整架构如下图所示。

![视觉语言大模型的动态高分辨率切图、像素重排压缩与统一词元拼接架构图。原图一面按宽高比匹配最优网格切分为高清局部子图，一面缩放为全局缩略图；经共享 ViT 编码后通过 $2 \times 2$ 像素重排将视觉词元数缩减 4 倍，再由两层 MLP 投影并与文本词元序列拼接送入自回归大语言模型。](fig/vlm_arch.svg){width=94%}

在动态切图（AnyRes）机制中，设基准 ViT 输入边长为 $S$（如 $S = 448$，$P = 14$ 时单块含 $32 \times 32 = 1024$ 个视觉块），系统给定最大子图上限 $G_{\max}$（如 $6$ 或 $12$），枚举满足 $1 \le g_h \times g_w \le G_{\max}$ 的候选二维网格 $(g_h, g_w)$。对每个候选画布 $(g_h S, g_w S)$，算法按保持原图 $(H, W)$ 宽高比的最大缩放系数核算有效覆盖像素面积（超出原图真实分辨率的无效放大不重复计分）并惩罚黑边填充面积，选出最优网格 $(g_h^\star, g_w^\star)$ 将原图切分为 $g_h^\star \times g_w^\star$ 张高清局部子图送入共享 ViT 并行编码；同时将整图下采样为 $1$ 张 $S \times S$ 全局缩略图一并编码，兼顾局部印刷细节与跨块宏观构图。

为进一步压缩视觉词元开销，ViT 输出端与 MLP 之间普遍接入无参数的像素重排层（`PixelUnshuffle`），将二维网格上相邻 $r \times r$（常取 $r = 2$）个视觉块向量沿通道维折叠为 $1$ 个宽向量，使单图词元数精确缩减至 $1 / r^2$（$r = 2$ 时从 $1024$ 压缩 $4$ 倍至 $256$ 个），通道扩为 $4 d_v$ 后再由 MLP 投影至 $d_{\text{LLM}}$。下面的纯 Python 示意代码实现了分块加像素重排无损压缩与动态网格优选算法（见 `code/multimodal.py`）。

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

配合单块压缩后的 `tokens_per_tile=256`，为任意分辨率图像匹配最优切图网格并核算含全局缩略图在内总视觉词元数的 `select_best_dynamic_grid` 实现如下。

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

另一条并行演进路线是以 NaViT 与 Qwen2-VL 为代表的原生可变分辨率架构[^navit-mrope]。该路线取消固定方形子图边框，直接按 $P \times P$ 将任意尺寸原图切分为自然二维块网格并打包训练，在语言模型侧引入多模态三维旋转位置编码（M-RoPE），把注意力头通道拆分为时间、高度、宽度三个正交旋转子空间 $(t, h, w)$——处理一维文本时令 $t = h = w = i$ 精确退化为标准一维 RoPE，处理静态图像时固定 $t$ 并赋予二维网格坐标 $(h, w)$，处理视频时令 $t$ 随帧推进，在同一坐标系下无缝统一文本、任意分辨率图像与视频。

[^navit-mrope]: 原生可变分辨率视觉编码与序列打包架构 NaViT 由 Mostafa Dehghani 等人于 2023 年（NeurIPS）提出；融合原生动态分辨率与时间、高度、宽度三维旋转位置编码 M-RoPE 的设计详见阿里巴巴通义团队 2024 年发布的 Qwen2-VL 技术报告。

该词元化框架同样直接拓展至音频与长视频模态。对于 $16\text{ kHz}$ 音频波形，面向语音识别与听觉理解的连续路径先经短时傅里叶变换提取每秒 $100$ 帧的对数梅尔频谱图（log-Mel spectrogram），由 Whisper 等音频 Transformer 编码并经跨步卷积适配器下采样为每秒 $12.5$ 至 $25$ 个连续声学词元；面向双向语音合成的离散路径则利用残差向量量化（residual vector quantization，简称 RVQ，如 SoundStream 与 EnCodec）神经音频编解码器，把潜空间声学帧逐级量化为多层离散码本下标，供语言模型自回归生成并解码还原波形。对于长视频输入，$10$ 分钟视频即便每秒抽 $2$ 帧亦达 $1200$ 帧，因此前端需结合三维时空小管块、帧间时空池化或冗余静态背景词元剪枝（将单帧压缩至 $16$ 至 $64$ 个词元），后端依托 6.2.3 的分组查询注意力与长上下文稀疏注意力完成跨时段推理。

## 扩散 Transformer 与理解生成一体化多模态前沿

转向多模态条件生成任务，回顾 6.1.6，潜空间扩散与直线流匹配模型先借预训练变分自编码器（VAE）把图像像素压缩为空间缩小 $8$ 倍的连续潜张量 $z_0 \in \mathbb{R}^{h \times w \times c}$，再训练去噪或速度场预测骨干 $v_\theta(z_t, t, c_{\text{txt}})$。早期文生图模型采用异构多尺度卷积 U-Net，向百亿参数扩展时增益趋缓且难以统一扩展至三维视频。2023 年 William Peebles 与 Saining Xie 提出的扩散 Transformer（Diffusion Transformer，简称 DiT）将带噪潜图按边长 $p$（常取 $p = 2$）切分为 $N_z = (h/p)(w/p)$ 个潜块词元送入同构 ViT 主干，证实生成质量指标（FID）随单次前向浮点算力呈清晰幂律提升[^dit-mmdit]。

[^dit-mmdit]: 扩散 Transformer（DiT）与 `adaLN-Zero` 由 William Peebles 与 Saining Xie 于 2023 年（ICCV）提出；面向复杂文生图的双流多模态扩散 Transformer（MMDiT）与直线流匹配设计由 Patrick Esser 等人于 2024 年（ICML，即 Stable Diffusion 3）确立。

在 DiT 内部，注入扩散时间步 $t$ 与条件嵌入 $c$ 最优且最轻量的方案是零初始化自适应层归一化（`adaLN-Zero`），其调制回路与后续多模态双流联合自注意力结构如下图所示。

![扩散 Transformer 的零初始化自适应层归一化调制块与多模态双流联合自注意力架构图。左图展示从时间步与条件回归缩放、平移及残差门控并在零初值下严格退化为恒等映射的 `adaLN-Zero` 回路；右图展示文本与视觉潜空间词元保留独立调制及前馈参数、在同一自注意力矩阵内拼接双向对齐的 MMDiT 结构。](fig/dit_mmdit.svg){width=94%}

`adaLN-Zero` 移除层归一化的静态仿射参数，改由条件向量 $y = \text{Emb}(t) + \text{Emb}(c)$ 经线性层动态回归通道缩放偏移 $\tilde{\gamma}(y)$、平移 $\beta(y)$ 以及残差相加前的门控向量 $\alpha(y)$，子层更新式为

$$h_{\text{out}} = h + \alpha(y) \odot f\!\left(\left(\mathbf{1} + \tilde{\gamma}(y)\right) \odot \text{LN}(h) + \beta(y)\right)$$

通过将该回归线性层的权重 $W_{\text{mod}}$ 与偏置 $b_{\text{mod}}$ 在训练起点全部显式初始化为 $0$，第 $0$ 步恒有 $\tilde{\gamma} = \mathbf{0}, \beta = \mathbf{0}, \alpha = \mathbf{0}$，残差支路被全零门控精确截断，整座深层 DiT 在起点严格退化为无损恒等映射 $h_{\text{out}} = h$，保障超深层条件生成平稳收敛。其纯 Python 示意实现如下所示。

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

面向精细长句文生图与文生视频（如 Stable Diffusion 3、Flux、Sora 与 Wan 系列），多模态扩散 Transformer（MMDiT）采用“参数双流解耦、注意力同层合一”拓扑。文本词元流与图像（或经因果三维 VAE 时空压缩的视频）潜块流各自保有独立的 `adaLN-Zero`、$Q/K/V$ 投影与门控前馈权重以适配异构模态统计量；在自注意力层则沿序列维拼接 $[Q_t; Q_z], [K_t; K_z], [V_t; V_z]$ 执行一次无掩码双向联合自注意力，让文本概念与画面局部区域双向动态对齐。

当多模态理解（VLM）与多模态生成（MMDiT）均收敛至 Transformer 骨干后，将理解与生成统一进单个基础模型成为前沿焦点，目前形成如下图所示的三条核心技术路线[^unified-frontier]。

[^unified-frontier]: 离散码本纯自回归统一路线代表工作包括 Chameleon Team（2024 年）与 Emu3（Xinlong Wang 等，2024 年）；自回归交叉熵融合连续潜块扩散或流匹配的混合路线代表工作为 Transfusion（Chunting Zhou 等，2024 年）及解耦理解与生成双视觉编码器的 Janus（Chengyue Wu 等，2024 年）。

![多模态理解与生成一体化的三条前沿技术路线对比图。路线一将视觉信号离散化为码本下标并入单一因果自回归框架；路线二在同一骨干内融合文本因果交叉熵与连续图像块双向流匹配双目标；路线三在端到端时间轴上协同处理流式音视频与文本并同步输出低延迟自然语音。](fig/unified_mm.svg){width=94%}

第一条是离散视觉码本纯自回归路线（如 Chameleon、Emu3），用向量量化自编码器（VQ-VAE）把图像块映射为离散视觉码本整数下标并入语言词表，以单一因果自回归交叉熵同时覆盖看图问答与生图解码，管线极简统一，但面临离散量化高频细节损耗与数千步串行采样延迟。第二条是自回归加连续流匹配混合路线（如 Transfusion、Show-o、Janus），在同一共享 Transformer 内对文本段施加因果掩码与交叉熵损失、对连续图像 VAE 潜块段切换为块内双向注意力与流匹配速度场损失（Janus 进一步解耦理解侧语义编码器与生成侧潜空间编码器以消除表征冲突），兼顾严密语言推理与高保真迭代生成。第三条是原生端到端音视频全模态交互路线（如 GPT-4o、Gemini 与采用思考加发声双模块协同的 Qwen2.5-Omni），在统一时间轴上直接接收流式视频帧、连续语音与文本并并发解码文本与多级残差语音码字，消除了“语音识别、文本推理、语音合成”三级级联的数秒延迟与副语言语调情绪丢失。

至此，6.2“大模型算法”从 Transformer 基础结构、预训练缩放、高效注意力与混合专家、微调、对齐与强化学习推理一路推进至全模态理解与生成统一框架。与此同时，高分辨率切图与长视频动辄产生数千至数十万多模态词元，连续流匹配生成更需数十步百亿参数骨干迭代，给云端服务与边缘端侧部署带来沉重的显存带宽与算力负担；如何在保持模型智能品质的前提下通过低比特量化、剪枝蒸馏与硬件友好结构设计大幅压缩开销，正是下一节 6.3“模型压缩与高效模型”即将展开的主题。

## 本节核心问题参考解答

对应开篇学习目标中的四组核心问题，下面给出简明参考解答，供学完本小节后对照自检。

关于视觉 Transformer 分块词元化、归纳偏置缩放规律与移位窗口架构，$H \times W \times C$ 图像按边长 $P$ 无重叠切分产生 $N = (H W) / P^2$ 个分块，展平乘共享矩阵 $E \in \mathbb{R}^{(P^2 C) \times d}$（等价于核与步长均为 $P$ 的跨步卷积）并加位置编码即得视觉词元序列。卷积网络内建强局部性与平移等变归纳偏置，在百万级小数据上收敛快且不易过拟合；ViT 首层即具跨全图全局感受野，在亿级以上大规模预训练下展现更优幂律缩放上限。Swin Transformer 借块合并生成多尺度金字塔，奇数层在 $M \times M$ 窗口内做局部注意力将复杂度从 $O(N^2)$ 降至随像素面积线性的 $O(M^2 N)$，偶数层循环移位 $(\lfloor M/2 \rfloor, \lfloor M/2 \rfloor)$ 打通跨窗口交互。

关于双塔对比学习的对称 InfoNCE 损失、SigLIP 改进与零样本分类，CLIP 用双塔提取单位向量 $\hat{u}_i, \hat{v}_j$，在相似度矩阵 $S_{ij} = (\hat{u}_i^\top \hat{v}_j) / \tau$ 上沿行（图搜文）与沿列（文搜图）计算指向主对角线正样本 $(i, i)$ 的交叉熵均值；数万级大全局批提供高密度困难负样本以锤炼细粒度区分度。SigLIP 改用 $B^2$ 项带负初始偏置的成对独立二元对数损失，免除跨卡汇总全局 Softmax 分母的同步开销。零样本分类将开放类别名填入提示词模板预先编码为文本原型向量，测试图提取单位向量后取最大内积类别即可。

关于视觉语言大模型桥接演进与动态高分辨率词元核算，架构从早期层间零初值门控交叉注意力（Flamingo）与固定少量查询向量的 Q-Former 瓶颈（BLIP-2，省词元但易丢密集文字细节），收敛至轻量两层 MLP 投影并直接拼接进自回归语言模型序列。动态切图按最高有效覆盖与最少填充匹配网格 $(g_h, g_w)$ 切出局部高清子图并附加 $1$ 张全局缩略图；若单块 ViT 输出 $1024$ 个词元，经 $2 \times 2$ 像素重排折叠通道压缩 $4$ 倍为 $256$ 个后，总视觉词元数精确为 $(g_h g_w + 1) \times 256$。

关于 `adaLN-Zero` 恒等起步、MMDiT 双流注意力与理解生成统一路线，`adaLN-Zero` 从时间步与条件回归 $\tilde{\gamma}, \beta, \alpha$ 并按 $h + \alpha \odot f((1 + \tilde{\gamma}) \odot \text{LN}(h) + \beta)$ 更新；回归线性层全零初始化使第 $0$ 步 $\tilde{\gamma}=0, \beta=0, \alpha=0$，每个残差块严格退化为恒等映射 $h_{\text{out}} = h$。MMDiT 为文本与视觉潜块设独立调制与前馈权重，在注意力层拼接两路 $Q, K, V$ 同层双向对齐。统一前沿中，离散视觉码本纯自回归架构最简但受制于量化损耗与长步数串行采样；自回归文本交叉熵加连续潜块双向流匹配混合路线兼顾语言推理与高保真生成；原生端到端全模态路线在统一时间轴流式并发处理音视频文本，消除了级联转写延迟与情感韵律丢失。

## 参考来源

- Alexey Dosovitskiy、Lucas Beyer、Alexander Kolesnikov 等，An Image is Worth 16x16 Words, Transformers for Image Recognition at Scale，《International Conference on Learning Representations》（ICLR，2021 年），图像无重叠分块词元化、视觉 Transformer 架构与跨数据规模归纳偏置缩放规律
- Ze Liu、Yutong Lin、Yue Cao 等，Swin Transformer, Hierarchical Vision Transformer using Shifted Windows，《Proceedings of the IEEE/CVF International Conference on Computer Vision》（ICCV，2021 年），分层块合并多尺度特征图与局部移位窗口线性复杂度自注意力
- Alec Radford、Jong Wook Kim、Chris Hallacy 等，Learning Transferable Visual Models From Natural Language Supervision，《Proceedings of the 38th International Conference on Machine Learning》（ICML，2021 年），以及 Xiaohua Zhai 等，Sigmoid Loss for Language Image Pre-Training（ICCV，2023 年），双塔跨模态对比学习 CLIP 对称 InfoNCE 损失、开放词汇零样本分类与 SigLIP 成对二元损失
- Haotian Liu、Chunyuan Li、Qingyang Wu 与 Yong Jae Lee，Visual Instruction Tuning，《Advances in Neural Information Processing Systems》（NeurIPS，2023 年），连同 Jean-Baptiste Alayrac 等的 Flamingo（NeurIPS，2022 年）、Junnan Li 等的 BLIP-2（ICML，2023 年）、InternVL 与 Qwen2-VL 技术报告（2024 年），视觉语言大模型桥接演进、动态高分辨率切图、像素重排压缩与多模态旋转位置编码
- William Peebles 与 Saining Xie，Scalable Diffusion Models with Transformers（ICCV，2023 年），以及 Patrick Esser 等，Scaling Rectified Flow Transformers for High-Resolution Image Synthesis（ICML，2024 年），扩散 Transformer 潜空间分块缩放律、`adaLN-Zero` 零初始化调制与 MMDiT 双流联合自注意力
- Chunting Zhou 等，Transfusion, Predict the Next Token and Diffuse Images with One Multi-Modal Model（arXiv 2408.11039，2024 年），连同 Chameleon Team（2024 年）与 Chengyue Wu 等的 Janus（2024 年），离散视觉码本自回归与自回归加连续流匹配混合的多模态理解生成统一架构
