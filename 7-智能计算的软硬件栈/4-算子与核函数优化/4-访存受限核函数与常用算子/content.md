# 访存受限核函数与常用算子

在 7.4.2 与 7.4.3 中，我们深入分析了通用矩阵乘法与多维卷积这两类计算密集型算子的多级分块与矩阵指令映射。在这两类算子中，输入数据读入片上高速存储后可参与成百上千次乘加运算，算术强度远高于 5.2.3 与 7.4.1 屋顶线模型的机器平衡拐点。然而，审视现代大语言模型与深度神经网络的真实执行时间线便会发现，计算图中还密集穿插着门控激活、残差相加、层归一化、行级 Softmax、前 $k$ 大采样过滤以及大词表交叉熵损失等海量非矩阵运算。这类算子每次从片外高带宽显存读入一个标量元素，仅执行数次四则运算或初等函数求值，算术强度普遍低于 $1\text{ FLOP/Byte}$。如果任由这些低算术强度算子逐个读写片外显存并频繁经驱动层独立下发，它们累积的显存往返耗时与启动空泡甚至会超过矩阵乘法本身，成为制约端到端吞吐的关键瓶颈。本小节转向屋顶线模型左侧的带宽斜坡区，系统阐述访存受限核函数的并行归约范式、持久化调度流水以及高频常用算子与量化反量化融合技术。

沿用 7.2.1 与 7.4.1 确立的术语约定，本小节下文提及“算子”时指模型计算图中的高层数学运算节点，提及“核函数”（kernel）时专门指发射到图形处理器或专用 AI 加速器上并行执行的底层设备程序；提及“主机”时均指运行框架分派并发起设备驱动调用的 CPU 主机。本小节按照“用满显存带宽—消除发射气泡—高频算子融合—模板与子字节解包”的四段逻辑推进，整体脉络如下图所示。

![本小节的逻辑结构导图。从低算术强度算子受困于片外显存带宽与微秒级启动开销的双重瓶颈出发，依次剖析合并访存与并行归约演进、持久化网格跨步循环与软件流水、高频归一化与大词表流式损失融合，以及逐点自动代码生成与子字节权重量化即时反量化。](fig/roadmap.svg){width=94%}

全节第一部分将首先锚定屋顶线模型左斜坡区的物理约束，阐明合并访存、128 位宽向量化读写与消除中间张量落地片外显存的三项底层准则，并围绕非平凡访存算子共用的并行归约（parallel reduction）核心构件由浅入深展开演进脉络。该部分将逐步剖析消除线程束分支发散的连续下标折半、末端免同步的线程束寄存器洗牌原语（warp shuffle）、跨线程块多级归约，以及结合布伦特定理（Brent's theorem）与算法级联推导线程粗化（thread coarsening）如何将驻留线程步资源乘积从 $\Theta(N \log N)$ 压回最优 $\Theta(N)$。

优化单个核函数的内部带宽利用率之后，第二部分将视角拓展至成百上千个微秒级小核函数连续执行时的系统级开销。该部分将分析 CPU 主机驱动下发延迟高于加速卡计算耗时所引发的设备空泡，讲解固定发射与流式多处理器数量匹配的常驻线程块、依靠网格跨步循环（grid-stride loop）持续消费任务的持久化网格模式（persistent grid），阐明核函数融合与运行时执行图录制（如 CUDA Graph）的配合关系，并总结寄存器预取软件流水与四步带宽剖析调优流程。

掌握通用归约与调度手段后，第三部分将深入大语言模型前向与反向训练中的高频常用算子。该部分将依次拆解 SwiGLU 门控激活片上融合、多遍与单遍在线重缩放 Softmax 核函数、依靠 Welford 在线递推消除大偏移数值相消的层归一化（LayerNorm）、残差连接原位并入均方根归一化的融合核函数、结合分桶过滤与双调排序的前 $k$ 大（TopK）归约、避免十余吉字节对数几率矩阵耗尽显存的大词表分块流式在线交叉熵，以及融合算子反向核函数以片上轻量重算换取显存带宽的设计原则。

面对繁多的逐点算子排列组合与低比特权重量化推理需求，第四部分将探讨自动代码生成与跨精度融合。该部分将说明编译器模板如何将外层向量化访存骨架与内层纯寄存器表达式解耦以避免手写组合爆炸，并结合小批量解码受限于权重读取带宽的特征，剖析四比特权重的紧凑字节位打包与利用半精度浮点指数偏置魔数绕开慢速整转浮单元的无分支寄存器即时反量化融合核函数。

读完本小节，读者应当能够解释合并访存与宽向量化读写逼近峰值带宽的微架构机理，完整推演无发散折半加线程束洗牌归约并运用布伦特定理证明线程粗化的复杂度优势；能够区分微核启动延迟与设备执行瓶颈，编写网格跨步循环持久化核函数并说明其与执行图录制及寄存器预取流水的协同关系；能够阐述在线 Softmax、Welford 单遍并行方差合并、残差原位融合均方根归一化以及大词表分块流式交叉熵在显存流量、数值稳定性与峰值容量上的定量收益，归纳融合反向核函数的重算准则；能够说明逐点表达式模板代码生成原理，并推演四比特权重字节位打包与半精度魔数无分支即时反量化内积过程（正文末尾附有简明参考解答，供学完对照自检）。

## 带宽斜坡区的访存合并、向量化读写与片上驻留

回顾 5.2.3 与 7.4.1 建立的屋顶线模型，一款峰值半精度矩阵算力约为 $312\text{ TFLOP/s}$、片外高带宽显存峰值带宽约为 $2.0\text{ TB/s}$ 的数据中心加速卡，机器平衡拐点高达 $156\text{ FLOP/Byte}$。相比之下，逐元素与归约类算子的算术强度极低。以单精度（每元素 $4$ 字节）向量线性组合 $z_i = \alpha x_i + \beta y_i$ 为例，处理每个元素需读入 $x_i, y_i$ 并写出 $z_i$ 共传输 $12$ 字节，仅执行 $2$ 次乘法与 $1$ 次加法共 $3\text{ FLOP}$，算术强度为 $I = 0.25\text{ FLOP/Byte}$（半精度下也仅为 $0.5\text{ FLOP/Byte}$）；行级归一化与 Softmax 每元素约含 $5$ 至 $10$ 次浮点运算，算术强度同样处在 $1\text{ FLOP/Byte}$ 附近的左斜坡区。

