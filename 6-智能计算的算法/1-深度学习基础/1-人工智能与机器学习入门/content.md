# 人工智能与机器学习入门

在编译器、操作系统调度器以及图形处理器（graphics processing unit，简称 GPU，依靠海量并行算术单元高吞吐执行同构数据运算的专用硬件）矩阵核函数等传统系统软件中，程序始终遵循显式规则编程范式。程序员预先厘清输入到输出的全部因果边界，将求解逻辑手工拆解为确定性条件分支与循环语句，再交由中央处理器（central processing unit，简称 CPU，擅长低延迟分支跳转与复杂串行控制流的通用处理器）或加速器逐条执行。一旦任务跨入自然图像识别、语音转录与人类语言理解等高维感知领域，手工穷举分支的路线便立刻遭遇组合维数障壁。一张 $224 \times 224$ 分辨率的三通道彩色图像对应 $150528$ 维连续实数空间中的一个点，同一个“猫”的概念在像素空间里会随视角旋转、枝叶遮挡、昼夜色温变化与姿态柔性形变而散落成无穷无尽的高维变体；人类语言中的同一词汇在不同语境与修辞下同样呈现复杂的非线性语义漂移。任何人类专家都无法用像素亮度不等式或词法分支树手写出一套覆盖全部真实变体的确定性规则。

面对无法手工枚举的高维映射，统计机器学习（machine learning，简称 ML，通过数值优化从观测数据中自动拟合参数化预测模型的计算学科）从根源上翻转了程序构造流向。开发者不再亲手编写从输入通往输出的具体判别阈值，转而定义一族带有可调连续参数的函数结构与衡量预测偏差的经验损失函数，由优化算法在海量观测数据分布上沿损失下降方向自动搜寻最优参数。在这一范式下，人类先验知识从零散的条件跳转语句转化为假设空间的拓扑结构、损失函数的概率假设与正则化约束，使系统得以从有限的历史观测样本提炼统计共性并稳健泛化至未知样本，两种计算范式的数据流对比如图所示。

![传统显式规则编程与统计机器学习经验风险最小化的数据流对比，前者由程序员手工穷举确定性条件分支，后者由样本平均损失的梯度迭代自动求解可泛化至未知样本的参数。](fig/paradigm_erm.svg){width=92%}

## 学习信号四范式与经验风险最小化

人工智能（artificial intelligence，简称 AI，使计算机系统展现感知、推理、语言理解与决策控制等智能行为的科学与工程学科）历经两次范式跃迁，形成了人工智能包含机器学习、机器学习包含深度学习的三层递进体系。20 世纪 50 至 80 年代的符号主义专家系统试图由人类专家提炼形式逻辑规则存入知识库，却在未经符号化的原始像素与声波输入前受困于知识获取瓶颈。20 世纪 90 年代兴起的统计机器学习改由样本驱动参数拟合[^611-samuel-1959]，但仍高度依赖专家预先手工设计特征提取器（feature engineering，依靠领域先验将原始传感信号变换为低维判别统计量的预处理工序），例如视觉中的边缘方向直方图或语音中的倒谱系数。2010 年前后崛起的深度学习（deep learning，简称 DL，用多层可微非线性网络直接从原始输入自动学习层次化表示的机器学习分支）将特征提取一并纳入参数空间，直接从原始像素、音频波形或离散词元（token，文本经分词切分并映射为整数索引的最小语义单元）出发，通过端到端（end-to-end，从原始输入到最终输出间全部参数层由同一损失函数联合求导更新的训练机制）优化自动塑造出从局部纹理到抽象语义的层次化表示。

[^611-samuel-1959]: 机器学习先驱 Arthur Samuel 在 1959 年研制西洋跳棋自博弈程序时指出，机器学习旨在研究无需人类针对每个具体分支做显式编程、赋予计算机从经验数据中自动改进任务表现的机制。

算法模型的演进同底层算力架构之间存在紧密的双向塑造关系。面向结构化表格的线性模型与决策树参数量较小，主要受限于低算术强度的向量内积或不规则树节点分支访存，通用多核 CPU 即可胜任。随着模型演进至二维滑动滤波的卷积神经网络（见 6.1.4）、处理时序与图拓扑的循环网络和图网络（见 6.1.5），直至百亿至万亿参数的自注意力基础模型（见 6.2），核心计算收敛为高度规整的稠密矩阵乘法与长序列片上归约，直接驱动硬件从标量分支优化的通用 CPU 演进为配备专用张量核心（见 5.3.3 与 7.1）、高带宽显存与多机高速互连网络（见 8.1）的智能计算集群。

按照训练阶段模型获取引导信号的形态，机器学习划分为四类基本范式，各自的信号回路如图所示。

![监督学习、自监督掩码预测、无监督内蕴结构发现与强化学习环境交互四类学习范式的信号来源及反馈回路对比。](fig/learning_paradigms.svg){width=92%}

