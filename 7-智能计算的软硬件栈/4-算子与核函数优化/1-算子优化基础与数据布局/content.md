# 算子优化基础与数据布局

在 7.2 与 7.3 中，我们沿智能计算软件栈自顶向下梳理了深度学习框架如何将神经网络表达为张量计算图，以及人工智能编译器如何通过多层中间表示将高层算子图下降为设备可执行代码。7.3.5 在收束后端代码生成时指出了一个贯穿工业实践的工程边界，通用编译器能够以低成本自动融合大批规整的逐点与简单归约子图，但面对占据大模型与深度网络绝大部分耗时的矩阵乘法、卷积、长序列注意力与动态混合专家路由等核心算子时，要想将硬件算力与带宽压榨至物理极限，依然依赖深度调优的算子库与定制核函数。从本小节开始，7.4 整节将深入软硬件交界处的底层执行底座，系统探讨高性能算子与核函数的算法变形、片上存储调度及工程实现。

在篇章组织上，通用图形处理器（graphics processing unit，简称 GPU）的微架构与线程级编程模型已在第 5 章讲授，专用人工智能加速器的运算阵列与片上存储设计也已在 7.1 展开；倘若本节按零散硬件特性切分章节，同一套软件优化机理就会在不同芯片名词下割裂重复。因此，7.4 整节按矩阵乘（7.4.2）、卷积（7.4.3）、访存受限与常用归约算子（7.4.4）、块级核函数编程语言（7.4.5）、注意力（7.4.6）、稀疏与混合专家（7.4.7）以及工业算子库与异构开发（7.4.8）等稳定的算子类别与生态层次划分小节，使数据分块、局部性复用、双缓冲与片上融合等核心思想在各类算子中反复印证并逐级深化。本小节作为整节开篇，负责建立全节共用的性能瓶颈标尺、动态执行共性优化机理以及形式化的内存布局代数语言。

沿用 7.2.1 确立的术语约定，下文提及“算子”（operator）时指模型计算图中的高层数学运算节点（如矩阵乘法或二维卷积），提及“核函数”（kernel）时专门指发射到图形处理器或专用 AI 加速器硬件上并行执行的底层设备程序；提及“主机”时均指运行框架调度并发起设备调用的 CPU 主机（host）。本小节按照“确立性能标尺—压榨动态执行—统一静态布局”的三段逻辑展开，整体脉络如下图所示。

![本小节的逻辑结构导图。从峰值算力与片外带宽悬殊的硬件矛盾出发，依次建立屋顶线瓶颈标尺与三条开发路线、数据局部性分块与双缓冲延迟隐藏机制，以及特征图分形排布与形状步长异或布局代数，统一支撑后续各小节具体算子优化。](fig/roadmap.svg){width=94%}

全节第一部分将首先界定核函数层在软硬件栈中的契约定位，回应“面对一个慢算子应当朝哪个方向优化、何时值得手工编写核函数”的决策前提。文中将引入算术强度（arithmetic intensity）与屋顶线模型（Roofline model），依据硬件机器平衡拐点严格划分访存受限型与计算受限型两类算子瓶颈及各自的主攻优化方向，并对比调用成熟算子库、依赖 AI 编译器自动生成与手写定制核函数三条工程路线的选型准则。

明确宏观瓶颈方向后，第二部分将深入核函数的动态执行过程，回应“为何理论计算密度很高的算子在朴素循环下仍受困于显存带宽，以及如何让计算单元满载运转”的执行问题。该部分将从时间局部性、空间局部性与循环重用距离（reuse distance）出发，界定循环重排、拆分分块、展开与底层内联指令的收益边界，以二维可分离滤波为算例定量演示算法拆解配合片上分块融合如何同时削减乘法次数与片外显存流量，随后阐明映射硬件矩阵指令的张量化（tensorization）、重叠搬运与计算的乒乓双缓冲（double buffering）流水及软件预取机理。

第二部分要求的宽向量连续加载、固定形状矩阵指令喂数与多缓冲共享内存高并发读写，都对“多维张量在一维物理线性内存中如何摆放”提出了严格约束。第三部分将围绕静态存储排布展开，先对比行主序、列主序以及四维特征图的 `NCHW`、`NHWC` 与适配向量寄存器和矩阵分形单元的 `NC1HWC0`（常统称 `NCHWc`）排布；接着形式化引入由形状元组与步长元组配对构成的层次化布局代数，演示分块复合、连续维合并化简、命名轴与零步长多设备复制布局，并推导零空间开销消除片上共享内存多路存储体冲突的按位异或交错（Swizzle）变换与步长视图重排。

读完本小节，读者应当能够运用算术强度与屋顶线平衡拐点判定给定算子在特定输入形状下的瓶颈类别，指出主攻优化方向并合理抉择工程实现路线；能够从重用距离视角解释循环分块的缓存命中条件，定量核算二维可分离滤波在片上分块融合前后的运算量与片外流量，并推导乒乓双缓冲流水的总周期公式；能够对比 `NCHW`、`NHWC` 与 `NC1HWC0` 在空间滑窗与跨通道向量化上的访存优劣；能够使用层次化形状步长布局代数计算嵌套分块及零步长复制视图的物理偏移，并阐明参数化异或 Swizzle 变换在不浪费共享内存空间且保持向量对齐的前提下消除存储体冲突的原理（正文末尾附有简明参考解答，供学完对照自检）。

## 核函数层职责、屋顶线模型与两类算子瓶颈

在智能计算软硬件栈中，核函数层处于上层张量计算图与底层芯片微架构的交汇点。向上，它通过设备内存指针、形状步长元数据与异步流句柄，承接框架分派器（见 7.2.1）或编译器运行时下发的算子调用；向下，它协调带宽与容量相差一至两个数量级的多级存储——从容量达数十吉字节（GiB）但延迟达数百时钟周期的片外高带宽显存（high bandwidth memory，简称 HBM），经容量仅为数十至数百千字节（KiB）的片上静态随机存取存储器（static random-access memory，简称 SRAM，体现为 GPU 可配置共享内存或专用加速器局部统一缓冲区），直至紧贴执行单元的寄存器文件（register file）——并将数据喂入标量核心、单指令多数据（single instruction, multiple data，简称 SIMD）向量单元以及高吞吐矩阵计算单元。