在左斜坡区，执行时间下界由片外读写总字节数 $Q$ 与硬件峰值带宽 $B_{\text{peak}}$ 之比决定，算术逻辑单元大部分周期处于等待数据的空闲状态。因此，高性能访存受限核函数围绕三个支点展开，分别是借助合并访存与宽向量化读写使实测有效带宽贴紧 $B_{\text{peak}}$，以及借助跨算子片上驻留融合把片外读写字节数 $Q$ 压缩至理论下界。

第一个支点是合并访存（memory coalescing，事务合并机理见 5.3.2）。现代图形处理器的显存控制器与二级缓存以 $32$ 字节扇区（sector）与 $128$ 字节缓存行（cache line）为最小突发传输粒度，每次事务至少搬运一整块连续对齐字节。当同一线程束（warp，含 $32$ 条连续线程）在同一拍发出全局访存指令时，若线程 `lane`（取值 $0$ 至 $31$）恰好访问连续对齐的单精度元素 `base + lane`，整束 $32 \times 4 = 128$ 字节请求恰好落入单条 $128$ 字节缓存行，一次显存突发事务即可完成，有效字节利用率达 $100\%$。反之，若线程按大步长跨行访问 `base + lane * stride`（`stride > 32`），请求将散落至 $32$ 条独立缓存行，迫使硬件搬运 $4096$ 字节却仅使用其中 $128$ 字节，有效带宽降至物理峰值的三十二分之一。

第二个支点是 128 位宽向量化读写（vectorized memory access）。即便线程间地址连续，若每条线程每次仅发射单条 $16$ 位或 $32$ 位标量访存指令，要填满数百周期显存延迟下的在途并发管线（依据利特尔法则 Little's Law，跑满带宽所需的在途并发字节数不低于峰值带宽乘以往返延迟），流式多处理器需发射四至八倍数量的访存指令，极易先受阻于加载存储队列与指令发射上限。在确认首地址满足 $16$ 字节对齐的前提下，工程核函数普遍采用 $128$ 位宽向量类型（如 CUDA 中的 `float4` 或 `uint4`）单指令打包读写 $4$ 个单精度元素或 $8$ 个半精度元素，在不增加指令数的情况下将单拍在途字节数扩大四至八倍，通常可将实测带宽利用率从六七成推升至九成以上。

第三个支点是消除中间张量落地片外显存。单次扫描的速率上限终究受制于 $B_{\text{peak}}$，进一步缩减端到端耗时的根本途径是削减总搬运字节数 $Q$。将原本串联的多个细粒度核函数合并为单一核函数，令数据读入寄存器或片上共享内存后连续完成多步变换再一次性写出，即可省去全部中间张量的片外往返，在屋顶线图上将复合算子的有效算术强度推向右上方。

## 并行树形归约演进、线程束洗牌与 Brent 定理线程粗化

在逐点变换之外，求和、求最大值与求平方和等归约运算（reduction）构成了归一化、注意力与损失核函数的共同骨架。对长度为 $N$ 的输入序列与满足结合律的二元算符 $\oplus$，顺序累加需 $N - 1$ 步，无法利用海量并发线程；并行树形归约在每拍将活跃元素两两配对折半，把关键路径深度压缩至 $\lceil \log_2 N \rceil$。在单指令多线程微架构上将对数深度兑现为极限带宽吞吐，需要依次解决分支发散、末端同步开销与线程步资源膨胀三项问题，完整演进如下图所示。

![并行树形归约的三步微架构演进与布伦特定理线程粗化原理。左上展示朴素取模交错折半导致的线程束内分支发散；左下展示连续下标折半让后半线程束整束提前退出，并在跨度降至 32 以内时切换为免同步寄存器洗牌；右侧展示先由每线程寄存器跨步串行累加 $c$ 个元素再并行折半的两级级联，将驻留线程步槽位乘积从 $\Theta(N \log N)$ 压回最优 $\Theta(N)$。](fig/tree_reduction.svg){width=94%}

第一步是消除线程束分支发散（warp divergence）与共享内存存储体冲突。直观的交错取模折半（上图左上）在步长 $s = 1, 2, 4, \dots$ 各轮中令满足 `tid % (2 * s) == 0` 的线程执行 `smem[tid] += smem[tid + s]`。由于硬件调度的最小单位是 $32$ 通道线程束，第 $1$ 轮仅偶线程有效、奇线程屏蔽空转，导致每条线程束内部都混杂着活跃与闲置通道，没有任何一条线程束能够提前释放，执行效率从首拍起即折损过半。改用从大跨度向小跨度收缩的连续折半（sequential addressing，上图左下），令 `stride` 从 `blockDim / 2` 依次减半，每轮仅由前半连续线程 `tid < stride` 累加 `smem[tid + stride]`。当 `stride` 为 $128$ 时，前 $4$ 条线程束满载工作，后 $4$ 条线程束整束跳过而零束内发散；同时连续线程访问连续 $4$ 字节共享内存字，均匀覆盖 $32$ 路存储体而无串行冲突。

第二步是剥离末端单线程束内的共享内存访问与块级同步。当 `stride` 降至 $32$ 以内的最后 $5$ 拍（跨度依次为 $16, 8, 4, 2, 1$），全块仅剩第 $0$ 号线程束仍在工作。若继续读写共享内存并调用全块屏障 `__syncthreads()`，其余已完成归约的线程束仍须参与同步等待。利用硬件提供的线程束寄存器洗牌原语（warp shuffle，如 `__shfl_down_sync`），第 $0$ 号线程束内的活跃线程可直接经片上交叉开关单拍读取同束线程 `lane + offset` 的私有寄存器值，在寄存器内连做 $5$ 次下移累加，省去最后五拍的共享内存读写与块级屏障。