监督学习（supervised learning，利用成对输入特征与真实标签训练预测映射的范式）为每条训练样本配备标准答案 $(x, y)$。目标 $y$ 取连续实数（如根据历史吞吐与环境温度预测数据中心下一时刻整机功耗）时称为回归（regression），取有限离散类别（如晶圆表面显微缺陷图像判别或恶意网络流量分类）时称为分类（classification）。自监督学习（self-supervised learning，利用无标签数据内部上下文共现关系自动构造预测目标的范式）通过程序化遮盖或切分无标注序列 $x$ 生成残缺上下文 $\tilde{x}$（如遮盖句末词元让模型根据上文预测下一词元，或随机掩盖局部图像方块让模型依据邻域语义补全原貌），无需昂贵的人工逐条标注即可将原始被遮盖片段转化为高密度监督信号，由此支撑起当代大语言模型在万亿词元互联网无标注语料上的大规模预训练（见 6.2.2）。无监督学习（unsupervised learning，在完全不含目标标签的观测集中挖掘内蕴几何或概率分布结构的范式）涵盖依据样本间距离度量自动聚拢相似簇群的聚类分析、将高维冗余特征压缩至紧凑子空间的低维流形降维，以及直接拟合整个输入空间联合概率密度的生成建模（见 6.1.6）。强化学习（reinforcement learning，简称 RL，在动态环境交互轨迹中依据延迟标量回报优化动作策略的范式）中，智能体（agent，感知环境状态并输出控制动作的参数化决策主体）缺少逐时间步给定的标准正确动作，必须在各时间步观测环境状态 $s_t$、按策略分布 $\pi_\theta(a \mid s)$ 执行动作 $a_t$，再依据环境状态转移后的新状态 $s_{t+1}$ 与往往延迟数十步才兑现的标量奖励 $r_t$ 平衡探索与利用以最大化长期折扣累积期望回报，广泛应用于机器人运动控制与大模型人类偏好对齐后训练（见 6.2.5）。

以监督学习为基准，可将“从数据拟合规律”形式化为严格的数学优化问题。设输入特征为 $d$ 维实向量 $x = [x_1, \dots, x_d]^\top \in \mathcal{X} \subseteq \mathbb{R}^d$，$\mathcal{X}$ 称为输入特征空间，输出标签集合记为 $\mathcal{Y}$。统计学习假定客观数据遵循未知的联合概率分布 $P(X, Y)$，手头收集的 $N$ 对训练样本 $\mathcal{D}_{\text{train}} = \{(x^{(1)}, y^{(1)}), \dots, (x^{(N)}, y^{(N)})\}$ 是从 $P(X, Y)$ 中按独立同分布（independent and identically distributed，简称 i.i.d.，各次抽样彼此统计独立且服从同一底层概率分布的假设）随机抽取的观测集（上标 $(i)$ 标识样本序号，下标标识特征分量），这构成了模型从历史样本向未来未知样本泛化的统计前提。

监督学习框架由三项要素组成。第一要素假设空间（hypothesis space，由 $p$ 维连续参数向量 $\theta \in \Theta \subseteq \mathbb{R}^p$ 索引的候选映射函数族）限定了模型搜索范围 $\mathcal{H} = \{f_\theta : \mathcal{X} \to \hat{\mathcal{Y}} \mid \theta \in \Theta\}$，将函数搜索转化为参数空间 $\mathbb{R}^p$ 中的向量寻优。第二要素损失函数（loss function，度量单样本预测值 $\hat{y} = f_\theta(x)$ 偏离真实标签 $y$ 代价的非负函数）记为 $\ell(\hat{y}, y) \ge 0$。模型在整个未知真实分布 $P(X, Y)$ 上的理论平均损失称为期望风险（expected risk，又称泛化风险）

$$R(\theta) = \mathbb{E}_{(x, y) \sim P}\big[\ell(f_\theta(x), y)\big]$$

由于真实分布 $P(X, Y)$ 不可直接观测，$R(\theta)$ 无法显式求值；算法依据大数定律改用有限训练集上的样本算术平均损失作为可计算代理，称为经验风险（empirical risk）$\hat{R}(\theta) = \frac{1}{N}\sum_{i=1}^N \ell(f_\theta(x^{(i)}), y^{(i)})$。第三要素即在参数空间中极小化经验风险，称为经验风险最小化（empirical risk minimization，简称 ERM，通过极小化训练集平均损失近似求解最优泛化模型的准则）[^611-vapnik-1998]

$$\hat{\theta}_{\text{ERM}} = \underset{\theta \in \Theta}{\arg\min}\; \hat{R}(\theta) = \underset{\theta \in \Theta}{\arg\min}\; \frac{1}{N} \sum_{i=1}^{N} \ell\big(f_\theta(x^{(i)}), y^{(i)}\big)$$

[^611-vapnik-1998]: 经验风险最小化与结构风险最小化的统计学习理论由 Vladimir Vapnik 与 Alexey Chervonenkis 建立，给出了有限样本经验风险一致收敛到期望风险的假设空间容量条件。

## 线性假设类、最大似然与多分类交叉熵

将假设空间具体化为最基础的线性模型（linear model，以特征向量加权内积加标量偏置作为预测打分的仿射映射），给定权重 $w \in \mathbb{R}^d$ 与偏置 $b \in \mathbb{R}$，模型计算 $f_{w, b}(x) = w^\top x + b = \sum_{j=1}^d w_j x_j + b$（若拼接常数 $1$ 构造增广向量 $\tilde{x} = [1, x^\top]^\top$ 与 $\tilde{w} = [b, w^\top]^\top$，即可简记为内积 $\tilde{w}^\top \tilde{x}$）。配接不同输出变换与损失函数，可导出三类基石模型。

面向连续实数目标 $y \in \mathbb{R}$ 的线性回归（linear regression）直接输出 $\hat{y} = w^\top x + b$，并采用均方误差（mean squared error，简称 MSE，预测残差平方的样本均值，常乘 $\frac{1}{2}$ 以便求导约去系数 $2$）作为经验风险

$$\hat{R}_{\text{MSE}}(w, b) = \frac{1}{2N} \sum_{i=1}^{N} \big(w^\top x^{(i)} + b - y^{(i)}\big)^2$$