动手优化核函数之前，首先需要一把客观标尺来判定限制当前性能的根源究竟是算力上限还是显存带宽。Samuel Williams 等人提出的屋顶线模型（Roofline model）为此提供了简洁的几何框架[^roofline-paper]。设某算子必须完成的有效浮点运算总次数为 $W$（单位为 FLOP，一次乘加计 2 FLOP），执行中与片外显存实际交换的读写总字节数为 $Q$（单位为 Byte），定义两者之比为算术强度（arithmetic intensity，亦称计算访存比）

$$I = \frac{W}{Q} \quad (\text{单位为 FLOP/Byte})$$

算术强度刻画了每搬运 `1` 字节片外显存数据在芯片上支撑的浮点运算次数。设硬件在目标精度下的峰值浮点算力为 $\Pi_{\text{peak}}$（FLOP/s），片外显存峰值带宽为 $B_{\text{peak}}$（Byte/s）。即便搬运与计算在流水线上完全重叠，执行耗时 $T$ 也不可能短于计算下界与传输下界中的较大值

$$T_{\min} = \max\!\left(\frac{W}{\Pi_{\text{peak}}},\; \frac{Q}{B_{\text{peak}}}\right)$$

由此导出有效算力吞吐 $P = W / T$ 关于算术强度 $I$ 的屋顶线上界方程

$$P_{\max}(I) = \frac{W}{T_{\min}} = \min\!\left(\Pi_{\text{peak}},\; I \times B_{\text{peak}}\right)$$

在双对数坐标系中，该上界由左侧斜率为 `1` 的带宽斜坡 $I \times B_{\text{peak}}$ 与右侧水平的算力平顶 $\Pi_{\text{peak}}$ 拼接而成（下图左侧），两线交点称为机器平衡拐点（ridge point），横坐标为 $I_{\text{ridge}} = \Pi_{\text{peak}} / B_{\text{peak}}$。

[^roofline-paper]: Samuel Williams、Andrew Waterman 与 David Patterson 于 2009 年在《Communications of the ACM》发表《Roofline, An Insightful Visual Performance Model for Multicore Architectures》，将处理器算力峰值、片外带宽与算术强度统一在同一双对数几何图景中；工程剖析中还可进一步绘制一级缓存、二级缓存与片外显存的多层屋顶线。

由于芯片矩阵算力的增长远快于封装引脚带宽，现代加速器的平衡拐点极高。以一款典型数据中心加速卡的半精度（`fp16`，每元素 `2` 字节）规格为例，矩阵峰值算力约为 $\Pi_{\text{peak}} = 312\text{ TFLOP/s}$，片外显存峰值带宽约为 $B_{\text{peak}} = 2.0\text{ TB/s}$，平衡拐点高达 $I_{\text{ridge}} = 156\text{ FLOP/Byte}$，意味着每读写一个 2 字节半精度数平均须在片上完成 `312` 次浮点运算才能触及峰值算力。

![屋顶线模型下的两类算子瓶颈与主攻优化方向（左）及算子开发的三条工程路线选型阶梯（右）。平衡拐点左侧算子受制于片外带宽斜坡，优化核心在于跑满带宽与跨算子融合推高算术强度；拐点右侧算子受制于算力平顶，优化核心在于片上分块复用、张量化指令映射与双缓冲延迟隐藏。](fig/roofline_routes.svg){width=94%}

以 $I_{\text{ridge}}$ 为界，算子负载分为优化方向截然不同的两类，且同一数学算子在不同输入形状下还会跨区转换。下面结合纯 Python 标准库编写的教学示意核算器 `roofline_classify`（完整代码与自动化测试见配套仓库本小节目录下的 `code/layout_opt.py` 与 `code/test.py`）对比三类典型负载。

```python
def roofline_classify(flops, bytes_moved, peak_flops_per_sec, peak_bw_bytes_per_sec):
    """按屋顶线模型核算算术强度、硬件平衡拐点、瓶颈类别与理论最短耗时。"""
    ai = flops / bytes_moved
    ridge_ai = peak_flops_per_sec / peak_bw_bytes_per_sec
    attainable_flops = min(peak_flops_per_sec, ai * peak_bw_bytes_per_sec)
    min_time_sec = max(flops / peak_flops_per_sec, bytes_moved / peak_bw_bytes_per_sec)
    bound = "memory-bound" if ai < ridge_ai else "compute-bound"
    return {
        "arithmetic_intensity": ai,
        "ridge_point": ridge_ai,
        "bottleneck": bound,
        "attainable_flops_per_sec": attainable_flops,
        "min_time_sec": min_time_sec,
    }
```

第一类是 $I < I_{\text{ridge}}$ 的访存受限型（memory-bound）算子。例如半精度逐元素向量加法每元素读两份写一份共搬运 `6` 字节、仅做 `1` 次加法，$I \approx 0.167\text{ FLOP/Byte}$，理论最高吞吐仅约 $0.33\text{ TFLOP/s}$；激活、Softmax 与层归一化等算子的算术强度通常也仅有 $0.1$ 至 $5\text{ FLOP/Byte}$（见 7.4.4）。值得注意的是大模型自回归解码阶段批量为 `1` 的矩阵向量乘（$M = 1, N = K = 4096$），计算 $2 \times 4096^2\text{ FLOP}$ 却须完整读入 $4096^2 \times 2$ 字节的半精度权重矩阵，权重无跨样本复用，算术强度跌至 $I \approx 1.0\text{ FLOP/Byte} \ll 156$，同样深陷访存受限区。对此类算子，削减算术指令无济于事，主攻方向唯有两条，其一是通过合并访存与 128 位向量化读写逼近带宽斜坡 $I \times B_{\text{peak}}$，其二是通过跨算子片上融合削减片外读写字节数 $Q$ 以向右上推高有效算术强度 $I$。

