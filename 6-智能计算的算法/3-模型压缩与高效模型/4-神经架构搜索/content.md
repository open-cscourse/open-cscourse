# 神经架构搜索

在 6.3.1 与 6.3.2 中，我们学习了在给定骨干网络拓扑的前提下利用低比特量化、结构化剪枝与知识蒸馏削减冗余参数与运算开销；6.3.3 则梳理了 MobileNet、ShuffleNet 与 EfficientNet 等人工设计的轻量网络族，并确立了一条重要系统规律，即更低的浮点运算次数（floating-point operations，简称 FLOPs）或更少的参数量绝不自动带来更低的真实硬件推理延迟。然而，手工调配倒残差块的扩展比、分组数、卷积核尺寸与注意力位置不仅往往耗费算法专家数月试错周期，而且针对移动中央处理器（central processing unit，简称 CPU）手工打磨出的最优配比一旦迁移至服务器图形处理器（graphics processing unit，简称 GPU）、数字信号处理器（digital signal processor，简称 DSP）或片上内存仅数百千字节的微控制器（microcontroller unit，简称 MCU），便不再处于最优工作点。本小节聚焦如何把网络拓扑设计转化为可计算、可加速且紧贴目标芯片物理特性的自动化寻优过程，即神经架构搜索（neural architecture search，简称 NAS）。

为避免多义词歧义，本小节提及“架构参数”时专指决定算子连接、卷积核大小、层深度与通道宽度的结构变量（记作 $a$ 或连续松弛向量 $\alpha$），提及“网络权重”时指算子内部通过反向传播学习的数据变换参数（记作 $w$），提及“超网”（supernet）时指将搜索空间内全部候选子网（subnet）作为子图囊括在内并共享底层权重的有向无环母图。本小节沿“确立寻优框架、突破评估算力墙、对齐目标真机”的三步脉络展开，整体逻辑如下图所示。

![本小节的逻辑结构导图。从手工设计轻量网络试错漫长且跨硬件失配、朴素自动搜索又面临数千加速卡天算力高墙的双重矛盾出发，依次剖析三要素与搜索策略、架构评估加速与共享超网，以及硬件感知搜索与帕累托寻优。](fig/roadmap.svg){width=94%}

全节第一部分将拆解神经架构搜索由搜索空间、搜索策略与性能评估策略构成的三要素闭环，对比链式宏观空间、重复单元微观空间与分阶段层次化空间，随后依次讲解随机基线、贝叶斯优化、强化学习控制器、老化进化算法，以及可微架构搜索（differentiable architecture search，简称 DARTS）的双层优化、跳跃连接坍塌机理与通道分辨率掩码松弛。

第二部分将直面朴素搜索独立训练上万个子网耗费数千加速卡天的评估算力瓶颈。该部分将依次介绍低保真度近似与早停调度、保持函数输出等价的网络态射权重继承、单路径均匀采样超网（Single-Path One-Shot，简称 SPOS），再深入一次训练全能网络（Once-for-All，简称 OFA）消除大小子网梯度干扰的渐进式收缩训练，以及免训练零样本代理指标（zero-cost proxies）与训练配方联合搜索。

第三部分将承接 6.3.3 的访存代价分析，把目标设备的实测推理延迟与峰值内存直接纳入搜索目标。该部分将详解逐层算子延迟查找表（lookup table，简称 LUT）与核级延迟预测器如何以微秒级查表替代繁琐真机逐网实测，剖析无代理双路径门控搜索（ProxylessNAS）把超网显存压回单网水平的原理，并在精度、延迟与内存多维空间定义帕累托最优前沿（Pareto optimal frontier），归纳不同芯片上的异构架构演化规律。

读完本小节，读者应当能够拆解神经架构搜索三要素并对比三类搜索空间的取舍，阐明强化学习、老化进化与 DARTS 双层优化的原理及跳跃连接坍塌成因；能够说明单路径均匀采样与渐进式收缩训练如何克服超网权重共适应偏差及大小子网梯度冲突，并界定免训练代理指标的适用范围；能够运用逐层延迟查找表计算离散延迟与可微期望延迟，提取双目标帕累托最优前沿，并总结面向 GPU、移动处理器与微控制器的跨硬件架构适配规律（正文末尾附有简明参考解答，供学完对照自检）。

## 神经架构搜索的三要素框架与搜索空间设计

神经架构搜索旨在从预先界定的合法拓扑集合 $\mathcal{A}$ 中寻找最优架构 $a^* \in \mathcal{A}$，使其在训练集 $\mathcal{D}_{\text{train}}$ 上学得最优网络权重 $w^*(a)$ 后，能在独立验证集 $\mathcal{D}_{\text{val}}$ 上最大化泛化精度并满足硬件资源上限 $B_{\text{hw}}$。用带约束双层优化形式表示，其目标为

$$a^* = \arg\max_{a \in \mathcal{A}} \operatorname{Perf}\!\left(w^*(a), a; \mathcal{D}_{\text{val}}\right), \quad \text{其中 } w^*(a) = \arg\min_{w} \mathcal{L}\!\left(w, a; \mathcal{D}_{\text{train}}\right), \quad \text{且 } \operatorname{Cost}(a) \le B_{\text{hw}}$$

围绕该优化目标，任何神经架构搜索系统均可正交拆解为三大模块，分别是界定“在什么范围内搜”的搜索空间（search space）、决定“如何生成下一批候选架构”的搜索策略（search strategy），以及解决“如何快速测出候选架构优劣”的性能评估策略（performance estimation strategy）[^elsken-survey]。三要素的闭环关系与三类典型搜索空间如下图所示。