均方误差可由概率论的最大似然估计（maximum likelihood estimation，简称 MLE，寻找令已观测样本集联合条件概率密度最大的参数估计原则）严格导出。假定真实目标由线性规律叠加均值为 $0$、方差为 $\sigma^2$ 的独立高斯噪声 $\epsilon \sim \mathcal{N}(0, \sigma^2)$ 生成，单样本条件密度为 $p(y^{(i)} \mid x^{(i)}; w, b) = (2\pi\sigma^2)^{-1/2} \exp(-(y^{(i)} - w^\top x^{(i)} - b)^2 / (2\sigma^2))$。对独立同分布样本连乘似然取自然对数、添负号并除以 $N$，剔除与 $(w, b)$ 无关的常数项 $\frac{1}{2}\ln(2\pi\sigma^2)$ 及正缩放因子 $\frac{1}{\sigma^2}$ 后，最大化高斯条件对数似然与最小化均方误差严格等价。

面向二分类标签 $y \in \{-1, +1\}$ 的感知机（perceptron，Frank Rosenblatt 于 1957 年提出的阶跃阈值线性分类器）采用 $\hat{y} = \operatorname{sign}(w^\top x + b)$，几何上以超平面 $w^\top x + b = 0$ 切分正负半空间。因阶跃函数在边界跳变且其余处处导数为零，无法直接对分类错误率做梯度下降，感知机改用折页误分类损失 $\ell_{\text{perc}}(z, y) = \max(0, -y z)$，对满足 $y^{(i)}(w^\top x^{(i)} + b) \le 0$ 的误判样本按 $w \leftarrow w + \eta y^{(i)} x^{(i)}$ 与 $b \leftarrow b + \eta y^{(i)}$ 修正超平面。感知机在严格线性可分数据上保证有限步收敛，但在含噪不可分数据上会持续震荡，且对已分对样本梯度恒为零，无法输出平滑可微的类别置信概率。

现代分类任务与神经网络输出层普遍采用多分类对数几率回归（multinomial logistic regression）。设共有 $C$ 个互斥类别 $y \in \{0, \dots, C - 1\}$，参数由权重矩阵 $W = [w_0, \dots, w_{C-1}] \in \mathbb{R}^{d \times C}$ 与偏置向量 $b \in \mathbb{R}^C$ 组成。输入 $x$ 先经仿射变换算出 $C$ 维未归一化原始得分 $z = W^\top x + b \in \mathbb{R}^C$（通称 logits），再经归一化指数函数（normalized exponential function，通称 Softmax 函数，逐维取指数后除以总和以输出合法离散概率分布的平滑映射）转换为概率向量（$C = 2$ 时退化为二分类对数几率函数 $\sigma(z_1 - z_0) = (1 + e^{-(z_1 - z_0)})^{-1}$）。在计算机浮点算术（见 2.1.2 IEEE 754 标准）中，若某维得分较大（如双精度下 $z_c = 1000$ 或单精度下 $z_c = 90$），直接求 $\exp(z_c)$ 会上溢为无穷大并引发无穷大相除的非数故障。工程实现必须在分子分母指数内同步减去当前样本最大得分 $m = \max_k z_k$

$$p_c(x; W, b) = \operatorname{Softmax}(z)_c = \frac{\exp(z_c)}{\sum_{k=0}^{C-1} \exp(z_k)} = \frac{\exp(z_c - m)}{\sum_{k=0}^{C-1} \exp(z_k - m)}$$

使全部指数输入满足 $z_k - m \le 0$、分母恒不小于 $1$，从根源上杜绝上溢与除零风险。线性超平面空间切分与概率残差梯度闭环如图所示。

![二维特征空间的线性超平面类别切分与多分类概率映射闭环，原始得分经减最大值归一化后与独热标签计算交叉熵并导出概率残差梯度。](fig/linear_softmax_geom.svg){width=92%}

多分类训练目标同样由条件最大似然唯一导出。将真实类别 $y^{(i)}$ 编码为长度为 $C$ 的独热向量（one-hot vector，仅真实类分量 $q^{(i)}_{y^{(i)}} = 1$、其余全为 $0$ 的指示分布）$q^{(i)} \in \{0, 1\}^C$，记预测分布为 $p^{(i)} = \operatorname{Softmax}(z^{(i)})$，单样本真实类条件概率可统一写作 $\prod_{c=0}^{C-1} (p^{(i)}_c)^{q^{(i)}_c}$。对 $N$ 个独立样本的联合条件似然取自然对数、除以 $N$ 并取负号，最大化平均条件对数似然即严格等价于最小化多分类交叉熵损失（cross-entropy loss，以预测分布编码真实标签分布的平均负对数似然代价）

$$\hat{R}_{\text{CE}}(W, b) = -\frac{1}{N} \ln \prod_{i=1}^{N} \prod_{c=0}^{C-1} \big(p^{(i)}_c\big)^{q^{(i)}_c} = -\frac{1}{N} \sum_{i=1}^{N} \sum_{c=0}^{C-1} q^{(i)}_c \ln p^{(i)}_c = -\frac{1}{N} \sum_{i=1}^{N} \ln p^{(i)}_{y^{(i)}}$$

因独热分布自身香农熵为 $0$，最小化交叉熵同时等价于最小化两分布间的库尔贝克与莱布勒散度（Kullback-Leibler divergence，简称 KL 散度，度量两个概率分布非对称差异的相对熵）$D_{\text{KL}}(q^{(i)} \| p^{(i)})$。将归一化指数定义代入单样本交叉熵 $\ell_{\text{CE}}(z^{(i)}, y^{(i)}) = -z^{(i)}_{y^{(i)}} + \ln \sum_{k=0}^{C-1} \exp(z^{(i)}_k)$ 并对第 $c$ 维得分 $z^{(i)}_c$ 求偏导，指数与对数相互抵消，化简为极简的概率残差