第二类是理想算术强度满足 $I > I_{\text{ridge}}$ 的计算受限型（compute-bound）算子。典型代表是大批量通用矩阵乘法（general matrix multiplication，简称 GEMM），当 $M = N = K = 4096$ 时，运算量 $W = 2 \times 4096^3 \approx 1.374 \times 10^{11}\text{ FLOP}$，三张半精度矩阵各读写一次的最少字节数 $Q = 3 \times 4096^2 \times 2 \approx 1.007 \times 10^8\text{ Byte}$，理想算术强度高达 $I = 4096 / 3 \approx 1365.3\text{ FLOP/Byte}$。大通道常规二维卷积与长序列分块注意力（7.4.6）亦属此类。但理想 $I$ 高仅代表具备冲刺 $\Pi_{\text{peak}}$ 的资格；若核函数未做片上分块导致输入被重复从片外读取数十次，实际有效算术强度仍会左滑退回带宽斜坡。因此，计算受限型算子的主攻方向在于先借多级分块将有效 $I$ 锚定在拐点右侧，再以张量化调动硬件矩阵单元、配合双缓冲流水隐藏延迟以向上逼近 $\Pi_{\text{peak}}$。

## 算子开发的三条工程路线与选型准则

明确瓶颈方向后，系统开发需要在硬件吞吐、研发成本与跨芯片演进之间权衡实现路径。现代智能计算栈形成了分层互补的三条工程路线（对应上图右侧）。

第一条路线是调用成熟的厂商闭源算子库或顶级开源模板库，包括英伟达 cuBLAS、cuDNN 与开源 C++ 模板库 CUTLASS，AMD rocBLAS，英特尔 oneDNN，以及华为昇腾 CANN 算子库（详见 7.4.8）。库内核心算子经芯片专家针对每代微架构精细调优，在标准大矩阵乘与常规卷积上可达屋顶线上限的 85% 至 95% 以上，凡能映射为单个标准大算子的负载均应将其作为首选基线。其局限在于算子边界固定，面对新模型中多个细粒度逐点变换与局部归约串联的子图时，逐个调库会引发频繁的片外显存往返与核函数启动开销。

第二条路线是依赖 7.3 介绍的 AI 编译器（如 PyTorch 2 后端 TorchInductor、TVM、OpenXLA）自动生成融合核函数。编译器擅长把成串逐点算术、激活与规整单轴归约自动合并进单个核函数，以极低人力成本消除琐碎访存受限子图的中间显存落地。但面对需要跨循环层级做非平凡代数重排的复合算子（如 7.4.6 在线重缩放注意力 FlashAttention），或含运行期动态路由与不规则稀疏索引的算子（如 7.4.7 混合专家派发核函数），通用编译器的自动搜索仍难企及手工设计的最优结构。

第三条路线是手写定制核函数，分为以 Triton、TileLang 为代表的块级核函数语言（7.4.5）和以 CUDA C++、Ascend C 为代表的底层线程或队列接口。工程选型应严格遵循“先剖析、再比对屋顶、按需下沉”的准则，首先对端到端模型做硬件性能剖析（profiling）锁定真实耗时热点；接着用屋顶线核算热点余量，若调库或编译融合已达对应屋顶八成以上则无需手写；仅当热点距离屋顶线理论下界差距显著且编译器无法自动生成时才投入手写，并优先用块级语言快速实现融合原型，只对调用最频繁的核心底座算子下沉至底层接口。

## 数据局部性、重用距离与循环变换边界

前文核算矩阵乘理想算术强度时假定每个输入元素仅从片外读取一次。然而单核片上寄存器与共享内存仅有数十至数百千字节，远小于动辄数十兆字节的张量；一旦访存次序与缓存容量失配，同一元素会被反复从片外重读。刻画这一机理的核心工具是数据局部性（data locality）与重用距离（reuse distance）。

访存局部性包含两个维度，时间局部性（temporal locality）指同一地址的数据在短时间内被多次复用，它是推高算术强度的源泉；空间局部性（spatial locality）指相邻物理地址的数据在紧邻时刻或由相邻线程一并读写，它决定了单次搬入的缓存行（cache line，常见宽 `64` 或 `128` 字节）与显存突发事务能否被充分利用以贴紧 $B_{\text{peak}}$。重用距离则在时间轴访存序列上将缓存命中条件定量化，对同一数据块（或缓存行）的前后两次访问之间，穿插访问过的互异（distinct）数据块总数称为该次复用的重用距离。设某级片上存储最多容纳 $M_{\text{cap}}$ 个数据块，在全相联近似下，当重用距离严格小于 $M_{\text{cap}}$ 时数据仍驻留片上而命中高速缓存；一旦重用距离大于或等于 $M_{\text{cap}}$，该块在复用前已被新数据驱逐，触发容量失效（capacity miss）并退化为慢速片外显存访问。

例如行主序 $N \times N$ 矩阵乘法的朴素 `i -> j -> k` 循环中，内层沿 `k` 跨步读取 `B[k, j]`（步长为 $N$），不仅空间局部性极差，且外层下次复用同一 `B[k, j]` 前穿插遍历了整张矩阵 $N^2$ 个互异元素（$N = 4096$ 时重用距离达 $1.67 \times 10^7$ 个元素），远超片上缓存容量。核函数与编译器后端（衔接 7.3.4）主要通过四类循环变换改善局部性与指令效率，各自均有明确的物理边界。