第三步关乎并行算法的工作量—时间最优性。表面上看，折半归约树实际执行的加法次数恰好为 $W = N - 1$；但在线程块内部，所有参与屏障同步的 $P$ 条线程在全部 $T_P = \lceil \log_2 N \rceil$ 拍期间始终占用着流式多处理器的寄存器与线程束槽位。若按 $P = N$ 分配线程，该归约锁定的“线程—时间步槽位乘积”（allocated thread-step product）高达

$$C_{\text{slots}}(P = N) = P \times T_P = N \lceil \log_2 N \rceil = \Theta(N \log N)$$

相比串行算法 $\Theta(N)$ 的资源消耗，朴素树形归约在后半程令大批驻留线程空等屏障，造成了 $\log_2 N$ 倍的驻留资源膨胀。

并行计算中的布伦特定理（Brent's theorem）给出了消除这一膨胀的定量依据[^brent-theorem]。设并行计算图的总基本运算量为 $W$，无限处理器下的关键路径深度为 $T_\infty$，则在 $P$ 个并发处理单元上的分层执行步数 $T_P$ 满足上界

$$T_P \le T_\infty + \frac{W - T_\infty}{P}$$

将 $W = N - 1$ 与 $T_\infty = \lceil \log_2 N \rceil$ 代入可得资源槽位乘积上界 $P \cdot T_P \le P \lceil \log_2 N \rceil + N$。要想在保持对数深度 $\Theta(\log N)$ 的同时令 $P \cdot T_P$ 收敛回渐近最优的 $\Theta(N)$，并发线程数 $P$ 应缩减至 $\Theta(N / \log N)$，对应每条线程预先分担 $c = N / P = \Theta(\log N)$ 个元素。

[^brent-theorem]: Richard P. Brent 于 1974 年在《Journal of the ACM》发表《The Parallel Evaluation of General Arithmetic Expressions》给出有限处理器并行步数上界定理；将高效率串行累加与低深度对数归约树上下拼接以兼得工作量最优与时间最优的构造方法称为算法级联（algorithm cascading）。

这一推论在核函数中体现为算法级联与线程粗化（thread coarsening，上图右侧）。第一阶段仅启动 $P = \lceil N / c \rceil$ 条线程，每条线程按线程块宽度跨步合并读取 $c$ 个全局元素，直接串行累加进私有寄存器 `reg_sum`（耗时 $c - 1$ 步，零共享内存与屏障开销）；第二阶段将这 $P$ 个局部和写入共享内存执行 $\lceil \log_2 P \rceil$ 拍折半与洗牌。此时 $T_P = (c - 1) + \lceil \log_2(N / c) \rceil$，当取 $c = \lceil \log_2 N \rceil$ 时总步数约为 $2 \log_2 N = \Theta(\log N)$，驻留线程步槽位则从 $\Theta(N \log N)$ 降至约 $2N = \Theta(N)$。工程实现结合 128 位向量加载，常令每线程预累加 $4$ 至 $16$ 个 `float4` 向量包（标量粗化因子 $c = 16$ 至 $64$），同时提高单线程指令级并行度与显存延迟隐藏效果。当总长度 $N$ 超出单块覆盖上限时，先由第一级核函数的多个粗化线程块并发写出各自标量局部和，再启动单线程块第二级核函数完成最终汇总。下面给出纯 Python 标准库编写的教学极简示意实现（完整代码与测试见配套仓库本小节目录下的 `code/mem_kernels.py` 与 `code/test.py`）。

```python
def brent_reduction_metrics(n_elements, coarsen_factor):
    """核算线程粗化归约的并发线程数、串行加并行总步数及线程步乘积开销。"""
    num_threads = math.ceil(n_elements / coarsen_factor)
    serial_steps = coarsen_factor - 1
    tree_steps = math.ceil(math.log2(num_threads)) if num_threads > 1 else 0
    total_steps = serial_steps + tree_steps
    thread_step_slots = num_threads * total_steps
    return {
        "num_threads": num_threads,
        "total_steps": total_steps,
        "thread_step_slots": thread_step_slots,
    }


def coarsened_block_reduce(data, block_offset, block_threads, coarsen_c, n_total):
    """模拟单线程块先跨步串行累加、再连续折半共享内存归约与末端线程束洗牌。"""
    smem = [0.0] * block_threads
    for tid in range(block_threads):
        reg_sum = 0.0
        for s in range(coarsen_c):
            idx = block_offset + s * block_threads + tid
            if idx < n_total:
                reg_sum += data[idx]
        smem[tid] = reg_sum
    stride = block_threads // 2
    while stride >= 32:
        for tid in range(stride):
            smem[tid] += smem[tid + stride]
        stride //= 2
    warp_regs = smem[: min(32, block_threads)]
    offset = len(warp_regs) // 2
    while offset >= 1:
        for lane in range(offset):
            warp_regs[lane] += warp_regs[lane + offset]
        offset //= 2
    return warp_regs[0]
```

此处选取 $N = 1024$ 与对数粗化因子 $c = \log_2 N = 10$ 作为示例。之所以选择 $1024$ 这一单线程块典型归约规模，是因为其二进制对数恰好为整数 $10$，便于直接核对不粗化与按对数因子粗化时的线程步槽位变化。不粗化（$c = 1$）时需驻留 $1024$ 条线程运行 $10$ 步，共消耗 $10240$ 个线程步槽位；取 $c = 10$ 后仅启动 $103$ 条线程运行 $16$ 步，槽位乘积降至 $1648$，且内层下标 `block_offset + s * block_threads + tid` 严格保持相邻 `tid` 合并访存。

## 微小核函数启动开销、持久化网格与运行时执行图

