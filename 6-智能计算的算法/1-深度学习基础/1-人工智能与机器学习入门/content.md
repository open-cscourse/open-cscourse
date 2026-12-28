# 人工智能与机器学习入门

在第一篇（第 1 至 4 章）和第 5 章中，我们接触的所有软件程序——从编译器词法分析器、操作系统调度器到图形处理器（graphics processing unit，简称 GPU）并行核函数——都遵循确定性规则编程范式，由程序员预先将求解逻辑拆解为显式的条件分支与循环指令交由硬件忠实执行。这套范式在边界清晰的传统系统软件中高效可靠，但面对自然图像识别、语音转录与自然语言理解等现实感知认知任务时，像素亮度或声波振幅与高层语义之间隔着光照变化、视角遮挡、口音差异与语境歧义等复杂非线性耦合，任何人类专家都难以手工穷举出一套覆盖全部边界情况的显式逻辑规则。作为第 6 章“智能计算的算法”的开篇，本小节阐明如何把计算范式从“人工编写确定性符号规则”转换为“从观测样本数据中通过数值优化自动拟合统计模型”，确立支撑现代深度学习的形式化建模框架、一阶梯度优化机理与未知样本泛化准则。

为避免多义词混淆，本小节下文提及“模型”或“假设”时指带有可调参数向量的参数化数学映射函数，提及“主机”时专指负责协调控制流与内存调度的 CPU 主机，提及“加速器”时则指承担高吞吐张量运算的 GPU 或第 7 章介绍的专用人工智能芯片。本小节沿“确立学习范式—求解线性模型—保障未知泛化”的三步脉络推进，整体逻辑结构如下图所示。

![本小节的逻辑结构导图。从高维感知规律难以人工穷举为显式规则的矛盾出发，依次确立机器学习任务分类与经验风险最小化框架，推导线性模型损失函数与小批量随机梯度下降，并剖析偏差方差权衡、正则化约束及单层线性边界的表达局限。](fig/roadmap.svg){width=94%}

全节第一部分将梳理人工智能从早期符号主义专家系统到统计机器学习再到深度学习表示学习的演进脉络，说明数据、算法与算力三要素的协同关系及模型演化对底层计算系统的硬件诉求，界定监督学习、无监督与自监督学习、强化学习三类基本任务框架，并给出特征空间、假设空间、损失函数与经验风险最小化的数学形式化表示。

第二部分将把监督学习三要素落实到基础的线性参数化模型上，依次推导线性回归均方误差、感知机误分类更新以及多分类逻辑回归（Softmax 回归）的交叉熵损失，证明最大条件对数似然估计与最小化交叉熵损失的严格等价性；随后分析闭式正规方程在大样本高维场景下的 $O(d^3)$ 矩阵求逆瓶颈，推导全批量、单样本随机与小批量随机梯度下降的更新公式、学习率收敛条件以及小批量矩阵化对并行硬件算术强度的提升作用。

第三部分将围绕有限训练集拟合与未知测试集泛化之间的核心矛盾展开，借助多项式特征映射展示欠拟合与过拟合现象，推导期望测试均方误差的偏差—方差分解公式，确立训练—验证—测试三集物理隔离与 $K$ 折交叉验证规范，对比 $L_2$ 权重衰减（岭回归）、$L_1$ 稀疏正则（Lasso）、早停法与过参数化隐式正则控制模型有效容量的机理，最后证明单层线性超平面在异或等非线性可分问题上的表达上限，自然引出 6.1.2 的多层神经网络。

读完本小节，读者应当能够阐明传统符号规则编程与机器学习经验风险最小化范式的本质区别，并区分监督学习、无监督与自监督学习及强化学习的信号来源；能够推导多分类对数似然最大化与交叉熵损失最小化的等价性及解析梯度，解释正规方程的 $O(d^3)$ 求逆瓶颈、小批量随机梯度下降的矩阵向量化优势与学习率收敛上界；能够推导期望测试误差的偏差—方差分解，运用三集划分与交叉验证遴选超参数，解释 $L_1$ 与 $L_2$ 正则化在诱导稀疏性与抑制权重震荡上的几何差异，并证明单层线性分类器无法完美求解异或问题的原因（正文末尾附有简明参考解答，供学完对照自检）。

## 人工智能演进与机器学习任务范式

人工智能（artificial intelligence，简称 AI）泛指让计算机系统展现出感知环境、推理决策、理解语言或生成内容等智能行为的科学与工程学科。回顾七十余年的发展史，技术主线经历了两次根本性的范式跃迁，形成了“人工智能包含机器学习、机器学习包含深度学习”的三层同心递进关系。

早期符号主义人工智能与专家系统（20 世纪 50 至 80 年代）试图由领域专家手工提炼成千上万条形式逻辑规则存入知识库，依靠符号推理机完成演绎求解。该路线在棋类残局或窄领域结构化问答中取得过局部成果，却在面对真实物理世界的原始图像与语音输入时受困于“知识获取瓶颈”，因为人类很难用像素亮度不等式写出日常物体的充要逻辑定义。自 20 世纪 90 年代成为主流的统计机器学习（machine learning，简称 ML）放弃了人工手写判别分支的做法，转而收集观测样本数据并选定参数化统计函数族，依靠数值优化自动拟合数据背后的统计规律[^samuel-ml]；不过传统机器学习仍高度依赖专家预先手工设计特征提取器（feature engineering），如图像边缘方向直方图或语音倒谱系数。2010 年前后崛起的深度学习（deep learning，简称 DL）则将特征提取器一并纳入多层可微参数化网络中，直接从原始像素、音频波形或离散词元（token）出发，端到端（end-to-end）地联合学习从底层局部纹理到高层抽象语义的层次化表示（representation learning）。传统符号规则编程与机器学习数据驱动范式的系统架构对照如下图所示。

