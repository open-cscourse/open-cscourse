# 卷积算法与优化

在多通道二维空间特征图上执行步幅为 $1$ 的 $3 \times 3$ 滑动窗口卷积时，单个 $256$ 通道残差层每搬运一字节片外数据便可支撑逾千次浮点乘加，理论算术强度远超现代加速芯片的屋顶线平衡拐点；然而直接按数学定义编译朴素七重嵌套循环，实测吞吐率往往不足硬件算力峰值的百分之五。症结源自二维滑动窗口与底层存储及矩阵算术单元的结构性冲突，相邻输出位置的输入感受野彼此高度重叠，嵌套循环在空间行与通道平面之间频繁跨步跳跃，导致重叠像素在复用前便被逐出一级数据缓存，零散的内层小窗口循环与浅层极短的输入通道维也难以拼装成驱动张量核心（Tensor Core，单指令周期内批量完成低位宽小矩阵乘累加的专用硬件脉动计算单元）所需的规整分块。若采用图像块转列矩阵（image-to-column，简称 Im2Col，将空间重叠的三维局部滑动窗口逐个提取拉直并拼成稠密列矩阵的数据重组方法）把卷积显式归约到 7.4.2 高度优化的通用矩阵乘法（general matrix multiplication，简称 GEMM，将两张稠密二维矩阵按行列内积批量乘累加的基础线性代数运算），虽能立刻激活硬件矩阵单元峰值算力，却要在片外显存中物化体积膨胀 $K_H \times K_W$ 倍的冗余工作区并额外消耗一整轮全局显存读写带宽。围绕消除不规则窗口访存、免除片外显存膨胀以及进一步削减算术乘法复杂度三重目标，现代深度学习系统演化出了片上隐式矩阵乘归约、变换域最小滤波快速卷积与端侧零拷贝量化微内核构成的技术谱系。

## 多通道二维卷积的代数结构与朴素访存失配

在经典信号处理与偏微分方程理论中，二维离散卷积要求先将卷积核沿高度与宽度翻转 $180^\circ$ 再做滑动加权求和；而在 PyTorch、TensorFlow 及底层算子库 cuDNN 中，卷积核权重（filter weights）是由梯度下降从数据中学习的自由参数，预先翻转与否仅相差一层静态坐标重编号，完全不改变模型的表达空间与收敛轨迹。工业界通称的二维卷积算子在严格代数定义上实现的是无翻转的多通道二维离散互相关（discrete cross-correlation，不预先翻转滤波器、直接按原始空间下标对齐滑动求内积的线性滤波运算）。沿用 7.2.1 与 7.4.1 的术语区分，下文提及“算子”时指计算图高层卷积运算，提及“核函数”（kernel）时专指发射到处理器核心上执行的底层程序，参与滑动内积的参数张量则统一称为“卷积核”或“滤波器权重”。

设四维输入特征图张量为 $X \in \mathbb{R}^{N \times C_{\text{in}} \times H \times W}$，其中 $N$ 为批大小，$C_{\text{in}}$ 为输入通道数，$H$ 与 $W$ 分别为输入特征图的空间高度与宽度；设卷积核权重张量为 $W_{\text{ker}} \in \mathbb{R}^{C_{\text{out}} \times C_{\text{in}} \times K_H \times K_W}$，其中 $C_{\text{out}}$ 为输出通道数（即滤波器个数），$K_H$ 与 $K_W$ 为卷积核的空间高度与宽度。为了灵活控制输出空间分辨率与单层感受野跨度，算子引入三组空间超参数，即四周对称补零的填充量（padding）$(p_H, p_W)$、窗口每次平移的步幅（stride）$(s_H, s_W)$ 以及相邻核采样点之间的空洞膨胀系数（dilation）$(d_H, d_W)$。当膨胀系数 $d_H > 1$ 时，$K_H$ 个采样点之间每隔 $d_H - 1$ 个像素才采样一次，卷积核在输入平面上实际张开的有效高度与有效宽度分别为

$$K_{H, \text{eff}} = d_H (K_H - 1) + 1, \qquad K_{W, \text{eff}} = d_W (K_W - 1) + 1$$

在经四周零填充扩展至 $(H + 2 p_H) \times (W + 2 p_W)$ 的虚拟输入平面上，首个合法窗口占用前 $K_{H, \text{eff}}$ 行，剩余 $H + 2 p_H - K_{H, \text{eff}}$ 行每向下滑动一步推进 $s_H$ 行，由此得到输出特征图 $Y \in \mathbb{R}^{N \times C_{\text{out}} \times H_{\text{out}} \times W_{\text{out}}}$ 的空间尺寸精确公式

$$H_{\text{out}} = \left\lfloor \frac{H + 2 p_H - d_H (K_H - 1) - 1}{s_H} \right\rfloor + 1, \qquad W_{\text{out}} = \left\lfloor \frac{W + 2 p_W - d_W (K_W - 1) - 1}{s_W} \right\rfloor + 1$$

对于批内第 $n$ 个样本、第 $c_{\text{out}}$ 个输出通道在空间坐标 $(h_{\text{out}}, w_{\text{out}})$ 处的输出值（省略可选的逐通道偏置项），其完整数学表达式为

$$Y_{n, c_{\text{out}}, h_{\text{out}}, w_{\text{out}}} = \sum_{c_{\text{in}}=0}^{C_{\text{in}}-1} \sum_{r=0}^{K_H-1} \sum_{s=0}^{K_W-1} \tilde{X}_{n, c_{\text{in}},\, h_{\text{out}} s_H + r d_H - p_H,\, w_{\text{out}} s_W + s d_W - p_W} \cdot W_{\text{ker},\, c_{\text{out}}, c_{\text{in}}, r, s}$$

当回溯得到的输入空间坐标 $h_{\text{in}} = h_{\text{out}} s_H + r d_H - p_H$ 与 $w_{\text{in}} = w_{\text{out}} s_W + s d_W - p_W$ 同时落在合法区间 $[0, H) \times [0, W)$ 内时，$\tilde{X}_{n, c_{\text{in}}, h_{\text{in}}, w_{\text{in}}}$ 取真实像素值 $X_{n, c_{\text{in}}, h_{\text{in}}, w_{\text{in}}}$，越出边界时取零填充值 $0$。

与全连接层为每一对输入输出位置分配独立参数不同，卷积算子最具标志性的结构特征是空间权重共享（weight sharing），即同一组滤波器参数 $W_{\text{ker},\, c_{\text{out}}, :, :, :}$ 在全部 $H_{\text{out}} \times W_{\text{out}}$ 个空间滑动位置上被反复重用。从线性代数视角考察，卷积对输入特征图依然保持严格线性，任何有限维线性映射都可以等价写为某张系数矩阵与展平输入向量的乘积。将单样本单通道的 $H \times W$ 输入特征图按行优先顺序拉直为长度 $H W$ 的列向量 $\operatorname{vec}(X)$，将输出特征图拉直为长度 $H_{\text{out}} W_{\text{out}}$ 的列向量 $\operatorname{vec}(Y)$，二维互相关严格等价于矩阵向量乘积 $\operatorname{vec}(Y) = T(W_{\text{ker}})\,\operatorname{vec}(X)$。由于同一组卷积核权重随窗口右移与下移在矩阵各行中周期性平移重现，系数矩阵 $T(W_{\text{ker}})$ 呈现出双层分块托普利茨矩阵（doubly block-Toeplitz matrix，外层块对角线恒定且每个子块内部每条对角线元素也恒定的高度结构化矩阵）形态[^743-toeplitz]，其几何滑动关系与稀疏矩阵结构对照如下图所示。

[^743-toeplitz]: 托普利茨矩阵（Toeplitz matrix，又称常对角矩阵）指满足 $T_{i, j} = t_{i - j}$、即每条从左上到右下的对角线上元素恒等的矩阵。在一维无跨步离散互相关中，等价变换矩阵直接为单层托普利茨矩阵；推广到二维图像平面后，行内水平滑动构成内层托普利茨子块，跨行垂直滑动又令各子块按外层托普利茨规律排布。

![二维滑动互相关感受野与双层分块托普利茨稀疏矩阵乘法的代数等价关系示意图。](fig/conv_toeplitz.svg){width=92%}

