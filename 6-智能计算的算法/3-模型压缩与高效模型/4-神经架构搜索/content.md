# 神经架构搜索

手工设计轻量化神经网络面临严峻的跨硬件失配困境。以 6.3.3 剖析的倒残差与分组卷积网络族为例，算法工程师往往需要耗费数月试错周期才能调准通道扩展比、分组数、卷积核尺寸与注意力插入位置，但更低的浮点运算次数（floating-point operations，简称 FLOPs）绝不自动等价于更低的真机推理延迟。一套针对移动中央处理器（central processing unit，简称 CPU）顺序缓存手工打磨出的层宽配比，一旦迁移至宽并行服务器图形处理器（graphics processing unit，简称 GPU）、嵌入式数字信号处理器（digital signal processor，简称 DSP），或者片上静态随机存取存储器（static random-access memory，简称 SRAM）仅数百千字节的微控制器（microcontroller unit，简称 MCU），便会因并行槽位填充不足或激活张量溢出而偏离高效工作区。若将拓扑设计直接交给朴素的自动组合搜索，系统又会立刻撞上指数级搜索空间的评估算力高墙。一个 20 层、每层提供 9 种候选算子与核宽组合的骨干便拥有 $9^{20} \approx 1.22 \times 10^{19}$ 种候选拓扑；早期采用强化学习或进化种群独立从头训练上万个候选子网的方案，单次搜索动辄消耗 2000 至 22400 加速卡日算力。围绕如何同时突破异构芯片失配与上千卡日评估代价的双重瓶颈，神经架构搜索（neural architecture search，简称 NAS，即利用优化算法在合法算子连接空间内自动寻优神经网络拓扑结构的系统方法）逐步发展出权重共享超网、可微架构连续松弛与一次训练多处裁剪的硬件感知技术体系。

## 神经架构搜索的三要素闭环与搜索空间演进

在形式化建模中，决定算子种类、卷积核尺寸、层深度与通道宽度的结构决策变量称为架构参数（记作离散编码 $a$ 或连续实数向量 $\alpha$），算子内部通过反向传播拟合特征变换的参数称为网络权重（记作 $w$）。给定合法拓扑集合 $\mathcal{A}$、训练集 $\mathcal{D}_{\text{train}}$、独立验证集 $\mathcal{D}_{\text{val}}$ 与目标芯片资源上限 $B_{\text{hw}}$，神经架构搜索求解如下带约束双层优化问题

$$a^* = \arg\max_{a \in \mathcal{A}} \operatorname{Perf}\!\left(w^*(a), a; \mathcal{D}_{\text{val}}\right), \quad \text{满足 } w^*(a) = \arg\min_{w} \mathcal{L}\!\left(w, a; \mathcal{D}_{\text{train}}\right) \;\text{且}\; \operatorname{Cost}(a) \le B_{\text{hw}}$$

内层子问题在固定拓扑 $a$ 下最小化训练损失 $\mathcal{L}$ 求取最优权重 $w^*(a)$，外层主问题在满足延迟、内存或能耗约束 $\operatorname{Cost}(a) \le B_{\text{hw}}$ 的前提下最大化验证集泛化指标 $\operatorname{Perf}$。任何神经架构搜索系统均可正交拆解为三个协同模块，分别是界定合法拓扑边界的搜索空间（search space）、平衡未知区域探索与高分邻域利用以生成候选架构的搜索策略（search strategy），以及以可控算力快速测定候选拓扑精度与硬件开销的性能评估策略（performance estimation strategy）[^634-elsken-2019]。三要素构成的反馈闭环如下图所示。

[^634-elsken-2019]: Thomas Elsken、Jan Hendrik Metzen 与 Frank Hutter 于 2019 年在《Journal of Machine Learning Research》发表综述《Neural Architecture Search, A Survey》，确立了搜索空间、搜索策略与性能评估策略的三要素经典框架。

![神经架构搜索由搜索空间界定合法拓扑域，搜索策略生成候选架构交由性能与硬件评估模块打分，并依据回传精度与实测开销闭环更新。](fig/nas_triad.svg){width=90%}