[^samuel-ml]: 机器学习先驱 Arthur Samuel 在 1959 年研制西洋跳棋自博弈程序时给出了经典界定，指出机器学习旨在研究如何在无需人类针对每个具体分支做显式编程的前提下，赋予计算机从经验数据中自动改进任务表现的机制。

![传统符号规则编程范式与机器学习经验风险最小化闭环的架构对照示意图。传统编程以数据加人工显式规则输入确定性执行引擎产生结果；机器学习以观测样本集驱动参数化假设空间中的梯度迭代寻优，产出能够泛化到未知测试样本的模型参数。](fig/paradigm_erm.svg){width=94%}

从计算机系统视角看，现代智能计算的演进建立在数据（data）、算法（algorithm）与算力（compute）三要素的紧密耦合之上，模型结构的演化直接决定了第 5、7、8 章所讨论的软硬件系统架构形态。按输入拓扑与核心算子特征划分，典型模型可归为四类，第一类是面向结构化表格的线性模型与决策树模型，参数量较小，主要受限于向量内积或不规则分支访存；第二类是面向二维图像与时空网格的卷积神经网络（见 6.1.4），依托滑动窗口局部权重共享复用参数，核心负载为高算术强度的分块卷积与通用矩阵乘法；第三类是面向序列与关系网的循环神经网络及图神经网络（见 6.1.5），分别受限于时间步串行依赖与超大稀疏嵌入表随机访存带宽；第四类是主导当今大语言模型与多模态基础模型的 Transformer 自注意力架构（见 6.2），它将序列交互改造为高度并行的稠密矩阵乘法与长序列片上归约，参数规模扩展至百亿乃至万亿量级，直接驱动硬件从通用多核 CPU 演进为配备专用张量核心（见 5.3.3 与 7.1）、高带宽显存以及多机多卡高速互连网络（见 8.1）的集群系统。

按照训练阶段所能获取的引导信号形态，机器学习任务分为三大基本框架。

1. **监督学习（supervised learning）**，训练集由成对的输入特征与真实目标标签 $(x, y)$ 组成，旨在学习从输入到标签的预测映射。标签 $y$ 取连续实数（如预测房价或数据中心功耗）时称为**回归（regression）**；标签 $y$ 取有限离散类别（如医学影像良恶性判别或手写数字识别）时称为**分类（classification）**。
2. **无监督学习与自监督学习（unsupervised and self-supervised learning）**，训练数据仅含未标注的观测样本 $x$。经典无监督学习致力于发掘数据的内在几何或分布结构，涵盖聚类、降维与概率密度生成建模（见 6.1.6）。**自监督学习**则是支撑当代大模型预训练（见 6.2.2）的核心范式，它直接从海量无标注原始数据内部自动构造预测目标（例如遮盖句子末尾词元让模型根据上文预测，或遮挡局部图像块让模型补全），无需人工标注即可将万亿词元规模的语料转化为监督信号。
3. **强化学习（reinforcement learning，简称 RL）**，学习主体智能体（agent）缺少逐样本给定的标准标签，它在动态环境中持续观测状态（state）、执行动作（action），根据环境状态转移与可能高度延迟的标量奖励（reward）调整动作策略（policy），以最大化长期累积期望回报，广泛应用于机器人控制与 6.2.5 大模型偏好对齐后训练。

## 特征空间、假设类与经验风险最小化

求解监督学习问题的第一步，是将“从样本中拟合规律”形式化为精确的数学优化问题，该框架由数据分布与**假设空间（模型）**、**损失函数**、**优化算法**三要素共同组成。

设每个样本的输入表示为 $d$ 维实向量 $x = [x_1, \dots, x_d]^\top \in \mathcal{X} \subseteq \mathbb{R}^d$，其中 $\mathcal{X}$ 称为**输入特征空间（feature space）**，分量 $x_j$ 称为特征；输出标签集合记为 $\mathcal{Y}$。统计学习假设观测数据遵循某个未知的真实联合概率分布 $P(X, Y)$，手头收集到的 $N$ 个训练样本

$$\mathcal{D}_{\text{train}} = \big\{(x^{(1)}, y^{(1)}), (x^{(2)}, y^{(2)}), \dots, (x^{(N)}, y^{(N)})\big\}$$

是从 $P(X, Y)$ 中**独立同分布（independent and identically distributed，简称 i.i.d.）**随机抽取的观测集（上标 $(i)$ 标识样本序号，下标标识特征分量）。独立同分布意味着历史训练样本与未来上线面临的未知测试样本服从同一统计规律，构成了从有限样本向未知样本泛化的统计前提。

第一要素**假设空间（hypothesis space，又称假设类）** $\mathcal{H}$ 预先限定了一族由连续参数向量 $\theta \in \Theta \subseteq \mathbb{R}^p$ 索引的参数化映射函数

$$\mathcal{H} = \big\{f_\theta : \mathcal{X} \to \hat{\mathcal{Y}} \;\big|\; \theta \in \Theta\big\}$$

选定模型结构后，搜索最优函数便化归为在参数空间 $\Theta$ 中寻找最优参数向量 $\theta$。第二要素**损失函数（loss function）** $\ell(\hat{y}, y) \ge 0$ 定量刻画单样本预测值 $\hat{y} = f_\theta(x)$ 偏离真实标签 $y$ 的代价。模型在真实分布 $P(X, Y)$ 所有可能样本上的平均预期损失称为**期望风险（expected risk，又称泛化误差）**

