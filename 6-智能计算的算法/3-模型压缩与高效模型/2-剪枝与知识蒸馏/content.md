# 剪枝与知识蒸馏

在 6.3.1 中，我们从单参数的数值表示出发，阐述了低比特量化如何将浮点权重与激活压缩为定点整数以降低显存占用与带宽开销。然而，经过大规模训练收敛的过参数化深度神经网络内部还存在海量对输出贡献微弱的连接权重、卷积通道、注意力头乃至完整网络层；与此同时，直接从零随机初始化训练一个结构紧凑的小模型，受非凸优化地形与有限表达容量制约，其收敛精度往往显著落后于由大模型压缩所得的同尺寸网络。本小节转向与位宽量化正交互补的两条结构级压缩主线，即直接削减冗余参数连接或子结构的模型剪枝（model pruning），以及将高容量教师模型的泛化分布与中间表征迁移给紧凑学生模型的知识蒸馏（knowledge distillation，简称 KD）。

沿用前序章节约定，下文提及“主机”时指运行控制逻辑的 CPU 主机，提及“加速器”或“张量核心”时指执行密集矩阵运算的 GPU 加速器及矩阵乘累加硬件单元。全节按照“粒度与准则—配比与流水—大模型演进—知识迁移”四步递进展开，整体逻辑如下图所示。

![本小节的逻辑结构导图。承接 6.3.1 低比特量化路线，沿削减冗余连接与跨模型知识迁移两条主线，依次剖析稀疏粒度谱系与泰勒展开准则、逐层剪枝率与深度压缩流水、大模型免重训剪枝与弹性嵌套架构，以及高温软标签与现代序列知识蒸馏。](fig/roadmap.svg){width=94%}

第一部分将确立剪枝的形式化定义、执行时机与三维稀疏粒度谱系，对比非结构化剪枝、硬件原生 `2:4` 半结构化剪枝与整通道结构化剪枝在压缩上限与稠密硬件实测加速之间的取舍，并从损失函数的二阶泰勒展开统一推导零阶幅值、一阶梯度乘积以及二阶海森矩阵最优脑损伤与最优脑外科手术准则，介绍面向通道裁剪的稀疏正则化与交替方向乘子优化。

第二部分将转向整网多层剪枝率配比与协同压缩流水，分析不同网络层的稀疏敏感度差异、强化学习自动剪枝率搜索及迭代剪枝微调策略，介绍揭示过参数化初始化机理的彩票假说（lottery ticket hypothesis），并串联剪枝、聚类量化与霍夫曼编码（Huffman coding）阐述深度压缩三步流水。

第三部分将聚焦百亿参数大语言模型难以承担全量微调且存在高幅值激活离群通道的新约束，剖析基于逐列二阶误差补偿的 SparseGPT 与免求逆的激活感知 Wanda 准则，并阐述如何利用结构化层深与宽度嵌套裁剪配合轻量蒸馏衍生覆盖云边端的多尺寸紧凑基座模型族。

第四部分将系统推导知识蒸馏中高温软化概率分布暴露类间相似“暗知识”的数学机理及软标签梯度需乘 $T^2$ 补偿的原因，梳理输出响应蒸馏、中间特征对齐蒸馏与在线自蒸馏范式，并深入自回归语言模型的前向与反向散度选择、消除暴露偏差的策略内蒸馏以及长思维链推理轨迹蒸馏。

读完本小节，读者应当能够对比非结构化、`N:M` 半结构化与结构化剪枝的硬件加速特性并从泰勒展开推导海森逆对角准则；能够说明逐层敏感度规律、彩票假说核心结论与深度压缩三步流水职责；能够解释激活离群通道下 Wanda 准则与弹性嵌套裁剪的工作机理；能够推导高温蒸馏损失的 $1/T^2$ 梯度缩放规律并辨析语言模型前反向散度与策略内蒸馏的适用场景（正文末尾附有简明参考解答，供学完对照自检）。

## 剪枝基础、稀疏粒度谱系与硬件加速权衡

深度神经网络在训练阶段需要充裕的参数自由度以平滑非凸损失曲面、帮助随机梯度下降收敛至平坦极小值；进入推理阶段后，大量小幅值或高度线性相关的连接便可安全移除。设预训练稠密模型参数为 $w \in \mathbb{R}^P$，剪枝旨在寻找二值掩码 $m \in \{0, 1\}^P$ 及必要时经补偿或微调更新的保留参数 $\widehat{w}$，使稀疏参数 $\widehat{w} \odot m$ 满足非零元预算 $\|m\|_0 \le K$（稀疏度 $s = 1 - K / P$）并最小化任务损失增量。按掩码生成阶段划分，工程实践包含三类剪枝时机。第一类是应用最广的训练后剪枝（post-training pruning），对已收敛稠密模型剔除冗余参数并辅以短周期微调；第二类是训练中渐进剪枝，按平滑调度曲线逐步抬升稀疏度，允许被掩蔽权重继续接收梯度以支持“剪枝与动态恢复”（prune-and-regrow），避免早期噪声误杀潜在重要连接；第三类是全周期动态稀疏训练，从初始化起维持固定非零预算，周期性按幅值剔除连接并按梯度唤醒休眠连接，连同训练期显存一并压缩。