即便单个核函数内部已跑满带宽，小规模访存算子连续执行时还会遭遇核函数启动开销（kernel launch overhead）瓶颈。每次从高层框架发起核函数调用，命令须依次穿过 Python 绑定、C++ 算子分派器、用户态运行时与内核态驱动并经 PCIe 写入加速卡命令处理器，主机端下发延迟通常达 $3$ 至 $10\ \mu\text{s}$。然而大模型单步解码中隐藏维为 $4096$ 的半精度归一化或激活核函数仅传输十余千字节，在 $2.0\text{ TB/s}$ 带宽下设备执行耗时不足 $1$ 至 $2\ \mu\text{s}$。当数百个微秒级小核函数背靠背下发时，CPU 主机发令速率落后于加速卡消费速率，设备时间线上便充满断续的等待气泡（下图顶栏），系统退化为受限于主机发令吞吐的发射受限状态。

![微小核函数逐个发射的调度气泡对比持久化网格跨步循环与 CUDA 图提交时间线，以及网格跨步循环内的寄存器预取软件流水。持久化网格结合执行图录制消除了主机驱动发射空泡，循环内寄存器预取则隐藏了单次片外显存访问的数百周期延迟。](fig/persistent_grid.svg){width=94%}

在核函数结构层面，消除网格波次重建开销并解耦问题规模的通用范式是持久化网格（persistent grid）配合网格跨步循环（grid-stride loop，上图中栏）。传统写法将总线程数直接设为元素总数 $N$，当 $N$ 巨大时硬件块调度器须反复装卸载成千上万个线程块波次。持久化网格则查询芯片搭载的流式多处理器总数 $S_{\text{SM}}$ 及单核满载驻留块数 $B_{\text{per\_sm}}$，固定只发射 $G = S_{\text{SM}} \times B_{\text{per\_sm}}$ 个常驻线程块一次性占满全卡计算核；每条线程在核函数内以 `global_tid` 起步，按整网总宽度 `grid_stride = G * block_threads` 循环跨步推进直至消费完全部数据或任务队列，示意实现如下所示。

```python
def persistent_grid_stride_axpby(alpha, x_buf, beta, y_buf, out_buf, num_sms, blocks_per_sm, block_threads):
    """固定发射常驻线程块，各线程按网格总宽度跨步循环消费任意长度向量。"""
    n_elements = len(x_buf)
    grid_stride = num_sms * blocks_per_sm * block_threads
    for global_tid in range(grid_stride):
        idx = global_tid
        while idx < n_elements:
            out_buf[idx] = alpha * x_buf[idx] + beta * y_buf[idx]
            idx += grid_stride
```

网格跨步循环兼具三项收益。第一是固定网格可无缝处理任意非整除或超大规模数组且每步均保持合并访存。第二是消除了多波次线程块创建与回收开销，跨步复用的小权重或查找表可全程常驻寄存器。第三是将该常驻拉取任务的机制推向跨层融合，即演化为 7.4.6 将介绍的持久化巨型核函数。

在运行时层面，消除成串异构核函数发射空泡的互补手段是运行时执行图录制（如 CUDA Graph）。核函数融合致力于合并紧邻算子，但完整网络层仍交替包含矩阵乘库调用、归一化与通信核函数；执行图机制在预热期捕获整串核函数的指针、网格尺寸与固定显存地址，固化为驱动层有向无环命令图，正式执行时仅凭单次主机提交即可由硬件命令处理器在片上背靠背自主触发全部节点，把核间气泡压至亚微秒级。由于静态图要求录制地址与形状固定，在线推理面对动态请求批量时如何采用分桶填充与分段执行图录制，将在 8.2.2 与 8.2.5 中详细展开。

在网格跨步循环内部，访存受限核函数还常借助寄存器预取软件流水（register prefetch software pipelining，上图底栏）隐藏数百周期的显存读取延迟。由于逐点与简单归约无需跨线程共享输入，每条线程仅需在私有寄存器中维护当前值 `reg_curr` 与预取值 `reg_next`，循环首拍先针对下一跨步地址发出非阻塞向量化加载指向 `reg_next`，同时对已到位的 `reg_curr` 执行算术求值并写出，从而在零共享内存开销下将片上算术周期折叠进显存读取窗口。工程调优可遵循四步闭环推进。首先由理论最小读写字节数 $Q_{\min}$ 除以实测耗时算出有效带宽 $B_{\text{eff}}$ 并比对硬件拷贝上限；其次在剖析器中核查每扇区有效字节数以修复非合并访存；接着依据线程束停顿原因引入 128 位向量化或调大粗化预取深度以压减长记分牌显存等待；最后监测单线程活跃寄存器数，避免越过物理寄存器上限触发寄存器溢出导致片外流量倒退。

## 门控激活融合、在线 Softmax 与 Welford 归一化核函数

在大语言模型主干网络中，调用最频繁的访存受限算子集中在门控激活、Softmax 与层归一化三类运算上。

首先是逐元素门控激活融合。此处选取大语言模型前馈层广泛使用的 SwiGLU 门控单元作为示例。之所以选择 SwiGLU，是因为其双分支非线性乘积直观体现了片上融合的带宽收益。设门控投影与上投影张量分别为 $G$ 与 $U$，定义为 $\text{SwiGLU}(g, u) = \frac{g}{1 + \exp(-g)} \cdot u$。未融合执行时，独立 SiLU 核函数读写 $2$ 份张量落地中间结果 $M$，独立乘法核函数再读 $M, U$ 写 $Y$ 共 $3$ 份张量，合计消耗 $5$ 份大张量带宽与两次发射；单核融合 SwiGLU 同步向量化读入 $g, u$ 并在寄存器内一步算出 $y$ 写出，总流量压至 $3$ 份张量，直接削减 $40\%$ 片外带宽消耗。

其次是行级安全 Softmax 核函数 $p_j = \exp(x_j - m) / \sum_{k=0}^{D-1} \exp(x_k - m)$（其中减去行最大值 $m = \max_k x_k$ 以防指数上溢）。朴素实现需三遍扫描，依次求最大值 $m$、求平移指数和 $d$ 以及逐元素相除写出；当行宽 $D$ 超出单核片上存储容量时，将引发三次片外显存重读。Maxim Milakov 与 Natalia Gimelshein 提出的在线 Softmax 利用指数可乘分解性质，在单遍扫描中同步递推局部最大值 $m_j$ 与对应平移指数和 $d_j$[^online-softmax]