$$R(\theta) = \mathbb{E}_{(x, y) \sim P}\big[\ell(f_\theta(x), y)\big]$$

由于真实分布 $P(X, Y)$ 不可直接观测，算法无法直接计算 $R(\theta)$，转而依据大数定律计算模型在有限训练集 $\mathcal{D}_{\text{train}}$ 上的算术平均损失，称为**经验风险（empirical risk）** $\hat{R}(\theta) = \frac{1}{N} \sum_{i=1}^N \ell(f_\theta(x^{(i)}), y^{(i)})$。第三要素即围绕经验风险实施数值寻优，在参数空间中极小化训练集经验风险的准则称为**经验风险最小化（empirical risk minimization，简称 ERM）**[^vapnik-erm]，形式化表示为

$$\hat{\theta}_{\text{ERM}} = \underset{\theta \in \Theta}{\arg\min}\; \hat{R}(\theta) = \underset{\theta \in \Theta}{\arg\min}\; \frac{1}{N} \sum_{i=1}^{N} \ell\big(f_\theta(x^{(i)}), y^{(i)}\big)$$

[^vapnik-erm]: 经验风险最小化与结构风险最小化的统计学习理论由 Vladimir Vapnik 与 Alexey Chervonenkis 建立，给出了有限样本经验风险一致收敛到真实期望风险的假设空间容量条件。

## 线性回归、感知机与多分类交叉熵损失

我们将假设空间具体化为最基础的**线性模型（linear model）**，它通过权重向量 $w \in \mathbb{R}^d$ 与标量偏置 $b \in \mathbb{R}$ 计算输入特征的仿射组合 $f_{w, b}(x) = w^\top x + b = \sum_{j=1}^d w_j x_j + b$（若在特征头部拼接常数 $1$ 组成增广向量 $\tilde{x} = [1, x^\top]^\top$、将偏置并入 $\tilde{w} = [b, w^\top]^\top$，则可简记为内积 $\tilde{w}^\top \tilde{x}$）。针对连续回归、硬阈值二分类与多类别概率分类选配不同输出映射与损失函数，可得到三类基石模型。

面向连续实数目标 $y \in \mathbb{R}$ 的**线性回归（linear regression）**直接输出 $\hat{y} = w^\top x + b$，并采用**均方误差（mean squared error，简称 MSE）**作为经验风险（习惯乘上因子 $\frac{1}{2}$ 以便求导约去系数 $2$）

$$\hat{R}_{\text{MSE}}(w, b) = \frac{1}{2N} \sum_{i=1}^{N} \big(w^\top x^{(i)} + b - y^{(i)}\big)^2$$

均方误差可以从概率统计的**最大似然估计（maximum likelihood estimation，简称 MLE）**严格导出。假设观测目标由真实线性规律叠加均值为 $0$、方差为 $\sigma^2$ 的独立高斯噪声 $\epsilon \sim \mathcal{N}(0, \sigma^2)$ 生成，单样本条件密度为 $p(y^{(i)} \mid x^{(i)}; w, b) = (2\pi\sigma^2)^{-1/2} \exp(-(y^{(i)} - w^\top x^{(i)} - b)^2 / (2\sigma^2))$。对独立样本集连乘似然取自然对数并添负号除以 $N$，舍去与 $(w, b)$ 无关的常数项与正缩放因子 $\frac{1}{\sigma^2}$ 后，最大化高斯条件对数似然与最小化均方误差完全等价。

面向二分类离散标签 $y \in \{-1, +1\}$ 的**感知机（perceptron）**（Frank Rosenblatt 于 1957 年提出）在线性打分外侧施加阶跃符号函数 $\hat{y} = \operatorname{sign}(w^\top x + b)$，几何上用超平面 $w^\top x + b = 0$ 切分正负半空间。由于阶跃函数在原点跳变且其余处处导数为零，无法直接对分类错误率做梯度下降，感知机改用折页式误分类损失 $\ell_{\text{perc}}(z, y) = \max(0, -y z)$，遇到误分类样本 $y^{(i)}(w^\top x^{(i)} + b) \le 0$ 时按 $w \leftarrow w + \eta y^{(i)} x^{(i)}, b \leftarrow b + \eta y^{(i)}$ 修正超平面。感知机在数据严格线性可分时保证有限步收敛，但在含噪不可分数据上会持续震荡，且对已分对样本梯度恒为零，无法输出平滑可微的类别置信概率。

现代分类任务普遍采用平滑可微的**多分类逻辑回归（multinomial logistic regression，通称 Softmax 回归）**。设共有 $C$ 个互斥类别 $y \in \{0, 1, \dots, C - 1\}$，模型参数由权重矩阵 $W = [w_0, \dots, w_{C-1}] \in \mathbb{R}^{d \times C}$ 与偏置向量 $b \in \mathbb{R}^C$ 构成。输入 $x$ 先经仿射变换算出 $C$ 维未归一化原始得分向量 $z = W^\top x + b \in \mathbb{R}^C$（通称 **logits**），再经 **Softmax 函数**映射为各项为正且总和为 $1$ 的类别概率分布（当 $C = 2$ 时即退化为二分类 Sigmoid 函数 $\sigma(z_1 - z_0) = (1 + e^{-(z_1 - z_0)})^{-1}$）。在计算机系统实现中，为防止第 2.1.2 小节介绍的 IEEE 754 浮点数在计算大得分（如 $z_c = 1000$）时发生指数上溢 `inf` 并引发 `inf / inf` 非数故障，必须在分子分母指数内同步减去样本最大得分 $m = \max_k z_k$