观察上图右侧以 $3 \times 3$ 输入与无填充 $2 \times 2$ 滤波器生成 $2 \times 2$ 输出的实例，在 $4 \times 9$ 的托普利茨矩阵 $T(W)$ 中，每行仅有 $4$ 个非零权重，其余 $5$ 个位置全为结构性零元素；放到视觉骨干网络常见的 $224 \times 224$ 特征图与 $3 \times 3$ 滤波器场景下，$T(W)$ 的每一行长达 $50176$ 列，非零元素却只有 $9$ 个，结构稀疏度高达 99.98% 以上。这一事实明确了工程演进方向，线性卷积在代数本质上等价于矩阵乘法，但直接物化稀疏托普利茨权重矩阵会引入海量无效零填充，高性能实现必须转向重组输入滑动窗口或改造寻址通路，剔除全部结构性零元素以构造紧凑的稠密矩阵运算。

按照上述数学定义，直接针对 NCHW 连续内存排布编写的朴素七重循环卷积核函数基准实现如下所示。

```python
def conv_out_size(in_size, kernel_size, pad=0, stride=1, dilation=1):
    """按零填充、滑动步幅与膨胀系数计算单维空间方向上的卷积输出长度。"""
    eff_kernel = dilation * (kernel_size - 1) + 1
    return (in_size + 2 * pad - eff_kernel) // stride + 1


def direct_conv2d_nchw(x, w, N, Cin, H, W, Cout, Kh, Kw, pad=0, stride=1, dilation=1):
    """采用朴素七重循环计算 NCHW 排布下的多通道二维互相关输出。"""
    Hout = conv_out_size(H, Kh, pad, stride, dilation)
    Wout = conv_out_size(W, Kw, pad, stride, dilation)
    out = [0.0] * (N * Cout * Hout * Wout)
    for n in range(N):
        for co in range(Cout):
            for oh in range(Hout):
                for ow in range(Wout):
                    acc = 0.0
                    for ci in range(Cin):
                        for r in range(Kh):
                            for s in range(Kw):
                                ih = oh * stride + r * dilation - pad
                                iw = ow * stride + s * dilation - pad
                                if 0 <= ih < H and 0 <= iw < W:
                                    x_idx = ((n * Cin + ci) * H + ih) * W + iw
                                    w_idx = ((co * Cin + ci) * Kh + r) * Kw + s
                                    acc += x[x_idx] * w[w_idx]
                    out[((n * Cout + co) * Hout + oh) * Wout + ow] = acc
    return out
```

核算上述七重循环的理论算术账本可以清晰定位其性能矛盾。整层共输出 $N C_{\text{out}} H_{\text{out}} W_{\text{out}}$ 个元素，每个输出元素在内层三重循环 $(c_{\text{in}}, r, s)$ 上执行 $C_{\text{in}} K_H K_W$ 次乘加运算（multiply-accumulate，简称 MAC，单步执行一次乘法与一次累加的算术操作，计作 $2$ 次浮点运算 FLOPs），总浮点运算次数为

$$\text{FLOPs}_{\text{conv}} = 2 N C_{\text{out}} H_{\text{out}} W_{\text{out}} C_{\text{in}} K_H K_W$$

以采用每元素 2 B 半精度浮点（FP16）的 ResNet-50 典型中间阶段卷积层 $N = 16, C_{\text{in}} = C_{\text{out}} = 256, H = W = H_{\text{out}} = W_{\text{out}} = 56, K_H = K_W = 3$ 为例，该层总运算量达 $2 \times 16 \times 256 \times 56^2 \times 256 \times 9 \approx 5.90 \times 10^{10}\text{ FLOPs}$；输入张量（约 $25.7\text{ MB}$）、卷积核权重（约 $1.18\text{ MB}$）与输出张量（约 $25.7\text{ MB}$）三者原始体积之和仅约 $52.6\text{ MB}$，理想状态下每字节片外访存可支撑超过 $1100\text{ FLOPs}$，远高于 5.2.3 与 7.4.1 建立的两三百 FLOPs/Byte 硬件屋顶线拐点。

尽管理论上属于纯粹的计算受限型算子，朴素七重循环在真实多核中央处理器（CPU）与图形处理器（GPU）上却遭遇三项严重的微架构失配。第一项失配来自跨步跳跃访存引发的缓存抖动。在 NCHW 排布下，同一行内的 $K_W$（通常仅为 $3$）个相邻像素连续存放，但窗口行号 $r$ 每递增 $1$ 就要跳过整行宽度 $W$，输入通道 $c_{\text{in}}$ 每递增 $1$ 更要跨越整张平面 $H \times W$；相邻输出点 $(o_h, o_w)$ 与 $(o_h, o_w + 1)$ 的 $3 \times 3$ 窗口原本有 $6$ 个像素重合，朴素循环却在扫完数百个通道平面后才推进到下一个 $o_w$，先前读入一级缓存的重叠像素早已被后续通道数据逐出，致使同一输入像素被重复从下级慢速存储读取多达 $K_H \times K_W$ 次。第二项失配来自浅层短通道与边界分支造成的向量化断裂。即便切换至通道最内层连续的 NHWC 布局，网络首层处理三通道彩色图像（$C_{\text{in}} = 3$，FP16 下仅 6 B）或单通道音频谱图（$C_{\text{in}} = 1$）时，连续内维既凑不齐 128 位（16 B）单指令多数据（single instruction, multiple data，简称 SIMD，由单条控制器指令同时对宽向量寄存器内多个数据通道执行相同算术的并行机制）加载宽度，也填不满张量核心要求的 $8$ 或 $16$ 整数倍分块内维，内层越界分支更在图像边缘持续打断指令流水。第三项失配来自碎片化循环结构难以映射至硬件矩阵乘累加指令（如 5.3.3 与 7.1.2 至 7.1.5 所述的块级矩阵指令），归约轴被切碎为 $C_{\text{in}}, K_H, K_W$ 三层短循环后，通用编译器仅凭自动循环交换难以生成满吞吐的矩阵单元指令流。

## 显式 Im2Col 矩阵乘归约与片外显存膨胀

既然卷积在代数上属于线性变换，而 7.4.2 已经构建了使稠密矩阵乘逼近硬件算力峰值的多级分块与异步流水体系，工程上最直接的突破路径便是将全部滑动窗口与滤波器重组为两张紧凑的稠密二维矩阵，把多通道卷积无损化归为单次通用矩阵乘法[^743-chellapilla-2006]。这一归约在 NCHW 视角下称为 Im2Col，在 NHWC 视角下对等式两侧同时转置则称为图像块转行矩阵（image-to-row，简称 Im2Row）。朴素七重循环访存瓶颈与显式 Im2Col 稠密归约的空间膨胀对比如下图所示。

[^743-chellapilla-2006]: 将多通道二维卷积通过显式 Im2Col 展开化归为稠密矩阵乘法并调用高度优化的底层 BLAS 库加速卷积神经网络的工程范式，由 Kumar Chellapilla、Sidd Puri 与 Patrice Simard 于 2006 年在《High Performance Convolutional Neural Networks for Document Processing》（IWFHR 2006）中确立，并成为早期 Caffe、Torch 等主流框架的标准卷积实现。

![朴素七重循环的跨步跳跃访存失配与显式 Im2Col 归约引发的片外显存膨胀对照示意图。](fig/im2col_expansion.svg){width=92%}

Im2Col 的几何重排直接对应前文的三重求和内积。每一个输出像素均由一个包含 $C_{\text{in}} \times K_H \times K_W$ 个元素的三维输入局部窗口与对应输出通道的三维滤波器做向量点积得到。记共享归约维总长度为 $K_{\text{gemm}} = C_{\text{in}} K_H K_W$，批内全部样本的空间输出位置总数为 $N_{\text{gemm}} = N H_{\text{out}} W_{\text{out}}$，稠密矩阵构造分两步完成。第一步重塑权重视图，滤波器权重 $W_{\text{ker}}$ 在 OIHW（即 $C_{\text{out}} \times C_{\text{in}} \times K_H \times K_W$）排布下物理内存原本连续，无需复制任何字节，仅修改形状元数据即可视作 $C_{\text{out}} \times K_{\text{gemm}}$ 的左矩阵 $W_{\text{mat}}$。第二步显式展开输入窗口，在全局内存中开辟一块形状为 $K_{\text{gemm}} \times N_{\text{gemm}}$ 的工作区缓冲区 $\operatorname{Col}$，遍历全部 $N_{\text{gemm}}$ 个输出位置，将每个位置对应的三维滑动窗口提取出来（越界零填充坐标直接写入常数 $0$），拉直成长度为 $K_{\text{gemm}}$ 的一列存入 $\operatorname{Col}$。原七重循环卷积由此精确化归为单次规模 $(M, N_{\text{gemm}}, K_{\text{gemm}}) = (C_{\text{out}},\, N H_{\text{out}} W_{\text{out}},\, C_{\text{in}} K_H K_W)$ 的标准稠密矩阵乘法