第一是循环重排（loop reordering / interchange），如将矩阵乘重排为 `i -> k -> j`，使最内层沿步长为 `1` 的列维连续读写 `B[k, j]` 与 `C[i, j]` 以拉满空间局部性，并令 `A[i, k]` 在内层常驻寄存器（重用距离为 `0`）；但单靠重排无法缩减跨外层迭代的大张量工作集体积。第二是循环拆分与分块（loop splitting & tiling），将长循环拆为外层块间步进与内层块内遍历，把内层活跃工作集从 $O(N^2)$ 压缩至 $O(T^2) < M_{\text{cap}}$，使块内复用的重用距离全部落入片上容量以内，将片外读取削减约 $T$ 倍；其边界在于块过小会削弱复用倍数与向量宽度，块过大则超出共享内存上限或触发寄存器溢出（register spilling）。第三是循环展开（loop unrolling），在最内层复制多份循环体以摊薄分支计数开销，并暴露单线程指令级并行（instruction-level parallelism，简称 ILP）掩盖算术延迟；但过度展开会激增活跃寄存器需求并撑破指令缓存。第四是底层硬件内联函数与汇编（intrinsics & inline assembly），用于显式调用特殊向量加载、跨通道洗牌或异步屏障指令；它只能消除最内层指令生成损耗，必须在宏观分块与数据局部性已调顺的前提下才有价值。

## 二维可分离滤波的分块局部性定量剖析

为了在一个算例中同时定量检验“代数拆解削减运算量”与“片上分块缩短重用距离削减片外流量”，此处选取视觉处理中经典的二维可分离滤波（separable 2D filter）作为示例；之所以选择该算子，是因为其二维邻域依赖直观，且恰好完整展现了未融合拆分引发的片外带宽陷阱与分块片上融合的化解效果。

设有效输出图像尺寸为 $H \times W$（单精度浮点每元素 $b = 4$ 字节），含周围边界扩展的输入尺寸为 $(H + K - 1) \times (W + K - 1)$。当秩为 `1` 的 $K \times K$ 滤波核矩阵 $F$（如高斯平滑核或 Sobel 算子）可分解为列向量 $v \in \mathbb{R}^K$ 与行向量 $h^T \in \mathbb{R}^K$ 的外积 $F_{p, q} = v_p h_q$ 时，双求和

$$Y[r, c] = \sum_{p=0}^{K-1} \sum_{q=0}^{K-1} X[r + p, c + q] (v_p h_q) = \sum_{p=0}^{K-1} v_p \left(\sum_{q=0}^{K-1} X[r + p, c + q] h_q\right)$$

可等价拆为横向 $1 \times K$ 行滤波与纵向 $K \times 1$ 列滤波两步。在 $H = W = 1024, K = 5$ 下对比三种实现方案。直接二维卷积每输出像素做 $K^2 = 25$ 次乘加，总运算量高达 $2 H W K^2 = 52,428,800\text{ FLOP}$。若改写为框架层常见的未融合两遍核函数（下图上半部左侧），第一遍算出 $(H + K - 1) \times W = 1028 \times 1024$ 的横向中间图 `tmp` 写回片外显存，第二遍再从片外显存读回 `tmp` 做纵向滤波，总运算量虽骤降近六成至 $2 K [(H + K - 1) W + H W] = 21,012,480\text{ FLOP}$，但重达 $4.21\text{ MB}$ 的 `tmp` 远超单核片上缓存容量，多出一整写加一整读共约 $8.42\text{ MB}$ 的片外往返，使总片外流量翻倍至 $16,842,816$ 字节，沦为严重的带宽瓶颈。

![二维可分离滤波两遍未融合对比片上分块融合的数据流差异（上）及单缓冲串行等待对比乒乓双缓冲隐藏访存延迟的时间轴重叠图（下）。片上分块将横向滤波中间结果锁在共享内存内消除片外往返，乒乓双缓冲则让搬运引擎与计算单元在时间轴上交替并行。](fig/tiling_double_buffer.svg){width=94%}

采用分块片上融合方案（上图上半部右侧）后，我们将输出切分为 $T_H \times T_W = 32 \times 32$ 的二维分块。单个线程块先从片外加载含光环（halo）边界的 $(T_H + K - 1) \times (T_W + K - 1) = 36 \times 36$ 输入子块到片上共享内存，在片上完成横向滤波并将 $36 \times 32$ 中间结果直接存入片上暂存区，随即在片上读取暂存区完成纵向滤波，最后仅把 $32 \times 32$ 输出块写回片外显存。配套代码中的 `separable_filter_metrics` 定量核算了三种方案的指标，如下所示。

```python
def separable_filter_metrics(H, W, K, tile_h=32, tile_w=32, elem_bytes=4):
    """定量对比二维直接卷积、两遍未融合可分离滤波与分块片上融合的运算量及片外访存字节数。"""
    in_h, in_w = H + K - 1, W + K - 1
    direct_flops = 2 * H * W * K * K
    direct_min_bytes = (in_h * in_w + H * W) * elem_bytes

    # 两遍未融合方案须把 (H + K - 1) x W 的横向滤波中间特征图完整写回片外显存再重新读出
    unfused_flops = 2 * K * (in_h * W + H * W)
    unfused_dram_bytes = (in_h * in_w + 2 * in_h * W + H * W) * elem_bytes

    # 分块片上融合方案按 tile_h x tile_w 切分输出，横向中间结果驻留片上共享内存
    fused_dram_read = 0
    fused_flops = 0
    for r0 in range(0, H, tile_h):
        th = min(tile_h, H - r0)
        for c0 in range(0, W, tile_w):
            tw = min(tile_w, W - c0)
            fused_dram_read += (th + K - 1) * (tw + K - 1)
            fused_flops += 2 * K * ((th + K - 1) * tw + th * tw)
    fused_dram_bytes = (fused_dram_read + H * W) * elem_bytes
    tile_sram_bytes = ((tile_h + K - 1) * (tile_w + K - 1) + (tile_h + K - 1) * tile_w) * elem_bytes

    return {
        "direct_2d": {"flops": direct_flops, "ideal_dram_bytes": direct_min_bytes},
        "unfused_two_pass": {"flops": unfused_flops, "dram_bytes": unfused_dram_bytes},
        "tiled_fused": {
            "flops": fused_flops,
            "dram_bytes": fused_dram_bytes,
            "tile_sram_bytes": tile_sram_bytes,
        },
    }
```