$$p_c(x; W, b) = \operatorname{Softmax}(z)_c = \frac{\exp(z_c)}{\sum_{k=0}^{C-1} \exp(z_k)} = \frac{\exp(z_c - m)}{\sum_{k=0}^{C-1} \exp(z_k - m)}$$

下面完整推导**最大化条件对数似然与最小化多分类交叉熵损失（cross-entropy loss）的等价关系**。将样本 $i$ 的真实类别 $y^{(i)}$ 编码为长度为 $C$ 的**独热向量（one-hot vector）** $q^{(i)} \in \{0, 1\}^C$（仅真实类别分量 $q^{(i)}_{y^{(i)}} = 1$，其余分量为 $0$），记模型预测分布为 $p^{(i)} = \operatorname{Softmax}(z^{(i)})$，利用幂等式可将单样本真实类别的条件概率统一写作 $P(Y = y^{(i)} \mid X = x^{(i)}; W, b) = p^{(i)}_{y^{(i)}} = \prod_{c=0}^{C-1} (p^{(i)}_c)^{q^{(i)}_c}$。对全部 $N$ 个独立样本的联合条件似然取自然对数、除以 $N$ 并取负号，最大化平均对数似然即等价转化为最小化平均负对数似然

$$\hat{R}_{\text{CE}}(W, b) = -\frac{1}{N} \ln \prod_{i=1}^{N} \prod_{c=0}^{C-1} \big(p^{(i)}_c\big)^{q^{(i)}_c} = -\frac{1}{N} \sum_{i=1}^{N} \sum_{c=0}^{C-1} q^{(i)}_c \ln p^{(i)}_c = -\frac{1}{N} \sum_{i=1}^{N} \ln p^{(i)}_{y^{(i)}}$$

上式中间项 $-\sum_{c=0}^{C-1} q^{(i)}_c \ln p^{(i)}_c$ 恰为信息论中真实分布 $q^{(i)}$ 与预测分布 $p^{(i)}$ 的交叉熵 $H(q^{(i)}, p^{(i)})$（因独热分布自身熵 $H(q^{(i)}) = 0$，它也精确等于两分布间的 KL 散度 $D_{\text{KL}}(q^{(i)} \| p^{(i)})$）。将 Softmax 定义代入单样本交叉熵 $\ell_{\text{CE}}(z^{(i)}, y^{(i)}) = -z^{(i)}_{y^{(i)}} + \ln \sum_{k=0}^{C-1} \exp(z^{(i)}_k)$ 并对任意第 $c$ 维得分 $z^{(i)}_c$ 求偏导，指数与对数相互抵消，化简为极简的概率残差

$$\frac{\partial \ell_{\text{CE}}}{\partial z^{(i)}_c} = p^{(i)}_c - q^{(i)}_c$$

再由链式法则乘上输入向量 $x^{(i)}$，即得小批量样本上关于权重矩阵 $W$ 与偏置 $b$ 的解析梯度。此处给出纯 Python 标准库编写的教学示意实现（完整代码与中心有限差分数值梯度检验见配套仓库本小节目录下的 `code/ml_intro.py` 与 `code/test.py`，实测解析梯度与微扰 $\epsilon = 10^{-6}$ 中心有限差分梯度的最大绝对误差仅为 $2.18 \times 10^{-10}$）。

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

## 正规方程瓶颈与小批量随机梯度下降

确立目标函数 $\hat{R}(\theta)$ 后，若尝试沿用微积分令梯度为零求解析闭合解，在线性回归矩阵形式 $\hat{R}_{\text{MSE}}(w) = \frac{1}{2N}\|X w - y\|_2^2$（其中设计矩阵 $X \in \mathbb{R}^{N \times d}$，标签向量 $y \in \mathbb{R}^N$）下虽能导出著名的**正规方程（normal equation）**

$$\nabla_w \hat{R}_{\text{MSE}}(w) = \frac{1}{N} X^\top (X w - y) = 0 \quad \Longrightarrow \quad w^\star = (X^\top X)^{-1} X^\top y$$

但这条闭式解析路线在大规模机器学习与深度学习系统中面临三重根本瓶颈。第一，稍微更换为 Softmax 交叉熵或深层非线性网络后，$\nabla \hat{R}(\theta) = 0$ 即成为无有限步解析解的超越方程组；第二，构造 $d \times d$ 格拉姆矩阵 $X^\top X$ 需 $O(N d^2)$ 次乘加与 $O(d^2)$ 内存（当 $d = 10^5$ 时单精度矩阵即占 $40\text{ GB}$），对其求逆或做矩阵分解的计算复杂度更严格高达 **$O(d^3)$**，面对亿级参数网络完全不可计算；第三，当 $N < d$ 或特征共线时 $X^\top X$ 秩亏奇异，直接求逆会在数值上崩溃。

因此，现代智能计算普遍采用存储开销仅为 $O(d)$ 的**一阶梯度迭代优化**。按每步估算梯度所采样的样本规模，分为三种模式。**全批量梯度下降（batch gradient descent）**每步遍历全部 $N$ 个样本按 $\theta_{t+1} = \theta_t - \eta \nabla \hat{R}(\theta_t)$ 更新（$\eta > 0$ 为学习率步长），方向精确但面对百万级冗余样本集时单步耗时 $O(N d)$ 过于迟缓。**单样本随机梯度下降（stochastic gradient descent，简称 SGD）**每步均匀随机抽取单个样本 $i_t$ 按 $\theta_{t+1} = \theta_t - \eta \nabla \ell(f_{\theta_t}(x^{(i_t)}), y^{(i_t)})$ 更新，虽然梯度的数学期望无偏等于真实全批量梯度且单步仅需 $O(d)$ 运算，但单样本梯度方差 $\sigma_g^2$ 巨大，更重要的是单样本前向计算 $W^\top x$ 属于算术强度仅 $O(1)$ 的矩阵乘向量（GEMV）操作，权重从片外显存搬入处理器后仅乘加一次即被丢弃，完全受限于显存带宽（见 5.2.3 Roofline 模型）。

