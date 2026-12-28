# 高效网络结构

在 6.3.1 与 6.3.2 中，量化、剪枝与知识蒸馏均以已经成型的重型神经网络为起点，通过压缩数值位宽、剔除冗余连接或迁移教师软分布来降低开销。然而，事后压缩的效率上限终究受制于基础骨干的拓扑骨架。如果原始模型像 VGG 那样堆叠宽通道密集 $3 \times 3$ 卷积，或者像标准视觉 Transformer（Vision Transformer，简称 ViT，见 6.2.6）那样从浅层高分辨率开始就在上千个图像块上计算全连接自注意力，即便叠加激进的量化与剪枝，其固有的高昂算力开销、片外动态随机存取存储器（dynamic random-access memory，简称 DRAM）带宽压力以及碎片算子调度延迟依然难以满足智能手机、车载处理器与物联网终端的毫秒级预算。因此，面向端侧设备的轻量化必须从源头出发，依据空间与通道特征的数学冗余规律及芯片算力访存比，原生设计参数精简、硬件友好的高效网络结构。

为消除多义缩写歧义，本小节统一两项定量术语约定。第一，“乘加量”（multiply-accumulate operations，简称 MACs）专指一次乘法加一次累加的复合运算次数，常规口径下 $1$ 次乘加对应 $2$ 次浮点运算（floating-point operations，简称 FLOPs）。第二，部分文献也将“内存访问代价”（memory access cost）缩写为 MAC，本小节一律改称“访存代价”并记为 $M_{\text{mem}}$，同时在讨论延迟时明确区分移动中央处理器（移动 CPU）、移动图形处理器（移动 GPU）与专用神经网络处理器（neural processing unit，简称 NPU）。本小节按“算子解耦—访存对齐—混合建模—动态稀疏”四步展开，整体逻辑如下图所示。

![本小节的逻辑结构导图。从事后压缩受限于重型骨干固有瓶颈的问题起点出发，依次剖析空间与通道解耦的轻量卷积与倒置残差、对齐真机访存延迟的通道混洗与复合缩放、融合局部与全局的卷积注意力混合骨干，以及推理期按图像内容冗余度自适应压缩的动态词元稀疏与合并。](fig/roadmap.svg){width=94%}

全节第一部分将从 6.1.4 标准多通道卷积的算力组成切入，推导深度可分离卷积如何通过剥离空间滤波与跨通道投影把乘加量压缩近一个数量级，深入解析 MobileNetV2 保护低维特征流形的倒置残差与线性瓶颈结构，并梳理 MobileNetV3 与 MobileNetV4 在分段激活、通道注意力及通用倒置瓶颈上的演进。

看清理论乘加量压缩机理后，第二部分将揭示账面浮点运算量与真机实测延迟之间的鸿沟。该部分将介绍分组逐点卷积配合无参数通道混洗的 ShuffleNetV1，推导 ShuffleNetV2 最小化访存代价与削减碎片分支的四条硬件感知准则，结合 RepVGG 阐明训练多分支向推理单路 $3 \times 3$ 卷积的结构重参数化合并，并讲解协调放大深度、宽度与分辨率的 EfficientNet 复合缩放定律。

第三部分将探讨如何在移动端兼得卷积的局部归纳偏置与 Transformer 的全局感受野，量化分析高分辨率自注意力的平方复杂度瓶颈，阐述“浅层轻量卷积下采样、深层折叠注意力或线性可分离自注意力”的分阶段混合金字塔，对比 MobileViT、EfficientFormer 与 FastViT 的结构取舍。

前述三部分设计的静态高效骨干对所有输入图像一律投入相同计算量，第四部分将进一步转向挖掘单张自然图像内部的空间冗余，对比基于可微掩码的动态词元剪枝（DynamicViT）与免重训的二分软匹配词元合并（Token Merging，简称 ToMe），推导维持注意力分布不变的比例注意力修正公式。

读完本小节，读者应当能够推导深度可分离卷积相对标准卷积的乘加量压缩比，并从流形保护与峰值激活内存两方面解释倒置残差线性瓶颈块的设计原理；能够利用无参数通道混洗打通分组卷积的跨组特征流通，推导等通道宽度最小化访存代价的均值不等式依据，并完成训练态三分支卷积向推理态单路 $3 \times 3$ 卷积的结构重参数化合并；能够写出复合缩放定律的算力约束关系，阐明卷积与视觉自注意力分阶段混合骨干及线性可分离自注意力的降本机理；能够实现奇偶二分软匹配词元合并并解释比例注意力修正项的数学作用（正文末尾附有简明参考解答，供学完对照自检）。

## 轻量化卷积拆解与 MobileNet 系列演进

回顾 6.1.4 的标准二维多通道卷积，设输入特征图为 $X \in \mathbb{R}^{H \times W \times C_{\text{in}}}$，四维核权重为 $W \in \mathbb{R}^{K \times K \times C_{\text{in}} \times C_{\text{out}}}$，步幅为 $1$ 且边缘填充保持空间尺寸不变时，输出特征图为 $Y \in \mathbb{R}^{H \times W \times C_{\text{out}}}$（推理期批归一化可线性折叠进偏置，偏置开销可忽略）。计算单个输出位置 $(h, w, o)$ 须在 $K \times K$ 空间邻域与全部 $C_{\text{in}}$ 个通道上同步加权求和，整层参数量 $P_{\text{std}}$ 与总乘加量 $\text{MACs}_{\text{std}}$ 为

$$P_{\text{std}} = C_{\text{in}} C_{\text{out}} K^2, \qquad \text{MACs}_{\text{std}} = H W C_{\text{in}} C_{\text{out}} K^2$$

标准卷积把空间邻域提取（$K^2$）与跨通道组合（$C_{\text{in}} C_{\text{out}}$）强行耦合在同一四维张量中。早期探索如 SqueezeNet 的 Fire 模块先用窄 $1 \times 1$ 挤压层将输入通道压缩至四分之一到八分之一，再送入并行 $1 \times 1$ 与 $3 \times 3$ 扩展层，在维持 AlexNet 级精度下将模型体积压缩数十倍[^squeezenet-ref]。

[^squeezenet-ref]: SqueezeNet 由 Forrest N. Iandola 等人于 2016 年提出（《SqueezeNet, AlexNet-level accuracy with 50x fewer parameters and <0.5MB model size》），开创了用 $1 \times 1$ 瓶颈挤压减少 $3 \times 3$ 卷积输入通道数的轻量化设计。

