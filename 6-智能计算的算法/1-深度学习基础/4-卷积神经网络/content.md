# 卷积神经网络

在 6.1.1 至 6.1.3 中，我们已经建立了线性分类器与交叉熵损失、多层感知机（multilayer perceptron，简称 MLP）与反向传播、批归一化（batch normalization，简称 BN）与正则化机制，以及带动量的随机梯度下降和自适应优化器。由全连接层（fully connected layer）堆叠的多层感知机虽然具备通用函数逼近表达力，却默认将输入视作无序的一维平坦向量。面对具有二维空间网格与多通道结构的自然图像，直接展平整幅图像送入全连接层会遭遇两重根本障碍。第一重障碍是参数量随分辨率急剧膨胀，一幅 $224 \times 224$ 的三通道彩色图像展平后维度高达 $150528$，即便首层隐藏层仅设 $1024$ 个神经元，单层权重就需要超过 $1.54 \times 10^8$ 个参数，极易在有限样本上引发严重过拟合且耗尽显存。第二重障碍是展平操作抹去了像素间的二维邻域拓扑关联，画面左上角学到的边缘模式在目标平移至右下角后必须由另一组独立权重从头重新学习。本小节系统阐述卷积神经网络（convolutional neural network，简称 CNN）如何利用空间结构先验改造连接拓扑，并以架构演进为主线贯通从分类骨干到密集视觉感知的算法体系。

需要明确本小节与第 7 章的职责分工，本小节站在深度学习算法视角，聚焦卷积与池化的数学建模、反向传播微分结构、网络架构演进准则与下游视觉任务建模；至于图形处理器（GPU）与专用 AI 加速器如何在底层将卷积归约为通用矩阵乘法（Im2Col）、如何借 Winograd 快速变换削减乘法次数及如何设计端侧微内核，则留待 7.4.3 专门剖析。本小节按“算子数学原理—经典架构演进—密集视觉应用”三段脉络推进，整体逻辑如下图所示。

![本小节的逻辑结构导图。从全连接层展平图像引发参数剧增与空间拓扑丢失的痛点出发，依次剖析卷积与池化数学原理、瓶颈驱动的经典卷积网络架构演进，以及面向目标检测与像素级分割的密集视觉应用范式。](fig/roadmap.svg){width=94%}

全节第一部分将从自然图像的空间局部性与位置无关性出发，确立局部连接、权重共享与平移等变性三大归纳偏置，给出二维离散互相关与数学卷积的定义；随后推导多通道二维卷积在填充、步幅与空洞配置下的输出尺寸、参数量及乘加计算量公式，从稀疏矩阵视角阐明卷积反向传播规律，并对比 $1 \times 1$ 逐点卷积、分组卷积、深度可分离卷积、池化层与转置卷积的职责。

掌握单层算子性质后，第二部分将沿模型深度与算力瓶颈被逐一攻克的主线梳理经典架构演进。该部分将依次剖析 LeNet-5 的卷积与下采样交替原型、AlexNet 的非饱和激活与多卡训练跨越、VGGNet 堆叠 $3 \times 3$ 小核替代大核的感受野与参数核算、GoogLeNet / Inception 的多尺度分支及 $1 \times 1$ 瓶颈降维，重点推导 ResNet 如何借恒等残差跳层连接消除百层深网的优化退化，并延伸至融合现代宏观与微观设计的 ConvNeXt 架构及视觉迁移学习策略。

第三部分将把预训练卷积骨干推广至结构化密集视觉感知任务，对比 Faster R-CNN 两阶段区域提议检测与 YOLO、FCOS 单阶段密集检测的速度精度折中，详解边界框交并比与贪心非极大值抑制后处理算法，阐述全卷积网络、U-Net 对称跳跃拼接与特征金字塔网络如何兼顾深层语义与浅层精细边缘以完成像素级分割，并简述基于深层特征图的图像风格迁移。

读完本小节，读者应当能够定量解释局部感受野与空间权重共享如何消除参数膨胀并赋予特征提取平移等变性；能够运用填充、步幅、空洞与分组参数核算卷积层及深度可分离卷积的尺寸、参数量与乘加计算量，并说明卷积反向传播的微分结构；能够阐述从 VGG 小核堆叠、Inception 瓶颈降维到 ResNet 残差捷径与 ConvNeXt 演进的内在动因；能够对比两阶段与单阶段目标检测、编写交并比与非极大值抑制算法，并解释跨尺度跳跃融合在密集分割中的作用（正文末尾附有简明参考解答，供学完对照自检）。

## 空间归纳偏置与二维卷积数学模型

归纳偏置（inductive bias）是指学习算法为在有限样本外实现有效泛化而预先植入模型结构的领域假设。自然图像普遍服从两条物理统计先验，第一条是空间局部性（spatial locality），任意像素与紧邻像素在亮度与纹理走向上高度相关，识别边缘或角点只需采集局部邻域，无需在首层耦合相距数百像素的两端；第二条是特征模式的位置无关性（stationarity），无论鸟喙或车轮轮廓出现在画面何处，甄别该底层模式的局部滤波器理应完全一致。

