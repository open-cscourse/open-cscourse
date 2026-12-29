# 高效网络结构

在 6.3.1 与 6.3.2 中，量化、剪枝与知识蒸馏均以训练成型的重型神经网络为起点，通过缩减数值位宽、剔除冗余连接或迁移教师软分布来降低开销。然而，事后压缩的效率上限终究受制于基础骨干的计算图拓扑。倘若原始模型像 VGG 那样堆叠数百通道的密集 $3 \times 3$ 卷积，或者像标准视觉自注意力网络（Vision Transformer，简称 ViT，将图像切分为块序列并全程执行全局自注意力的视觉骨干，见 6.2.6）那样从浅层高分辨率开始就在数千个图像块之间计算两两内积，即便叠加激进的低比特量化与剪枝，其固有的庞大算力与内存带宽消耗依然难以满足移动终端与车载控制器的毫秒级预算。

一旦从源头设计轻量级网络，工程实践又会迎面撞上一重尖锐的系统悖论，即单纯削减理论浮点运算次数（floating-point operations，简称 FLOPs）或乘加运算次数（multiply-accumulate operations，简称 MACs，指一次乘法配一次累加的复合运算次数，常规口径下 1 次乘加对应 2 次浮点运算），在真实的移动中央处理器（central processing unit，简称 CPU）、图形处理器（graphics processing unit，简称 GPU）或专用神经网络处理器（neural processing unit，简称 NPU，面向张量乘加硬化设计的加速芯片）上往往换不来等比例的墙钟推理加速，甚至频繁出现理论算力减半而实测延迟不降反升的性能悬崖。造成这一悬崖的物理根源集中在三方面。第一，拆分卷积核会导致算术强度（arithmetic intensity，即每从外部存储器读写一字节数据所支撑的算术运算次数）急剧跌落，使算力受限的密集矩阵乘退化为带宽受限的数据搬运；第二，大量细粒度逐通道算子与逐元素激活切割了并行流水线，反复触发核函数调度与同步开销；第三，复杂的多分支残差拓扑迫使多份高分辨率激活张量同时驻留在片外动态随机存取存储器（dynamic random-access memory，简称 DRAM，容量大但读写延迟与功耗远高于片上缓存的主存储器）中，推高了片外访存代价（memory access cost，记作 $M_{\text{mem}}$，以与乘加运算次数 MACs 严格区分）。真正高效的网络结构，必须同步顺应特征空间的数学冗余规律与硬件存储层次约束。

## 空间与通道解耦及倒置残差线性瓶颈

审视 6.1.4 的标准二维多通道卷积可以定位算力冗余的源头。设输入特征图为 $X \in \mathbb{R}^{H \times W \times C_{\text{in}}}$，四维卷积核为 $W \in \mathbb{R}^{K \times K \times C_{\text{in}} \times C_{\text{out}}}$，步幅为 1 且零填充保持空间尺寸不变时输出 $Y \in \mathbb{R}^{H \times W \times C_{\text{out}}}$（推理期偏置开销可忽略）。计算单个输出位置 $Y_{h, w, o}$ 须在 $K \times K$ 空间邻域与全部 $C_{\text{in}}$ 个输入通道上同步加权求和，整层参数量 $P_{\text{std}}$ 与总乘加量 $\text{MACs}_{\text{std}}$ 为

$$P_{\text{std}} = C_{\text{in}} C_{\text{out}} K^2, \qquad \text{MACs}_{\text{std}} = H W C_{\text{in}} C_{\text{out}} K^2$$

标准卷积把空间邻域提取（因子 $K^2$）与跨通道组合（因子 $C_{\text{in}} C_{\text{out}}$）耦合在同一四维张量内。早期探索如 SqueezeNet 的 Fire 模块先用窄 $1 \times 1$ 挤压卷积将输入通道压缩至四分之一到八分之一，再送入并行 $1 \times 1$ 与 $3 \times 3$ 扩展卷积，在维持 AlexNet 同级精度下将参数体积缩减约 50 倍[^633-squeezenet]。

[^633-squeezenet]: SqueezeNet 由 Forrest N. Iandola 等人于 2016 年提出（《SqueezeNet: AlexNet-level accuracy with 50x fewer parameters and <0.5MB model size》），开创了用 $1 \times 1$ 挤压层削减后续 $3 \times 3$ 卷积输入通道数的轻量化思路。

Andrew G. Howard 等人在 MobileNetV1 中将空间滤波与通道投影彻底剥离，用串联的两步轻量算子构成深度可分离卷积（depthwise separable convolution，将多通道卷积分解为单通道独立空间滤波与逐像素跨通道线性投影的组合结构）[^633-mobilenetv1]。第一步逐通道卷积（depthwise convolution，亦称深度卷积）为每个输入通道单独配置一个 $K \times K \times 1$ 空间核，仅在单通道平面内滑动滤波而不跨通道相加，参数量为 $C_{\text{in}} K^2$，乘加量为 $H W C_{\text{in}} K^2$。第二步逐点卷积（pointwise convolution）用 $C_{\text{out}}$ 个 $1 \times 1 \times C_{\text{in}}$ 卷积核在每个像素处执行跨通道线性组合，参数量为 $C_{\text{in}} C_{\text{out}}$，乘加量为 $H W C_{\text{in}} C_{\text{out}}$。两步合计与标准卷积的比值为