Andrew G. Howard 等人在 MobileNetV1 中将空间与通道解耦推向极致，用前后串联的两步轻量运算构成深度可分离卷积（depthwise separable convolution）[^mobilenetv1-ref]。第一步逐通道卷积（depthwise convolution，亦称深度卷积）为每个输入通道单独配置一个 $K \times K \times 1$ 空间核，仅在单通道平面内滑动滤波而不跨通道相加，参数量为 $C_{\text{in}} K^2$，乘加量为 $H W C_{\text{in}} K^2$。第二步逐点卷积（pointwise convolution）用 $C_{\text{out}}$ 个 $1 \times 1 \times C_{\text{in}}$ 卷积核在每个像素处做跨通道线性组合，参数量为 $C_{\text{in}} C_{\text{out}}$，乘加量为 $H W C_{\text{in}} C_{\text{out}}$。两步合计与标准卷积的精确比值为

$$\frac{P_{\text{dsc}}}{P_{\text{std}}} = \frac{\text{MACs}_{\text{dsc}}}{\text{MACs}_{\text{std}}} = \frac{H W C_{\text{in}} K^2 + H W C_{\text{in}} C_{\text{out}}}{H W C_{\text{in}} C_{\text{out}} K^2} = \frac{1}{C_{\text{out}}} + \frac{1}{K^2}$$

取常用 $3 \times 3$ 窗口（$K = 3$）且 $C_{\text{out}} \in [64, 512]$ 时，参数与乘加量直接降至标准卷积的约 $\frac{1}{8}$ 至 $\frac{1}{9}$，ImageNet 顶层准确率仅降约 $1\%$。MobileNetV1 同时提供全局宽度乘子 $\alpha \in (0, 1]$ 与分辨率乘子 $\rho \in (0, 1]$，将总乘加量平滑缩放为基准的 $\alpha^2 \rho^2$ 倍。空间通道解耦与下一代倒置残差瓶颈块的对照如下图所示。

[^mobilenetv1-ref]: MobileNetV1 由 Andrew G. Howard 等人于 2017 年提出（《MobileNets, Efficient Convolutional Neural Networks for Mobile Vision Applications》），系统确立了深度可分离卷积与宽度、分辨率双乘子在移动端视觉骨干中的基础地位。

![空间与通道耦合拆解及倒置残差线性瓶颈块对照。左半部展示深度可分离卷积如何将标准卷积拆分为逐通道空间卷积与 $1 \times 1$ 逐点通道投影；右半部对比经典残差网络的“宽—窄—宽”沙漏瓶颈与 MobileNetV2 的“窄—宽—窄（无非线性激活）”纺锤形倒置残差线性瓶颈。](fig/mobilenet_blocks.svg){width=94%}

尽管 MobileNetV1 大幅削减了运算量，工程师在复盘其训练好的权重时却经常发现逐通道卷积层中有相当比例的 $3 \times 3$ 滤波器退化成了全零核，且网络缺乏残差跨层捷径导致加深后难以收敛。Mark Sandler 等人在 MobileNetV2 中对这一现象给出了深刻的几何解释，并据此提出了倒置残差与线性瓶颈块（inverted residual with linear bottleneck，工程中常简记为 `MBConv`）[^mobilenetv2-ref]。如上图右半部所示，6.1.4 介绍的 ResNet 经典瓶颈块呈“两头宽、中间窄”的沙漏形（例如输入 $256$ 维先经 $1 \times 1$ 降维至 $64$ 维，执行 $3 \times 3$ 卷积后再升回 $256$ 维做残差相加）；相比之下，MobileNetV2 的模块呈“两头窄、中间宽”的纺锤形，输入与输出均为低维窄瓶颈（通道数 $C$），模块内部先用 $1 \times 1$ 逐点卷积按扩展倍率 $t$（通常取 $t = 6$）将通道升维展开至 $t C$ 维并施加有界整流激活 $\text{ReLU6}(x) = \min(\max(0, x), 6)$（将正半轴上限钳制在 $6$ 以保障低比特整数量化时的定点动态范围精度），接着在宽敞的 $t C$ 维空间上执行极其廉价的 $3 \times 3$ 逐通道卷积与 $\text{ReLU6}$，最后再用 $1 \times 1$ 逐点卷积线性投影回窄通道 $C$ 维，并在步幅为 $1$ 且进出通道相等时直接与窄瓶颈输入做残差相加。

[^mobilenetv2-ref]: MobileNetV2 由 Mark Sandler、Andrew Howard、Menglong Zhu 等人于 2018 年在计算机视觉与模式识别会议（CVPR）发表（《MobileNetV2, Inverted Residuals and Linear Bottlenecks》），提出的倒置残差线性瓶颈块成为后续几乎所有移动端卷积骨干与架构搜索空间的核心积木。

理解这一“倒置”与“线性输出”协同设计的关键，在于分析整流线性单元（ReLU）对不同维度特征子空间（兴趣流形，manifold of interest）的几何影响及端侧峰值内存约束。一方面，特征层的有效语义信息通常嵌入在低维流形上；先经 $1 \times 1$ 卷积投射到高维空间 $t C$ 再施加 $\text{ReLU6}$ 时，即便负半轴坐标被归零，只要 $t C$ 远高于内在流形维度，剩余正半轴通道仍保留充足的可逆投影信息，同时获得分段非线性表达力。反过来，当模块末尾浓缩回低维窄瓶颈 $C$ 时，几乎每个通道都承载着非冗余信号；若继续施加 ReLU，负半轴截断会直接损毁约半数通道的流形信息，这也解释了 MobileNetV1 窄层易出现死神经元的原因，因此降维窄瓶颈输出必须省去非线性激活而保持纯线性投影。另一方面，将残差捷径架设在窄通道 $C$ 之间，可使跨模块驻留的片外激活内存缩减为原来的 $\frac{1}{t}$；模块内部膨胀出的 $t C$ 维中间张量由于在逐通道卷积中各通道彼此独立，推理引擎可按通道分块在片上缓存内将“升维—逐通道滤波—降维”流水融合，免去在 DRAM 中物化整张 $H \times W \times t C$ 大特征图。

为了定量对比标准卷积、深度可分离卷积与倒置残差块的参数规模及乘加开销，配套仓库 `code/efficient_arch.py` 提供了纯 Python 标准库编写的精确核算函数 `conv_cost_profile`（完整代码与测试断言见 `code/test.py`），其核心逻辑如下所示。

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

