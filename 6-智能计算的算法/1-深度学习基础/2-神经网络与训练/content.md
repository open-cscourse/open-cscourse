# 神经网络与训练

在 6.1.1 中，我们学习了线性回归、感知机与 Softmax 多分类回归，并掌握了借助小批量随机梯度下降最小化经验风险的基本方法。对于特征在原始空间中已经近似线性可分的数据集，单层线性模型具有凸优化收敛可靠、参数解释直观的优点；然而现实世界中的图像像素、语音波形与自然语言符号到高层语义标签之间的映射高度非线性，哪怕面对二维平面上仅有四个样本点的异或（exclusive OR，简称 XOR）真值表，任何一条直线也无法将两个正类点与两个负类点彻底分开。如何在不依赖人工手工设计高阶交叉特征的前提下，让模型直接从原始输入中自动学习多层非线性特征表示，同时高效地求出深层复合函数中数以百万乃至十亿计参数的精确梯度，并在数十上百层的深度堆叠下保持数值与泛化的双重稳定，正是本小节所要解决的核心问题。

沿用 6.1.1 的记号约定，本小节默认将单个样本的特征向量记为列向量 $x \in \mathbb{R}^{d_0}$，把线性仿射变换的输出称为预激活值（pre-activation），把经过逐元素非线性函数变换后的输出称为激活值（activation）；在涉及计算存储开销时，“主机”指运行训练脚本的 CPU 主机，“设备”指执行矩阵运算的图形处理器或专用 AI 加速器。本小节代码与配图均为浓缩核心机理的教学极简示意模型（完整实现见配套仓库 `code/mlp_training.py` 与 `code/test.py`）。全节按照“赋予非线性表达力—求解深层参数梯度—稳固深层优化与泛化”的三阶段脉络推进，整体逻辑结构如下图所示。

![本小节的逻辑结构导图。从单层线性模型无法切分异或边界与多层线性变换坍缩的双重局限出发，依次展开多层感知机与激活函数、反向传播与方差守恒初始化，以及归一化、残差连接与随机失活训练机制。](fig/roadmap.svg){width=94%}

全节第一部分将首先从线性变换的代数封闭性切入，严格证明纯粹堆叠多层无激活全连接层必然坍缩回单层线性映射，由此确立逐元素非线性激活函数的核心地位。该部分随后系统剖析从早期 Sigmoid 与双曲正切（Tanh）、经典修正线性单元（ReLU）到现代大模型主力激活函数高斯误差线性单元（GELU）及门控激活（SwiGLU）的演进机理，通过异或空间的折叠变换直观阐释隐藏层的表示学习本质，并结合万能近似定理对比深度复合网络相较超宽浅层网络在参数效率上的指数级优势。

解决了“深层网络能表示什么函数”之后，第二部分将回答“如何高效求出每一层参数的梯度并让信号顺利穿过深层网络”。该部分将从多元复合函数的链式法则出发，完整推导 $L$ 层全连接网络中误差信号反向递推、权重梯度外积计算以及前向激活缓存复用的核心方程，梳理前向传播、损失求值、反向传播与参数更新四步训练闭环及训练态与推理态的职责边界；随后定量分析深层雅可比矩阵连乘引发的梯度消失与梯度爆炸，推导保持前向激活方差与反向梯度方差逐层守恒的 Xavier 初始化与 Kaiming 初始化公式。

即便拥有精确的反向传播梯度与合理的初始权重，随着参数在训练中途不断更新，深层网络的内部激活分布依然会发生剧烈漂移并导致损失曲面病态弯曲，过参数化模型还容易产生神经元共适应过拟合。第三部分将引入现代深度网络不可或缺的三类结构化训练组件，依次对比沿批维度跨样本统计的批归一化（Batch Normalization）、面向单样本特征维统计的层归一化（Layer Normalization）与省去均值中心化的均方根归一化（RMSNorm），阐明残差跳层连接构造恒等梯度通路的代数机理，并讲解倒数缩放随机失活（Inverted Dropout）如何在推理期零额外开销的前提下实现隐式子网集成与特征学习正则化。

读完本小节，读者应当能够证明无激活多层线性网络的坍缩性质，并用隐藏层空间折叠解释两层感知机解决异或问题的几何原理与主流激活函数的梯度优劣；能够独立推导全连接层误差信号反向递推公式、算清前向激活缓存的存储代价并用中心差商有限差分检验解析梯度；能够从二阶矩守恒推导出 Xavier 与 Kaiming 初始化的方差缩放系数；能够区分批归一化、层归一化与均方根归一化的统计切片维度及训练推理双态差异，并阐明残差恒等捷径与倒数缩放随机失活的工作机理（正文末尾附有简明参考解答，供学完对照自检）。

## 神经元、全连接层与多层感知机

给定上一层传入的 $d_{\text{in}}$ 维输入 $x \in \mathbb{R}^{d_{\text{in}}}$，单个神经元计算仿射加权和 $z = w^\top x + b$ 并经非线性函数 $\sigma(\cdot)$ 输出激活值 $a = \sigma(z)$。将同一层内共享输入 $x$、各持独立权重的 $d_{\text{out}}$ 个神经元并列组合，即构成全连接层（fully connected layer，又称稠密层 dense layer 或线性层 linear layer）。把第 $l$ 层的 $d_l$ 个神经元权重按行拼成矩阵 $W^{(l)} \in \mathbb{R}^{d_l \times d_{l-1}}$、偏置拼成向量 $b^{(l)} \in \mathbb{R}^{d_l}$，整层前向计算即可写为

$$z^{(l)} = W^{(l)} a^{(l-1)} + b^{(l)}, \qquad a^{(l)} = \sigma\!\left(z^{(l)}\right)$$

其中 $a^{(0)} = x$ 为原始输入特征。在输入层与最终输出层之间依次串联一个或多个全连接隐藏层（hidden layer），便得到了多层感知机（multilayer perceptron，简称 MLP）[^mlp-name]。一个包含 $L-1$ 个隐藏层和 $1$ 个输出层的 $L$ 层多层感知机，本质上是由 $L$ 组仿射变换与非线性激活交替复合而成的参数化向量函数 $f_\theta(x)$，输出层通常不再施加隐藏层激活函数，转而根据下游任务直接输出回归预测值，或者接入 6.1.1 介绍的 Sigmoid / Softmax 函数映射为类别概率分布。

[^mlp-name]: 从历史渊源看，“多层感知机”这一沿用至今的经典名称略带修辞色彩，因为 Frank Rosenblatt 于 1958 年提出的原始单层感知机采用不可微的阶跃阈值函数，而现代多层感知机的所有隐藏层均采用连续可微或几乎处处可微的平滑与分段线性激活函数，以便全程使用基于梯度的反向传播算法端到端训练。

初学者接触多层感知机时常会发问，去掉非线性激活函数 $\sigma(\cdot)$（即令 $\sigma(z) = z$），单纯串联多层全连接矩阵乘加能否突破单层线性分类器的瓶颈？由矩阵结合律可知答案是否定的。设两层无激活网络依次执行 $z^{(1)} = W^{(1)} x + b^{(1)}$ 与 $\hat{y} = W^{(2)} z^{(1)} + b^{(2)}$，代入展开可得

$$\hat{y} = W^{(2)} \left(W^{(1)} x + b^{(1)}\right) + b^{(2)} = \underbrace{\left(W^{(2)} W^{(1)}\right)}_{W_{\text{eq}}} x + \underbrace{\left(W^{(2)} b^{(1)} + b^{(2)}\right)}_{b_{\text{eq}}} = W_{\text{eq}} x + b_{\text{eq}}$$