搜索空间的先验构造直接决定寻优难度与产出模型的硬件亲和度，其主流形态经历了三代演进。第一代是链式宏观搜索空间（chain-structured macro search space，即整张网络由 $L$ 层算子顺序串联或仅附带简单跨层跳跃连接组成的全局逐层搜索域）。算法逐层独立决定算子类别、核尺寸、通道宽度与步长。链式结构紧贴硬件串行流水线，无多路拼接访存停顿，但自由度随深度指数膨胀（20 层每层 18 种配置即达 $18^{20} \approx 1.27 \times 10^{25}$），早期无跨网参数共享时极难直接全局寻优。

第二代是基于重复单元的微观搜索空间（cell-based micro search space，即固定外部宏观骨架、仅搜索局部微单元内部连接图的模块化搜索域）。Barret Zoph 等人在 NASNet 中提出只搜索两类局部有向无环图（directed acyclic graph，简称 DAG，即节点按拓扑序单向无环传递的计算图），一类是保持空间高宽与通道数不变的常规单元（normal cell），另一类是以步长 2 将高宽减半且通道翻倍的降采样单元（reduction cell）[^634-zoph-2018]。微单元仅含 4 至 5 个中间节点，搜出后重复堆叠即可组成完整网络。微观空间将自由度压缩至 $10^9$ 到 $10^{13}$，支持在 CIFAR-10 小数据集上搜索后加深加宽迁移至 ImageNet；但算法为在同参数量下冲刺高分，极易在单元内拼出五六路并联细碎算子与频繁通道拼接，迫使多路激活张量滞留缓存并产生密集核函数启动开销，导致低 FLOPs 模型的真机延迟反而偏高。

[^634-zoph-2018]: Barret Zoph 等人在 2018 年 IEEE 计算机视觉与模式识别会议（CVPR）发表《Learning Transferable Architectures for Scalable Image Recognition》，提出由常规单元与降采样单元堆叠而成的 NASNet 微观搜索空间。

第三代是分阶段层次化搜索空间（factorized hierarchical search space，即按特征图分辨率将骨干划分为若干宏观阶段、允许不同阶段独立选用异构基础块的混合搜索域），已被 MnasNet、MobileNetV3 与 FBNet 广泛采纳。它顺应分辨率逐级减半规律划分 5 至 7 个阶段，约束同一阶段内重复堆叠同构规整块以消除碎片分叉，同时允许跨阶段自由选择算子家族（如浅层用高算术强度融合卷积 Fused-MBConv、深层用深度可分离倒残差 MBConv）、卷积核尺寸（$3 \times 3$、$5 \times 5$、$7 \times 7$）、阶段层数、通道扩展比以及挤压激励（Squeeze-and-Excitation，简称 SE，即通过全局池化与轻量全连接层动态调整通道权重的注意力模块）开关，将空间规模稳健控制在 $10^{13}$ 至 $10^{19}$ 之间，三代空间的拓扑对比如图所示。

![链式宏观空间贴合硬件串行流水，重复单元微观空间通过局部多分支有向无环图压缩自由度，分阶段层次化空间兼顾阶段内规整执行与跨阶段异构分工。](fig/search_spaces.svg){width=90%}

## 黑盒离散搜索与可微架构连续松弛

面对不可对离散结构编码 $a$ 直接求导的验证精度目标，黑盒离散搜索形成了随机与贝叶斯代理、强化学习策略梯度以及老化进化三类经典方法。均匀随机搜索是检验层次化空间内新算法有效性的强基线；贝叶斯优化（Bayesian optimization，即用概率代理模型拟合目标后验均值与不确定度以引导序贯采样的方法）利用高斯过程或树形结构 Parzen 估计器最大化期望改进采集函数，在数百次评估的低预算区间样本效率优异，但精确高斯过程协方差求逆具有 $O(N^3)$ 立方级复杂度，上万次评估时需改用神经网络回归代理。

强化学习架构搜索将拓扑生成建模为长度为 $T$ 的序列决策过程[^634-zoph-2017]。系统以参数为 $\theta_c$ 的自回归循环神经网络（recurrent neural network，简称 RNN，即依靠隐状态记忆前序步骤并依次输出后续动作分布的序列网络）作为控制器，按 $\pi_{\theta_c}(a_{1:T}) = \prod_{t=1}^{T} \pi_{\theta_c}(a_t \mid a_{1:t-1})$ 采样候选子网，训练后以验证精度作为奖励 $R(a)$，按策略梯度更新控制器