$$\frac{\partial \ell_{\text{CE}}}{\partial z^{(i)}_c} = p^{(i)}_c - q^{(i)}_c$$

无论预测偏离真值多远，残差梯度都保持与误差成正比的线性纠偏拉力而不会发生梯度饱和。再由链式法则乘上输入向量 $x^{(i)}$，即得小批量样本上关于 $W$ 与 $b$ 的解析梯度。下方纯 Python 标准库实现的解析梯度经微扰步长 $\epsilon = 10^{-6}$ 的中心有限差分检验，最大绝对误差仅为 $2.18 \times 10^{-10}$。

```python
def softmax_probs(logits):
    """采用减去最大值平移的数值稳定方式将单样本得分向量映射为类别概率分布。"""
    m = max(logits)
    exps = [math.exp(z - m) for z in logits]
    denom = sum(exps)
    return [e / denom for e in exps]


def softmax_ce_loss_and_grad(x_batch, y_batch, w_mat, b_vec, lam=0.0):
    """计算小批量多分类 Softmax 交叉熵损失与关于权重和偏置的解析梯度。"""
    bsz, dim, num_cls = len(x_batch), len(w_mat), len(b_vec)
    loss_sum, grad_b = 0.0, [0.0] * num_cls
    grad_w = [[lam * w_mat[j][c] for c in range(num_cls)] for j in range(dim)]
    for x, y in zip(x_batch, y_batch):
        logits = [sum(x[j] * w_mat[j][c] for j in range(dim)) + b_vec[c] for c in range(num_cls)]
        probs = softmax_probs(logits)
        loss_sum -= math.log(max(probs[y], 1e-15))
        for c in range(num_cls):
            diff = (probs[c] - (1.0 if c == y else 0.0)) / bsz
            grad_b[c] += diff
            for j in range(dim):
                grad_w[j][c] += diff * x[j]
    reg = 0.5 * lam * sum(w_mat[j][c] ** 2 for j in range(dim) for c in range(num_cls))
    return loss_sum / bsz + reg, grad_w, grad_b
```

## 正规方程求逆墙与小批量随机梯度下降

确立目标函数 $\hat{R}(\theta)$ 后，若沿用微积分令梯度为零求闭式解，在线性回归矩阵形式 $\hat{R}_{\text{MSE}}(w) = \frac{1}{2N}\|X w - y\|_2^2$（设计矩阵 $X \in \mathbb{R}^{N \times d}$，标签向量 $y \in \mathbb{R}^N$）下虽可导出正规方程（normal equation，求解格拉姆线性方程组一步给出最小二乘精确最优解的代数公式）

$$\nabla_w \hat{R}_{\text{MSE}}(w) = \frac{1}{N} X^\top (X w - y) = 0 \quad \Longrightarrow \quad w^\star = (X^\top X)^{-1} X^\top y$$

但在现代高维学习系统中，闭式路线面临三道计算墙。第一，换成交叉熵或深层非线性网络后，$\nabla \hat{R}(\theta) = 0$ 变为无有限步解析解的超越方程组；第二，构造 $d \times d$ 格拉姆矩阵 $X^\top X$ 需消耗 $O(d^2)$ 内存（当 $d = 10^5$ 时单精度方阵即占 40 GB）与 $O(N d^2)$ 次乘加，对其求逆或分解的复杂度更高达 $O(d^3)$，在百亿参数网络上完全不可计算；第三，当高维小样本满足 $N < d$ 或特征共线时，$X^\top X$ 秩亏奇异，直接求逆会在数值上崩溃。

因此，现代智能计算全线采用空间复杂度仅为 $O(d)$ 的一阶梯度迭代优化。按单步估算梯度的样本抽样规模分为三种形态。全批量梯度下降（batch gradient descent）每步遍历全部 $N$ 个样本按 $\theta_{t+1} = \theta_t - \eta \nabla \hat{R}(\theta_t)$ 更新（$\eta > 0$ 为学习率步长），方向无噪但在百万级冗余样本集上单步耗费 $O(N d)$ 算力过于迟缓。单样本随机梯度下降（stochastic gradient descent，简称 SGD，每步均匀随机抽取单个样本按瞬时梯度立即更新参数的随机优化算法）满足期望无偏 $\mathbb{E}[\nabla \ell_i(\theta_t)] = \nabla \hat{R}(\theta_t)$ 且单步仅需 $O(d)$ 运算，但单样本梯度方差 $\sigma_g^2$ 巨大；更关键的是单样本前向变换 $W^\top x$ 属于通用矩阵乘向量（general matrix-vector multiplication，简称 GEMV，矩阵元素从显存读入后仅乘加一次即被丢弃的访存受限算子），算术强度仅 $O(1)$，在屋顶线模型（见 5.2.3）下受困于显存带宽瓶颈。

工程标准方案是小批量随机梯度下降（mini-batch SGD），在每轮数据遍历（epoch，全量训练样本均被抽样参与一次更新的周期）前先随机打乱下标，再按批大小 $B$（如 32 至 512，满足 $1 < B \ll N$）切分无放回子集 $\mathcal{B}_t$ 更新

$$\theta_{t+1} = \theta_t - \frac{\eta}{B} \sum_{i \in \mathcal{B}_t} \nabla_\theta \ell\big(f_{\theta_t}(x^{(i)}), y^{(i)}\big)$$