核算表明，单块含光环输入与横向暂存合计仅占 $9,792$ 字节（约 `9.56 KiB`），轻松装入单核 `48 KiB` 共享内存；尽管分块边界存在轻微光环重读（总运算量 $22,282,240\text{ FLOP}$，仍比直接二维卷积省去 57.5%），片外总流量却从两遍未融合的 $16,842,816$ 字节降至 $9,502,720$ 字节，削减了 43.6% 的片外带宽消耗（`code/layout_opt.py` 中的 `tiled_separable_conv2d` 同时在非整除尺寸 $37 \times 43$ 上验证了与直接卷积误差小于 $10^{-12}$ 的精确等价性）。

## 张量化映射、乒乓双缓冲与软件预取

把活跃分块锁入片上存储之后，冲刺算力屋顶 $\Pi_{\text{peak}}$ 还须打通硬件矩阵指令调用与片外搬运延迟隐藏两道关卡。

第一项共性机制是张量化（tensorization）。在现代 GPU（第 5 章）与专用 AI 加速器（7.1）上，超过九成的半精度与低比特算力集中在以固定二维小矩阵乘累加为原子指令的硬件张量单元上（如 GPU 的 Tensor Core 与昇腾达芬奇架构单拍完成 $16 \times 16 \times 16$ 乘加的 Cube 单元）。张量化通过内层循环拆分与片上数据重排，把最内层定长三重小循环整体映射替换为单条硬件矩阵乘累加原语；由于硬件矩阵指令对操作数的寄存器或缓冲区几何排布有严格规定，它直接推动了后文分形布局与布局代数的发展。

第二项共性机制是乒乓双缓冲（double buffering）与软件预取。在仅设单个片上缓冲区 `buf0` 的串行模式下（前图下半部顶行），每块都须先等直接内存访问（direct memory access，简称 DMA）引擎或异步拷贝指令耗时 $t_{\text{load}}$ 搬完数据，计算单元才能耗时 $t_{\text{comp}}$ 执行运算，搬运与计算交替空转，$N$ 个分块总耗时为 $T_{\text{single}} = N (t_{\text{load}} + t_{\text{comp}})$。乒乓双缓冲以片上缓冲空间翻倍为代价开辟物理隔离的 `buf0` 与 `buf1`（前图下半部底侧），首拍预加载块 `0` 至 `buf0`；随后在第 $1 \le k \le N - 1$ 拍，计算单元消费 `buf[(k - 1) % 2]` 中已就绪的块 $k - 1$，同时异步搬运引擎并行将块 $k$ 预取写入 `buf[k % 2]`；末拍消费块 $N - 1$。总完成周期由此压缩为

$$T_{\text{double}} = t_{\text{load}} + (N - 1) \max(t_{\text{load}}, t_{\text{comp}}) + t_{\text{comp}}$$

配套代码中的 `pipeline_cycles` 通过追踪搬运引擎、计算单元与各缓冲槽位的释放时刻，还原了单双缓冲的周期演化，如下所示。

```python
def pipeline_cycles(num_tiles, load_cycles, compute_cycles, double_buffer=True):
    """模拟独立搬运引擎与计算单元在单缓冲串行或乒乓双缓冲流水下的总完成周期数。"""
    num_bufs = 2 if double_buffer else 1
    buf_free_at = [0] * num_bufs
    dma_free_at, comp_free_at = 0, 0
    for tile_idx in range(num_tiles):
        slot = tile_idx % num_bufs
        load_end = max(dma_free_at, buf_free_at[slot]) + load_cycles
        dma_free_at = load_end
        comp_end = max(comp_free_at, load_end) + compute_cycles
        comp_free_at = buf_free_at[slot] = comp_end
    return comp_free_at
```

当 $N = 8, t_{\text{load}} = 100, t_{\text{comp}} = 120$ 时，双缓冲将总周期从 `1760` 缩短至 `1060`（加速 $1.66$ 倍），中间 7 次搬运延迟被计算完全覆盖。若单次显存读取延迟远大于单步计算耗时，工程上还会扩展为 3 至 5 级环形多缓冲软件预取（对应 7.4.5 的 `num_stages`），并在“共享内存到寄存器片段”层级同步实施寄存器双缓冲，实现多层级无气泡流水。

## 特征图物理排布与硬件分形分块格式

向量化合并读写与硬件张量化都取决于逻辑相邻元素在一维线性物理内存中是否真正连续紧挨。把多维张量展平为一维地址序列的规则称为数据布局（data layout）。对二维矩阵 $A \in \mathbb{R}^{M \times N}$，C 与 PyTorch 默认的行主序（row-major）令列号 $c$ 连续变化（偏移 $r N + c$），Fortran 与传统 BLAS 库沿用的列主序（column-major）则令行号 $r$ 连续变化（偏移 $r + c M$）[^blas-transpose-trick]。

[^blas-transpose-trick]: 由于行主序矩阵 $A \in \mathbb{R}^{M \times K}$ 的一维字节序列与列主序下的 $A^T \in \mathbb{R}^{K \times M}$ 完全一致，框架在行主序内存上调用列主序 BLAS 计算 $C = A B$ 时无需复制转置数据，直接利用 $C^T = B^T A^T$ 对调传入 `B` 与 `A` 指针即可原地得到行主序的 $C$。

上升到包含批量 $N$、通道 $C$、高度 $H$ 与宽度 $W$ 的四维特征图时，空间邻域滑窗与跨通道点积向量化的诉求冲突催生了三种核心排布格式。下图以 $N = 1, C = 4, H = 2, W = 2$ 且内块宽 $C_0 = 2$ 为例，画出了三种格式在一维物理地址 `0..15` 上的精确落位。

![四维特征图（以 $N=1, C=4, H=2, W=2$ 为例）在 NCHW、NHWC 与分形分块 NC1HWC0（取 $C_0=2$）三种格式下的一维物理内存落位对照。NCHW 按通道整幅平面连续存放，NHWC 将同一像素的全部通道紧挨存放，NC1HWC0 则在内层固定打包 $C_0$ 个连续通道、外层紧接空间邻域像素。](fig/tensor_layouts.svg){width=94%}