$$\nabla_{\theta_c} J(\theta_c) \approx \frac{1}{K} \sum_{k=1}^{K} \sum_{t=1}^{T} \nabla_{\theta_c} \log \pi_{\theta_c}\!\left(a_t^{(k)} \mid a_{1:t-1}^{(k)}\right) \cdot \left(R\!\left(a^{(k)}\right) - b\right)$$

式中 $K$ 为单批并行采样子网数，$b$ 为历史奖励指数移动平均基线，减去 $b$ 可在保持梯度无偏的同时显著削减采样方差，工程中亦常采用近端策略优化（proximal policy optimization，简称 PPO，即裁剪新旧策略概率比以限制单步更新幅度的策略梯度算法）保障平稳收敛。

[^634-zoph-2017]: Barret Zoph 与 Quoc V. Le 在 2017 年国际学习表征会议（ICLR）发表《Neural Architecture Search with Reinforcement Learning》，开创了使用循环神经网络控制器配合策略梯度自动搜索网络拓扑的研究路线。

进化架构搜索中的代表方法是 AmoebaNet 采用的老化进化算法（aging evolution，即按个体入队年龄先进先出淘汰最老个体的正则化进化方法）[^634-real-2019]。算法维护容量为 $P$ 的队列，每步随机抽取规模为 $S$ 的锦标赛子集，选其中适应度最高者作为父代单点变异一处算子生成子代并推入队尾，同时强制淘汰队首最早入队的最老个体，如下图所示。短周期子网训练伴随显著的随机初始化与采样噪声，传统遗传算法永久保留历史最高分精英，会让偶然抽中幸运种子获虚高分数的平庸拓扑长期霸占父代席位；按年龄到期退役迫使优良拓扑基因必须依靠后代反复独立考出高分才能延续，大幅提升了抗噪收敛速度。带硬件延迟硬约束与超时线性罚分的老化进化实现如下。

[^634-real-2019]: Esteban Real 等人在 2019 年美国人工智能协会年会（AAAI）发表《Regularized Evolution for Image Classifier Architecture Search》，提出按入队时间淘汰最老个体的老化进化算法并搜出 AmoebaNet。

![老化进化算法维护固定容量的先进先出种群队列，每步从随机锦标赛子集中选取最优父代单点变异入队尾，并按入队时间淘汰队首最老个体以抑制训练随机噪声。](fig/aging_evolution.svg){width=90%}

```python
def aging_evolution_hw_search(op_names, num_layers, eval_fn, latency_limit_ms,
                              pop_size=12, sample_size=4, steps=40, seed=42):
    """带硬件延迟硬约束的老化进化架构搜索，每步变异锦标赛最优父代并淘汰最老个体。"""
    rng = random.Random(seed)
    population = []
    best_valid = None

    def score_arch(arch):
        nonlocal best_valid
        metrics = eval_fn(arch)
        valid = metrics["latency_ms"] <= latency_limit_ms
        # 超出硬件延迟上限时施加线性罚分，引导早期种群向合法延迟区间收敛
        over_ms = max(0.0, metrics["latency_ms"] - latency_limit_ms)
        fitness = metrics["acc"] - 5.0 * over_ms
        record = {"arch": list(arch), "acc": metrics["acc"],
                  "latency_ms": metrics["latency_ms"], "fitness": fitness}
        if valid and (best_valid is None or record["acc"] > best_valid["acc"]):
            best_valid = record
        return record

    while len(population) < pop_size:
        init_arch = [rng.choice(op_names) for _ in range(num_layers)]
        population.append(score_arch(init_arch))

    for _ in range(steps):
        tour = rng.sample(population, sample_size)
        parent = max(tour, key=lambda item: item["fitness"])
        child_arch = list(parent["arch"])
        mut_layer = rng.randrange(num_layers)
        choices = [op for op in op_names if op != child_arch[mut_layer]]
        child_arch[mut_layer] = rng.choice(choices)
        population.append(score_arch(child_arch))
        population.pop(0)  # 淘汰最早进入队列的老个体，保持种群持续探索活力
    return best_valid
```

