# 剪枝与知识蒸馏

在 6.3.1 讨论的低比特量化将单个浮点参数压缩为窄位宽定点整数之后，经过大规模数据训练收敛的深度神经网络内部仍然留存着大量对预测贡献微弱的连接权重、卷积通道、注意力头乃至完整网络层。然而，把全连接层或卷积层中 80% 的权重任意抹零，虽然能将理论乘加次数削减至五分之一，但在图形处理器（graphics processing unit，简称 GPU，依靠大规模并行算术阵列执行高吞吐张量运算的硬件加速器）的张量核心（tensor core，专用于执行规整分块矩阵乘累加运算的硬件单元）上却几乎换不来墙钟推理加速。零元素在内存中的随机散落迫使计算核引入坐标索引与间接寻址，打断连续合并访存并令矩阵流水线频繁空转；唯有将稀疏位置约束为硬件原生的 2:4 半结构化模式，或整组裁撤通道与网络层以物理收缩为更小的稠密矩阵，理论算力削减才能兑现为真实吞吐收益。与此同时，直接从随机初始化出发训练一个紧凑小网络，狭窄的参数空间与非凸损失地形往往使其陷入次优局部解，难以凭单热类别标签独自习得平滑的类间语义亲疏关系。这一硬件规整度与跨容量表征迁移的双重矛盾，推动了与位宽量化正交互补的两大技术主线，即剔除冗余参数连接或子结构的模型剪枝（model pruning），以及通过软化概率分布或中间层特征对齐传递大模型泛化表征的知识蒸馏（knowledge distillation，简称 KD）。

## 稀疏粒度谱系与硬件加速权衡

深度神经网络在训练期需要充裕的过参数化空间来抚平非凸损失曲面上的局部鞍点，为随机梯度下降提供丰富的寻优通道；一旦收敛至平坦极小值盆地，大量小幅值或线性相关的连接便成为可移除的冗余分量。设预训练稠密模型参数为 $w \in \mathbb{R}^P$，模型剪枝旨在给定非零预算 $K$（稀疏度 $s = 1 - K / P$）下求解二值掩码 $m \in \{0, 1\}^P$ 及经补偿或微调修正的保留参数 $\widehat{w}$，使稀疏参数 $\widehat{w} \odot m$ 满足 $\|m\|_0 \le K$ 且任务损失增量最小。按掩码介入阶段划分，工程实践包含三类范式。第一类是应用最广的训练后剪枝（post-training pruning），对已收敛稠密模型剔除低分参数并辅以短周期微调或闭式补偿；第二类是训练中渐进剪枝，按三次多项式等平滑曲线逐步抬升稀疏度，在冻结前允许被掩蔽连接继续累积梯度以实现“剪枝与动态再生”（prune-and-regrow），避免早期噪声误删关键通路；第三类是全周期动态稀疏训练，从初始化起维持固定非零预算 $K$，周期性淘汰小幅值连接并按梯度幅值唤醒等量休眠连接，将训练期显存一并压缩。

剪枝产物能否转化为实测显存节省与延迟下降，首要取决于非零元素在张量中的几何规整度。非结构化剪枝、2:4 半结构化稀疏与整通道结构化剪枝三类粒度的张量布局与硬件路径对比如下图所示。

![三类剪枝粒度的权重张量形态与硬件执行特性对比，从左至右依次增强几何规整度以换取从间接寻址到稀疏张量核心再到通用稠密矩阵单元的实测加速。](fig/pruning_granularity.svg){width=92%}

非结构化剪枝（unstructured pruning）允许权重矩阵任意坐标独立置零，组合自由度最高，在 80% 以上高稀疏度下精度保持最优。但若将随机分布的非零元存为压缩稀疏行（compressed sparse row，简称 CSR，通过连续非零值数组、列坐标数组与行起始偏移数组紧凑记录稀疏矩阵的存储格式），每个 16 位半精度浮点（FP16）非零元都需附带 16 位或 32 位列索引，在中等稀疏度下索引开销吞噬近半存储收益；同时按索引对输入激活做随机收集（gather）会打断缓存行合并读取，通常需稀疏度超过 85% 才能在通用 GPU 上追平稠密矩阵乘速度。