[^elsken-survey]: Thomas Elsken、Jan Hendrik Metzen 与 Frank Hutter 于 2019 年在《Journal of Machine Learning Research》发表综述《Neural Architecture Search, A Survey》，确立了搜索空间、搜索策略与性能评估策略的三要素经典框架。

![神经架构搜索的三要素闭环与三类搜索空间谱系。搜索空间划定合法拓扑域，搜索策略产生候选架构交由评估策略打分，验证准确率与目标硬件代价再回传驱动策略更新。](fig/nas_triad.svg){width=94%}

搜索空间的先验设计直接决定搜索难度与产出模型的硬件亲和度，其主流形态经历了三代演进。第一类是链式宏观搜索空间（chain-structured macro search space），整个网络由 $L$ 层顺序串联或附带简单跨层跳跃连接组成，算法逐层独立决定算子类别、卷积核尺寸、输出通道宽度与步长。链式空间与硬件串行流水线高度贴合，无复杂跨分支拼接开销，但自由度随总深度指数级增长（例如 20 层网络每层 18 种算子宽度组合即达 $18^{20} \approx 1.27 \times 10^{25}$），早期无权重共享时极难直接全局寻优。

第二类是基于重复单元的微观搜索空间（cell-based micro search space）。Barret Zoph 等人在 NASNet 中提出只搜索两类局部有向无环图微单元，一类是保持空间高宽与通道数不变的常规单元（normal cell），另一类是步长为 2 将高宽减半、通道翻倍的降采样单元（reduction cell）[^nasnet-ref]。每个单元仅含数个中间节点，搜出单元内部连接后按预设外部骨架重复堆叠即可组成完整网络。微观空间把自由度压缩到局部单元内（约 $10^9$ 至 $10^{13}$），且支持在小规模 CIFAR-10 数据集上搜索后通过加深加宽迁移至 ImageNet；但算法为在同参数量下冲刺高分，极易在单元内拼出多路并联碎片算子与频繁通道拼接，正如 6.3.3 所述，高分支度微拓扑会导致激活张量滞留缓存并产生细碎核函数启动开销，真机推理延迟往往偏慢。

[^nasnet-ref]: Barret Zoph 等人在 2018 年 IEEE 计算机视觉与模式识别会议（CVPR）发表《Learning Transferable Architectures for Scalable Image Recognition》，提出了由常规单元与降采样单元堆叠而成的 NASNet 模块化微观搜索空间。

第三类是分阶段层次化搜索空间（factorized hierarchical search space），已被 MnasNet、MobileNetV3 与 FBNet 等现代端侧搜索广泛采用。它按特征图分辨率将骨干划分为 5 至 7 个宏观阶段（stage），要求同一阶段内重复堆叠同构基础块，同时允许不同阶段独立选择块算子类型（如浅层用融合卷积 Fused-MBConv、深层用深度可分离倒残差 MBConv）、卷积核大小（$3 \times 3$、$5 \times 5$、$7 \times 7$）、重复层数、通道宽度及挤压激励（Squeeze-and-Excitation，简称 SE）注意力开关。这种设计既把空间规模控制在 $10^{13}$ 至 $10^{19}$ 的可驾驭范围，又契合浅层高分辨率重访存、深层低分辨率重语义的物理分工。

## 黑盒离散搜索策略从随机基线到强化学习与进化算法

架构编码 $a$ 本质上是离散组合变量，验证集准确率 $\operatorname{Perf}(a)$ 对离散选择不可直接求导。围绕如何在有限评估预算内平衡未知区域探索与高分邻域利用，离散黑盒搜索形成了三类代表方法。

第一类是随机搜索（random search）与贝叶斯优化（Bayesian optimization）。在先验设计精良的层次化空间内，均匀随机采样本身就是检验搜索算法有效性的强基线。贝叶斯优化利用高斯过程（Gaussian process）或树形结构 Parzen 估计器拟合“架构与精度”的后验分布与不确定度，最大化期望改进（expected improvement）采集函数以挑选下一个评估点；它在数百次以内的低预算搜索中样本效率突出，但受限于离散图距离核设计难度与高斯过程协方差求逆的立方级复杂度，面对数万次评估时常需改用神经网络代理模型。

第二类是强化学习架构搜索（reinforcement learning NAS）[^zoph-rl]。系统将网络架构编码为长度为 $T$ 的离散决策序列 $a_{1:T}$，使用参数为 $\theta_c$ 的自回归循环神经网络（recurrent neural network，简称 RNN）充当控制器，按策略分布 $\pi_{\theta_c}(a_{1:T}) = \prod_{t=1}^{T} \pi_{\theta_c}(a_t \mid a_{1:t-1})$ 采样候选子网，训练子网后以其验证集准确率作为标量奖励 $R(a)$。控制器借助策略梯度算法（REINFORCE 或近端策略优化 PPO）最大化期望奖励 $J(\theta_c) = \mathbb{E}_{a \sim \pi_{\theta_c}}[R(a)]$，梯度更新式为

$$\nabla_{\theta_c} J(\theta_c) \approx \frac{1}{K} \sum_{k=1}^{K} \sum_{t=1}^{T} \nabla_{\theta_c} \log \pi_{\theta_c}\!\left(a_t^{(k)} \mid a_{1:t-1}^{(k)}\right) \cdot \left(R(a^{(k)}) - b\right)$$

式中 $K$ 为单批并行采样子网数，$b$ 为历史奖励的指数移动平均基线，减去 $b$ 可在不改变梯度期望的前提下显著降低策略梯度方差。

[^zoph-rl]: Barret Zoph 与 Quoc V. Le 在 2017 年国际学习表征会议（ICLR）发表《Neural Architecture Search with Reinforcement Learning》，开创了使用循环神经网络控制器配合策略梯度自动搜索网络拓扑的研究路线。