卷积神经网络将这两条先验编码为三项结构特性。第一是局部连接（local connectivity），输出特征图上每个空间神经元仅连接前一层尺寸为 $K_H \times K_W$ 的局部矩形窗口，该输入邻域称为局部感受野（local receptive field）。第二是空间权重共享（weight sharing），同一输出通道内滑过全图所有位置的局部窗口全部复用同一组可学习卷积核权重（convolution kernel 或 filter），使参数总量与输入图像高宽彻底解耦。第三是由前两项共同导出的空间平移等变性（translation equivariance）。记 $T_{\Delta y, \Delta x}$ 为二维平移算子、$\mathcal{F}$ 为步幅为 $1$ 的卷积映射，忽略边界截断时对任意输入 $X$ 恒有

$$\mathcal{F}\!\left(T_{\Delta y, \Delta x}(X)\right) = T_{\Delta y, \Delta x}\!\left(\mathcal{F}(X)\right)$$

即输入目标平移多少像素，输出特征响应也随之移动同等空间位移且数值形态不变。需区分“平移等变性”与“平移不变性”（translation invariance）的分工，卷积骨干凭借平移等变性保留目标空间坐标以支撑定位和分割；分类网络末端再经池化下采样与全局平均汇聚抹平位置偏移，使最终类别概率呈现近似的平移不变性。全连接层与卷积层的拓扑对比及小核堆叠感受野扩张规律如下图所示。

![全连接层与卷积层的拓扑结构对比（左）以及两层 $3 \times 3$ 小卷积核堆叠扩张为 $5 \times 5$ 有效感受野的原理示意（右）。卷积层凭借局部窗口滑动与全图核权重共享消除参数膨胀并保持空间拓扑，深层神经元则通过级联局部连接捕获大范围上下文。](fig/receptive_field.svg){width=94%}

设单通道二维输入为 $X \in \mathbb{R}^{H_{\text{in}} \times W_{\text{in}}}$，卷积核为 $W \in \mathbb{R}^{K_H \times K_W}$。信号处理中的严格二维离散卷积需先将核沿行列同时翻转 $180^\circ$ 再滑窗乘加，即 $(X * W)[i, j] = \sum_{u=0}^{K_H - 1} \sum_{v=0}^{K_W - 1} X[i + u, j + v] \, W[K_H - 1 - u, K_W - 1 - v]$；相比之下，PyTorch、TensorFlow 等主流框架实现 `Conv2d` 时统一省去核翻转，直接执行二维离散互相关（cross-correlation）

$$Y[i, j] = (X \star W)[i, j] = \sum_{u=0}^{K_H - 1} \sum_{v=0}^{K_W - 1} X[i + u, j + v] \, W[u, v]$$

由于核矩阵 $W$ 从随机初值自动学习，若某任务的最优翻转卷积核为 $W^\star$，互相关网络只需收敛至其中心对称翻转核 $\tilde{W}^\star[u, v] = W^\star[K_H - 1 - u, K_W - 1 - v]$，两者表达空间完全重合[^conv-xcorr]。下文按深度学习惯例统一以互相关指代卷积前向运算。配套代码（纯 Python 教学示意实现与测试见仓库 `code/cnn_ops.py` 与 `code/test.py`）通过 `conv2d_single_channel` 与 `shift_2d` 数值验证了内部图案先平移再卷积与先卷积再平移的零误差等价性，如下所示。

[^conv-xcorr]: 信号处理强调核翻转是为了满足线性卷积结合律 $(A * B) * C = A * (B * C)$；深度网络每层后紧接非线性激活，结合律原本不适用，省去翻转令前向寻址更直接，仅在推导输入反向梯度时执行一次核翻转。

```python
def conv2d_single_channel(img, kernel, padding=0, stride=1):
    """在单通道二维特征图上执行带零填充与步幅的离散互相关滑动计算。"""
    h_in, w_in = len(img), len(img[0])
    kh, kw = len(kernel), len(kernel[0])
    h_pad, w_pad = h_in + 2 * padding, w_in + 2 * padding
    padded = [[0.0] * w_pad for _ in range(h_pad)]
    for r in range(h_in):
        for c in range(w_in):
            padded[r + padding][c + padding] = float(img[r][c])
    h_out = (h_pad - kh) // stride + 1
    w_out = (w_pad - kw) // stride + 1
    out = [[0.0] * w_out for _ in range(h_out)]
    for i in range(h_out):
        for j in range(w_out):
            acc = 0.0
            for u in range(kh):
                for v in range(kw):
                    acc += padded[i * stride + u][j * stride + v] * kernel[u][v]
            out[i][j] = acc
    return out


def shift_2d(grid, dy, dx):
    """将二维网格内容向下平移 dy 行、向右平移 dx 列，移入边界处填零。"""
    h, w = len(grid), len(grid[0])
    out = [[0.0] * w for _ in range(h)]
    for r in range(h):
        for c in range(w):
            sr, sc = r - dy, c - dx
            if 0 <= sr < h and 0 <= sc < w:
                out[r][c] = float(grid[sr][sc])
    return out
```

## 特征图尺度推导、矩阵微分与轻量化卷积池化