工业界通用的工程方案是**小批量随机梯度下降（mini-batch SGD）**，每轮遍历（epoch）先随机打乱样本下标，再以批大小 $B$（如 $32$ 至 $512$，满足 $1 < B \ll N$）切分无放回子集 $\mathcal{B}_t$ 执行更新

$$\theta_{t+1} = \theta_t - \frac{\eta}{B} \sum_{i \in \mathcal{B}_t} \nabla_\theta \ell\big(f_{\theta_t}(x^{(i)}), y^{(i)}\big)$$

小批量机制兼具统计与系统双重优势。统计上，批内均值将随机梯度方差按 $\sigma_g^2 / B$ 缩减，同时保留适度噪声帮助非凸优化跳出鞍点；计算系统上，将 $B$ 个样本按行堆叠为小批量矩阵 $X_{\mathcal{B}} \in \mathbb{R}^{B \times d}$ 后，前向得分计算 $Z_{\mathcal{B}} = X_{\mathcal{B}} W$ 与反向权重梯度计算 $X_{\mathcal{B}}^\top (P_{\mathcal{B}} - Q_{\mathcal{B}}) / B$ 双双转化为规整的稠密**矩阵乘矩阵（GEMM）**运算，权重读入片上缓存后可被批内 $B$ 个样本复用，算术强度提升 $O(B)$ 倍，充分释放 CPU 宽向量单元与 GPU 张量核心的并行吞吐率。配套仓库 `code/ml_intro.py` 中的训练循环示意实现如下所示。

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

学习率步长 $\eta$ 的选取直接决定迭代收敛性。设目标函数梯度满足利普希茨常数（即最大曲率上界）为 $L$ 的平滑条件 $\|\nabla \hat{R}(u) - \nabla \hat{R}(v)\|_2 \le L \|u - v\|_2$（对二次损失 $L$ 即为海森矩阵最大特征值 $\lambda_{\max}$），由平滑下降引理可得单步全批量更新上界

$$\hat{R}(\theta_{t+1}) \le \hat{R}(\theta_t) - \eta\!\left(1 - \frac{L \eta}{2}\right) \|\nabla \hat{R}(\theta_t)\|_2^2$$

保证单步严格下降要求 $0 < \eta < 2 / L$（对精确二次目标，特征分解下各分量每步收缩因子 $|1 - \eta \lambda_k| < 1$ 给出充要收敛条件 $0 < \eta < 2 / \lambda_{\max}$，单步最大保证下降对应 $\eta = 1/L$）。不同步长与曲率条件数 $\kappa = \lambda_{\max}/\lambda_{\min}$ 下的等高线轨迹对比如下图所示。

![三种学习率步长在二维二次损失椭圆等高线上的梯度下降轨迹对比示意图。步长远小于 $1/L$ 时单调收敛但极度迟缓；步长接近 $1/L$ 时快速稳定落入极小点 $\theta^\star$；步长超过临界上界 $2/\lambda_{\max}$ 时沿短轴陡坡反复超调发散。](fig/gd_contours.svg){width=94%}

当各特征量纲悬殊导致条件数 $\kappa = \lambda_{\max}/\lambda_{\min} \gg 1$ 时，为避免短轴陡坡方向超调发散，$\eta$ 被限制在 $2/\lambda_{\max}$ 以内，致使长轴缓坡方向每步仅推进 $O(1/\kappa)$ 并产生低效锯齿折返（这正是输入特征标准化预处理以及 6.1.3 引入动量与自适应优化器的核心动机）。此外，恒定学习率的小批量 SGD 受采样方差影响最终会在极小点周围半径正比于 $\eta \sigma_g^2 / B$ 的噪声球内徘徊，工程训练中后期通常配合余弦或阶梯学习率衰减调度以实现精细收敛。

## 泛化误差、偏差方差分解与数据划分

线性模型 $f_w(x) = w^\top x$ 所谓“线性”是指输出关于可调参数 $w$ 呈线性关系。若预先借助非线性**特征映射（feature mapping）** $\phi : \mathbb{R}^d \to \mathbb{R}^p$ 将原始输入变换为高维特征向量 $\phi(x)$ 再计算内积 $f_w(x) = w^\top \phi(x)$，模型关于参数 $w$ 仍保持凸线性结构，关于原始输入 $x$ 则能够拟合弯曲曲线。

以区间 $[-1, 1]$ 上含噪正弦波 $y = \sin(\pi x) + \epsilon$（仅含 $N = 10$ 个训练采样点）的 $M$ 阶多项式回归 $\phi(x) = [1, x, x^2, \dots, x^M]^\top$ 为例，阶数 $M$ 直接控制假设空间的**模型容量（model capacity）**，呈现两种典型失配。当阶数过低（如 $M = 1$ 直线）时，假设空间表达范围过窄，在训练集与测试集上均产生较大误差（`code/test.py` 实测测试均方误差为 `0.236`），称为**欠拟合（underfitting）**。当阶数过高（如无约束的 $M = 9$）时，$10$ 个自由参数足以精确插值穿过全部 $10$ 个含噪训练点，训练误差降至 $10^{-10}$ 以下，但为强行迎合随机噪声，各阶权重剧烈正负抵消膨胀（权重二范数飙升至 `1427.2`），曲线在采样点之间猛烈震荡，独立测试集均方误差暴涨至 `5898.7`！这种死记硬背训练集局部噪声而丧失未知样本预测准确性的现象称为**过拟合（overfitting）**，测试风险与训练风险之差称为**泛化间隔（generalization gap）**。