$$\frac{P_{\text{dsc}}}{P_{\text{std}}} = \frac{\text{MACs}_{\text{dsc}}}{\text{MACs}_{\text{std}}} = \frac{H W C_{\text{in}} K^2 + H W C_{\text{in}} C_{\text{out}}}{H W C_{\text{in}} C_{\text{out}} K^2} = \frac{1}{C_{\text{out}}} + \frac{1}{K^2}$$

取常用 $3 \times 3$ 窗口（$K = 3$）且 $C_{\text{out}} \in [64, 512]$ 时，参数量与乘加量直接降至标准卷积的八分之一到九分之一，ImageNet 顶层准确率仅回退约 1 个百分点。MobileNetV1 同时提供全局宽度乘子 $\alpha \in (0, 1]$ 与分辨率乘子 $\rho \in (0, 1]$，按 $\alpha^2 \rho^2$ 平滑缩放总乘加量。两步算子解耦如下图所示。

[^633-mobilenetv1]: MobileNetV1 由 Andrew G. Howard 等人于 2017 年提出（《MobileNets: Efficient Convolutional Neural Networks for Mobile Vision Applications》），确立了深度可分离卷积与宽度、分辨率双乘子在移动端视觉骨干中的基础地位。

![标准多通道卷积与深度可分离卷积的两步算子解耦对比，将空间滤波与跨通道线性投影剥离后乘加量降至原有的八分之一到九分之一。](fig/depthwise_separable.svg){width=92%}

尽管 MobileNetV1 大幅削减了运算量，工程师检视其收敛权重时却发现逐通道卷积层中有相当比例的 $3 \times 3$ 核退化成了全零矩阵，且直筒结构缺乏残差捷径导致加深后难以收敛。Mark Sandler 等人在 MobileNetV2 中阐明了死神经元背后的流形几何机理，并提出倒置残差与线性瓶颈模块（inverted residual with linear bottleneck，常简记为 MBConv）[^633-mobilenetv2]。

[^633-mobilenetv2]: MobileNetV2 由 Mark Sandler、Andrew Howard 等人于 2018 年在计算机视觉与模式识别会议（CVPR）发表（《MobileNetV2: Inverted Residuals and Linear Bottlenecks》），成为后续移动端卷积网络与搜索空间的核心积木。

对照 6.1.4 的 ResNet 经典瓶颈块可以看出“倒置”的含义。经典瓶颈呈“两头宽、中间窄”的沙漏形（如 256 维降维至 64 维做 $3 \times 3$ 卷积再升回 256 维）；MobileNetV2 则呈“两头窄、中间宽”的纺锤形，进出均为低维窄瓶颈（$C$ 维），内部先由 $1 \times 1$ 逐点卷积按扩展倍率 $t$（常取 $t = 6$）升维至 $t C$ 维，并施加有界整流激活 $\text{ReLU6}(x) = \min(\max(0, x), 6)$（整流线性单元 rectified linear unit 简称 ReLU，将负值归零，ReLU6 进一步将上限钳制在 6 以保障低比特整数量化的定点精度），随后在 $t C$ 维空间执行廉价的 $3 \times 3$ 逐通道卷积与 ReLU6，最后经 $1 \times 1$ 逐点卷积线性投影回窄瓶颈 $C$ 维，在步幅为 1 且进出等宽时直接与窄瓶颈输入做残差相加。两种瓶颈拓扑对比如下图所示。

![经典沙漏形残差瓶颈与倒置残差线性瓶颈及通用倒置瓶颈结构对比，在窄通道上保持纯线性输出以保护低维流形并缩减跨块片外激活内存。](fig/inverted_residual.svg){width=92%}

模块末尾降回窄通道 $C$ 时省去非线性激活而保持纯线性输出，兼顾了低维流形保护与端侧峰值内存控制。一方面，深层有效语义通常嵌入在低维兴趣流形（manifold of interest）中；特征先投射至高维空间 $t C$ 再经 ReLU6 截断时，只要 $t C$ 远高于内在流形维数，正半轴通道仍保留足以重构流形的独立投影并获得分段非线性表达力，而浓缩回窄瓶颈 $C$ 时几乎每个通道都承载非冗余坐标，若再施加 ReLU 归零负半轴会直接损毁半数流形信号。另一方面，将残差捷径置于窄通道 $C$ 之间，可使跨块驻留 DRAM 的激活体积缩减为宽通道方案的 $\frac{1}{t}$；内部 $t C$ 维中间张量因逐通道卷积无跨通道依赖，推理引擎可按通道分块在片上缓存内将“升维、逐通道滤波、降维”流水融合，免去在 DRAM 中物化整张 $H \times W \times t C$ 特征图。下面的 `conv_cost_profile` 函数给出了三类模块的开销核算实现。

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