第三类是进化架构搜索（evolutionary NAS），尤以 AmoebaNet 采用的老化进化算法（aging evolution）最为经典[^amoebanet-ref]。算法维护固定容量为 $P$ 的种群队列，每步随机抽取规模为 $S$ 的锦标赛子集，选其中适应度最高的个体作为父代并随机变异一处层级算子或连接生成子代，评估后推入队列尾部。与传统遗传算法每次淘汰种群中**最低分个体**不同，老化进化严格按先进先出顺序每次淘汰队列中**最早进入的最老个体**。由于短周期神经网络训练伴随初始化与采样随机噪声，保留历史最高分个体会让偶然抽中幸运种子拿了虚高分数的平庸架构长期霸占父代席位；强制老个体到期退役，确保只有后代能够反复独立考出高分的真正优良拓扑基因才能在世代更替中留存，从而显著增强抗噪鲁棒性与中期收敛速度。

[^amoebanet-ref]: Esteban Real 等人在 2019 年美国人工智能协会年会（AAAI）发表《Regularized Evolution for Image Classifier Architecture Search》，提出淘汰最老个体的老化进化算法并产出 AmoebaNet。

## 可微架构搜索的双层优化与通道分辨率松弛

黑盒离散搜索评估一个子网仅能换回单个标量奖励，未能利用网络内部的梯度方向。Hanxiao Liu 等人提出的可微架构搜索（DARTS）通过连续松弛（continuous relaxation）将离散算子选择转化为可微参数学习[^darts-ref]。

[^darts-ref]: Hanxiao Liu、Karen Simonyan 与 Yiming Yang 在 2019 年国际学习表征会议（ICLR）发表《DARTS, Differentiable Architecture Search》，用混合边连续松弛与双层梯度优化将搜索时间压缩至单卡数天。

设单元有向无环图中节点 $x^{(i)}$ 指向 $x^{(j)}$ 的边上共有 $|\mathcal{O}|$ 种候选算子，DARTS 为每个算子 $o \in \mathcal{O}$ 分配实数架构参数 $\alpha_o^{(i,j)}$，令所有候选算子并行计算并按 Softmax 概率加权求和得到混合边输出 $\bar{o}^{(i,j)}(x^{(i)})$

$$\bar{o}^{(i,j)}\!\left(x^{(i)}\right) = \sum_{o \in \mathcal{O}} p_o^{(i,j)} \cdot o\!\left(x^{(i)}\right), \quad \text{其中 } p_o^{(i,j)} = \frac{\exp\!\left(\alpha_o^{(i,j)}\right)}{\sum_{o' \in \mathcal{O}} \exp\!\left(\alpha_{o'}^{(i,j)}\right)}$$

此时整张混合超网对网络权重 $w$ 与架构参数 $\alpha$ 均连续可导。需注意绝不能在同一训练集上同时更新 $w$ 与 $\alpha$，否则优化器会一味放大参数容量最大的重型卷积分支以死记训练样本，引发架构过拟合。DARTS 因而建立训练集优化内层权重 $w$、验证集优化外层架构 $\alpha$ 的双层优化模型

$$\min_{\alpha} \mathcal{L}_{\text{val}}\!\left(w^*(\alpha), \alpha\right), \quad \text{满足 } w^*(\alpha) = \arg\min_{w} \mathcal{L}_{\text{train}}(w, \alpha)$$

为避开每步完全训练收敛 $w^*(\alpha)$ 的高昂成本，算法采用在线交替更新，内层步固定 $\alpha$ 沿训练集梯度更新 $w$，外层步以单步虚拟更新 $w' = w - \xi \nabla_w \mathcal{L}_{\text{train}}(w, \alpha)$ 近似 $w^*(\alpha)$ 并在验证集上对 $\alpha$ 求导

$$\nabla_{\alpha} \mathcal{L}_{\text{val}}\!\left(w', \alpha\right) = \nabla_{\alpha} \mathcal{L}_{\text{val}}(w', \alpha) - \xi \nabla^2_{\alpha, w} \mathcal{L}_{\text{train}}(w, \alpha) \nabla_{w'} \mathcal{L}_{\text{val}}(w', \alpha)$$

取 $\xi = 0$ 时省去二阶混合偏导项，称为一阶近似；取 $\xi > 0$ 并用有限差分计算二阶项则称为二阶近似，能更准确反映 $w$ 随 $\alpha$ 调整的耦合趋势。搜索完毕后，每条边取 $o^{*(i,j)} = \arg\max_{o \in \mathcal{O}} \alpha_o^{(i,j)}$ 即可导出离散子网并从头精调。离散采样、DARTS 连续混合边与单路径共享超网的对比如图所示。

![离散采样独立训练、DARTS 连续混合边与单路径权重共享超网的结构对比。离散采样逐网独立从头训练；DARTS 同时在显存中激活全部分支做双层更新；单路径共享超网复用同一套超网权重，每步仅激活单条或双条分支，使显存开销回落至单网量级。](fig/darts_supernet.svg){width=94%}

下面给出采用纯 Python 标准库编写的混合边 Softmax 松弛前向与离散架构导出教学示意代码（含双层单步交替梯度更新的完整实现与校验见配套仓库本小节目录下的 `code/nas_sim.py` 与 `code/test.py`）。

