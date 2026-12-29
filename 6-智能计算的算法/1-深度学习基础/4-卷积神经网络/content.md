# 卷积神经网络

把一幅分辨率为 $1024 \times 1024$ 的三通道彩色图像直接拉平为一维列向量，输入维度立即高达 $3145728$。哪怕紧接的第一层全连接层（fully connected layer，每个输出单元都与全部输入分量建立独立连接权重的线性层）仅设 $1024$ 个隐藏神经元，单层权重矩阵就会膨胀出 $3.22 \times 10^9$ 个独立参数；按 32 位单精度浮点数（32-bit floating-point，简称 FP32）存储，单这一层权重就要占用 $12\text{ GiB}$ 显存，远超有限标注样本所能约束的自由度。更致命的缺陷在于空间拓扑的断裂，强行拉平像素网格抹去了二维邻接关系，画面左上角习得的边缘检测权重，一旦目标向右或向下平移几个像素便彻底错位失效，另一组独立权重不得不从头重新学习同一几何模式。

为了同时化解参数膨胀与位置脆弱性，卷积神经网络（convolutional neural network，简称 CNN，利用滑动局部滤波器在网格数据上分层提取空间特征的深度神经网络）顺应二维网格拓扑改造了层间连接，仅在局部像素邻域内建立连接并在全图所有空间坐标上共享同一组滤波器权重，由此直接导出特征响应随输入目标同步位移的平移等变性。本小节从二维卷积的归纳偏置与尺度运算账本出发，沿感受野扩张、通道瓶颈压缩、残差跳层连接与现代大核改造的脉络剖析骨干设计准则，进而贯通目标检测、像素级分割与感知特征复用的视觉算法体系；至于图形处理器（graphics processing unit，简称 GPU）在底层如何将滑动窗口归约为通用矩阵乘法及快速变换微内核，则留待 7.4.3 专门展开。

## 局部连接、空间权值共享与平移等变性

归纳偏置（inductive bias，指学习算法为了在有限训练样本之外实现可靠泛化而预先植入模型拓扑结构的领域先验假设）决定了神经网络在庞大函数空间中的搜索效率。自然图像普遍服从两条统计物理规律，第一条是空间局部性（spatial locality），任意像素仅与紧邻像素在亮度跃变和边缘走向上存在强相关性，甄别角点或轮廓只需聚合数像素宽的局部窗口，无需在首层直接耦合相距数百像素的画面两端；第二条是局部模式的位置无关性（stationarity），无论车轮弧线或动物耳廓出现在画面的左上角抑或右下角，触发该底层几何特征响应的局部滤波器理应保持一致。

![全连接层展平百万像素图像引发数十亿参数膨胀并割裂空间邻接关系，二维卷积凭借局部窗口滑动与全图权值共享解耦图像尺寸并导出平移等变性。](fig/local_sharing.svg){width=92%}

如上图所示，卷积层将上述两条统计规律编码为局部连接与空间权值共享两项结构约束。局部连接（local connectivity）规定输出特征图上的每个神经元只接收前一层 $K_H \times K_W$ 矩形邻域的输入，该窗口称为局部感受野（local receptive field）。空间权值共享（weight sharing）规定同一输出通道内滑过全图所有坐标的窗口全部共用同一组可学习卷积核（convolution kernel 或 filter）。凭借权值共享，单通道 $3 \times 3$ 核无论处理 $32 \times 32$ 缩略图还是 $4096 \times 4096$ 航拍图都只需 $9$ 个权重（另加 $1$ 个偏置），令参数规模与图像分辨率彻底解耦。

局部连接与全图权值共享共同导出了空间平移等变性（translation equivariance，输入信号发生空间平移时，算子输出严格发生同方向同跨度的空间平移）。记 $T_{\Delta y, \Delta x}$ 为向下平移 $\Delta y$ 行、向右平移 $\Delta x$ 列的算子，$\mathcal{F}$ 为步幅等于 $1$ 的卷积映射，忽略边界截断时对任意二维输入 $X$ 恒有

$$\mathcal{F}\!\left(T_{\Delta y, \Delta x}(X)\right) = T_{\Delta y, \Delta x}\!\left(\mathcal{F}(X)\right)$$

即输入物体移动多少像素，特征响应峰值便同步移动同等像素位移且幅值不变。工程上需严格区分平移等变性与平移不变性（translation invariance，输入平移时最终输出数值恒定不变）的分工：卷积骨干依靠平移等变性在多层特征图中保留物体坐标以支撑框定位与分割；整图分类网络则在骨干末端借空间下采样与全局汇聚抹平坐标偏移，使输出类别概率呈现近似的平移不变性。

在数学形式上，设单通道二维输入为 $X \in \mathbb{R}^{H_{\text{in}} \times W_{\text{in}}}$，卷积核为 $W \in \mathbb{R}^{K_H \times K_W}$。信号处理中的严格二维离散卷积需先将核沿行列同时翻转 $180^\circ$ 再滑窗求内积，即 $(X * W)[i, j] = \sum_{u=0}^{K_H - 1} \sum_{v=0}^{K_W - 1} X[i + u, j + v] \, W[K_H - 1 - u, K_W - 1 - v]$。现代深度学习框架实现 `Conv2d` 时统一省去前向核翻转，直接计算二维离散互相关（two-dimensional discrete cross-correlation，滑动窗口与核按相同下标逐点相乘求和）