为兼顾细粒度精度与规整硬件流水，自 NVIDIA Ampere 架构起的现代 GPU 引入硬件原生的 N:M 半结构化稀疏（semi-structured sparsity），标准形态为 2:4 稀疏[^632-ampere-2to4]。它规定沿矩阵乘归约维（权重行方向）每连续 $M = 4$ 个元素内至多保留 $N = 2$ 个非零元，恒定提供 50% 稀疏度。以 FP16 权重核算，原稠密 4 元组占 $4 \times 16 = 64$ 比特；经 2:4 裁剪后，2 个非零值占 $2 \times 16 = 32$ 比特，外加各自在 4 元组内的 $\log_2 4 = 2$ 比特列偏移索引（合计 4 比特元数据），总存储降至 36 比特，约为原体积的 $56.25\%$；若结合 8 位定点整数（INT8）量化则每组仅占 $2 \times 8 + 4 = 20$ 比特，约为原体积的 $62.5\%$。稀疏张量核心执行指令时，由片上多路选择器按 2 比特索引直接从连续加载的 4 个输入激活中挑出配对的 2 个有效激活送入乘累加阵列，省去零值周期并维持规整合并访存，实现理论两倍算力吞吐（底层打包编码详见 7.4.7）。

[^632-ampere-2to4]: 硬件原生 2:4 半结构化稀疏随 NVIDIA A100 张量核心落地，详见 Asit Mishra 等人 2021 年论文《Accelerating Sparse Deep Neural Networks》。

结构化剪枝（structured pruning）进一步将裁剪粒度对齐至全连接层整列输入通道、卷积层整个三维滤波器、多头注意力中的完整注意力头或整层模块。整列通道及其前驱层对应输出行一经剔除，剩余参数在内存中直接紧致重排为物理尺寸更小的纯稠密矩阵 $W_{\text{dense}} \in \mathbb{R}^{d_{\text{out}} \times k}$（$k < d_{\text{in}}$）。这种物理维度收缩不依赖任何专用稀疏硬件或稀疏算子库，在云端 GPU、手机神经网络处理器（neural processing unit，简称 NPU，面向神经网络张量运算定制的低功耗加速芯片）与通用中央处理器（central processing unit，简称 CPU）上均可直接调用标准稠密矩阵乘获得成比例的内存与延迟缩减，代价是强几何约束下同稀疏率原始精度回落较明显。下面的纯 Python 函数对比实现了 2:4 半结构化幅值剪枝与整输入通道物理收缩。

```python
def prune_2to4_semistructured(weight):
    """对每行每连续 4 个元素执行 2:4 半结构化幅值剪枝，仅保留组内幅值最大的 2 个权重。"""
    pruned = []
    for row in weight:
        assert len(row) % 4 == 0, "列宽须为 4 的整数倍以对齐 2:4 分组"
        new_row = [0.0] * len(row)
        for g in range(0, len(row), 4):
            ranked = sorted(range(4), key=lambda k: (abs(row[g + k]), -k), reverse=True)
            for keep_idx in ranked[:2]:
                new_row[g + keep_idx] = row[g + keep_idx]
        pruned.append(new_row)
    return pruned


def prune_structured_in_channels(weight, x_batch, keep_k):
    """按输入通道权重 L1 范数保留前 keep_k 列，将权重与输入直接物理收缩为稠密小矩阵。"""
    d_out, d_in = len(weight), len(weight[0])
    col_scores = [sum(abs(weight[i][j]) for i in range(d_out)) for j in range(d_in)]
    kept = sorted(
        sorted(range(d_in), key=lambda j: (col_scores[j], -j), reverse=True)[:keep_k]
    )
    w_dense = [[weight[i][j] for j in kept] for i in range(d_out)]
    x_dense = [[sample[j] for j in kept] for sample in x_batch]
    return w_dense, x_dense, kept
```

函数 `prune_2to4_semistructured` 在逻辑形状不变下确保每连续 4 列恰有 2 个非零元以供硬件打包，而 `prune_structured_in_channels` 直接把权重与输入特征列宽同步缩减至 `keep_k`，彻底消除零值存储与乘加开销。

## 泰勒展开剪枝准则与结构化稀疏优化

定量评估候选参数或通道重要性（saliency）的主流准则，均可由损失函数 $\mathcal{L}(w)$ 在当前参数 $w \in \mathbb{R}^P$ 处的二阶泰勒展开统一导出。施加参数扰动 $\delta w$ 时，忽略高阶余项后的损失变化量为

$$\Delta \mathcal{L} = \mathcal{L}(w + \delta w) - \mathcal{L}(w) \approx g^\top \delta w + \frac{1}{2} \delta w^\top H \delta w$$

式中 $g = \nabla_w \mathcal{L}(w)$ 为一阶梯度向量，$H = \nabla_w^2 \mathcal{L}(w)$ 为海森矩阵（Hessian matrix，由损失函数对所有参数对的二阶偏导数构成的对称方阵，刻画损失曲面在各方向上的局部曲率与参数耦合）。不同阶数的近似假设导出了从幅值到全海森逆补偿的准则演进，其等高线几何机理如下图所示。

![参数空间倾斜椭圆损失等高线下的剪枝准则对比，直接置零会落入外层高损失等高线，而最优脑外科手术沿海森逆方向联动补偿未剪参数以抵达内层切点。](fig/obs_taylor.svg){width=92%}