**偏差—方差分解（bias-variance decomposition）**从数学上揭示了模型容量影响未知测试误差的内在机理。设真实标签满足 $y = f^\star(x) + \epsilon$，其中无噪真值 $f^\star(x) = \mathbb{E}[y \mid x]$，独立观测噪声满足 $\mathbb{E}[\epsilon] = 0$ 且 $\operatorname{Var}(\epsilon) = \sigma^2$。将规模为 $N$ 的随机训练集 $\mathcal{D} \sim P^N$ 上学出的预测函数记为 $\hat{f}_{\mathcal{D}}(x)$，并记其在无穷多次独立训练集抽样下的平均预测为 $\bar{f}(x) = \mathbb{E}_{\mathcal{D}}[\hat{f}_{\mathcal{D}}(x)]$。在固定测试点 $x$ 处展开平方预测误差 $(y - f^\star(x) + f^\star(x) - \bar{f}(x) + \bar{f}(x) - \hat{f}_{\mathcal{D}}(x))^2$ 并对 $\mathcal{D}$ 与测试噪声同时取期望，由于测试噪声 $\epsilon = y - f^\star(x)$ 独立于 $\mathcal{D}$ 且均值为零，同时 $\mathbb{E}_{\mathcal{D}}[\bar{f}(x) - \hat{f}_{\mathcal{D}}(x)] = 0$，所有交叉乘积项期望全部精确为零，从而得到三项非负分解

$$\mathbb{E}_{\mathcal{D}, y}\Big[\big(y - \hat{f}_{\mathcal{D}}(x)\big)^2\Big] = \underbrace{\big(\bar{f}(x) - f^\star(x)\big)^2}_{\text{偏差平方 }\operatorname{Bias}^2} + \underbrace{\mathbb{E}_{\mathcal{D}}\Big[\big(\hat{f}_{\mathcal{D}}(x) - \bar{f}(x)\big)^2\Big]}_{\text{方差 }\operatorname{Var}} + \underbrace{\sigma^2}_{\text{不可约噪声}}$$

其中**偏差平方**度量平均模型偏离真实规律的系统性拟合不足（低容量欠拟合模型的偏差极大）；**方差**度量模型对特定训练集抽样扰动的敏感摆动幅度（高容量无约束过拟合模型的方差极大）；**不可约噪声** $\sigma^2$ 则由数据固有随机性决定，构成任何预测器的误差理论下界。随着容量提升，偏差单调递减而方差单调递增，二者叠加形成了经典的 U 形期望测试误差曲线，如下图所示。

![模型有效容量对训练误差与测试误差的变化趋势、偏差—方差数学分解及数据集三集隔离规范示意图。随着容量增大，偏差单调下降而方差单调上升，使期望测试误差呈现先降后升的 U 形曲线；工程评估须严格隔离训练集、验证集与测试集。](fig/bias_variance.svg){width=94%}

由于训练误差无法反映泛化好坏，而直接依据测试集表现挑选阶数 $M$、学习率 $\eta$ 或正则系数 $\lambda$ 等**超参数（hyperparameter）**又会使测试集统计波动信息反向泄露（data leakage）进模型配置，导致汇报指标虚高，工程实践必须严格执行**训练集—验证集—测试集三集物理隔离**。训练集专门用于梯度下降更新参数 $\theta$，验证集专门用于横向比对并遴选超参数及终止时机，测试集全程封存，仅在研发彻底定型后单次盲测（时序或同源用户数据还须按时间轴或分组隔离切分）。当标注数据总量较少时，应在开发池内采用 **$K$ 折交叉验证（$K$-fold cross-validation，常取 $K = 5$ 或 $10$）**，将开发池均分为 $K$ 折并轮换留出其中一折作验证、其余 $K - 1$ 折作训练，取 $K$ 轮平均验证误差遴选最优超参数后再重训最终模型，配套仓库 `code/ml_intro.py` 的实现如下所示。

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

## 显式正则化、隐式正则与线性边界局限

相比生硬削减特征阶数，更灵活的泛化控制策略是保留充足的特征表达空间，同时在目标函数中添加参数复杂度惩罚项 $\Omega(w)$，求解结构风险最小化目标 $J(w, b) = \hat{R}(w, b) + \lambda \Omega(w)$（超参数 $\lambda \ge 0$ 控制惩罚强度，通常只惩罚斜率权重 $w_1, \dots, w_d$ 而不惩罚截距 $b$ 以保持平移不变性），这一机制统称为**正则化（regularization）**。

**$L_2$ 正则化（线性回归中称岭回归 ridge regression，梯度优化中通称权重衰减 weight decay）**[^tikhonov-ridge]取 $\Omega(w) = \frac{1}{2}\|w\|_2^2 = \frac{1}{2}\sum_{j=1}^d w_j^2$。在线性回归正规方程中，它在格拉姆矩阵对角线上垫高正阻尼项 $N\lambda$，使解变为 $w_{\text{ridge}} = (X^\top X + N\lambda I)^{-1} X^\top y$，令所有特征值抬升至 $N\lambda$ 以上，消除了 $d > N$ 或共线导致的奇异性并大幅降低条件数；在梯度下降中，更新式化为 $w_{t+1} = (1 - \eta \lambda) w_t - \eta \nabla_w \hat{R}(w_t)$，每步先将权重按比例乘性收缩 $(1 - \eta\lambda)$。在 `code/test.py` 的九阶多项式实验中，施加 $\lambda = 0.01$ 的岭回归即可将斜率二范数从 `1427.2` 压至 `2.61`，测试均方误差从 `5898.7` 降至 `0.031`，示意实现如下所示。