剪枝产物能否转化为实测内存节省与延迟缩减，首要取决于零元素在张量中的几何规整度，即剪枝粒度。非结构化逐元素剪枝、`2:4` 半结构化剪枝与整通道结构化剪枝三类代表形态如下图所示。

![三类剪枝粒度的权重矩阵形态与硬件执行特性对照。非结构化剪枝任意坐标独立置零，精度保持最优但访存不规则；2 比 4 半结构化剪枝每连续 4 个元素保留 2 个非零元，借 2 比特索引对接稀疏张量核心；整通道结构化剪枝按整列移除，直接物理收缩为稠密小矩阵。](fig/pruning_granularity.svg){width=94%}

非结构化剪枝（unstructured pruning）允许权重矩阵任意坐标独立置零，组合自由度最大，在 80% 以上高稀疏度下精度保持最优。但正如第 5 章与 7.4.2 所分析的，GPU 加速器依赖连续合并访存与规整分块计算；将散落分布的非零元存为压缩稀疏行（compressed sparse row，简称 CSR）格式，不仅每个非零元需附带 16 位或 32 位坐标索引（中等稀疏度下索引开销几乎抵消零值压缩收益），而且间接寻址会打断矩阵单元流水，通常需超过 85% 稀疏度才能追平稠密矩阵乘实测速度。

为兼顾细粒度精度与规整硬件流水，现代图形处理器（自 NVIDIA Ampere 架构起）引入硬件原生的 `N:M` 半结构化稀疏（semi-structured sparsity），标准形态为 `2:4` 稀疏[^ampere-2to4-prune]。它规定沿矩阵乘归约维（权重行方向）每连续 $M = 4$ 个元素内至多保留 $N = 2$ 个非零元，固定提供 50% 稀疏度。以 16 位半精度浮点（FP16）权重为例，原稠密 4 元组共占 $4 \times 16 = 64$ 比特；经 `2:4` 裁剪后，保留的 2 个非零值占 $2 \times 16 = 32$ 比特，外加各自 $\log_2 4 = 2$ 比特的组内列偏移索引（合计仅 4 比特元数据），总存储降至 36 比特，约为原稠密体积的 $56.25\%$（8 位定点权重下则为 $2 \times 8 + 4 = 20$ 比特，约为原体积的 $62.5\%$）。硬件稀疏张量核心在执行矩阵乘累加指令时，由片上多路选择器按这 2 比特索引直接从输入激活分块对应的 4 个连续元素中挑选出与非零权重配对的 2 个有效激活送入乘累加阵列，完全省去零值乘法周期，在规整合并访存下实现理论两倍算力吞吐（底层打包编码与核函数调度详见 7.4.7）。

[^ampere-2to4-prune]: `2:4` 半结构化稀疏硬件加速随 NVIDIA A100 架构落地（参见 Asit Mishra 等人 2021 年论文《Accelerating Sparse Deep Neural Networks》），通过局部 4 元组约束消除了通用稀疏格式的不规则访存瓶颈。

结构化剪枝（structured pruning）将裁剪单元对齐到全连接层整列通道、卷积层整个三维滤波器（filter）、Transformer 注意力头或整层模块。整列通道及其前驱层对应输出行一经剔除，剩余参数在内存中直接重排为尺寸更小的纯稠密矩阵 $W_{\text{dense}} \in \mathbb{R}^{d_{\text{out}} \times k}$（$k < d_{\text{in}}$），无需任何专用稀疏硬件或稀疏算子库，在 GPU 加速器、手机神经网络处理器与通用 CPU 主机上均可直接获得成比例的内存与延迟缩减，代价是强几何约束下同稀疏率原始精度损失较大。下面以纯 Python 标准库给出 `2:4` 半结构化剪枝与整输入通道结构化收缩的教学示意实现（完整代码与测试见配套仓库本小节目录下的 `code/prune_distill.py` 与 `code/test.py`）。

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

上方 `prune_2to4_semistructured` 保持原逻辑形状（部署期压入半宽值数组与 2 比特索引），而 `prune_structured_in_channels` 直接将矩阵列宽物理缩减为 `keep_k`。

## 重要性评估准则与结构化剪枝优化

定量评估候选参数重要性的经典准则，可由损失函数 $\mathcal{L}(w)$ 在当前参数 $w \in \mathbb{R}^P$ 处的二阶泰勒展开统一导出。施加参数扰动 $\delta w$ 时，忽略高阶余项后的损失变化为