在多通道批量计算中，按通道优先排布（`NCHW`，内存布局详见 7.4.1）记输入张量为 $X \in \mathbb{R}^{N \times C_{\text{in}} \times H_{\text{in}} \times W_{\text{in}}}$，为生成 $C_{\text{out}}$ 个输出通道需配置四维核权重 $W \in \mathbb{R}^{C_{\text{out}} \times C_{\text{in}} \times K_H \times K_W}$ 与偏置 $b \in \mathbb{R}^{C_{\text{out}}}$。二维卷积通过三组几何超参数调控空间尺度与感受野。第一是零填充（padding，记为 $P$），在输入四周补 $P$ 圈零像素以抑制边界信息衰减并维持尺寸（当 $S = 1, D = 1$ 且奇数核取 $P = (K - 1)/2$ 时输出与输入等宽）。第二是步幅（stride，记为 $S$），规定滑窗每次移动的像素跨度，取 $S = 2$ 可在特征提取的同时将高宽各降采样一半。第三是空洞膨胀率（dilation，记为 $D$），在相邻核采样点间插入 $D - 1$ 个像素空隙（标准卷积 $D = 1$），无需增加参数或降低分辨率即可把单核覆盖跨度扩张为有效核宽 $K_{\text{eff}} = D(K - 1) + 1$。记补零后的输入为 $\tilde{X}$，多通道二维卷积前向公式为

$$Y[n, c_{\text{out}}, i, j] = b[c_{\text{out}}] + \sum_{c_{\text{in}}=0}^{C_{\text{in}}-1} \sum_{u=0}^{K_H - 1} \sum_{v=0}^{K_W - 1} \tilde{X}\!\left[n, c_{\text{in}}, \, i S + u D, \, j S + v D\right] W[c_{\text{out}}, c_{\text{in}}, u, v]$$

首窗口占据 $D(K_H - 1) + 1$ 个像素，剩余像素跨度每移动一步消耗 $S$ 个像素，故输出高 $H_{\text{out}}$ 与宽 $W_{\text{out}}$ 满足

$$H_{\text{out}} = \left\lfloor \frac{H_{\text{in}} + 2P - D(K_H - 1) - 1}{S} \right\rfloor + 1, \qquad W_{\text{out}} = \left\lfloor \frac{W_{\text{in}} + 2P - D(K_W - 1) - 1}{S} \right\rfloor + 1$$

标准卷积无偏置参数量为 $C_{\text{out}} C_{\text{in}} K_H K_W$（含偏置加 $C_{\text{out}}$），单样本前向在 $H_{\text{out}} W_{\text{out}}$ 个空间位置执行点积，总乘加运算次数（multiply-accumulate operations，简称 MACs）为 $\text{MACs}_{\text{conv}} = H_{\text{out}} W_{\text{out}} C_{\text{out}} C_{\text{in}} K_H K_W$。

从矩阵与微分视角看，固定权重 $W$ 时输出关于输入是严格线性映射。将输入与输出特征图拉直为列向量 $x, y$，不计偏置的卷积可写为稀疏双重分块托普利茨矩阵（doubly block Toeplitz matrix）乘法 $y = T_W x$。设标量损失 $\mathcal{L}$ 的上游梯度为 $g_y = \frac{\partial \mathcal{L}}{\partial y}$，按线性层链式法则，关于输入的反向梯度为 $g_x = T_W^\top g_y$，还原到二维空间等价于把核 $W$ 空间旋转 $180^\circ$ 并互换输入输出通道维后对上游梯度做卷积（$S > 1$ 时先在上游梯度像素间插零扩展，即转置卷积算子）；关于核权重的偏导数 $\frac{\partial \mathcal{L}}{\partial W[c_{\text{out}}, c_{\text{in}}, u, v]} = \sum_{n, i, j} \frac{\partial \mathcal{L}}{\partial Y[n, c_{\text{out}}, i, j]} \tilde{X}[n, c_{\text{in}}, i S + u D, j S + v D]$ 则等价于以输入特征图 $\tilde{X}$ 与上游梯度图做二维互相关，可见前向与两路反向计算共享同一套卷积原语（底层加速器免实例化稀疏矩阵的矩阵乘归约见 7.4.3）。

为解耦标准卷积同时承担的“空间邻域聚合”与“跨通道投影”职责并压缩开销，现代网络广泛使用三类轻量化变体。第一类是 $1 \times 1$ 逐点卷积（pointwise convolution），在每个像素位置独立共享一个 $C_{\text{in}} \to C_{\text{out}}$ 线性投影，用于瓶颈升降维与跨通道非线性交互。第二类是分组卷积（grouped convolution），把输入输出通道同步均分为 $G$ 组独立卷积，将参数量与计算量双双压至标准卷积的 $1 / G$。第三类是深度可分离卷积（depthwise separable convolution）[^mobilenet-dsc]，串联两步完成映射，先以分组数 $G = C_{\text{in}}$ 的逐通道空间卷积（depthwise convolution）提取各通道空间特征（耗费 $H_{\text{out}} W_{\text{out}} C_{\text{in}} K^2$），再接 $1 \times 1$ 逐点卷积融合跨通道信息（耗费 $H_{\text{out}} W_{\text{out}} C_{\text{in}} C_{\text{out}}$），总计算量相对标准卷积之比为

$$\frac{\text{MACs}_{\text{DSC}}}{\text{MACs}_{\text{conv}}} = \frac{1}{C_{\text{out}}} + \frac{1}{K^2}$$

取 $3 \times 3$ 核且 $C_{\text{out}} \ge 64$ 时可削减约 $8$ 至 $9$ 倍乘加量与参数，奠定了 MobileNet 等轻量化模型基础。配套代码中的核算函数如下所示。