以 $H = W = 56$、$C_{\text{in}} = C_{\text{out}} = 64$、$K = 3$ 代入核算，标准卷积需 $36\,864$ 个参数与约 $1.156 \times 10^8$ 次乘加；深度可分离卷积仅需 $4\,672$ 个参数与约 $1.465 \times 10^7$ 次乘加，比值恰为 $\frac{1}{64} + \frac{1}{9} \approx 0.1267$（压缩 $7.89$ 倍）。在相近算力档位下，MobileNetV2 常将窄瓶颈压至 $C = 24$ 并取 `expand_ratio` 为 6（内部展开至 144 维），单块参数量为 $8\,208$，跨块驻留激活字节数较 64 维直筒结构下降 $62.5\%$，却在 144 维空间拥有更强非线性表征力。

MobileNetV3 与 MobileNetV4 围绕通道重标定和新型移动芯片特性持续演进[^633-mobilenetv34]。MobileNetV3 在扩展空间嵌入挤压与激励（Squeeze-and-Excitation，简称 SE，经全局池化与两层瓶颈全连接生成通道门控权重的注意力机制），用分段多项式硬激活 $\text{h-sigmoid}(x) = \frac{\text{ReLU6}(x + 3)}{6}$ 与 $\text{h-swish}(x) = x \cdot \frac{\text{ReLU6}(x + 3)}{6}$ 替代指数运算并裁去首尾冗余通道。近年移动芯片普遍集成高吞吐矩阵 NPU，密集 $1 \times 1$ 投影算力充沛，低算术强度的 $3 \times 3$ 逐通道卷积反而受限于内存带宽；为此 MobileNetV4 提出通用倒置瓶颈（Universal Inverted Bottleneck，简称 UIB），在 $1 \times 1$ 升维前后设置两个可独立开关的逐通道卷积槽位，统一涵盖标准 MBConv、前置大核 ConvNeXt 块、双深度卷积块（ExtraDW）与纯密集前馈块（FFN），跨移动 CPU、GPU 与 NPU 均衡逼近效率前沿。

[^633-mobilenetv34]: MobileNetV3 由 Andrew Howard 等人于 2019 年在国际计算机视觉大会（ICCV）发表（《Searching for MobileNetV3》）；MobileNetV4 由 Danfeng Qin 等人于 2024 年在欧洲计算机视觉会议（ECCV）发表（《MobileNetV4: Universal Models for the Mobile Ecosystem》）。

## 分组混洗、访存代价准则与结构重参数化

在 MobileNetV1 全网乘加量中，$3 \times 3$ 逐通道卷积占比不足 $5\%$，逾 $90\%$ 集中在 $1 \times 1$ 逐点卷积上。对 $1 \times 1$ 逐点卷积施加分组卷积（group convolution，将进出通道均分为 $G$ 个互不交叉的子组、每组仅在 $\frac{C_{\text{in}}}{G}$ 到 $\frac{C_{\text{out}}}{G}$ 通道间连接的稀疏卷积）可将其算力再削减为 $\frac{1}{G}$，但连续堆叠分组卷积会使第 $g$ 组输出永远局限于第 $g$ 组输入，造成组间信息隔绝。

为在零附加乘加下打通组间壁垒，ShuffleNetV1 提出了无参数通道混洗（Channel Shuffle）[^633-shufflenet]。设总通道数 $C = G \times M$（$G$ 组，每组 $M$ 通道），通道混洗先将一维通道轴逻辑重塑为 $(G, M)$ 矩阵，转置为 $(M, G)$ 后再展平回长度 $C$，使下一层按序切分的每个新分组都能均匀汇集前一层全部 $G$ 个源分组的特征。下面的 `channel_shuffle` 函数实现了该下标转置重排。

[^633-shufflenet]: ShuffleNetV1 由 Xiangyu Zhang 等人于 2018 年在 CVPR 发表（《ShuffleNet: An Extremely Efficient Convolutional Neural Network for Mobile Devices》）；同团队 Ningning Ma 等人随后在 2018 年 ECCV 发表 ShuffleNetV2（《ShuffleNet V2: Practical Guidelines for Efficient CNN Architecture Design》），确立了以硬件实测延迟指导架构设计的方法论。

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

通道混洗解决了低算力下的跨组交互难题，但实测表明许多账面 FLOPs 相同的网络在真机上的推理耗时相差一倍以上。Ningning Ma 等人在 ShuffleNetV2 中剖析指出，真机延迟同时受制于片外访存代价 $M_{\text{mem}}$、芯片并行度与核函数调度开销，进而推导出四条硬件感知准则。通道混洗与遵循四准则构造的 ShuffleNetV2 基本块如下图所示。