$$Y_{\text{mat}} = W_{\text{mat}} \cdot \operatorname{Col} \in \mathbb{R}^{C_{\text{out}} \times (N H_{\text{out}} W_{\text{out}})}$$

当 $N = 1$ 时，$Y_{\text{mat}}$ 的内存排布与 NCHW 输出张量天然重合；当 $N > 1$ 时仅需在写回阶段交换批次轴 $N$ 与输出通道轴 $C_{\text{out}}$（若采用 NHWC 排布下的 Im2Row 形式 $\operatorname{Row} \cdot W_{\text{mat}}^{\top}$，则任意批大小下输出均为天然连续的 NHWC 张量）。显式展开列矩阵并执行矩阵乘的实现如下所示。

```python
def im2col_explicit_gemm(x, w, N, Cin, H, W, Cout, Kh, Kw, pad=0, stride=1, dilation=1):
    """在全局缓冲区显式展开滑动窗口列矩阵 Col，再调用通用矩阵乘完成卷积。"""
    Hout = conv_out_size(H, Kh, pad, stride, dilation)
    Wout = conv_out_size(W, Kw, pad, stride, dilation)
    Kg, Ng = Cin * Kh * Kw, N * Hout * Wout
    col_buf = [0.0] * (Kg * Ng)
    for n in range(N):
        for oh in range(Hout):
            for ow in range(Wout):
                ng = (n * Hout + oh) * Wout + ow
                for ci in range(Cin):
                    for r in range(Kh):
                        for s in range(Kw):
                            ih = oh * stride + r * dilation - pad
                            iw = ow * stride + s * dilation - pad
                            if 0 <= ih < H and 0 <= iw < W:
                                kg = (ci * Kh + r) * Kw + s
                                col_buf[kg * Ng + ng] = x[((n * Cin + ci) * H + ih) * W + iw]
    out = [0.0] * (N * Cout * Hout * Wout)
    for co in range(Cout):
        for ng in range(Ng):
            acc = sum(w[co * Kg + kg] * col_buf[kg * Ng + ng] for kg in range(Kg))
            n, sp = ng // (Hout * Wout), ng % (Hout * Wout)
            out[(n * Cout + co) * (Hout * Wout) + sp] = acc
    return out, len(col_buf)
```

显式 Im2Col 一举扫清了驱动硬件矩阵单元的三项障碍。即便在首层 $C_{\text{in}} = 3$ 的浅层网络中，配合 $7 \times 7$ 或 $3 \times 3$ 滤波器后归约维 $K_{\text{gemm}} = C_{\text{in}} K_H K_W$ 立即扩展至 $147$ 或 $27$，空间维 $N_{\text{gemm}}$ 更长达数十万；所有边界补零判断均在展开阶段提前消解，后续 GEMM 核函数面对无分支、大尺寸的规整稠密矩阵，能够直接复用 7.4.2 的多级分块流水发挥张量核心高算力。在带填充、步幅为 $2$ 且膨胀为 $2$ 的多通道测试配置下，`im2col_explicit_gemm` 与 `direct_conv2d_nchw` 的输出最大绝对误差低于 $10^{-12}$。

然而，将展开矩阵 $\operatorname{Col}$ 显式物化在片外高带宽显存（high-bandwidth memory，简称 HBM，通过硅中介层立体堆叠在加速芯片旁以提供高吞吐带宽的片外显存）或主机侧动态随机存取存储器（dynamic random-access memory，简称 DRAM，以电容电荷保存比特的主存介质）中，会付出沉重的容量与带宽代价。相邻窗口重叠的像素在 $\operatorname{Col}$ 的不同列中被物理复制了多份，在最常见的步幅 $s_H = s_W = 1$ 且输出保持输入空间分辨率（$H_{\text{out}} = H, W_{\text{out}} = W$）的配置下，$\operatorname{Col}$ 相对原始输入张量 $X$ 的体积膨胀倍数为

$$\frac{|\operatorname{Col}|}{|X|} = \frac{N C_{\text{in}} K_H K_W H_{\text{out}} W_{\text{out}}}{N C_{\text{in}} H W} = K_H \times K_W$$

对 $3 \times 3$ 卷积而言，显式工作区膨胀为原始输入特征图的 $9$ 倍，对 $5 \times 5$ 与 $7 \times 7$ 卷积更膨胀至 $25$ 倍与 $49$ 倍。前文输入仅占 $25.7\text{ MB}$ 的残差层，显式生成 $\operatorname{Col}$ 需额外分配约 $231\text{ MB}$ 全局显存；高分辨率分割或视频生成模型处理 $512 \times 512$ 特征图时，单层临时工作区即可突破数吉字节而耗尽显存。此外，先启动展开核函数将膨胀 $9$ 倍的矩阵写回片外显存，再启动 GEMM 核函数将其重读入片上，多耗费了一整轮片外全局读写带宽；当输出通道数 $C_{\text{out}}$ 较小时，片外展开搬运耗时甚至超过矩阵乘本身的计算时间。

## 空间分块展开、隐式 GEMM 与深度可分离卷积

为了兼得稠密矩阵乘的高算力利用率与零显存膨胀，现代高性能算子库围绕“窗口重排究竟发生在存储层次哪一级”演进出了两级递进方案，并针对算术强度退化的特殊卷积变体专门剥离出独立内核路径。

第一级折中方案是空间与批次分块展开（chunked Im2Col）。算子库在片外全局显存中预先划定一块固定上限（例如 32 MiB）的循环复用工作区，将 $N_{\text{gemm}} = N H_{\text{out}} W_{\text{out}}$ 沿批次轴 $N$ 或空间行块切分为若干子批次，每次仅展开当前子块对应的列矩阵片段并立即调用一次中等规模 GEMM。分块展开将峰值工作区严格约束在固定预算以内，有效避免了显存溢出，但切碎后的多次展开写入与重读依然往返于片外全局显存，冗余带宽流量并未削减。

第二级根治方案是将 Im2Col 的下标映射彻底下沉到分块矩阵乘核函数内部，构成 NVIDIA cuDNN、开源模板库 CUTLASS 及 AMD MIOpen 的主力卷积实现，即隐式通用矩阵乘（implicit general matrix multiplication，简称隐式 GEMM，不在片外物化展开矩阵、改在向片上共享内存搬运分块时即时由线性下标反解张量坐标的矩阵乘卷积核函数）。回顾 7.4.2 的分块矩阵乘流水，每个线程块沿归约维 $K_{\text{gemm}}$ 步进时，原本就需要协作从片外 HBM 读取一块 $B_M \times B_K$ 的左矩阵子块与一块 $B_K \times B_N$ 的右矩阵子块暂存至片上静态随机存取存储器（static random-access memory，简称 SRAM，驻留计算裸片内部、兼具低延迟与高带宽的可编程共享内存或高速缓存），再由共享内存喂给寄存器与张量核心。隐式 GEMM 利用了 $\operatorname{Col}[k_g, n_g]$ 与原始输入像素之间确定的一一映射，线程在发起“片外全局显存至片上共享内存”加载指令时，直接在寄存器中由线性矩阵下标 $(k_g, n_g)$ 即时反解出多维输入坐标 $(n, c_{\text{in}}, h_{\text{in}}, w_{\text{in}})$，并借助硬件谓词掩码将越界坐标就地替换为零写入共享内存。片上张量核心看到的共享内存分块与显式展开时毫无二致，而片外全局显存自始至终保持零额外工作区，完整数据通路与逐通道深度卷积特例对照如下图所示。