[^mobilenet-dsc]: 深度可分离卷积由 Laurent Sifre（2014 年）提出，随后由 François Chollet 的 Xception 与 Andrew Howard 等人的 MobileNet（2017 年）推广至主流视觉骨干设计。

```python
def conv2d_shape_and_cost(h_in, w_in, c_in, c_out, k_size,
                          padding=0, stride=1, dilation=1, groups=1):
    """核算多通道二维卷积的输出空间尺寸、卷积核参数量与乘加运算次数。"""
    eff_k = dilation * (k_size - 1) + 1
    h_out = (h_in + 2 * padding - eff_k) // stride + 1
    w_out = (w_in + 2 * padding - eff_k) // stride + 1
    params = c_out * (c_in // groups) * k_size * k_size
    macs = h_out * w_out * params
    return {"h_out": h_out, "w_out": w_out, "params": params, "macs": macs}


def depthwise_separable_cost(h_in, w_in, c_in, c_out, k_size, padding=1, stride=1):
    """核算深度可分离卷积（逐通道空间卷积加逐点跨通道投影）的总参数与乘加量。"""
    dw = conv2d_shape_and_cost(h_in, w_in, c_in, c_in, k_size,
                               padding=padding, stride=stride, groups=c_in)
    pw = conv2d_shape_and_cost(dw["h_out"], dw["w_out"], c_in, c_out, 1)
    return {
        "h_out": dw["h_out"],
        "w_out": dw["w_out"],
        "params": dw["params"] + pw["params"],
        "macs": dw["macs"] + pw["macs"],
    }
```