$$Y[i, j] = (X \star W)[i, j] = \sum_{u=0}^{K_H - 1} \sum_{v=0}^{K_W - 1} X[i + u, j + v] \, W[u, v]$$

由于核参数从随机初值自动学习，若严格卷积下的最优核为 $W^\star$，互相关网络只需收敛至翻转核 $\tilde{W}^\star[u, v] = W^\star[K_H - 1 - u, K_W - 1 - v]$ 即可产生一致输出，两者表达空间完全等价[^614-conv-xcorr]。下文按惯例以离散互相关指代卷积前向运算。下面的 `conv2d_single_channel` 与 `shift_2d` 给出了单通道二维互相关与网格平移算子的参考实现，对内部图案先后施加平移与步幅 $1$ 卷积可获得机器精度内一致的输出。

[^614-conv-xcorr]: 数字信号处理要求核翻转是为了令线性时不变系统满足卷积结合律 $(A * B) * C = A * (B * C)$；深度卷积网络在每层线性滤波后紧接非线性激活函数，结合律原本不成立，前向省去翻转可简化访存寻址，仅在计算关于输入的反向梯度时执行一次核翻转。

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

## 空间尺度控制、托普利茨微分与通道轻量化解耦

真实视觉网络中的特征图由多张二维空间通道叠合而成，例如首层输入包含红、绿、蓝 $3$ 个色彩通道，中间层则包含数十至上千个语义特征通道。按样本批次优先、通道次之的四维张量排布（记为 NCHW，底层内存连续性详见 7.4.1），设输入张量为 $X \in \mathbb{R}^{N \times C_{\text{in}} \times H_{\text{in}} \times W_{\text{in}}}$，为生成 $C_{\text{out}}$ 个输出特征通道，需要配置四维卷积核权重张量 $W \in \mathbb{R}^{C_{\text{out}} \times C_{\text{in}} \times K_H \times K_W}$ 与通道偏置向量 $b \in \mathbb{R}^{C_{\text{out}}}$，其中每一组三维滤波器 $W[c_{\text{out}}, :, :, :]$ 同时在全部 $C_{\text{in}}$ 个输入通道的同坐标局部窗口上求内积并累加为第 $c_{\text{out}}$ 张输出特征图。

![零填充与步幅控制输出网格尺寸，两层小核串联线性扩大有效感受野并节省参数，空洞扩张率则在不降分辨率的前提下稀疏采样扩大覆盖跨度。](fig/stride_dilation_rf.svg){width=92%}

如上图所示，二维卷积通过零填充、步幅与空洞扩张率三项几何超参数协同控制输出空间分辨率与有效感受野跨度。第一项超参数是零填充（padding，记为 $P$），即在输入网格四周补上 $P$ 圈零值像素，既防止边缘像素仅被滑窗扫过一次而导致边界信息随层数迅速衰减，又能在 $S = 1, D = 1$ 且奇数核宽取 $P = (K - 1) / 2$ 时令输出与输入保持相同高宽。第二项超参数是步幅（stride，记为 $S$），规定滑动窗口相邻两次采样之间的像素跨度，取 $S = 2$ 可在提取特征的同时将特征图高宽各降采样为原来的一半。第三项超参数是空洞扩张率（dilation rate，记为 $D$），它在卷积核相邻采样点之间插入 $D - 1$ 个像素空隙（标准稠密卷积对应 $D = 1$）。引入空洞扩张无需增加任何可学习参数，也无需借池化牺牲空间分辨率，即可把核宽为 $K$ 的单层滤波器覆盖跨度拉伸为有效核宽 $K_{\text{eff}} = D(K - 1) + 1$；若在深层连续串联扩张率按 $D = 1, 2, 4, 8$ 倍增的 $3 \times 3$ 空洞卷积层，有效感受野边长将随层数呈指数级增长，这一机制在高清语义分割与长序列语音合成中被广泛采用。

记四周补零后的输入张量为 $\tilde{X}$，多通道二维卷积的完整前向计算式为

$$Y[n, c_{\text{out}}, i, j] = b[c_{\text{out}}] + \sum_{c_{\text{in}}=0}^{C_{\text{in}}-1} \sum_{u=0}^{K_H - 1} \sum_{v=0}^{K_W - 1} \tilde{X}\!\left[n, c_{\text{in}}, \, i S + u D, \, j S + v D\right] W[c_{\text{out}}, c_{\text{in}}, u, v]$$

沿垂直方向考察补零后总高 $H_{\text{in}} + 2P$，首个采样窗口占据 $D(K_H - 1) + 1$ 个像素，此后每向下滑动一步消耗 $S$ 个像素，水平方向同理，由此导出输出特征图高度 $H_{\text{out}}$ 与宽度 $W_{\text{out}}$ 的精确核算公式

$$H_{\text{out}} = \left\lfloor \frac{H_{\text{in}} + 2P - D(K_H - 1) - 1}{S} \right\rfloor + 1, \qquad W_{\text{out}} = \left\lfloor \frac{W_{\text{in}} + 2P - D(K_W - 1) - 1}{S} \right\rfloor + 1$$