第一种是通道优先平面格式 `NCHW`（PyTorch 默认格式），按 $N \to C \to H \to W$ 展平，偏移为 $n(CHW) + c(HW) + hW + w$。同一通道的二维平面连续存放，利于池化与单通道深度卷积等空间滑窗运算；但在常规卷积与 $1 \times 1$ 线性投影中，汇总同一像素 $(h, w)$ 的各通道需跨步 $H \times W$ 读取（图中像素 $(0,0)$ 的四通道散落在 `0, 4, 8, 12`），无法沿通道做宽向量加载。

第二种是通道末位交错格式 `NHWC`（TensorFlow 与多数 GPU 张量核心卷积核首选格式），按 $N \to H \to W \to C$ 展平，偏移为 $n(HWC) + h(WC) + wC + c$。同一像素的全部 $C$ 个通道紧挨在连续地址上（图中像素 $(0,0)$ 占据 `0..3`），当 $C$ 为 `8` 或 `16` 的倍数时可直接用单条宽向量指令加载并喂入张量核心；短板在于首层小通道（如 $C = 3$）破坏 16 字节对齐边界，而超深层大通道（如 $C = 2048$）又令同行相邻像素相隔过远。

第三种是兼顾两端的通道分块与硬件分形格式，在 CPU 向量库（如 oneDNN）中记作 `NCHWc`，在昇腾达芬奇架构（7.1.4 与 7.4.8）中标准化为五维格式 `NC1HWC0`。它将通道维 $C$ 拆为外层组数 $C_1 = \lceil C / C_0 \rceil$ 与内层定长微块 $C_0$（匹配硬件向量宽度或矩阵单元边长，如 `fp16` Cube 单元固定取 $C_0 = 16$），按 $N \to C_1 \to H \to W \to C_0$ 展平，偏移为 $n(C_1 H W C_0) + c_1(H W C_0) + h(W C_0) + w C_0 + c_0$。如上图底行所示，最内层固定紧挨 $C_0$ 个通道以严格保证向量对齐与 DMA 突发粒度，往外紧接着就是仅相隔常数 $C_0$ 的相邻空间像素；在二维权重与矩阵乘上还可将空间或双通道维一并按 $16 \times 16$ 二维方块打包（如 `FRACTAL_NZ`），使搬入片上的数据块免转置直通矩阵单元。为摊薄与外部 `NCHW` / `NHWC` 接口交互时的格式转换开销，图编译器通常将转换算子推至整网首尾，使骨干层全程保持原生分形排布。

## 形状—步长布局代数与层次化分块复合

若为每种分块或分形格式手工编写定制下标算式，不仅极易出错，编译器也难以统一判定向量化连续性。承接 7.2.1 的扁平步长视图，现代算子模板库（以 CUTLASS 3.x 核心组件 CuTe 建立的布局代数为代表[^cute-doc]）将形状与步长推广为支持任意层次嵌套的代数结构。

[^cute-doc]: CuTe（CUDA Templates for Linear Algebra Subroutines）随英伟达 CUTLASS 3.0 推出，将张量分块、线程束数据分配与片上排布统一为层次化元组对 $L = (S, D)$ 上的编译期代数；CuTe C++ 默认采用左起第一维最快变化的列主序解包一维整数序号，而同构多维坐标的内积偏移公式在行主序与列主序下完全一致。

形式化地，布局 $L = (S, D)$ 由嵌套结构完全同构的形状元组 $S$（正整数叶子）与步长元组 $D$（非负整数叶子）组成。扁平情形下，它将多维坐标 $(i_0, \dots, i_{k-1})$（$0 \le i_m < s_m$）线性映射为一维偏移 $L(i) = \sum_{m=0}^{k-1} i_m d_m$。在此记号下，$M \times N$ 行主序为 $((M, N), (N, 1))$，列主序为 $((M, N), (1, M))$，零拷贝转置等步长视图重排（strided view permutation）只需同步对调形状与步长的对应轴即可。

当允许元组元素本身嵌套子元组时，多级分块便可直接写成单一布局对象。以下图左侧的 $4 \times 8$ 行主序矩阵（物理偏移 $8 R + C$）按 $2 \times 4$ 子块切分为 $2 \times 2$ 分块网格为例，将 $R = 2 r_t + r_i$ 与 $C = 4 c_t + c_i$ 代入得物理偏移 $16 r_t + 8 r_i + 4 c_t + 1 c_i$。未交换轴序时对应 $L_{\text{split}} = (((2, 2), (2, 4)), ((16, 8), (4, 1)))$；将块间坐标 $(r_t, c_t)$ 归入外层、块内坐标 $(r_i, c_i)$ 归入内层并同步重排步长，即得层次分块视图

$$L_{\text{tiled}} = \big(((2, 2), (2, 4)),\; ((16, 4), (8, 1))\big)$$

对同构层次坐标递归求叶子内积即可直接算出物理地址，例如右下紫块 $((1, 1), (0, 2))$ 映射为 $1 \times 16 + 1 \times 4 + 0 \times 8 + 2 \times 1 = 22$；前文的 `NC1HWC0` 也只是将通道轴嵌套拆为 $(C_1, C_0)$ 的标准布局实例。

![层次化形状步长布局代数将 $4 \times 8$ 矩阵分解重组为 $2 \times 4$ 子块视图的映射过程（左）及共享内存按位异或交错（Swizzle）在不增加任何填充字节的前提下消除多路存储体冲突的对角散落原理（右）。](fig/layout_algebra_swizzle.svg){width=94%}