零阶权重幅值准则直接取 $\mathcal{S}_i^{\text{mag}} = |w_i|$（结构化通道取组内 $L_1$ 或 $L_2$ 范数）。这等价于假设模型已收敛至驻点 $g = 0$ 且局部曲率各向同性 $H = c I$，此时单独将 $w_i$ 置零（$\delta w = -w_i e_i$）引起损失增量 $\Delta \mathcal{L}_i \approx \frac{c}{2} w_i^2$，与 $|w_i|$ 排序一致。当网络处于微调非驻点或需快速评估整条激活通道切出冲击时，一阶项占主导，忽略二阶项即得一阶泰勒梯度乘积准则 $\mathcal{S}_i^{(1)} = |w_i \cdot g_i|$；工程上常在校准小批量上取逐样本 $|w_i g_i|$ 或 $(w_i g_i)^2$ 的均值以消除正负梯度抵消，仅需一次反向传播即可完成通道排序。

在收敛极小点 $g \approx 0$ 附近，各参数方向的曲率特征值差异可达数个数量级。Yann LeCun 等人提出的最优脑损伤（optimal brain damage，简称 OBD，以海森矩阵对角线曲率加权度量单参数置零损失增量的二阶方法）忽略参数间交叉耦合，取对角近似给出 $\mathcal{S}_i^{\text{OBD}} = \frac{1}{2} H_{ii} w_i^2$[^632-obd-obs]。Babak Hassibi 与 David Stork 提出的最优脑外科手术（optimal brain surgeon，简称 OBS，在置零目标参数的同时利用全海森逆矩阵联动更新其余参数以最小化二阶损失的方法）保留非对角耦合项，求解带置零约束的二次规划

$$\min_{\delta w \in \mathbb{R}^P} \frac{1}{2} \delta w^\top H \delta w \quad \text{满足约束} \quad e_i^\top \delta w + w_i = 0$$

由拉格朗日函数 $\frac{1}{2} \delta w^\top H \delta w + \lambda (e_i^\top \delta w + w_i)$ 对 $\delta w$ 求导令为零得 $\delta w = -\lambda H^{-1} e_i$，代回约束利用 $e_i^\top H^{-1} e_i = [H^{-1}]_{ii}$ 解出 $\lambda = w_i / [H^{-1}]_{ii}$，同步得到 OBS 重要性准则与其余保留参数的闭式最优补偿向量

$$\mathcal{S}_i^{\text{OBS}} = \frac{w_i^2}{2 [H^{-1}]_{ii}}, \qquad \delta w^* = -\frac{w_i}{[H^{-1}]_{ii}} H^{-1} e_i$$

当参数 $w_i$ 可被同层其他通道线性替代时，$[H^{-1}]_{ii}$ 较大而 $\mathcal{S}_i^{\text{OBS}}$ 较小；优先剪除后借 $\delta w^*$ 一步移至上图内层椭圆切点，免微调即可抵消局部误差，构成了后文大模型剪枝 SparseGPT 的理论基石。

[^632-obd-obs]: 最优脑损伤详见 Yann LeCun 等人 1989 年 NeurIPS 论文《Optimal Brain Damage》；最优脑外科手术详见 Babak Hassibi 与 David Stork 1992 年 NeurIPS 论文《Second Order Derivatives for Network Pruning, Optimal Brain Surgeon》。

在整通道与滤波器结构化剪枝中，常配合三类稀疏诱导与重构优化机制。第一类是通道缩放稀疏正则化（如 Network Slimming），直接复用卷积或线性层后批归一化层（batch normalization，简称 BN，在微批量上将各通道激活标准化后再施加可学习缩放与平移的网络层）自带的通道缩放系数 $\gamma_c$，在总目标中叠加 $L_1$ 惩罚 $\mathcal{L}_{\text{task}}(w, \gamma) + \eta \sum_c |\gamma_c|$，收敛后将 $|\gamma_c|$ 趋零的通道整组裁撤并将其残余偏置吸收进下一层。第二类是层输出最小二乘重构（如 ThiNet），在校准集上贪心剔除对下一层输入波动贡献最小的通道或求解通道套索回归，再用最小二乘法闭式更新保留通道权重。第三类是交替方向乘子法（alternating direction method of multipliers，简称 ADMM，将连续损失寻优与离散稀疏集合欧氏投影拆分为两步交替迭代的约束优化算法），交替极小化带二次牵引中心的目标 $\mathcal{L}_{\text{task}}(w) + \frac{\rho}{2}\|w - z + u\|_2^2$ 与整通道截断投影 $z$，在高结构化压缩率下兼顾收敛稳定与硬件规整度。

## 逐层敏感度配比、彩票假说与深度压缩流水