从线性代数与反向传播微分视角审视，固定权重 $W$ 时二维卷积关于输入 $X$ 是严格线性算子。将输入与输出特征图按行优先顺序拉直为一维向量 $x$ 与 $y$，不计偏置的前向卷积完全等价于乘以一个高度稀疏且沿对角线重复共享核元素的双重分块托普利茨矩阵（doubly block Toeplitz matrix，即由多个托普利茨循环带状子块按分块托普利茨规则排布而成的结构化矩阵）$y = T_W x$。设标量损失函数 $\mathcal{L}$ 传至当前层输出端的梯度向量为 $g_y = \frac{\partial \mathcal{L}}{\partial y}$，直接应用线性映射链式法则立得关于本层输入的反向梯度 $g_x = T_W^\top g_y$。将转置矩阵乘法 $T_W^\top g_y$ 还原回二维网格坐标，恰好等价于把原卷积核 $W$ 在空间平面上旋转 $180^\circ$ 并互换输入与输出通道维后，作用到上游梯度图上的标准卷积（当前向步幅 $S > 1$ 时，需先在上游梯度相邻像素间插入 $S - 1$ 个零值做稀疏上采样扩展）。与此同时，损失关于核权重的偏导数为

$$\frac{\partial \mathcal{L}}{\partial W[c_{\text{out}}, c_{\text{in}}, u, v]} = \sum_{n=0}^{N-1} \sum_{i=0}^{H_{\text{out}}-1} \sum_{j=0}^{W_{\text{out}}-1} \frac{\partial \mathcal{L}}{\partial Y[n, c_{\text{out}}, i, j]} \, \tilde{X}\!\left[n, c_{\text{in}}, \, i S + u D, \, j S + v D\right]$$

上式在计算结构上完全等价于以补零输入特征图 $\tilde{X}$ 为被卷积图、以上游梯度图 $\frac{\partial \mathcal{L}}{\partial Y}$ 为滑动核执行的二维离散互相关。由此可见，卷积层的前向传播、输入梯度回传与核权重梯度累积三套计算共享同一种滑动乘加原语。

![多通道标准大核卷积直接跨全通道求乘加开销高昂，前置逐点卷积瓶颈先行压缩通道维可在保持空间感受野的同时省去逾八成乘加运算。](fig/channel_bottleneck.svg){width=92%}

核算多通道标准卷积的存储与算力账本，不计偏置的权重参数总量为 $C_{\text{out}} C_{\text{in}} K_H K_W$（含偏置则加 $C_{\text{out}}$），单样本前向推理在 $H_{\text{out}} W_{\text{out}}$ 个输出网格坐标上各执行一次三维窗口内积，所需乘加运算次数（multiply-accumulate operations，简称 MACs，每次包含一次浮点乘法与一次累加，约折合 $2$ 次浮点运算）为

$$\text{MACs}_{\text{conv}} = H_{\text{out}} W_{\text{out}} C_{\text{out}} C_{\text{in}} K_H K_W$$

当特征通道数扩展至数百且使用中大尺寸空间核时，上述连乘项会迅速造成算力瓶颈。如上图左侧所示，在 $28 \times 28$ 特征图上将 $256$ 输入通道经 $5 \times 5$ 卷积映射为 $128$ 输出通道，单层就需消耗 $28^2 \times 128 \times 256 \times 25 \approx 6.42 \times 10^8$ 次乘加。造成这一高昂开销的根源在于标准卷积把空间邻域滤波与跨通道线性组合捆绑在同一层四维张量收缩中。

现代轻量化网络通过三类结构解耦打破这一乘积瓶颈。第一类是 $1 \times 1$ 逐点卷积（pointwise convolution，即空间核尺寸收缩为 $1 \times 1$、仅在单个像素坐标内部跨全部输入通道做线性投影的卷积层）。如上图右侧所示，若在 $5 \times 5$ 空间卷积之前先插入一层输出为 $32$ 通道的 $1 \times 1$ 逐点卷积充当瓶颈降维层，再在 $32$ 维低维空间执行 $5 \times 5$ 卷积升至 $128$ 通道，两步合计乘加量立即降至 $28^2 \times (256 \times 32 + 32 \times 128 \times 25) \approx 8.67 \times 10^7$ 次，在维持 $5 \times 5$ 空间感受野不变的前提下直接省去了 $86.5\%$ 的乘加运算，且中间多引入一次非线性激活。

![深度可分离卷积将标准三维滤波拆解为逐通道空间滤波与逐点跨通道线性投影两步串联，在典型通道规模下省去近九成乘加运算。](fig/depthwise_separable.svg){width=92%}

第二类解耦算子是分组卷积（grouped convolution），它将输入通道与输出通道同步均分为 $G$ 个互不交叉的子组，每组输出仅由对应组别的 $C_{\text{in}} / G$ 个输入通道卷积生成，令参数量与乘加量同步下降至标准卷积的 $1 / G$。当把分组数推向极限 $G = C_{\text{in}}$ 并配合逐点投影时，便构成了如上图所示的第三类算子，即深度可分离卷积（depthwise separable convolution，一种将三维卷积拆分为逐通道独立空间滤波与 $1 \times 1$ 跨通道混合两步串联的因式分解卷积）[^614-mobilenet-dsc]。第一步逐通道空间卷积（depthwise convolution）为每个输入通道单独分配一个 $K \times K$ 二维空间核，不发生任何跨通道交互，乘加开销为 $H_{\text{out}} W_{\text{out}} C_{\text{in}} K^2$；第二步紧接一层 $1 \times 1$ 逐点卷积将 $C_{\text{in}}$ 个中间通道线性组合为 $C_{\text{out}}$ 个输出通道，乘加开销为 $H_{\text{out}} W_{\text{out}} C_{\text{in}} C_{\text{out}}$。两步总乘加量与标准卷积之比为