![分组卷积后的无参数通道混洗索引转置机理与 ShuffleNetV2 等宽二分切分低访存模块结构。](fig/channel_shuffle_mem.svg){width=92%}

第一条准则是保持卷积进出通道等宽，以最小化固定乘加预算下的访存代价。设空间尺寸 $H \times W$、输入通道 $C_1$、输出通道 $C_2$ 的 $1 \times 1$ 卷积乘加量为 $B = H W C_1 C_2$。片上缓存装不下整张特征图时，至少需读入 $H W C_1$ 个输入与 $C_1 C_2$ 个权重并写出 $H W C_2$ 个输出。由均值不等式 $C_1 + C_2 \ge 2 \sqrt{C_1 C_2}$ 及 $C_1 C_2 = \frac{B}{H W}$，总访存元素数满足

$$M_{\text{mem}} = H W (C_1 + C_2) + C_1 C_2 \ge 2 H W \sqrt{C_1 C_2} + \frac{B}{H W} = 2 \sqrt{H W B} + \frac{B}{H W}$$

等号当且仅当 $C_1 = C_2$ 时成立；若采用 $1 : 6$ 悬殊比例，相同乘加量 $B$ 下特征图读写流量会比等宽设计高出逾四成。

第二条准则是过大分组数 $G$ 会推高访存代价。对进出等宽（$C_1 = C_2 = C$）的 $G$ 组 $1 \times 1$ 卷积，固定乘加量 $B = \frac{H W C^2}{G}$ 时需同步加宽通道 $C = \sqrt{\frac{B G}{H W}}$，代入得总访存元素数

$$M_{\text{mem}} = 2 H W C + \frac{C^2}{G} = 2 \sqrt{H W B G} + \frac{B}{H W}$$

可见特征图访存随 $\sqrt{G}$ 单调递增，盲目增大组数省下的算术耗时极易被内存带宽开销抵消。

第三条准则是抑制结构碎片化，避免单块内堆砌多条并行小分支引发频繁核函数启动、同步等待与多份激活驻留。第四条准则是不可忽视逐元素操作（ReLU、残差相加、偏置及逐通道滤波），它们账面 FLOPs 极低却消耗大量 DRAM 带宽。遵循四条准则，ShuffleNetV2 模块入口做通道二分切分，左半 $\frac{C}{2}$ 通道原样直通实现零成本特征复用（GhostNet 亦利用通道冗余，以半数常规卷积生成本征特征图再配廉价逐通道线性变换衍生另一半“幻影”特征图[^633-ghostnet]），右半 $\frac{C}{2}$ 通道流经等宽且不分组的“$1 \times 1$、$3 \times 3$ 逐通道、$1 \times 1$”单路序列，末尾用通道拼接替代残差相加并紧接通道混洗，将拼接、混洗与下层切分合为连续内存访问。

[^633-ghostnet]: GhostNet 由 Kai Han 等人于 2020 年在 CVPR 发表（《GhostNet: More Features from Cheap Operations》）；同样从减少特征冗余出发的还有 ESPNet 系列，利用分层空洞卷积在低算力下获取多尺度感受野。

第三条准则还折射出训练拓扑与推理拓扑的对立诉求。训练期多分支残差相当于不同深度子网络的隐式集成，有助于平滑损失曲面；推理期无分叉的单路密集 $3 \times 3$ 卷积栈（如 VGG）则拥有最高的矩阵单元与 Winograd 快速卷积利用率，且仅需交替复用两块激活缓冲区。Xiaohan Ding 等人提出的 RepVGG 利用结构重参数化（structural reparameterization，利用线性算子可加性将训练期多分支参数离线等价折叠为推理期单路参数的方法）统一了两者[^633-repvgg]，如下图所示。

[^633-repvgg]: RepVGG 由 Xiaohan Ding 等人于 2021 年在 CVPR 发表（《RepVGG: Making VGG-style ConvNets Great Again》），推动结构重参数化成为 YOLOv6、MobileOne 与 FastViT 等端侧骨干的标准加速手段。

![RepVGG 将训练期三分支并行残差块经批归一化折叠与卷积核补零相加等价合并为推理期单一密集卷积层。](fig/repvgg_reparam.svg){width=92%}

训练期进出等宽（$C$ 维）、步幅为 1 的 RepVGG 块由“$3 \times 3$ 卷积配批归一化（batch normalization，简称 BN，按通道均值方差标准化并做仿射变换的归一化层）”、“$1 \times 1$ 卷积配 BN”与“恒等映射配 BN”三分支相加后接外部 ReLU 组成。训练收敛后，外部 ReLU 之前全是线性仿射变换，离线导出时经三步代数变换即可零误差合并为单一带偏置 $3 \times 3$ 卷积。