$$\Delta \mathcal{L} = \mathcal{L}(w + \delta w) - \mathcal{L}(w) \approx g^\top \delta w + \frac{1}{2} \delta w^\top H \delta w$$

其中 $g = \nabla_w \mathcal{L}(w)$ 为梯度向量，$H = \nabla_w^2 \mathcal{L}(w)$ 为海森矩阵。

零阶权重幅值准则直接取 $\mathcal{S}_i^{\text{mag}} = |w_i|$（结构化通道取组内 $L_1$ 或 $L_2$ 范数）。这等价于假设网络已收敛至驻点 $g = 0$ 且局部曲率各向同性 $H = c I$，此时单独将 $w_i$ 置零（$\delta w = -w_i e_i$）引起 $\Delta \mathcal{L}_i \approx \frac{c}{2} w_i^2$，与 $|w_i|$ 排序一致。当网络处于微调非驻点或快速评估激活通道切出影响时，一阶项占主导，忽略二阶项可得一阶泰勒梯度乘积准则 $\mathcal{S}_i^{(1)} = |w_i \cdot g_i|$，工程上常在校准小批量上取 $|w_i g_i|$ 或 $(w_i g_i)^2$ 的样本均值以消除单样本梯度正负抵消，仅需一次常规反向传播即可算出。

在收敛极小点 $g \approx 0$ 附近，不同参数方向的曲率差异可达数个数量级。Yann LeCun 等人提出的最优脑损伤（optimal brain damage，简称 OBD）采用海森对角近似给出显著性 $\mathcal{S}_i^{\text{OBD}} = \frac{1}{2} H_{ii} w_i^2$[^obd-obs]。Babak Hassibi 与 David Stork 提出的最优脑外科手术（optimal brain surgeon，简称 OBS）进一步保留非对角耦合项，允许在将 $w_i$ 置零的同时联动调整其余未剪参数以最小化二阶损失，即求解等式约束二次规划

$$\min_{\delta w \in \mathbb{R}^P} \frac{1}{2} \delta w^\top H \delta w \quad \text{满足约束} \quad e_i^\top \delta w + w_i = 0$$

由拉格朗日函数 $\frac{1}{2} \delta w^\top H \delta w + \lambda (e_i^\top \delta w + w_i)$ 对 $\delta w$ 求导得 $\delta w = -\lambda H^{-1} e_i$，代入约束解出 $\lambda = w_i / [H^{-1}]_{ii}$，同时得到 OBS 重要性准则与其余保留参数的闭式最优补偿量

$$\mathcal{S}_i^{\text{OBS}} = \frac{w_i^2}{2 [H^{-1}]_{ii}}, \qquad \delta w^* = -\frac{w_i}{[H^{-1}]_{ii}} H^{-1} e_i$$

当参数 $w_i$ 可被同层其他参数线性替代时，$[H^{-1}]_{ii}$ 较大而 $\mathcal{S}_i^{\text{OBS}}$ 较小，优先剪除后借 $\delta w^*$ 免微调即时修正剩余权重，这构成了后文大模型一次性剪枝 SparseGPT 的理论基础。

[^obd-obs]: 最优脑损伤（OBD）由 Yann LeCun 等人于 1989 年在 NeurIPS 提出；最优脑外科手术（OBS）由 Babak Hassibi 与 David Stork 于 1992 年在 NeurIPS 提出，确立了利用全海森逆矩阵挑选剪枝位置并联动补偿剩余权重的二阶理论。

在整通道与滤波器结构化剪枝中，还常结合三类训练期诱导与训练后重构机制。第一是通道缩放因子稀疏正则化（以 Network Slimming 为代表），它无需新增任何额外门控参数，直接复用卷积层或线性层后紧跟的批归一化（Batch Normalization）层自带的可学习通道仿射缩放系数 $\gamma_c$（第 $c$ 个通道的输出写为 $y_c = \gamma_c \hat{x}_c + \beta_c$），在总训练目标中叠加 $L_1$ 稀疏惩罚项 $\mathcal{L}_{\text{total}} = \mathcal{L}_{\text{task}}(w, \gamma) + \eta \sum_c |\gamma_c|$（在 $\gamma_c = 0$ 不可导点采用次梯度或平滑胡伯函数更新）。训练收敛后大批次要通道的 $|\gamma_c|$ 被自动压至趋零常数，此时将该通道连同对应的偏置 $\beta_c$ 整组剪除（或将微小的 $\beta_c$ 吸收进下一层偏置项），后续网络特征几乎不受扰动。第二是基于激活与层输出重建误差的通道选择（以 ThiNet 与通道套索回归为代表），在校准样本集上固定下一层剪枝前的真实输入输出响应，通过贪心后向逐一剔除对输出波动贡献最小的输入通道（或求解输入通道稀疏套索回归），再用普通最小二乘法闭式更新保留通道的权重矩阵，直接将单层裁剪误差在局部消化。第三是交替方向乘子法（alternating direction method of multipliers，简称 ADMM）约束剪枝，针对非凸基数约束集合 $\mathcal{C} = \{w \mid \text{满足指定通道或分块稀疏上限}\}$，引入辅助稀疏投影变量 $z \in \mathcal{C}$ 与缩放对偶残差变量 $u$，交替执行两步迭代，第一步用标准随机梯度下降极小化带平滑二次牵引中心的目标 $\mathcal{L}_{\text{task}}(w) + \frac{\rho}{2}\|w - z + u\|_2^2$ 更新连续权重 $w$，第二步通过闭式欧氏投影把 $w + u$ 中范数最小的通道直接截断置零得到严格满足硬件预算的 $z$，并更新对偶项 $u \leftarrow u + w - z$，由此兼顾了高压缩率下的寻优收敛稳定性与结构规整度。