```python
def softmax_weights(alphas):
    """对单条边上的候选算子架构参数做数值稳定 Softmax 归一化。"""
    m = max(alphas)
    exps = [math.exp(a - m) for a in alphas]
    total = sum(exps)
    return [e / total for e in exps]


def darts_mixed_edge(x_vec, alphas, ops):
    """按连续松弛概率对候选算子输出加权求和，得到混合边输出向量。"""
    probs = softmax_weights(alphas)
    out = [0.0] * len(x_vec)
    for p, op_fn in zip(probs, ops):
        y_vec = op_fn(x_vec)
        for i, val in enumerate(y_vec):
            out[i] += p * val
    return out


def discretize_arch(edge_alphas, op_names):
    """搜索结束后在每条边上取架构权重最大的候选算子导出离散子网。"""
    chosen = []
    for alphas in edge_alphas:
        best_idx = max(range(len(alphas)), key=lambda k: alphas[k])
        chosen.append(op_names[best_idx])
    return chosen
```

原始 DARTS 存在两项突出短板。第一是全分支激活特征图同时驻留导致显存膨胀 $|\mathcal{O}|$ 倍，难以直接在大分辨率目标数据集上运行。第二是跳跃连接坍塌（skip-connection collapse）与离散化鸿沟，在混合超网训练中后期，无参数的恒等跳跃连接算子如同残差高速短路，使反向梯度无衰减直通浅层并迅速压低当前损失，导致 $\alpha_{\text{skip}}$ 持续压倒尚在磨合权重的带参卷积分支，最终 `argmax` 导出几乎全由跳跃连接构成的退化浅网。工程上通常通过监控验证损失海森矩阵最大特征值或跳连数量上限实施早停、在搜索期对跳连施加衰减随机丢弃（Dropout），或改用 Gumbel-Softmax 随温度 $\tau \to 0$ 退火至单路径硬采样（如 GDAS）来消除连续混合与离散子网的偏差。

连续松弛还可借助通道掩码技巧以线性开销扩展至细粒度通道宽度与空间分辨率搜索（如 FBNetV2）。若将 $K$ 种候选输出通道数建成 $K$ 个独立卷积分支，显存会暴涨 $K$ 倍；改用实例化单份最大输出通道卷积核 $W_{\max}$，并为第 $k$ 种通道宽度 $c_k$ 设定前 $c_k$ 位为 $1$、其余为 $0$ 的二值阶梯掩码向量 $m_k$，先按 Gumbel-Softmax 权重合成单条软掩码 $\tilde{m} = \sum_{k=1}^{K} g_k m_k$，再仅执行一次最大通道卷积并与 $\tilde{m}$ 按通道相乘（空间分辨率同理通过插值子采样加权共享），即可以 $O(1)$ 单次卷积开销同步完成算子、通道数与分辨率的端到端梯度搜索。

## 低保真度近似、网络态射与权重共享超网

早期离散搜索的最大瓶颈在于性能评估算力，2017 年强化学习搜索独立完整训练 12800 个子网耗费约 22400 加速卡天，采用微观单元的 NASNet 与 AmoebaNet 仍需 2000 至 3150 加速卡天。为突破这道算力高墙，评估加速技术沿三条路径递进演化。

第一条路径是低保真度近似（low-fidelity approximations）与早停资源调度。由于搜索只需比较候选架构的相对排序，可缩短训练轮数、缩小输入分辨率、缩减代理训练集或按比例缩窄通道，并配合连续减半（Successive Halving）与 Hyperband 动态腰斩早期精度垫底的个体。但保真度压缩必须监控代理得分与完整训练准确率之间的斯皮尔曼等级相关系数（Spearman rank correlation），过度截断训练轮数会导致前期收敛快的浅窄小网系统性压倒后期上限高的深宽大网，引发排序失真。

第二条路径是网络态射（network morphism）与函数等价权重继承（如 Net2Net）。当进化变异将已收敛的父代网络加深一层（插入中心初始化为单位阵的卷积层配合幂等激活函数 ReLU）或拓宽通道（复制既有通道卷积核并将下一层对应输入权重均分）时，严格保持任意输入下的网络输出值恒等不变，使子代直接继承父代权重微调而免于从零冷启动，但该机制天然偏向单向拓宽加深拓扑。

第三条最具变革性的路径是权重共享超网（weight-sharing supernet）与单次训练（One-Shot NAS）范式。Hieu Pham 等人在高效神经架构搜索（ENAS）中将整个搜索空间的全部候选子网嵌入同一张超网图并强制共享同位置算子权重，把搜索耗时一举降至单张 GPU 不足半天[^enas-ref]。然而若在超网训练中同时带偏更新采样控制器或多分支叠加，共享权重间会产生严重共适应耦合（weight co-adaptation），导致超网直接评估的子网排名偏离独立训练真实排名。为此，Zichao Guo 等人提出单路径均匀采样（SPOS）方法，将超网权重训练与架构寻优彻底解耦为两阶段[^spos-ref]。在第一阶段中，超网每步在各层**完全均匀随机**地采样唯一一条候选分支组成单路径子网，仅前向计算并更新该单路径权重，其余兄弟分支休眠不占显存，既让显存回落至单网水平，又确保所有候选块公平独立受训。单路径均匀采样超网单步更新的教学示意代码如下（完整测试见 `code/nas_sim.py` 与 `code/test.py`）。

[^enas-ref]: Hieu Pham 等人在 2018 年国际机器学习会议（ICML）发表《Efficient Neural Architecture Search via Parameter Sharing》（ENAS），首创全空间子网共享超网权重范式，将搜索算力降低逾千倍。

[^spos-ref]: Zichao Guo 等人在 2020 年欧洲计算机视觉会议（ECCV）发表《Single Path One-Shot Neural Architecture Search with Uniform Sampling》，确立了均匀单路径训练超网与冻结权重进化搜索解耦的两阶段范式。

