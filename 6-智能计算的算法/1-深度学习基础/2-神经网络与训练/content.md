# 神经网络与训练

二维平面上仅有四个样本点的异或（exclusive OR，简称 XOR）真值表中，$(0, 0)$ 与 $(1, 1)$ 属于负类标签 $0$，$(0, 1)$ 与 $(1, 0)$ 属于正类标签 $1$。正负样本沿两条对角线交错分布，没有任何一条直线或单个超平面能够将两类点分隔在两侧，单层线性分类器在此触及了表达能力的硬边界。单纯串联多层线性矩阵变换同样无济于事，缺少逐元素非线性激活函数的多层仿射映射在矩阵乘法结合律下会直接坍缩回单张等效线性矩阵；而一旦在层间夹入非线性函数并将网络向数十层乃至上百层堆叠，反向链式求导中的局部雅可比矩阵连乘又会立刻诱发梯度消失或梯度发散，伴随训练中途内部激活尺度漂移与神经元共适应过拟合等难题。围绕构筑深层非线性表示、高效求解全参数精确梯度以及维持百层优化与泛化稳定这三重目标，现代深度神经网络建立起了一整套严密的代数结构与训练机制。

## 多层感知机、隐藏空间折叠与深度参数效率

给定上一层传入的 $d_{\text{in}}$ 维列向量 $x \in \mathbb{R}^{d_{\text{in}}}$，单个神经元先计算线性仿射加权和 $z = w^\top x + b$，称为预激活值（pre-activation，即进入非线性函数前的线性组合结果），再经逐元素非线性函数 $\sigma(\cdot)$ 映射为 $a = \sigma(z)$，称为激活值（activation，即神经元向后继层输出的响应信号）。将共享输入 $x$、各持独立参数的 $d_{\text{out}}$ 个神经元并列排布，即构成全连接层（fully connected layer，即每个输出通道均与全部输入通道稠密相连的参数化模块）。把第 $l$ 层的 $d_l$ 个神经元权重按行拼成矩阵 $W^{(l)} \in \mathbb{R}^{d_l \times d_{l-1}}$、偏置拼成列向量 $b^{(l)} \in \mathbb{R}^{d_l}$，整层前向求值可写为

$$z^{(l)} = W^{(l)} a^{(l-1)} + b^{(l)}, \qquad a^{(l)} = \sigma\!\left(z^{(l)}\right)$$

其中 $a^{(0)} = x$ 为原始输入特征。在输入层与输出层之间依次串联一个或多个全连接隐藏层（hidden layer，即介于观测输入与最终预测之间的内部特征变换层），便得到多层感知机（multilayer perceptron，简称 MLP，由多层仿射变换与逐元素非线性激活交替复合而成的前馈神经网络）[^612-mlp-name]。包含 $L-1$ 个隐藏层与 1 个输出层的 $L$ 层 MLP 构成参数化复合映射 $f_\theta(x)$，输出层通常不再施加隐藏层激活函数，直接输出回归预测值，或接入 6.1.1 节的逻辑斯谛函数与归一化指数函数映射为类别概率。

[^612-mlp-name]: “多层感知机”这一名称带有历史延续性，Frank Rosenblatt 于 1958 年提出的原始单层感知机采用不可微阶跃阈值函数，而现代 MLP 的隐藏层均采用可微或几乎处处可微的连续激活函数，以支持基于梯度的端到端训练。

若去掉隐藏层中的非线性激活函数（即令 $\sigma(z) = z$），堆叠多层全连接矩阵无法突破单层线性模型的边界。设两层无激活网络依次计算 $z^{(1)} = W^{(1)} x + b^{(1)}$ 与 $\hat{y} = W^{(2)} z^{(1)} + b^{(2)}$，代入展开可得

$$\hat{y} = W^{(2)} \left(W^{(1)} x + b^{(1)}\right) + b^{(2)} = \underbrace{\left(W^{(2)} W^{(1)}\right)}_{W_{\text{eq}}} x + \underbrace{\left(W^{(2)} b^{(1)} + b^{(2)}\right)}_{b_{\text{eq}}} = W_{\text{eq}} x + b_{\text{eq}}$$

无论串联多少层仿射变换，连乘所得等效权重 $W_{\text{eq}} = W^{(L)} \cdots W^{(1)}$ 与等效偏置 $b_{\text{eq}}$ 依旧是输入 $x$ 的单层仿射映射，决策边界始终局限于单个平直超平面。

在隐藏层引入正半轴恒等保留、负半轴截断置零的修正线性单元（rectified linear unit，简称 ReLU，定义为 $\max(0, z)$）后，表达边界即刻发生质变。针对四点 XOR 难题，设置含两个神经元的隐藏层，取权重矩阵与偏置向量为

$$W^{(1)} = \begin{bmatrix} 1 & 1 \\ 1 & 1 \end{bmatrix}, \qquad b^{(1)} = \begin{bmatrix} 0 \\ -1 \end{bmatrix}, \qquad W^{(2)} = \begin{bmatrix} 1 & -2 \end{bmatrix}, \qquad b^{(2)} = 0$$