以空间分辨率 $56 \times 56$、进出通道数 $C_{\text{in}} = C_{\text{out}} = 64$、卷积核 $K = 3$ 为例代入上述函数，标准卷积需要 $36\,864$ 个参数与约 $1.156 \times 10^8$ 次乘加；MobileNetV1 深度可分离卷积仅需 $4\,672$ 个参数与约 $1.465 \times 10^7$ 次乘加，相对比值精确等于 $\frac{1}{64} + \frac{1}{9} \approx 0.1267$（约压缩 $7.89$ 倍）。而对于 MobileNetV2，在同样约 $1.5 \times 10^7$ 次乘加预算下，工程上通常将窄瓶颈通道压缩至 $C = 24$ 并取扩展倍率 $t = 6$（内部展开至 $144$ 维空间执行逐通道卷积），此时单个倒置残差块的参数量为 $24 \times 144 + 144 \times 9 + 144 \times 24 = 8\,208$，跨层驻留的瓶颈激活内存较 $64$ 维直筒结构下降了 $62.5\%$，同时在 $144$ 维空间内获得了更强的非线性表征容量。

在此基础上，MobileNetV3 与 MobileNetV4 围绕通道注意力与新型移动芯片的算力带宽比持续演进[^mobilenetv3-ref]。MobileNetV3 在 $t C$ 维扩展空间内嵌入挤压与激励（Squeeze-and-Excitation，简称 SE）通道注意力（经全局平均池化与两层瓶颈全连接生成逐通道门控权重），并用分段多项式硬激活 $\text{h-sigmoid}(x) = \frac{\text{ReLU6}(x + 3)}{6}$ 与 $\text{h-swish}(x) = x \cdot \frac{\text{ReLU6}(x + 3)}{6}$ 替代含指数查表的平滑激活，同时配合架构搜索裁去首尾冗余宽层。近年移动系统级芯片普遍集成高吞吐矩阵 NPU，密集 $1 \times 1$ 投影算力充沛，算术强度极低的 $3 \times 3$ 逐通道卷积反而易受内存带宽制约。为此，MobileNetV4 提出通用倒置瓶颈块（Universal Inverted Bottleneck，简称 UIB），在“$1 \times 1$ 升维前”与“升维后”设置两个可选逐通道卷积槽位，通过组合开关统一涵盖标准倒置瓶颈、前置大核空间滤波的 ConvNeXt 块、低成本扩感受野的双深度卷积块（ExtraDW）以及纯密集前馈网络块（FFN），使网络在带宽受限层偏重高算术强度投影、在感受野受限层叠加双空间滤波，跨移动 CPU、GPU 与 NPU 均衡逼近效率前沿。

[^mobilenetv3-ref]: MobileNetV3 由 Andrew Howard 等人于 2019 年在国际计算机视觉大会（ICCV）发表（《Searching for MobileNetV3》）；MobileNetV4 由 Danfeng Qin 等人于 2024 年在欧洲计算机视觉会议（ECCV）发表（《MobileNetV4, Universal Models for the Mobile Ecosystem》）。

## 分组混洗、硬件访存准则与结构重参数化

在 MobileNetV1 全网乘加量中，$3 \times 3$ 逐通道卷积占比常不足 $5\%$，逾 $90\%$ 的运算集中在 $1 \times 1$ 逐点卷积上。若对 $1 \times 1$ 逐点卷积施加 $G$ 组分组卷积（group convolution），每组仅连接 $\frac{C_{\text{in}}}{G}$ 个输入通道并输出 $\frac{C_{\text{out}}}{G}$ 个通道，可将其算力再削减为 $\frac{1}{G}$；但连续堆叠分组卷积会使第 $g$ 组输出永远局限于第 $g$ 组输入，造成组间信息彻底隔绝。

为在零附加乘加下打通组间壁垒，旷视团队在 ShuffleNetV1 中提出无参数通道混洗（Channel Shuffle）[^shufflenet-ref]。设总通道数 $C = G \times M$（共 $G$ 组，每组 $M$ 通道），通道混洗先将一维通道轴重塑（reshape）为 $(G, M)$ 二维矩阵，转置（transpose）为 $(M, G)$ 后再展平（flatten）回长度 $C$。如此重排后，下一层按序切分的每个新分组都能均匀汇集前一层全部 $G$ 个源分组的特征通道。配套仓库 `code/efficient_arch.py` 中的 `channel_shuffle` 函数实现了这一重排，如下所示。

[^shufflenet-ref]: ShuffleNetV1 由 Xiangyu Zhang、Xinyu Zhou、Mengxiao Lin 与 Jian Sun 于 2018 年在 CVPR 发表（《ShuffleNet, An Extremely Efficient Convolutional Neural Network for Mobile Devices》）；同团队的 Ningning Ma 等人随后在 2018 年 ECCV 发表 ShuffleNetV2（《ShuffleNet V2, Practical Guidelines for Efficient CNN Architecture Design》），确立了直接以目标硬件实测延迟替代单纯 FLOPs 评价高效网络的方法论。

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

通道混洗解决了超低算力预算（如 $40 \sim 150$ 百万次乘加）下的跨组信息交互难题，但在把各类高分低算力网络部署到真实智能手机芯片与嵌入式 GPU 上测速时，工业界却观察到一个醒目的反常现象，即许多账面乘加量（或 FLOPs）完全相同甚至更低的精巧网络，真机推理耗时反而比结构朴素的网络慢出一倍以上。Ningning Ma 等人在 ShuffleNetV2 中对运行期耗时构成展开精细剖析后指出，真机延迟除了取决于算术逻辑单元执行乘加的时间，在极大程度上还受制于片外内存读写带宽带来的访存代价 $M_{\text{mem}}$、芯片并行度利用率以及核函数调度启动开销。围绕缩小理论运算量与真机延迟之间的鸿沟，ShuffleNetV2 推导并实测验证了四条极具普适价值的硬件感知结构设计准则，其核心机理与后续的结构重参数化思想一并汇总于下图中。

![分组卷积通道混洗与训练多分支到推理单路结构重参数化对照。左半部展示形状 `(G, M)` 转置为 `(M, G)` 如何让后续每个分组均匀汇集全部源组特征，并归纳 ShuffleNetV2 真机延迟四准则；右半部展示 RepVGG 如何将训练期的三路并行分支在线性空间零误差折叠合并为推理期单一密集 $3 \times 3$ 卷积。](fig/shuffle_reparam.svg){width=94%}