统计上，批内均值将随机梯度方差按 $\sigma_g^2 / B$ 缩减，同时保留适度扰动辅助非凸网络逃离鞍点；硬件系统上，将 $B$ 个样本按行拼成矩阵 $X_{\mathcal{B}} \in \mathbb{R}^{B \times d}$ 后，前向打分 $Z_{\mathcal{B}} = X_{\mathcal{B}} W$ 与反向权重梯度 $\frac{1}{B} X_{\mathcal{B}}^\top (P_{\mathcal{B}} - Q_{\mathcal{B}})$ 全部转化为稠密通用矩阵乘矩阵（general matrix-matrix multiplication，简称 GEMM，权重分块读入片上缓存后在批内 $B$ 个样本间重复乘加复用的高算术强度核心算子），算术强度提升 $O(B)$ 倍，充分发挥 CPU 单指令多数据（single instruction, multiple data，简称 SIMD，单条指令对宽向量寄存器内多元素并行执行同一运算的机制）与 GPU 张量核心的峰值吞吐。在 120 个训练样本的三分类高斯簇基准上，下方训练循环迭代 50 轮即可将交叉熵损失从 0.173 压至 0.007，独立测试集准确率达 100%。

```python
def train_minibatch_sgd(x_train, y_train, num_classes, lr=0.2, batch_size=16,
                        epochs=60, lam=1e-4, seed=42):
    """使用小批量随机梯度下降训练多分类线性分类器并返回参数与各轮损失轨迹。"""
    rng, n, dim = random.Random(seed), len(x_train), len(x_train[0])
    w_mat = [[rng.uniform(-0.05, 0.05) for _ in range(num_classes)] for _ in range(dim)]
    b_vec, indices, history = [0.0] * num_classes, list(range(n)), []
    for _ in range(epochs):
        rng.shuffle(indices)
        for s in range(0, n, batch_size):
            xb = [x_train[i] for i in indices[s : s + batch_size]]
            yb = [y_train[i] for i in indices[s : s + batch_size]]
            _, gw, gb = softmax_ce_loss_and_grad(xb, yb, w_mat, b_vec, lam=lam)
            b_vec = [b_vec[c] - lr * gb[c] for c in range(num_classes)]
            w_mat = [[w_mat[j][c] - lr * gw[j][c] for c in range(num_classes)] for j in range(dim)]
        history.append(softmax_ce_loss_and_grad(x_train, y_train, w_mat, b_vec, lam=lam)[0])
    return w_mat, b_vec, history
```

学习率步长 $\eta$ 直接主宰迭代收敛性。设目标梯度满足利普希茨常数（最大曲率上界）为 $L$ 的平滑条件 $\|\nabla \hat{R}(u) - \nabla \hat{R}(v)\|_2 \le L \|u - v\|_2$（二次损失下 $L$ 即海森矩阵最大特征值 $\lambda_{\max}$），由二次上界展开可得单步全批量下降引理

$$\hat{R}(\theta_{t+1}) \le \hat{R}(\theta_t) - \eta\!\left(1 - \frac{L \eta}{2}\right) \|\nabla \hat{R}(\theta_t)\|_2^2$$

保证单步严格下降要求 $0 < \eta < 2 / L$，单步最大保证下降对应 $\eta = 1 / L$（对精确二次目标，各特征主轴收缩因子 $|1 - \eta \lambda_k| < 1$ 同样给出充要收敛区间 $0 < \eta < 2 / \lambda_{\max}$）。在 $\lambda_{\max} = 4.0$（临界阈值 $2/\lambda_{\max} = 0.5$）的一维二次目标上从 $\theta_0 = 1.0$ 迭代 15 步，取 $\eta = 0.05$ 残余参数仍余 0.035，取 $\eta = 0.25$ 残余误差已低于 $10^{-12}$，越界取 $\eta = 0.55$ 则交替放大至 $-15.41$ 发散，二维等高线轨迹对比如图所示。

![三种学习率步长在二次损失椭圆等高线上的迭代轨迹对比，步长过小推进迟缓，步长接近曲率上界倒数快速平滑落入极小点，超过两倍最大特征值倒数则沿短轴超调发散。](fig/gd_contours.svg){width=92%}

当特征量纲悬殊（例如一维特征以微米计、另一维特征以千米计）导致条件数 $\kappa = \lambda_{\max}/\lambda_{\min} \gg 1$ 时，二次损失等高线会被严重拉扁为狭长陡峭的峡谷。为防止参数在曲率最大的短轴陡壁方向超调发散，全局步长 $\eta$ 被迫压制在 $2/\lambda_{\max}$ 以内，致使曲率平缓的长轴谷底方向每步只能挪动 $O(\lambda_{\min}/\lambda_{\max}) = O(1/\kappa)$ 的微小距离，参数轨迹在峡谷两侧陡壁间反复横跳折返，这构成了训练前对输入各维特征执行零均值单位方差标准化预处理的数学依据，也是 6.1.3 引入历史梯度动量平滑与逐参数自适应曲率缩放优化器的直接动机。此外，固定步长的小批量 SGD 即便抵达真实极小点令期望梯度归零，单批次采样噪声仍会持续驱动参数在极小点附近半径正比于 $\eta \sigma_g^2 / B$ 的噪声球内随机游走，工程训练中后期通常配合余弦退火或分段阶梯学习率衰减逐步调低 $\eta$ 以收拢稳态收敛精度。

## 假设容量、偏差方差分解与三集物理隔离

线性模型 $f_w(x) = w^\top x$ 的线性性针对可调参数 $w$ 而言。若预先通过非线性特征映射 $\phi : \mathbb{R}^d \to \mathbb{R}^p$ 将输入变换为高维基函数向量再取内积 $f_w(x) = w^\top \phi(x)$，模型对参数 $w$ 仍保持凸线性结构，对原始输入 $x$ 则能拟合弯曲曲线。