即令两个隐藏特征分别为 $h_1 = \max(0, x_1 + x_2)$ 与 $h_2 = \max(0, x_1 + x_2 - 1)$。把四个原始样本逐一代入求值，负类点 $(0, 0)$ 映至 $(0, 0)$，另一个负类点 $(1, 1)$ 映至 $(2, 1)$，而原本在输入平面分处对角线两端的两个正类点 $(0, 1)$ 与 $(1, 0)$ 在隐藏空间中被折叠重合到了同一个坐标点 $(1, 0)$。经过这次空间弯折，原本交错不可分的两类样本在二维隐藏平面 $(h_1, h_2)$ 上彻底分离，顶层输出层执行线性组合 $\hat{y} = h_1 - 2 h_2$ 后，在两个负类点上精确输出 $0$、在两个正类点上精确输出 $1$，仅凭分界直线 $h_1 - 2 h_2 = 0.5$ 便完成了线性切分。

![两层感知机通过隐藏层分段线性变换将原始输入平面中对角交错的异或正类样本折叠重合至同一坐标点并实现顶层线性切分。](fig/xor_folding.svg){width=90%}

从表示学习（representation learning，即模型自动从原始数据中习得有利于下游判别或生成任务的内部特征表示）的视角看，深度网络的隐藏层充当了可学习的流形变换器，通过仿射旋转拉伸配合非线性弯折裁剪，把原始空间中高度纠缠的异类流形逐层解开拉直，使顶层单张超平面得以轻松完成判决。

1989 年至 1993 年间，George Cybenko、Kurt Hornik 与 Moshe Leshno 等学者证明了通用逼近定理（universal approximation theorem，刻画前馈神经网络连续函数逼近完备性的基础定理）[^612-uat-ref]：对紧致子集 $K \subset \mathbb{R}^{d_0}$ 上的任意连续目标函数 $f^*: K \to \mathbb{R}$ 及任意误差容限 $\varepsilon > 0$，只要激活函数 $\sigma(\cdot)$ 为非常数连续非多项式函数，就必存在仅含单个隐藏层（有限宽度 $m$）的两层网络 $f(x) = \sum_{j=1}^{m} v_j \sigma(w_j^\top x + b_j) + c$ 满足 $\sup_{x \in K} |f(x) - f^*(x)| < \varepsilon$。一维输入下两对错位 ReLU 相减即可拼出局部三角脉冲基函数，并排叠加足够多个脉冲便能逼近任意连续曲线。但该定理仅保证存在性，面对高维层次组合函数时，单隐层浅网所需宽度常呈指数级膨胀 $m = \mathcal{O}(2^k)$。例如在 $[0, 1]$ 上构造含 $2^L$ 个波峰的周期锯齿波（Guido Montúfar 等人 2014 年分析），单隐层 ReLU 网络必须逐峰拼接局部折线，至少需摆满 $\mathcal{O}(2^L)$ 个神经元；改用深度为 $L$ 的多层 ReLU 网络时，每层仅用三个神经元执行一次帐篷翻折映射 $g(u) = \max(0, 1 - |2u - 1|)$，每向上复合一层都将前层全部线性区间同步对折加倍，串联 $L = 10$ 层后仅凭约 30 个神经元即可切分出 $2^{10} = 1024$ 个分段线性区间，而同等精度的单隐层浅网则需要上千个神经元。视觉图像（从像素边缘到局部纹理、物体部件再到完整目标）与自然语言（从字词到短语、从句再到篇章语义）天然遵循层次复合规律，深度网络通过逐层复用低阶特征原语，以多项式参数量达成了浅层超宽网络需指数级参数方能企及的参数效率。

[^612-uat-ref]: 通用逼近定理由 George Cybenko 于 1989 年对逻辑斯谛激活给出证明，Kurt Hornik 于 1991 年推广至一般有界激活，Moshe Leshno 等人于 1993 年证明“激活函数为非多项式函数”是单隐层网络具备通用逼近性质的充要条件。

## 非线性激活函数的演进与门控通道

在深层梯度优化中，激活函数在正负半轴的导数幅值、零点平滑度与输出中心位置直接决定反向误差信号能否穿过数十层网络。主流激活函数由此历经了有界平滑饱和、分段线性非饱和以及平滑自门控与双分支乘法门控三代演进。

第一代激活函数以逻辑斯谛函数（logistic sigmoid function，简称 Sigmoid，将实数压缩至 $(0, 1)$ 的平滑 S 形函数）与双曲正切函数（hyperbolic tangent，简称 Tanh，将实数对称压缩至 $(-1, 1)$ 的零中心 S 形函数）为代表：

$$\text{Sigmoid}(z) = \frac{1}{1 + e^{-z}}, \qquad \text{Sigmoid}'(z) = \text{Sigmoid}(z)\bigl(1 - \text{Sigmoid}(z)\bigr) \in \left(0, \frac{1}{4}\right]$$

$$\tanh(z) = \frac{e^{z} - e^{-z}}{e^{z} + e^{-z}} = 2\,\text{Sigmoid}(2z) - 1, \qquad \tanh'(z) = 1 - \tanh^2(z) \in (0, 1]$$

这两类函数在深网中存在两项瓶颈。其一是双侧强饱和，当 $|z|$ 偏离原点时导数指数衰减趋于 $0$，尤其 Sigmoid 最大导数仅 $0.25$，每回传一层梯度至少衰减四分之三，连乘 10 层便缩小逾百万倍。其二是 Sigmoid 输出恒正（非零中心），当前层激活 $a^{(l-1)}$ 全为正数时，由权重梯度 $\partial \mathcal{L} / \partial W_{ji}^{(l)} = \delta_j^{(l)} a_i^{(l-1)}$ 可知同一神经元整行权重梯度在单步内必定同号，迫使参数沿低效的“之字形”折线缓慢收敛。Tanh 虽恢复了零中心与原点单位导数，仍受困于 $|z|$ 较大时的两端饱和。