$$m_j = \max(m_{j-1}, x_j), \qquad d_j = d_{j-1} \cdot \exp(m_{j-1} - m_j) + \exp(x_j - m_j)$$

因 $m_{j-1} \le m_j$，重缩放因子 $\exp(m_{j-1} - m_j) \in (0, 1]$ 恒不溢出，且任意两段子序列的局部统计对 $(m_A, d_A)$ 与 $(m_B, d_B)$ 可按同一重缩放规则在线程束洗牌树中并行归并，从而将超大行宽 Softmax 统计收集压为单遍扫描，并为后文流式交叉熵及 7.4.6 FlashAttention 奠定了数学基础。

[^online-softmax]: Maxim Milakov 与 Natalia Gimelshein 于 2018 年发表《Online normalizer calculation for softmax》（arXiv 1805.02867），给出在线平移指数和的单遍安全递推与并行树形归并规则。

第三类高频算子是层归一化（LayerNorm）、均方根归一化（RMSNorm）及其残差连接融合，未融合与原位融合的数据流对比如下图所示。

![未融合多核函数串联与残差加法原位融合归一化核函数的片外显存数据流对比。未融合路径分三次启动核函数并令整张激活张量在片外高带宽显存上来回往返七至九次；残差原位融合核函数单趟读入输入与旧残差，在寄存器与线程束洗牌内完成统计归约，再单趟写出更新残差流与归一化结果。](fig/fused_norm.svg){width=94%}

标准层归一化需对每行特征求均值 $\mu$ 与方差 $\sigma^2$。若为凑成单遍扫描而直接使用二阶矩减均值平方公式 $\sigma^2 = \frac{1}{D} \sum x_j^2 - \mu^2$，在有限精度浮点数下会触发灾难性相消（catastrophic cancellation）。例如特征围绕 $10^9$ 小幅波动（真实方差 $8.5$）时，$\frac{1}{D} \sum x_j^2$ 与 $\mu^2$ 均达 $10^{18}$ 量级，个位方差信息在浮点平方累加的低位舍入中被抹去，相减结果退化为零甚至因舍入出现负值，导致开方除零产出 `NaN`。B. P. Welford 提出的在线递推算法在单遍扫描中维护样本数 $n$、运行均值 $\mu_n$ 与离差平方和 $M_{2, n} = \sum_{k=1}^n (x_k - \mu_n)^2$，新元素 $x_n$ 到达时借旧差值 $\delta = x_n - \mu_{n-1}$ 更新 $\mu_n = \mu_{n-1} + \delta / n$，再乘新差值 $\delta_2 = x_n - \mu_n$ 递增 $M_{2, n} = M_{2, n-1} + \delta \cdot \delta_2$，全程只在原始尺度上做邻近减法[^welford-paper]。Tony F. Chan 等人给出的成对并行归并公式进一步允许线程束各通道独立统计后再经洗牌树合并，设 $n = n_A + n_B$、$\Delta = \mu_B - \mu_A$，则

$$\mu_{AB} = \mu_A + \Delta \cdot \frac{n_B}{n}, \qquad M_{2, AB} = M_{2, A} + M_{2, B} + \Delta^2 \cdot \frac{n_A n_B}{n}$$

[^welford-paper]: B. P. Welford 于 1962 年在《Technometrics》发表《Note on a Method for Calculating Corrected Sums of Squares and Products》提出单遍稳定方差递推；Tony F. Chan、Gene H. Golub 与 Randall J. LeVeque 于 1979 年给出支持树形并行归约的三元组归并公式。

现代大模型普遍采用省去均值中心化的均方根归一化 $\text{RMSNorm}(h)_j = h_j (\frac{1}{D} \sum_{k=0}^{D-1} h_k^2 + \epsilon)^{-1/2} w_j$（平方和累加器统一使用单精度 `fp32` 防上溢）。在 Transformer 每层出口处，子层输出 $x$ 总是先与旧残差 $r$ 相加得新残差流 $h = x + r$，既要向下层跳跃连接传递 $h$，又要立即对 $h$ 施加 RMSNorm。将残差相加原位融合进 RMSNorm 核函数后（上图右侧），核函数单趟合并读入 $x, r, w$，在寄存器内求得 $h$ 后结合线程束洗牌算出均方根倒数，单趟合并写出新残差 $h$ 与归一化结果 $y$，将原本七至九次片外往返一步压至两读两写的理论下界。相关教学示意实现如下所示。

```python
def welford_online_stats(row):
    """使用 Welford 单遍在线递推同时更新样本计数、运行均值与离差平方和。"""
    count = 0
    mean = 0.0
    m2 = 0.0
    for val in row:
        count += 1
        delta = val - mean
        mean += delta / count
        delta2 = val - mean
        m2 += delta * delta2
    return count, mean, m2 / count


def merge_welford_states(count_a, mean_a, m2_a, count_b, mean_b, m2_b):
    """并行合并两个子序列的 Welford 统计三元组 (count, mean, m2)。"""
    total = count_a + count_b
    if total == 0:
        return 0, 0.0, 0.0
    delta = mean_b - mean_a
    mean = mean_a + delta * (count_b / total)
    m2 = m2_a + m2_b + delta * delta * (count_a * count_b / total)
    return total, mean, m2


def fused_residual_rmsnorm(x_row, res_row, weight, eps=1e-6):
    """片上一次融合残差相加与均方根归一化，同时输出更新后的残差流与归一化激活。"""
    hidden = [x + r for x, r in zip(x_row, res_row)]
    mean_sq = sum(h * h for h in hidden) / len(hidden)
    inv_rms = 1.0 / math.sqrt(mean_sq + eps)
    normed = [h * inv_rms * w for h, w in zip(hidden, weight)]
    return normed, hidden
```

## 分桶双调 TopK、大词表流式交叉熵与融合反向重算

在大模型采样路由与训练损失端，前 $k$ 大筛选（TopK）与大词表交叉熵损失是另外两类关键归约算子。