深度网络各层的参数冗余密度极不均匀。视觉网络的首层卷积直接提取原始像素边缘且输入仅 3 通道，末层分类头直接划分决策边界，两者对裁剪高度敏感；中后段宽隐藏层占据八成以上参数且表征高度过完备。工程上先冻结其余层、逐层步进扫掠稀疏率测绘精度跌落曲线以执行逐层敏感度分析，或采用自动模型压缩（AutoML for model compression，简称 AMC，利用强化学习智能体在目标硬件实测延迟上限内逐层自动决策最优保留通道比例的方法），将层形状、累积运算量与剩余预算编码为状态，以免微调验证集精度为奖励自动搜出卡准移动端延迟红线的非均匀剪枝率[^632-amc-han]（架构搜索详见 6.3.4）。高比例压缩时单步硬剪易跳出泰勒近似有效邻域，通常采用多轮迭代剪枝与微调，每轮剔除 15% 至 20% 低分存活权重并以小学习率微调恢复，平稳抵达目标稀疏度。

[^632-amc-han]: AMC 自动剪枝详见 Yihui He、Ji Lin、Zhijian Liu 等人 2018 年 ECCV 论文《AMC, AutoML for Model Compression and Acceleration on Mobile Devices》。

迭代剪枝导出的高稀疏拓扑能保持原模型精度，但若固定同一稀疏掩码 $m$ 而换用新采样的随机初始权重从头训练，收敛精度却显著滑坡。Jonathan Frankle 与 Michael Carbin 提出的彩票假说（lottery ticket hypothesis，指出随机初始化过参数化稠密网络内天然包含可独立从头训练至原网络同等精度的稀疏子网的理论发现）阐明了这一机理[^632-lth-frankle]。实验证实，将迭代剪枝所得存活连接精确重置回该稠密网络训练前的原始随机初始化数值 $w^{(0)} \odot m$（深层残差网络中回滚至训练极早期前 1% 至 5% 步数的快照 $w^{(k)} \odot m$，称为权重回滚），单独从头训练该稀疏子网即可在同等步数内达到原稠密网精度。这表明初始过参数化相当于并行提供了指数级数量的初始化子网组合，确保高概率存在落入良性优化盆地的可训练子网。

[^632-lth-frankle]: 彩票假说详见 Jonathan Frankle 与 Michael Carbin 2019 年 ICLR 最佳论文《The Lottery Ticket Hypothesis, Finding Sparse, Trainable Neural Networks》。

面向片上存储与功耗严苛受限的端侧设备，Song Han 等人提出的深度压缩（deep compression）将剪枝、聚类量化与熵编码串联为三步无损流水线，其体积缩减与存储层级跃迁如下图所示[^632-deep-comp]。

![深度压缩三步正交无损流水线与存储层级收益，依次串联迭代剪枝、聚类码本量化与霍夫曼变长编码，使百兆级模型得以完整常驻片上高速缓存。](fig/deep_compression.svg){width=92%}

第一步通过迭代剪枝与重训剔除约九成连接，并以卷积层 8 比特、全连接层 5 比特的相对列间距编码 CSR 稀疏索引（间距超限时插入零值填充元），将体积先行压至约 10%。第二步引入 K 均值聚类量化，令同层存活权重共享浮点码本质心（如卷积层 8 比特、全连接层 4 比特下标）并在反向传播时累加簇内梯度同步微调质心，使体积降至约 $2.8\%$。第三步针对量化码字与相对列间距高度偏斜的概率分布施加霍夫曼编码（Huffman coding，按符号出现概率为高频符号分配短码字、低频符号分配长前缀码字的无损变长熵编码算法），再削减 20% 至 30% 体积。三步协同将经典视觉网络在零精度损失下压缩 35 至 49 倍，使原本驻留片外动态随机存取存储器（dynamic random-access memory，简称 DRAM）的权重得以完整装入片上静态随机存取存储器（static random-access memory，简称 SRAM，集成于计算核旁、访问能耗比片外 DRAM 低两个数量级的高速缓存），大幅消减访存带宽瓶颈与推理功耗。

[^632-deep-comp]: 深度压缩三步流水详见 Song Han、Huizi Mao 与 William Dally 2016 年 ICLR 最佳论文《Deep Compression, Compressing Deep Neural Networks with Pruning, Trained Quantization and Huffman Coding》。

## 大语言模型免微调剪枝与弹性嵌套架构

进入百亿至千亿参数大语言模型（large language model，简称 LLM）时代，传统多轮迭代剪枝加全量微调遭遇两道壁垒，一是全参数反向传播微调的优化器显存与算力开销高昂，二是隐藏层自发涌现幅值高出常规通道数十倍的持久离群激活通道（见 6.3.1）。若沿用仅看静态权重大小的纯幅值剪枝，连接在离群通道上数值虽小（如 $0.18$）却乘大激活（如 $80.55$）主导层输出的关键权重会被误删，导致生成文本的困惑度（perplexity，简称 PPL，词元序列交叉熵损失的自然指数指标，越低代表语言建模越精确）急剧恶化。这催生了仅靠百余条无标注校准样本、零梯度回传的一次性后训练剪枝，机理对比如下图所示。