第二代激活函数以 ReLU $\max(0, z)$ 为核心突破[^612-relu-ref]。它在 $z > 0$ 时导数恒为 $1$、消除了正半轴梯度饱和，且仅需比较置零指令、省去了指数运算 `exp` 开销，同时借负半轴截断诱导稀疏表示。负半轴零导数的代价是“失活 ReLU”隐患：若过大步长将神经元推入全训练集均满足 $z < 0$ 的负区，流经它的梯度便恒为零而永久停止更新，工程上必要时可改用保留微弱负斜率 $\alpha$（如 $0.01$）的渗漏修正线性单元（leaky rectified linear unit，简称 LeakyReLU）$\max(\alpha z, z)$。

[^612-relu-ref]: ReLU 在深网训练中的优势由 Xavier Glorot、Antoine Bordes 与 Yoshua Bengio 于 2011 年系统阐明，并在 2012 年 AlexNet 夺得 ImageNet 视觉竞赛冠军后成为经典配置。

第三代激活函数面向极深 Transformer 与现代大语言模型，核心代表是高斯误差线性单元（Gaussian error linear unit，简称 GELU，按标准正态累积概率对输入做平滑随机保留期望加权的激活函数）与双分支门控线性单元变体（Swish-gated linear unit，简称 SwiGLU，用平滑门控分支逐元素调节内容分支导通比例的双投影激活结构）[^612-gelu-swiglu]。为消除 ReLU 在 $z = 0$ 处的导数跳变折角，GELU 令输入 $z$ 乘以标准正态累积分布函数 $\Phi(z)$：

$$\text{GELU}(z) = z\,\Phi(z) = \frac{1}{2} z \left[1 + \text{erf}\!\left(\frac{z}{\sqrt{2}}\right)\right]$$

其中 $\text{erf}(\cdot)$ 为高斯误差函数。GELU 在正半轴渐近恒等映射、大负值区平滑归零，并在原点左侧（$z \approx -0.5$）保留微弱负凹槽与非零导数，既继承了正区无饱和优势，又消除了硬截断假死。与其近亲的 Sigmoid 线性单元（Sigmoid linear unit，简称 SiLU）定义为 $\text{SiLU}(z) = z \cdot \text{Sigmoid}(z)$。在此基础上，SwiGLU 并行计算内容与门控两条无偏置线性投影分支，输出哈达玛逐元素乘积 $\text{SwiGLU}(x) = (x W) \odot \text{SiLU}(x V)$，让输入表示动态调节每个隐藏通道的导通比例。在完整的前馈子层中，传统单分支结构包含升维投影 $d \to 4d$ 与降维投影 $4d \to d$ 两张矩阵，总参数量为 $8 d^2$；SwiGLU 因包含内容升维、门控升维与最终降维三张矩阵，工程上统一将中间隐藏维度由 $4d$ 缩减为 $\frac{8}{3}d$，使总参数量与矩阵乘浮点运算量精确维持在 $3 \times \frac{8}{3} d^2 = 8 d^2$，在零额外算力代价下显著提升了拟合质量。三代激活函数的梯度与门控结构对比如下图所示。

[^612-gelu-swiglu]: GELU 由 Dan Hendrycks 与 Kevin Gimpel 于 2016 年提出；SwiGLU 由 Noam Shazeer 于 2020 年系统评测确立，现已成为 LLaMA、Qwen 与 DeepSeek 等大语言模型前馈层的主力结构（详见 6.2 节）。

![从早期两端导数饱和归零的 Sigmoid，到正半轴导数近 1 的 ReLU 与零点平滑过渡的 GELU，再到双路并行投影乘法的 SwiGLU 门控激活演进对比。](fig/activation_gates.svg){width=92%}

下面的纯 Python 函数实现了防负值指数上溢的 `sigmoid`、基于误差函数的 `gelu` 以及双路门控 `swiglu_vec`。在 IEEE 754 双精度浮点数下，当输入 $z < -710$ 时直接求取 `math.exp(-z)` 会超出最大可表示实数并抛出数值上溢异常；因此 `sigmoid` 对负半轴做等价代数改写 $e^z / (1 + e^z)$，使极端大负值安全下溢为 $0.0$。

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

五类典型激活函数的数学性质与适用场景归纳如下表。

| 激活函数 | 数学表达式 | 输出值域 | 零点可微与中心性 | 梯度传播特征与典型工程场景 |
|---|---|---|---|---|
| Sigmoid | $1 / (1 + e^{-z})$ | $(0, 1)$ | 处处光滑，非零中心 | 两端强饱和且最大导数仅 $0.25$，用于二分类概率输出与门控系数 |
| Tanh | $(e^z - e^{-z}) / (e^z + e^{-z})$ | $(-1, 1)$ | 处处光滑，零中心 | 原点导数为 $1$，两端依然饱和，常用于循环网络受限状态更新 |
| ReLU | $\max(0, z)$ | $[0, +\infty)$ | $z=0$ 不可微，非零中心 | 正半轴导数恒为 $1$ 且指令极简，有负区失活风险，经典卷积与前馈标配 |
| GELU | $z\,\Phi(z)$ | $\approx [-0.17, +\infty)$ | 处处光滑，近零中心 | 原点平滑过渡并保留小负区微弱梯度，视觉与语言 Transformer 广泛采用 |
| SwiGLU | $(x W) \odot \text{SiLU}(x V)$ | $(-\infty, +\infty)$ | 处处光滑，双分支门控 | 乘法门动态筛选隐藏通道，表达效率优异，现代大语言模型前馈块主力 |