```python
def spos_train_step(supernet_w, x_scalar, y_target, rng, lr=0.1):
    """单路径均匀采样超网训练步，每层仅激活并更新一条随机采样的候选分支。"""
    path = [rng.randrange(len(ops)) for ops in supernet_w]
    acts = [x_scalar]
    for l, op in enumerate(path):
        acts.append(acts[-1] * supernet_w[l][op])
    grad = 2.0 * (acts[-1] - y_target)
    for l in range(len(path) - 1, -1, -1):
        op, w_old = path[l], supernet_w[l][path[l]]
        supernet_w[l][op] = w_old - lr * grad * acts[l]
        grad = grad * w_old
    return path, (acts[-1] - y_target) ** 2
```

超网收敛后进入第二阶段，此时彻底冻结超网权重，评估候选子网无需任何反向传播，仅在验证集上做单路径前向推理配合老化进化即可寻优。实践中需特别执行批归一化统计量重校准（BatchNorm recalibration），因为超网随机切路训练会使共享批归一化层的全局滑动均值与方差失准；评估特定子网前，须先从训练集抽数千张样本在该子网上做无梯度纯前向传播重算各层均值与方差，仅花数秒即可大幅恢复超网排名准确性。

## 渐进式收缩全能网络与免训练架构评估

常规单路径超网中不同核尺寸通常各自持有独立分支权重，直接截取的子网精度仍略低于单独精调，因此针对数十种碎片化硬件档位仍需逐一从头重训导出模型。为实现“超网只训唯一一次、各硬件档位直接截取子网免微调部署”，Han Cai 等人提出了支持分辨率、阶段深度（如 2、3、4 层）、卷积核尺寸（$3 \times 3$、$5 \times 5$、$7 \times 7$）与通道扩展比（3、4、6）四维嵌套共享的一次训练全能网络（Once-for-All，简称 OFA）[^ofa-ref]。面对逾 $10^{19}$ 个大小嵌套子网共用同一份核心权重切片引发的剧烈梯度冲突，OFA 设计了由大向小分阶段解锁的渐进式收缩训练（progressive shrinking），流程如下图所示。

[^ofa-ref]: Han Cai 等人在 2020 年国际学习表征会议（ICLR）发表《Once-for-All, Train One Network and Specialize it for Efficient Deployment》，提出四阶段渐进式收缩与弹性核变换共享，实现一次训练支撑数十种异构设备免重训部署。

![一次训练全能网络（Once-for-All）的四阶段渐进式收缩训练与权重切片共享流程。先训练最大规格母网充当在线蒸馏教师，再按弹性卷积核、弹性阶段深度与重要性重排弹性通道宽度由大向小依次解锁联合微调。](fig/ofa_shrinking.svg){width=94%}

渐进式收缩分四步推进。第一阶段锁定最大深度、最大 $7 \times 7$ 核与最大通道宽度，将完整母网训练收敛，并在后续全部阶段固定作为在线知识蒸馏（见 6.3.2）的软标签教师托底小子网精度。第二阶段解锁弹性卷积核，截取 $7 \times 7$ 核中心的 $5 \times 5$ 块及 $5 \times 5$ 核中心的 $3 \times 3$ 块时，分别右乘跨通道共享的小型可学习线性变换矩阵以适配不同尺度滤波角色。第三阶段解锁弹性深度，浅配置仅执行每阶段排在前面的 $d$ 个残差块并跳过尾部层。第四阶段解锁最敏感的弹性通道宽度，先按各通道权重的 $L_1$ 范数做一次性降序重排，使最重要特征通道排在最前列，窄子网截取前 $c$ 个通道时始终保留主干特征，大幅消除窄网与宽网间的梯度干扰。

若将评估代价继续推向极致，还可采用代理精度预测器（accuracy predictors）与免训练零样本代理指标（training-free zero-cost proxies）。代理精度预测器利用数百个已测“架构编码与准确率”样本训练多层感知机或图神经网络（graph neural network，简称 GNN）回归器，把后续数万次候选打分转化为毫秒级回归推理。免训练零样本代理则完全无需任何训练更新，仅在随机初始化网络上喂入单个小批量图像甚至全一张量做一次前向反向传播即可评估潜力[^zerocost-ref]。其代表指标分为两类，一类如 NASWOT，度量不同输入样本诱发的修正线性单元（ReLU）二值激活模式或输入雅可比矩阵协方差行列式，反映初始化瞬间划分复杂流形的区分度；另一类如突触流指标 SynFlow，在移除批归一化并对全体权重取绝对值 $|\theta|$ 后，送入全一张量 $\mathbf{1}$ 求标量输出和 $\mathcal{R}$，反向求导汇总全体权重的显著性内积

$$\mathcal{S}_{\text{SynFlow}}(a) = \sum_{l=1}^{L} \left\langle |\theta_l|, \frac{\partial \mathcal{R}}{\partial |\theta_l|} \right\rangle$$

全正权重与全一输入消除了符号抵消，该值直接度量从输入直达输出的有效路径连乘容量，一旦某层存在过窄断层便迅速跌落。免训练 SynFlow 打分的教学示意代码如下（完整测试见 `code/nas_sim.py` 与 `code/test.py`）。

[^zerocost-ref]: Mohamed S. Abdelfattah 等人在 2021 年国际学习表征会议（ICLR）发表《Zero-Cost Proxies for Lightweight NAS》，系统评测了 SynFlow 与雅可比协方差等单次前向反向免训练指标在架构初筛中的效果。

```python
def synflow_proxy_score(layer_weights):
    """免训练零样本 SynFlow 代理打分，在全一输入与绝对值权重下汇总突触显著性。"""
    abs_mats = [[[abs(w) for w in row] for row in mat] for mat in layer_weights]
    acts = [[1.0] * len(abs_mats[0][0])]
    for mat in abs_mats:
        nxt = [sum(w * a for w, a in zip(row, acts[-1])) for row in mat]
        acts.append(nxt)
    grad = [1.0] * len(acts[-1])
    score = 0.0
    for idx in range(len(abs_mats) - 1, -1, -1):
        mat = abs_mats[idx]
        prev_act = acts[idx]
        prev_grad = [0.0] * len(prev_act)
        for r, row in enumerate(mat):
            for c, w_abs in enumerate(row):
                score += w_abs * (grad[r] * prev_act[c])
                prev_grad[c] += grad[r] * w_abs
        grad = prev_grad
    return score
```