为直接利用网络内部梯度方向加速寻优，Hanxiao Liu 等人提出可微架构搜索（differentiable architecture search，简称 DARTS，即用归一化指数权重将离散算子选择松弛为连续混合层并通过双层梯度下降寻优的方法）[^634-liu-2019]。设节点 $x^{(i)}$ 指向 $x^{(j)}$ 的边上有候选算子集 $\mathcal{O}$，DARTS 为每个算子 $o \in \mathcal{O}$ 分配实数架构参数 $\alpha_o^{(i,j)}$，按归一化指数函数（Softmax）概率加权叠加全部并行分支输出

$$\bar{o}^{(i,j)}\!\left(x^{(i)}\right) = \sum_{o \in \mathcal{O}} p_o^{(i,j)} \cdot o\!\left(x^{(i)}\right), \quad \text{其中 } p_o^{(i,j)} = \frac{\exp\!\left(\alpha_o^{(i,j)}\right)}{\sum_{o' \in \mathcal{O}} \exp\!\left(\alpha_{o'}^{(i,j)}\right)}$$

包含全部候选分支的混合超网（supernet，即将搜索空间全体候选子网囊括在内并共享底层权重的母图）借此对 $w$ 与 $\alpha$ 处处可导。若在同一训练集上同步更新 $w$ 与 $\alpha$，优化器会一味放大参数容量最大的重型卷积分支以死记训练样本而导致架构过拟合，因此必须拆分为训练集优化内层 $w$、验证集优化外层 $\alpha$ 的双层优化。为省去内层每步彻底收敛的代价，算法以内层单步虚拟更新 $w' = w - \xi \nabla_w \mathcal{L}_{\text{train}}(w, \alpha)$ 近似 $w^*(\alpha)$ 并对 $\alpha$ 求全导数

$$\nabla_{\alpha} \mathcal{L}_{\text{val}}\!\left(w', \alpha\right) = \nabla_{\alpha} \mathcal{L}_{\text{val}}(w', \alpha) - \xi \nabla^2_{\alpha, w} \mathcal{L}_{\text{train}}(w, \alpha) \nabla_{w'} \mathcal{L}_{\text{val}}(w', \alpha)$$

取 $\xi = 0$ 省去二阶混合偏导项称为一阶近似；取 $\xi > 0$ 用有限差分估算海森向量积称为二阶近似。搜索结束后逐边取 $o^{*(i,j)} = \arg\max_{o \in \mathcal{O}} \alpha_o^{(i,j)}$ 导出离散子网。混合边加权前向与离散导出的核心代码如下。

[^634-liu-2019]: Hanxiao Liu、Karen Simonyan 与 Yiming Yang 在 2019 年国际学习表征会议（ICLR）发表《DARTS, Differentiable Architecture Search》，以混合边连续松弛与双层梯度优化将搜索时间缩至单卡数天。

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

原始 DARTS 存在两项短板。第一是全分支激活张量同时驻留显存导致显存开销线性膨胀 $|\mathcal{O}|$ 倍；第二是跳跃连接坍塌（skip-connection collapse，即搜索中后期架构权重向无参恒等跳跃连接过度集聚而导出退化浅网的现象），源于无参恒等跳连提供零阻力梯度直通捷径，使 $\alpha_{\text{skip}}$ 在中期压倒尚在磨合权重的带参卷积分支。工程上常通过监控验证损失海森矩阵最大特征值早停、向跳连施加衰减随机丢弃（Dropout），或用 Gumbel-Softmax 随温度 $\tau \to 0$ 退火至单路硬采样（如 GDAS）来消除离散化鸿沟。此外，面对细粒度输出通道宽度搜索（如 FBNetV2），只需实例化单份最大宽度共享卷积核 $W_{\max}$，将 $K$ 种候选宽度的二值前缀掩码按 Gumbel-Softmax 权重合成为软掩码 $\tilde{m} = \sum_{k=1}^K g_k m_k$ 并与单次最大卷积输出按通道相乘，即可以 $O(1)$ 单卷积代价实现核宽与通道数联合可微寻优。