![隐式 GEMM 片上共享内存即时坐标反解流水线与逐通道深度卷积原地光环寄存器滑窗特例对比示意图。](fig/implicit_gemm_tile.svg){width=92%}

在具体坐标换算上，给定线性归约下标 $k_g \in [0, C_{\text{in}} K_H K_W)$ 与线性空间输出下标 $n_g \in [0, N H_{\text{out}} W_{\text{out}})$，仅需两组整数商余拆分即可由 $k_g$ 解出输入通道 $c_{\text{in}}$ 与滤波器偏移 $(r, s)$、由 $n_g$ 解出样本号 $n$ 与输出位置 $(o_h, o_w)$，进而代入 $h_{\text{in}} = o_h s_H + r d_H - p_H$ 与 $w_{\text{in}} = o_w s_W + s d_W - p_W$ 定位源像素[^743-fast-divmod]。零全局展开缓冲区的隐式 GEMM 片上分块核函数实现如下所示。

[^743-fast-divmod]: 在 GPU 指令集中，通用 32 位整数除法与取模耗时高达数十个时钟周期。由于单次核函数运行期间 $W_{\text{out}}$、$H_{\text{out}} W_{\text{out}}$、$K_W$ 与 $K_H K_W$ 均为固定正整数除数，CUTLASS 等工业级隐式 GEMM 会在 CPU 主机启动核函数前基于 Granlund-Montgomery 快速整数除法算法预计算各除数的定点倒数魔数与右移位数，使设备端仅凭单条高半字整数乘法与移位指令即可在两三拍内完成商余拆解，将地址换算延迟完全隐藏在访存流水背后。

```python
def implicit_im2col_fetch(x, Cin, H, W, Hout, Wout, Kh, Kw, pad, stride, dilation, kg, ng):
    """将线性矩阵乘坐标 (kg, ng) 即时反解为原始输入特征图坐标并完成越界补零读取。"""
    ci, rem = kg // (Kh * Kw), kg % (Kh * Kw)
    r, s = rem // Kw, rem % Kw
    n, sp = ng // (Hout * Wout), ng % (Hout * Wout)
    oh, ow = sp // Wout, sp % Wout
    ih = oh * stride + r * dilation - pad
    iw = ow * stride + s * dilation - pad
    if 0 <= ih < H and 0 <= iw < W:
        return x[((n * Cin + ci) * H + ih) * W + iw]
    return 0.0


def implicit_gemm_conv2d_tile(x, w, out, N, Cin, H, W, Cout, Kh, Kw,
                              pad, stride, dilation, pid_m, pid_n, BM, BN, BK):
    """单个隐式 GEMM 分块程序实例在片上加载阶段即时换算坐标，零全局展开缓冲区。"""
    Hout = conv_out_size(H, Kh, pad, stride, dilation)
    Wout = conv_out_size(W, Kw, pad, stride, dilation)
    M, Ng, Kg = Cout, N * Hout * Wout, Cin * Kh * Kw
    acc = [[0.0] * BN for _ in range(BM)]
    for k0 in range(0, Kg, BK):
        a_tile = [
            [w[(pid_m * BM + i) * Kg + (k0 + p)] if (pid_m * BM + i < M and k0 + p < Kg) else 0.0
             for p in range(BK)]
            for i in range(BM)
        ]
        b_tile = [
            [implicit_im2col_fetch(x, Cin, H, W, Hout, Wout, Kh, Kw, pad, stride, dilation,
                                   k0 + p, pid_n * BN + j)
             if (k0 + p < Kg and pid_n * BN + j < Ng) else 0.0
             for j in range(BN)]
            for p in range(BK)
        ]
        for i in range(BM):
            for j in range(BN):
                acc[i][j] += sum(a_tile[i][p] * b_tile[p][j] for p in range(BK))
    for i in range(BM):
        co = pid_m * BM + i
        for j in range(BN):
            ng = pid_n * BN + j
            if co < M and ng < Ng:
                n, sp = ng // (Hout * Wout), ng % (Hout * Wout)
                out[(n * Cout + co) * (Hout * Wout) + sp] = acc[i][j]
```

当隐式 GEMM 建立在 NHWC 张量排布之上并将输入通道轴 $C_{\text{in}}$ 置于归约最内层连续维时，线程束在固定窗口偏移 $(r, s)$ 下沿 $c_{\text{in}}$ 轴每次连续读取 $8$ 个 FP16 元素，能够直接生成 128 位合并向量化异步拷贝指令（如 `cp.async` 或张量内存加速器多维盒式异步加载），同时兑现零展开显存占用、满带宽合并读取与张量核心满吞吐乘加三重收益。此外，当卷积核退化为 $K_H = K_W = 1$ 且 $s_H = s_W = 1, p_H = p_W = 0$ 的逐点卷积（$1 \times 1$ pointwise convolution）时，窗口间无任何空间重叠，$\operatorname{Col}$ 与原始特征图在物理内存上完全同一，无需任何显式或隐式坐标反解便直接等同于一次原生稠密 GEMM。

如上图右侧通道所示，轻量化视觉骨干（MobileNet、ConvNeXt）与现代混合序列状态空间模块广泛采用的深度可分离卷积（depthwise separable convolution，将多通道空间卷积拆解为逐通道独立空间滤波与 $1 \times 1$ 逐点跨通道线性混合两步串联的轻量化卷积结构）构成了一类必须偏离 GEMM 管线的重要特例。其第二步 $1 \times 1$ 逐点卷积天然契合稠密 GEMM，但第一步分组数等于通道数（$G = C_{\text{in}} = C_{\text{out}}$）的逐通道深度卷积取消了跨通道归约求和，总浮点运算量骤降至 $2 N C_{\text{in}} H_{\text{out}} W_{\text{out}} K_H K_W$，较标准卷积缩减了 $C_{\text{out}}$ 倍。以 $3 \times 3$ 半精度逐通道深度卷积为例，每读入 2 B 输入并写出 2 B 输出仅执行约 $18\text{ FLOPs}$，理论算术强度从上千 FLOPs/Byte 跌落至约 $4.5\text{ FLOPs/Byte}$，彻底转为受片外显存带宽支配的访存受限算子（详见 7.4.4）。若强行将其塞入隐式 GEMM，每个独立通道对应的左矩阵高度 $M = 1$、归约维 $K_{\text{gemm}} = 9$，送入 $16 \times 16 \times 16$ 张量核心时超过九成算术通道都在乘无效填充零。工业算子库针对逐通道深度卷积一律改写专门的原地光环（halo region，分块四周为支撑边界滤波而多读入的一圈重叠邻域像素）寄存器滑动窗口核函数，令单个线程块一次性将包含光环边界的 $18 \times 18$ 输入块载入共享内存与寄存器，在寄存器文件内通过行移位复用直接完成 $16 \times 16$ 输出块的 $3 \times 3$ 乘加并就地融合激活函数写回，以最小片外访存流量逼近显存带宽上限。

## Winograd 最小滤波算法推导与数值稳定边界

隐式 GEMM 解决了不规则访存与矩阵单元映射难题，却没有减少每个输出像素耗费的算术乘法总数。在经典信号处理中，借助快速傅里叶变换（fast Fourier transform，简称 FFT，在 $O(N \log N)$ 复杂度内完成时空间域与频域双向转换的快速算法）与卷积定理将大核卷积转入频域做逐点复数相乘可显著降低渐近复杂度；但深度学习中最密集的卷积核尺寸极小（绝大多数为 $3 \times 3$ 且步幅为 $1$），整图二维 FFT 引入的复数扩展、频域权重存储与共轭对称变换开销反而得不偿失。1980 年，什穆埃尔·维诺格拉德（Shmuel Winograd）在库克与图姆（Cook-Toom）多项式插值方法基础上证明了有限长小窗口离散滤波所需通用乘法次数的代数下界，给出了达到该下界的维诺格拉德最小滤波算法（Winograd minimal filtering algorithm，基于多项式插值达到有限长离散滤波通用乘法次数理论下界的快速卷积算法）；2016 年，Andrew Lavin 与 Scott Gray 将其重构为变换域批量矩阵乘流水线引入深度神经网络，在步幅为 $1$ 的 $3 \times 3$ 卷积上实现了 $2.25$ 倍的算术乘法削减[^743-winograd-2016]。