实践中需认清免训练指标的适用边界，因其未经历真实数据非线性训练，单独使用时往往偏向大参数宽网络，精细高分区间的排序区分度不及训练收敛超网，故最适合充当前置初筛漏斗秒级剔除退化拓扑。此外，由于大容量架构常需更强的数据增强、随机深度与权重衰减配合才能发挥潜力，现代系统（如 FBNetV3 与 AutoHAS）进一步将架构编码与训练超参数配方一并送入预测器开展联合搜索。

## 硬件延迟预测与无代理内存高效搜索

承接 6.3.3 的分析，FLOPs 仅统计与硬件微架构无关的乘加次数，遗漏了三项决定真机端到端延迟的核心物理瓶颈，第一是低算术强度的逐通道卷积受制于片外内存带宽，第二是过窄通道或细碎分组填不满向量寄存器与矩阵单元并行度，第三是多分支并联拼接引发频繁核函数启动与片上缓存溢出。两个 FLOPs 完全相同的子网在同一手机处理器或 GPU 上的真实延迟常相差两倍以上。

硬件感知神经架构搜索（hardware-aware NAS）直接把目标设备实测推理延迟、峰值激活内存与能耗纳入搜索目标。早期 MnasNet 搭建多部真机测速集群（mobile phone farm）对采样出的子网逐一编译上板实测[^mnasnet-ref]，结果虽准，但每次上板测速耗时数秒至数十秒，维护成本高且无法提供解析梯度。为在微秒级精确预测真机延迟并支持梯度反传，工业界广泛采用逐层算子延迟查找表（layer-wise latency lookup table，简称 LUT），其机理与驱动的帕累托寻优如下图所示。

[^mnasnet-ref]: Mingxing Tan 等人在 2019 年 IEEE 计算机视觉与模式识别会议（CVPR）发表《MnasNet, Platform-Aware Neural Architecture Search for Mobile》，首次把智能手机实测推理延迟纳入分阶段层次化强化学习搜索奖励。

![逐层算子延迟查找表（LUT）与精度及真机延迟双目标帕累托最优前沿。左半部展示离线实测每层候选算子耗时并微秒级查表累加；右半部展示剔除被支配点后的非支配帕累托前沿，以及同 FLOPs 多分支碎片网因访存受限而偏离前沿的现象。](fig/hw_pareto_lut.svg){width=94%}

在无跨层并联分支的链式层次化空间中，推理引擎按层序串行执行，候选架构 $a = (o_1, \dots, o_L)$ 的端到端延迟可高精度近似为固定首尾干路耗时 $T_{\text{stem}}$ 与各层实测算子耗时之和

$$\widehat{\operatorname{Lat}}(a) = T_{\text{stem}} + \sum_{l=1}^{L} \operatorname{LUT}\!\left(l, o_l\right)$$

对于 20 层、每层 9 种候选块的空间，整网组合高达 $9^{20} \approx 1.2 \times 10^{19}$ 种，但局部“层位置与算子”二元组仅 $20 \times 9 = 180$ 项。只需搜索前在目标芯片上离线实测这 180 项单算子耗时与激活内存（数分钟即完），后续每次查表相加仅需几微秒。在基于连续松弛或 Gumbel-Softmax 的可微硬件感知搜索（如 FBNet 与 ProxylessNAS）中，设第 $l$ 层采样算子 $o$ 的软概率为 $p_{l,o}(\alpha)$，整网期望延迟即为关于架构参数处处平滑可导的线性函数

$$\mathbb{E}\!\left[\operatorname{Lat}(\alpha)\right] = T_{\text{stem}} + \sum_{l=1}^{L} \sum_{o \in \mathcal{O}} p_{l,o}(\alpha) \cdot \operatorname{LUT}(l, o)$$

将 $\lambda \mathbb{E}[\operatorname{Lat}(\alpha)]$ 作为正则项加入验证损失，反向梯度便能自动压低目标芯片上缓慢算子的概率。逐层查找表预测离散延迟、峰值内存及连续期望延迟的教学示意代码如下（相同 FLOPs 不同访存算子延迟差异验证见 `code/nas_sim.py` 与 `code/test.py`）。

```python
def predict_lut_latency(arch, latency_lut):
    """查逐层算子硬件查找表，累加预测端到端延迟、总计算量并统计峰值激活内存。"""
    total_ms = 0.0
    total_flops = 0.0
    peak_kb = 0.0
    for layer_idx, op_name in enumerate(arch):
        entry = latency_lut[(layer_idx, op_name)]
        total_ms += entry["latency_ms"]
        total_flops += entry["flops_m"]
        if entry["peak_kb"] > peak_kb:
            peak_kb = entry["peak_kb"]
    return {"latency_ms": round(total_ms, 3), "flops_m": round(total_flops, 2), "peak_kb": peak_kb}


def expected_lut_latency(layer_probs, op_names, latency_lut):
    """计算连续松弛架构分布下的可微期望硬件延迟，供硬件感知梯度搜索使用。"""
    exp_ms = 0.0
    for layer_idx, probs in enumerate(layer_probs):
        for p, op_name in zip(probs, op_names):
            exp_ms += p * latency_lut[(layer_idx, op_name)]["latency_ms"]
    return exp_ms
```