TopK 归约广泛用于自回归解码采样（如从 $V = 128256$ 个词元中取前 $k = 50$ 项）及 7.4.7 混合专家路由选通（如从 $64$ 至 $256$ 个专家中取前 $k = 2$ 至 $8$ 项）。若对全长执行 $O(V \log^2 V)$ 全排序再截断，九成以上工作量都浪费在被丢弃元素上。高性能 GPU TopK 采用分级策略。当输入维度较小（如路由专家打分）或候选集已浓缩至单块容量以内时，采用比较接线拓扑完全独立于数据值的双调排序网络（bitonic sort），直接映射为固定步长的线程束寄存器洗牌比较交换序列，全程零分支发散；当面对十万级大词表（$k \ll V$）时，先利用浮点数经单调位变换后可按高位比特保序分桶的性质执行基数直方图分桶过滤（radix bucket filtering），单遍扫描定位第 $k$ 大阈值所在的临界窄桶，仅收集不超过数百个候选元素送入片上双调排序，以接近线性扫描的带宽代价完成筛选。

在训练一侧，大词表输出头的交叉熵损失极易引发显存峰值激增，朴素全量实例化与词表分块流式路径的对比如图所示。

![朴素全词表对数几率实例化与词表分块流式在线交叉熵核函数的显存及带宽对比。朴素实现必须在片外高带宽显存中完整落地形状为 $(B \times S, V)$ 的十余吉字节巨型对数几率张量；分块流式核函数沿词表维切片流式计算局部块，依靠在线统计量重缩放直接在片上同步累积精确损失与梯度，完全消除了巨型中间张量。](fig/streaming_xent.svg){width=94%}

在词表 $V = 128256$、微批次总词元数 $B \times S = 32768$ 的典型训练配置下，若先算出完整单精度对数几率矩阵 $Z = H W^T \in \mathbb{R}^{32768 \times 128256}$ 落地片外显存，单张矩阵即占用 $32768 \times 128256 \times 4\text{ Byte} \approx 15.66\text{ GiB}$（若反向同时缓存同尺寸概率矩阵 $P$ 则超过 $31.3\text{ GiB}$），往往成为整卡激活显存溢出的首要诱因。审视单词元隐状态 $h \in \mathbb{R}^D$、词表权重行 $W_v \in \mathbb{R}^D$ 与目标标签 $y$ 的交叉熵损失及隐状态梯度公式

$$\mathcal{L}(h, y) = \log \sum_{v=0}^{V-1} \exp(W_v \cdot h - m) + m - W_y \cdot h, \qquad \nabla_h \mathcal{L} = \frac{\sum_{v=0}^{V-1} \exp(W_v \cdot h - m) W_v}{\sum_{v=0}^{V-1} \exp(W_v \cdot h - m)} - W_y$$

可知对数配分函数 $m + \log d$ 与梯度中的期望权重向量均是沿词表维的平移指数加权归约。以 Flash-Cross-Entropy 与 Liger-Kernel 为代表的分块流式在线交叉熵核函数（chunked streaming cross-entropy，上图右侧）将词表切分为宽度 $B_V$（如 $2048$ 或 $4096$）的子块[^liger-xent]。遍历每个子块时仅在片上或兆字节小缓冲内算出局部对数几率 $z^{(c)} = W^{(c)} h$，更新上界 $m' = \max(m, \max z^{(c)})$，按同一重缩放因子 $\exp(m - m')$ 同步修正分母 $d'$ 与加权权重和向量（整网训练需同步求 $\nabla_W \mathcal{L}$ 时，也可在词元微块上先流式锁定标量 $\text{lse} = m + \log d$ 再流式重算概率块原位累加两路梯度），局部 $z^{(c)}$ 用毕即弃。由此，输出头峰值缓冲区从十余吉字节骤降至兆字节级，其精确等价性的示意实现如下所示。

[^liger-xent]: 词表分块流式交叉熵在开源训练核函数库 Liger-Kernel（Pin-Lun Hsu 等，2024 年）与 Flash-Cross-Entropy 中广泛落地，大幅提升了长序列大模型训练的单卡微批次容量上限。

```python
def streaming_chunked_cross_entropy(hidden, vocab_weights, target_id, chunk_size):
    """分块流式扫描大词表投影权重，不实例化全量对数几率即可精确求出交叉熵损失与隐状态梯度。"""
    vocab_size = len(vocab_weights)
    dim = len(hidden)
    run_max = -float("inf")
    run_denom = 0.0
    weighted_w = [0.0] * dim
    target_logit = 0.0
    for start in range(0, vocab_size, chunk_size):
        end = min(start + chunk_size, vocab_size)
        logits = [
            sum(vocab_weights[v][d] * hidden[d] for d in range(dim))
            for v in range(start, end)
        ]
        chunk_max = max(logits)
        new_max = max(run_max, chunk_max)
        rescale = math.exp(run_max - new_max) if run_max > -float("inf") else 0.0
        exps = [math.exp(z - new_max) for z in logits]
        run_denom = run_denom * rescale + sum(exps)
        for d in range(dim):
            chunk_acc = sum(exps[i] * vocab_weights[start + i][d] for i in range(end - start))
            weighted_w[d] = weighted_w[d] * rescale + chunk_acc
        if start <= target_id < end:
            target_logit = logits[target_id - start]
        run_max = new_max
    loss = run_max + math.log(run_denom) - target_logit
    grad_hidden = [
        (weighted_w[d] / run_denom) - vocab_weights[target_id][d]
        for d in range(dim)
    ]
    return loss, grad_hidden
```

贯穿 SwiGLU、归一化与流式损失反向核函数（backward kernel）的共同准则是“以片上轻量重算换取省去片外显存带宽”。在带宽受限的反向核函数中，算术单元拥有大量空闲算力，而前向每多保存并重读一份同尺寸中间激活张量都会增加两趟片外显存传输。因此，融合前向核函数仅保存信息体积最小集：例如 SwiGLU 仅保留原始输入 $G, U$ 而在反向寄存器内即时重算门控函数，RMSNorm 仅额外保存每行 `1` 个单精度标量 `inv_rms`（体积仅为激活张量的 $1 / D$）而在反向寄存器内即时重建标准化向量，与 7.2.2 及 8.1.4 中的模块级激活检查点在微观寄存器层形成互补。