[^743-winograd-2016]: 最小滤波代数复杂性下界定理见 Shmuel Winograd 1980 年专著《Arithmetic Complexity of Computations》（SIAM）；将其组织为“变换、变换域批量矩阵乘、逆变换”GPU 流水线的奠基论文见 Andrew Lavin 与 Scott Gray 发表在 CVPR 2016 的《Fast Algorithms for Convolutional Neural Networks》。

按照标准记号，以长度 $r$ 的一维滤波器联合算出 $m$ 个相邻步幅为 $1$ 的一维互相关输出的最小滤波算法记作 $F(m, r)$。滑动窗口从第 $0$ 个位置平移至第 $m - 1$ 个位置共覆盖 $m + r - 1$ 个连续输入元素，维诺格拉德定理证明实数域上精确计算 $F(m, r)$ 所需的非平凡通用乘法次数下界恰好等于输入窗口长度

$$\mu\bigl(F(m, r)\bigr) = m + r - 1$$

以工程上最稳健的一维 $F(2, 3)$（联合输出 $m = 2$ 点、滤波器长度 $r = 3$，对应输入窗口长度 $2 + 3 - 1 = 4$）为例，设输入四元向量为 $d = [d_0, d_1, d_2, d_3]^{\top}$，三抽头滤波器为 $g = [g_0, g_1, g_2]^{\top}$，按定义待求的两个相邻输出为

$$y_0 = d_0 g_0 + d_1 g_1 + d_2 g_2, \qquad y_1 = d_1 g_0 + d_2 g_1 + d_3 g_2$$

独立计算两式需 $2 \times 3 = 6$ 次乘法。观察两式中 $d_1, d_2$ 与 $g_0, g_1, g_2$ 的交叉耦合，选取多项式插值节点 $(0, 1, -1, \infty)$ 构造对称与反对称线性组合，定义如下 $4$ 个仅含单次标量乘法的中间乘积项

$$\begin{aligned}
m_0 &= (d_0 - d_2)\, g_0, & m_1 &= (d_1 + d_2)\,\frac{g_0 + g_1 + g_2}{2}, \\
m_2 &= (d_2 - d_1)\,\frac{g_0 - g_1 + g_2}{2}, & m_3 &= (d_1 - d_3)\, g_2
\end{aligned}$$

下面直接用初等代数核验如何仅凭加减法由 $m_0, m_1, m_2, m_3$ 还原 $y_0$ 与 $y_1$。先将 $m_1 + m_2$ 与 $m_1 - m_2$ 按偶部 $(g_0 + g_2)/2$ 与奇部 $g_1/2$ 合并同类项，立得

$$m_1 + m_2 = \frac{g_0 + g_2}{2}\bigl((d_1 + d_2) + (d_2 - d_1)\bigr) + \frac{g_1}{2}\bigl((d_1 + d_2) - (d_2 - d_1)\bigr) = d_2 g_0 + d_1 g_1 + d_2 g_2$$

$$m_1 - m_2 = \frac{g_0 + g_2}{2}\bigl((d_1 + d_2) - (d_2 - d_1)\bigr) + \frac{g_1}{2}\bigl((d_1 + d_2) + (d_2 - d_1)\bigr) = d_1 g_0 + d_2 g_1 + d_1 g_2$$

第一式右侧较目标 $y_0$ 多出 $+d_2 g_0$、缺少 $+d_0 g_0$，加上 $m_0 = d_0 g_0 - d_2 g_0$ 恰好抵消冗余项；第二式右侧较目标 $y_1$ 多出 $+d_1 g_2$、缺少 $+d_3 g_2$，减去 $m_3 = d_1 g_2 - d_3 g_2$ 同样精确还原

$$m_0 + m_1 + m_2 = d_0 g_0 + d_1 g_1 + d_2 g_2 = y_0, \qquad m_1 - m_2 - m_3 = d_1 g_0 + d_2 g_1 + d_3 g_2 = y_1$$

在滤波器组合 $(g_0 \pm g_1 + g_2)/2$ 预先算妥的前提下，在线阶段仅耗费 $4$ 次输入加减、$4$ 次乘法与 $4$ 次输出加减，便无任何近似损失地取代了原本的 $6$ 次乘法。引入哈达玛逐元素乘积（Hadamard elementwise product，两个同形状张量在相同坐标位置上逐点相乘的二元运算）记号 $\odot$，一维 $F(2, 3)$ 可写成紧凑矩阵形式 $y = A^{\top}\!\left[(G g) \odot (B^{\top} d)\right]$，其中三个定常数变换矩阵分别为

$$B^{\top} = \begin{bmatrix} 1 & 0 & -1 & 0 \\ 0 & 1 & 1 & 0 \\ 0 & -1 & 1 & 0 \\ 0 & 1 & 0 & -1 \end{bmatrix}, \qquad G = \begin{bmatrix} 1 & 0 & 0 \\ \frac{1}{2} & \frac{1}{2} & \frac{1}{2} \\ \frac{1}{2} & -\frac{1}{2} & \frac{1}{2} \\ 0 & 0 & 1 \end{bmatrix}, \qquad A^{\top} = \begin{bmatrix} 1 & 1 & 1 & 0 \\ 0 & 1 & -1 & -1 \end{bmatrix}$$

推广至二维平面时，沿高度轴与宽度轴嵌套施加同一组一维线性变换（代数上对应克罗内克积 $B^{\top} \otimes B^{\top}$、$G \otimes G$ 与 $A^{\top} \otimes A^{\top}$），即得二维最小滤波算法 $F(2 \times 2, 3 \times 3)$。算法从零填充后的输入平面按步幅 $2$ 切取彼此重叠 $2$ 行或 $2$ 列的 $4 \times 4$ 窗口 $d \in \mathbb{R}^{4 \times 4}$，与 $3 \times 3$ 滤波器 $g \in \mathbb{R}^{3 \times 3}$ 通过双边矩阵变换生成 $2 \times 2$ 输出子块

$$Y_{\text{tile}} = A^{\top} \!\left[(G g G^{\top}) \odot (B^{\top} d B)\right] A$$

当引入 $C_{\text{in}}$ 个输入通道、$C_{\text{out}}$ 个输出通道以及整批切分出的 $P = N \lceil H_{\text{out}} / 2 \rceil \lceil W_{\text{out}} / 2 \rceil$ 个 $4 \times 4$ 输入窗口块时，输出逆变换 $A^{\top}(\cdot)A$ 的线性可交换性发挥了决定性作用。令谱权重块 $U_{c_{\text{out}}, c_{\text{in}}} = G g_{c_{\text{out}}, c_{\text{in}}} G^{\top} \in \mathbb{R}^{4 \times 4}$，第 $\tilde{p}$ 个空间窗口的谱输入块 $V_{c_{\text{in}}, \tilde{p}} = B^{\top} d_{c_{\text{in}}, \tilde{p}} B \in \mathbb{R}^{4 \times 4}$，把逆变换提取到跨输入通道求和号之外，有严格恒等式

$$\sum_{c_{\text{in}}=0}^{C_{\text{in}}-1} A^{\top} \!\left(U_{c_{\text{out}}, c_{\text{in}}} \odot V_{c_{\text{in}}, \tilde{p}}\right) A = A^{\top} \!\left(\sum_{c_{\text{in}}=0}^{C_{\text{in}}-1} U_{c_{\text{out}}, c_{\text{in}}} \odot V_{c_{\text{in}}, \tilde{p}}\right) A$$

逆变换外提不仅将输出变换开销摊薄了 $C_{\text{in}}$ 倍（输入变换同样被 $C_{\text{out}}$ 个输出通道共享而摊薄 $C_{\text{out}}$ 倍），更令 $4 \times 4$ 变换域中每一个固定谱坐标 $(\xi, \nu) \in \{0, 1, 2, 3\}^2$ 上的跨通道累加

$$M_{c_{\text{out}}, \tilde{p}}^{(\xi, \nu)} = \sum_{c_{\text{in}}=0}^{C_{\text{in}}-1} U_{c_{\text{out}}, c_{\text{in}}}^{(\xi, \nu)} \cdot V_{c_{\text{in}}, \tilde{p}}^{(\xi, \nu)}$$