无参数的池化层（pooling layer）按通道独立汇聚局部窗口统计量，最大池化（max pooling）提取窗口极值（反向梯度仅传给最大值坐标）以增强显著特征与微小形变鲁棒性，平均池化（average pooling）求窗口均值（反向梯度均分）。分类主干末端的全局平均池化（global average pooling，简称 GAP）直接将每个 $H \times W$ 特征通道求平均坍缩为单个标量，既免除了数千万参数的全连接头以防过拟合，又支持任意尺寸图像输入。而在需要放大特征分辨率的分割与生成模型中，转置卷积（transposed convolution）采用稀疏矩阵转置拓扑 $T_{W'}^\top$ 学习上采样滤波，输出高满足 $H_{\text{out}} = (H_{\text{in}} - 1) S - 2P + D(K_H - 1) + 1 + P_{\text{out}}$；为避免核宽 $K$ 不被步幅 $S$ 整除导致重叠不均的棋盘伪影，工程上常取 $K$ 为 $S$ 的整数倍或改用双线性插值接 $3 \times 3$ 标准卷积。

## 早期经典卷积架构与多尺度瓶颈演进

如何将基础卷积与池化层组装成兼具大有效感受野、强非线性判别力且易于优化的深层主干，构成了经典卷积网络演进的主线，每一代标志性架构均直接针对前代暴露的参数、感受野或优化瓶颈而设计。

Yann LeCun 等人于 1998 年面向 $32 \times 32$ 支票手写数字识别设计的 LeNet-5 奠定了现代卷积骨干的原型[^lenet-ref]，通过两组“$5 \times 5$ 卷积 $\to$ Sigmoid/Tanh 激活 $\to 2 \times 2$ 步幅下采样并翻倍通道”的交替级联将二维图像逐层浓缩为高维语义向量，最终由全连接头输出类别得分。受限于早期算力与饱和型激活引发的深层梯度消失，仅含约 $6$ 万参数的 LeNet-5 尚不足以应对百万级复杂自然图像。2012 年，Alex Krizhevsky、Ilya Sutskever 与 Geoffrey Hinton 在 $120$ 万张图像的 ImageNet 竞赛上推出 $8$ 层 AlexNet（约 $6000$ 万参数），将 Top-5 分类错误率从传统手工特征的 $26.2\%$ 骤降至 $15.3\%$。AlexNet 的突破依托四项革新，即以正半轴导数恒为 $1$ 的非饱和 ReLU 激活大幅提速深层收敛、利用双 GPU 并行算力突破训练规模上限、在末端全连接层引入 Dropout 配合随机裁剪与色彩抖动增强遏制过拟合，以及尝试跨通道局部响应归一化（此后被批归一化全面取代）。

[^lenet-ref]: Yann LeCun、Léon Bottou、Yoshua Bengio 与 Patrick Haffner 在 1998 年论文《Gradient-Based Learning Applied to Document Recognition》中完整确立了反向传播端到端训练的 LeNet-5 架构并实现工业票据识别部署。

针对 AlexNet 首层 $11 \times 11$ 与次层 $5 \times 5$ 大核参数冗余且缺乏统一规则的问题，Karen Simonyan 与 Andrew Zisserman 于 2014 年提出 VGGNet（代表型号为 $16$ 层 VGG-16 与 $19$ 层 VGG-19），创立了均质模块化堆叠准则，全网一律采用步幅 $1$、填充 $1$ 的 $3 \times 3$ 小核与步幅 $2$ 的 $2 \times 2$ 最大池化，且每次池化令空间高宽减半时严格将通道数翻倍（$64 \to 128 \to 256 \to 512$）。在步幅为 $1$ 时，连续串联 $m$ 层 $3 \times 3$ 卷积每层将感受野边长外扩 $2$ 个像素，整体有效感受野精确等价于单层 $(2m + 1) \times (2m + 1)$ 大核。设输入输出通道均为 $C$，以三层 $3 \times 3$ 小核替代单层 $7 \times 7$ 大核兼具两项收益，第一是参数量与计算量从 $49 C^2$ 降至 $3 \times 9 C^2 = 27 C^2$（节省 $44.9\%$，两层 $3 \times 3$ 替代 $5 \times 5$ 则由 $25 C^2$ 降至 $18 C^2$，节省 $28\%$），第二是中间穿插三次 ReLU 非线性变换而非单次激活，显著增强判别表达力。不过 VGG-16 末端三层全连接头仍占据全网 $1.38 \times 10^8$ 参数中的逾七成，存储开销沉重。

同年 Christian Szegedy 等人提出的 $22$ 层 GoogLeNet（Inception-v1，全网仅约 $680$ 万参数）同步回应了“目标尺度跨度悬殊”与“拓宽多分支算力膨胀”两大难题[^inception-ref]。Inception 模块在同一层内并列排布 $1 \times 1$ 卷积、$3 \times 3$ 卷积、$5 \times 5$ 卷积与 $3 \times 3$ 最大池化四条支路并沿通道维拼接，以同时捕获多尺度上下文；为防止中大核支路算力爆炸，模块在 $3 \times 3$ 与 $5 \times 5$ 卷积前各前置一层 $1 \times 1$ 逐点卷积充当瓶颈降维层（并在池化后接 $1 \times 1$ 投影层压缩通道）。例如在 $28 \times 28$ 分辨率、$256$ 输入通道上输出 $128$ 通道的 $5 \times 5$ 支路，直接卷积需 $6.42 \times 10^8$ 次乘加，若先经 $1 \times 1$ 卷积压至 $32$ 通道再做 $5 \times 5$ 卷积，总乘加量骤降至 $8.67 \times 10^7$ 次，削减逾 $86\%$ 算力。GoogLeNet 同时在末端用无参数全局平均池化（GAP）彻底取代全连接头，后续 Inception-v3 更引入将 $k \times k$ 二维核拆解为 $k \times 1$ 与 $1 \times k$ 串联的非对称分解以进一步压缩参数。

[^inception-ref]: Christian Szegedy 等人在 2015 年 CVPR 论文《Going Deeper with Convolutions》中提出 GoogLeNet，后续 Inception-v2/v3 进一步结合了批归一化与非对称空间卷积分解。

## 残差跳层连接、现代架构融合与视觉迁移学习

当网络深度越过二十余层后，即便配备了方差保持初始化与批归一化层，直接串联 $56$ 层 $3 \times 3$ 卷积的平直网络（plain network）在训练集与测试集上的分类误差反而全面劣于 $20$ 层平直网络。这种随深度增加而训练集误差本身恶化的现象称为退化问题（degradation problem）。退化问题不同于训练误差极低而测试误差飙升的过拟合，它揭示出多层复合非线性层在随机梯度下降下极难拟合恒等映射（$H(x) = x$），致使新增层无法保底维持浅层已学到的优良特征。

Kaiming He（何恺明）等人于 2015 年提出的残差网络（Residual Network，简称 ResNet）彻底攻克了这一优化壁垒，将有效训练深度推至 $152$ 层以上[^resnet-ref]。ResNet 对模块拟合目标做代数重参数化，令带权卷积支路改去拟合残差函数 $F(x) = H(x) - x$，旁路并列一条零参数、零乘加开销的恒等跳层捷径（identity shortcut），将输入直接加回支路输出得到 $y = F(x, \{W_i\}) + x$（当步幅为 $2$ 或通道改变时，捷径仅需接一层步幅 $1 \times 1$ 线性投影对齐形状）。一旦深层某模块的最优变换接近恒等映射，权重衰减只需把残差支路推向零点（$F(x) \to 0$）即可轻松保底输出 $x$。针对 $50$ 层及以上深网，ResNet 结合瓶颈思想设计了“$1 \times 1$ 降维至四分之一通道 $\to 3 \times 3$ 空间卷积 $\to 1 \times 1$ 恢复四倍通道”的三层残差瓶颈块，使 $152$ 层 ResNet 的总浮点算力甚至低于 VGG-19。四代核心模块的微观结构演进对照如下图所示。

[^resnet-ref]: Kaiming He 等人于 2016 年 CVPR 发表《Deep Residual Learning for Image Recognition》确立了残差跳层连接；如今残差恒等通路已成为第 6.2 节所有大语言模型与视觉 Transformer 层间标配的主干骨架。

![四代代表性卷积网络核心模块的结构演进对比。从 VGG 的单路 $3 \times 3$ 均质堆叠，演进至 Inception 以 $1 \times 1$ 瓶颈压缩前置的多尺度并行拼接，再到 ResNet 引入无损回传梯度的恒等捷径瓶颈块，直至 ConvNeXt 融合 $7 \times 7$ 深度卷积与倒置瓶颈的现代形态。](fig/arch_blocks.svg){width=94%}

从反向传播微分形式看，按预激活递推 $x_{l+1} = x_l + F_l(x_l)$ 从第 $l$ 层展开至深层第 $L$ 层可得连加表达 $x_L = x_l + \sum_{i=l}^{L-1} F_i(x_i)$，对标量损失 $\mathcal{L}$ 应用链式法则求浅层梯度即得

$$\frac{\partial \mathcal{L}}{\partial x_l} = \frac{\partial \mathcal{L}}{\partial x_L} \left(I + \frac{\partial}{\partial x_l} \sum_{i=l}^{L-1} F_i(x_i)\right)$$

括号内的加性单位项 $I$ 建立了一条“梯度高速公路”，无论层数多深、残差雅可比项多微小，末端梯度 $\frac{\partial \mathcal{L}}{\partial x_L}$ 均可无衰减地直达任意浅层。配套代码 `backprop_chain_grad_norm` 对比了 $24$ 层零均值对称权重（对角尺度 $\pm 0.35$）网络关闭与开启恒等捷径时的输入端梯度范数，无残差平直网络梯度萎缩至 $1.13 \times 10^{-11}$，开启残差捷径后则稳健维持在 $0.158$，如下所示。

```python
def backprop_chain_grad_norm(weight_mats, upstream_grad, use_residual=True):
    """反向回传上游梯度穿过 L 层线性或残差块，返回输入端梯度的欧氏范数。"""
    grad = list(upstream_grad)
    for w_mat in reversed(weight_mats):
        dim = len(grad)
        # 计算残差分支雅可比转置乘积 W^T * grad
        wt_g = [sum(w_mat[r][c] * grad[r] for r in range(dim)) for c in range(dim)]
        if use_residual:
            grad = [g + dg for g, dg in zip(grad, wt_g)]
        else:
            grad = wt_g
    return math.sqrt(sum(v * v for v in grad))
```

面对 2020 年后视觉自注意力模型（见 6.2）的兴起，Zhuang Liu 等人于 2022 年提出的 ConvNeXt 证明了纯卷积骨干融合现代设计准则后的强劲潜力[^convnext-ref]。ConvNeXt 从 ResNet-50 出发完成五项改造，即输入端改用步幅 $4$ 的 $4 \times 4$ 无重叠分块卷积、调整四阶段块比例并换用深度可分离卷积、将逐通道空间卷积扩张至 $7 \times 7$ 大核并前移至块首以低开销获取大感受野、反转通道宽度顺序为“窄 $C \to 1 \times 1$ 升至 $4C \to 1 \times 1$ 回落 $C$”的倒置瓶颈（inverted bottleneck），以及每块精简为单次 GELU 激活与单次层归一化（LayerNorm）。改造后的纯卷积网络在同等算力下取得了媲美层次化视觉 Transformer 的分类与密集预测精度，且保有规整滑动访存与高吞吐优势。

[^convnext-ref]: Zhuang Liu、Hanzi Mao、Chao-Yuan Wu 等人在 2022 年 CVPR 论文《A ConvNet for the 2020s》中系统量化了宏观比例、$7 \times 7$ 深度卷积与倒置瓶颈对纯卷积骨干的独立精度增益。

在工程训练与落地中，从零训练大规模分类主干需结合随机尺寸裁剪、水平翻转、样本混合增强（Mixup / CutMix）、标签平滑及余弦退火学习率调度；而在工业质检或医学影像等仅有数千样本的下游场景中，普遍采用视觉迁移学习（transfer learning）。由于卷积骨干浅层学到的是通用的边缘与色彩滤波器，中层编码纹理与局部部件，仅最深层绑定源任务类别，当下游样本极少且分布相近时可冻结全部骨干权重，仅替换并训练末端全局平均池化后的线性分类头（线性探测）；当样本达数千张或存在明显域偏移时则解冻深层乃至全网实施微调（fine-tuning），为浅层骨干设置比新分类头低一个数量级的学习率以稳固底层通用表征。

## 目标检测范式、跨尺度分割与特征风格迁移

将预训练卷积骨干从整图单一标签预测推广至空间结构化感知，衍生出目标检测、像素级分割与感知特征迁移三类代表性应用。

目标检测（object detection）要求定位画面中所有目标的轴对齐边界框 $(x_1, y_1, x_2, y_2)$ 并预测类别置信度，其正负样本分配、评估指标与冗余框去重均以交并比（intersection over union，简称 IoU）为几何基准。两框 $A, B$ 的交并比定义为交集面积与并集面积之比 $\text{IoU}(A, B) = \frac{\text{Area}(A \cap B)}{\text{Area}(A) + \text{Area}(B) - \text{Area}(A \cap B)} \in [0, 1]$，具备天然尺度不变性。针对密集预测器在同一目标周围同时激发多个高分重叠框的现象，推理末端需按类别执行贪心非极大值抑制（non-maximum suppression，简称 NMS），按置信度降序循环锁定队首最高分框，并将队内与之 $\text{IoU}$ 超过阈值的同目标冗余框逐一剔除。交并比与 NMS 机理如下图所示，配套实现见 `box_iou` 与 `greedy_nms`。

![目标检测边界框交并比（IoU）的几何面积比值定义（左）与贪心非极大值抑制（NMS）剔除同目标冗余重叠框并保留独立相邻目标框的迭代流程（右）。](fig/iou_nms.svg){width=94%}

```python
def box_iou(box_a, box_b):
    """计算两个轴对齐边界框 (x1, y1, x2, y2) 的交并比 IoU。"""
    ix1 = max(box_a[0], box_b[0])
    iy1 = max(box_a[1], box_b[1])
    ix2 = min(box_a[2], box_b[2])
    iy2 = min(box_a[3], box_b[3])
    inter_w = max(0.0, ix2 - ix1)
    inter_h = max(0.0, iy2 - iy1)
    inter_area = inter_w * inter_h
    area_a = max(0.0, box_a[2] - box_a[0]) * max(0.0, box_a[3] - box_a[1])
    area_b = max(0.0, box_b[2] - box_b[0]) * max(0.0, box_b[3] - box_b[1])
    union_area = area_a + area_b - inter_area
    return inter_area / union_area if union_area > 0.0 else 0.0


def greedy_nms(boxes, scores, iou_thresh=0.5):
    """按置信度降序执行贪心非极大值抑制，返回保留候选框的原始下标列表。"""
    order = sorted(range(len(scores)), key=lambda idx: scores[idx], reverse=True)
    keep = []
    while order:
        best = order.pop(0)
        keep.append(best)
        order = [
            idx for idx in order
            if box_iou(boxes[best], boxes[idx]) <= iou_thresh
        ]
    return keep
```

深度目标检测器分为两阶段与单阶段两条路线[^detection-ref]。以 Faster R-CNN 为代表的两阶段检测器遵循由粗到细范式，第一阶段在共享骨干特征图上挂载区域提议网络（region proposal network，简称 RPN），依托预设多宽高比参考锚框（anchor boxes）二分类筛出数百个前景候选区并粗调坐标；第二阶段通过消除取整量化误差的双线性感兴趣区域对齐（RoIAlign）裁出定长特征块，送入区域头完成细粒度分类与精修，定位精度优异但多步流水延迟较高。以 YOLO 系列、RetinaNet 与无锚框 FCOS 为代表的单阶段检测器则省去提议与裁剪阶段，直接在特征网格每个坐标上单遍密集预测类别概率与四边偏移，并借自动压低海量易分背景样本权重的聚焦损失（Focal Loss）化解正负样本失衡，在保持每秒数十至上百帧实时吞吐的同时追平了检测精度。

[^detection-ref]: Faster R-CNN 由 Shaoqing Ren 等人（2015 年）提出；单阶段代表作涵盖 Joseph Redmon 等人的 YOLO（2016 年）、Tsung-Yi Lin 等人的特征金字塔 FPN 与 RetinaNet 聚焦损失（2017 年）以及 Zhi Tian 等人的无锚框检测器 FCOS（2019 年）。

面向逐像素划定类别的语义分割与逐个体勾画轮廓的实例分割，核心挑战在于深层特征历经 $16$ 至 $32$ 倍下采样后语义强而空间粗糙，浅层特征边缘锐利却语义匮乏。全卷积网络（fully convolutional network，简称 FCN）率先把全连接头全部替换为空间卷积以适配任意尺寸输入并输出二维类别热力图；U-Net 设计了对称编码器—解码器架构，在每级上采样后将编码器同尺度高清浅层特征沿通道维跳跃拼接进解码器以恢复精细边界（同样成为 6.1.6 扩散生成模型的主力去噪骨干）；特征金字塔网络（feature pyramid network，简称 FPN）则在自底向上主干旁搭建一条自顶向下双倍上采样路径，经 $1 \times 1$ 横向连接逐级融合各层特征生成多尺度金字塔 $\{P_2, \dots, P_5\}$，既能按面积分流多尺度检测目标，也能配合 Faster R-CNN 的 RoIAlign 并行挂载微型全卷积掩码分支（即 Mask R-CNN）实现高质量实例分割。三者的跨尺度跳跃融合机理如下图所示。

![自底向上编码路径、横向跳跃连接与自顶向下上采样恢复构成的跨尺度特征融合架构。通过将深层强语义特征上采样并与浅层高分辨率精细特征逐级融合，FPN、U-Net 与 FCN 有效化解了密集视觉预测中的语义与边界定位矛盾。](fig/fpn_unet.svg){width=94%}

此外，冻结权重的预训练深层卷积网络（如 VGG-19）还提供了贴合人类视觉的感知特征空间以驱动图像风格迁移（neural style transfer）。Leon Gatys 等人将待合成图 $I$、内容图 $I_c$ 与风格画作 $I_s$ 送入冻结主干，利用深层特征图均方误差 $\mathcal{L}_{\text{content}} = \frac{1}{2}\|F^{(l)}(I) - F^{(l)}(I_c)\|_F^2$ 锁定画面宏观几何构图，同时计算多层特征各通道间的内积格拉姆矩阵（Gram matrix）$G_{ij}^{(l)}(I) = \sum_{k} F_{ik}^{(l)}(I) F_{jk}^{(l)}(I)$ 剥离空间位置以统计纹理色彩伴随关系并构造风格损失 $\mathcal{L}_{\text{style}}$；直接对输入图像张量 $I$ 反向回传联合损失梯度迭代更新（或监督前馈生成网络），即可合成兼具原图结构与名画笔触纹理的图像。

回顾本小节，卷积神经网络借局部感受野与权重共享将二维空间拓扑先验注入深度学习，经小核堆叠、逐点降维、深度可分离解耦与残差恒等捷径突破了深度与算力极限，并以跨尺度特征融合支撑起视觉感知生态。下一小节 6.1.5 将把结构化归纳偏置从二维规则网格拓展至一维变长序列与一般图拓扑，探讨循环神经网络、门控序列模型与图神经网络。

## 本节核心问题参考解答

对应开篇学习目标中的四组核心问题，下面给出简明参考解答，供学完本小节后对照自检。

关于空间归纳偏置与平移等变性，全连接层展平图像会使参数随像素总数急剧膨胀并丢失二维邻域拓扑；卷积层依托空间局部性与位置无关性先验，令每个输出神经元仅连接 $K_H \times K_W$ 局部感受野并在全图滑动位置共享同一核权重，使参数量与图像高宽解耦。局部滑动与全图权重共享赋予卷积特征图平移等变性（目标平移则特征响应同向等距移动），分类末端再经下采样与全局平均汇聚抹平位置偏移以获得近似平移不变性。

关于尺度计算、深度可分离解耦与反向传播结构，输入高 $H_{\text{in}}$、填充 $P$、核高 $K_H$、空洞率 $D$、步幅 $S$ 时输出高为 $\lfloor (H_{\text{in}} + 2P - D(K_H - 1) - 1) / S \rfloor + 1$，分组数 $G$ 时无偏置参数量为 $C_{\text{out}} (C_{\text{in}} / G) K_H K_W$，乘加量为 $H_{\text{out}} W_{\text{out}}$ 乘以该参数量；深度可分离卷积拆解为 $G = C_{\text{in}}$ 的逐通道空间卷积加 $1 \times 1$ 逐点投影，将开销压至标准卷积的 $\frac{1}{C_{\text{out}}} + \frac{1}{K^2}$。在线性算子 $y = T_W x$ 视角下，输入反向梯度 $T_W^\top g_y$ 等价于核空间旋转 $180^\circ$ 并互换输入输出通道后的转置卷积，核权重反向梯度则等价于输入特征图与上游梯度图的二维互相关。

关于经典卷积架构演进动因，VGGNet 以 $m$ 层 $3 \times 3$ 小核串联覆盖 $(2m + 1) \times (2m + 1)$ 有效感受野，在节省参数的同时倍增非线性激活次数；Inception 在中大核多尺度并行支路前前置 $1 \times 1$ 瓶颈层先行压缩通道并以全局平均池化取代沉重全连接头；ResNet 针对深层平直网络难以拟合恒等映射导致的训练集退化难题，引入零参数恒等捷径输出 $y = F(x) + x$，在反向梯度 $\frac{\partial \mathcal{L}}{\partial x_l} = \frac{\partial \mathcal{L}}{\partial x_L}(I + \frac{\partial}{\partial x_l}\sum F_i)$ 中建立加性单位项 $I$ 无损直传梯度；ConvNeXt 进一步融合 $7 \times 7$ 深度大核、倒置瓶颈与精简层归一化，彰显了纯卷积骨干的现代竞争力。

关于目标检测、交并比非极大值抑制与跨尺度分割，两阶段检测器（Faster R-CNN）先经 RPN 筛出候选区再借 RoIAlign 对齐精修，单阶段检测器（YOLO、RetinaNet、FCOS）直接在特征网格单遍密集预测并借聚焦损失克服背景样本失衡。交并比 $\text{IoU}$ 度量两框交集与并集面积比，贪心 NMS 按置信度降序循环锁定最高分框并剔除 $\text{IoU}$ 超阈值的同目标重复框。在像素级分割中，FCN 实现任意分辨率全卷积映射，U-Net 与 FPN 则借自顶向下上采样配合横向同尺度跳跃拼接或相加，将深层语义与浅层精细边界融为一体。

## 参考来源

- Yann LeCun、Léon Bottou、Yoshua Bengio 与 Patrick Haffner，Gradient-Based Learning Applied to Document Recognition，《Proceedings of the IEEE》（1998 年），局部感受野、空间权重共享、反向传播卷积训练与 LeNet-5 架构
- Karen Simonyan 与 Andrew Zisserman，Very Deep Convolutional Networks for Large-Scale Image Recognition，《International Conference on Learning Representations》（ICLR，2015 年），均质模块化设计与多层 $3 \times 3$ 小核堆叠的有效感受野及参数效率分析
- Christian Szegedy 等，Going Deeper with Convolutions，《IEEE Conference on Computer Vision and Pattern Recognition》（CVPR，2015 年），多尺度并行 Inception 模块、$1 \times 1$ 逐点卷积瓶颈降维与全局平均池化
- Kaiming He、Xiangyu Zhang、Shaoqing Ren 与 Jian Sun，Deep Residual Learning for Image Recognition，《IEEE Conference on Computer Vision and Pattern Recognition》（CVPR，2016 年），深层网络退化问题剖析、残差恒等跳层连接与三层残差瓶颈块
- Zhuang Liu、Hanzi Mao、Chao-Yuan Wu、Christoph Feichtenhofer、Trevor Darrell 与 Saining Xie，A ConvNet for the 2020s，《IEEE Conference on Computer Vision and Pattern Recognition》（CVPR，2022 年），现代卷积架构要素消融、$7 \times 7$ 大核深度可分离卷积与倒置瓶颈
- 斯坦福大学 CS231n《Deep Learning for Computer Vision》公开课程讲义与 Shaoqing Ren 等《Faster R-CNN》、Olaf Ronneberger 等《U-Net》、Tsung-Yi Lin 等《Feature Pyramid Networks for Object Detection》，两阶段与单阶段目标检测、交并比与非极大值抑制以及跨尺度跳跃融合分割体系