第一条准则是保持卷积层输入与输出通道宽度相等，能够最小化固定算力预算下的访存代价。考虑一层空间尺寸为 $H \times W$、输入通道为 $C_1$、输出通道为 $C_2$ 的 $1 \times 1$ 逐点卷积，其乘加量为 $B = H W C_1 C_2$。在片上缓存无法装下全部特征图的常规情形下，执行该层至少需要从片外内存读入 $H W C_1$ 个输入元素与 $C_1 C_2$ 个权重参数，并写出 $H W C_2$ 个输出元素。利用基本均值不等式 $C_1 + C_2 \ge 2 \sqrt{C_1 C_2}$ 以及 $C_1 C_2 = \frac{B}{H W}$，总访存元素数 $M_{\text{mem}}$ 满足

$$M_{\text{mem}} = H W (C_1 + C_2) + C_1 C_2 \ge 2 H W \sqrt{C_1 C_2} + \frac{B}{H W} = 2 \sqrt{H W B} + \frac{B}{H W}$$

上式中等号成立的充要条件恰为 $C_1 = C_2$。换言之，在乘加量 $B$ 完全相等的前提下，一旦采用进出通道悬殊的沙漏或纺锤比例（例如 $C_1 : C_2 = 1 : 6$），括号项 $C_1 + C_2$ 就会显著偏离几何均值下界，导致额外多搬运近四成的特征图字节。

第二条准则是过大的分组卷积组数 $G$ 会急剧推高访存代价，应当谨慎控制分组规模。设一层进出等宽（$C_1 = C_2 = C$）的 $1 \times 1$ 分组卷积共有 $G$ 组，其乘加量为 $B = \frac{H W C^2}{G}$，由此反解出维持固定乘加量 $B$ 所需的通道宽度为 $C = \sqrt{\frac{B G}{H W}}$。将其代入总访存元素数表达式可得

$$M_{\text{mem}} = 2 H W C + \frac{C^2}{G} = 2 \sqrt{H W B G} + \frac{B}{H W}$$

可以看到，当设计者为了维持模型表征容量而在增大组数 $G$ 的同时同步加宽总通道数 $C$ 以保持乘加量 $B$ 不变时，输入与输出特征图的访存总量实际上随着 $\sqrt{G}$ 单调膨胀，在实测中极易抵消掉分组减少的算术耗时。

第三条准则是网络结构碎片化（即单块内堆砌多条并行小分支，如多尺度 Inception 或零碎搜索图）会拖慢并行芯片执行效率，因为每条分支都需单独发起核函数、等待同步屏障并驻留多份激活缓冲区。第四条准则是不可忽视逐元素操作（ReLU、残差相加、偏置及低算术强度逐通道操作），它们在 FLOPs 账面上几乎为零，却需对高维特征图做完整的片外读写。遵循这四条准则，ShuffleNetV2 模块入口直接对通道做二分切分（Channel Split），令半数通道原样直通充当恒等特征复用（GhostNet 亦沿类似特征冗余思路，用半数常规 $1 \times 1$ 卷积生成本征特征图，再配廉价线性逐通道变换衍生另一半“幻影”特征图[^ghostnet-ref]），另一半通道流经等宽且不分组的“$1 \times 1$—$3 \times 3$ 逐通道—$1 \times 1$”单路序列，末尾拼接并统一执行通道混洗，把拼接、混洗与下一层切分合为高效连续访存。

[^ghostnet-ref]: GhostNet 由 Kai Han 等人于 2020 年在 CVPR 发表（《GhostNet, More Features from Cheap Operations》）；同样从减少特征冗余出发的还有 Sachin Mehta 等人提出的 ESPNet 系列，利用高效空间金字塔空洞卷积在移动端低算力下获取多尺度大感受野。

仔细体会第三条准则，可看出“训练友好”与“推理友好”对拓扑的相反诉求。训练期多分支短路相当于不同深浅子网络的隐式集成，有助于平滑损失曲面与传导梯度；推理期无分叉的单路密集 $3 \times 3$ 卷积栈（如 VGG）则拥有最高的矩阵单元利用率（可充分发挥 Winograd 快速卷积等底层优化）且仅需两块交替特征缓冲区。Xiaohan Ding 等人提出的 RepVGG 借助结构重参数化（structural reparameterization）统一了两者[^repvgg-ref]。如前图右半部所示，训练期进出等宽（$C$ 维）、步幅为 $1$ 的基本块由“$3 \times 3$ 卷积配批归一化（BN）”“$1 \times 1$ 卷积配 BN”与“恒等映射配 BN”三条并行分支相加后再接外部 ReLU 组成；训练完成后，由于外部 ReLU 之前全是线性仿射变换，离线导出时可通过三步代数变换零误差合并为单一带偏置 $3 \times 3$ 卷积层。

[^repvgg-ref]: RepVGG 由 Xiaohan Ding 等人于 2021 年在 CVPR 发表（《RepVGG, Making VGG-style ConvNets Great Again》），推动结构重参数化成为 YOLOv6、MobileOne 与 FastViT 等端侧骨干的标准推理加速手段。

第一步是批归一化线性折叠（同 6.3.1）。对第 $k \in \{3, 1, 0\}$ 条分支（对应 $3 \times 3$、$1 \times 1$ 与恒等分支，恒等分支视为仅通道对角元 $o=i$ 处为 $1$ 的固定单位卷积核），设原始核为 $W^{\text{raw},(k)}$，BN 滑动均值、方差、缩放与偏移分别为 $\mu^{(k)}, (\sigma^{(k)})^2, \gamma^{(k)}, \beta^{(k)}$，则第 $o$ 个输出通道折叠后的等效核与偏置为

$$W^{(k)}_{o, :, :, :} = \frac{\gamma^{(k)}_o}{\sqrt{(\sigma^{(k)}_o)^2 + \epsilon}} W^{\text{raw},(k)}_{o, :, :, :}, \qquad b^{(k)}_o = \beta^{(k)}_o - \frac{\gamma^{(k)}_o \mu^{(k)}_o}{\sqrt{(\sigma^{(k)}_o)^2 + \epsilon}}$$