基于嵌套元组，编译器可执行连续维合并化简（coalescing）与函数复合（composition）两项核心推导。沿行主序从慢到快展开非平凡叶子，凡相邻左右叶子满足 $d_{\text{left}} = s_{\text{right}} \cdot d_{\text{right}}$ 即表明物理紧邻连续，可无损合并为 $(s_{\text{left}} s_{\text{right}}) : d_{\text{right}}$；如 $L_{\text{split}}$ 可一路化简回 $(32,) : (1,)$，而 $L_{\text{tiled}}$ 在块内行步长 `8` 与列块宽 `4` 处不可合并，编译器据此自动判定该子块最多按宽度 `4` 发射向量加载指令。通过布局函数复合 $R = A \circ B$，多层“全局张量—线程块—线程寄存器”的寻址还可在编译期拍平为单一元组对。此外，工程中结合命名轴（named axes，如绑定 `Channel`、`WarpLane`、`Device` 语义标签防错位）与零步长（`stride = 0`），同一代数还能无缝覆盖并行设备网格上的分布式布局，在 `Device` 轴赋正步长即表达跨卡分片（sharding），赋步长 `0`（如 `((M, K, 4), (K, 1, 0))`）即表达所有设备共享同一逻辑偏移的广播复制（replication）。配套代码中的 `Layout` 与 `make_feature_layouts` 演示了这一统一代数构造，如下所示。

```python
class Layout:
    """支持层次化嵌套元组的形状与步长布局代数模型 L = (S, D)。"""

    def __init__(self, shape, stride):
        self.shape = shape
        self.stride = stride

    def size(self):
        return _prod(self.shape)

    def __call__(self, coord):
        """将与形状同构的多维或层次化逻辑坐标映射为一维物理偏移量。"""
        return _crd2offset(coord, self.shape, self.stride)

    def coalesce_row_major(self):
        """沿右起最快变化维合并物理内存中紧邻连续的相邻子维度。"""
        leaves = [(s, d) for s, d in _flatten_leaves(self.shape, self.stride) if s > 1]
        if not leaves:
            return Layout((1,), (0,))
        merged = [leaves[-1]]
        for s_left, d_left in reversed(leaves[:-1]):
            s_right, d_right = merged[-1]
            if d_left == s_right * d_right:
                merged[-1] = (s_left * s_right, d_right)
            else:
                merged.append((s_left, d_left))
        merged.reverse()
        return Layout(tuple(s for s, _ in merged), tuple(d for _, d in merged))


def make_feature_layouts(N, C, H, W, c0=16):
    """构造四维特征图的 NCHW、NHWC 以及通道分形分块 NC1HWC0 布局对象。"""
    if C % c0 != 0:
        raise ValueError("C must be divisible by c0 for unpadded NC1HWC0 layout")
    c1 = C // c0
    nchw = Layout((N, C, H, W), (C * H * W, H * W, W, 1))
    nhwc = Layout((N, H, W, C), (H * W * C, W * C, C, 1))
    # NC1HWC0 将通道轴 C 拆为 (C1, C0)，最内层连续存放 C0 个通道，外层保留 H x W 空间连续跨步
    nc1hwc0 = Layout((N, c1, H, W, c0), (C * H * W, H * W * c0, W * c0, c0, 1))
    return nchw, nhwc, nc1hwc0
```

## 消除共享内存存储体冲突的异或交错与视图重排

纯线性步长布局进入加速器片上共享内存（shared memory）后会遭遇多路存储体冲突（bank conflict，硬件原理见第 5 章）。典型 GPU 共享内存被切分为 `32` 个按 `4` 字节字轮流编址的独立存储体，字地址 $a$ 落入第 $a \bmod 32$ 号存储体；同一拍若有 $K$ 条线程访问同一存储体内的不同字地址，硬件被迫拆成 $K$ 拍串行处理。对共享内存中行步长为 `32` 的 $32 \times 32$ 单精度分块（前图右侧以 $4 \times 4$ 网格和 `4` 个存储体浓缩示意），按行写入时地址 $32 r + c$ 模 `32` 等于 $c$，均匀命中全部存储体；但按列读取第 `0` 列时，`32` 条线程的地址 $32 r + 0$ 模 `32` 恒为 `0`，同撞 `B0` 触发 `32` 路冲突。传统在每行末尾多塞 `1` 个废弃字的行填充法（padding，步长改为 `33`）不仅浪费紧缺的片上空间，更使所有奇数行失去 16 字节（`4` 字）起始对齐，直接导致现代 128 位向量化读写指令（如 `ld.shared.v4`、`ldmatrix`）因地址未对齐而失效。

为了在零额外空间浪费且严格保持宽向量对齐的前提下双向消除冲突，现代布局代数在线性偏移 $a$ 外层复合了由位域参数 $(B, M, S)$（要求 $S \ge B$）定义的按位异或交错算子

$$\text{Swizzle}_{B, M, S}(a) = a \oplus \Big(\big(a \gg S\big) \ \& \ \big((2^B - 1) \ll M\big)\Big)$$

将字地址 $a$ 按二进制位从低到高拆成三段即可看清其机理，最低 $M$ 位（$[0, M)$）对应单条向量指令捆绑连续读写的 $2^M$ 个字（标量单字取 $M = 0$，128 位四字向量取 $M = 2$），掩码低 $M$ 位全为 `0` 保证了每个 $2^M$ 字微块内部严格连续且对齐不破；中间 $B$ 位（$[M, M + B)$）是决定存储体归属的列块位域；跨过移位 $S$ 后的高 $B$ 位（$[M + S, M + S + B)$）是分块行号位域。因为 $S \ge B$ 使高低两段位域互不重叠，高位行号自身不变，再做一次相同异或即精确抵消还原 $\text{Swizzle}_{B, M, S}(\text{Swizzle}_{B, M, S}(a)) = a$，严格构成零填充的对合双射；同时，按列遍历不同行时，原本恒定的列块位域与递增的行号位域做异或后沿对角散落遍历全部 $2^B$ 组存储体（前图右侧绿格依次命中 `B0..B3`），实现行列读写双向零冲突。配套代码实现与检测函数如下所示。