## 逐点自动代码生成与权重量化即时反量化融合

真实模型中还包含大量形态多变的琐碎逐点（pointwise）表达式组合（如缩放、偏置、激活、掩码与精度转换的任意串联），若逐一手写多精度 C++ 核函数将导致维护成本组合爆炸。衔接 7.3.5 并引出 7.4.5，现代框架与编译器（如 TensorIterator 模板与 TorchInductor）将外层向量化网格跨步访存骨架与内层纯寄存器算术表达式解耦（下图左栏），通过对拓扑排序后的逐点子图执行表达式内联（expression inlining），即时编译生成零中间显存落地的特化单趟核函数。

![逐点表达式子图自动融合代码生成模板（左）与 W4A16 权重量化推理中的紧凑字节位打包及寄存器无分支魔数即时反量化流水（右）。自动代码生成消除了琐碎逐点组合的手写负担；寄存器即时反量化在将权重片外读取带宽压缩至四分之一的同时，借半精度指数偏置魔数绕开了慢速整数转浮点硬件瓶颈。](fig/w4a16_dequant.svg){width=94%}

另一类极具代表性的跨精度访存融合是大模型自回归解码中的仅权重量化（weight-only quantization，如 `W8A16` 与 `W4A16`，权重存为 $8$ 或 $4$ 比特整数、激活保持 $16$ 比特半精度，上图右栏）。如 7.4.1 所述，小批量解码（$M = 1$ 至 $8$）的线性层算术强度仅 $1$ 至 $8\text{ FLOP/Byte}$，延迟完全受制于片外权重读取带宽；将半精度权重按连续分组（如每组 $G = 128$ 个元素共享一个半精度缩放因子 $s$ 与零点 $z = 8$）离线压缩为 $4$ 比特无符号整数 $q \in \{0, \dots, 15\}$，可将权重读取流量降至四分之一。

兑现这一带宽收益须跨越两道硬件障碍。第一是严禁采用“先运行独立反量化核函数把半精度权重写回片外显存、再调半精度矩阵乘”的分步反例，因为读 $0.5$ 字节写 $2$ 字节再读 $2$ 字节共产生 $4.5$ 字节片外流量，反而比纯半精度推理（仅读 $2$ 字节）更慢；必须在矩阵向量或矩阵乘核函数的读取序言中实施寄存器即时反量化融合（on-the-fly dequantization），让还原出的半精度权重仅驻留寄存器并直接送入乘累加器。第二是化解解包后的类型转换指令瓶颈，由于内存按字节寻址，离线须做紧凑位打包（bit-packing，单字节存两个 $4$ 比特权重）；读入寄存器后权重到达速率相对提高四倍，若逐个调用硬件标量整数转浮点（`I2F`）指令，数量有限的转换单元会迅速饱和并阻塞计算流水线。

以 FasterTransformer 与 Marlin 为代表的 `W4A16` 核函数利用 IEEE-754 半精度浮点（`binary16`，指数偏置 $15$，$10$ 位尾数）编码结构构造了无分支魔数转换[^marlin-dequant]。半精度常数 `0x6400` 符号为 `0`、指数字段为 $25$（对应 $2^{25-15} = 1024$）、尾数全零；对移位掩码提取的 $4$ 比特整数 $q \in [0, 15]$ 施加按位或 `0x6400 | q`，所得 $16$ 比特位模式精确代表半精度浮点数

$$2^{10} \times \left(1 + \frac{q}{2^{10}}\right) = 1024.0 + q$$

随后仅需在全速半精度算术单元上执行一条减法扣去折叠零点后的常量 $1024.0 + z$，再乘分组缩放因子，即可零 `I2F` 指令还原有符号权重。教学示意实现如下所示。

[^marlin-dequant]: 基于 IEEE-754 半精度魔数 `0x6400` 与三输入位逻辑指令 `LOP3` 的寄存器快速无分支反量化由 FasterTransformer 提出，并由 Elias Frantar 等人在《Marlin, Mixed-Precision Auto-Regressive Parallel Inference on Large Language Models》（2024 年）中结合异步预取推向硬件带宽上限。

```python
def pack_uint4_pairs(q_weights):
    """将偶数个 4 比特无符号量化整数两两紧凑打包进单字节数组。"""
    assert len(q_weights) % 2 == 0
    packed = []
    for i in range(0, len(q_weights), 2):
        low = q_weights[i] & 0x0F
        high = (q_weights[i + 1] & 0x0F) << 4
        packed.append(low | high)
    return packed


def fast_fp16_magic_dequant(q4, zero_point=8):
    """利用 IEEE-754 半精度指数偏置魔数 0x6400 在寄存器内无分支还原有符号浮点整数。"""
    fp16_bits = 0x6400 | (q4 & 0x0F)
    val_plus_1024 = struct.unpack("<e", struct.pack("<H", fp16_bits))[0]
    return val_plus_1024 - (1024.0 + zero_point)


def fused_w4a16_matvec_row(packed_row, group_scales, group_size, act_vec, zero_point=8):
    """在矩阵向量乘内层循环中无分支移位解包字节并即时反量化乘累加。"""
    acc = 0.0
    for byte_idx, byte_val in enumerate(packed_row):
        k0 = 2 * byte_idx
        q0 = byte_val & 0x0F
        q1 = (byte_val >> 4) & 0x0F
        s0 = group_scales[k0 // group_size]
        s1 = group_scales[(k0 + 1) // group_size]
        w0 = fast_fp16_magic_dequant(q0, zero_point) * s0
        w1 = fast_fp16_magic_dequant(q1, zero_point) * s1
        acc += w0 * act_vec[k0] + w1 * act_vec[k0 + 1]
    return acc
```