第二步是将折叠后的 $1 \times 1$ 核 $W^{(1)}$ 与恒等对角核四周补零扩展为 $3 \times 3$ 核 $\text{pad}(W^{(1)})$ 与 $I^{(0)}$（仅中心坐标 $(1, 1)$ 非零）。第三步利用卷积线性可加性，将三路 $3 \times 3$ 核与三路偏置逐元素相加，合成为单一推理卷积核 $W_{\text{eq}}$ 与偏置 $b_{\text{eq}}$，即

$$X * W^{(3)} + b^{(3)} + X * \text{pad}(W^{(1)}) + b^{(1)} + X * I^{(0)} + b^{(0)} = X * \underbrace{\bigl(W^{(3)} + \text{pad}(W^{(1)}) + I^{(0)}\bigr)}_{W_{\text{eq}}} + \underbrace{\bigl(b^{(3)} + b^{(1)} + b^{(0)}\bigr)}_{b_{\text{eq}}}$$

配套仓库 `code/efficient_arch.py` 中的 `repvgg_fuse_3branch` 函数演示了上述三分支核权重与偏置的离线合并过程（测试脚本 `code/test.py` 验证了合并前后输出数值差异小于 $10^{-14}$，达到双精度浮点舍入极限），其核心实现如下所示。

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

这一思想随后被推广至移动端深度可分离骨干（例如苹果团队提出的 MobileOne 将重参数化引入过度参数化的多分支逐通道卷积与逐点卷积），在不增加推理期哪怕一个额外参数和一条额外分支的前提下，普遍带来 $1\%$ 至 $2\%$ 的无损准确率提升与亚毫秒级端侧延迟。

## 复合缩放定律与 EfficientNet 演进

确立微观算子之后，架构设计面临的宏观系统问题是模型放大（model scaling），即当部署目标从毫瓦级穿戴设备扩展至车载域控制器或边缘服务器时，如何按比例放大轻量基线以最高效地换取精度增益。传统实践常孤立放大单一维度（仅加深层数 $d$、仅加宽通道 $w$ 或仅提升输入分辨率 $r$），但 Mingxing Tan 与 Quoc V. Le 的受控实验表明，单维放大会迅速撞上精度饱和天花板[^efficientnet-ref]。其耦合机理如下图所示，更高分辨率 $r$ 令同一目标跨越更多像素，必须同步加深层数 $d$ 扩大感受野以覆盖整体轮廓，并加宽通道 $w$ 容纳涌现出的细粒度纹理；反之固定低模糊图像而一味加深加宽也无从提取已丢失的细节，故深度、宽度与分辨率三者必须协同缩放。

[^efficientnet-ref]: EfficientNet 由 Mingxing Tan 与 Quoc V. Le 于 2019 年在国际机器学习大会（ICML）发表（《EfficientNet, Rethinking Model Scaling for Convolutional Neural Networks》）；两人随后于 2021 年 ICML 发表 EfficientNetV2（《EfficientNetV2, Smaller Models and Faster Training》），引入早期融合倒置瓶颈与自适应正则渐进训练。

![单维度模型缩放精度饱和与 EfficientNet 三维复合缩放定律对照。孤立放大宽度、深度或输入分辨率均会因感受野与细粒度特征容量失配而迅速遭遇边际收益递减；复合缩放通过统一系数 $\phi$ 按固定幂次协同放大三个维度，持续推移精度与算力的帕累托前沿。](fig/compound_scaling.svg){width=94%}

为了将这一经验耦合规律转化为严谨的定量设计准则，EfficientNet 提出了复合缩放定律（compound scaling method）。设基线骨干网络的各阶段层数为 $\hat{L}_i$、通道宽度为 $\hat{C}_i$、输入图像空间尺寸为 $\hat{H} \times \hat{W}$。引入一个由用户根据目标硬件算力档位指定的单一复合系数 $\phi \ge 0$，令网络深度倍率 $d$、宽度倍率 $w$ 与空间分辨率倍率 $r$ 统一按 $\phi$ 的指数幂协同增长，具体缩放方程与算力归一化约束为

$$d = \alpha^\phi, \quad w = \beta^\phi, \quad r = \gamma^\phi \qquad \text{满足} \quad \alpha \cdot \beta^2 \cdot \gamma^2 \approx 2, \quad \alpha \ge 1, \; \beta \ge 1, \; \gamma \ge 1$$

理解约束条件中为何 $\alpha$ 为一次方而 $\beta$ 与 $\gamma$ 均为平方，只需对照标准卷积或倒置残差块的乘加量公式 $\text{MACs} \propto L \cdot H \cdot W \cdot C_{\text{in}} \cdot C_{\text{out}}$。当网络层数放大为 $d$ 倍时，串联层数线性增加，总乘加量随之变为 $d$ 倍；当所有层的通道数同步放大为 $w$ 倍时，任意卷积层的输入通道 $C_{\text{in}}$ 与输出通道 $C_{\text{out}}$ 同时乘上 $w$，导致单层乘加量按 $w^2$ 平方增长；当输入图像的宽和高同步放大为 $r$ 倍时，特征图像素总数 $H \times W$ 同样按 $r^2$ 平方增长。三者相乘，缩放后整网的总乘加量（及总 FLOPs）精确变为基线网络的 $d \cdot w^2 \cdot r^2 = (\alpha \cdot \beta^2 \cdot \gamma^2)^\phi$ 倍。通过施加归一化约束 $\alpha \cdot \beta^2 \cdot \gamma^2 \approx 2$，每当用户将复合系数 $\phi$ 调高 $1$ 个单位，整网理论算力开销便近似翻一番（约为基线的 $2^\phi$ 倍）。配套仓库 `code/efficient_arch.py` 中的 `compound_scale_cost` 函数实现了该缩放倍率与算力预算核算，代码如下所示。

```python
def compound_scale_cost(phi, alpha=1.2, beta=1.1, gamma=1.15):
    """按复合缩放系数 phi 计算网络深度、宽度、分辨率倍率与相对算力倍率。"""
    depth_mul = alpha ** phi
    width_mul = beta ** phi
    res_mul = gamma ** phi
    flops_mul = depth_mul * (width_mul ** 2) * (res_mul ** 2)
    return {"d": depth_mul, "w": width_mul, "r": res_mul, "flops_mul": flops_mul}
```