无论继续堆叠多少层仿射变换，连乘后的等效权重矩阵 $W_{\text{eq}} = W^{(L)} \cdots W^{(1)}$ 与等效偏置 $b_{\text{eq}}$ 依然是输入 $x$ 的单层仿射函数，即多层线性网络的代数坍缩，其决策边界仍局限于单个平直超平面。

一旦在隐藏层引入逐元素非线性激活函数 $\sigma(z) = \max(0, z)$，表达边界便发生质变。以 6.1.1 的异或问题为例，四个二维点中 $(0, 0)$ 与 $(1, 1)$ 属负类（标签 $0$），$(0, 1)$ 与 $(1, 0)$ 属正类（标签 $1$），在原始平面 $(x_1, x_2)$ 上沿对角线交错而无法线性切分。引入含两个神经元的隐藏层，取变换 $h_1 = \max(0, x_1 + x_2)$ 与 $h_2 = \max(0, x_1 + x_2 - 1)$，则 $(0, 0)$ 映至 $(0, 0)$，$(1, 1)$ 映至 $(2, 1)$，原本分处对角线两端的正类点 $(0, 1)$ 与 $(1, 0)$ 在隐藏空间中被折叠重合到同一点 $(1, 0)$！此时顶层输出神经元只需取线性组合 $\hat{y} = h_1 - 2 h_2$，即可在负类点精确输出 $0$、在正类点精确输出 $1$，用一条直线切开变换后的空间。该几何折叠过程与主流激活函数特性对比如下图所示。

![两层感知机求解异或问题的隐藏空间折叠变换与主流非线性激活函数演化对比。左半部分展示隐藏层非线性变换如何将原始空间中对角交错的正类样本折叠重合至线性可分位置；右半部分对比从 Sigmoid / Tanh、ReLU 到 GELU 与 SwiGLU 的梯度与门控特性。](fig/mlp_activation.svg){width=94%}

从表示学习（representation learning）的视角审视上述过程，多层感知机的所有隐藏层本质上都在扮演“可学习特征变换器”的角色，它们通过仿射旋转缩放配合非线性弯折裁剪，将原始输入空间中犬牙交错的异类流形逐层解开并拉直，使得最后一层仅凭一个简单的线性分类器就能完成最终判决。

## 非线性激活函数的演进与门控机制

在数十层网络的梯度优化中，激活函数在正负半轴的导数幅值、零点平滑度与输出中心性直接决定了反向信号能否存活。深度学习的激活函数历经了从“有界平滑饱和”到“分段线性非饱和”，再到“平滑概率门控与双分支乘法门控”的三代演进，配套代码 `code/mlp_training.py` 给出了纯 Python 标准库示意实现。

第一代激活函数以逻辑斯谛函数（Sigmoid）与双曲正切函数（hyperbolic tangent，简称 Tanh）为代表，广泛应用于早期多层神经网络与循环网络的门控结构中。两者的数学表达式与导数分别为

$$\text{Sigmoid}(z) = \frac{1}{1 + e^{-z}}, \qquad \text{Sigmoid}'(z) = \text{Sigmoid}(z)\bigl(1 - \text{Sigmoid}(z)\bigr) \in \left(0, \frac{1}{4}\right]$$

$$\tanh(z) = \frac{e^{z} - e^{-z}}{e^{z} + e^{-z}} = 2\,\text{Sigmoid}(2z) - 1, \qquad \tanh'(z) = 1 - \tanh^2(z) \in (0, 1]$$

这两类 S 形曲线将实数压缩至有界区间，但在深层网络中暴露出两项严重缺陷。第一项是两端梯度饱和，$|z|$ 偏离零点时导数指数衰减趋于 $0$，尤其 Sigmoid 导数上界仅为 $1/4$，每过一层反向梯度至少折损四分之三，连乘十层即缩小逾百万倍。第二项是 Sigmoid 输出恒正（非零中心，non-zero-centered），使下一层神经元接收的输入 $a_i^{(l-1)}$ 全为正号；由权重梯度公式 $\partial \mathcal{L} / \partial W_{ji}^{(l)} = \delta_j^{(l)} a_i^{(l-1)}$ 可知，同一神经元整行权重梯度在单步内必定同号，迫使参数沿低效的“之字形”折线缓慢推进。Tanh 虽将输出中心移至 $0$ 且零点导数升为 $1$，却仍受困于 $|z|$ 较大时的两端饱和。

第二代激活函数以修正线性单元（rectified linear unit，简称 ReLU）为核心突破，扭转了深层前馈与卷积网络难以直接训练的局面[^relu-ref]。ReLU 定义为 $\text{ReLU}(z) = \max(0, z)$，在 $z > 0$ 时导数恒为 $1$，在 $z < 0$ 时导数恒为 $0$（$z = 0$ 处工程约定次梯度为 $0$）。相比 Sigmoid 与 Tanh，ReLU 兼具三项优势，第一是正半轴导数恒为 $1$，彻底消除了正端梯度饱和；第二是仅需比较与取零指令，免去了指数函数 `exp` 的算术开销；第三是负半轴硬截断诱导了隐藏表示的激活稀疏性。不过负半轴零导数也带来“死亡 ReLU”（dying ReLU）隐患，若过大的步长将神经元偏置推向大负值，使全训练集样本均落入 $z < 0$ 负区，流经该神经元的梯度便恒为零而永久失活，必要时可改用带微弱负斜率 $\alpha$（如 $0.01$）的渗漏变体 $\text{LeakyReLU}(z) = \max(\alpha z, z)$。

[^relu-ref]: ReLU 在深度神经网络训练中的系统性优势由 Xavier Glorot、Antoine Bordes 与 Yoshua Bengio 于 2011 年（《Deep Sparse Rectifier Neural Networks》）阐明，并在 2012 年 AlexNet 夺得 ImageNet 视觉竞赛冠军后成为卷积神经网络的默认标配。

第三代激活函数面向极深 Transformer 与现代大语言模型，代表作是高斯误差线性单元（Gaussian error linear unit，简称 GELU）与门控线性单元变体 SwiGLU[^gelu-swiglu]。ReLU 在 $z = 0$ 处存在一阶导数跳变折角，在依赖精细二阶曲率信息的现代自适应优化中略显生硬。GELU 的设计思想是将“确定性阈值硬截断”软化为“按输入幅值单调递增的随机保留期望”，具体令输入 $z$ 乘以标准正态分布随机变量小于等于 $z$ 的累积分布概率 $\Phi(z)$，即

$$\text{GELU}(z) = z\,\Phi(z) = \frac{1}{2} z \left[1 + \text{erf}\!\left(\frac{z}{\sqrt{2}}\right)\right]$$

其中 $\text{erf}(\cdot)$ 为高斯误差函数。当 $z \gg 0$ 时 $\Phi(z) \to 1$，函数渐近退化为恒等映射 $z$；当 $z \ll 0$ 时 $\Phi(z) \to 0$，函数平滑趋于 $0$；而在零点附近的小负值区间（例如 $z \approx -0.5$），函数呈现平滑弯曲的微弱负凹槽并具有非零导数，既保留了近似 ReLU 的正半轴非饱和与稀疏抑制特性，又消除了零点折角与硬截断假死。与 GELU 近亲的另一种平滑自门控函数是 Sigmoid 线性单元（Sigmoid linear unit，简称 SiLU，又称 Swish），定义为 $\text{SiLU}(z) = z \cdot \text{Sigmoid}(z)$。在此基础上，现代开源与工业界大语言模型的前馈网络普遍进一步采用双分支乘法门控结构 SwiGLU，它并行计算两条独立的线性投影分支 $x W$ 与 $x V$，用经过 $\text{SiLU}$ 激活的门控分支逐元素调节内容分支的通行比例，计算式为 $\text{SwiGLU}(x) = (x W) \odot \text{SiLU}(x V)$（其中 $\odot$ 表示逐元素哈达玛积）。门控乘法相当于让输入特征动态决定每一个隐藏通道的导通权重，在同等浮点计算预算下展现出了比单分支激活更强的特征选择与拟合表现。这两类现代激活函数的示意实现如下所示。