## 权重共享超网与单路径均匀采样

将架构搜索算力从数千卡日降至单卡数小时的核心突破来自性能评估加速。早期加速主要依托两条途径，一是低保真度近似（缩短训练轮数、缩小输入分辨率或缩窄通道）配合连续减半与 Hyperband 早停淘汰垫底个体，但必须监控代理分数与完整训练精度的斯皮尔曼等级相关系数（Spearman rank correlation，即度量两组变量名次单调一致性的非参数指标），过度截断轮数会令前期下降快的浅窄网错误压倒后期上限高的深宽网；二是网络态射（network morphism，即在插入恒等卷积加深或均分权重拓宽前后严格保持任意输入下函数输出恒等不变的参数继承变换，如 Net2Net），免去变异子代从零冷启动，但天然偏向单向放大拓扑。

更具颠覆性的第三条途径是权重共享超网与单次训练（One-Shot NAS）范式。Hieu Pham 等人在高效神经架构搜索（Efficient Neural Architecture Search，简称 ENAS）中令全空间子网共享同一母图算子权重，把搜索耗时压缩至单张 GPU 半天以内[^634-pham-2018]。连续混合超网与单路径权重共享超网的前向及显存开销对比如图所示。

[^634-pham-2018]: Hieu Pham 等人在 2018 年国际机器学习会议（ICML）发表《Efficient Neural Architecture Search via Parameter Sharing》（ENAS），首创全空间子网共享超网权重范式，将搜索算力降低逾千倍。

![连续松弛混合超网在显存中同时驻留并加权叠加全部候选分支，单路径权重共享超网每步仅采样激活单条候选分支而将其余共享分支休眠以维持单网级显存开销。](fig/darts_supernet.svg){width=90%}

若在超网训练期同步更新有偏控制器或多分支叠加反传，共享参数间会产生严重权重共适应耦合，扭曲子网真实排名。为此，Zichao Guo 等人提出单路径均匀采样超网（Single-Path One-Shot，简称 SPOS，即将均匀单路采样超网预训练与冻结权重后的进化搜索解耦为两阶段的方法）[^634-guo-2020]。第一阶段每步在各层严格均匀随机采样唯一一条分支组成单路子网前向并更新参数，其余兄弟分支休眠不占显存，以 $O(1)$ 单网显存确保所有候选块公平独立受训，单步更新代码如下。

[^634-guo-2020]: Zichao Guo 等人在 2020 年欧洲计算机视觉会议（ECCV）发表《Single Path One-Shot Neural Architecture Search with Uniform Sampling》，确立了均匀单路径训练超网与冻结权重进化搜索解耦的两阶段范式。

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

第二阶段彻底冻结超网权重，依靠纯前向验证集推理驱动进化寻优。由于随机切路训练会使共享批归一化层的全局滑动均值与方差偏离任何固定子网的真实激活分布，评估特定子网前必须先抽取数千张训练样本在该固定子网上做数秒无梯度纯前向传播，执行批归一化统计量重校准（BatchNorm recalibration）覆盖各层均值与方差，方可恢复高精度的超网排名相关性。

## 一次训练多处裁剪与免训练代理评估

常规单路径超网中不同核宽分支各自独立存权，截取的子网仍需针对数十种目标设备逐一从头重训才能恢复饱和精度。为实现“超网只训唯一一次、各芯片档位直接截取子网免微调部署”，Han Cai 等人提出一次训练全能网络（Once-for-All，简称 OFA，即在分辨率、阶段深度、卷积核尺寸与通道扩展比四维嵌套共享同一核心权重切片的全能超网）[^634-cai-2020]。面对逾 $10^{19}$ 个大小嵌套子网共用权重切片引发的剧烈梯度拉扯，OFA 设计了由大向小分步解锁的四阶段渐进式收缩训练（progressive shrinking），如下图所示。

[^634-cai-2020]: Han Cai 等人在 2020 年国际学习表征会议（ICLR）发表《Once-for-All, Train One Network and Specialize it for Efficient Deployment》，提出四阶段渐进式收缩与弹性核线性变换共享，实现单次训练支撑数十种异构设备免重训部署。