## 逐层剪枝率选择、彩票假说与深度压缩流水

深度网络各层的参数冗余度极不均匀。视觉网络的首层卷积直接提取原始像素边缘且参数极少，末层分类头直接划分决策边界，两者对剪枝高度敏感；中间宽隐藏层则包含大量冗余。因此工程上先冻结其余层、逐层扫掠稀疏比例绘制精度跌落曲线以执行逐层敏感度分析，或采用自动模型压缩（AutoML for Model Compression，简称 AMC）等方法，将各层形状、浮点运算量与剩余预算作为状态，由强化学习智能体在满足目标硬件实测延迟约束下自动搜索最优非均匀逐层剪枝率[^amc-han]（架构搜索详见 6.3.4）。在执行高比例压缩时，单步硬剪极易跳出泰勒近似有效邻域，通常采用多轮“迭代剪枝与微调”，每轮剔除 15% 至 20% 低分存活权重并以小学习率微调恢复，渐进抵达目标稀疏度。

[^amc-han]: AMC 由 Yihui He、Ji Lin、Zhijian Liu 等人于 2018 年在 ECCV 论文《AMC, AutoML for Model Compression and Acceleration on Mobile Devices》中提出，以验证精度为奖励自动搜索对齐移动端延迟预算的逐层通道剪枝率。

既然迭代剪枝后的稀疏拓扑能够保持高精度，为何直接按同一稀疏掩码重新随机初始化一个小网络从头训练却往往精度低迷？Jonathan Frankle 与 Michael Carbin 提出的彩票假说（lottery ticket hypothesis）解答了这一疑问[^lth-frankle]。实验证实，随机初始化的稠密过参数化网络中天然包含若干“中奖彩票”稀疏子网；若将迭代剪枝找出的掩码 $m$ 所对应的存活连接精确重置回该稠密网络训练前的原始初始化数值 $w^{(0)} \odot m$（深层残差网络中则回滚至训练极早期前 1% 至 5% 步数的快照 $w^{(k)} \odot m$，称为权重回滚），单独从头训练该稀疏子网即可在同等步数内达到原稠密网的测试精度，而换用新随机种子则失败。这表明过参数化在优化初期相当于并行提供了海量初始化子网组合，确保高概率存在落入良性优化盆地的子网。

[^lth-frankle]: 彩票假说由 Jonathan Frankle 与 Michael Carbin 于 2019 年在 ICLR 最佳论文《The Lottery Ticket Hypothesis, Finding Sparse, Trainable Neural Networks》中提出，后续引入早期权重回滚将其推广至深层网络。

在面向嵌入式与端侧存储极限的部署中，Song Han 等人提出的深度压缩（deep compression）将剪枝与前序量化、熵编码正交组合为三步无损流水[^deep-comp]。第一步通过迭代剪枝与重训削减约九成连接，并以 5 至 8 比特相对列间距编码 CSR 稀疏索引（超限间距处补零值虚拟非零元）；第二步承接 6.3.1 的 K 均值聚类量化，将单层存活权重聚类为共享码本质心（如卷积层 8 比特、全连接层 4 比特）并累加簇内梯度微调质心；第三步针对聚类码字与相对间距高度偏斜的概率分布施加无损变长霍夫曼编码，进一步削减 20% 至 30% 体积，将经典视觉网络压缩 35 至 49 倍而零精度损失，使权重得以常驻片上静态随机存取存储器。

[^deep-comp]: 深度压缩三步流水由 Song Han、Huizi Mao 与 William Dally 于 2016 年在 ICLR 最佳论文《Deep Compression, Compressing Deep Neural Networks with Pruning, Trained Quantization and Huffman Coding》中提出。

## 大语言模型免微调剪枝与弹性嵌套架构