[^gelu-swiglu]: GELU 由 Dan Hendrycks 与 Kevin Gimpel 于 2016 年提出，先后成为 BERT 与 GPT 系列的标准激活函数；SwiGLU 由 Noam Shazeer 于 2020 年在《GLU Variants Improve Transformer》中系统评测确立，现已成为 LLaMA、Qwen、DeepSeek 等主流大语言模型前馈层的事实标准（将在 6.2 节进一步展开）。

```python
def sigmoid(z):
    """计算标量 Sigmoid 激活值，对大负值分支作防溢出保护。"""
    if z >= 0.0:
        return 1.0 / (1.0 + math.exp(-z))
    ez = math.exp(z)
    return ez / (1.0 + ez)


def gelu(z):
    """利用标准正态误差函数精确计算标量 GELU 激活值 z * Phi(z)。"""
    return 0.5 * z * (1.0 + math.erf(z / math.sqrt(2.0)))


def swiglu_vec(x, w_val, w_gate):
    """门控激活 SwiGLU 向量前向运算，即 (x @ W) 逐元素乘以 SiLU(x @ V)。"""
    out = []
    for col in range(len(w_val[0])):
        u = sum(x[i] * w_val[i][col] for i in range(len(x)))
        v = sum(x[i] * w_gate[i][col] for i in range(len(x)))
        silu_v = v * sigmoid(v)
        out.append(u * silu_v)
    return out
```

为便于横向查阅，下表汇总了上述主流激活函数的表达式、值域、平滑性与适用场景。

| 激活函数 | 数学表达式 | 输出值域 | 零点可微与中心性 | 主要梯度特性与典型应用场景 |
|---|---|---|---|---|
| Sigmoid | $1 / (1 + e^{-z})$ | $(0, 1)$ | 处处光滑，非零中心 | 两端强饱和且最大导数仅 $0.25$；主要用于二分类概率输出与门控系数 |
| Tanh | $(e^z - e^{-z}) / (e^z + e^{-z})$ | $(-1, 1)$ | 处处光滑，零中心 | 零点导数为 $1$，但两端仍存在饱和；常用于循环网络状态更新 |
| ReLU | $\max(0, z)$ | $[0, +\infty)$ | $z=0$ 不可微，非零中心 | 正半轴导数恒为 $1$、算术开销极低，存在负区死亡隐患；经典卷积与前馈网络标配 |
| GELU | $z\,\Phi(z)$ | $\approx [-0.17, +\infty)$ | 处处光滑，近零中心 | 零点平滑过渡、保留小负值微弱梯度；视觉与语言 Transformer 广泛采用 |
| SwiGLU | $(x W) \odot \text{SiLU}(x V)$ | $(-\infty, +\infty)$ | 处处光滑，双分支门控 | 乘法门动态筛选特征通道，表达力优异；现代大语言模型前馈块主力 |

## 通用逼近定理与深度的参数效率优势

看到两层感知机轻松解开异或问题后，一个更深刻的理论问题随之浮现，即包含非线性激活的多层感知机究竟能逼近多复杂的目标函数？1989 年至 1993 年间，George Cybenko、Kurt Hornik 与 Moshe Leshno 等学者证明了著名的通用逼近定理（universal approximation theorem，常译为万能近似定理）[^uat-ref]。该定理指出，对于定义在紧致子集 $K \subset \mathbb{R}^{d_0}$ 上的任意连续目标函数 $f^*: K \to \mathbb{R}$ 以及任意给定的正误差容限 $\varepsilon > 0$，只要激活函数 $\sigma(\cdot)$ 是非常数的连续有界单调函数（后续推广至包括 ReLU 在内的任意非常数非多项式激活函数），就一定存在一个仅含**单个隐藏层**（有限个神经元 $m$）的两层感知机 $f(x) = \sum_{j=1}^{m} v_j \sigma(w_j^\top x + b_j) + c$，使得在全域上满足 $\sup_{x \in K} |f(x) - f^*(x)| < \varepsilon$。

[^uat-ref]: 经典通用逼近定理由 George Cybenko 于 1989 年对 Sigmoid 激活证明，Kurt Hornik 于 1991 年推广至一般有界激活，Moshe Leshno 等人于 1993 年进一步证明了“激活函数为非多项式函数”是单隐层网络具备通用逼近性质的充要条件。

从直观几何看，一维输入上两个偏置微错的 ReLU 神经元相减可拼出小台阶，两对台阶相减即构成局部隆起的“小帐篷”脉冲基函数；在单隐藏层并排放置足够多个位置与高度可调的小帐篷并线性叠加，就能如黎曼积分般逼近任意连续曲线。然而通用逼近定理仅是一条**存在性定理**，它既未保证梯度下降必能寻得该组权重，也未限制所需隐藏层宽度 $m$ 的规模——面对高维层次组合函数时，单隐层浅网所需神经元数往往呈**指数级膨胀** $m = \mathcal{O}(2^k)$。

分段线性区域的折叠计数（如 Guido Montúfar 等人 2014 年的分析）清晰揭示了深度的参数效率。用单隐层 ReLU 网络在 $[0, 1]$ 上构造含 $2^L$ 个波峰的周期锯齿波，同层至少需摆满 $2^L$ 个神经元；改用深度为 $L$ 的多层 ReLU 网络时，每层仅用两三个神经元执行一次翻折拉伸映射 $g(u) = \max(0, 1 - |2u - 1|)$，复合 $L$ 层后每次翻折都将前层波峰数直接翻倍，仅凭 $\mathcal{O}(L)$ 个参数即可生成 $2^L$ 个线性区间！视觉图像（边缘到纹理、部件再到物体）与自然语言（字词到短语、从句再到篇章）天然遵循层次复合规律，深度网络逐层复用低层特征原语，以多项式级参数量达成了浅层网络需指数级参数方能企及的表达效率。

## 链式法则与反向传播数学推导

确立了深度多层感知机的架构表达优势后，核心挑战转向如何针对任意给定的参数集合 $\theta = \{W^{(l)}, b^{(l)}\}_{l=1}^{L}$ 高效求出标量损失函数 $\mathcal{L}(f_\theta(x), y)$ 对每一个标量权重的偏导数。假设网络共有 $p$ 个可学习参数（现代网络中 $p$ 动辄在 $10^7$ 至 $10^{11}$ 之间），倘若直接按照偏导数的极限定义对每个参数依次施加微小扰动 $\epsilon$ 并重新运行一次前向求值来近似梯度（即有限差分法），每走一步梯度下降都需要执行至少 $p + 1$ 次完整的前向传播，计算开销在工程上完全不可接受。1986 年由 David Rumelhart、Geoffrey Hinton 与 Ronald Williams 系统推广至多层神经网络的反向传播算法（backpropagation，本质上是多元微积分中的反向模式自动微分，系统级图实现详见 7.2.2）[^bp-history]，利用复合函数链式法则与中间结果动态规划复用，证明了只需**一次前向传播加一次计算量同阶的反向传播**，就能一次性精确算出损失函数对全部 $p$ 个参数的梯度！

[^bp-history]: 反向模式微分在连续控制与多层非线性系统中的数学思想最早可追溯至 Seppo Linnainmaa 1970 年的硕士论文与 Paul Werbos 1974 年的博士论文；1986 年 Rumelhart、Hinton 与 Williams 在《Nature》发表经典论文《Learning representations by back-propagating errors》，展示了反向传播在多层隐藏单元中自动涌现语义特征表示的巨大威力。