在实际构造 EfficientNet-B0 至 B7 模型族时，研发先固定 $\phi = 0$ 通过多目标架构搜索得到约 $3.9 \times 10^8$ 次乘加的轻量基线 B0，再在 $\phi = 1$ 处做低成本网格搜索确定 $\alpha = 1.2, \beta = 1.1, \gamma = 1.15$（满足 $\alpha \beta^2 \gamma^2 \approx 1.92 \approx 2$），随后直接递增 $\phi$ 生成完整模型族，在同等 ImageNet 精度下较同期 ResNet 缩减参数与算力 $4$ 至 $8$ 倍。针对大档位型号超高分辨率引发训练显存暴涨及浅层逐通道卷积算术强度过低两项痛点，后续的 EfficientNetV2 将前三个浅层阶段的 `MBConv` 替换为融合倒置瓶颈块（`Fused-MBConv`，用单层密集 $3 \times 3$ 升维卷积替代“$1 \times 1$ 升维加 $3 \times 3$ 逐通道”拆分），控制最大推理分辨率上限，并引入随训练轮次同步放大图像尺寸与 Dropout、Mixup 正则强度的渐进式学习，将训练速度提升了 $5$ 至 $11$ 倍。

## 卷积与视觉自注意力混合高效骨干

回顾 6.2.1 与 6.2.6，标准视觉 Transformer（ViT）将图像切分为 $N = \frac{H W}{P^2}$ 个图像块词元（patch tokens），全程计算全局多头自注意力。直接将纯 ViT 部署至端侧芯片面临三重阻碍。其一是缺乏卷积的平移等变局部归纳偏置（inductive bias），中小数据规模下轻量纯 ViT 收敛精度不及同级卷积网络；其二是自注意力复杂度 $O(N^2 D)$ 随词元数平方爆炸，当密集检测与分割将输入推高至 $512 \times 512$ 或 $1024 \times 1024$ 时，$N$ 增至数千乃至上万，端侧芯片难以承受；其三是张量频繁转置重排、层归一化与逐行指数归约 Softmax 的算术强度低，在移动 NPU 上效率远逊于规整二维卷积。为此，移动端视觉骨干演进出“早期高分辨率用卷积、晚期低分辨率引注意力”的分阶段混合金字塔，其结构与后文动态词元合并如下图所示。

![卷积与视觉自注意力混合分阶段金字塔及推理期动态视觉词元合并示意。上半部展示四阶段混合骨干在浅层高分辨率阶段利用倒置瓶颈或重参数化卷积注入局部偏置并逐级下采样，仅在深层低分辨率紧凑网格上引入折叠注意力或线性复杂度可分离自注意力；下半部展示二分软匹配词元合并（ToMe）通过奇偶二分匹配与覆盖权重加权平均动态压缩冗余背景词元。](fig/hybrid_vit_tome.svg){width=94%}

如上图上半部所示，一个典型的四阶段混合骨干遵循清晰的空间分辨率递减分工。在空间尺寸为 $\frac{H}{4} \times \frac{W}{4}$ 与 $\frac{H}{8} \times \frac{W}{8}$ 的阶段 1 至阶段 2，像素网格稠密而语义尚处边缘、角点与局部纹理层级，此时完全采用 `MBConv`、`Fused-MBConv` 或重参数化卷积块提取局部特征并执行步幅为 $2$ 的空间下采样，既注入了稳健的平移等变偏置，又彻底避开了高分辨率下 $O(N^2)$ 自注意力的算力灾难。当特征图进入空间尺寸缩减为 $\frac{H}{16} \times \frac{W}{16}$（如 $14 \times 14$）与 $\frac{H}{32} \times \frac{W}{32}$（如 $7 \times 7$）的阶段 3 至阶段 4 后，网格词元总数已压缩至几十到两百个量级，而高层语义识别（如判断画面两端两个远距物体的交互关系）恰恰亟需全局感受野，此时再接入精心裁剪的轻量注意力模块，便能以极小的延迟代价捕获全局上下文。

围绕深层轻量注意力与浅层卷积的具体衔接方式，代表性工作形成了三条演进路线[^hybrid-vit-ref]。第一条是苹果团队 MobileViT 提出的跨窗折叠注意力路线。特征图 $X \in \mathbb{R}^{H' \times W' \times C}$ 先经局部 $3 \times 3$ 与 $1 \times 1$ 卷积编码邻域，随后保留二维结构划分为若干 $h \times w$（窗内像素数 $P = h w$）的不重叠小网格，通过展开（unfold）仅令各网格内处于**相同相对偏移位置**的像素组成长度 $\frac{H' W'}{P}$ 的短序列执行自注意力，折叠还原后再与局部特征融合。依托“局部卷积覆盖邻域、同偏移注意力贯通全图”的两级配合，每个像素均获得全局感受野，同时注意力平方项开销由 $O((H' W')^2)$ 降至 $O\!\left(\frac{(H' W')^2}{P}\right)$。

[^hybrid-vit-ref]: MobileViT 与引入可分离自注意力的 MobileViTv2 由 Sachin Mehta 与 Mohammad Rastegari 于 2022 年国际学习表征会议（ICLR）及后续工作中提出；延迟驱动的混合网络 EfficientFormer 由 Yanyu Li 等人于 2022 年神经信息处理系统大会（NeurIPS）发表；融合重参数化混洗器与线性注意力的 FastViT 由 Pavan Kumar Anasosalu Vasu 等人于 2023 年 ICCV 发表。

第二条是 MobileViTv2 提出的线性复杂度可分离自注意力（separable self-attention）。该方法省去了构造 $N \times N$ 两两词元内积矩阵的昂贵步骤，改用单通道潜投影生成长度为 $N$ 的标量重要性分数，经一次一维 Softmax 归一化后对键矩阵做加权求和，凝练出唯一的 $D$ 维全局上下文向量 $c_{\text{ctx}} \in \mathbb{R}^D$，再将其广播与经值投影和门控激活的各词元逐元素相乘输出。整套运算仅含线性投影、一维归约与逐元素广播乘，把时空复杂度严格降至线性阶 $O(N D)$，彻底消除了大注意力矩阵的片外带宽占用。第三条是真机延迟驱动的硬件友好混合路线，包括双流交叉少量全局潜词元的 Mobile-Former，以及统一前三个阶段四维卷积张量排布加批归一化以规避张量重排与层归一化延迟的 EfficientFormer 和 FastViT（其中 FastViT 进一步将浅层逐通道卷积的残差恒等分支在推理期重参数化折叠进卷积核中心，连残差加法的内存驻留也一并省去，仅在末段低分辨率层启用多头注意力）。