回顾本小节，无论是线程粗化洗牌归约、持久化网格与执行图录制，还是在线归一化、词表流式交叉熵与子字节寄存器魔数反量化，核心都在于以充沛的片上寄存器算术消除非必要的片外显存流量与驱动发射空泡。紧接着的 7.4.5 将探讨如何借助 Triton 等块级核函数语言自动生成此类片上归约融合代码，7.4.6 则将综合 7.4.2 的分块矩阵乘与本小节的在线重缩放归约深入剖析 FlashAttention 注意力核函数。

## 本节核心问题参考解答

对应开篇学习目标中的四组核心问题，下面给出简明参考解答，供学完本小节后对照自检。

关于合并访存、宽向量化读写与并行归约的布伦特定理粗化优化，显存按 $32$ 字节扇区与 $128$ 字节缓存行突发传输，令同线程束相邻线程访问连续对齐地址可合并为最少内存事务，配合每线程 128 位宽向量读写（如 `float4`）可削减指令发射压力并填满在途管线。并行归约用连续下标折半取代交错取模折半，使后半线程束整束提前退出而消除分支发散与存储体冲突；活跃跨度降至 $32$ 以内时改用线程束寄存器洗牌原语，省去末端共享内存读写与全块屏障。按 $P = N$ 分配线程运行 $\log_2 N$ 拍会锁定 $\Theta(N \log N)$ 线程步槽位；按布伦特定理取粗化因子 $c = \Theta(\log N)$ 仅启动 $P = \lceil N / c \rceil$ 条线程，先在寄存器内跨步合并累加 $c$ 个元素再做树形折半，可在保持 $\Theta(\log N)$ 并行步深度的同时将驻留线程步槽位压回最优 $\Theta(N)$。

关于微核启动开销、持久化网格跨步循环与执行图及寄存器预取流水的协同，CPU 主机驱动发射单核函数需 $3$ 至 $10\ \mu\text{s}$，高于小访存核函数不足 $1$ 至 $2\ \mu\text{s}$ 的设备耗时，逐个下发会产生严重设备空泡。持久化网格固定发射与流式多处理器数量匹配的常驻线程块（$G = S_{\text{SM}} \times B_{\text{per\_sm}}$），各线程以 `idx += grid_stride` 循环跨步消费任意长度数据并保持合并访存。核函数融合负责减少核函数个数与片外流量，CUDA Graph 等运行时执行图录制则把成串静态异构核函数打包为单次驱动提交以消除核间气泡；跨步循环内提前将下一批数据加载至 `reg_next` 再计算 `reg_curr`，可在零共享内存开销下隐藏显存长延迟。

关于高频归一化、在线归约、大词表流式交叉熵与融合反向重算准则，在线 Softmax 单遍递推局部上界 $m'$ 与重缩放分母 $d' = d \exp(m - m') + \exp(x_j - m')$ 并支持树形归并。Welford 算法维护 $(n, \mu, M_2)$ 三元组并支持跨通道并行合并，消除了单遍平方差公式在大偏移数据下的灾难性相消；残差原位融合 RMSNorm 单趟读写同时产出新残差流与归一化输出，将七至九次片外往返压至理论下界。分块流式交叉熵沿词表维切片流式更新在线统计量与重缩放梯度，避免实例化十余吉字节的 $[B \times S, V]$ 全量对数几率张量。融合反向核函数利用空闲算力换带宽，前向仅存原始输入或每行单个标量统计量（如 `inv_rms`），反向在寄存器内即时重算轻量激活以省去中间张量片外读写。

关于逐点表达式自动代码生成与四比特权重即时反量化融合，代码生成模板将外层向量化跨步访存骨架与内层纯寄存器内联表达式解耦，自动编译零中间落地的单趟核函数以避免手写组合爆炸。在 `W4A16` 量化解码中，独立前置反量化写回片外显存会导致流量倒挂，必须在矩阵读取序言中做寄存器即时反量化；离线将两个 $4$ 比特权重位打包进单字节使读取流量减至四分之一，核函数内用移位掩码提取 $q \in [0, 15]$ 并按位或拼入 IEEE-754 半精度魔数 `0x6400` 直接构造浮点值 $1024.0 + q$，经单次半精度减法扣去 $1024.0 + z$ 并乘分组缩放因子即可绕开慢速整转浮单元送入乘累加器。

## 参考来源

- Mark Harris，Optimizing Parallel Reduction in CUDA（NVIDIA Developer Technology 技术报告，2007 年），并行树形归约从交错取模发散、连续下标折半、线程粗化到末端单线程束展开的演进基准
- David B. Kirk 与 Wen-mei W. Hwu，《Programming Massively Parallel Processors, A Hands-on Approach》（第 4 版，Morgan Kaufmann，2022 年），归约模式、线程束寄存器洗牌原语及结合布伦特定理与算法级联的线程粗化分析
- Richard P. Brent，The Parallel Evaluation of General Arithmetic Expressions，《Journal of the ACM》（1974 年），有限处理器并行步数上界（布伦特定理）与工作量最优级联理论
- B. P. Welford，Note on a Method for Calculating Corrected Sums of Squares and Products，《Technometrics》（1962 年），及 Tony F. Chan、Gene H. Golub 与 Randall J. LeVeque，Updating Formulae and a Pairwise Algorithm for Computing Sample Variances（1979 年），单遍稳定在线均值方差递推与并行三元组合并算法
- Maxim Milakov 与 Natalia Gimelshein，Online normalizer calculation for softmax（arXiv 1805.02867，2018 年），单遍流式在线 Softmax 分母重缩放更新规则
- Pin-Lun Hsu 等，Liger Kernel, Efficient Triton Kernels for LLM Training（arXiv 2410.10989，2024 年），残差融合 RMSNorm、SwiGLU 反向重算与大词表分块流式交叉熵核函数设计
- Elias Frantar 等，Marlin, Mixed-Precision Auto-Regressive Parallel Inference on Large Language Models（arXiv 2408.11743，2024 年），与 GPU Mode 开源讲座，W4A16 字节位打包及基于半精度魔数 `0x6400` 的寄存器无分支即时反量化融合核函数