下面从多元复合函数的链式法则出发，严格推导 $L$ 层全连接网络在单个样本 $(x, y)$ 上的反向传播递推公式。回顾第 $l$ 层（$l = 1, 2, \dots, L$）的前向方程，令 $a^{(0)} = x$，对每一层有

$$z_j^{(l)} = \sum_{i=1}^{d_{l-1}} W_{ji}^{(l)} a_i^{(l-1)} + b_j^{(l)}, \qquad a_j^{(l)} = \sigma_l\!\left(z_j^{(l)}\right) \quad (j = 1, \dots, d_l)$$

最终第 $L$ 层输出 $\hat{y} = a^{(L)}$ 与真实标签 $y$ 送入损失函数计算出标量损失 $\mathcal{L}(\hat{y}, y)$。为了令整套推导简洁统一，我们引入反向传播中最核心的中间变量，即损失函数对第 $l$ 层预激活向量 $z^{(l)} \in \mathbb{R}^{d_l}$ 的偏导数，称为第 $l$ 层的**误差信号**（error signal），记作列向量

$$\delta^{(l)} = \nabla_{z^{(l)}} \mathcal{L} = \left[\frac{\partial \mathcal{L}}{\partial z_1^{(l)}},\, \frac{\partial \mathcal{L}}{\partial z_2^{(l)}},\, \dots,\, \frac{\partial \mathcal{L}}{\partial z_{d_l}^{(l)}}\right]^\top \in \mathbb{R}^{d_l}$$

只要算出了第 $l$ 层的误差信号 $\delta^{(l)}$，本层所有权重与偏置的梯度以及传向下一层的信号便可迎刃而解。整套推导由四个相互咬合的方程组成。

第一步是求顶层输出层的起始误差信号 $\delta^{(L)}$。由于 $a_j^{(L)} = \sigma_L(z_j^{(L)})$ 是逐元素映射，根据单变量链式法则，有 $\delta_j^{(L)} = \frac{\partial \mathcal{L}}{\partial a_j^{(L)}} \cdot \sigma_L'(z_j^{(L)})$，写成向量逐元素乘积形式即

$$\delta^{(L)} = \nabla_{a^{(L)}} \mathcal{L} \odot \sigma_L'\!\left(z^{(L)}\right)$$

在实际分类任务中，输出层激活与交叉熵损失往往配对组合，此时求导后会出现极其优美的代数抵消。例如二分类任务采用输出层 Sigmoid 激活 $\hat{y} = \text{Sigmoid}(z^{(L)})$ 搭配二元交叉熵损失 $\mathcal{L} = -\bigl[y \ln \hat{y} + (1 - y) \ln(1 - \hat{y})\bigr]$，将 $\frac{\partial \mathcal{L}}{\partial \hat{y}} = -\frac{y}{\hat{y}} + \frac{1 - y}{1 - \hat{y}} = \frac{\hat{y} - y}{\hat{y}(1 - \hat{y})}$ 与 $\text{Sigmoid}'(z^{(L)}) = \hat{y}(1 - \hat{y})$ 相乘，分母恰好约去，得到精确且数值无奇点的极简结果 $\delta^{(L)} = \hat{y} - y$；同理，多分类 Softmax 搭配交叉熵对输出层对数几率（logits）$z^{(L)}$ 的起始误差信号也同样化简为预测概率向量减去独热真实标签向量 $\hat{y} - y$。

第二步是建立从第 $l$ 层误差信号 $\delta^{(l)}$ 向第 $l-1$ 层误差信号 $\delta^{(l-1)}$ 的反向递推公式。注意到第 $l-1$ 层的第 $i$ 个激活值 $a_i^{(l-1)}$ 通过权重 $W_{1i}^{(l)}, W_{2i}^{(l)}, \dots, W_{d_l, i}^{(l)}$ 同时影响第 $l$ 层全部 $d_l$ 个神经元的预激活值 $z_1^{(l)}, \dots, z_{d_l}^{(l)}$。依据多元函数全导数链式法则，需要将所有下游通路传回的偏导数求和，即

$$\frac{\partial \mathcal{L}}{\partial a_i^{(l-1)}} = \sum_{k=1}^{d_l} \frac{\partial \mathcal{L}}{\partial z_k^{(l)}} \frac{\partial z_k^{(l)}}{\partial a_i^{(l-1)}} = \sum_{k=1}^{d_l} \delta_k^{(l)} W_{ki}^{(l)}$$

观察最右侧求和式，下标 $k$ 对矩阵 $W^{(l)}$ 的行指标求和，正好等价于转置矩阵 $(W^{(l)})^\top$ 的第 $i$ 行与列向量 $\delta^{(l)}$ 的内积，即上游激活梯度向量满足 $\nabla_{a^{(l-1)}} \mathcal{L} = (W^{(l)})^\top \delta^{(l)}$。再由 $a_i^{(l-1)} = \sigma_{l-1}(z_i^{(l-1)})$ 乘上本层逐元素激活导数，便得到了误差信号的层间反向递推主方程

$$\delta^{(l-1)} = \left(\left(W^{(l)}\right)^\top \delta^{(l)}\right) \odot \sigma_{l-1}'\!\left(z^{(l-1)}\right) \quad (l = L, L-1, \dots, 2)$$

第三步与第四步是由本层误差信号 $\delta^{(l)}$ 直接读出权重矩阵梯度与偏置向量梯度。回到前向线性组合 $z_j^{(l)} = \sum_{i} W_{ji}^{(l)} a_i^{(l-1)} + b_j^{(l)}$，单个权重标量 $W_{ji}^{(l)}$ 和单个偏置标量 $b_j^{(l)}$ 都**只影响**第 $l$ 层第 $j$ 个预激活值 $z_j^{(l)}$，且局部偏导数分别为 $\frac{\partial z_j^{(l)}}{\partial W_{ji}^{(l)}} = a_i^{(l-1)}$ 与 $\frac{\partial z_j^{(l)}}{\partial b_j^{(l)}} = 1$。直接应用链式法则可得 $\frac{\partial \mathcal{L}}{\partial W_{ji}^{(l)}} = \delta_j^{(l)} a_i^{(l-1)}$ 以及 $\frac{\partial \mathcal{L}}{\partial b_j^{(l)}} = \delta_j^{(l)}$，写成矩阵外积形式即为

$$\nabla_{W^{(l)}} \mathcal{L} = \delta^{(l)} \left(a^{(l-1)}\right)^\top \in \mathbb{R}^{d_l \times d_{l-1}}, \qquad \nabla_{b^{(l)}} \mathcal{L} = \delta^{(l)} \in \mathbb{R}^{d_l}$$

当训练采用包含 $B$ 个样本的小批量数据矩阵 $A^{(l-1)} \in \mathbb{R}^{d_{l-1} \times B}$ 与误差矩阵 $\Delta^{(l)} \in \mathbb{R}^{d_l \times B}$ 时，上述单样本外积自然推广为一次高算术强度的通用矩阵乘法 $\frac{1}{B} \Delta^{(l)} (A^{(l-1)})^\top$，这正是现代图形处理器张量核心能够以极高吞吐并行加速反向传播的代数基础。前向激活缓存与反向误差递推的完整数据流依赖如下图所示。

![单层全连接模块的前向求值缓存与反向传播梯度递推数据流。前向传播自左向右计算预激活与激活值的同时，必须在内存中驻留前层激活与本层激活导数，以便反向传播自右向左递推误差信号时直接完成外积与逐元素相乘。](fig/backprop_flow.svg){width=94%}