精确构成一个规模为 $(C_{\text{out}}, P, C_{\text{in}})$ 的标准稠密矩阵乘法。整层二维 Winograd 卷积的核心算术由此转化为 $16$ 个相互独立的批量稠密矩阵乘（batched GEMM），可直接驱动 7.4.2 的硬件张量核心全速运行，完整四阶段流水线如下图所示。

![二维 Winograd $F(2 \times 2, 3 \times 3)$ 快速卷积的离线核变换、在线纯加减变换与 16 桶批量矩阵乘流水线示意图。](fig/winograd_flow.svg){width=92%}

对比单块算术复杂度可知，直接卷积或隐式 GEMM 计算一个 $2 \times 2$ 输出子块在每对 $(c_{\text{in}}, c_{\text{out}})$ 通道上需执行 $4 \times 9 = 36$ 次乘法；而在 $F(2 \times 2, 3 \times 3)$ 中，$B^{\top}$ 与 $A^{\top}$ 元素仅含 $0$ 与 $\pm 1$（在线正逆变换零通用乘法），$4 \times 4$ 变换域仅执行 $16$ 次乘法，在线通用乘法次数缩减至原来的 $16 / 36 = 4 / 9 \approx 44.4\%$，理论算术乘法加速比达 $2.25$ 倍。利用可分离一维列行加减实现的二维输入正变换与输出逆变换代码如下所示。

```python
def _bt_1d(d0, d1, d2, d3):
    return [d0 - d2, d1 + d2, d2 - d1, d1 - d3]


def _at_1d(m0, m1, m2, m3):
    return [m0 + m1 + m2, m1 - m2 - m3]


def winograd_transform_input_4x4(d):
    """对 4x4 输入窗口执行 V = B^T d B 二维纯加减变换，在线阶段零通用乘法。"""
    cols = [_bt_1d(d[0][c], d[1][c], d[2][c], d[3][c]) for c in range(4)]
    return [_bt_1d(cols[0][r], cols[1][r], cols[2][r], cols[3][r]) for r in range(4)]


def winograd_inverse_4x4(m):
    """对 4x4 变换域乘积块执行 Y = A^T M A 二维逆变换，还原 2x2 空间输出子块。"""
    cols = [_at_1d(m[0][c], m[1][c], m[2][c], m[3][c]) for c in range(4)]
    return [_at_1d(cols[0][r], cols[1][r], cols[2][r], cols[3][r]) for r in range(2)]
```

对于 $N = 2, C_{\text{in}} = 4, C_{\text{out}} = 6$ 的 $8 \times 8$ 特征图，直接卷积共执行 $27648$ 次乘法，而二维 Winograd 流水仅执行 $12288$ 次在线乘法（比值精确等于 $2.25$），在偶数整除尺寸与需做尾块边界裁剪的 $7 \times 9$ 奇数尺寸下，与参考直接卷积的最大绝对误差均低于 $10^{-12}$。

继续增大输出分块边长 $m$ 虽然能在代数上进一步压缩每像素分摊的 $(m + 2)^2 / m^2$ 次乘法（例如 $F(4 \times 4, 3 \times 3)$ 将每像素乘法降至 $36 / 16 = 2.25$ 次、理论加速 $4.00$ 倍，$F(6 \times 6, 3 \times 3)$ 降至 $64 / 36 \approx 1.78$ 次、理论加速 $5.06$ 倍），但在工业低精度系统中却受到严格的数值稳定边界制约。分块尺寸放大时的条件数恶化规律与通道分块布局协同机制如下图所示。

![Winograd 分块放大引发的范德蒙德条件数失稳边界与 NCHWc 通道分块 SIMD 向量化协同示意图。](fig/winograd_cond_nchwc.svg){width=92%}

制约分块无限放大的数学根源在于范德蒙德（Vandermonde）插值矩阵的病态放大。构造 $F(m, 3)$ 需在实数轴上选取 $m + 2$ 个互异插值点，其中 $F(2, 3)$ 仅用 $(0, 1, -1, \infty)$，系数全为良态的 $0, \pm 1$ 与二进制精确分数 $\pm 1/2$；一旦扩展至 $F(4, 3)$（取 $0, \pm 1, \pm 2, \infty$）与 $F(6, 3)$（取 $0, \pm 1, \pm 2, \pm 1/2, \infty$），节点高次幂生成的实范德蒙德矩阵及拉格朗日逆矩阵中便涌现出 $4, 8, 16$ 等放大系数以及 $1/6, 1/24, 1/90$ 等无限循环二进制分数，变换矩阵的谱条件数随阶数呈指数级增长[^743-vandermonde]。在仅有 10 位显式尾数（相对机器精度约 $9.77 \times 10^{-4}$）的 FP16 运算中，大幅值正变换系数先将输入舍入噪声放大一至两个数量级，逆变换又对绝对值相近的大中间项做减法抵消高次项，诱发严重的相近数相减有效数字抵消（catastrophic cancellation），足以令单层相对误差恶化至 $10^{-1}$ 量级甚至在深层累加后溢出为非数值（NaN）。此外，大分块还会令变换域工作区与离线谱权重体积膨胀 $(m + 2)^2 / m^2$ 及 $(m + 2)^2 / 9$ 倍，且当卷积步幅 $s_H = s_W = 2$（破坏紧密平移重叠）或核尺寸达 $7 \times 7$（变换加减法开销反超乘法收益）时均不再适用。

[^743-vandermonde]: 实数轴等距或近似等距插值节点构成的 $k$ 阶实范德蒙德矩阵条件数至少按 $\Omega(2^k)$ 指数增长。数值误差研究（如 Vincent 等 2017 年与 Barabasz 等 2020 年对低精度 Winograd 误差界的分析）表明，在 FP16 推理中启用 $F(4 \times 4, 3 \times 3)$ 通常必须在正逆变换与累加阶段升至 32 位单精度浮点（FP32），或改用复数单位根与勒让德多项式正交节点的良态变体。

在步幅为 $1$ 的 $3 \times 3$ 优势区间内，为了把在线正逆变换的加减法开销压至最低，多核 CPU 与向量处理器普遍将 Winograd 与 7.4.1 介绍的 NCHWc 通道分块分形布局（如 512 位 AVX-512 FP32 下取 $c = 16$ 的 NCHW16c，128 位 ARM NEON 下取 $c = 4$ 或 FP16 $c = 8$）深度绑定。如上图右侧所示，每个空间像素内部连续紧挨存放 $c$ 个通道，恰好填满一条硬件 SIMD 向量寄存器；执行 `_bt_1d` 与 `_at_1d` 时，单条向量加减指令即可同时并行变换 $c$ 个通道，全程保持单位步长连续读写并免除通道与空间块之间的显式转置。

## 端侧直接微内核与零拷贝指针表间接卷积

当部署环境从拥有数十吉字节 HBM 的数据中心加速卡转向智能手机、车载域控制器与物联网微控制器（MCU）等端侧芯片时，算子设计约束发生根本转变。端侧低功耗内存（LPDDR）容量与带宽受限，微控制器甚至仅有数百千字节片上 SRAM，无法容忍显式 Im2Col 膨胀 $9$ 至 $25$ 倍的数兆字节临时工作区；同时，相机视频流与本地语音交互的批大小恒为 $N = 1$ 且连续数万帧输入形状恒定，端侧 CPU 依赖的 128 位 SIMD 向量单元（如 ARM NEON 或 RISC-V Vector）缺乏云端 GPU 宽大的线程束延迟隐藏能力，内层循环一旦出现条件分支或非对齐收集加载就会直接引发流水线停顿。

第一条端侧路径是彻底抛弃中间工作区，按架构物理向量寄存器容量配平定制直接卷积微内核（direct convolution micro-kernel）。以配备 $32$ 个 128 位向量寄存器的 ARMv8 处理器为例，引擎在模型加载期将滤波器权重离线打包为 $(C_{\text{out}} / N_r,\, K_H,\, K_W,\, C_{\text{in}},\, N_r)$ 紧凑块布局（$N_r$ 为单次并行计算的输出通道数，如 FP32 取 $N_r = 8$、8 位整数取 $N_r = 16$）；运行期在寄存器文件中常驻 $M_r$ 个水平相邻输出点乘以 $N_r$ 个输出通道的累加器阵列（如 $M_r = 4, N_r = 8$ 占 $8$ 个向量寄存器），沿 $(r, s)$ 与 $c_{\text{in}}$ 流式扫过 NHWC 输入并同步更新全部 $M_r \times N_r$ 个累加器。直接微内核实现了零工作区开销，但一旦面对任意步幅 $s > 1$、空洞膨胀 $d > 1$ 及图像四周零填充边界，水平相邻输出点对应的输入地址不再满足固定跨度偏移，算子库要么在内层汇编插入越界分支拖垮吞吐，要么为每种超参数组合维护一套特化汇编微内核而令移动端二进制体积急剧膨胀。