[^tikhonov-ridge]: 病态线性问题对角线加正阻尼项的思想由 Andrey Tikhonov 于 1943 年提出，Arthur Hoerl 与 Robert Kennard 于 1970 年将其系统引入多元统计回归并命名为岭回归。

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

**$L_1$ 正则化（通称 Lasso，最小绝对收缩与选择算子）**改取绝对值之和 $\Omega(w) = \|w\|_1 = \sum_{j=1}^d |w_j|$。不同于 $L_2$ 仅将无关权重缩至微小非零值（因 $w_j \to 0$ 时 $L_2$ 向零拉力 $\eta\lambda w_j$ 趋于消失），$|w_j|$ 在非零点次梯度为恒定符号 $\operatorname{sign}(w_j)$，能将微弱无关特征权重直接推入并锁定在精确的 $0$ 处，自动产出紧凑易读的**稀疏模型（sparse model）**。从拉格朗日对偶视角看，带惩罚目标等价于在有界可行域 $\Omega(w) \le r$ 内极小化原始经验损失，最优解出现在从无约束极小点 $\hat{w}_{\text{ERM}}$ 向外扩张的损失椭圆等值线与可行域首次相切处，几何对比如图所示。

![二维参数空间中 $L_1$ 菱形可行域与 $L_2$ 圆形可行域同经验损失椭圆等值线首次相切位置的几何对比示意图。$L_1$ 可行域尖角位于坐标轴上，等值线极易先触碰坐标轴顶点使冗余维权重精确归零；$L_2$ 圆周光滑无尖角，切点通常落在各维均非零处。](fig/l1_l2_geom.svg){width=94%}

除显式惩罚项外，训练动态本身还提供两类重要容量控制机制。其一是**早停法（early stopping）**，从微小初始化出发迭代训练并在独立验证集误差触底反弹时立即停止回滚，有限步数 $T$ 将可达参数半径限制在 $O(\eta T)$ 内，起到近似 $L_2$ 正则的约束效果。其二是**过参数化与隐式正则化（overparameterization and implicit regularization）**，现代深度网络参数量远超样本数（$p \gg N$），存在无穷多组零训练误差插值解；从微小初值运行的随机梯度下降由于更新量始终张成在样本特征子空间内，会自动挑出欧氏范数 $\|w\|_2$ 最小的最平滑插值解，使测试误差在越过 $p \approx N$ 插值尖峰后重新稳步下降（双下降现象），解释了深度过参数化模型优异的泛化表现。

在本小节最后，还须认清单层纯线性分类器在原始特征空间上的根本几何局限。任何单层线性分类器的类别分界面 $(w_{c_1} - w_{c_2})^\top x + (b_{c_1} - b_{c_2}) = 0$ 永远只是单个平直的 $(d - 1)$ 维超平面，只能将空间切为两个凸半空间。以经典的二维布尔**异或（exclusive OR，简称 XOR）**四顶点数据集为例，主对角线 $(0, 0), (1, 1)$ 属第 $0$ 类，副对角线 $(0, 1), (1, 0)$ 属第 $1$ 类。假若存在直线 $w_1 x_1 + w_2 x_2 + b = 0$ 将四点完全分开，令第 $0$ 类得分小于零、第 $1$ 类得分大于零，必同时有 $b < 0$ 与 $w_1 + w_2 + b < 0$（两式相加得 $w_1 + w_2 + 2b < 0$），以及 $w_2 + b > 0$ 与 $w_1 + b > 0$（两式相加得 $w_1 + w_2 + 2b > 0$），产生直接矛盾！故任何原始二维特征上的线性分类器在异或集上最多判对 $3$ 点，准确率硬上限为 **$75\%$**。虽然人工添加二次交叉项 $\phi(x_1, x_2) = [x_1, x_2, x_1 x_2]^\top$ 能将二维异或抬升至三维实现 $100\%$ 线性可分（见下方 `code/ml_intro.py` 示意代码），但面对 $10^5$ 像素的高维图像，手工枚举二阶与三阶交叉特征会触发 $O(d^2)$ 至 $O(d^3)$ 的组合维数灾难。突破这一瓶颈的根本出路，正是让特征变换本身成为带可学习参数的多层可微非线性网络，通过端到端训练自动提取层次化表示——这便是下一小节 6.1.2“神经网络与训练”的核心主题。

```python
def xor_feature_map(x_pairs, add_interaction=False):
    """保留原始二维特征或附加二次交叉项 x1 * x2 以检验异或数据集的线性可分性。"""
    if not add_interaction:
        return [[x1, x2] for x1, x2 in x_pairs]
    return [[x1, x2, x1 * x2] for x1, x2 in x_pairs]
```

## 本节核心问题参考解答

对应开篇学习目标中的四组核心问题，下面给出简明参考解答，供学完本小节后对照自检。