![大模型离群激活通道下的免微调一次性剪枝对比，纯幅值准则误删离群通道小权重致重构失真，Wanda 与 SparseGPT 则结合输入激活统计在零梯度回传下保持高精度。](fig/wanda_sparsegpt.svg){width=92%}

Elias Frantar 与 Dan Alistarh 提出的 SparseGPT 将整网剪枝解耦为逐层线性最小二乘输出重构 $\min_{\widehat{W}} \|X W^\top - X \widehat{W}^\top\|_F^2$（$X \in \mathbb{R}^{N \times d_{\text{in}}}$ 为校准输入激活）[^632-sparsegpt-wanda]。由于权重矩阵 $W$ 的所有输出行共享同一个输入经验海森矩阵 $H = 2 X^\top X + \lambda I$，全层仅需计算一次海森逆，并借乔列斯基三角分解按列从左向右单遍扫描，在置零低分元素的同时套用 OBS 公式同步补偿右侧未剪列权重，数小时内即可在单卡上将千亿模型剪至 50% 或 2:4 稀疏而困惑度几乎无损。Mingjie Sun 等人提出的权重与激活联合剪枝（pruning by weights and activations，简称 Wanda）进一步省去海森求逆与权重更新，直接以权重绝对值乘对应输入通道在校准集上的激活 $L_2$ 范数，在每个输出行内部独立排序保留高分列

$$S_{ij}^{\text{Wanda}} = |W_{ij}| \cdot \|X_{\cdot, j}\|_2 = |W_{ij}| \cdot \sqrt{\sum_{n=1}^{N} X_{nj}^2}$$

该指标恰对应单行输出重构海森对角近似 $H_{jj} = 2\|X_{\cdot, j}\|_2^2$ 下 OBD 显著性的平方根。下面的纯 Python 函数对比了含高幅离群列（第 3 列激活范数 $80.55$、权重 $0.18$）时纯幅值剪枝与 Wanda 的免微调输出重构均方误差。

```python
def wanda_row_prune(weight, calib_x, keep_per_row, use_wanda=True):
    """按 Wanda 准则 |W_ij| * ||X_j||_2（或纯幅值）逐输出行保留得分最高的前 keep_per_row 列。"""
    n_samples, d_in = len(calib_x), len(weight[0])
    act_l2 = [math.sqrt(sum(calib_x[n][j] ** 2 for n in range(n_samples))) for j in range(d_in)]
    out_w = []
    for row in weight:
        scores = [abs(row[j]) * (act_l2[j] if use_wanda else 1.0) for j in range(d_in)]
        top_cols = set(sorted(range(d_in), key=lambda j: (scores[j], -j), reverse=True)[:keep_per_row])
        out_w.append([row[j] if j in top_cols else 0.0 for j in range(d_in)])
    return out_w


def wanda_vs_magnitude_prune(weight, calib_x, keep_per_row):
    """对比纯权重幅值准则与激活感知 Wanda 准则在校准集上的免微调剪枝输出重构均方误差。"""
    n_samples = len(calib_x)
    y_orig = linear_forward(calib_x, weight)
    results = {}
    for tag, flag in (("magnitude", False), ("wanda", True)):
        w_hat = wanda_row_prune(weight, calib_x, keep_per_row, use_wanda=flag)
        y_hat = linear_forward(calib_x, w_hat)
        mse = sum(
            (u - v) ** 2 for r0, r1 in zip(y_orig, y_hat) for u, v in zip(r0, r1)
        ) / (n_samples * len(weight))
        results[tag] = {"weight": w_hat, "mse": mse}
    return results
```

在 50% 行稀疏测试中，`wanda_vs_magnitude_prune` 测得纯幅值剪枝因删去离群列导致重构均方误差高达 $49.29$，而 `wanda_row_prune` 算出离群列乘积得分 $14.50$ 居首并完整保留，将重构误差压至 $0.31$（缩减约 159 倍）。此外，推理运行期还可结合动态上下文稀疏（contextual sparsity）按输入词元跳过前馈层未激活神经元列以节省访存带宽。

[^632-sparsegpt-wanda]: SparseGPT 详见 Elias Frantar 与 Dan Alistarh 2023 年 ICML 论文《SparseGPT, Massive Language Models Can Be Accurately Pruned in One-Shot》；Wanda 详见 Mingjie Sun 等人 2024 年 ICLR 论文《A Simple and Effective Pruning Approach for Large Language Models》。

当工业交付需同步覆盖云端服务器、车载工作站与手机端侧等多档位纯稠密基座模型族时，为免除多尺寸重复预训练，现代工程广泛采用弹性嵌套架构与“结构化裁剪加轻量蒸馏”范式，流程如下图所示。