为了同时兼顾“像 Im2Col 一样以单一无分支微内核统一支持任意步幅、膨胀与填充”和“像直接卷积一样零像素复制”，Marat Dukhan 于 2019 年提出了间接卷积算法（indirect convolution algorithm，以轻量内存指针查找表替代输入像素物理复制的零拷贝端侧卷积实现），成为工业标准移动端算子库 XNNPACK（支撑 TensorFlow Lite、PyTorch Mobile 与 WebNN 引擎）的核心卷积底座[^743-dukhan-2019]。其寻址架构如下图所示。

[^743-dukhan-2019]: 间接卷积算法的完整推导、水平滑动指针列共享压缩及移动处理器实测评估见 Marat Dukhan 2019 年论文《The Indirect Convolution Algorithm》（arXiv:1907.02129）与 Google XNNPACK 开源实现；Facebook 开源端侧量化库 QNNPACK 亦采用了同源的间接指针表与零点预计算架构。

![端侧 NHWC 原地零拷贝指针表间接卷积与单份共享零向量寻址架构示意图。](fig/indirect_conv.svg){width=92%}

间接卷积巧妙借力了 NHWC 排布下“每个空间像素的全部 $C_{\text{in}}$ 个通道在物理内存中天然构成一段连续一维切片”的几何特征。输入特征图 $X$ 原地驻留不动，系统仅在全局分配唯一一份长度为 $C_{\text{in}}$ 的全零填充向量 `zero_vec`，并在初始化期建立一张形状为 $(N H_{\text{out}} W_{\text{out}}) \times (K_H K_W)$ 的轻量指针间接查找表（indirection table）。对于每个输出位置的第 $(r, s)$ 个窗口偏移，若回溯坐标 $(h_{\text{in}}, w_{\text{in}})$ 位于合法图像边界内，表项直接记录原输入对应像素通道切片的首地址指针；若落入四周零填充越界区，表项统一指向全局共享的 `zero_vec` 首地址。

这一层轻量指针表在端侧同时兑现了三重工程收益。首先是工作区体积缩减一至两个数量级，指针表项数与输入通道数 $C_{\text{in}}$ 完全脱钩，在 32 位端侧系统（每指针 4 B）运行 $C_{\text{in}} = 128$ 的 FP32 卷积时，显式展开每个采样点需复制 $512\text{ B}$ 数据，间接表仅存一个 $4\text{ B}$ 指针，工作区直接缩小至显式展开的 $1 / 128$（水平步幅恒定时相邻输出列还可共享列指针，再压缩近 $K_W$ 倍）。其次是跨帧推理零初始化开销，表项记录的是缓冲区内存地址偏移而非像素值本身，实时视频流后续帧原地覆盖刷新输入缓冲区后，整张指针表无需重建任何表项。最后是内层微内核彻底无分支且无地址乘加，底层微内核只需顺序解引用表内指针 `ptr` 并沿 `ptr[0 .. Cin - 1]` 连续发射 SIMD 向量加载与乘加指令，无需分辨当前指向真实像素抑或 `zero_vec`。以缓冲区对象引用与整数起始偏移构成的二元组模拟底层内存指针，间接卷积与无分支微内核实现如下所示。

```python
def build_indirection_table(x_nhwc, zero_vec, N, H, W, Cin, Kh, Kw, pad=0, stride=1, dilation=1):
    """构造零拷贝间接卷积指针表，合法位置指向原地输入切片，越界填充统一指向共享零向量。"""
    Hout = conv_out_size(H, Kh, pad, stride, dilation)
    Wout = conv_out_size(W, Kw, pad, stride, dilation)
    table = []
    for n in range(N):
        for oh in range(Hout):
            for ow in range(Wout):
                for r in range(Kh):
                    for s in range(Kw):
                        ih = oh * stride + r * dilation - pad
                        iw = ow * stride + s * dilation - pad
                        if 0 <= ih < H and 0 <= iw < W:
                            table.append((x_nhwc, ((n * H + ih) * W + iw) * Cin))
                        else:
                            table.append((zero_vec, 0))
    return table


def indirect_conv2d_nhwc(w_ohwi, table, N, Hout, Wout, Cin, Cout, Kh, Kw):
    """执行无越界分支的间接卷积微内核，按指针表流式读取连续通道切片完成点积。"""
    K_sp, Ng = Kh * Kw, N * Hout * Wout
    out_nhwc = [0.0] * (Ng * Cout)
    for out_pos in range(Ng):
        row_ptrs = table[out_pos * K_sp : (out_pos + 1) * K_sp]
        for co in range(Cout):
            w_base, acc = co * K_sp * Cin, 0.0
            for k_idx, (buf, base_off) in enumerate(row_ptrs):
                wk = w_base + k_idx * Cin
                acc += sum(buf[base_off + ci] * w_ohwi[wk + ci] for ci in range(Cin))
            out_nhwc[out_pos * Cout + co] = acc
    return out_nhwc
```

在包含填充、步幅为 $2$ 且膨胀系数为 $2$ 的 $C_{\text{in}} = 16$ 多通道场景下，上述间接表项数精确缩减至显式展开元素数的 $1 / 16$；且当原地覆盖更新输入张量模拟下一帧图像流入而不重新调用 `build_indirection_table` 时，`indirect_conv2d_nhwc` 依然产出与参考直接卷积逐点一致的结果。

## 低比特量化卷积微内核与算法选型谱系

在移动端 CPU、神经网络处理器（NPU）与高吞吐推理加速卡上，为将权重与激活带宽再压缩 $4$ 倍并激活高密度整数算术单元，卷积微内核广泛结合 8 位整数（有符号 INT8 或无符号 UINT8）非对称仿射量化（asymmetric affine quantization，借助浮点缩放步长与非零整数零点偏移将偏态实数区间映射至紧凑低比特整数网格的量化方式，详见 6.3.1 与 7.4.4）。在仿射映射下，实数激活 $x$ 与实数权重 $w$ 由浮点缩放步长 $s_x, s_w$ 及整数零点偏移 $z_x, z_w$ 表征为 $x \approx s_x (q_x - z_x)$ 与 $w \approx s_w (q_w - z_w)$。为经 ReLU、SiLU 或 GELU 激活后的特征图保留非零整数零点 $z_x$，既能让全部 $256$ 个离散码字紧密贴合单侧偏态区间（如 $[-0.2, 6.0]$），又能保证卷积四周填充的实数 $0.0$ 被整数码字 $q_x = z_x$ 无损精确表征。

然而，非零偏移 $z_x, z_w$ 直接威胁最内层微内核的指令吞吐。单个输出通道在归约维 $K = C_{\text{in}} K_H K_W$ 上的整数累加内积（含按 $s_x s_w$ 定标后的 32 位有符号整数通道偏置 $b_{c_{\text{out}}}$）为

$$A_{c_{\text{out}}} = \sum_{k=0}^{K-1} (q_{x, k} - z_x)(q_{w, k} - z_w) + b_{c_{\text{out}}}$$

若在内层循环中按括号顺序先执行减法 $q_{x, k} - z_x$，两个 8 位整数之差可能越出单字节表示区间（如 UINT8 下 $0 - 255 = -255$），迫使微内核在相乘前先将全部 8 位输入与权重拓宽（widen）为 16 位整数 INT16。位宽翻倍不仅令单条 128 位 SIMD 寄存器并行装载的通道数减半，更阻塞了现代处理器专为 8 位推理定制的单周期四路字节内积硬件指令（如 ARM 架构的 `SDOT` 与 `UDOT` 指令、x86 AVX-512 VNNI 的 `VPDPBUSD` 指令及 GPU 的 INT8 张量核心指令，它们均直接读取紧凑的纯 8 位字节流并一步累加进 INT32 寄存器）。朴素拓宽路径与代数展开离线零点抵消路径的微架构对比如下图所示。