## 推理期动态词元稀疏与词元合并

前文静态骨干对纯蓝天飞鸟与复杂拥挤街景一律执行相同的乘加预算，而自然图像普遍存在大量平滑背景冗余。视觉 Transformer 各词元共享投影权重，天然支持在推理期随层深动态缩减序列长度 $N$ 以获取超线性加速。动态词元剪枝代表工作 DynamicViT 在中间层插入开销不足 $1\%$ 的轻量多层感知机预测头评估各词元重要性，训练期借助 Gumbel-Softmax 可微二值掩码与知识蒸馏做端到端微调，推理期直接按分数硬截断仅保留前 $\lceil \rho N \rceil$ 个前景词元（三级 $\rho = 0.7$ 剪除可削减逾四成算力而精度降幅小于 $0.5\%$）[^dynamic-vit-ref]。

[^dynamic-vit-ref]: DynamicViT 由 Yongming Rao 等人于 2021 年在 NeurIPS 发表（《DynamicViT, Efficient Vision Transformers with Dynamic Token Sparsification》）；免重训二分软匹配词元合并 ToMe 由 Daniel Bolya 等人于 2023 年在 ICLR 发表（《Token Merging, Your ViT But Faster》）。

为免除微调训练并防止直接丢弃破坏背景语义，Daniel Bolya 等人提出词元合并（Token Merging，简称 ToMe），直接复用自注意力层现成的键向量余弦相似度把冗余相似词元合成为聚合词元。为避开串行迭代聚类与全图贪心匹配的长链传递冲突，ToMe 在自注意力与前馈层之间执行奇偶二分软匹配（bipartite soft matching），如前图下半部所示每层合并 $r$ 个词元。第一步按下标奇偶将序列切分为偶数位源集合 $A$ 与奇数位目标集合 $B$（空间相邻背景块恰落入异侧且比较量减半）；第二步从每个 $a \in A$ 仅向 $B$ 中键余弦相似度最高的唯一目标 $b^*(a)$ 引出单向候选边；第三步按相似度降序保留前 $r$ 条边，由于仅有 $A \to B$ 单出度有向边，连接子图必为互不相交的星形图而绝无多跳链冲突；第四步按累计覆盖块数权重 $s$ 并行执行加权特征平均，同步更新 $s_b \leftarrow s_b + \sum_{a \to b} s_a$ 并移除已并入源词元，输出 $N - r$ 个词元。配套仓库 `code/efficient_arch.py` 中的 `tome_merge_step` 实现了该过程，如下所示。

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

完成词元特征合并之后，还有一个至关重要的数值细节决定着能否“免重训即插即用”。假设原本有 $5$ 个完全相同的蓝天键词元，在标准 Softmax 注意力中，它们在分母与分子上总共贡献了 $5$ 份指数权重；当这 $5$ 个词元被合并为单一一个特征相同的聚合词元（此时其覆盖大小 $s_j = 5$）后，如果后续层照常计算普通点积注意力，这片蓝天区域只剩 $1$ 份指数权重，查询词元分配给背景与前景的注意力比例就会发生系统性偏移。为了严格复原合并前的注意力概率分布，ToMe 引入了比例注意力（proportional attention），利用恒等关系 $s_j \exp(z_j) = \exp(z_j + \log s_j)$，只需在自注意力归一化前的对数分数矩阵上加一项由各键词元覆盖大小取自然对数构成的行偏置 $\log s$，修正后的注意力公式为

$$\text{Attention}(Q, K, V, s) = \text{Softmax}\!\left(\frac{Q K^\top}{\sqrt{d_k}} + \mathbf{1} (\log s)^\top\right) V$$