当底层推理编译器（见第 7.3 节）实施跨层算子融合与片上跨层缓存流水，或逐层通道数连续可变时，孤立单层相加会产生融合误差；此时可按编译融合边界切分实际执行的融合算子核并训练核级机器学习延迟预测器（如 nn-Meter），在毫秒内把跨层融合延迟预测相对误差控制在 $2\%$ 至 $5\%$。

此外，为消除在小图 CIFAR-10 上搜代理单元再迁移大图 ImageNet 造成的感受野与硬件访存失配，Han Cai 等人提出无代理架构搜索（ProxylessNAS）[^proxyless-ref]。它引入独热路径二值化门控（path binarization），在内层更新权重 $w$ 时每层仅按概率 $p_o$ 采样**单条**分支载入显存更新，在外层更新架构参数 $\alpha$ 时每层仅按多项式分布抽**两条**候选分支载入显存对比求导，将超网激活显存从 $O(|\mathcal{O}|)$ 压回与普通单网相当的 $O(1)$ 水平，从而支持直接在完整大规模数据集上结合可微期望延迟正则开展端到端搜索。

[^proxyless-ref]: Han Cai、Ligeng Zhu 与 Song Han 在 2019 年国际学习表征会议（ICLR）发表《ProxylessNAS, Direct Neural Architecture Search on Target Task and Hardware》，通过路径二值化双分支采样门控在单网级显存内实现了大规模目标任务与目标硬件上的直接无代理搜索。

## 多目标帕累托最优前沿与跨硬件平台模型适配

面向从低功耗端侧到云端加速卡的多档位交付需求，硬件感知搜索需要在最大化准确率 $\operatorname{Acc}(a)$ 与最小化延迟 $\operatorname{Lat}(a)$（及峰值内存 $\operatorname{Mem}(a)$）构成的多目标空间寻优。称候选架构 $b$ 帕累托支配（Pareto dominates）候选架构 $a$，当且仅当 $b$ 在所有目标上均不劣于 $a$ 且至少在一项上严格更优，双目标下即满足

$$\left(\operatorname{Acc}(b) \ge \operatorname{Acc}(a) \;\land\; \operatorname{Lat}(b) \le \operatorname{Lat}(a)\right) \;\land\; \left(\operatorname{Acc}(b) > \operatorname{Acc}(a) \;\lor\; \operatorname{Lat}(b) < \operatorname{Lat}(a)\right)$$

可行空间内全体**不被任何其他候选点支配**的架构集合构成帕累托最优前沿（见上图右半部青色折线），前沿上任一点若要进一步提准都必须付出增加延迟的代价，落入右下方的被支配架构则应直接淘汰。提取非支配帕累托前沿的教学示意代码如下（结合延迟硬约束老化进化的完整实现见 `code/nas_sim.py` 与 `code/test.py`）。

```python
def pareto_frontier(candidates):
    """在最大化准确率、最小化实测延迟的双目标空间提取非支配帕累托最优前沿。"""
    ordered = sorted(candidates, key=lambda c: (c["latency_ms"], -c["acc"]))
    frontier = []
    best_acc = -1.0
    for cand in ordered:
        if cand["acc"] > best_acc:
            if frontier and frontier[-1]["latency_ms"] == cand["latency_ms"]:
                frontier[-1] = cand
            else:
                frontier.append(cand)
            best_acc = cand["acc"]
    return frontier
```

为把搜索引导至特定目标延迟预算 $T_{\text{target}}$ 附近的前沿点，MnasNet 采用乘积幂次标量奖励 $R(a) = \operatorname{Acc}(a) \times [\operatorname{Lat}(a) / T_{\text{target}}]^{w}$，硬约束模式下满足预算取 $w = 0$、超标取 $w = -1$，平滑帕累托折中模式下全程取小负指数（如 $w = -0.07$）。而在串联“OFA 预训练超网、新设备逐层延迟查找表与老化进化搜索”的敏捷流水线中，适配一款全新芯片完全无需触碰训练数据重训超网，仅花数分钟采集新芯片查找表并按多档延迟上限运行进化搜索即可一次性导出整条专属帕累托前沿。

横向对比同一搜索空间在不同硬件平台上演化出的前沿拓扑，可以清晰提炼出微架构驱动的三类异构适配规律。第一，面对高并行度服务器 GPU 与张量加速器，由于其矩阵乘峰值算力极高而核启动与显存带宽敏感，最优架构普遍“偏浅而偏宽”，减少串行层数、加宽通道以喂饱张量核心，并在浅中期主动选用算术强度更高的融合常规卷积（Fused-MBConv，直接启发了 6.3.3 的 EfficientNetV2 与 MobileNetV4）。第二，面对算力受限但顺序缓存友好的移动 CPU 与嵌入式 DSP，最优架构“偏深而偏瘦”，广泛采用深度可分离卷积，浅层高分辨率阶段全用轻快 $3 \times 3$ 小核，待深层空间尺寸缩小后再集中布置 $5 \times 5$ 或 $7 \times 7$ 大核捕获全局感受野。第三，面对片上可读可写静态随机存取存储器（static random-access memory，简称 SRAM）仅数百千字节、只读闪存（Flash）仅一两兆字节的物联网微控制器（MCU），任一层输入输出激活字节数越过 SRAM 上限都会导致程序根本无法装入运行；硬件感知搜索通过施加逐层峰值激活内存与权重体积双重硬约束，自动压低浅层高分辨率块的通道扩展比并调整下采样节奏以削平早期激活内存尖峰，把宝贵内存让渡给中深层语义提取。这种紧扣千字节级片上存储边界的软硬件协同搜索，正是下一小节 6.3.5 微型机器学习与端侧学习（TinyML 与 MCUNet）的核心起点。

## 本节核心问题参考解答

对应开篇学习目标中的四组核心问题，下面给出简明参考解答，供学完本小节后对照自检。