![低比特 INT8 仿射量化微内核中内层减零点拓宽瓶颈与离线权重行和折叠抵消机制对比示意图。](fig/quant_zero_point.svg){width=92%}

破除位宽拓宽的方法是将内积乘积按分配律完全展开，依据各项是否依赖运行期动态输入拆解重组

$$A_{c_{\text{out}}} = \sum_{k=0}^{K-1} q_{x, k} q_{w, k} - z_w \sum_{k=0}^{K-1} q_{x, k} + \left(b_{c_{\text{out}}} - z_x \sum_{k=0}^{K-1} q_{w, k} + K z_x z_w\right)$$

上式首项 $\sum_k q_{x, k} q_{w, k}$ 不含任何零点减法，微内核可将紧凑的 8 位激活字节流与 8 位权重字节流直接喂入 `SDOT`、`VPDPBUSD` 或 INT8 张量核心全速累加至 INT32 寄存器。末尾括号内的 $b_{c_{\text{out}}} - z_x \sum_k q_{w, k} + K z_x z_w$ 仅依赖静态滤波器权重行和 $\sum_k q_{w, k}$ 与固定量化参数 $z_x, z_w$，可在模型离线打包权重时一次性预先算妥并直接折叠覆盖进该输出通道的 INT32 静态有效偏置 $b'_{c_{\text{out}}}$，在线推理期零额外开销。至于中间项 $-z_w \sum_k q_{x, k}$，即便权重也取非对称量化（$z_w \neq 0$），输入窗口行和 $\sum_k q_{x, k}$ 在全部 $C_{\text{out}}$ 个输出通道间完全共享，每窗口仅需累加一次；而在工业界最主流的“激活非对称量化（$z_x \neq 0$）配合权重逐通道对称量化（$z_w = 0$）”配置下，该中间项更是恒等于零、彻底消去。离线权重行和偏置折叠与免拓宽纯 8 位微内核内积实现如下所示。

```python
def precompute_quant_bias_i32(qw_i8, zx, zw=0, orig_bias_i32=0):
    """离线预计算权重行和零点补偿项并折入 32 位整数通道偏置。"""
    K = len(qw_i8)
    weight_sum = sum(qw_i8)
    return orig_bias_i32 - zx * weight_sum + K * zx * zw


def quantized_dot_int8_microkernel(qx_u8, qw_i8, effective_bias_i32, zw=0):
    """在不将 8 位输入拓宽减零点的前提下，用纯 8 位乘加配合预计算偏置还原精确点积。"""
    raw_mac = sum(qx * qw for qx, qw in zip(qx_u8, qw_i8))
    if zw == 0:
        return raw_mac + effective_bias_i32
    return raw_mac - zw * sum(qx_u8) + effective_bias_i32
```

在对称权重（$z_w = 0$）与全非对称（$z_w \neq 0$）两种量化配置下，上述免拓宽 8 位内积与先减零点再相乘的参考公式保持逐比特精确相等。综合本小节演进的五条技术路线，下表从在线乘法复杂度、片外工作区内存开销、超参数适应性及典型硬件定位四个维度归纳了卷积算子的工程选型谱系。

| 算法与实现路径 | 在线乘法量（相对直接卷积） | 额外片外工作区开销 | 核尺寸与步幅适应性 | 典型硬件平台与工业算子库定位 |
| --- | --- | --- | --- | --- |
| 原地光环寄存器滑动窗口 | 100%（无算术削减） | 零额外片外工作区 | 专精逐通道深度卷积（$G = C_{\text{in}}$） | GPU 与多核 CPU 上的逐通道深度可分离卷积核函数 |
| 显式 Im2Col 展开 + GEMM | 100%（无算术削减） | 高（整图约膨胀 $K_H \times K_W$ 倍；分块展开受限于固定缓冲） | 支持任意核尺寸、步幅、填充与空洞膨胀 | 早期框架默认路径，以及缺乏定制核函数时的跨平台后备实现 |
| 隐式 GEMM（片上即时反解） | 100%（无算术削减） | 零全局展开缓冲区（仅用常规片上 SRAM 分块） | 全通用（$1 \times 1$、大核、跨步与空洞卷积均高效） | 现代 GPU 与 AI 加速器主力卷积路径（cuDNN、CUTLASS、MIOpen） |
| 二维 Winograd $F(2 \times 2, 3 \times 3)$ | 降至 $4 / 9 \approx 44.4\%$（$m = 4$ 降至 25%） | 中等（暂存变换域谱张量，离线权重膨胀至 $16 / 9$ 倍） | 专精步幅为 $1$ 的 $3 \times 3$ 小核；大分块受低精度条件数制约 | 云端 GPU 与支持 NCHWc 的多核 CPU 高通道数 $3 \times 3$ 卷积加速 |
| 零拷贝指针表间接卷积 + 量化微内核 | 100%（纯 8 位字节内积免拓宽） | 极低（仅存 $(N H_{\text{out}} W_{\text{out}}) \times (K_H K_W)$ 项指针与单份零向量） | 零拷贝无分支统一支持任意步幅、膨胀与填充 | 移动端 CPU、嵌入式 MCU 与 INT8 端侧推理引擎（XNNPACK、QNNPACK） |

由于各路径优势区间随运行期张量形状、数值位宽与片上缓存容量动态迁移，7.4.8 剖析的工业级算子库（如 cuDNN 与 oneDNN）均在内部维护隐式 GEMM、多档分块 Winograd 及直接与间接微内核构成的多算法候选池，在首次执行或编译调优期结合启发式规则与硬件实测自动分派最优内核。7.4.2 与本小节完整建立了计算密集型算子的多级分块、坐标归约与代数降乘方法论；下一小节 7.4.4 将转向位于屋顶线左侧斜坡、受制于片外显存带宽与启动开销的访存受限算子，展开并行归约、在线归一化与逐元素融合范式。

## 参考来源

| 来源文献与公开课程 | 作者与年份 | 核心贡献与对应知识点 |
| --- | --- | --- |
| High Performance Convolutional Neural Networks for Document Processing (*IWFHR*) | Kumar Chellapilla, Sidd Puri, Patrice Simard（2006） | 确立将多通道二维卷积经显式 Im2Col 展开化归为稠密矩阵乘法以复用高性能 BLAS 库的经典工程路径 |
| cuDNN, Efficient Primitives for Deep Learning（arXiv:1410.0759）；NVIDIA CUTLASS Documentation *Implicit GEMM Convolution* | Sharan Chetlur 等（2014）；NVIDIA CUTLASS 团队（2023–2024） | 提出受限工作区分块展开与片上共享内存加载期即时商余坐标反解（配合快速整数除法魔数）的隐式 GEMM 核函数架构 |
| *Arithmetic Complexity of Computations*（SIAM）；Fast Algorithms for Convolutional Neural Networks (*CVPR*) | Shmuel Winograd（1980）；Andrew Lavin, Scott Gray（2016） | 建立最小滤波通用乘法次数下界定理，导出二维 $F(2 \times 2, 3 \times 3)$ 变换域 16 桶批量矩阵乘流水线与范德蒙德条件数误差边界 |
| The Indirect Convolution Algorithm（arXiv:1907.02129）；Google XNNPACK 与 Facebook QNNPACK 技术文档 | Marat Dukhan（2019） | 提出依托 NHWC 连续通道切片与单份共享零向量的轻量指针间接查找表架构，实现端侧零拷贝无分支通用微内核 |
| Quantization and Training of Neural Networks for Efficient Integer-Arithmetic-Only Inference (*CVPR*)；《智能计算系统》（第 2 版） | Benoit Jacob 等（2018）；陈云霁、李玲、李威、郭崎、杜子东（2024） | 系统阐述多通道卷积算子计算访存特征，以及 8 位非对称仿射量化微内核中的离线权重行和零点偏移折叠抵消方法 |
| CMU 10-414/714 *Deep Learning Systems* 公开课程讲义 | Zico Kolter, Tianqi Chen（2022–2024） | 梳理多通道卷积托普利茨等价结构、Im2Col 显存膨胀定量核算与 NCHWc 通道分块向量化布局协同设计 |