第一步执行 BN 线性折叠。记第 $k \in \{3, 1, 0\}$ 分支对应 $3 \times 3$、$1 \times 1$ 与恒等分支（恒等分支视作仅对角元 $o = i$ 处为 1 的固定 $1 \times 1$ 单位核），设原始核为 $W^{\text{raw},(k)}$，BN 均值、方差、缩放与偏移为 $\mu^{(k)}, (\sigma^{(k)})^2, \gamma^{(k)}, \beta^{(k)}$，则第 $o$ 个输出通道折叠后的等效核与偏置为

$$W^{(k)}_{o, :, :, :} = \frac{\gamma^{(k)}_o}{\sqrt{(\sigma^{(k)}_o)^2 + \epsilon}} W^{\text{raw},(k)}_{o, :, :, :}, \qquad b^{(k)}_o = \beta^{(k)}_o - \frac{\gamma^{(k)}_o \mu^{(k)}_o}{\sqrt{(\sigma^{(k)}_o)^2 + \epsilon}}$$

第二步将折叠后的 $1 \times 1$ 核 $W^{(1)}$ 与单位对角核四周补零扩展为仅中心 $(1, 1)$ 非零的 $3 \times 3$ 核 $\text{pad}(W^{(1)})$ 与 $I^{(0)}$。第三步利用卷积线性分配律将三路 $3 \times 3$ 核与偏置逐元素相加，合成为推理核 $W_{\text{eq}}$ 与偏置 $b_{\text{eq}}$

$$X * W^{(3)} + b^{(3)} + X * \text{pad}(W^{(1)}) + b^{(1)} + X * I^{(0)} + b^{(0)} = X * \underbrace{\bigl(W^{(3)} + \text{pad}(W^{(1)}) + I^{(0)}\bigr)}_{W_{\text{eq}}} + \underbrace{\bigl(b^{(3)} + b^{(1)} + b^{(0)}\bigr)}_{b_{\text{eq}}}$$

下面的 `repvgg_fuse_3branch` 函数演示了上述三分支离线合并过程。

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

双精度浮点下，三分支前向求和与合并单核 `(w_eq, b_eq)` 卷积的输出差异小于 $10^{-14}$。该技术推广至移动端深度可分离骨干（如 MobileOne 对逐通道与逐点卷积同时引入过参数化多分支并在推理期折叠）后，在不增加推理期任何参数和分支的前提下稳定带来 1 至 2 个百分点的无损精度提升与亚毫秒级端侧延迟。

## 深度宽度分辨率协同的三维复合缩放

确立微观算子后，宏观架构设计需要解决模型缩放（model scaling）问题，即当部署平台从毫瓦级穿戴终端扩展至高算力车载域控制器时，如何按比例放大轻量基线以最高效地换取精度。传统做法常孤立放大单一维度（仅加深层数倍率 $d$、仅加宽通道倍率 $w$ 或仅调高输入分辨率倍率 $r$），但 Mingxing Tan 与 Quoc V. Le 的受控实验表明，单维放大会迅速撞上精度饱和平台[^633-efficientnet]。

[^633-efficientnet]: EfficientNet 由 Mingxing Tan 与 Quoc V. Le 于 2019 年在国际机器学习大会（ICML）发表（《EfficientNet: Rethinking Model Scaling for Convolutional Neural Networks》）；两人随后于 2021 年 ICML 发表 EfficientNetV2（《EfficientNetV2: Smaller Models and Faster Training》）。

三维参数不可割裂源于感受野与通道容量的物理耦合。更高输入分辨率 $r$ 令同一目标跨越更多像素，必须同步加深层数 $d$ 扩大感受野以覆盖整体轮廓，并同步加宽通道 $w$ 容纳涌现出的细粒度纹理；反之固定模糊低分辨率图像而一味加深加宽也无从提取已丢失的高频细节。单维缩放饱和与三维复合缩放的对比如下图所示。

![孤立放大单一维度的精度饱和现象与 EfficientNet 协调深度、宽度和分辨率的三维复合缩放定律对比。](fig/compound_scaling.svg){width=92%}

EfficientNet 据此提出复合缩放定律（compound scaling），引入由目标算力档位决定的单一复合系数 $\phi \ge 0$，令深度 $d$、宽度 $w$ 与分辨率 $r$ 按幂次协同增长并满足归一化算力约束

$$d = \alpha^\phi, \quad w = \beta^\phi, \quad r = \gamma^\phi \qquad \text{满足} \quad \alpha \cdot \beta^2 \cdot \gamma^2 \approx 2, \quad \alpha \ge 1, \; \beta \ge 1, \; \gamma \ge 1$$