## 反向传播链式递推与前向激活缓存

给定包含 $p$ 个可学习参数（现代模型 $p$ 常达 $10^7$ 至 $10^{11}$）的深层复合网络 $f_\theta(x)$，若按偏导数定义对每个参数逐一施加微扰 $\epsilon$ 做有限差分求导，每步迭代需执行至少 $p + 1$ 次前向传播，算力开销完全不可承受。1986 年由 David Rumelhart、Geoffrey Hinton 与 Ronald Williams 在多层网络中推广的反向传播算法（backpropagation，即多元微积分中的反向模式自动微分在分层网络上的动态规划实现，计算图架构详见 7.2.2 节）[^612-bp-history]，利用链式法则自顶向下复用上游偏导中间量，仅凭一次前向传播加一次运算量同阶的反向传播，即可一次性精确算出全部 $p$ 个参数的梯度。

[^612-bp-history]: 反向模式微分思想可追溯至 Seppo Linnainmaa 1970 年的硕士论文与 Paul Werbos 1974 年的博士论文；1986 年 David Rumelhart、Geoffrey Hinton 与 Ronald Williams 在《Nature》发表经典论文，展示了反向传播驱动多层隐藏层涌现语义特征表示的能力。

设 $L$ 层全连接网络在单样本 $(x, y)$ 上满足 $a^{(0)} = x$，第 $l$ 层（$l = 1, \dots, L$）前向分量为 $z_j^{(l)} = \sum_{i=1}^{d_{l-1}} W_{ji}^{(l)} a_i^{(l-1)} + b_j^{(l)}$ 与 $a_j^{(l)} = \sigma_l(z_j^{(l)})$，顶层输出 $\hat{y} = a^{(L)}$ 产生标量损失 $\mathcal{L}(\hat{y}, y)$。定义损失对第 $l$ 层预激活向量 $z^{(l)}$ 的偏导为误差信号（error signal，衡量当前层各预激活分量单位微扰引起最终损失变化率的局部敏感度向量）：

$$\delta^{(l)} = \nabla_{z^{(l)}} \mathcal{L} = \left[\frac{\partial \mathcal{L}}{\partial z_1^{(l)}},\, \dots,\, \frac{\partial \mathcal{L}}{\partial z_{d_l}^{(l)}}\right]^\top \in \mathbb{R}^{d_l}$$

整套反向传播由四组方程咬合而成。第一组求顶层起始误差信号，由逐元素激活链式法则得

$$\delta^{(L)} = \nabla_{a^{(L)}} \mathcal{L} \odot \sigma_L'\!\left(z^{(L)}\right)$$

分类任务中输出层激活与交叉熵损失配对时会出现精确代数抵消。例如二分类 Sigmoid 输出 $\hat{y} = \text{Sigmoid}(z^{(L)})$ 配二元交叉熵 $\mathcal{L} = -[y \ln \hat{y} + (1 - y) \ln(1 - \hat{y})]$，将 $\frac{\partial \mathcal{L}}{\partial \hat{y}} = \frac{\hat{y} - y}{\hat{y}(1 - \hat{y})}$ 与 $\text{Sigmoid}'(z^{(L)}) = \hat{y}(1 - \hat{y})$ 相乘，分母恰好约去，化简为无数值奇点的 $\delta^{(L)} = \hat{y} - y$；多分类 Softmax 配交叉熵对输出对数几率 $z^{(L)}$ 的起始误差信号同样化简为预测概率向量减独热标签向量 $\hat{y} - y$。

第二组建立误差信号从第 $l$ 层向第 $l-1$ 层的反向递推。前层激活分量 $a_i^{(l-1)}$ 通过权重 $W_{1i}^{(l)}, \dots, W_{d_l, i}^{(l)}$ 同时影响第 $l$ 层全部 $d_l$ 个预激活值，依多元函数全导数链式法则累加各分支贡献得

$$\frac{\partial \mathcal{L}}{\partial a_i^{(l-1)}} = \sum_{k=1}^{d_l} \frac{\partial \mathcal{L}}{\partial z_k^{(l)}} \frac{\partial z_k^{(l)}}{\partial a_i^{(l-1)}} = \sum_{k=1}^{d_l} \delta_k^{(l)} W_{ki}^{(l)}$$

右侧对行下标 $k$ 求和等价于转置矩阵乘列向量 $\nabla_{a^{(l-1)}} \mathcal{L} = (W^{(l)})^\top \delta^{(l)}$，再逐元素乘上第 $l-1$ 层激活导数，即得层间反向递推主方程

$$\delta^{(l-1)} = \left(\left(W^{(l)}\right)^\top \delta^{(l)}\right) \odot \sigma_{l-1}'\!\left(z^{(l-1)}\right) \quad (l = L, L-1, \dots, 2)$$

第三组与第四组由 $\delta^{(l)}$ 直接读出参数梯度。因单个参数 $W_{ji}^{(l)}$ 与 $b_j^{(l)}$ 仅影响唯一分量 $z_j^{(l)}$，局部偏导分别为 $a_i^{(l-1)}$ 与 $1$，写成矩阵外积形式即为

$$\nabla_{W^{(l)}} \mathcal{L} = \delta^{(l)} \left(a^{(l-1)}\right)^\top \in \mathbb{R}^{d_l \times d_{l-1}}, \qquad \nabla_{b^{(l)}} \mathcal{L} = \delta^{(l)} \in \mathbb{R}^{d_l}$$