![一次训练全能网络先训练最大规格母网充当在线蒸馏教师，再由大向小依次解锁中心切片弹性卷积核、前缀弹性深度与按范数降序重排的弹性通道宽度。](fig/ofa_shrinking.svg){width=90%}

第一阶段锁定最大深度 $D = 4$、最大 $7 \times 7$ 核与最大扩展比 $6$ 训好完整母网，并在后续全程固定提供软标签在线知识蒸馏（见 6.3.2）托底小子网精度。第二阶段解锁弹性卷积核，从 $7 \times 7$ 中心切出 $5 \times 5$ 子块及从 $5 \times 5$ 中心切出 $3 \times 3$ 子块时，分别乘上同阶段跨通道共享的小型可学习线性变换矩阵以消除多尺度滤波角色冲突。第三阶段解锁弹性深度，采样深度 $d \in \{2, 3, 4\}$ 时仅执行阶段前 $d$ 个残差块并跳过尾部块。第四阶段解锁最敏感的弹性通道宽度，先按扩展通道权重的 $L_1$ 范数做一次性降序重排把最重要主干特征排到最前列，使窄子网截取前 $c$ 个通道时免遭梯度破坏。

若将评估代价继续推向毫秒级极限，可引入代理精度预测器与免训练零样本代理指标（training-free zero-cost proxies）。前者用数百个已测架构样本训练多层感知机（multilayer perceptron，简称 MLP）或图神经网络（graph neural network，简称 GNN，即沿图连接边聚合邻域特征提取整图表征的网络）直接回归预测精度；后者无需任何权重训练，仅在随机初始化网络上执行单次前向反向传播即可评估潜力[^634-abdelfattah-2021]。典型零样本指标包括统计不同样本诱发的修正线性单元（rectified linear unit，简称 ReLU）二值激活协方差行列式的 NASWOT，以及免数据的突触流指标（Synaptic Flow，简称 SynFlow）。SynFlow 移除批归一化并对全体权重取绝对值 $|\theta|$ 后送入全一张量 $\mathbf{1}$ 求标量输出总和 $\mathcal{R}$，反向求导汇总突触显著性内积

$$\mathcal{S}_{\text{SynFlow}}(a) = \sum_{l=1}^{L} \left\langle |\theta_l|, \frac{\partial \mathcal{R}}{\partial |\theta_l|} \right\rangle$$

全正权重与全一输入消除了正负抵消，直接度量输入到输出的有效路径连乘容量，一旦某层存在断层便迅速跌落，计算代码如下。因零样本指标未经历真实数据非线性训练且偏向宽大网络，工程上最适合充当前置秒级粗筛漏斗；现代系统（如 FBNetV3）还进一步将架构编码与数据增强、正则化等训练超参数配方送入预测器联合搜索。

[^634-abdelfattah-2021]: Mohamed S. Abdelfattah 等人在 2021 年国际学习表征会议（ICLR）发表《Zero-Cost Proxies for Lightweight NAS》，系统评测了突触流 SynFlow 与激活雅可比协方差等单次前向反向免训练代理指标的初筛效果与边界。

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

## 硬件延迟预测与多目标帕累托适配

FLOPs 无法准确反映真机推理速度的物理根源有三点，一是逐通道卷积算术强度（arithmetic intensity，即每搬运一字节片外数据支撑的浮点运算数）极低而受制于片外动态随机存取存储器（dynamic random-access memory，简称 DRAM）带宽，二是过窄通道或细碎分组填不满向量与矩阵计算单元并行槽位，三是多分支拼接造成片上缓存溢出与频繁核函数调度，致使同 FLOPs 子网真机延迟常相差两倍以上。早期 MnasNet 搭建真实手机测速集群逐网编译实测[^634-tan-2019]，虽结果精准但单次测速耗时长且不可求导。工业界由此转向逐层算子延迟查找表（layer-wise latency lookup table，简称 LUT，即离线实测各层各候选算子真机开销并存入字典以供搜索期微秒级查表累加的建模方法），机理如下图所示。