约束中 $\alpha$ 取一次幂而 $\beta, \gamma$ 取二次幂，直接源于卷积乘加量关系 $\text{MACs} \propto L \cdot H \cdot W \cdot C_{\text{in}} \cdot C_{\text{out}}$。层数放大 $d$ 倍使串联总算力线性增至 $d$ 倍；通道数放大 $w$ 倍使进出通道 $C_{\text{in}}, C_{\text{out}}$ 同乘 $w$，算力按 $w^2$ 增长；图像宽高放大 $r$ 倍使像素数 $H \times W$ 按 $r^2$ 增长。缩放后整网总乘加量变为基线的 $d \cdot w^2 \cdot r^2 = (\alpha \beta^2 \gamma^2)^\phi$ 倍，设定 $\alpha \beta^2 \gamma^2 \approx 2$ 后，$\phi$ 每增加 1 则理论算力近似翻倍（约 $2^\phi$ 倍）。下面的 `compound_scale_cost` 函数实现了该缩放核算。

```python
def compound_scale_cost(phi, alpha=1.2, beta=1.1, gamma=1.15):
    """按复合缩放系数 phi 计算网络深度、宽度、分辨率倍率与相对算力倍率。"""
    depth_mul = alpha ** phi
    width_mul = beta ** phi
    res_mul = gamma ** phi
    flops_mul = depth_mul * (width_mul ** 2) * (res_mul ** 2)
    return {"d": depth_mul, "w": width_mul, "r": res_mul, "flops_mul": flops_mul}
```

构造 EfficientNet-B0 至 B7 时，先在 $\phi = 0$ 搜索出约 $3.9 \times 10^8$ 次乘加的基线 B0，再在 $\phi = 1$ 网格搜索定出 $\alpha = 1.2, \beta = 1.1, \gamma = 1.15$（$\alpha \beta^2 \gamma^2 \approx 1.92$），随后递增 $\phi$ 生成完整模型族，同等精度下较 ResNet 缩减参数与算力 4 至 8 倍。针对大档位型号超高分辨率引发训练显存急剧膨胀及浅层逐通道卷积算术强度过低两项短板，EfficientNetV2 将前三个浅层阶段的 MBConv 替换为融合倒置瓶颈（Fused-MBConv，用单层高算术强度的密集 $3 \times 3$ 升维卷积替代“$1 \times 1$ 升维加 $3 \times 3$ 逐通道”拆分），温和封顶推理分辨率，并配合随训练轮次同步调高图像尺寸与 Dropout、Mixup 正则强度的渐进式学习，将训练速度提升 5 至 11 倍。

## 卷积与视觉自注意力分阶段混合骨干

将标准纯 ViT（把图像切为 $N = \frac{H W}{P^2}$ 个块词元并全程计算全局多头自注意力）直接部署至端侧芯片面临三重阻碍。第一是缺乏卷积的平移等变局部归纳偏置（inductive bias，即对输入信号局部平滑与平移不变结构的先验假设），中小容量纯 ViT 收敛精度往往不及同算力卷积网络；第二是全局自注意力复杂度 $O(N^2 D)$ 随词元数平方膨胀，当密集检测与分割将输入推至 $512 \times 512$ 或 $1024 \times 1024$ 时，数千上万词元的 $N \times N$ 注意力矩阵令端侧难以承受；第三是频繁张量重排、层归一化（layer normalization，简称 LayerNorm，沿单词元通道维实时在线统计均值方差而无法在推理期静态折叠的归一化层）与逐行指数归约 Softmax 在移动 NPU 上带宽利用率低。为此，端侧视觉架构演进出“早期高分辨率用轻量卷积、晚期低分辨率引裁剪注意力”的分阶段混合金字塔，如下图所示。

![四阶段空间递减卷积与自注意力混合金字塔及利用一维上下文摘要消除平方矩阵的可分离线性自注意力流程。](fig/hybrid_conv_vit.svg){width=92%}

如上图上栏所示，四阶段混合骨干在空间稠密的阶段 1（$\frac{H}{4} \times \frac{W}{4}$）与阶段 2（$\frac{H}{8} \times \frac{W}{8}$）完全采用 MBConv、Fused-MBConv 或重参数化卷积块提取边缘纹理并执行步幅 2 下采样，既注入平移等变偏置，又避开高分辨率平方算力开销；进入空间浓缩为 $\frac{H}{16} \times \frac{W}{16}$ 与 $\frac{H}{32} \times \frac{W}{32}$ 的阶段 3 与阶段 4 后，网格词元总数已压至几十到两百个以内，此时接入轻量自注意力即可低延迟捕获全局长程关系。

围绕深层轻量注意力机制，代表性工作形成了三条路线[^633-hybrid-vit]。第一条是 MobileViT 的跨窗同偏移折叠注意力，特征图 $X \in \mathbb{R}^{H' \times W' \times C}$ 先经局部 $3 \times 3$ 与 $1 \times 1$ 卷积编码邻域，再划分为 $h \times w$（含 $P = h w$ 像素）不重叠小网格，展开操作仅令各网格内相同相对偏移位置的像素组成长度 $\frac{H' W'}{P}$ 的短序列做自注意力，折叠还原后融合局部特征，既贯通全图感受野又将平方项开销降至 $O\!\left(\frac{(H' W')^2}{P}\right)$。