进入百亿至千亿参数大语言模型（large language model，简称 LLM）时代，传统“迭代剪枝加全量反向传播微调”遭遇两道壁垒，其一是全参数微调所需的显存与集群算力开销高昂，其二是隐藏层自发涌现幅值高出常规通道数十倍的持久离群激活通道（见 6.3.1）。若沿用仅看权重大小的纯幅值剪枝，连接在离群通道上数值较小但乘积贡献巨大的关键权重会被误删，导致免微调生成瞬间失真。这催生了仅靠百余条无标注校准样本、零梯度回传的一次性后训练剪枝，机理对照如下图所示。

![大模型含离群激活通道下的免微调剪枝机理对照。纯权重幅值准则忽视输入尺度，误剪高幅离群通道上的小权重而致输出失真；Wanda 以权重绝对值乘输入激活范数识别关键连接，SparseGPT 借校准集经验海森逆实施逐列二阶补偿，均在零梯度回传下保持高精度。](fig/wanda_sparsegpt.svg){width=94%}

Elias Frantar 与 Dan Alistarh 提出的 SparseGPT 将整网压缩解耦为逐层最小二乘重构 $\min_{\widehat{W}} \|X W^\top - X \widehat{W}^\top\|_F^2$（$X \in \mathbb{R}^{N \times d_{\text{in}}}$ 为校准激活）[^sparsegpt-wanda]。由于权重矩阵 $W$ 的所有输出行共享同一个输入海森矩阵 $H = 2 X^\top X + \lambda I$，全层仅需计算一次海森逆，并借乔列斯基三角分解按列从左向右扫描剪枝、同步对右侧未剪列施加 OBS 二阶误差补偿，数小时内即可在单卡上将千亿模型剪至 50% 或 `2:4` 稀疏而困惑度几乎不升。Mingjie Sun 等人提出的 Wanda（Pruning by Weights and Activations）更进一步省去了海森求逆与权重更新，直接以权重绝对值乘对应输入通道在校准集上的激活 $L_2$ 范数作为逐输出行比较得分

$$S_{ij}^{\text{Wanda}} = |W_{ij}| \cdot \|X_{\cdot, j}\|_2 = |W_{ij}| \cdot \sqrt{\sum_{n=1}^{N} X_{nj}^2}$$

该指标恰对应输入海森对角近似下的 OBD 显著性平方根。配套代码中的 `wanda_row_prune` 与 `wanda_vs_magnitude_prune` 核验了含高幅离群通道（第 3 列激活幅值约 40、对应权重仅 `0.18`）时的免微调重构误差对比，如下所示。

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

测试中纯幅值剪枝均方误差达 `49.29`，而 Wanda 自动保留离群列使误差骤降至 `0.31`。此外，运行期还可根据动态输入按需跳过未激活前馈神经元的上下文稀疏（contextual sparsity），或渐进剔除冗余注意力头及低注意力背景词元。

[^sparsegpt-wanda]: SparseGPT 详见 Elias Frantar 与 Dan Alistarh 2023 年 ICML 论文《SparseGPT, Massive Language Models Can Be Accurately Pruned in One-Shot》；Wanda 详见 Mingjie Sun 等人 2024 年 ICLR 论文《A Simple and Effective Pruning Approach for Large Language Models》。

当需要为云端、车载与手机终端提供多档位稠密基座模型族而免除从头重复预训练时，工程界广泛采用弹性嵌套架构与“结构化裁剪加轻量蒸馏”范式，流程如下图所示。

![弹性嵌套子网与结构化剪枝加轻量恢复蒸馏衍生多尺寸模型族流程。从单次预训练大模型出发，按校准重要性剔除冗余深层并沿前缀切片收缩隐藏通道、注意力头与前馈神经元，再经原模型作为教师的短周期蒸馏恢复，低成本产出覆盖云边端的多档位稠密模型族。](fig/elastic_minitron.svg){width=94%}

原生弹性路线如一次训练全能网络（Once-for-All，见 6.3.4）与嵌套架构 MatFormer 在训练期施加多粒度联合损失，使前馈中间层的前缀子维度各自构成完整子网，部署期按需直接切片。后训练裁剪路线如 NVIDIA Minitron 则在已有预训练大模型上，依据校准集移除单层前后的隐藏态相似度整层删减冗余中后段层深，并按激活范数对通道、注意力头与前馈神经元重排后直接切片收缩（可配合轻量后训练架构搜索优选深宽配比），随后仅用原预训练词元量 1% 至 3% 的语料以原模型为教师执行知识蒸馏，即可产出显著优于从零同数据量预训练的高质量紧凑模型族[^minitron-ref]。前馈子层按重要性重排切片的示意代码如下所示。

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

[^minitron-ref]: Minitron 详见 Saurabh Muralidharan 等人 2024 年 NeurIPS 论文《Compact Language Models via Pruning and Knowledge Distillation》；嵌套前缀弹性架构详见《MatFormer, Nested Transformer for Elastic Inference》（2024 年）。

## 知识蒸馏原理、软标签暗知识与大模型蒸馏路线