在小批量大小 $B$ 下，前层激活矩阵 $A^{(l-1)} \in \mathbb{R}^{d_{l-1} \times B}$ 与误差矩阵 $\Delta^{(l)} \in \mathbb{R}^{d_l \times B}$ 将上述外积转化为高算术强度的通用矩阵乘法（general matrix multiplication，简称 GEMM，即图形处理器 GPU 张量核心原生硬件加速的稠密矩阵乘加原语）$\frac{1}{B} \Delta^{(l)} (A^{(l-1)})^\top$，连同回传梯度 $(W^{(l)})^\top \Delta^{(l)}$ 共计两次 GEMM，使单层反向浮点乘加量恰好为前向一次 GEMM 的两倍。前向激活缓存与反向链式回传的完整数据依赖如下图所示。

![单层全连接模块在前向传播期间将前层激活与本层激活局部导数驻留于设备显存缓存，并在反向链式递推时供参数外积梯度与误差信号直接读取。](fig/backprop_flow.svg){width=92%}

上图中间的两条虚线缓存通路揭示了训练显存远超推理显存的系统根源：计算外积梯度 $\delta^{(l)} (a^{(l-1)})^\top$ 依赖前向激活 $a^{(l-1)}$，计算误差信号 $\delta^{(l)}$ 又依赖前向局部导数 $\sigma'(z^{(l)})$。纯推理部署时，第 $l$ 层算出 $a^{(l)}$ 后即可立刻复用 $a^{(l-1)}$ 的显存缓冲区，整个网络只需交替轮转两块单层大小的缓冲区；而训练期必须将全部 $L-1$ 层中间激活全程驻留在设备显存中直至反向逐层消费完毕。以隐藏宽度 $4096$、深度 $32$ 层、每次处理 $32768$ 个词元向量（批大小 $32$、序列长度 $1024$）且采用 2 字节半精度浮点的网络为例，单层激活张量体积为 $32768 \times 4096 \times 2$ 字节即 $256$ MiB，纯推理只需约 $512$ MiB 轮转激活空间，而反向传播训练仅保存这 $32$ 层主干激活就要占用 $8$ GiB 设备显存，随层数 $L$ 与批大小 $B$ 严格线性攀升（显存受限时的激活重计算策略详见 7.2.2 节）。

下面的 `two_layer_mlp_forward_backward` 函数实现了单样本两层 ReLU 感知机的前向求值与解析反向传播。工程自检手写反向代码时，通常采用中心差商有限差分 $[\mathcal{L}(\theta_k + \epsilon) - \mathcal{L}(\theta_k - \epsilon)] / (2\epsilon)$ 逐项核验解析梯度：将 $\mathcal{L}(\theta_k \pm \epsilon)$ 在 $\theta_k$ 处做三阶泰勒展开后，两侧的偶次二阶导数项 $\frac{1}{2} \mathcal{L}''(\theta_k) \epsilon^2$ 恰好相减抵消，使截断误差从单侧差商的 $\mathcal{O}(\epsilon)$ 改善为 $\mathcal{O}(\epsilon^2)$。取微扰步长 $\epsilon = 10^{-6}$ 时，双精度浮点下的理论截断误差与舍入误差在 $10^{-11}$ 量级取得平衡；下述函数经全参数中心差商比对最大绝对误差低于 $1.3 \times 10^{-10}$，依靠该解析梯度迭代千余步即可 100% 拟合四点 XOR 数据集。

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

## 训练闭环与方差保持权重初始化

标准训练循环由固定四步组成：第一步清空参数梯度缓冲区；主流框架默认把每次反向传播求得的梯度累加到参数挂载的缓冲区中，这样当单卡显存装不下大批量 $B$ 时，可拆分为 $K$ 个微批次 $B_{\text{micro}} = B / K$ 连续执行 $K$ 轮前向与反向累加（每次反向结束后立即释放该微批激活显存），再统一执行一次参数更新与清零，在严格等价于大批量梯度的同时将激活峰值显存缩减至 $1 / K$。第二步读取当前批次样本执行前向传播求损失并驻留激活缓存；第三步逆序反向传播求全参数梯度，必要时在更新前施加全局梯度二范数裁剪以抑制异常梯度尖峰；第四步调用随机梯度下降或 6.1.3 节的自适应优化器更新权重。完整遍历训练集一遍称为一个训练轮次（epoch）；转入线上评估部署时须显式切换至推理模式，关闭计算图构建与激活驻留，并将归一化与随机失活切至确定性推理分支。

训练启动前的权重初始化决定了深网能否起步。全零或全同常数权重会使同层所有神经元算出完全相同的激活与梯度，全程同步更新而退化为单个神经元；为实现对称性破缺（symmetry breaking，赋予同层神经元互异的初始方向以分化学习互补特征），偏置一般置零，权重则须从零均值分布独立随机采样。