[^633-hybrid-vit]: MobileViT 与引入可分离自注意力的 MobileViTv2 由 Sachin Mehta 与 Mohammad Rastegari 于 2022 年在国际学习表征会议（ICLR）及后续工作中提出；EfficientFormer 由 Yanyu Li 等人于 2022 年在神经信息处理系统大会（NeurIPS）发表；FastViT 由 Pavan Kumar Anasosalu Vasu 等人于 2023 年在 ICCV 发表。

第二条是如前图下栏所示 MobileViTv2 提出的线性复杂度可分离自注意力（separable self-attention）。给定词元特征 $X \in \mathbb{R}^{N \times D}$，先用单通道潜投影向量 $w_I \in \mathbb{R}^D$ 计算标量分数并经一维 Softmax 归一化得到权重 $\alpha = \text{Softmax}(X w_I) \in \mathbb{R}^N$，据此对键投影 $X W_K$ 加权归约凝练出唯一的全局上下文向量 $c_{\text{ctx}} = \sum_{i=1}^N \alpha_i (X W_K)_i \in \mathbb{R}^D$，再将其广播与门控值投影 $\text{ReLU}(X W_V)$ 逐元素相乘并线性输出，彻底省去 $N \times N$ 矩阵而把时空复杂度严格降至线性阶 $O(N D)$。第三条是硬件延迟驱动路线，包括双流桥接少量全局潜词元的 Mobile-Former，以及前三个阶段全程保持四维卷积排布配可折叠 BN 以规避张量重排与 LayerNorm 延迟的 EfficientFormer 和 FastViT（其中 FastViT 还将浅中层逐通道卷积混合器的残差恒等分支离线重参数化折叠进卷积核中心，连残差加法的 DRAM 读写也一并消除）。

## 推理期动态词元稀疏与二分软匹配合并

静态高效骨干对纯蓝天飞鸟与拥挤街景投入完全相同的乘加量，而自然图像普遍存在大面积平滑背景冗余。视觉 Transformer 各词元共享投影权重，天然支持推理期随层深动态缩减序列长度 $N$。可学习动态词元剪枝代表 DynamicViT 在中间层嵌入开销不足 $1\%$ 的轻量多层感知机预测头评估词元重要性，训练期用 Gumbel-Softmax 可微掩码配知识蒸馏微调，推理期直接按分数硬截断保留前 $\lceil \rho N \rceil$ 个前景词元（三级 $\rho = 0.7$ 剪除可省逾四成算力而精度回退小于 $0.5\%$）[^633-dynamic-vit]。

[^633-dynamic-vit]: DynamicViT 由 Yongming Rao 等人于 2021 年在 NeurIPS 发表（《DynamicViT: Efficient Vision Transformers with Dynamic Token Sparsification》）；免重训二分软匹配词元合并 ToMe 由 Daniel Bolya 等人于 2023 年在 ICLR 发表（《Token Merging: Your ViT But Faster》）。

为免除重训微调并避免直接丢弃破坏背景语义，Daniel Bolya 等人提出词元合并（Token Merging，简称 ToMe），直接复用自注意力层现成的键向量余弦相似度将冗余相似词元融合为聚合词元。为规避串行聚类与全图贪心匹配的多跳长链冲突，ToMe 在自注意力与前馈层之间执行奇偶二分软匹配（bipartite soft matching），每层并行合并 $r$ 个词元，如下图所示。

![奇偶二分软匹配通过无链式冲突的单向星形子图并行合并相似背景词元，并借助对数覆盖权重偏置严格维持注意力概率分布。](fig/tome_bipartite.svg){width=92%}

第一步按下标奇偶将序列切分为偶数源集合 $A$ 与奇数目标集合 $B$，空间相邻背景块恰落入异侧且比较量减半；第二步从每个 $a \in A$ 向 $B$ 中键余弦相似度最高的唯一目标 $b^*(a)$ 引出单向候选边；第三步按相似度降序保留前 $r$ 条边，因仅有 $A \to B$ 单出度有向边，连接子图必为互不相交的星形图而绝无多跳链冲突；第四步按累计覆盖块数权重 $s$ 并行执行加权特征平均，同步累加更新 $s_b \leftarrow s_b + \sum_{a \to b} s_a$ 并移除已并入源词元，输出 $N - r$ 个词元。下面的 `tome_merge_step` 函数实现了该过程。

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

完成词元合并后，还须消除注意力权重的数量级偏移。假设 5 个相同蓝天键词元被合并为 1 个聚合词元（覆盖权重 $s_j = 5$），若后续层照常做普通点积 Softmax，该蓝天区域的指数权重会从 5 份骤缩为 1 份，导致背景与前景注意力比例失真。ToMe 引入比例注意力（proportional attention），利用恒等式 $s_j \exp(z_j) = \exp(z_j + \log s_j)$ 在归一化前的对数分数矩阵上加行偏置 $\log s$，修正公式为