![单次预训练基座经校准深宽结构化嵌套裁剪与轻量知识蒸馏恢复，低成本衍生覆盖云端、车载与手机端侧的多尺寸纯稠密模型族流程。](fig/elastic_minitron.svg){width=92%}

原生嵌套路线如一次训练全能网络（Once-for-All，见 6.3.4）与嵌套架构 MatFormer 在预训练期联合优化多个前馈前缀宽度子网损失，使核心表征汇聚于矩阵前缀，部署期按需直接切片。后训练裁剪路线如 NVIDIA Minitron 则在已有预训练大模型上，按跳过单层前后的隐藏态相似度整层剔除冗余中后段层深，并依校准激活范数重排隐藏通道、注意力头与前馈神经元后沿前缀切片收缩，再以原大模型为冻结教师、仅用原预训练词元量 1% 至 3% 的语料执行轻量知识蒸馏，即可产出显著优于同数据从零预训练的紧凑模型族[^632-minitron-ref]。前馈子层按重要性重排切片抽取紧凑稠密子网的实现如下。

```python
def extract_nested_ffn_submodel(w_up, w_down, neuron_scores, target_dim):
    """按中间神经元重要性重排并切片抽取中间维为 target_dim 的紧凑稠密前馈子网。"""
    inter_dim = len(w_up)
    order = sorted(range(inter_dim), key=lambda k: (neuron_scores[k], -k), reverse=True)
    kept = order[:target_dim]
    sub_w_up = [w_up[k][:] for k in kept]
    sub_w_down = [[row[k] for k in kept] for row in w_down]
    return sub_w_up, sub_w_down, kept
```

[^632-minitron-ref]: Minitron 详见 Saurabh Muralidharan 等人 2024 年 NeurIPS 论文《Compact Language Models via Pruning and Knowledge Distillation》；嵌套前缀架构详见《MatFormer, Nested Transformer for Elastic Inference》（2024 年）。

## 高温软标签暗知识与自回归序列知识蒸馏

知识蒸馏解耦了“从原始数据搜索规律所需的高容量”与“推理部署所需的紧凑容量”。常规单热（one-hot）硬标签仅标示唯一正确类别而抹平了非目标类间的语义亲疏结构；Geoffrey Hinton 等人引入高温系数 $T > 1$ 软化教师输出概率分布，使非目标类间相对概率承载的“暗知识”（dark knowledge）转化为连续监督信号，其与中间层特征投影构成的联合蒸馏架构如下图所示[^632-hinton-kd]。

![高温软标签响应蒸馏与中间层特征投影对齐联合架构，学生网络一方面经训练期适配器对齐教师深层特征，另一方面在高温软分布下学习暗知识并乘温度平方补偿梯度。](fig/kd_soft_targets.svg){width=92%}

[^632-hinton-kd]: 高温软标签知识蒸馏与 $T^2$ 梯度补偿由 Geoffrey Hinton、Oriol Vinyals 与 Jeff Dean 于 2015 年在论文《Distilling the Knowledge in a Neural Network》中奠定。

设输入一张“猎豹”图像，冻结教师模型末层未归一化对数几率（logits，送入指数归一化前的实数分类得分向量）在“猎豹、家猫、卡车、青蛙”四类上为 $z^{(t)} = [8.0, 4.0, 0.0, -4.0]$。常温 $T = 1$ 下归一化概率为 $[0.9817, 0.0180, 0.0003, 0.000006]$，与单热标签几无二致；而将对数几率除以温度 $T = 4$ 软化为 $p_c^{(t)}(T) = \frac{\exp(z_c^{(t)} / T)}{\sum_{j=1}^C \exp(z_j^{(t)} / T)}$ 后，分布舒展为 $[0.6439, 0.2369, 0.0871, 0.0321]$，同属猫科的“家猫”获得近四分之一的显著权重以指导学生抽取共享视觉特征，上线推理时恢复 $T = 1$ 即可输出尖锐预测。衡量学生软分布偏离教师软分布的库尔贝克-莱布勒散度（Kullback-Leibler divergence，简称 KL 散度，度量近似分布相对于参考分布信息损失的非对称交叉熵指标）$\mathcal{L}_{\text{KD}}(T) = \sum_{c=1}^C p_c^{(t)}(T) \ln \frac{p_c^{(t)}(T)}{p_c^{(s)}(T)}$ 对学生对数几率 $z_c^{(s)}$ 的精确偏导为

$$\frac{\partial \mathcal{L}_{\text{KD}}(T)}{\partial z_c^{(s)}} = -\sum_{k=1}^{C} p_k^{(t)}(T) \frac{\partial \ln p_k^{(s)}(T)}{\partial z_c^{(s)}} = \frac{1}{T}\Big(p_c^{(s)}(T) - p_c^{(t)}(T)\Big)$$