仔细审视上图中的两条虚线缓存通路，可以得出一个重要的系统级结论。计算权重梯度 $\delta^{(l)} (a^{(l-1)})^\top$ 依赖前向激活 $a^{(l-1)}$，计算误差信号 $\delta^{(l)} = g^{(l)} \odot \sigma'(z^{(l)})$ 又依赖前向预激活导数 $\sigma'(z^{(l)})$。因此在**训练模式**的前向传播中，各层中间激活张量无法像**纯推理模式**那样用完即释放，必须全程驻留在加速器显存中直至反向传播逐层消费完毕，导致训练显存占用与批大小 $B$ 及层数 $L$ 成正比，常达纯推理的数倍至十余倍（显存受限时的激活重计算策略详见 7.2.2）。

配套代码 `code/mlp_training.py` 实现了单样本两层 ReLU 感知机的前向与解析反向传播函数 `two_layer_mlp_forward_backward`，并在异或数据集上训练达成百分之百准确率。单元测试 `code/test.py` 对每个权重施加 $\epsilon = 10^{-6}$ 双向微扰，用截断误差 $\mathcal{O}(\epsilon^2)$ 的中心差商 $[\mathcal{L}(\theta_k + \epsilon) - \mathcal{L}(\theta_k - \epsilon)] / (2\epsilon)$ 逐项核验解析梯度，实测最大误差小于 $1.3 \times 10^{-10}$（有限差分因需 $\mathcal{O}(p)$ 次前向故仅用于小规模单测自检）。核心代码示意如下。

```python
def two_layer_mlp_forward_backward(x, y, W1, b1, W2, b2):
    """单样本两层 ReLU 感知机的前向求值与解析反向传播。"""
    z1 = [sum(W1[j][i] * x[i] for i in range(len(x))) + b1[j] for j in range(len(b1))]
    a1 = [v if v > 0.0 else 0.0 for v in z1]
    z2 = sum(W2[j] * a1[j] for j in range(len(a1))) + b2
    y_hat = sigmoid(z2)
    loss = -(y * math.log(y_hat + 1e-15) + (1.0 - y) * math.log(1.0 - y_hat + 1e-15))
    delta2 = y_hat - y
    dW2 = [delta2 * a1[j] for j in range(len(a1))]
    delta1 = [(W2[j] * delta2) if z1[j] > 0.0 else 0.0 for j in range(len(a1))]
    dW1 = [[delta1[j] * x[i] for i in range(len(x))] for j in range(len(a1))]
    return loss, y_hat, {"dW1": dW1, "db1": list(delta1), "dW2": dW2, "db2": delta2}
```

## 训练与推理流程及参数初始化方差守恒

将前向求值、反向传播与小批量更新串联起来，标准训练循环遵循固定四步，第一步是将参数梯度缓冲区清零（框架默认累加梯度以支持多微批累积）；第二步是读取批大小为 $B$ 的样本执行前向传播与损失求值，并在显存中记录计算图与激活缓存；第三步是从标量损失逆序反向传播求各层参数梯度（必要时施加梯度范数裁剪）；第四步是调用随机梯度下降或 6.1.3 的自适应优化器更新权重。遍历全训练集一遍称为一个训练轮次（epoch）；转入线上评估或部署时须切换至**推理模式**（evaluation / inference mode），此时深度学习框架关闭自动微分计算图记录与激活缓存驻留以节省显存和算力，并将批归一化与随机失活切换为确定性推理逻辑。

启动训练前，权重矩阵 $W^{(l)}$ 的初始化方式直接决定训练成败。首先必须排除全零（或全同常数）初始化——全零权重下同一隐藏层的所有神经元在前向与反向传播中算出完全相等的激活与梯度，全程同步更新而退化为单个冗余神经元；为打破排列对称性（symmetry breaking），偏置通常置零，权重则须从零均值分布中独立随机采样。