$$\text{Attention}(Q, K, V, s) = \text{Softmax}\!\left(\frac{Q K^\top}{\sqrt{d_k}} + \mathbf{1} (\log s)^\top\right) V$$

其中 $\mathbf{1}$ 为全 1 列向量，$s = (s_1, \dots, s_{N'})^\top$ 为当前各保留词元的累计覆盖块数向量。凭借奇偶二分软匹配与比例注意力这两项无参数机制，ToMe 无需微调即可直接挂载到开源预训练 ViT、视频时空 Transformer 与扩散生成骨干（详见 6.3.6）中，将视觉推理吞吐量提升约 2 倍而精度损失控制在零点几个百分点以内。

纵观本节，从深度可分离卷积、倒置残差线性瓶颈、无参数通道混洗与结构重参数化，到三维复合缩放、卷积自注意力分阶段混合以及动态词元合并，高效网络结构始终围绕特征流形冗余与硬件存储层次同步压低乘加量与片外访存代价。面对成百上千款缓存容量与算子延迟特性迥异的异构边缘芯片，靠手工试错逐层调配核尺寸、扩展倍率、可选卷积槽位及混合分界线难以穷尽庞大设计空间。紧接着的 6.3.4 将以本节凝练的高效模块为搜索原语，阐述神经架构搜索（neural architecture search，简称 NAS，在候选算子组合空间内自动搜寻最优拓扑的算法体系）与硬件延迟预测器如何自动化定制专属高效网络；6.3.5 则进一步下探至仅有数百千字节片上静态随机存取存储器（static random-access memory，简称 SRAM，高速低功耗但容量受限的微控制器片上内存）的终端，剖析微型机器学习（tiny machine learning，简称 TinyML）的极低峰值内存网络与端侧在线训练引擎。

## 参考来源

| 来源 | 文献或课程信息 | 对应内容 |
|---|---|---|
| Howard 等（2017），Sandler 等（2018） | *MobileNets: Efficient Convolutional Neural Networks for Mobile Vision Applications* (arXiv:1704.04861)；*MobileNetV2: Inverted Residuals and Linear Bottlenecks* (CVPR 2018) | 深度可分离卷积两步拆解、压缩比推导、低维兴趣流形保护与倒置残差线性瓶颈设计 |
| Howard 等（2019），Qin 等（2024） | *Searching for MobileNetV3* (ICCV 2019)；*MobileNetV4: Universal Models for the Mobile Ecosystem* (ECCV 2024) | 挤压与激励通道注意力、分段硬激活函数以及面向新型移动加速器的通用倒置瓶颈 UIB |
| Zhang 等（2018），Ma 等（2018） | *ShuffleNet: An Extremely Efficient Convolutional Neural Network for Mobile Devices* (CVPR 2018)；*ShuffleNet V2: Practical Guidelines for Efficient CNN Architecture Design* (ECCV 2018) | 分组逐点卷积、无参数通道混洗与最小化片外访存代价及消除分支碎片化的四条硬件准则 |
| Ding 等（2021），Han 等（2020） | *RepVGG: Making VGG-style ConvNets Great Again* (CVPR 2021)；*GhostNet: More Features from Cheap Operations* (CVPR 2020) | 训练期多分支拓扑向推理期单一密集 $3 \times 3$ 卷积的代数等价结构重参数化与廉价冗余特征衍生 |
| Tan 与 Le（2019，2021） | *EfficientNet: Rethinking Model Scaling for Convolutional Neural Networks* (ICML 2019)；*EfficientNetV2: Smaller Models and Faster Training* (ICML 2021) | 深度、宽度与分辨率协同的三维复合缩放定律、早期融合倒置瓶颈与渐进式分辨率训练 |
| Mehta 与 Rastegari（2022），Vasu 等（2023） | *MobileViT: Light-weight, General-purpose, and Mobile-friendly Vision Transformer* (ICLR 2022)；*MobileViTv2* (arXiv:2206.02680)；*FastViT* (ICCV 2023) | 卷积与视觉自注意力四阶段混合金字塔、跨窗折叠注意力、$O(N D)$ 可分离自注意力与重参数化混合骨干 |
| Rao 等（2021），Bolya 等（2023） | *DynamicViT: Efficient Vision Transformers with Dynamic Token Sparsification* (NeurIPS 2021)；*Token Merging: Your ViT But Faster* (ICLR 2023) | 推理期可学习动态词元剪枝、免重训奇偶二分软匹配动态词元合并与比例注意力对数偏置修正 |
| Song Han（MIT 6.5940） | 麻省理工学院公开课程 *TinyML and Efficient Deep Learning Computing* 第 7 讲（Efficient Neural Network Architectures） | 轻量化卷积演进谱系、算术强度与片外访存瓶颈剖析、复合缩放及移动端高效视觉 Transformer 体系 |