```python
def swizzle_offset(offset, b_bits, m_base, s_shift):
    """按位异或交错变换 Swizzle(B, M, S)，保持最低 M 位连续并置换存储体位域。"""
    bit_mask = ((1 << b_bits) - 1) << m_base
    return offset ^ ((offset >> s_shift) & bit_mask)


def max_bank_conflict_ways(word_offsets, num_banks=32):
    """统计一组并发共享内存字地址落入同一存储体的最大冲突路数。"""
    counts = {}
    for addr in word_offsets:
        bank = addr % num_banks
        counts[bank] = counts.get(bank, 0) + 1
    return max(counts.values())
```

在 `code/test.py` 的实测验证中，$32 \times 32$ 标量块取 $\text{Swizzle}_{5, 0, 5}$ 将列读取从 `32` 路冲突降为 `1` 路，而 `8` 行 $\times$ `32` 字块做 128 位四字向量列加载时取 $\text{Swizzle}_{3, 2, 3}$ 则在保持每组 `4` 字连续对齐的同时将 `8` 路冲突降为 `1` 路。至此，本小节建立的屋顶线标尺、局部性分块与双缓冲流水、以及形状步长异或布局代数已全部就绪；下一小节 7.4.2 将首先把整套工具运用于大模型最核心的计算受限型算子矩阵乘法之中。

## 本节核心问题参考解答

对应开篇学习目标中的四组核心问题，下面给出简明参考解答，供学完本小节后对照自检。

关于算术强度、屋顶线瓶颈判定与路线选型，算术强度 $I = W / Q$ 为有效浮点运算量与片外显存读写字节数之比，机器平衡拐点为 $I_{\text{ridge}} = \Pi_{\text{peak}} / B_{\text{peak}}$。当 $I < I_{\text{ridge}}$ 时（如逐元素运算、归一化及批量为 `1` 的解码矩阵向量乘）为访存受限型，主攻合并向量化访存与跨算子片上融合推高 $I$；当 $I > I_{\text{ridge}}$ 时（如大批量矩阵乘与常规卷积）为计算受限型，主攻多级分块保复用、硬件张量化与双缓冲流水冲刺 $\Pi_{\text{peak}}$。工程上应先做性能剖析与屋顶线余量核算，优先调成熟算子库与 AI 编译器自动融合，仅在热点距屋顶线理论下界差距显著且需代数重排或专属异步指令时，才按“先块级语言原型、核心底座再下沉底层接口”的次序手写核函数。

关于重用距离、可分离滤波片上融合与乒乓双缓冲，重用距离是同一数据块两次访问间穿插的互异数据块数，循环分块将其压缩至片上缓存容量阈值以内以兑现命中。在 $1024 \times 1024, K = 5$ 单精度可分离滤波中，两遍未融合虽将运算量从直接卷积的约 $5.24 \times 10^7\text{ FLOP}$ 降至约 $2.10 \times 10^7\text{ FLOP}$，却因中间图落回片外使片外流量翻倍至约 $16.84\text{ MB}$；采用 $32 \times 32$ 分块片上融合后仅占约 `9.56 KiB` 共享内存即可消除中间图片外往返，将片外流量削减 43.6% 至约 $9.50\text{ MB}$。乒乓双缓冲用两个隔离槽位重叠下一块 DMA 搬运与当前块计算，将 $N$ 块总周期从 $N(t_{\text{load}} + t_{\text{comp}})$ 压缩为 $t_{\text{load}} + (N - 1)\max(t_{\text{load}}, t_{\text{comp}}) + t_{\text{comp}}$。

关于四维特征图排布优劣，`NCHW` 同通道空间平面连续，利于单通道空间滑窗但跨通道步长达 $H \times W$ 阻碍通道向量化；`NHWC` 同像素全通道连续，利于跨通道向量加载与张量核心映射，但极小通道破坏对齐、极大通道拉大空间跨度；分形排布 `NC1HWC0`（`NCHWc`）将通道拆为 $(C_1, C_0)$，最内层固定打包匹配硬件位宽的 $C_0$ 个通道、外层紧接空间邻域，兼顾了定长向量对齐与空间局部性。

关于层次化布局代数与异或 Swizzle 原理，布局 $L = (S, D)$ 对同构嵌套元组求叶子内积 $\sum i_m d_m$ 算出物理偏移，相邻慢快轴满足 $d_{\text{left}} = s_{\text{right}} \cdot d_{\text{right}}$ 时可合并化简判定连续向量宽度，取零步长 $d = 0$ 则统一表达多设备广播复制。参数化异或变换 $\text{Swizzle}_{B, M, S}(a) = a \oplus ((a \gg S) \ \& \ ((2^B - 1) \ll M))$（$S \ge B$）保留最低 $M$ 位维护 $2^M$ 字向量微块连续对齐，用高位 $B$ 个行比特异或置换低位 $B$ 个存储体列块比特；因其满足对合双射性，无需一字节填充即可使按行写与按列读均散落至互异存储体而消除冲突。

## 参考来源

- Samuel Williams、Andrew Waterman 与 David Patterson，Roofline, An Insightful Visual Performance Model for Multicore Architectures，《Communications of the ACM》（2009 年第 52 卷第 4 期），算术强度定义、机器平衡拐点与两类算子瓶颈分析模型
- NVIDIA CUTLASS 官方技术文档，《CuTe Layout Algebra》（CUTLASS 3.x / 4.x Documentation），层次化形状步长元组布局 $L = (S, D)$、连续维合并化简、函数复合与参数化按位异或 $\text{Swizzle}_{B, M, S}$ 地址双射模型
- 陈云霁、李玲、李威、郭崎与杜子东，《智能计算系统》（第 2 版，机械工业出版社，2024 年），深度学习处理器存储层次、分块局部性、乒乓双缓冲流水与达芬奇架构分形特征图数据排布
- 卡内基梅隆大学 10-414/714《Deep Learning Systems》与斯坦福大学 CS149《Parallel Computing》公开课程讲义，循环重用距离、二维可分离滤波片上分块融合、硬件张量化映射以及 `NCHW`、`NHWC` 与 `NCHWc` 布局对比