[^634-tan-2019]: Mingxing Tan 等人在 2019 年 IEEE 计算机视觉与模式识别会议（CVPR）发表《MnasNet, Platform-Aware Neural Architecture Search for Mobile》，率先将智能手机实测延迟纳入分阶段层次化强化学习搜索奖励。

![目标芯片只需离线实测数百项逐层单算子开销构建延迟查找表，即可在搜索期以微秒级累加预测离散子网延迟，或对算子分布求线性加权和获得可微期望延迟正则。](fig/lut_latency.svg){width=90%}

分阶段链式空间按层序串行执行，20 层每层 9 种算子虽有 $9^{20}$ 种整网组合，但局部“层位置与算子”二元组仅 $20 \times 9 = 180$ 项，离线花数分钟实测建表后，离散子网预测 $\widehat{\operatorname{Lat}}(a) = T_{\text{stem}} + \sum_{l=1}^L \operatorname{LUT}(l, o_l)$ 仅需几微秒；在连续松弛可微搜索中，设第 $l$ 层采样算子 $o$ 的软概率为 $p_{l,o}(\alpha)$，整网期望延迟即为平滑可导的线性函数

$$\mathbb{E}\!\left[\operatorname{Lat}(\alpha)\right] = T_{\text{stem}} + \sum_{l=1}^{L} \sum_{o \in \mathcal{O}} p_{l,o}(\alpha) \cdot \operatorname{LUT}(l, o)$$

将 $\lambda \mathbb{E}[\operatorname{Lat}(\alpha)]$ 加入验证损失即可由梯度自动惩罚低效算子。离散查表与连续期望延迟实现如下。若推理编译器（见第 7.3 节）实施跨层算子融合，则按编译融合边界切分执行核并训练核级机器学习延迟预测器（如 nn-Meter），可将跨层融合预测相对误差控制在 $2\%$ 至 $5\%$。同时，无代理架构搜索（ProxylessNAS）通过独热路径二值化门控，在内层训权重时每层仅按概率载入单条分支、外层更架构时仅抽两条分支对比求导，把超网激活显存从 $O(|\mathcal{O}|)$ 压回单网级 $O(1)$，实现目标大图与真机延迟正则下的直接端到端搜索[^634-cai-2019]。

[^634-cai-2019]: Han Cai、Ligeng Zhu 与 Song Han 在 2019 年国际学习表征会议（ICLR）发表《ProxylessNAS, Direct Neural Architecture Search on Target Task and Hardware》，通过路径二值化门控在单网级显存内实现了大规模目标任务与目标硬件上的直接无代理搜索。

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

面向多档位芯片交付，硬件感知搜索需要在最大化准确率 $\operatorname{Acc}(a)$ 与最小化延迟 $\operatorname{Lat}(a)$ 的双目标空间描绘最优权衡边界。称候选架构 $b$ 帕累托支配（Pareto dominates）候选架构 $a$，是指 $b$ 在全部目标上均不劣于 $a$ 且至少在一项上严格更优

$$\left(\operatorname{Acc}(b) \ge \operatorname{Acc}(a) \;\land\; \operatorname{Lat}(b) \le \operatorname{Lat}(a)\right) \;\land\; \left(\operatorname{Acc}(b) > \operatorname{Acc}(a) \;\lor\; \operatorname{Lat}(b) < \operatorname{Lat}(a)\right)$$

全体不被任何其他候选点支配的解集构成帕累托最优前沿（Pareto optimal frontier），如下图所示。前沿右下方包括同 FLOPs 多分支碎片网在内的被支配点均应淘汰；单次搜索可借助 MnasNet 乘积幂次奖励 $R(a) = \operatorname{Acc}(a) \times [\operatorname{Lat}(a) / T_{\text{target}}]^{w}$（硬上限超标取 $w = -1$，平滑折中取 $w = -0.07$）锚定目标延迟 $T_{\text{target}}$，串联 OFA 超网与新芯片查找表更可在数分钟内零重训导出整条专属前沿，单趟扫描提取前沿代码如下。

![精度与真机延迟双目标空间中的非支配候选点连成帕累托最优前沿，同计算量多分支碎片网络因访存受限向右下方偏离前沿，不同算力与内存档位的芯片对应前沿不同区间。](fig/pareto_hardware.svg){width=90%}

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