$$\frac{\text{MACs}_{\text{DSC}}}{\text{MACs}_{\text{conv}}} = \frac{H_{\text{out}} W_{\text{out}} C_{\text{in}} (K^2 + C_{\text{out}})}{H_{\text{out}} W_{\text{out}} C_{\text{out}} C_{\text{in}} K^2} = \frac{1}{C_{\text{out}}} + \frac{1}{K^2}$$

当采用 $3 \times 3$ 空间核且将 $64$ 通道映射至 $128$ 通道时，深度可分离卷积的乘加开销仅为标准卷积的 $\frac{1}{128} + \frac{1}{9} \approx 11.9\%$（压缩达 $8.41$ 倍，省去 $88.1\%$ 算力），成为移动端 MobileNet 系列与现代高效骨干的标配组件。下面的 `conv2d_shape_and_cost` 与 `depthwise_separable_cost` 函数实现了通用多通道卷积及深度可分离卷积的尺寸与算力核算。

[^614-mobilenet-dsc]: 深度可分离卷积由 Laurent Sifre 于 2014 年博士论文中提出，随后经 François Chollet 的 Xception 与 Andrew Howard 等人的 MobileNet（2017 年）确立为端侧轻量化视觉骨干的核心算子。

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

除可学习卷积外，网络还借助无参数的池化层（pooling layer，按通道独立汇总局部滑动窗口统计量的下采样算子）逐步收缩特征图空间尺寸。最大池化（max pooling）输出窗口内的最大激活值，反向传播时仅将梯度路由至前向取得极值的那个像素坐标，对局部微小形变具备良好鲁棒性；平均池化（average pooling）计算窗口算术均值并将反向梯度均分给窗口内所有像素。现代分类骨干末端普遍采用全局平均池化（global average pooling，简称 GAP，直接对每张 $H \times W$ 特征通道求全图均值坍缩为单一标量），一举免除了传统全连接分类头数以千万计的冗余权重，同时天然兼容任意空间尺寸的输入图像。而在分割解码与图像生成任务中，需要将低分辨率特征图放大回高分辨率网格，转置卷积（transposed convolution）直接复用前向步幅卷积稀疏矩阵的转置拓扑 $T_{W'}^\top$ 学习可训练上采样滤波，其输出高度满足 $H_{\text{out}} = (H_{\text{in}} - 1) S - 2P + D(K_H - 1) + 1 + P_{\text{out}}$；为防止核宽 $K$ 不被步幅 $S$ 整除时相邻输出像素叠加次数不均而产生明暗交替的棋盘伪影，工程实践中通常取核宽为步幅的整数倍（如 $S = 2, K = 4$），或改用无参数双线性插值上采样后接一层标准 $3 \times 3$ 卷积。

## 从金字塔小核堆叠到残差捷径与现代大核演进

单层局部卷积只能观测微小邻域，唯有纵向串联多层卷积与下采样，深层神经元才能涵盖整幅图像的宏观上下文。围绕“如何在可控参数与算力预算内安全加深网络、消除优化退化”这一矛盾，经典卷积骨干经历了四次关键演进。

Yann LeCun 等人于 1998 年面向 $32 \times 32$ 手写数字识别设计的 LeNet-5 确立了金字塔原型[^614-lenet]，通过两组“$5 \times 5$ 卷积 $\to$ Sigmoid 或 Tanh 激活 $\to 2 \times 2$ 下采样并扩增通道”交替串联提取语义特征。受限于早期算力与饱和激活引发的梯度消失，仅含约 $6 \times 10^4$ 个参数的 LeNet-5 难以应对百万像素自然图像。2012 年，Alex Krizhevsky、Ilya Sutskever 与 Geoffrey Hinton 在 $1.2 \times 10^6$ 张图像的 ImageNet 竞赛上推出 $8$ 层 AlexNet（约 $6 \times 10^7$ 参数），将 Top-5 错误率从 $26.2\%$ 大幅压低至 $15.3\%$。其突破源自四项革新：采用正半轴导数恒为 $1$ 的整流线性单元（rectified linear unit，简称 ReLU，即 $\max(0, x)$）加速深层收敛；利用双 GPU 并行突破算力瓶颈；在全连接层引入随机失活（Dropout）配合裁剪翻转与色彩扰动增强遏制过拟合；尝试局部响应归一化（后被批归一化，即 batch normalization，简称 BN 全面取代）。

[^614-lenet]: Yann LeCun、Léon Bottou、Yoshua Bengio 与 Patrick Haffner 在 1998 年论文《Gradient-Based Learning Applied to Document Recognition》中构建了端到端反向传播训练的 LeNet-5 并完成商业票据识别部署。

针对 AlexNet 首层 $11 \times 11$ 与次层 $5 \times 5$ 大核参数偏重的问题，Karen Simonyan 与 Andrew Zisserman 于 2014 年提出 VGGNet（代表型号为 $16$ 层 VGG-16 与 $19$ 层 VGG-19），确立了均质小核金字塔准则：全网统一采用步幅 $1$、填充 $1$ 的 $3 \times 3$ 卷积核与步幅 $2$ 的 $2 \times 2$ 最大池化，每次空间高宽减半时严格将通道数翻倍（$64 \to 128 \to 256 \to 512$）。步幅为 $1$ 时，连续串联 $m$ 层 $3 \times 3$ 卷积每层将感受野边长外扩 $2$ 个像素，整体有效感受野精确达到 $(2m + 1) \times (2m + 1)$。设进出通道均为 $C$，两层 $3 \times 3$ 替代 $5 \times 5$ 将参数从 $25 C^2$ 降至 $18 C^2$（省 $28\%$），三层 $3 \times 3$ 替代 $7 \times 7$ 更将参数与乘加量从 $49 C^2$ 压至 $27 C^2$（省 $44.9\%$），同时穿插三次 ReLU 增强非线性判别力，但 VGG-16 末端三层全连接头仍占据全网 $1.38 \times 10^8$ 参数中的逾七成。同年问世的 $22$ 层 GoogLeNet（Inception-v1，仅约 $6.8 \times 10^6$ 参数）在同一层并列排布 $1 \times 1$、$3 \times 3$、$5 \times 5$ 卷积与 $3 \times 3$ 池化四条支路沿通道拼接以同步捕获多尺度目标，在中大核前前置 $1 \times 1$ 瓶颈层降维并在末端用全局平均池化彻底取代全连接头[^614-inception]；后续 Inception-v3 更将 $k \times k$ 方形核分解为 $k \times 1$ 与 $1 \times k$ 串联以进一步削减参数。

[^614-inception]: Christian Szegedy 等人在 2015 年 CVPR 论文《Going Deeper with Convolutions》中提出 GoogLeNet 多尺度瓶颈结构，后续版本进一步结合批归一化与非对称一维卷积分解。

当平直串联深度越过二十层后，即便配备方差保持初始化与批归一化排除了梯度爆炸，$56$ 层平直网络在训练集与测试集上的错误率仍双双劣于 $20$ 层平直网络。这种随层数增加而训练集误差本身恶化的现象称为退化问题（degradation problem）。它完全不同于训练误差极低的过拟合，直接揭示出多层复合非线性层在随机梯度下降下极难逼近恒等映射（$H(x) = x$），导致新增层反而破坏了浅层已学到的优良特征。

![卷积骨干模块从经典金字塔小核堆叠演进至带零参数恒等捷径的残差瓶颈块，再发展为前置逐通道大核与倒置瓶颈的现代结构。](fig/arch_blocks.svg){width=92%}

何恺明（Kaiming He）等人于 2015 年提出的残差网络（residual network，简称 ResNet）借由一项简洁的拓扑重参数化彻底消除了退化障碍，将端到端可训练深度一举推至 $152$ 层乃至上千层[^614-resnet]。如上图中间一栏所示，ResNet 不再强求堆叠的带权非线性支路直接去拟合底层的未知目标映射 $H(x)$，转而在模块旁侧并列铺设一条零参数、零乘加开销的恒等跳层捷径（identity shortcut），将块输入 $x$ 原封不动地跨层加回带权支路输出之上，使整个残差块的输入输出关系改写为

$$y = F(x, \{W_i\}) + x$$

其中带权卷积支路只需去拟合目标映射与输入之间的残差函数 $F(x) = H(x) - x$（当模块承担步幅为 $2$ 的空间降采样或进出通道数不一致时，捷径支路仅需挂载一层同形状的 $1 \times 1$ 线性投影卷积对齐张量维度）。在这一代数重构下，一旦深层某个模块的最优变换接近恒等映射，优化器配合权重衰减只需将残差支路权重平滑推向零点（$F(x) \to 0$），即可毫不费力地精确输出 $y = x$。针对 $50$ 层及更深的型号（如 ResNet-50、ResNet-101、ResNet-152），ResNet 融合逐点瓶颈思想构建了“$1 \times 1$ 降维至四分之一通道 $C \to 3 \times 3$ 空间卷积 $\to 1 \times 1$ 恢复 $4C$ 通道”的三层残差瓶颈块，使 $152$ 层 ResNet 的全网浮点乘加量（约 $1.13 \times 10^{10}$ 次）反而低于 $19$ 层的 VGG-19（约 $1.96 \times 10^{10}$ 次）。

[^614-resnet]: Kaiming He、Xiangyu Zhang、Shaoqing Ren 与 Jian Sun 于 2016 年 CVPR 发表《Deep Residual Learning for Image Recognition》确立了残差跳层学习范式；恒等残差通路此后也成为 6.2 节所有 Transformer 与大语言模型层间标配的主干骨架。

残差捷径的优化威力同样可以从反向传播微分的解析结构中得到严格印证。考察采用恒等预激活形式 $x_{l+1} = x_l + F_l(x_l)$ 的残差网络，从任意浅层第 $l$ 层递归展开至深层第 $L$ 层，深层特征可写成浅层特征加上沿途各层残差输出的连加和 $x_L = x_l + \sum_{i=l}^{L-1} F_i(x_i)$。对末端标量损失 $\mathcal{L}$ 应用多元微积分链式法则求关于浅层激活 $x_l$ 的反向梯度，立即得到

$$\frac{\partial \mathcal{L}}{\partial x_l} = \frac{\partial \mathcal{L}}{\partial x_L} \frac{\partial x_L}{\partial x_l} = \frac{\partial \mathcal{L}}{\partial x_L} \left(I + \frac{\partial}{\partial x_l} \sum_{i=l}^{L-1} F_i(x_i)\right)$$

对比平直网络中极易随层数呈指数衰减或发散的雅可比矩阵连乘积 $\prod_{i=l}^{L-1} J_i$，上式括号内的加性单位矩阵项 $I$ 在网络首尾之间开辟了一条无条件畅通的梯度直传通道。无论网络堆叠至多少层、残差支路的偏导项 $\frac{\partial}{\partial x_l}\sum F_i$ 在训练初期多么微弱，深层损失梯度 $\frac{\partial \mathcal{L}}{\partial x_L}$ 都可以通过单位项 $I$ 无衰减地直接累加回任意浅层。下面的 `backprop_chain_grad_norm` 函数模拟了上游梯度穿过 $L$ 层线性或残差块时的输入端梯度欧氏范数，在 $24$ 层对角尺度为 $\pm 0.35$ 的零均值对称权重配置下，关闭恒等捷径的平直网络输入梯度范数萎缩至 $1.13 \times 10^{-11}$，开启恒等捷径后则稳健保持在 $0.158$，相差逾十个数量级。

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

2020 年以后，视觉自注意力模型（详见 6.2）凭借大感受野刷新了多项基准。Zhuang Liu 等人于 2022 年从 ResNet-50 出发融合现代架构准则提出全卷积骨干 ConvNeXt[^614-convnext]。如前图右栏所示，ConvNeXt 完成五项升级：输入端替换为步幅 $4$ 的 $4 \times 4$ 无重叠分块卷积；改用深度可分离卷积解耦空间与通道计算；将逐通道卷积前移至块首并把核扩至 $7 \times 7$，利用逐通道参数仅随通道线性增长的特性低代价获取大感受野；反转宽度次序为“$C \to 1 \times 1$ 升至 $4C \to 1 \times 1$ 回落 $C$”的倒置瓶颈（inverted bottleneck）；每块精简为单次高斯误差线性单元（Gaussian error linear unit，简称 GELU）与单次层归一化（layer normalization，简称 LayerNorm）。改造后的纯卷积骨干在同等算力下取得了媲美层次化视觉 Transformer 的分类与密集预测精度，且保有规整滑动访存的高吞吐优势。

[^614-convnext]: Zhuang Liu、Hanzi Mao、Chao-Yuan Wu 等人在 2022 年 CVPR 论文《A ConvNet for the 2020s》中通过同算力逐步消融实验，量化了 $7 \times 7$ 逐通道大核与倒置瓶颈对纯卷积骨干的精度贡献。

在工程部署中，从零训练大规模主干需配合随机裁剪、样本混合增强（Mixup 与 CutMix）、标签平滑及余弦退火调度；而在医学影像或工业质检等仅有数千样本的下游任务中，普遍采用视觉迁移学习（transfer learning）。由于骨干浅层学到的是通用边缘与色彩滤波器，中层编码局部纹理部件，仅最深层绑定源任务类别，样本极少且分布相近时可冻结全部骨干权重，仅替换并训练全局平均池化后的线性分类头（线性探测）；样本达数千张或存在明显域偏移时则解冻深层乃至全网实施微调（fine-tuning），并为浅层骨干分配比新分类头低 $10$ 倍的分层学习率以保护底层通用表征。

## 密集目标检测、跨尺度跳跃分割与感知特征复用

整图分类在骨干末端借助全局平均池化主动丢弃了空间坐标，输出单一类别向量；而自动驾驶环境感知、遥感解译与医疗病灶勾画等结构化视觉任务则要求算法充分发挥卷积特征图的平移等变性，在二维平面上同时回答“是什么”与“精确位于何处”，由此发展出目标检测、像素级图像分割与深层感知特征复用三大密集视觉体系。

目标检测（object detection）旨在从一幅画面中定位出数量不定的全部前景实例，为每个实例输出轴对齐矩形边界框四元组 $(x_1, y_1, x_2, y_2)$（左上角与右下角像素坐标）及所属类别置信度。无论是训练阶段界定候选框属于前景正样本抑或背景负样本、测试阶段评判预测框是否命中真实标注，还是推理末端滤除重复检测框，其几何基准均为交并比（intersection over union，简称 IoU，即两个边界框的交集矩形面积除以两者并集总面积的无量纲比值）

$$\text{IoU}(A, B) = \frac{\text{Area}(A \cap B)}{\text{Area}(A) + \text{Area}(B) - \text{Area}(A \cap B)} \in [0, 1]$$

交并比等于 $0$ 代表两框完全不相交，等于 $1$ 代表完全重合，且对目标绝对像素尺寸具备严格的尺度不变性。由于卷积检测头在密集特征网格上滑动回归，同一个真实物体中心附近的若干相邻网格点往往会同时激发多个得分相近、高度重叠的边界框。为此，检测管线末端必须按类别独立执行贪心非极大值抑制（non-maximum suppression，简称 NMS，一种按得分由高到低迭代锁定局部最优框并剔除高重叠邻近冗余框的后处理去重算法）。如左下图与右侧步骤所示，算法首先将该类别所有候选框按置信度降序排列，每轮弹出队首最高分基准框存入保留集合，随后计算队列剩余候选框与该基准框的交并比，凡交并比超过预设阈值（如 $0.5$）者即被判定为指向同一实例的重复框并予以剔除，而交并比低于阈值的相邻独立实例（如图中的目标乙）则不受影响，循环往复直至候选队列清空。下面的 `box_iou` 与 `greedy_nms` 函数给出了完整实现。

![交并比以交集与并集面积之比度量边界框重合度，贪心非极大值抑制按得分降序剔除同目标高重叠冗余框并保留相邻独立目标框。](fig/iou_nms.svg){width=92%}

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

围绕如何生成并精修候选框，深度卷积目标检测器演化出两阶段与单阶段两条技术路线[^614-detection]。以 Faster R-CNN 为代表的两阶段检测器采取由粗到细的级联策略，第一阶段在卷积骨干共享特征图上挂载轻量级的区域提议网络（region proposal network，简称 RPN），在每个网格点预设多种尺度与宽高比的参考锚框（anchor boxes），通过二分类与初步坐标偏移回归从数万个锚框中筛出数百个高召回率的前景候选区；第二阶段利用感兴趣区域对齐层（region of interest alignment，简称 RoIAlign，借浮点坐标双线性插值消除整数取整量化错位）从骨干特征图上为每个候选区裁出固定尺寸（如 $7 \times 7$）的特征块，送入区域检测头完成细粒度多类别分类与第二次边界框精修。两阶段架构定位精度出色，但串行裁剪与逐区域头部推理带来了较高的帧延迟。以 YOLO 系列、RetinaNet 及无锚框检测器 FCOS 为代表的单阶段检测器则彻底省去候选提议与特征裁剪环节，直接在骨干输出的特征网格每个空间位置上单遍并行预测目标类别概率与四边距离偏移。针对单阶段密集采样中海量简单背景负样本在交叉熵总损失中占据压倒性比重、掩盖少数前景正样本梯度的失衡难题，RetinaNet 引入聚焦损失（focal loss），在标准交叉熵前乘以动态调制因子 $(1 - p_t)^\gamma$（例如取 $\gamma = 2$，当某背景框已被模型以 $p_t = 0.99$ 高置信度判准时，其损失权重自动缩减 $10^4$ 倍），迫使梯度集中在难分前景与边界样本上，令单阶段检测器在保持每秒数十至上百帧实时吞吐的同时追平了两阶段检测精度。

[^614-detection]: Faster R-CNN 由 Shaoqing Ren、Kaiming He、Ross Girshick 与 Jian Sun（2015 年）提出；单阶段检测器与多尺度金字塔代表作包括 Joseph Redmon 等人的 YOLO（2016 年）、Tsung-Yi Lin 等人的特征金字塔 FPN 与 RetinaNet 聚焦损失（2017 年）以及 Zhi Tian 等人的无锚框检测器 FCOS（2019 年）。

当空间定位粒度从外接矩形框进一步细化至单个像素时，语义分割（semantic segmentation，为画面每个像素指派语义类别标签）与实例分割（instance segmentation，同时区分不同类别及同一类别的不同个体像素掩码）面临着更为尖锐的语义与分辨率冲突，即深层骨干历经 $4$ 至 $5$ 次步幅为 $2$ 的下采样（分辨率缩水 $16$ 至 $32$ 倍）后虽然拥有大感受野与强类别判别力，物体边缘细节却已严重模糊；浅层高分辨率特征图虽然完好保留了锐利边缘，局部小感受野却缺乏全局类别语义。

![特征金字塔与编码解码网络通过自顶向下上采样配合同尺度横向跳跃连接融合深层语义与浅层锐利边缘，同时支撑分层检测与像素级分割。](fig/fpn_unet.svg){width=92%}

如上图所示，现代密集预测架构统一依靠自顶向下上采样与横向跨层跳跃连接化解这一矛盾。全卷积网络（fully convolutional network，简称 FCN）率先将分类骨干末端的固定全连接层全部改造为 $1 \times 1$ 空间卷积，配合转置卷积上采样与中间层预测结果逐元素相加，实现了任意尺寸输入到全分辨率类别热力图的端到端映射。Olaf Ronneberger 等人面向生物医学显微图像分割设计的 U-Net 将跨层融合推向完全对称的编码解码拓扑，左侧自底向上编码器逐级下采样提取高层语义，右侧自顶向下解码器每完成一次 $2$ 倍上采样，便通过横向跳跃连接将编码器同空间尺度的浅层高分辨率特征图沿通道维直接拼接进来，再经两层 $3 \times 3$ 卷积融合语义与亚像素级边界（这套带跨尺度跳跃连接的对称 U-Net 同样成为 6.1.6 扩散生成模型迭代预测图像噪声的主力骨干）。Tsung-Yi Lin 等人提出的特征金字塔网络（feature pyramid network，简称 FPN）则以极低额外开销复用了这一双向融合机制，在骨干各级特征 $\{C_2, C_3, C_4, C_5\}$ 旁建立自顶向下 $2$ 倍上采样通路，并经 $1 \times 1$ 横向卷积对齐通道数后逐像素相加，输出每一层均富含高级语义的多尺度特征金字塔 $\{P_2, P_3, P_4, P_5\}$。在目标检测中，FPN 按目标像素面积将小、中、大物体分别分流至高分辨层 $P_2$ 至低分辨层 $P_5$ 并行挂载共享权重的检测头，大幅改善了密集小目标漏检难题；而在实例分割代表作 Mask R-CNN 中，只需在基于 FPN 的 Faster R-CNN 第二阶段 RoIAlign 特征块上额外并列挂载一个微型全卷积二值掩码预测分支，即可同步输出高质量的框定位与像素级个体轮廓。

除了直接充当判别与分割骨干，预训练深层卷积网络（如在 ImageNet 上训练完毕并冻结全部权重的 VGG-19）内部逐层展开的特征图还构成了一套与人类视觉皮层高度契合的感知度量空间，由此催生了神经图像风格迁移（neural style transfer）与感知损失。Leon Gatys 等人将待合成图像 $I$、提供场景构图的内容参考图 $I_c$ 与提供笔触色彩的艺术画作 $I_s$ 分别送入冻结的卷积骨干，一方面取较深卷积层特征图的弗罗贝尼乌斯范数均方误差构造内容损失 $\mathcal{L}_{\text{content}}(I, I_c) = \frac{1}{2}\|F^{(l)}(I) - F^{(l)}(I_c)\|_F^2$，迫使合成图保留原场景的宏观空间轮廓；另一方面在多个层级分别计算各通道扁平化特征向量之间的内积格拉姆矩阵（Gram matrix，用于度量一组向量两两相关性而抹去具体空间坐标的对称半正定内积矩阵）$G_{ij}^{(l)}(I) = \sum_{k} F_{ik}^{(l)}(I) F_{jk}^{(l)}(I)$，通过拉近 $I$ 与 $I_s$ 在多层格拉姆矩阵上的距离构造风格损失 $\mathcal{L}_{\text{style}}(I, I_s)$，以此捕捉与物体摆放位置无关的色彩搭配与笔触纹理共现统计量。固定网络权重不变，直接将联合损失梯度反向传播至输入图像像素张量 $I$ 迭代更新（或用于离线监督一个前馈全卷积图像变换网络实现单遍实时推理），即可合成兼具真实照片几何结构与艺术名画纹理风格的作品。

从二维网格上的局部连接与空间权值共享出发，卷积神经网络借助小核堆叠、逐点瓶颈降维、深度可分离因式分解以及构建梯度直传通路的残差恒等捷径，在严苛的显存与浮点算力约束下建成了数百层深的视觉表征体系，并依托跨尺度特征金字塔与编码解码跳跃连接贯通了从全局分类到像素级定位感知的完整链条。二维卷积之所以高效，根源在于图像的二维规则像素网格具有恒定的邻域拓扑与平移对称性；面对自然语言文本、语音波形等长度可变的一维时序信号，以及分子结构、社交网络与芯片网表等节点度数不一的非欧几里得拓扑数据，下一小节 6.1.5 将把结构化归纳偏置从规则二维网格推广至时间序列上的循环状态权值共享与一般图结构上的邻域消息传递，系统探讨循环神经网络、门控序列模型与图神经网络。

## 参考来源

| 来源文献 / 课程 | 核心贡献与对应知识点 |
| :--- | :--- |
| Yann LeCun, Léon Bottou, Yoshua Bengio, Patrick Haffner, *Gradient-Based Learning Applied to Document Recognition*, Proceedings of the IEEE, 1998 | 局部感受野、空间权值共享、卷积反向传播端到端训练与 LeNet-5 交替卷积下采样架构 |
| Karen Simonyan, Andrew Zisserman, *Very Deep Convolutional Networks for Large-Scale Image Recognition*, ICLR, 2015 | VGG 均质模块化金字塔设计准则与多层 $3 \times 3$ 小核串联的有效感受野及参数节省定量分析 |
| Christian Szegedy et al., *Going Deeper with Convolutions*, CVPR, 2015 | GoogLeNet 多尺度并行 Inception 模块、$1 \times 1$ 逐点卷积瓶颈降维与全局平均池化去全连接头 |
| Kaiming He, Xiangyu Zhang, Shaoqing Ren, Jian Sun, *Deep Residual Learning for Image Recognition*, CVPR, 2016 | 深层平直网络训练集退化机理、残差恒等跳层连接 $y = F(x) + x$ 与三层残差瓶颈块 |
| Zhuang Liu, Hanzi Mao, Chao-Yuan Wu, Christoph Feichtenhofer, Trevor Darrell, Saining Xie, *A ConvNet for the 2020s*, CVPR, 2022 | ConvNeXt 现代纯卷积架构演进、$7 \times 7$ 逐通道大核扩野与倒置瓶颈设计 |
| Shaoqing Ren et al., *Faster R-CNN* (NeurIPS 2015); Olaf Ronneberger et al., *U-Net* (MICCAI 2015); Tsung-Yi Lin et al., *Feature Pyramid Networks* & *Focal Loss* (CVPR/ICCV 2017); Stanford CS231n *Deep Learning for Computer Vision* | 两阶段与单阶段目标检测、交并比与非极大值抑制、跨尺度跳跃融合分割与深层特征感知风格迁移 |