知识蒸馏解耦了“从原始数据归纳规律所需的搜索容量”与“推理部署所需的紧凑容量”。单热（one-hot）硬标签仅指出唯一正确类别而抹去了错误类别间的语义亲疏关系；Geoffrey Hinton 等人通过引入温度系数 $T > 1$ 软化输出概率分布，解锁了非目标类间相对概率所承载的“暗知识”（dark knowledge），其与特征蒸馏及现代序列蒸馏的架构如下图所示[^hinton-kd]。

![知识蒸馏核心监督层次与语言模型序列蒸馏演进。学生模型一方面经投影适配器对齐冻结教师的中间表征，另一方面在输出端经高温 T 软化对数几率以匹配教师软标签暗知识，并对 KL 散度乘温度平方抵消梯度衰减；自回归语言模型进一步采用策略内自采样纠偏、反向 KL 模式寻求与长思维链轨迹蒸馏。](fig/distillation_arch.svg){width=94%}

[^hinton-kd]: 知识蒸馏与高温软标签体系由 Geoffrey Hinton、Oriol Vinyals 与 Jeff Dean 于 2015 年在论文《Distilling the Knowledge in a Neural Network》中奠定。

设教师与学生未归一化对数几率向量分别为 $z^{(t)}, z^{(s)} \in \mathbb{R}^C$。我们可以用一组四分类数值样例直观看到温度系数的作用。假设输入一张“猎豹”图像，教师模型对“猎豹、家猫、卡车、青蛙”四类的对数几率输出为 $z^{(t)} = [8.0, 4.0, 0.0, -4.0]$。在常温 $T = 1$ 下，Softmax 概率分布为 $[0.9817, 0.0180, 0.0003, 0.000006]$，与近似单热的硬标签相差无几，“家猫”与“卡车”相对于“猎豹”的视觉相似结构几乎难以在梯度中体现；而当把温度调高至 $T = 4$ 时，软化概率分布 $p_c^{(t)}(T) = \frac{\exp(z_c^{(t)} / T)}{\sum_{j=1}^C \exp(z_j^{(t)} / T)}$ 变为 $[0.6439, 0.2369, 0.0871, 0.0321]$，非目标类中同属猫科动物的“家猫”获得了近四分之一的显著监督权重，而语义无关的“青蛙”仍保持最低占比（在学生模型训练完成上线推理时，恢复 $T = 1$ 输出正常尖锐预测）。衡量软分布差异的库尔贝克-莱布勒散度（Kullback-Leibler divergence，简称 KL 散度）损失 $\mathcal{L}_{\text{KD}}(T) = \sum_{c=1}^C p_c^{(t)}(T) \ln \frac{p_c^{(t)}(T)}{p_c^{(s)}(T)}$ 对学生对数几率 $z_c^{(s)}$ 的精确偏导为

$$\frac{\partial \mathcal{L}_{\text{KD}}(T)}{\partial z_c^{(s)}} = -\sum_{k=1}^{C} p_k^{(t)}(T) \frac{\partial \ln p_k^{(s)}(T)}{\partial z_c^{(s)}} = \frac{1}{T}\Big(p_c^{(s)}(T) - p_c^{(t)}(T)\Big)$$

在高温极限 $T \gg |z_k|$ 下作一阶展开 $\exp(z_k / T) \approx 1 + z_k / T$，假设对数几率已零均值化（$\sum_{j=1}^C z_j^{(t)} = \sum_{j=1}^C z_j^{(s)} = 0$），分母恰为 $C$，代入上式可得渐近梯度

$$\frac{\partial \mathcal{L}_{\text{KD}}(T)}{\partial z_c^{(s)}} \approx \frac{1}{T}\left(\frac{1 + z_c^{(s)} / T}{C} - \frac{1 + z_c^{(t)} / T}{C}\right) = \frac{1}{C T^2}\Big(z_c^{(s)} - z_c^{(t)}\Big)$$

这揭示了两项核心结论，第一是高温软标签蒸馏渐近等价于零均值对数几率均方误差回归；第二是未缩放的 $\mathcal{L}_{\text{KD}}(T)$ 梯度按 $1 / T^2$ 衰减，而常温硬标签交叉熵 $\mathcal{L}_{\text{CE}}$ 梯度恒为 $\mathcal{O}(1)$ 量级，故联合训练目标必须对蒸馏项显式乘 $T^2$ 补偿，写为 $\mathcal{L}_{\text{total}} = (1 - \alpha)\mathcal{L}_{\text{CE}}(y, p^{(s)}(1)) + \alpha T^2 \mathcal{L}_{\text{KD}}(T)$。配套代码中的 `kd_kl_loss_and_grad` 实现了该解析梯度与 $T^2$ 补偿（`code/test.py` 核验了 $T = 20$ 相对 $T = 10$ 时原始梯度范数比值 `0.2507` 紧贴 $(10/20)^2$，乘 $T^2$ 后比值稳定在 `1.0029`），如下所示。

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