横向对比不同硬件平台上演化出的帕累托前沿架构，呈现三条清晰的微架构适配规律。第一，面对宽并行服务器 GPU 与云端张量加速器，核启动与逐通道访存是主要短板，最优拓扑普遍偏浅而偏宽，通过压缩层数、加宽通道并在浅中期选用高算术强度融合常规卷积（Fused-MBConv）来充分利用矩阵计算单元吞吐。第二，面对算力有限但顺序缓存友好的移动 CPU 与 DSP，最优拓扑普遍偏深而偏瘦，广泛采用深度可分离卷积，浅层高分辨率阶段全用轻快 $3 \times 3$ 小核，待深层空间尺寸缩小后再集中排布 $5 \times 5$ 或 $7 \times 7$ 大核捕获全局感受野。第三，面对片上 SRAM 仅数百千字节、只读闪存（Flash）仅一两兆字节的物联网微控制器（MCU），任一层输入输出激活峰值越过 SRAM 上限都会导致程序无法装载，硬件感知搜索通过施加逐层峰值激活内存与权重体积双重硬约束，自动压低浅层高分辨率扩展比并微调早期下采样节奏以削平激活内存尖峰。这种紧扣千字节级片上存储边界的软硬件协同定制，直接引出了下一小节微型机器学习与端侧学习的核心议题。

## 参考来源

| 来源类别 | 文献或课程信息 | 对应本节核心机制 |
|---|---|---|
| 高校公开课 | 麻省理工学院 MIT 6.5940《TinyML and Efficient Deep Learning Computing》（韩松主讲，Neural Architecture Search 讲义） | 神经架构搜索三要素、权重共享超网、Once-for-All 渐进式收缩与跨芯片拓扑适配体系 |
| 领域综述 | Thomas Elsken, Jan Hendrik Metzen, Frank Hutter, *Neural Architecture Search: A Survey*, JMLR, 20(55), 2019 | 搜索空间、搜索策略与性能评估加速策略的三要素正交拆解框架 |
| 强化学习与微观空间 | Barret Zoph, Quoc V. Le, *Neural Architecture Search with Reinforcement Learning*, ICLR 2017；Barret Zoph et al., *Learning Transferable Architectures for Scalable Image Recognition*, CVPR 2018 | 循环神经网络控制器策略梯度更新以及常规单元与降采样单元组成的 NASNet 微观搜索空间 |
| 进化架构搜索 | Esteban Real, Alok Aggarwal, Yanping Huang, Quoc V. Le, *Regularized Evolution for Image Classifier Architecture Search*, AAAI 2019 | 按入队年龄淘汰最老个体以抵御短周期随机训练噪声的老化进化算法（AmoebaNet） |
| 可微架构搜索 | Hanxiao Liu, Karen Simonyan, Yiming Yang, *DARTS: Differentiable Architecture Search*, ICLR 2019 | 混合边 Softmax 连续松弛、训练集与验证集交替双层优化及离散架构导出 |
| 权重共享与单路径超网 | Hieu Pham et al., *Efficient Neural Architecture Search via Parameter Sharing* (ENAS), ICML 2018；Zichao Guo et al., *Single Path One-Shot Neural Architecture Search with Uniform Sampling* (SPOS), ECCV 2020 | 全空间子网权重共享、单路径均匀随机采样消除共适应耦合及冻结超网批归一化重校准 |
| 免训练零样本代理 | Mohamed S. Abdelfattah et al., *Zero-Cost Proxies for Lightweight NAS*, ICLR 2021 | 突触流 SynFlow 与激活雅可比协方差等单次前向反向免训练代理指标及初筛边界 |
| 硬件感知与全能超网 | Mingxing Tan et al., *MnasNet: Platform-Aware Neural Architecture Search for Mobile*, CVPR 2019；Han Cai, Ligeng Zhu, Song Han, *ProxylessNAS*, ICLR 2019；Han Cai et al., *Once-for-All*, ICLR 2020 | 分阶段层次化空间、逐层延迟查找表可微期望正则、路径二值化无代理搜索与四阶段渐进式收缩 |