在高温极限 $T \gg |z_k|$ 下作一阶展开 $\exp(z_k / T) \approx 1 + z_k / T$，设对数几率已零均值化（$\sum_{j=1}^C z_j^{(t)} = \sum_{j=1}^C z_j^{(s)} = 0$），归一化分母恰为 $C$，代入即得高温渐近梯度

$$\frac{\partial \mathcal{L}_{\text{KD}}(T)}{\partial z_c^{(s)}} \approx \frac{1}{T}\left(\frac{1 + z_c^{(s)} / T}{C} - \frac{1 + z_c^{(t)} / T}{C}\right) = \frac{1}{C T^2}\Big(z_c^{(s)} - z_c^{(t)}\Big)$$

这表明高温软标签蒸馏渐近等价于零均值对数几率均方误差回归，且未缩放梯度按 $1 / T^2$ 衰减，而常温硬标签交叉熵 $\mathcal{L}_{\text{CE}}$ 梯度恒为 $\mathcal{O}(1)$ 量级，故联合训练目标必须显式乘 $T^2$ 补偿，写为 $\mathcal{L}_{\text{total}} = (1 - \alpha)\mathcal{L}_{\text{CE}}(y, p^{(s)}(1)) + \alpha T^2 \mathcal{L}_{\text{KD}}(T)$。该解析梯度与 $T^2$ 缩放实现如下。

```python
def kd_kl_loss_and_grad(student_logits, teacher_logits, temp):
    """计算温度 temp 下软标签 KL 散度蒸馏损失及其对学生对数几率的未缩放与 T^2 补偿梯度。"""
    p_s = softmax_temp(student_logits, temp)
    p_t = softmax_temp(teacher_logits, temp)
    kl_loss = sum(pt * math.log(pt / ps) for pt, ps in zip(p_t, p_s) if pt > 0.0)
    raw_grad = [(ps - pt) / temp for ps, pt in zip(p_s, p_t)]
    scaled_grad = [(temp ** 2) * g for g in raw_grad]
    return kl_loss, raw_grad, scaled_grad
```

当 `temp` 从 $10.0$ 升至 $20.0$ 时，未缩放梯度 `raw_grad` 范数比值 $0.2507$ 紧贴 $(10/20)^2$，乘 $T^2$ 后 `scaled_grad` 范数比值稳定于 $1.0029$。除输出蒸馏外，深窄学生网络可在中间层挂载仅训练期参与的轻量投影适配层 $g_\phi$ 对齐教师特征 $\|h^{(t)} - g_\phi(h^{(s)})\|_2^2$（如 FitNets，部署时卸除 $g_\phi$ 维持零额外开销），或对齐空间注意力能量图与样本对相似度矩阵；目标检测与分割任务则引入前景焦点掩码与像素长程亲和矩阵避免背景区域梯度盖过前景目标。在训练拓扑上，无大教师时可采用双紧凑网同步训练的深度互学习或深层指导浅层的自蒸馏；针对易欠拟合的微控制器极小模型（见 6.3.5），则采用反向的网络增广（network augmentation），将其嵌入更宽辅助超网共享权重联合训练以获取充沛辅助梯度，部署时剥离外部分支。

当蒸馏扩展至自回归大语言模型序列生成时，十余万维多峰词表分布与长程前缀依赖带来散度方向选择与暴露偏差两大新问题，解决机制如下图所示。

![自回归语言模型序列蒸馏的两大核心机制，左侧以反向 KL 模式寻求锁定多峰词表主模式，右侧以学生策略内自采样配合教师逐位纠偏消除暴露偏差。](fig/llm_seq_kd.svg){width=92%}

第一，面对同一上文对应多种合理续写的多峰教师分布 $P(y_t \mid x, y_{<t})$，传统前向 KL 散度 $\text{KL}(P \,\|\, Q_\theta)$ 呈“均值寻求”倾向，强迫小容量学生 $Q_\theta$ 摊平概率覆盖所有次要峰而高估两峰之间的无意义低谷词元；以 MiniLLM 为代表的方法改用反向 KL 散度 $\text{KL}(Q_\theta \,\|\, P)$，凭“模式寻求”特性令学生集中容量锁定教师高置信主模式[^632-llm-kd-ref]，对比实现如下。

```python
def discrete_kl_divergence(p_target, q_model, mode="forward", eps=1e-12):
    """计算离散分布间的前向 KL(P || Q)（均值寻求）或反向 KL(Q || P)（模式寻求）。"""
    if mode == "forward":
        return sum(
            p * math.log(max(p, eps) / max(q, eps)) for p, q in zip(p_target, q_model) if p > 0.0
        )
    if mode == "reverse":
        return sum(
            q * math.log(max(q, eps) / max(p, eps)) for p, q in zip(p_target, q_model) if q > 0.0
        )
    raise ValueError("mode must be 'forward' or 'reverse'")
```