关于传统符号规则编程与机器学习范式的差异及三类任务框架，传统编程要求人类开发者预先将输入到输出的映射手工拆解为确定性显式逻辑规则，难以应对高维含噪感知输入；机器学习选定由参数 $\theta$ 索引的假设空间 $\mathcal{H} = \{f_\theta\}$ 与损失函数 $\ell$，因真实分布 $P(X, Y)$ 未知而通过最小化有限独立同分布训练集上的平均经验风险 $\hat{R}(\theta) = \frac{1}{N}\sum_{i=1}^N \ell(f_\theta(x^{(i)}), y^{(i)})$ 自动求解参数。监督学习依赖成对的输入与真实标签 $(x, y)$；无监督学习从无标签数据 $x$ 中挖掘聚类或分布结构，自监督学习则从无标注原始序列或图像内部自动构造遮盖预测目标；强化学习通过智能体与环境交互获取延迟标量奖励以优化长期累积回报策略。

关于多分类对数似然与交叉熵等价性、正规方程瓶颈及小批量梯度下降，将真实类别表示为独热向量 $q^{(i)}$、经减最大值防上溢平移的 Softmax 预测分布记为 $p^{(i)}$，独立样本集的条件对数似然取负除以 $N$ 后精确等于经验交叉熵损失 $-\frac{1}{N}\sum_{i=1}^N \sum_{c=0}^{C-1} q^{(i)}_c \ln p^{(i)}_c$，其对原始得分 $z^{(i)}$ 的梯度化简为 $(p^{(i)} - q^{(i)})$。闭式正规方程对非二次损失无解析解，且构造与求逆 $d \times d$ 矩阵 $X^\top X$ 需消耗 $O(d^2)$ 内存与 $O(N d^2 + d^3)$ 运算，在高维大模型上不可行。小批量随机梯度下降每步抽样 $B$ 个样本，既按 $1/B$ 缩减梯度方差并免除全批量扫描冗余样本的延迟，又将零散矩阵乘向量聚合成高算术强度的稠密矩阵乘矩阵运算以喂饱并行硬件；在曲率上界为 $L$（或海森最大特征值 $\lambda_{\max}$）的凸目标上，全批量步长须满足 $0 < \eta < 2/\lambda_{\max}$ 方可避免超调发散。

关于偏差—方差分解以及三集划分与交叉验证规范，固定测试点处期望测试均方误差分解为偏差平方 $(\mathbb{E}_{\mathcal{D}}[\hat{f}_{\mathcal{D}}(x)] - f^\star(x))^2$、方差 $\mathbb{E}_{\mathcal{D}}[(\hat{f}_{\mathcal{D}}(x) - \bar{f}(x))^2]$ 与不可约噪声 $\sigma^2$ 之和；容量过小引发高偏差欠拟合，容量过大缺乏约束引发高方差过拟合。为杜绝测试集信息泄露导致乐观偏倚，工程上须严格隔离训练集（更新参数 $\theta$）、验证集（遴选阶数 $M$、学习率 $\eta$、正则系数 $\lambda$ 等超参数）与测试集（定型后单次盲测），小样本场景则在开发池内采用 $K$ 折交叉验证轮换折评估。

关于 $L_1$ 与 $L_2$ 正则化几何差异、隐式正则及异或局限，$L_2$ 岭回归添加 $\frac{\lambda}{2}\|w\|_2^2$，在正规方程主对角线垫高 $N\lambda$ 改善条件数并在梯度更新中施加乘性权重衰减 $(1 - \eta\lambda)w_t$，因其圆形可行域边界光滑，切点通常各维非零；$L_1$ Lasso 添加 $\lambda\|w\|_1$，其菱形可行域尖角位于坐标轴上，等值线极易先触碰顶点使冗余特征权重精确归零而产出稀疏模型。早停法通过限制迭代步数约束可达参数范数，过参数化模型则在随机梯度下降下隐式收敛至最小欧氏范数的平滑插值解。单层线性分类边界只是单个平直超平面，对二维异或四顶点会导出 $w_1 + w_2 + 2b < 0$ 与 $w_1 + w_2 + 2b > 0$ 的矛盾，准确率上限仅为 $75\%$，手工枚举高维交叉项又面临组合爆炸，由此引出 6.1.2 端到端学习多层非线性表示的神经网络。

## 参考来源

- Christopher M. Bishop，《Pattern Recognition and Machine Learning》（Springer，2006 年）第 1 章、第 3 章与第 4 章，多项式曲线拟合过拟合演示、最大似然估计与均方误差及多分类交叉熵等价推导、岭回归正则化与线性分类边界几何分析
- Trevor Hastie、Robert Tibshirani 与 Jerome Friedman，《The Elements of Statistical Learning, Data Mining, Inference, and Prediction》（第 2 版，Springer，2009 年）第 2 章、第 3 章与第 7 章，期望预测误差的偏差—方差数学分解、$L_1$ 菱形与 $L_2$ 圆形约束几何直观及 $K$ 折交叉验证评估规范
- Ian Goodfellow、Yoshua Bengio 与 Aaron Courville，《Deep Learning》（MIT Press，2016 年）第 1 章、第 5 章与第 6 章，从符号主义知识库到机器学习与深度学习表示学习的演进、经验风险最小化、小批量随机梯度下降向量化动机与异或非线性不可分问题
- 卡内基梅隆大学 10-414/714《Deep Learning Systems》（Zico Kolter 与 Tianqi Chen 主讲）第 1 至 2 讲，监督学习假设类、损失函数与优化算法三要素、Softmax 回归矩阵梯度推导与计算系统硬件批处理效率分析
- Mikhail Belkin、Daniel Hsu、Siyuan Ma 与 Soumik Mandal，Reconciling Modern Machine-Learning Practice and the Classical Bias–Variance Trade-Off，《Proceedings of the National Academy of Sciences》（PNAS，2019 年），插值阈值、过参数化模型双下降泛化曲线与随机梯度下降最小范数隐式正则化机理