打破对称性之外，随机分布的**方差尺度**更是数十层网络能否收敛的分水岭。反向递推 $\delta^{(1)} = J_2^\top J_3^\top \cdots J_L^\top \delta^{(L)}$ 是 $L-1$ 个层间雅可比矩阵 $J_l = \text{diag}(\sigma_{l-1}'(z^{(l-1)})) (W^{(l)})^\top$ 的连乘。若每层权重方差偏小使奇异值普遍小于 $1$（如 $0.3$），连乘 $20$ 层后浅层梯度衰减至 $0.3^{20} \approx 3.5 \times 10^{-11}$ 而停滞更新，形成**梯度消失**（vanishing gradients）；若权重方差偏大使奇异值普遍大于 $1$（如 $2.0$），连乘 $20$ 层后信号暴涨逾 $10^6$ 倍直至溢出为 `NaN`，形成**梯度爆炸**（exploding gradients）。2010 年 Xavier Glorot 与 Yoshua Bengio 以及 2015 年何恺明（Kaiming He）等人提出的**方差守恒初始化准则**，通过精确设定 $\text{Var}(W^{(l)})$ 使各层前向预激活方差与反向梯度方差逐层近似恒定[^init-refs]。

[^init-refs]: 对称激活下的方差守恒准则由 Xavier Glorot 与 Yoshua Bengio 于 2010 年（《Understanding the difficulty of training deep feedforward neural networks》，AISTATS）推导提出，常称 Xavier 初始化或 Glorot 初始化；针对 ReLU 族半轴截断非线性的二倍方差修正由何恺明、张祥雨、任少卿与孙剑于 2015 年（《Delving Deep into Rectifiers》，ICCV）提出，常称 Kaiming 初始化或 He 初始化。

下面我们用基础概率论完整推导出这两个核心公式。分析第 $l$ 层第 $j$ 个无偏置预激活分量 $z_j^{(l)} = \sum_{i=1}^{d_{l-1}} W_{ji}^{(l)} a_i^{(l-1)}$（其中 $d_{l-1}$ 常称为该层的扇入维度 fan-in，记作 $d_{\text{in}}$）。假设各权重分量 $W_{ji}^{(l)}$ 相互独立且服从零均值、方差为 $\sigma_w^2$ 的同分布，同时与前层激活分量 $a_i^{(l-1)}$ 相互独立，且各输入激活分量亦相互独立同分布。由于 $\mathbb{E}[W_{ji}^{(l)}] = 0$，易知每一项乘积的期望 $\mathbb{E}[W_{ji}^{(l)} a_i^{(l-1)}] = \mathbb{E}[W_{ji}^{(l)}] \mathbb{E}[a_i^{(l-1)}] = 0$，从而 $\mathbb{E}[z_j^{(l)}] = 0$。据此计算 $z_j^{(l)}$ 的方差可得

$$\text{Var}\!\left(z_j^{(l)}\right) = \sum_{i=1}^{d_{\text{in}}} \mathbb{E}\!\left[\left(W_{ji}^{(l)}\right)^2 \left(a_i^{(l-1)}\right)^2\right] = \sum_{i=1}^{d_{\text{in}}} \underbrace{\mathbb{E}\!\left[\left(W_{ji}^{(l)}\right)^2\right]}_{\sigma_w^2} \mathbb{E}\!\left[\left(a_i^{(l-1)}\right)^2\right] = d_{\text{in}}\,\sigma_w^2\,\mathbb{E}\!\left[\left(a^{(l-1)}\right)^2\right]$$

注意上式最右端出现的是前层激活值的**二阶原点矩** $\mathbb{E}[(a^{(l-1)})^2]$，激活函数的具体形态恰恰在这里决定了二阶矩与前层预激活方差 $\text{Var}(z^{(l-1)})$ 之间的换算比例。

第一种情形是零点附近近似斜率为 $1$ 的奇对称激活函数（例如线性恒等激活或处于线性工作区的 $\tanh(z) \approx z$）。此时 $a^{(l-1)} \approx z^{(l-1)}$ 且均值为零，故二阶矩直接等于方差 $\mathbb{E}[(a^{(l-1)})^2] = \text{Var}(z^{(l-1)})$，代入上式得到 $\text{Var}(z^{(l)}) = d_{\text{in}} \sigma_w^2 \text{Var}(z^{(l-1)})$。要想令前向方差守恒 $\text{Var}(z^{(l)}) = \text{Var}(z^{(l-1)})$，必须令 $d_{\text{in}} \sigma_w^2 = 1$，即 $\sigma_w^2 = 1 / d_{\text{in}}$；同理，若要求反向梯度方差守恒 $\text{Var}(\delta^{(l-1)}) = \text{Var}(\delta^{(l)})$，由于反向回传是对本层输出维度（扇出 fan-out，记作 $d_{\text{out}} = d_l$）求和，对应条件变为 $d_{\text{out}} \sigma_w^2 = 1$。当一层输入与输出宽度不相等时，**Xavier 初始化**取两者的调和折中，规定权重方差为

$$\text{Var}\!\left(W^{(l)}\right)_{\text{Xavier}} = \frac{2}{d_{\text{in}} + d_{\text{out}}} \qquad \left(\text{仅保前向时取 } \frac{1}{d_{\text{in}}}\right)$$

第二种情形是现代网络广泛使用的 ReLU 激活函数 $a^{(l-1)} = \max(0, z^{(l-1)})$。由于 $z^{(l-1)}$ 由大量独立零均值项求和而成，依中心极限定理服从关于原点对称的零均值分布，其落入负半轴的概率恰好为 $1/2$。ReLU 将负半轴整整一半的概率质量硬截断置零，只保留正半轴的一半，因此激活值的二阶原点矩精确减半为前层预激活方差的二分之一，即

$$\mathbb{E}\!\left[\left(a^{(l-1)}\right)^2\right] = \int_{0}^{+\infty} z^2 p(z)\,\mathrm{d}z = \frac{1}{2} \int_{-\infty}^{+\infty} z^2 p(z)\,\mathrm{d}z = \frac{1}{2}\,\text{Var}\!\left(z^{(l-1)}\right)$$

将这一关键的 $1/2$ 能量损耗代回方差传播通式，立即得到 $\text{Var}(z^{(l)}) = \frac{1}{2} d_{\text{in}} \sigma_w^2 \text{Var}(z^{(l-1)})$！此时若仍套用 Xavier 的 $1 / d_{\text{in}}$，每过一层 ReLU 信号方差都会折损一半，穿过 $20$ 层后便缩水百万倍。为了精确补偿 ReLU 切掉的半边能量，必须把权重方差放大两倍，这便是 **Kaiming 初始化**的核心公式

$$\text{Var}\!\left(W^{(l)}\right)_{\text{Kaiming}} = \frac{2}{d_{\text{in}}}, \qquad \text{即正态采样标准差 } \sigma_w = \sqrt{\frac{2}{d_{\text{in}}}}$$

配套代码中的 `simulate_deep_relu_variance` 函数对一个宽度 $d = 64$、深度 $10$ 层的 ReLU 网络进行了定量对照实验。当盲目采用固定小标准差 $\sigma_w = 0.05$（小于临界值 $\sqrt{2/64} = 0.1768$）时，第 $10$ 层预激活方差坍缩至 $1.6 \times 10^{-11}$；当采用偏大标准差 $\sqrt{4/64} = 0.25$ 时，第 $10$ 层方差暴涨至 $1528.6$；而采用 Kaiming 标准差 $\sqrt{2/64}$ 时，第 $1$ 层至第 $10$ 层的预激活方差全程平稳维持在 $1.0$ 至 $1.5$ 的良态数量级内。示意代码如下所示，三种方差命运与后文残差恒等通路的协同机理汇总于下方配图中。

```python
def simulate_deep_relu_variance(num_layers, width, weight_std, num_samples=64, seed=42):
    """统计零均值单位方差输入穿过 num_layers 层无偏置 ReLU 网络后的逐层预激活方差。"""
    rng = random.Random(seed)
    acts = [[rng.gauss(0.0, 1.0) for _ in range(width)] for _ in range(num_samples)]
    layer_vars = []
    for _ in range(num_layers):
        W = [[rng.gauss(0.0, weight_std) for _ in range(width)] for _ in range(width)]
        pre_all = []
        next_acts = []
        for x in acts:
            z = [sum(W[j][i] * x[i] for i in range(width)) for j in range(width)]
            pre_all.extend(z)
            next_acts.append([v if v > 0.0 else 0.0 for v in z])
        mean_z = sum(pre_all) / len(pre_all)
        var_z = sum((v - mean_z) ** 2 for v in pre_all) / len(pre_all)
        layer_vars.append(var_z)
        acts = next_acts
    return layer_vars
```

![深层 ReLU 网络在三种初始化方差下的信号传播对比与残差恒等梯度通路。左半部分展示方差偏大引发指数级爆炸、方差偏小引发深层坍缩，以及 Kaiming 初始化用因子 2 精确补偿 ReLU 半轴能量损失；右半部分展示残差跳层连接如何在雅可比矩阵中引入单位阵项以确保全训练周期的梯度畅通。](fig/init_residual.svg){width=94%}

## 批归一化、层归一化与均方根归一化

Kaiming 初始化保证了训练第 0 步的方差守恒，但随着数万步迭代中浅层参数持续更新，深层输入分布仍会剧烈飘移并迫使学习率受限。为在全训练周期内动态锁定激活尺度，现代深度网络普遍插入**归一化层**（normalization layer）。

2015 年 Sergey Ioffe 与 Christian Szegedy 提出的**批归一化**（Batch Normalization，简称 BatchNorm）率先在深度视觉网络中取得突破[^norm-refs]。给定小批量预激活矩阵 $Z \in \mathbb{R}^{B \times d}$，BatchNorm 对**每个特征通道 $c$ 独立地沿批维度跨 $B$ 个样本**统计均值与方差，标准化后乘以可学习缩放参数 $\gamma_c$ 并加平移参数 $\beta_c$（保留 $\gamma, \beta$ 赋予网络按需还原非线性区的自由度），计算式为

$$\mu_c = \frac{1}{B} \sum_{b=1}^{B} Z_{b, c}, \qquad \sigma_c^2 = \frac{1}{B} \sum_{b=1}^{B} \left(Z_{b, c} - \mu_c\right)^2, \qquad \hat{Z}_{b, c} = \gamma_c \frac{Z_{b, c} - \mu_c}{\sqrt{\sigma_c^2 + \varepsilon}} + \beta_c$$

其中 $\varepsilon \approx 10^{-5}$ 为防止除零的小正数。后续以 Shibani Santurkar 等人（2018 年）为代表的理论与实证研究表明，归一化层之所以允许使用大数倍的学习率并显著加速收敛，更本质的数学机理在于它大幅**平滑了高维损失函数的优化曲面**（减小了海森矩阵最大特征值即梯度利普希茨常数），同时赋予权重向量对标量放缩的尺度不变性，有效消除了参数幅值失控引发的病态曲率。

[^norm-refs]: 批归一化由 Sergey Ioffe 与 Christian Szegedy 于 2015 年（ICML）提出；层归一化由 Jimmy Lei Ba、Jamie Ryan Kiros 与 Geoffrey Hinton 于 2016 年提出；均方根归一化（RMSNorm）由张彪（Biao Zhang）与 Rico Sennrich 于 2019 年（NeurIPS）提出，因省去均值归约带来的访存带宽节省与同等收敛精度而成为现代大语言模型的标配。

尽管 BatchNorm 在大批量图像分类中表现卓越，它沿批维度跨样本统计的机制却带来了两项工程掣肘。第一是**训练态与推理态的计算不一致**，在线上推理服务时往往一次只到达 $B = 1$ 个单条样本（无法计算有意义的批方差），且模型的单样本预测输出绝不应随同批拼入的其他无关样本而改变；因此 BatchNorm 必须在训练期额外维护两组非梯度缓冲区，用指数滑动平均 $\bar{\mu} \leftarrow (1 - \alpha)\bar{\mu} + \alpha \mu_c$ 持续累积全局均值与方差，并在切换至推理态时冻结采用这套滑动平均统计量。第二是对小批量与变长序列极度不友好，当显存受限导致单卡微批大小 $B$ 缩减至 $2$ 或 $4$ 时，批统计量噪声剧增导致精度大幅滑坡；在循环网络与变长自然语言序列中，不同样本的有效词元长度参差不齐，跨样本按时间步统计更是捉襟见肘。

为了彻底摆脱对批大小 $B$ 和跨样本通信的依赖，2016 年提出的**层归一化**（Layer Normalization，简称 LayerNorm）将统计切片方向旋转了九十度，改为在**单个样本内部沿全部 $d$ 个特征通道**求均值和方差，计算式为

$$\mu_b = \frac{1}{d} \sum_{c=1}^{d} Z_{b, c}, \qquad \sigma_b^2 = \frac{1}{d} \sum_{c=1}^{d} \left(Z_{b, c} - \mu_b\right)^2, \qquad \hat{Z}_{b, c} = \gamma_c \frac{Z_{b, c} - \mu_b}{\sqrt{\sigma_b^2 + \varepsilon}} + \beta_c$$

由于 LayerNorm 的全部统计量完全在单个样本（或序列中的单个词元向量）内部自给自足，它彻底无需维护训练期滑动平均缓冲区，**训练态与推理态执行一模一样的确定性算术逻辑**，无论批大小是 $1$ 还是 $1024$ 都能稳定工作，因而顺理成章地成为 Transformer 与序列建模的基石组件。

在大规模模型的加速器核函数执行层面（系统访存融合优化见 7.4.4），2019 年提出的**均方根归一化**（Root Mean Square Layer Normalization，简称 RMSNorm）又向前推进了一步。研究者通过消融实验发现，LayerNorm 之所以奏效，核心贡献来自除以标准差带来的**重缩放不变性**（re-scaling invariance），而减去均值 $\mu_b$ 带来的重中心化对模型最终精度的贡献微乎其微。RMSNorm 索性省去了求均值 $\mu_b$ 与平移偏置 $\beta$，直接用单样本特征向量的均方根对其做归一化缩放，表达式简化为

$$\text{RMS}(z) = \sqrt{\frac{1}{d} \sum_{c=1}^{d} z_c^2 + \varepsilon}, \qquad \hat{z}_c = \gamma_c \frac{z_c}{\text{RMS}(z)}$$

别小看省去一次均值计算，在受限于片外高带宽显存带宽的加速器上，少算一次向量均值归约即可减少一轮片上归约同步与中间寄存器开销，实测可将归一化核函数提速约 10% 至 30% 且收敛精度毫无损失。BatchNorm 与 LayerNorm / RMSNorm 的切片维度对比、连同下文倒数缩放随机失活的双态机制如下图所示，配套代码 `code/mlp_training.py` 中的两套归一化实现也一并列出供对照。

![批归一化与层归一化的统计切片维度对比及倒数缩放随机失活双态机理。左半部分对比跨样本单通道统计的批归一化与单样本跨通道统计的层归一化及均方根归一化；右半部分展示倒数缩放随机失活如何在训练期放大保留项以换取推理期零开销恒等直通。](fig/norm_dropout.svg){width=94%}

```python
def batch_norm_1d(batch_x, gamma, beta, running_mean, running_var, training=True, momentum=0.1, eps=1e-5):
    """一维批归一化前向计算，训练态使用批统计量并更新滑动平均，推理态使用冻结统计量。"""
    bsz, dim = len(batch_x), len(batch_x[0])
    out = [[0.0] * dim for _ in range(bsz)]
    for c in range(dim):
        if training:
            mu = sum(batch_x[b][c] for b in range(bsz)) / bsz
            var = sum((batch_x[b][c] - mu) ** 2 for b in range(bsz)) / bsz
            running_mean[c] = (1.0 - momentum) * running_mean[c] + momentum * mu
            running_var[c] = (1.0 - momentum) * running_var[c] + momentum * var
        else:
            mu, var = running_mean[c], running_var[c]
        inv_std = 1.0 / math.sqrt(var + eps)
        for b in range(bsz):
            out[b][c] = gamma[c] * (batch_x[b][c] - mu) * inv_std + beta[c]
    return out


def layer_and_rms_norm(x, gamma, beta=None, use_rms=False, eps=1e-5):
    """对单个样本特征向量执行层归一化（use_rms=False）或均方根归一化 RMSNorm（use_rms=True）。"""
    dim = len(x)
    if use_rms:
        rms = math.sqrt(sum(v * v for v in x) / dim + eps)
        return [gamma[c] * (x[c] / rms) for c in range(dim)]
    mu = sum(x) / dim
    var = sum((v - mu) ** 2 for v in x) / dim
    inv_std = 1.0 / math.sqrt(var + eps)
    return [gamma[c] * (x[c] - mu) * inv_std + beta[c] for c in range(dim)]
```

## 残差跳层连接、随机失活与特征学习动态

当网络推向五六十层乃至上百层时，即便配备 Kaiming 初始化与归一化层，串联深网仍会出现训练误差退化。2015 年何恺明等人在深度残差网络（ResNet，详见 6.1.4）中提出的**残差连接**（residual connection，又称跳层捷径 skip connection）通过旁路恒等连线将块输入 $x^{(l)}$ 直接加到非线性分支 $F(x^{(l)})$ 上，令输出为

$$x^{(l+1)} = x^{(l)} + F\!\left(x^{(l)};\,\theta^{(l)}\right)$$

如前文“初始化与残差恒等梯度通路”配图右半部分所示，对上式求导并展开递推可得

$$\frac{\partial \mathcal{L}}{\partial x^{(l)}} = \frac{\partial \mathcal{L}}{\partial x^{(l+1)}} \left(I + \frac{\partial F(x^{(l)})}{\partial x^{(l)}}\right) \quad \Longrightarrow \quad \frac{\partial \mathcal{L}}{\partial x^{(l)}} = \frac{\partial \mathcal{L}}{\partial x^{(L)}} + \frac{\partial \mathcal{L}}{\partial x^{(L)}} \sum_{\text{交叉项}} \cdots$$

雅可比矩阵中的单位阵 $I$ 为顶层梯度 $\partial \mathcal{L} / \partial x^{(L)}$ 开辟了一条由**加法直连**构成的恒等梯度高速公路，无论残差分支 $F(\cdot)$ 导数多微弱，梯度都能无衰减直抵最浅层；现代大模型普遍进一步采用前置归一化排布 $x^{(l+1)} = x^{(l)} + F(\text{RMSNorm}(x^{(l)}))$，保持主干捷径纯净无阻。

针对大容量隐藏层神经元间相互修补偏差的脆弱“共适应”（co-adaptation）过拟合，Geoffrey Hinton 与 Nitish Srivastava 等人提出了**随机失活**（Dropout）正则化[^dropout-ref]。它在**训练期**每次前向传播时，对每个激活通道独立以失活概率 $p \in [0, 1)$ 临时置零、以保留概率 $1 - p$ 放行，迫使每个神经元在随机缺失搭档时仍能独立提取稳健特征，隐式等价于对共享权重的 $2^d$ 个稀疏子网做模型集成。工程框架一律采用**倒数缩放随机失活**（Inverted Dropout），把幅值补偿前移至训练期，对保留项除以 $1 - p$ 放大，使**推理期**无需任何乘法即可零开销恒等直通。记伯努利掩码 $m_j \sim \text{Bernoulli}(1 - p)$，双态定义为

$$\tilde{a}_j^{\text{train}} = \frac{m_j}{1 - p}\,a_j, \qquad \tilde{a}_j^{\text{eval}} = a_j$$

对训练态输出求随机掩码的数学期望，立即验证出 $\mathbb{E}[\tilde{a}_j^{\text{train}}] = \frac{\mathbb{E}[m_j]}{1 - p} a_j = \frac{1 - p}{1 - p} a_j = a_j = \tilde{a}_j^{\text{eval}}$，训练与推理两个阶段的下一层输入期望严格对齐（反向传播时只需复用前向生成的同一份掩码 $\frac{m_j}{1 - p}$ 与上游梯度逐元素相乘即可）。配套代码中的示意实现如下所示。

[^dropout-ref]: 随机失活由 Geoffrey Hinton 等人于 2012 年提出，Nitish Srivastava 等人于 2014 年在《Journal of Machine Learning Research》发表系统论文《Dropout, A Simple Way to Prevent Neural Networks from Overfitting》；现代深度学习框架全部采用训练期除以 $1-p$ 的倒数缩放实现。

```python
def inverted_dropout(x, p, training=True, rng=None):
    """倒数缩放随机失活，训练期按概率 p 置零并除以 (1 - p)，推理期零开销恒等直通。"""
    if (not training) or p == 0.0:
        return list(x)
    rng = rng or random
    scale = 1.0 / (1.0 - p)
    return [(v * scale if rng.random() >= p else 0.0) for v in x]
```

最后从现代深度学习理论简要审视**特征学习动态**（feature learning dynamics）。Arthur Jacot 等人（2018 年）发现，在标准参数化下若令隐藏层宽度趋于无穷大，训练全程各层权重相对初始值的位移趋于零，深网退化为由随机初值决定的静态线性核分类器（神经正切核机制，neural tangent kernel，简称 NTK，又称惰性训练 lazy training）。相比之下，有限宽真实深度网络在恰当初始化、有效学习率与小批量噪声驱动下工作于**丰富特征学习区**（rich regime），隐藏层权重发生显著结构演化，主动滤除背景噪声并放大判别语义流形方向（跨宽度缩放时如何锁定特征学习区详见 6.1.3 最大更新参数化 $\mu\text{P}$）。紧接着的 6.1.3“优化器”小节将进一步揭示如何利用历史梯度惯性与曲率尺度加速参数更新。

## 本节核心问题参考解答

对应开篇学习目标中的四组核心问题，下面给出简明参考解答，供学完本小节后对照自检。

关于无激活线性坍缩、异或空间折叠与激活函数演进，由矩阵乘法结合律可知多层无激活仿射变换连乘 $W^{(L)} \cdots W^{(1)} x$ 严格等价于单层线性变换 $W_{\text{eq}} x + b_{\text{eq}}$，决策边界仍局限于单个超平面。引入非线性激活后，两层感知机可通过隐藏层折叠变换将原始空间中对角交错的正类样本映射到同一侧从而实现线性可分；早期 Sigmoid / Tanh 受困于两端梯度饱和及 Sigmoid 非零中心引发的之字形更新，ReLU 以正半轴恒为 $1$ 的导数消除了正端饱和但存在负区永久失活风险，现代 GELU 与双分支乘法门控 SwiGLU 则兼顾了零点平滑过渡与动态通道筛选。

关于反向传播递推公式、前向激活缓存与有限差分核验，设第 $l$ 层误差信号为 $\delta^{(l)} = \partial \mathcal{L} / \partial z^{(l)}$，则反向递推主方程为 $\delta^{(l-1)} = ((W^{(l)})^\top \delta^{(l)}) \odot \sigma_{l-1}'(z^{(l-1)})$，权重矩阵梯度与偏置梯度分别为 $\nabla_{W^{(l)}} \mathcal{L} = \delta^{(l)} (a^{(l-1)})^\top$ 与 $\nabla_{b^{(l)}} \mathcal{L} = \delta^{(l)}$。由于反向阶段计算外积与激活求导必须直接读取前向算出的 $a^{(l-1)}$ 与 $z^{(l)}$，训练模式必须在设备显存中全程驻留各层激活直至反向消费完毕，故训练显存显著高于用完即弃的纯推理模式；在单测自检时可利用截断误差为 $\mathcal{O}(\epsilon^2)$ 的中心差商 $[\mathcal{L}(\theta + \epsilon) - \mathcal{L}(\theta - \epsilon)] / (2\epsilon)$ 核验手写解析梯度。

关于 Xavier 与 Kaiming 初始化方差推导，零均值独立初始化下第 $l$ 层预激活方差满足 $\text{Var}(z^{(l)}) = d_{\text{in}} \text{Var}(W^{(l)}) \mathbb{E}[(a^{(l-1)})^2]$。对于零点斜率近 $1$ 的奇对称激活函数，二阶矩 $\mathbb{E}[(a^{(l-1)})^2] \approx \text{Var}(z^{(l-1)})$，令前向方差守恒得 $\text{Var}(W) = 1 / d_{\text{in}}$（兼顾反向扇出折中即为 Xavier 公式 $2 / (d_{\text{in}} + d_{\text{out}})$）；对于 ReLU 激活函数，零均值对称输入的一半负半轴能量被硬截断置零，使得 $\mathbb{E}[(a^{(l-1)})^2] = \frac{1}{2} \text{Var}(z^{(l-1)})$，故必须取两倍补偿方差 $\text{Var}(W) = 2 / d_{\text{in}}$（Kaiming 初始化）方能防止深层信号指数级衰减或爆炸。

关于三类归一化差异、残差捷径与倒数缩放随机失活，批归一化（BatchNorm）沿批维度跨样本统计单通道均值方差，训练期须维护滑动平均供推理期冻结使用且畏惧极小批量；层归一化（LayerNorm）沿特征维度在单样本内部独立统计，训练与推理逻辑完全一致；均方根归一化（RMSNorm）进一步省去均值中心化仅除以均方根以节省访存带宽。残差连接 $x + F(x)$ 在层间雅可比矩阵中引入单位阵项 $I$，开辟了跨越百层的加法恒等梯度高速公路；倒数缩放随机失活在训练期按概率 $p$ 随机置零并将保留项除以 $1 - p$ 放大，使得推理期无需任何乘法缩放即可恒等直通并保持期望严格对齐。

## 参考来源

- Ian Goodfellow、Yoshua Bengio 与 Aaron Courville，《Deep Learning》（MIT Press，2016 年）第 6 章（深度前馈网络与通用逼近定理）及第 7 章（随机失活与正则化）
- Aston Zhang、Zachary C. Lipton、Mu Li 与 Alexander J. Smola，《Dive into Deep Learning》（Cambridge University Press，2023 年）第 5 章（多层感知机、正向与反向传播、数值稳定性与模型初始化、Dropout）
- David E. Rumelhart、Geoffrey E. Hinton 与 Ronald J. Williams，Learning representations by back-propagating errors，《Nature》（第 323 卷，1986 年），多层神经网络反向传播与隐藏特征表示学习奠基论文
- Xavier Glorot 与 Yoshua Bengio，Understanding the difficulty of training deep feedforward neural networks（AISTATS，2010 年）；以及 Kaiming He、Xiangyu Zhang、Shaoqing Ren 与 Jian Sun，Delving Deep into Rectifiers, Surpassing Human-Level Performance on ImageNet Classification（ICCV，2015 年），深层激活与梯度方差守恒初始化理论
- Sergey Ioffe 与 Christian Szegedy，Batch Normalization, Accelerating Deep Network Training by Reducing Internal Covariate Shift（ICML，2015 年）；Jimmy Lei Ba、Jamie Ryan Kiros 与 Geoffrey E. Hinton，Layer Normalization（arXiv 1607.06450，2016 年）；以及 Biao Zhang 与 Rico Sennrich，Root Mean Square Layer Normalization（NeurIPS，2019 年）