除末端响应蒸馏外，监督信号还可下沉至网络内部与跨样本几何结构。当学生网络层深较深而通道较窄时，仅靠输出端损失容易在浅中层遭遇梯度弥散，中间隐藏层特征蒸馏（以 FitNets 为代表）在学生选定中间层上挂载一个仅在训练期参与计算的轻量线性投影或 $1 \times 1$ 卷积适配层 $g_\phi$，将学生窄通道特征图 $h^{(s)}$ 投影对齐至教师宽通道特征图 $h^{(t)}$ 的空间与通道形状后极小化均方误差 $\|h^{(t)} - g_\phi(h^{(s)})\|_2^2$，待训练结束直接卸除 $g_\phi$ 而不增加任何推理延迟；后续研究又提炼出无需通道投影适配器的空间注意力能量图蒸馏（对特征图沿通道维求平方和归一化后对齐空间显著区域）以及匹配小批量内样本对余弦相似度或特征格拉姆矩阵的关系蒸馏。在目标检测与语义分割等密集空间预测任务中，背景区域往往占据图像八成以上面积，若对整幅特征图均等回归反而会令背景噪声压倒前景目标特征，因此专用检测分割蒸馏一方面采用前景与背景解耦掩码，重点放大真实标注框内部及分类高置信边界邻域的特征对齐权重，另一方面通过空间像素对长程亲和矩阵或通道级归一化蒸馏传递多物体遮挡边界与全局上下文拓扑。在训练协同拓扑上，缺乏预训练大教师时可采用两个或多个同量级紧凑网络同步从头训练、每步互以对方软预测为监督信号的在线互学习蒸馏（Deep Mutual Learning），或令同架构网络以自身上一代收敛权重快照及最深层分类头指导浅层辅助分支的自蒸馏（self-distillation）；而面对容量极小、常规训练甚至容易欠拟合的微控制器端侧模型（详见 6.3.5），则采用反向的“网络增广”（network augmentation）机制，把极小目标模型作为核心子网嵌入一个更宽的辅助超网中共享权重联合训练，借外部宽分支提供丰富的辅助梯度信号帮助核心子网跳出局部劣质解，部署时直接剥离外部辅助分支而维持零额外推理成本。

在自回归大语言模型序列蒸馏中，白盒词元级分布蒸馏需解决散度方向与暴露偏差两大核心问题。第一，面对大词表多峰教师条件分布 $P(y_t \mid x, y_{<t})$，传统前向 KL 散度 $\text{KL}(P \,\|\, Q_\theta)$ 具有“均值寻求”倾向，强迫容量有限的学生 $Q_\theta$ 覆盖所有次要峰而把概率摊向两峰之间的无意义低概率区域；以 MiniLLM 为代表的方法转而采用反向 KL 散度 $\text{KL}(Q_\theta \,\|\, P)$（或偏斜散度），凭借“模式寻求”特性让学生集中容量锁定教师的高置信主模式[^llm-kd-ref]，两者的计算对比如下所示。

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

第二，离线语料上的教师强制训练使学生仅见过完美历史前缀，上线自回归生成一旦出现微小偏差便会滑入分布外状态而雪崩失真（即暴露偏差）。策略内蒸馏（on-policy distillation，如 GKD）在训练中直接令学生按自身当前分布自回归采样序列 $y \sim Q_\theta(\cdot \mid x)$，再由冻结教师在学生真实踏入的每个前缀位置给出正确下一步分布即时纠偏。此外，当旗舰教师仅开放文本接口或具备 6.2.5 所述强化学习激发的长思维链多步推理表现时，通过收集教师生成并经程序或规则拒绝采样校验的长思维链推理轨迹（reasoning trace distillation）微调紧凑学生，如 DeepSeek-R1 蒸馏系列所示，可将复杂数学与代码多步推演水平高效迁移至端侧轻量模型。紧接着的 6.3.3 与 6.3.4 将从“压缩既有大图”迈向“原生设计高效算子拓扑与硬件感知神经架构搜索”。

[^llm-kd-ref]: 语言模型反向 KL 蒸馏详见 Yuxian Gu 等人 2024 年 ICLR 论文《MiniLLM, Knowledge Distillation of Large Language Models》；策略内自采样纠偏蒸馏详见 Rishabh Agarwal 等人 2024 年 ICLR 论文《On-Policy Distillation of Language Models, Learning from Self-Generated Mistakes》。

## 本节核心问题参考解答

对应开篇学习目标中的四组核心问题，下面给出简明参考解答，供学完对照自检。