关于三要素框架、搜索空间与经典搜索策略，神经架构搜索由划定合法拓扑的搜索空间、生成候选的搜索策略与度量优劣的性能评估策略组成闭环。链式宏观空间贴合硬件串行流水但深层组合激增，重复单元微观空间自由度低、易跨集迁移但多分支碎片算子访存偏慢，分阶段层次化空间兼顾阶段内规整流水与跨阶段异构分工。强化学习用自回归控制器采样架构序列并以验证精度减移动基线做策略梯度更新；老化进化每次强制淘汰种群队列中最老个体，防止偶然拿虚高随机噪声分数的平庸个体长期垄断父代；DARTS 以 Softmax 概率连续混合候选算子，在训练集更权重 $w$、验证集更架构 $\alpha$ 的双层优化中交替求导，后期因无参跳跃连接梯度直通无阻易发生跳跃连接坍塌，需用早停、跳连丢弃或 Gumbel-Softmax 单路径退火抑制。

关于权重共享超网评估加速与免训练代理，权重共享超网让全部子网复用同一母图参数，将数千卡天开销浓缩为单次超网训练。单路径均匀采样（SPOS）在超网训练期每步仅均匀随机激活单条路径更新，以单网级显存消除多分支权重共适应偏差，冻结权重后配合数秒训练集纯前向的批归一化统计量重校准即可零训练进化寻优。一次训练全能网络（OFA）通过从最大母网出发依次解锁弹性卷积核（配线性变换阵）、弹性深度与 $L_1$ 重要性重排弹性通道宽度的四阶段渐进式收缩蒸馏训练，消除大小嵌套子网的梯度冲突。免训练零样本代理（如 SynFlow 与雅可比协方差）仅凭单次前向反向度量激活区分度或有效梯度通路容量，适合作为毫秒级前置初筛漏斗。

关于硬件延迟查找表、无代理搜索与帕累托前沿，因低 FLOPs 算子常受制于片外访存带宽、并行度不足与多分支核启动开销，硬件感知搜索必须直接约束目标设备实测延迟。链式空间下预先离线实测每层十余种算子耗时建立查找表（仅几百次单算子测速），即可按 $\widehat{\operatorname{Lat}}(a) = T_{\text{stem}} + \sum_l \operatorname{LUT}(l, o_l)$ 微秒级累加预测整网延迟，并给出线性可微期望延迟 $\sum_l \sum_o p_{l,o} \operatorname{LUT}(l, o)$（跨层融合编译场景则改用核级机器学习延迟预测器）。ProxylessNAS 借助路径二值化门控每次仅载入单路训权重、双路更架构，以 $O(1)$ 显存直接在目标大图与深网上开展无代理搜索。双目标空间中全体不被其他点同时在更高精度与更低延迟上压制的非支配解构成帕累托最优前沿。

关于跨硬件平台的架构适配规律，硬件感知搜索面对高算力宽并行服务器 GPU 时演化出偏浅偏宽且浅中期多用融合常规卷积（Fused-MBConv）的拓扑以喂饱张量核心；面对移动 CPU 与 DSP 时演化出偏深偏瘦的深度可分离拓扑并在深层低分辨率阶段集中布置大核；面对片上 SRAM 仅数百千字节的微控制器时则施加逐层峰值激活内存与闪存体积硬约束，压低浅层高分辨率扩展比以削平早期激活内存洪峰。

## 参考来源

- 麻省理工学院公开课 MIT 6.5940《TinyML and Efficient Deep Learning Computing》（韩松主讲，Neural Architecture Search 讲义），神经架构搜索三要素、权重共享超网、Once-for-All 渐进式收缩与跨硬件架构适配体系
- Thomas Elsken、Jan Hendrik Metzen 与 Frank Hutter，Neural Architecture Search, A Survey，《Journal of Machine Learning Research》（JMLR 第 20 卷，2019 年），搜索空间、搜索策略与性能评估加速策略的形式化综述
- Barret Zoph、Vijay Vasudevan、Jonathon Shlens 与 Quoc V. Le，Learning Transferable Architectures for Scalable Image Recognition，《Proceedings of the IEEE Conference on Computer Vision and Pattern Recognition》（CVPR，2018 年），强化学习控制器采样与 NASNet 微观单元搜索空间
- Esteban Real、Alok Aggarwal、Yanping Huang 与 Quoc V. Le，Regularized Evolution for Image Classifier Architecture Search，《Proceedings of the AAAI Conference on Artificial Intelligence》（AAAI，2019 年），淘汰最老个体的老化进化架构搜索（AmoebaNet）
- Hanxiao Liu、Karen Simonyan 与 Yiming Yang，DARTS, Differentiable Architecture Search，《International Conference on Learning Representations》（ICLR，2019 年），混合边 Softmax 连续松弛与双层梯度优化
- Zichao Guo 等，Single Path One-Shot Neural Architecture Search with Uniform Sampling，《European Conference on Computer Vision》（ECCV，2020 年），单路径均匀采样超网训练与两阶段解耦搜索
- Mingxing Tan 等，MnasNet, Platform-Aware Neural Architecture Search for Mobile，《Proceedings of the IEEE Conference on Computer Vision and Pattern Recognition》（CVPR，2019 年），分阶段层次化搜索空间与真机延迟乘积幂次奖励
- Han Cai、Ligeng Zhu 与 Song Han，ProxylessNAS, Direct Neural Architecture Search on Target Task and Hardware（ICLR，2019 年），以及 Han Cai 等，Once-for-All, Train One Network and Specialize it for Efficient Deployment（ICLR，2020 年），路径二值化门控无代理搜索、逐层延迟查找表可微正则与四阶段渐进式收缩训练