以区间 $[-1, 1]$ 上含噪正弦信号 $y = \sin(\pi x) + \epsilon$（仅含 $N = 10$ 个训练点）的 $M$ 阶多项式回归 $\phi(x) = [1, x, x^2, \dots, x^M]^\top$ 为例，阶数 $M$ 控制着假设空间的模型容量（model capacity，假设族所能表达的函数复杂程度）。当容量过低（$M = 1$ 直线）时，假设族不足以刻画正弦波峰谷，测试集均方误差达 0.236，称为欠拟合（underfitting）。当容量过高且无约束（$M = 9$）时，$10$ 个参数足以精确插值穿过全部 10 个含噪训练点使训练误差低于 $10^{-10}$，但为迎合局部随机噪声，高阶系数剧烈正负抵消膨胀（斜率二范数达 1427.2），曲线在采样点间剧烈摆动，独立测试集均方误差恶化至 5898.7；这种过度拟合有限训练集噪声而丧失未知样本准确性的现象称为过拟合（overfitting），测试风险与训练风险之差称为泛化间隔（generalization gap）。

偏差方差分解（bias-variance decomposition）从数学上拆解了模型容量影响泛化风险的机理。设真实标签满足 $y = f^\star(x) + \epsilon$，其中真值 $f^\star(x) = \mathbb{E}[y \mid x]$，独立观测噪声满足 $\mathbb{E}[\epsilon] = 0$ 与 $\operatorname{Var}(\epsilon) = \sigma^2$。记随机训练集 $\mathcal{D} \sim P^N$ 学出的预测器为 $\hat{f}_{\mathcal{D}}(x)$，无穷多次独立训练集抽样下的平均预测为 $\bar{f}(x) = \mathbb{E}_{\mathcal{D}}[\hat{f}_{\mathcal{D}}(x)]$。在固定点 $x$ 展开 $(y - f^\star(x) + f^\star(x) - \bar{f}(x) + \bar{f}(x) - \hat{f}_{\mathcal{D}}(x))^2$ 并对 $\mathcal{D}$ 与测试噪声同时取期望，因测试噪声 $\epsilon$ 独立于 $\mathcal{D}$ 且均值为零，同时 $\mathbb{E}_{\mathcal{D}}[\bar{f}(x) - \hat{f}_{\mathcal{D}}(x)] = 0$，所有交叉乘积项期望均精确为零，得到三项非负分解

$$\mathbb{E}_{\mathcal{D}, y}\Big[\big(y - \hat{f}_{\mathcal{D}}(x)\big)^2\Big] = \underbrace{\big(\bar{f}(x) - f^\star(x)\big)^2}_{\text{偏差平方 }\operatorname{Bias}^2} + \underbrace{\mathbb{E}_{\mathcal{D}}\Big[\big(\hat{f}_{\mathcal{D}}(x) - \bar{f}(x)\big)^2\Big]}_{\text{方差 }\operatorname{Var}} + \underbrace{\sigma^2}_{\text{不可约噪声}}$$

偏差平方度量平均模型偏离真值的系统性拟合不足，方差度量预测器随特定训练集抽样扰动的敏感摆动幅度，不可约噪声 $\sigma^2$ 则标定任何算法的误差理论下界。在欠参数化区（$p < N$）内，容量增大令偏差递减、方差递增，叠加成经典 U 形测试曲线，并在零训练误差插值阈值 $p \approx N$ 处达到方差尖峰。而在现代深度网络所处的过参数化区（$p \gg N$）内，零训练误差插值解构成无穷维流形；从微小初值运行的随机梯度下降因每步梯度均张成在样本特征子空间内，会自动挑出欧氏范数 $\|w\|_2$ 最小的最平滑插值解，这种优化动力学赋予的隐式正则化（implicit regularization）驱动测试风险越过尖峰后二次平滑下降，形成完整的双下降曲线，如图所示。

![假设空间容量扩张下的预测风险演化曲线，欠参数化区呈现经典偏差与方差权衡的 U 形谷底，越过零训练误差插值阈值后依托最小范数隐式正则进入二次下降区。](fig/capacity_double_descent.svg){width=92%}

由于训练集经验风险会随模型容量增大而单调递减乃至归零，单凭训练误差完全无法辨别模型在未知样本上的真实泛化能力；与此同时，多项式阶数 $M$、学习率步长 $\eta$、小批量规模 $B$ 以及正则化系数 $\lambda$ 等超参数（hyperparameter，无法由训练集经验损失梯度直接求导更新、须在外层架构预先设定的控制参数）又需要客观准则来择优敲定。倘若研发人员在留出的测试集上反复尝试数十组超参数配置并挑选测试误差最低的一组汇报上线，测试集特有的随机抽样波动信息就会通过人工择优过程反向渗入最终模型配置，酿成隐蔽的数据泄漏（data leakage，测试评估集的特征分布统计量或标签信息在训练调参阶段违规流入模型构建流程、致使汇报泛化指标虚假偏高的工程缺陷）。为此，机器学习系统工程必须严格执行训练集、验证集与测试集的三集物理隔离规范，如图所示。训练集专门供梯度下降更新模型权重 $\theta$；验证集专门充当未知分布的模拟考场以横向对比并遴选超参数与停止时机；封存测试集（对于金融时序或系统监控日志必须按时间戳先后切分未来窗口作测试集，对于同一患者的多张切片或同一用户的多条交互记录必须按实体分组隔离切分，且特征归一化均值与标准差只允许在训练集上拟合计算再冻结复用）在研发期间全程封锁，仅在全部模型结构与超参数彻底定型后执行唯一一次盲测。当可用标注样本总量较少、单独划出固定验证集会导致评估方差偏大时，应在开发池内部采用 $K$ 折交叉验证（$K$-fold cross-validation，将开发池等分为 $K$ 个互斥子集并轮流留出一折作验证、其余 $K-1$ 折作训练，最终按 $K$ 轮平均验证误差遴选最优超参数后再在全开发池重训模型的重采样方法，常取 $K = 5$ 或 $10$）。下方五折交叉验证实现在 20 个含噪正弦点的十一阶拟合中自动识别并剔除了无正则高方差配置（平均验证均方误差达 26.80），稳健锁定 $\lambda = 10^{-3}$ 的低误差泛化配置（平均验证均方误差降至 0.0600）。