关于三类剪枝粒度与海森逆对角准则，非结构化剪枝自由度与精度最高，但坐标不规则导致通用硬件难加速；`2:4` 半结构化剪枝每连续 4 元素保留 2 个非零元，借 2 比特索引配合稀疏张量核心在五成稀疏下获两倍算力吞吐；整通道或整层结构化剪枝直接物理收缩为更小的纯稠密张量，无需特殊稀疏硬件即可在任意处理器上直获实测加速。在极小点 $\nabla_w \mathcal{L} \approx 0$ 处求解带置零约束 $e_i^\top \delta w + w_i = 0$ 的二阶损失极小化 $\min \frac{1}{2} \delta w^\top H \delta w$，由拉格朗日乘子法即得 OBS 准则 $\mathcal{S}_i^{\text{OBS}} = \frac{w_i^2}{2 [H^{-1}]_{ii}}$ 及剩余参数补偿 $\delta w^* = -\frac{w_i}{[H^{-1}]_{ii}} H^{-1} e_i$。

关于逐层敏感度、彩票假说与深度压缩流水，首末层敏感度高而中间宽层冗余度高，需借敏感度分析或强化学习（AMC）分配非均匀剪枝率并迭代微调。彩票假说表明随机初始化稠密网内含稀疏中奖子网，重置回初始值或早期回滚权重单独训练即可达原稠密网精度。深度压缩依次串联迭代剪枝（相对列间距稀疏索引）、K 均值聚类量化码本共享与偏斜分布无损霍夫曼编码三步。

关于大模型离群激活、Wanda 与弹性嵌套裁剪，百亿大模型存在高幅离群激活通道且难承全量重训，纯幅值剪枝会误删离群通道上的小权重关键连接；Wanda 免求逆按 $|W_{ij}| \cdot \|X_{\cdot, j}\|_2$ 逐行打分自动保护离群通路（SparseGPT 则借共享输入海森逆逐列二阶补偿）。弹性嵌套模型（MatFormer / Minitron）按校准重要性剔除冗余深层并沿前缀切片收缩宽度维度，配合极少词元的轻量蒸馏衍生多尺寸稠密模型族。

关于蒸馏 $T^2$ 梯度补偿与序列蒸馏演进，软标签散度梯度 $\frac{1}{T}(p_c^{(s)}(T) - p_c^{(t)}(T))$ 在高温零均值展开下渐近为 $\frac{1}{C T^2}(z_c^{(s)} - z_c^{(t)})$，按 $1/T^2$ 衰减，故与硬标签交叉熵联合训练时必须乘 $T^2$。大模型序列蒸馏中，反向 KL 以模式寻求锁定教师主峰避免过平滑，策略内蒸馏在学生自采样轨迹上由教师逐词元纠偏以消除暴露偏差，长思维链轨迹蒸馏则经拒绝采样校验迁移多步演绎水平。

## 参考来源

- Song Han、Huizi Mao 与 William J. Dally，Deep Compression, Compressing Deep Neural Networks with Pruning, Trained Quantization and Huffman Coding（ICLR，2016 年），迭代剪枝、聚类量化与霍夫曼编码三步流水
- Yann LeCun、John S. Denker 与 Sara A. Solla，Optimal Brain Damage（NeurIPS，1989 年），以及 Babak Hassibi 与 David G. Stork，Second Order Derivatives for Network Pruning, Optimal Brain Surgeon（NeurIPS，1992 年），二阶泰勒海森逆剪枝准则与联动权重补偿
- Jonathan Frankle 与 Michael Carbin，The Lottery Ticket Hypothesis, Finding Sparse, Trainable Neural Networks（ICLR，2019 年），过参数化网络可训练稀疏子网与权重回滚机理
- Elias Frantar 与 Dan Alistarh，SparseGPT, Massive Language Models Can Be Accurately Pruned in One-Shot（ICML，2023 年），以及 Mingjie Sun 等，A Simple and Effective Pruning Approach for Large Language Models（ICLR，2024 年），大模型免微调二阶补偿与激活感知 Wanda 剪枝
- Saurabh Muralidharan 等，Compact Language Models via Pruning and Knowledge Distillation（NeurIPS，2024 年），结构化层深宽度裁剪配合轻量蒸馏衍生紧凑大模型族（Minitron）
- Geoffrey Hinton、Oriol Vinyals 与 Jeff Dean，Distilling the Knowledge in a Neural Network（2015 年），高温软标签暗知识与 $T^2$ 梯度补偿
- Yuxian Gu 等，MiniLLM, Knowledge Distillation of Large Language Models（ICLR，2024 年），以及 Rishabh Agarwal 等，On-Policy Distillation of Language Models, Learning from Self-Generated Mistakes（ICLR，2024 年），语言模型反向 KL 蒸馏与策略内自采样纠偏蒸馏
- 麻省理工学院 6.5940《TinyML and Efficient Deep Learning Computing》（Song Han 主讲）公开课程讲义，剪枝粒度谱系、`2:4` 半结构化稀疏、AMC 自动剪枝与网络增广