第二，离线语料教师强制训练使学生仅见过完美历史前缀，上线自回归解码一旦采样出微小偏差便会滑入分布外状态而累积失真（暴露偏差）。策略内蒸馏（on-policy distillation，如 GKD）在训练中直接令学生按自身当前分布自回归采样轨迹 $y \sim Q_\theta(\cdot \mid x)$，再由冻结教师在学生真实踏入的每个前缀位置给出目标分布 $P(\cdot \mid x, y_{<t})$ 即时纠偏[^632-llm-kd-ref]。此外，针对具备强化学习多步推演表现（见 6.2.5）或仅开放文本接口的旗舰教师，收集其生成的思维链（chain of thought，简称 CoT，输出最终答案前显式展开的多步中间逻辑推导序列）并经程序执行或规则校验拒绝采样过滤后微调学生（如 DeepSeek-R1 蒸馏系列），可将复杂数学与代码推理能力高效迁移至端侧轻量模型。事后压缩仍受限于初始骨干算子的访存比上限，接下来的 6.3.3 与 6.3.4 将从源头转向原生高效算子拓扑设计与硬件感知神经架构搜索。

[^632-llm-kd-ref]: 语言模型反向 KL 蒸馏详见 Yuxian Gu 等人 2024 年 ICLR 论文《MiniLLM, Knowledge Distillation of Large Language Models》；策略内自采样纠偏蒸馏详见 Rishabh Agarwal 等人 2024 年 ICLR 论文《On-Policy Distillation of Language Models, Learning from Self-Generated Mistakes》。

## 参考来源

| 文献或课程来源 | 出处与年份 | 对应本节核心内容 |
|---|---|---|
| Yann LeCun, John S. Denker, Sara A. Solla, *Optimal Brain Damage* | NeurIPS, 1989 | 二阶泰勒展开与海森矩阵对角近似 OBD 剪枝显著性准则 |
| Babak Hassibi, David G. Stork, *Second Order Derivatives for Network Pruning: Optimal Brain Surgeon* | NeurIPS, 1992 | 全海森逆矩阵等式约束二次规划与 OBS 联动权重补偿闭式解 |
| Geoffrey Hinton, Oriol Vinyals, Jeff Dean, *Distilling the Knowledge in a Neural Network* | NIPS Workshop / arXiv, 2015 | 高温软标签暗知识机理、对数几率回归渐近等价性与 $T^2$ 梯度补偿 |
| Song Han, Huizi Mao, William J. Dally, *Deep Compression: Compressing Deep Neural Networks with Pruning, Trained Quantization and Huffman Coding* | ICLR, 2016 | 迭代剪枝、相对列间距稀疏索引、聚类码本共享与霍夫曼编码三步流水 |
| Yihui He, Ji Lin, Zhijian Liu, Hanrui Wang, Li-Jia Li, Song Han, *AMC: AutoML for Model Compression and Acceleration on Mobile Devices* | ECCV, 2018 | 逐层稀疏敏感度规律与硬件延迟约束下的强化学习自动剪枝率搜索 |
| Jonathan Frankle, Michael Carbin, *The Lottery Ticket Hypothesis: Finding Sparse, Trainable Neural Networks* | ICLR, 2019 | 过参数化网络中的中奖稀疏子网、原始初始化重置与早期权重回滚 |
| Elias Frantar, Dan Alistarh, *SparseGPT: Massive Language Models Can Be Accurately Pruned in One-Shot* | ICML, 2023 | 大语言模型逐层共享输入海森逆与免微调逐列二阶补偿一次性剪枝 |
| Mingjie Sun, Zhuang Liu, Anna Bair, J. Zico Kolter, *A Simple and Effective Pruning Approach for Large Language Models* | ICLR, 2024 | 面向大模型离群激活通道的免求逆激活感知 Wanda 逐行剪枝准则 |
| Yuxian Gu 等, *MiniLLM: Knowledge Distillation of Large Language Models*；Rishabh Agarwal 等, *On-Policy Distillation of Language Models* | ICLR, 2024 | 自回归语言模型多峰词表反向 KL 模式寻求与策略内自采样纠偏蒸馏 |
| Saurabh Muralidharan 等, *Compact Language Models via Pruning and Knowledge Distillation* | NeurIPS, 2024 | 结构化层深与宽度前缀切片裁剪配合轻量蒸馏衍生紧凑基座模型族（Minitron） |
| Song Han 主讲公开课程 MIT 6.5940 *TinyML and Efficient Deep Learning Computing* | MIT, 2023–2024 | 稀疏粒度谱系、2:4 半结构化稀疏硬件加速账本与端侧网络增广蒸馏 |