![训练集、验证集与封存测试集的三集物理隔离防泄漏边界，以及小样本开发池内轮换留出一折评估超参数的五折交叉验证流程。](fig/data_split_kfold.svg){width=92%}

```python
def kfold_select_lambda(x_vals, y_vals, degree, lambdas, k=5):
    """通过 K 折交叉验证在候选正则化系数中选出平均验证误差最小的超参数。"""
    n = len(x_vals)
    fold_size = n // k
    best_lam, best_val_mse = lambdas[0], float("inf")
    for lam in lambdas:
        val_err_sum = 0.0
        for fold in range(k):
            v0, v1 = fold * fold_size, (fold + 1) * fold_size
            x_tr, y_tr = x_vals[:v0] + x_vals[v1:], y_vals[:v0] + y_vals[v1:]
            x_va, y_va = x_vals[v0:v1], y_vals[v0:v1]
            w = fit_polynomial_ridge(x_tr, y_tr, degree, lam=lam)
            val_err_sum += mse_loss(y_va, predict_linear(poly_features(x_va, degree), w))
        if val_err_sum / k < best_val_mse:
            best_lam, best_val_mse = lam, val_err_sum / k
    return best_lam, best_val_mse
```

## 显式范数正则化与单层线性超平面局限

相比生硬削减特征阶数，更富弹性的容量控制策略是在保留充足特征空间的同时，向目标函数附加参数复杂度惩罚项 $\Omega(w)$，极小化结构风险 $J(w, b) = \hat{R}(w, b) + \lambda \Omega(w)$（$\lambda \ge 0$ 控制惩罚强度，且仅惩罚斜率权重 $w_1, \dots, w_d$ 而放行截距 $b$ 以保持输出平移不变性），统称为正则化（regularization）。

$L_2$ 正则化取 $\Omega(w) = \frac{1}{2}\|w\|_2^2 = \frac{1}{2}\sum_{j=1}^d w_j^2$，在线性回归中称岭回归（ridge regression）[^611-tikhonov-1970]，在梯度优化中称权重衰减（weight decay）。它在正规方程格拉姆矩阵主对角线上垫高正阻尼项 $N\lambda$，使解变为 $w_{\text{ridge}} = (X^\top X + N\lambda I)^{-1} X^\top y$，将全体特征值抬升至 $N\lambda$ 以上，根除了 $d > N$ 或共线引发的奇异性并大幅压低条件数；在梯度下降中则化为 $w_{t+1} = (1 - \eta \lambda) w_t - \eta \nabla_w \hat{R}(w_t)$，每步先将权重乘性收缩 $(1 - \eta\lambda)$。在前文 10 个采样点的九阶多项式拟合中，施加 $\lambda = 0.01$ 的岭回归即可将斜率二范数从 1427.2 压回 2.61，独立测试均方误差从 5898.7 降至 0.031，闭合求解实现如下所示。

[^611-tikhonov-1970]: 病态矩阵主对角线附加正阻尼项的正则化方法由 Andrey Tikhonov 于 1943 年奠基，Arthur Hoerl 与 Robert Kennard 于 1970 年将其引入多元统计回归并命名为岭回归。

```python
def poly_features(x_vals, degree):
    """将一维标量序列映射为 0 至 degree 阶多项式特征矩阵。"""
    return [[x ** p for p in range(degree + 1)] for x in x_vals]


def fit_polynomial_ridge(x_vals, y_vals, degree, lam=0.0):
    """构造多项式特征并求解带 L2 正则化的岭回归正规方程（常数项不施加惩罚）。"""
    phi = poly_features(x_vals, degree)
    n, d = len(phi), degree + 1
    xtx = [[sum(phi[i][r] * phi[i][c] for i in range(n)) for c in range(d)] for r in range(d)]
    for j in range(1, d):
        xtx[j][j] += n * lam
    xty = [sum(phi[i][r] * y_vals[i] for i in range(n)) for r in range(d)]
    return solve_linear_system(xtx, xty)
```

$L_1$ 正则化即最小绝对收缩与选择算子（least absolute shrinkage and selection operator，简称 Lasso，以权重绝对值之和 $\Omega(w) = \|w\|_1 = \sum_{j=1}^d |w_j|$ 诱导稀疏特征选择的正则化方法）。$L_2$ 的向零恢复力 $\lambda w_j$ 随 $w_j \to 0$ 而趋于消失，仅能将无关权重缩至微小非零值；而 $|w_j|$ 在非零点次梯度恒为固定幅值 $\operatorname{sign}(w_j)$，可将微弱冗余特征权重直接推入并停留在精确的 $0$ 处以产出紧凑稀疏模型。从拉格朗日对偶视角看，带惩罚优化等价于在有界可行域 $\Omega(w) \le r$ 内极小化经验损失，最优解落在以无约束解 $\hat{w}_{\text{ERM}}$ 为中心向外扩张的损失椭圆等值线与可行域首次相切处，如图所示。$L_1$ 菱形可行域的四个尖角坐落在坐标轴上，等值线极易先触碰坐标轴顶点使冗余维精确归零；$L_2$ 圆周光滑无棱角，切点通常落在各维均非零处。此外，训练中监测验证集误差并在其触底反弹时及时终止回滚的早停法（early stopping），通过有限步数 $T$ 将可达参数半径限制在 $O(\eta T)$ 内，同样实现了低成本的动态容量约束。