其中 $\mathbf{1}$ 为全 $1$ 列向量，$s = (s_1, \dots, s_{N'})^\top$ 为当前各保留词元的累计覆盖块数向量（配套代码 `code/efficient_arch.py` 中的 `proportional_attention_scores` 与 `code/test.py` 第 5 项测试验证了合并两个相同键词元并施加 $\log s$ 修正后，分配给聚合词元的注意力概率与合并前两词元概率之和精确相等，误差为 $0$）。凭借奇偶二分软匹配与比例注意力这两项无参数机制，ToMe 可以直接挂载到现成开源的 ViT、视频时空 Transformer 乃至扩散生成模型的自注意力层中，在无需任何重新训练的前提下将视觉吞吐量提升约 $2$ 倍，而精度损失控制在零点几个百分点以内。

纵观本小节，从深度可分离卷积、倒置残差线性瓶颈、无参数通道混洗与结构重参数化，到三维复合缩放、卷积自注意力分阶段混合以及动态词元合并，人类研究者围绕特征流形结构与硬件访存特性提炼出了一整套凝练的高效架构原语。然而，面对成百上千种异构移动芯片各异的缓存容量与算子延迟曲线，全靠人工试错为每款芯片逐层调配卷积核尺寸、扩展倍率与混合阶段分界线显然难以为继。紧接着的 6.3.4 将把本小节确立的这些高效积木作为搜索空间原语，系统阐述神经架构搜索（neural architecture search，简称 NAS）与硬件感知延迟预测器如何自动化定制逼近物理极限的专属网络；6.3.5 则将进一步下探至仅有数百千字节静态随机存取内存（SRAM）的微控制器终端，剖析微型机器学习（TinyML）的极低内存网络与片上训练机制。

## 本节核心问题参考解答

对应开篇学习目标中的四组核心问题，下面给出简明参考解答，供学完本小节后对照自检。

关于深度可分离卷积的压缩比推导及倒置残差线性瓶颈原理，标准卷积在空间 $K \times K$ 与通道 $C_{\text{in}} \to C_{\text{out}}$ 上同步耦合，乘加量为 $H W C_{\text{in}} C_{\text{out}} K^2$；深度可分离卷积将其拆解为参数与乘加量各为 $C_{\text{in}} K^2$、$H W C_{\text{in}} K^2$ 的逐通道空间卷积，加上参数与乘加量各为 $C_{\text{in}} C_{\text{out}}$、$H W C_{\text{in}} C_{\text{out}}$ 的 $1 \times 1$ 逐点通道卷积，两者之和与标准卷积之比为 $\frac{1}{C_{\text{out}}} + \frac{1}{K^2}$（取 $K=3$ 时约降为 $\frac{1}{8}$ 至 $\frac{1}{9}$）。MobileNetV2 采用“窄通道输入 $C$—$1 \times 1$ 升维至 $t C$ 配 ReLU6—$3 \times 3$ 逐通道滤波配 ReLU6—$1 \times 1$ 线性降维回 $C$ 并跨层残差相加”的倒置瓶颈，一是因为高维展开空间经 ReLU 截断仍能完整保留低维兴趣流形，而降维至窄瓶颈 $C$ 时若施加 ReLU 会截断负半轴摧毁浓缩流形信息，故窄瓶颈输出端须保持纯线性无激活；二是因为将残差连接置于窄瓶颈之间可令跨块驻留的片外激活内存缩减为原来的 $\frac{1}{t}$。

关于无参数通道混洗、等宽最小访存准则与结构重参数化，连续堆叠分组逐点卷积会导致各组特征彼此孤立，通道混洗将长度为 $G M$ 的通道维逻辑重塑为 $(G, M)$、转置为 $(M, G)$ 再展平，无需任何参数与浮点乘加即可令下一层每个分组均匀汇集前一层全部 $G$ 个分组的特征。在固定乘加量 $B = H W C_1 C_2$ 的 $1 \times 1$ 卷积中，总访存元素数 $M_{\text{mem}} = H W (C_1 + C_2) + C_1 C_2 \ge 2 \sqrt{H W B} + \frac{B}{H W}$，由均值不等式知当且仅当进出通道等宽 $C_1 = C_2$ 时访存代价达到最小值。RepVGG 在训练期采用“$3 \times 3$ 卷积配 BN、$1 \times 1$ 卷积配 BN、恒等映射配 BN”三分支并行相加后接 ReLU 以保障梯度流通，推理导出时先将各分支 BN 线性折叠进各自卷积核与偏置，再将 $1 \times 1$ 核与单位对角核四周补零对齐为 $3 \times 3$，利用卷积线性可加性把三路核权重与偏置对应相加，零误差合并为单一密集 $3 \times 3$ 卷积以消除分支内存驻留与碎片调度开销。

关于复合缩放算力约束及卷积注意力混合降本机理，EfficientNet 令深度 $d = \alpha^\phi$、宽度 $w = \beta^\phi$、分辨率 $r = \gamma^\phi$ 协同放大；由于层数线性放大算力，而通道宽度（进出通道同乘 $w$）与图像宽高（像素同乘 $r$）各自平方级放大算力，总乘加量倍率为 $d \cdot w^2 \cdot r^2 = (\alpha \beta^2 \gamma^2)^\phi$，施加约束 $\alpha \beta^2 \gamma^2 \approx 2$ 即可使 $\phi$ 每增 $1$ 时总算力近似翻倍。面对标准 ViT 全局自注意力 $O(N^2 D)$ 平方开销与缺乏局部偏置的端侧瓶颈，分阶段混合骨干在浅层高分辨率阶段利用轻量或重参数化卷积提取局部纹理并下采样，仅在深层低分辨率小网格上启用注意力；MobileViT 借助跨窗同相对位置折叠展开缩减注意力序列长度，MobileViTv2 的可分离自注意力则通过一维归一化上下文摘要向量配逐元素广播门控把复杂度严格降至线性阶 $O(N D)$。

关于奇偶二分软匹配词元合并与比例注意力修正，ToMe 在每层将 $N$ 个词元按下标奇偶划分为源集合 $A$ 与目标集合 $B$，只从每个 $a \in A$ 向 $B$ 中键向量余弦相似度最高的唯一目标引出单向边，截取前 $r$ 条高相似度边构成无链式冲突的星形子图，按累计覆盖块数权重 $s$ 并行执行加权特征平均并更新 $s_b \leftarrow s_b + s_a$，在免重训下逐层将序列压缩至 $N - r$。由于合并后单个词元代表了 $s_j$ 个原始图像块，后续注意力层须在对数分数上加偏置 $\log s_j$，利用 $\exp(z_j + \log s_j) = s_j \exp(z_j)$ 使聚合词元获得与其覆盖原始块数成正比的注意力权重，保持合并前后注意力分布一致。

## 参考来源

- Andrew G. Howard 等，MobileNets, Efficient Convolutional Neural Networks for Mobile Vision Applications（arXiv 1704.04861，2017 年），以及 Mark Sandler 等，MobileNetV2, Inverted Residuals and Linear Bottlenecks，《Proceedings of the IEEE/CVF Conference on Computer Vision and Pattern Recognition》（CVPR，2018 年），深度可分离卷积拆解、兴趣流形几何分析与倒置残差线性瓶颈设计
- Xiangyu Zhang 等，ShuffleNet, An Extremely Efficient Convolutional Neural Network for Mobile Devices（CVPR，2018 年），以及 Ningning Ma 等，ShuffleNet V2, Practical Guidelines for Efficient CNN Architecture Design，《Proceedings of the European Conference on Computer Vision》（ECCV，2018 年），分组逐点卷积、无参数通道混洗与直接面向真机访存延迟的四条高效架构准则
- Xiaohan Ding 等，RepVGG, Making VGG-style ConvNets Great Again（CVPR，2021 年），训练期多分支残差拓扑向推理期单路密集 $3 \times 3$ 卷积的代数等价结构重参数化方法
- Mingxing Tan 与 Quoc V. Le，EfficientNet, Rethinking Model Scaling for Convolutional Neural Networks，《Proceedings of the 36th International Conference on Machine Learning》（ICML，2019 年），以及 EfficientNetV2, Smaller Models and Faster Training（ICML，2021 年），深度、宽度与分辨率协同的复合缩放定律、早期融合倒置瓶颈与渐进式分辨率训练
- Sachin Mehta 与 Mohammad Rastegari，MobileViT, Light-weight, General-purpose, and Mobile-friendly Vision Transformer，《International Conference on Learning Representations》（ICLR，2022 年），以及 Daniel Bolya 等，Token Merging, Your ViT But Faster（ICLR，2023 年），卷积与视觉自注意力分阶段混合骨干、可分离线性自注意力与奇偶二分软匹配动态词元合并
- 麻省理工学院韩松（Song Han）教授公开课程 MIT 6.5940《TinyML and Efficient Deep Learning Computing》第 7 讲（Efficient Neural Network Architectures），轻量卷积、访存瓶颈剖析、复合缩放与移动端视觉 Transformer 架构体系