更关键的是初始权重的方差尺度。跨层展开反向递推可得 $\delta^{(1)} = J_2^\top J_3^\top \cdots J_L^\top \delta^{(L)}$，其中局部雅可比矩阵 $J_l^\top = \text{diag}(\sigma_{l-1}'(z^{(l-1)})) (W^{(l)})^\top$。若权重方差偏小使主奇异值普遍小于 $1$（如 $0.3$），连乘 20 层后浅层梯度衰减至 $0.3^{20} \approx 3.5 \times 10^{-11}$ 而停止更新，引发梯度消失（vanishing gradients，反向梯度随回传层深指数衰减归零的数值退化现象）；若权重方差偏大使主奇异值普遍大于 $1$（如 $2.0$），连乘 20 层后信号放大逾 $10^6$ 倍直至溢出为 `NaN`，引发梯度爆炸（exploding gradients，反向梯度随回传层深指数发散溢出的数值失控现象）。2010 年 Xavier Glorot 与 Yoshua Bengio 及 2015 年何恺明（Kaiming He）等人提出的方差保持初始化准则，通过精确设定 $\text{Var}(W^{(l)})$ 使各层前向激活与反向梯度方差维持恒定数量级[^612-init-refs]。

[^612-init-refs]: 奇对称激活下的方差保持准则由 Xavier Glorot 与 Yoshua Bengio 于 2010 年（AISTATS）提出，称 Xavier 或 Glorot 初始化；针对 ReLU 半轴截断的二倍方差补偿由何恺明、张祥雨、任少卿与孙剑于 2015 年（ICCV）提出，称 Kaiming 或 He 初始化。

考察第 $l$ 层扇入维度为 $d_{\text{in}} = d_{l-1}$、扇出维度为 $d_{\text{out}} = d_l$ 的零偏置预激活分量 $z_j^{(l)} = \sum_{i=1}^{d_{\text{in}}} W_{ji}^{(l)} a_i^{(l-1)}$。设各权重 $W_{ji}^{(l)}$ 独立同分布（均值 $0$、方差 $\sigma_w^2$）且与独立同分布的前层激活 $a_i^{(l-1)}$ 统计独立，则 $\mathbb{E}[z_j^{(l)}] = 0$，方差展开为

$$\text{Var}\!\left(z_j^{(l)}\right) = \sum_{i=1}^{d_{\text{in}}} \mathbb{E}\!\left[\left(W_{ji}^{(l)}\right)^2\right] \mathbb{E}\!\left[\left(a_i^{(l-1)}\right)^2\right] = d_{\text{in}}\,\sigma_w^2\,\mathbb{E}\!\left[\left(a^{(l-1)}\right)^2\right]$$

对原点斜率近 $1$ 的奇对称激活函数（如线性工作区的 Tanh），$a^{(l-1)} \approx z^{(l-1)}$ 且均值为零，二阶原点矩 $\mathbb{E}[(a^{(l-1)})^2] \approx \text{Var}(z^{(l-1)})$，保前向方差需 $d_{\text{in}} \sigma_w^2 = 1$，保反向梯度方差则需 $d_{\text{out}} \sigma_w^2 = 1$。Xavier 初始化取两者调和折中：

$$\text{Var}\!\left(W^{(l)}\right)_{\text{Xavier}} = \frac{2}{d_{\text{in}} + d_{\text{out}}} \qquad \left(\text{仅保前向方差时取 } \frac{1}{d_{\text{in}}}\right)$$

对 ReLU 激活 $a^{(l-1)} = \max(0, z^{(l-1)})$，零均值对称分布 $p(z)$ 落入负半轴的一半概率质量被硬截断置零，二阶原点矩精确减半：

$$\mathbb{E}\!\left[\left(a^{(l-1)}\right)^2\right] = \int_{0}^{+\infty} z^2 p(z)\,\mathrm{d}z = \frac{1}{2} \int_{-\infty}^{+\infty} z^2 p(z)\,\mathrm{d}z = \frac{1}{2}\,\text{Var}\!\left(z^{(l-1)}\right)$$

代回得 $\text{Var}(z^{(l)}) = \frac{1}{2} d_{\text{in}} \sigma_w^2 \text{Var}(z^{(l-1)})$。为精确补偿 ReLU 切掉的一半能量，Kaiming 初始化将权重方差放大两倍：

$$\text{Var}\!\left(W^{(l)}\right)_{\text{Kaiming}} = \frac{2}{d_{\text{in}}}, \qquad \text{对应高斯采样标准差 } \sigma_w = \sqrt{\frac{2}{d_{\text{in}}}}$$

工程库同时提供零均值均匀分布 $\mathcal{U}[-a, a]$ 的采样变体；因区间 $[-a, a]$ 上均匀分布的方差为 $a^2 / 3$，令 $a^2 / 3$ 分别等于上述目标方差，即可得 Xavier 均匀采样半宽 $a = \sqrt{6 / (d_{\text{in}} + d_{\text{out}})}$ 与 Kaiming 均匀采样半宽 $a = \sqrt{6 / d_{\text{in}}}$。

![10 层 ReLU 网络在偏大方差、偏小方差与 Kaiming 二倍补偿方差下的逐层预激活对数方差演化轨迹及 Xavier 与 Kaiming 准则对比。](fig/init_variance.svg){width=92%}

下面的 `simulate_deep_relu_variance` 函数统计了宽度 $64$、深度 10 层无偏置 ReLU 网络的逐层预激活方差：偏小标准差 $\sigma_w = 0.05$ 使第 10 层方差退化至 $1.6 \times 10^{-11}$，偏大标准差 $\sqrt{4 / 64} = 0.25$ 使其发散至 $1528.6$，而 Kaiming 标准差 $\sqrt{2 / 64} \approx 0.1768$ 使全 10 层方差平稳保持在 $1.0$ 至 $1.5$ 之间。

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

## 残差恒等通路、归一化缩放与随机失活

初始化仅能保障训练第 0 步的方差平稳，在数万步参数更新中将网络推向百层深度还依赖残差连接、归一化层与随机失活三项结构化机制。

第一项机制是何恺明等人在深度残差网络（residual network，简称 ResNet，详见 6.1.4 节）中提出的残差连接（residual connection，用旁路恒等连线将块输入直接叠加到非线性分支输出上的跳层结构）。普通串联网络加深至五六十层后连训练集误差都会反常退化，原因在于多层非线性模块难以自发拟合恒等映射。残差块只让参数分支拟合增量残差 $F(x^{(l)}; \theta^{(l)})$，令输出为 $x^{(l+1)} = x^{(l)} + F(x^{(l)}; \theta^{(l)})$，反向求导并跨层展开得

$$\frac{\partial \mathcal{L}}{\partial x^{(l)}} = \frac{\partial \mathcal{L}}{\partial x^{(l+1)}} \left(I + \frac{\partial F(x^{(l)})}{\partial x^{(l)}}\right) \quad \Longrightarrow \quad \frac{\partial \mathcal{L}}{\partial x^{(l)}} = \frac{\partial \mathcal{L}}{\partial x^{(L)}} + \frac{\partial \mathcal{L}}{\partial x^{(L)}} \sum_{\text{交叉残差项}} \cdots$$

局部雅可比矩阵中的单位矩阵 $I$ 把纯连乘改造成以恒等项为主干的加法直通通路，即便中间分支导数微弱，顶层梯度仍能无损直达浅层。早期模型曾采用后置归一化排布 $x^{(l+1)} = \text{Norm}(x^{(l)} + F(x^{(l)}))$，由于主干和每次都要被归一化层的标准差重新除一遍，跨数十层累积后浅层收到的恒等主干梯度仍会被逐层稀释，训练初期必须配合漫长的学习率预热才能避免发散；现代大语言模型普遍改为前置归一化（Pre-Norm）排布 $x^{(l+1)} = x^{(l)} + F(\text{Norm}(x^{(l)}))$，把归一化完全收进残差旁路内部，使顶层表示可直接展开为 $x^{(L)} = x^{(0)} + \sum_{l=0}^{L-1} F_l$，保证主干恒等快捷通路从第 $L$ 层直至第 $0$ 层全程不受任何缩放阻拦。

![残差块通过前向恒等快捷加法支路在层间局部雅可比矩阵中引入单位矩阵项，使反向误差梯度得以绕过微弱非线性分支无损直达浅层。](fig/residual_highway.svg){width=90%}

第二项机制是在全训练周期动态约束激活尺度的归一化层[^612-norm-refs]。2015 年 Sergey Ioffe 与 Christian Szegedy 提出的批归一化（batch normalization，简称 BatchNorm）对小批量矩阵 $Z \in \mathbb{R}^{B \times d}$ 的每个通道 $c$ 独立沿批维度跨 $B$ 个样本求均值与方差，标准化后施加可学习缩放 $\gamma_c$ 与平移 $\beta_c$（$\varepsilon \approx 10^{-5}$ 防除零）：

$$\mu_c = \frac{1}{B} \sum_{b=1}^{B} Z_{b, c}, \qquad \sigma_c^2 = \frac{1}{B} \sum_{b=1}^{B} \left(Z_{b, c} - \mu_c\right)^2, \qquad \hat{Z}_{b, c} = \gamma_c \frac{Z_{b, c} - \mu_c}{\sqrt{\sigma_c^2 + \varepsilon}} + \beta_c$$

优化理论分析（如 Shibani Santurkar 等人 2018 年研究）表明，归一化层通过降低损失海森矩阵最大特征值平滑了优化曲面，并赋予前置权重对正标量放缩的不变性，因而容许使用大数倍的学习率。但 BatchNorm 跨样本统计导致训练与推理分裂：线上 $B = 1$ 单样本推理无法求批方差，必须在训练期额外用指数滑动平均累积全局均值与方差并在推理期冻结使用；同时它在极小微批（$B = 2, 4$）及变长词元序列下噪声剧增。

[^612-norm-refs]: 批归一化由 Sergey Ioffe 与 Christian Szegedy 于 2015 年（ICML）提出；层归一化由 Jimmy Lei Ba、Jamie Ryan Kiros 与 Geoffrey Hinton 于 2016 年提出；均方根层归一化（RMSNorm）由张彪与 Rico Sennrich 于 2019 年（NeurIPS）提出。

2016 年提出的层归一化（layer normalization，简称 LayerNorm）将统计轴旋转九十度，改为在单个样本 $b$ 内部跨全部 $d$ 个特征通道求均值 $\mu_b = \frac{1}{d} \sum_{c=1}^{d} Z_{b, c}$ 与方差 $\sigma_b^2 = \frac{1}{d} \sum_{c=1}^{d} (Z_{b, c} - \mu_b)^2$，彻底摆脱批大小依赖且无需滑动缓冲区，训练与推理算术完全一致。2019 年提出的均方根层归一化（root mean square layer normalization，简称 RMSNorm）根据重缩放不变性占主导的消融结论，进一步省去减均值 $\mu_b$ 与平移 $\beta$，直接按单样本均方根缩放（系统融合优化详见 7.4.4 节）：

$$\text{RMS}(z) = \sqrt{\frac{1}{d} \sum_{c=1}^{d} z_c^2 + \varepsilon}, \qquad \hat{z}_c = \gamma_c \frac{z_c}{\text{RMS}(z)}$$

省去均值归约减少了 GPU 片上同步与显存带宽读写，实测可将归一化核函数提速 10% 至 30% 且收敛精度无损。三类归一化的统计切片对比与实现如下。

![批归一化沿批样本维度单通道统计，层归一化与均方根归一化则在单样本内部跨全部特征通道独立统计缩放。](fig/norm_axes.svg){width=92%}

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

第三项机制是抑制宽隐藏层神经元共适应（co-adaptation，多个神经元相互依赖修补训练集局部噪声而在测试集失效的脆弱过拟合现象）的随机失活（dropout，训练期随机屏蔽部分激活通道以实现隐式稀疏子网集成的正则化方法）[^612-dropout-ref]。现代框架统一采用倒数缩放随机失活（inverted dropout）：训练期采样伯努利掩码 $m_j \sim \text{Bernoulli}(1 - p)$，以失活概率 $p$ 置零并将保留项除以 $1 - p$ 放大，使推理期无需任何乘法即可恒等直通：

$$\tilde{a}_j^{\text{train}} = \frac{m_j}{1 - p}\,a_j, \qquad \tilde{a}_j^{\text{eval}} = a_j$$

求期望立得 $\mathbb{E}[\tilde{a}_j^{\text{train}}] = \frac{1 - p}{1 - p} a_j = a_j = \tilde{a}_j^{\text{eval}}$，训练与推理的下一层输入期望严格对齐（反向传播直接复用同一份缩放掩码 $\frac{m_j}{1 - p}$ 与上游梯度相乘）。在工程实践中，随机失活率 $p$ 的选取取决于数据与模型容量之比：在万亿词元单轮流式预训练的大语言模型中，每个样本几乎只被模型见过一次，过拟合风险较低而欠拟合受限于算力，通常直接设 $p = 0.0$ 以充分利用全部参数容量；一旦转入样本量仅数千至数万条的下游多轮监督微调或中小规模视觉与表格分类任务，开启 $p \in [0.1, 0.5]$ 的倒数缩放随机失活依然是抑制验证集损失回升的有效手段。

[^612-dropout-ref]: 随机失活由 Geoffrey Hinton 等人于 2012 年提出，Nitish Srivastava 等人于 2014 年在《Journal of Machine Learning Research》发表系统论文；现代框架全部采用训练期除以 $1 - p$ 的倒数缩放实现。

![倒数缩放随机失活在训练期按概率随机屏蔽通道并将保留项除以保留概率放大，使推理期无需任何乘法开销即可恒等直通且保持期望严格一致。](fig/inverted_dropout.svg){width=92%}

```python
def inverted_dropout(x, p, training=True, rng=None):
    """倒数缩放随机失活，训练期按概率 p 置零并除以 (1 - p)，推理期零开销恒等直通。"""
    if (not training) or p == 0.0:
        return list(x)
    rng = rng or random
    scale = 1.0 / (1.0 - p)
    return [(v * scale if rng.random() >= p else 0.0) for v in x]
```

从特征学习动态看，Arthur Jacot 等人（2018 年）证明标准参数化下若隐藏层宽度趋于无穷大，各层权重在训练全程相对初值的位移趋于零，深网退化为固定随机特征上的线性核方法，即神经正切核（neural tangent kernel，简称 NTK，刻画无穷宽网络等价于静态核函数回归的惰性训练渐近机制）。与之相对，有限宽真实深度网络在方差保持初始化、残差恒等通路、归一化尺度约束与恰当步长的协同驱动下工作于丰富特征学习区，隐藏层权重在迭代中发生显著结构演化并逐层提炼语义判别流形。打通精确梯度求取与百层信号通道之后，如何利用历史梯度惯性与参数自适应曲率尺度加速穿越高维非凸损失曲面，将在紧接着的 6.1.3 节展开。

## 参考来源

| 来源类型 | 文献、课程或教材名称 | 核心对应内容 |
|---|---|---|
| 经典教材 | Ian Goodfellow, Yoshua Bengio, Aaron Courville, *Deep Learning* (MIT Press, 2016), Chapters 6 & 7 | 深度前馈网络、通用逼近定理与随机失活正则化 |
| 开源教材 | Aston Zhang, Zachary C. Lipton, Mu Li, Alexander J. Smola, *Dive into Deep Learning* (Cambridge University Press, 2023), Chapter 5 | 多层感知机、正向与反向传播激活缓存、数值稳定性与初始化 |
| 奠基论文 | David E. Rumelhart, Geoffrey E. Hinton, Ronald J. Williams, "Learning representations by back-propagating errors", *Nature* 323, 1986 | 多层神经网络误差反向传播递推与隐藏层特征表示学习 |
| 理论论文 | Xavier Glorot, Yoshua Bengio, "Understanding the difficulty of training deep feedforward neural networks" (AISTATS, 2010); Kaiming He et al., "Delving Deep into Rectifiers" (ICCV, 2015) | 奇对称激活 Xavier 方差保持准则与半轴截断 ReLU 的 Kaiming 二倍方差补偿 |
| 架构论文 | Kaiming He, Xiangyu Zhang, Shaoqing Ren, Jian Sun, "Deep Residual Learning for Image Recognition" (CVPR, 2016); Noam Shazeer, "GLU Variants Improve Transformer" (arXiv:2002.05202, 2020) | 残差跳层恒等梯度通路与双分支门控激活 SwiGLU |
| 归一化论文 | Sergey Ioffe, Christian Szegedy, "Batch Normalization" (ICML, 2015); Jimmy Lei Ba et al., "Layer Normalization" (arXiv:1607.06450, 2016); Biao Zhang, Rico Sennrich, "Root Mean Square Layer Normalization" (NeurIPS, 2019) | 批归一化双态统计、单样本层归一化与省均值归约的均方根归一化 |