![二维参数空间中菱形可行域与圆形可行域同经验损失椭圆等值线首次相切的几何对比，菱形坐标轴尖角诱导稀疏零解，光滑圆周则令各维权重按比例平滑收缩。](fig/l1_l2_geom.svg){width=92%}

在收束本节之际，还须认清单层线性分类器在原始输入空间上的几何表达上限。任何多分类线性模型的类别分界面 $(w_c - w_k)^\top x + (b_c - b_k) = 0$ 永远只是平直超平面，只能切分出凸半空间决策域。考察二维布尔异或（exclusive OR，简称 XOR，两二值输入相异输出第 $1$ 类、相同输出第 $0$ 类的非线性可分基准）四顶点数据集，主对角线 $(0, 0), (1, 1)$ 属第 $0$ 类，副对角线 $(0, 1), (1, 0)$ 属第 $1$ 类。假若存在直线 $w_1 x_1 + w_2 x_2 + b = 0$ 将四点分开，令第 $0$ 类居负侧、第 $1$ 类居正侧，代入四点必同时满足 $b < 0$ 与 $w_1 + w_2 + b < 0$（相加得 $w_1 + w_2 + 2b < 0$），以及 $w_2 + b > 0$ 与 $w_1 + b > 0$（相加得 $w_1 + w_2 + 2b > 0$），直接导出矛盾，故原始二维空间上任何单层线性分类器的准确率硬上限仅为 75%。

```python
def xor_feature_map(x_pairs, add_interaction=False):
    """保留原始二维特征或附加二次交叉项 x1 * x2 以检验异或数据集的线性可分性。"""
    if not add_interaction:
        return [[x1, x2] for x1, x2 in x_pairs]
    return [[x1, x2, x1 * x2] for x1, x2 in x_pairs]
```

如上方代码所示，一旦手工增补一道二次乘积交叉特征 $\phi(x_1, x_2) = [x_1, x_2, x_1 x_2]^\top$ 将二维异或四顶点抬升至三维空间，原本共面的 $(1, 1)$ 顶点便在第三维坐标上单独翘起至 $(1, 1, 1)^\top$，使线性平面例如 $x_1 + x_2 - 2 x_3 - 0.5 = 0$ 能够轻松隔开两类点集并达成 100% 分类准确率。然而依靠人类专家预先手工枚举交叉基函数的策略在真实高维感知输入面前完全无法扩展，面对一张十万像素（$d = 10^5$）的自然图像，仅枚举全部二阶像素乘积项就会产生约 $5 \times 10^9$ 维特征，三阶交叉项更会膨胀至 $10^{15}$ 量级，无论显存容量还是有限样本统计效率都会彻底失效。突破高维特征组合维数灾难的根本工程出路，是放弃固定死板的手工特征映射 $\phi(x)$，让特征变换本身成为带有可学习权重矩阵并逐层穿插非线性激活函数的多层复合参数网络 $f_\theta(x) = W^{(L)}\sigma(\cdots \sigma(W^{(1)}x + b^{(1)})\cdots) + b^{(L)}$，依托计算图反向传播算法从原始观测数据中端到端自动学习层次化非线性表示，这正是下一小节神经网络与训练所要展开的核心机制。

## 参考来源

| 来源 | 章节或文献 | 核心对应内容 |
| --- | --- | --- |
| Christopher M. Bishop，《Pattern Recognition and Machine Learning》（Springer，2006 年） | 第 1 章、第 3 章与第 4 章 | 多项式拟合过拟合演化、最大似然同均方误差及多分类交叉熵等价推导、岭回归与线性分类几何分析 |
| Trevor Hastie、Robert Tibshirani 与 Jerome Friedman，《The Elements of Statistical Learning》（第 2 版，Springer，2009 年） | 第 2 章、第 3 章与第 7 章 | 期望预测误差的偏差方差分解、$L_1$ 菱形与 $L_2$ 圆形约束几何对比、三集隔离与 $K$ 折交叉验证 |
| Ian Goodfellow、Yoshua Bengio 与 Aaron Courville，《Deep Learning》（MIT Press，2016 年） | 第 1 章、第 5 章与第 6 章 | 从符号主义到深度学习表示学习的演进、经验风险最小化、数值稳定归一化指数平移与异或不可分证明 |
| 卡内基梅隆大学 10-414/714《Deep Learning Systems》（Zico Kolter 与 Tianqi Chen 主讲） | 第 1 讲至第 2 讲 | 监督学习三要素形式化、交叉熵残差梯度推导及小批量矩阵乘法提升并行硬件算术强度的系统分析 |
| Mikhail Belkin、Daniel Hsu、Siyuan Ma 与 Soumik Mandal，《Proceedings of the National Academy of Sciences》（2019 年） | Reconciling Modern Machine-Learning Practice and the Classical Bias-Variance Trade-Off | 插值阈值方差尖峰、高度过参数化双下降曲线及随机梯度下降最小欧氏范数隐式正则化机理 |
