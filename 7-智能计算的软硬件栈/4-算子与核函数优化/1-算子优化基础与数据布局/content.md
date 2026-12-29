# 算子优化基础与数据布局

一款典型数据中心智能加速卡在半精度浮点（FP16，每元素占 2 字节）下可提供 312 TFLOP/s 的峰值矩阵算力，而片外高带宽显存（high-bandwidth memory，简称 HBM，通过硅中介层三维堆叠封装的大容量片外动态显存）峰值带宽仅为 2.0 TB/s。悬殊的算力与带宽增速差立下了一道物理门槛，每从片外显存读写一个 2 字节半精度元素，芯片内部平均须依托该数据完成 312 次浮点运算，计算阵列才能满负荷运转；一旦片上复用不足或物理地址排布失配，绝大部分算力都会在等待显存传输的周期中闲置。正如 7.3.5 在收束后端代码生成时揭示的边界，通用人工智能编译器能够低成本地自动融合大批循环规整的逐点运算链与简单单轴归约子图，但在占据大模型与深度网络主要运行耗时的稠密矩阵乘、空间卷积、长上下文分块注意力、子字节量化与动态混合专家路由等核心算子上，逼近硬件物理上限依然依赖深度调优的算子库与定制核函数。

在篇章编排上，通用图形处理器（graphics processing unit，简称 GPU，依靠海量并发硬件线程隐藏访存与流水延迟的高吞吐并行处理器）的微架构与线程编程模型已在 5.3.1 至 5.3.3 讲授，专用人工智能加速器的运算阵列与片上存储体系也已在 7.1.1 至 7.1.5 展开。若按零散芯片特性切分章节，同一套优化机理会在不同硬件名词下割裂重复。为此，7.4 整节围绕稳定的核心算子类别与生态层级组织，依次深入矩阵乘（7.4.2）、卷积（7.4.3）、访存受限与常用算子（7.4.4）、块级核函数编程语言（7.4.5）、注意力核函数（7.4.6）、稀疏与混合专家核函数（7.4.7）以及算子库与异构开发（7.4.8），使数据分块、局部性复用、双缓冲流水与片上融合等共性方法在不同算子间反复印证并逐级深化。

沿用 7.2.1 确立的软件栈术语，下文称“算子”（operator）时指计算图中的高层数学运算节点，称“核函数”（kernel）时专指发射到 GPU 或专用加速器上并行执行的底层设备子程序，称“主机”（host）时指运行框架调度并发起设备调用的中央处理器（central processing unit，简称 CPU）一侧。本小节作为 7.4 开篇，集中解决贯穿所有高性能核函数的两项基础矛盾，一是时间维上如何借助算术强度标尺识别瓶颈、利用局部性分块削减片外流量并以双缓冲隐藏传输延迟，二是空间维上如何编排张量在一维线性内存与片上多存储体缓冲区中的静态数据布局，使宽向量合并加载、硬件矩阵指令与零冲突片上读写在同一套布局代数下协同工作。

## 屋顶线模型、两类算子瓶颈与三条开发路线

在智能计算软硬件栈中，核函数层处于张量计算图与芯片微架构的交汇点。向上，它通过设备内存指针、形状步长元数据与异步流句柄承接框架分派器（7.2.1）或编译运行时的算子调用；向下，它协调容量与带宽相差一至两个数量级的多级存储，将数据从容量达数十吉字节（GiB）、延迟数百拍的片外 HBM，分批搬入容量仅数十至数百千字节（KiB）的片上静态随机存取存储器（static random-access memory，简称 SRAM，位于计算裸片内部、延迟仅十余拍的高速共享内存或受控缓存），再送入紧贴执行通路的寄存器文件（register file，单拍提供多个操作数的最底层存储阵列），驱动标量核心、单指令多数据（single instruction, multiple data，简称 SIMD，单条指令同拍对宽寄存器内多个元素并行执行同一运算的机制）向量单元及高吞吐矩阵单元。

调优核函数的第一步是定量判别限制当前吞吐的根源在于片外带宽还是片上算力。Samuel Williams 等人提出的屋顶线模型（Roofline model，在双对数坐标系下将硬件峰值算力与片外带宽上限拼接为可达性能上界的几何模型，系统导论亦见 5.2.3）为此给出了客观标尺[^741-roofline-2009]。设算子必须完成的有效浮点运算总次数为 $W$（单位 FLOP，一次乘加计 2 FLOP），运行期间与片外显存实际读写的总字节数为 $Q$（单位 Byte），定义两者之比为算术强度（arithmetic intensity，亦称计算访存比，表征每搬运 1 字节片外数据在片上支撑的有效浮点运算次数）

$$I = \frac{W}{Q} \quad (\text{单位为 FLOP/Byte})$$

设硬件在目标精度下的峰值浮点算力为 $\Pi_{\text{peak}}$（FLOP/s），片外显存峰值带宽为 $B_{\text{peak}}$（Byte/s）。即便搬运与计算在硬件流水线上完全重叠，最短耗时 $T_{\min}$ 仍受制于计算下界与传输下界中的较大值

$$T_{\min} = \max\!\left(\frac{W}{\Pi_{\text{peak}}},\; \frac{Q}{B_{\text{peak}}}\right)$$

由此导出设备有效算力吞吐 $P = W / T$ 关于算术强度 $I$ 的屋顶线上界方程

$$P_{\max}(I) = \frac{W}{T_{\min}} = \min\!\left(\Pi_{\text{peak}},\; I \times B_{\text{peak}}\right)$$

在双对数坐标系中，该上界由左侧斜率为 1 的带宽斜坡 $I \times B_{\text{peak}}$ 与右侧水平的算力平顶 $\Pi_{\text{peak}}$ 拼接而成，如下图所示。两线交点称为机器平衡拐点（ridge point，触及硬件峰值算力所需的最低算术强度阈值），横坐标为 $I_{\text{ridge}} = \Pi_{\text{peak}} / B_{\text{peak}}$。代入开篇加速卡的半精度规格 $\Pi_{\text{peak}} = 312\text{ TFLOP/s}$ 与 $B_{\text{peak}} = 2.0\text{ TB/s}$，平衡拐点高达 $I_{\text{ridge}} = 156\text{ FLOP/Byte}$。

[^741-roofline-2009]: Samuel Williams、Andrew Waterman 与 David Patterson 于 2009 年在《Communications of the ACM》发表《Roofline, An Insightful Visual Performance Model for Multicore Architectures》，将算力峰值、片外带宽与算术强度统一在同一双对数几何图景中；深度剖析时还可叠加二级缓存与片上共享内存的多层屋顶折线。

![双对数屋顶线模型以机器平衡拐点切分出受片外带宽制约的访存受限区与受硬件峰值算力制约的计算受限区。](fig/roofline_bottlenecks.svg){width=90%}

以平衡拐点 $I_{\text{ridge}}$ 为分界，算子负载分为优化方向截然不同的两类，且同一数学公式在不同输入形状下还会跨区转换。下面的 `roofline_classify` 函数实现了该瓶颈判别与理论耗时下界核算。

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

第一类是满足 $I < I_{\text{ridge}}$ 的访存受限型（memory-bound，算术强度低于机器平衡拐点、实际吞吐上限由片外带宽斜坡决定的负载类别）算子。例如半精度向量加法每元素读两份写一份共搬运 6 字节、仅做 1 次加法，$I \approx 0.167\text{ FLOP/Byte}$，理论最高吞吐仅约 0.33 TFLOP/s；激活、Softmax 与层归一化等算子的算术强度通常也仅在 $0.1$ 至 $5\text{ FLOP/Byte}$ 之间（7.4.4）。尤其需注意大语言模型自回归解码阶段批量为 1 的矩阵向量乘法（general matrix-vector multiplication，简称 GEMV，矩阵与单行或单列向量相乘的低复用线性代数算子），当词元数 $M = 1$、隐藏维 $N = K = 4096$ 时，计算 $2 \times 4096^2\text{ FLOP}$ 却须流式读入整张 $4096^2 \times 2$ 字节的半精度权重矩阵，权重无跨样本复用，算术强度跌至 $I \approx 1.0\text{ FLOP/Byte} \ll 156$，同样落入访存受限区。对此类算子，单纯删减算术指令难以缩短耗时，主攻路径一是靠连续合并访存与 128 位向量读写向上贴紧带宽斜坡，二是靠跨算子片上融合免除中间张量落盘，削减分母 $Q$ 以向右上推高有效算术强度 $I$。

第二类是理想算术强度满足 $I > I_{\text{ridge}}$ 的计算受限型（compute-bound，算术强度高于机器平衡拐点、理想吞吐上限由硬件峰值算力平顶决定的负载类别）算子。典型代表是大批量通用矩阵乘法（general matrix multiplication，简称 GEMM，执行 $C \leftarrow \alpha A B + \beta C$ 的稠密线性代数核心算子）。当 $M = N = K = 4096$ 时，$W = 2 \times 4096^3 \approx 1.374 \times 10^{11}\text{ FLOP}$，三张半精度矩阵各读写一次的最少字节数 $Q_{\min} = 3 \times 4096^2 \times 2 \approx 1.007 \times 10^8\text{ Byte}$，理想算术强度达 $I = 4096 / 3 \approx 1365.3\text{ FLOP/Byte}$，大通道二维卷积（7.4.3）与长序列分块注意力（7.4.6）亦属此类。但理想 $I$ 高仅代表数学潜力；若核函数未做片上分块导致输入被反复从片外重读数十次，实际有效算术强度仍会退回带宽斜坡。因此，计算受限算子须先借多级分块将有效 $I$ 稳固在拐点右侧，再靠张量化指令驱动矩阵单元、配合双缓冲流水隐藏搬运延迟以向上逼近 $\Pi_{\text{peak}}$。

明确优化方向后，工程实现还须在硬件吞吐、研发成本与跨芯片移植性之间择取载体。现代智能计算栈形成了分层互补的三条算子开发路线，如下图所示。

![算子开发依据端到端热点剖析与屋顶线余量评估，沿成熟算子库调用、编译器自动融合与手写定制核函数逐级下沉。](fig/operator_dev_routes.svg){width=92%}

第一条路线是调用厂商算子库或工业开源模板库，包括英伟达 cuBLAS、cuDNN 与 C++ 模板库 CUTLASS，AMD rocBLAS，英特尔 oneDNN 及华为昇腾 CANN 算子库（7.4.8）。库内核心算子经微架构专家精细调优，在规整大矩阵乘与常规卷积上可达屋顶上限的 85% 至 95%，凡能映射为单一标准大算子的负载均应作为首选基线；局限在于算子边界固定，面对细粒度逐点与局部归约串联的新子图时会引发频繁的片外显存往返与启动开销。第二条路线是交由 7.3 介绍的人工智能编译器（TorchInductor、TVM、OpenXLA）自动生成融合核函数，低成本消除规整逐点链与单轴归约的中间落盘；但面对跨层在线代数重排（7.4.6 FlashAttention）、子字节寄存器位解包（7.4.4）或运行期动态路由（7.4.7 混合专家派发），通用编译器的自动搜索仍难企及手工最优结构。第三条路线是手写定制核函数，分为 Triton、TileLang 等块级语言（7.4.5）与 CUDA C++、Ascend C 等底层接口（7.4.8）。工程选型严格遵循“剖析先行、比对屋顶、按需下沉”准则，先通过硬件性能剖析（profiling，借助芯片硬件性能计数器采集核函数耗时占比、算力利用率与各级存储流量的实测诊断过程）锁定真实热点，若调库或编译融合已达对应屋顶八成以上便即刻止步；仅当热点距屋顶下界差距显著且编译器无法跨越时才投入手写，并优先用块级语言构建融合原型，仅对调用最频繁的底座算子下沉至底层接口。

## 数据局部性、重用距离与可分离滤波片上分块

核算大矩阵乘理想算术强度时假定了每个输入元素仅从片外读取一次，然而单核寄存器与片上 SRAM 容量仅有几十至几百千字节，远小于动辄数十兆字节的张量。一旦访存次序与缓存容量失配，数据在下次复用前就会被新数据挤出片上。刻画该机理的核心工具是数据局部性（data locality，程序在相近时刻集中访问相同或相邻存储地址从而提高片上缓存利用率的性质）与重用距离（reuse distance，同一数据块前后两次访问之间穿插访问过的互异数据块总数）。

数据局部性包含两个维度，时间局部性（temporal locality）指同一地址数据在短时间内被多次消费，是推高有效算术强度的源泉；空间局部性（spatial locality）指相邻物理地址的数据在相邻拍或由同束相邻线程一并读写，决定了按缓存行（cache line，片外显存与片上缓存间单次突发传输的最小连续对齐字节块，常见宽 64 或 128 字节）搬入的数据能否被充分利用以贴紧 $B_{\text{peak}}$。在时间轴访存序列上，设某级片上存储最多容纳 $M_{\text{cap}}$ 个数据块，全相联近似下唯有当某次复用的重用距离严格小于 $M_{\text{cap}}$ 时数据才驻留片上并命中；一旦重用距离大于或等于 $M_{\text{cap}}$，该块在复用前已被驱逐，触发容量失效（capacity miss，活跃工作集超出某级片上缓存总容量导致数据在复用前被淘汰的未命中现象）并退化为慢速片外访问。

例如行主序 $N \times N$ 矩阵乘法的朴素 $i \to j \to k$ 循环中，最内层沿 $k$ 跨步 $N$ 读取 $B[k, j]$，空间局部性极差，且外层下次复用同一 $B[k, j]$ 前穿插遍历了整张矩阵 $N^2$ 个互异元素（$N = 4096$ 时达 $1.68 \times 10^7$ 个元素），远超单核缓存容量。核函数与编译器调度层（7.3.4）主要通过四类循环变换改善局部性与指令效率。第一是循环重排（loop reordering / interchange），如将矩阵乘改为 $i \to k \to j$，令最内层沿步长 1 连续扫描 $B[k, j]$ 与 $C[i, j]$ 并使 $A[i, k]$ 常驻寄存器（重用距离为 0），但单靠重排无法缩减跨外层迭代的大张量工作集。第二是循环拆分与分块（loop splitting and tiling），把内层活跃工作集从 $O(N^2)$ 压缩至 $O(T^2) < M_{\text{cap}}$，使块内复用的重用距离落入片上容量以内并将片外读取削减约 $T$ 倍；边界在于块过小会削弱复用倍数与向量宽度，块过大则超出共享内存配额或触发寄存器溢出（register spilling，单线程存活变量超出物理寄存器上限而被迫退回慢速片外局部显存的性能退化现象）。第三是循环展开（loop unrolling），复制最内层循环体以摊薄分支开销并暴露指令级并行（instruction-level parallelism，简称 ILP，单执行流内多条无依赖指令在流水线上重叠发射的并行度），但过度展开会激增寄存器压力并撑破指令缓存。第四是底层硬件内联函数与汇编（intrinsics and inline assembly），显式调用特殊向量、洗牌或异步屏障指令，唯有在宏观分块与局部性已到位后才具价值。

下面选取视觉与多模态预处理中的二维可分离滤波（separable 2D filter，二维卷积核矩阵可分解为列向量与行向量外积从而拆为两次一维滤波的线性空间算子），在同一个算例中定量核算“代数拆解降运算量”与“片上分块缩重用距离降流量”的双重收益。设有效输出尺寸为 $H \times W$（单精度 FP32 每元素 $b = 4$ 字节），含四周边界的输入尺寸为 $(H + K - 1) \times (W + K - 1)$。当秩为 1 的 $K \times K$ 滤波核 $F$ 满足 $F_{p, q} = v_p h_q$ 时，二维求和可等价重组为横向 $1 \times K$ 行滤波与纵向 $K \times 1$ 列滤波

$$Y[r, c] = \sum_{p=0}^{K-1} \sum_{q=0}^{K-1} X[r + p, c + q]\,(v_p h_q) = \sum_{p=0}^{K-1} v_p \left(\sum_{q=0}^{K-1} X[r + p, c + q]\,h_q\right)$$

在 $H = W = 1024, K = 5$ 下对比三种方案。直接二维卷积总运算量高达 $2 H W K^2 = 52,428,800\text{ FLOP}$。若写成高层框架中常见的两遍未融合核函数（下图上泳道），第一遍算出 $(H + K - 1) \times W = 1028 \times 1024$ 的横向中间图 `tmp` 写回片外 HBM，第二遍再从 HBM 读回 `tmp` 做纵向滤波；运算量虽降至 $2 K [(H + K - 1) W + H W] = 21,012,480\text{ FLOP}$，但体积达 4.21 MB 的 `tmp` 远超单核片上缓存，多出一整写加一整读共 8.42 MB 的片外往返，使总片外流量翻倍至 16,842,816 字节。

![二维可分离滤波在未融合两遍方案下产生中间特征图的片外显存往返，采用分块片上融合后可将暂存数据保留在共享内存内。](fig/separable_filter_tiling.svg){width=92%}

采用分块片上融合方案（上图下泳道）后，输出平面按 $T_H \times T_W = 32 \times 32$ 切分。单个线程块先从 HBM 读入含光环区域（halo region，空间滑窗分块计算时在输出子块四周额外多读入片上的边界重叠输入像素带）的 $36 \times 36$ 输入子块至片上共享内存，在片上完成横向滤波并将 $36 \times 32$ 结果存入片上暂存区，随即在片上原地消费暂存区完成纵向滤波，最后仅把 $32 \times 32$ 输出块写回 HBM。`separable_filter_metrics` 与 `tiled_separable_conv2d` 函数实现了三种方案的定量核算与任意边界分块融合计算。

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


def tiled_separable_conv2d(img, v_kernel, h_kernel, tile_h=16, tile_w=16):
    """分块片上融合执行二维可分离滤波，输入尺寸为 (H + K - 1) x (W + K - 1)，输出尺寸为 H x W。"""
    K = len(v_kernel)
    H = len(img) - K + 1
    W = len(img[0]) - K + 1
    out = [[0.0] * W for _ in range(H)]
    for r0 in range(0, H, tile_h):
        th = min(tile_h, H - r0)
        for c0 in range(0, W, tile_w):
            tw = min(tile_w, W - c0)
            # 第一步在片上暂存块内完成横向一维滤波，尺寸为 (th + K - 1) x tw
            sram_horiz = [[0.0] * tw for _ in range(th + K - 1)]
            for tr in range(th + K - 1):
                row_slice = img[r0 + tr]
                for tc in range(tw):
                    acc = 0.0
                    for kc in range(K):
                        acc += row_slice[c0 + tc + kc] * h_kernel[kc]
                    sram_horiz[tr][tc] = acc
            # 第二步直接消费片上暂存块完成纵向一维滤波并写回输出分块
            for tr in range(th):
                for tc in range(tw):
                    acc = 0.0
                    for kr in range(K):
                        acc += sram_horiz[tr + kr][tc] * v_kernel[kr]
                    out[r0 + tr][c0 + tc] = acc
    return out
```

核算结果显示，单块含光环输入与横向片上暂存合计仅占 9792 字节（约 9.56 KiB），可轻松驻留单核 48 KiB 共享内存；尽管块间光环重叠使运算量微增至 22,282,240 FLOP（仍较直接二维卷积省去 57.5%），片外总流量却从两遍未融合的 16,842,816 字节降至 9,502,720 字节，削减了 43.6% 的带宽消耗，且在 $37 \times 43$ 等非整除尺寸上与直接二维卷积的最大绝对误差低于 $10^{-12}$。

## 张量化指令映射与乒乓双缓冲延迟隐藏

使活跃分块驻留片上 SRAM 之后，冲刺硬件算力上限 $\Pi_{\text{peak}}$ 还须打通高吞吐矩阵单元调用与片外搬运延迟隐藏两项机制。

第一项机制是张量化（tensorization，将分块后最内层定长小循环子树整体匹配并替换为单条硬件二维或三维矩阵乘累加指令的映射技术）。在现代 GPU（5.3.3）与专用 AI 加速器（7.1.2、7.1.4）上，逾九成的半精度与低比特算力集中在以固定二维或三维微块矩阵乘累加为原子指令的张量单元中，如 GPU 的张量核心（Tensor Core）与昇腾达芬奇架构单拍完成 $16 \times 16 \times 16$ 乘加的立方体单元（Cube Unit）。张量化通过内层循环切分与片上重排把定长三重微循环映射为硬件矩阵原语，而矩阵指令对操作数对齐与几何排布的严格契约直接催生了后文的硬件分形布局与布局代数。

第二项机制是乒乓双缓冲（ping-pong double buffering，开辟两块物理隔离的片上缓冲区令异步搬运预取下一分块与计算核心消费当前分块交替重叠的流水技术）与软件预取。现代加速器配备了独立于算术流水线的直接内存访问（direct memory access，简称 DMA，无需占用算术核心即可在片外显存与片上 SRAM 间独立异步搬运数据块的硬件传输引擎）。若片上仅设单一缓冲区 `buf0`（下图上框），每块都须先等 DMA 耗时 $t_{\text{load}}$ 搬完数据，计算单元才能耗时 $t_{\text{comp}}$ 运算，搬运与计算交替空转，$N$ 个分块总周期为 $T_{\text{single}} = N(t_{\text{load}} + t_{\text{comp}})$。

![单缓冲串行执行令异步搬运与算术计算交替等待，乒乓双缓冲借助两块隔离缓冲区在时间轴上重叠下一块预取与当前块计算。](fig/pingpong_double_buffer.svg){width=92%}

乒乓双缓冲以片上缓冲空间翻倍为代价开辟隔离的 `buf0` 与 `buf1`（上图下框）。序幕拍先将块 0 装入 `buf0`；随后在第 $1 \le k \le N - 1$ 步稳态拍，计算核心消费 `buf[(k - 1) % 2]` 中已就绪的块 $k - 1$，同时异步 DMA 并行将块 $k$ 预取写入空闲槽 `buf[k % 2]`；尾声拍消费块 $N - 1$。总完成周期由此压缩为

$$T_{\text{double}} = t_{\text{load}} + (N - 1)\,\max(t_{\text{load}},\, t_{\text{comp}}) + t_{\text{comp}}$$

`pipeline_cycles` 函数追踪 DMA 引擎、计算单元与各缓冲槽位的释放时刻，还原了单双缓冲的时序演进。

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

当 $N = 8, t_{\text{load}} = 100, t_{\text{comp}} = 120$ 时，双缓冲将总周期从 1760 拍缩减至 1060 拍，取得 1.66 倍加速，中间 7 次搬运延迟被计算完全覆盖。若单次显存读取延迟远超单步微块计算周期，工程上还会扩展为 3 至 5 级环形多缓冲软件预取（对应 7.4.5 的 `num_stages`），并在“共享内存至寄存器片段”内层同步叠加寄存器双缓冲，实现多层级无气泡供数。

## 特征图物理排布与硬件分形分块格式

宽向量合并读写与硬件张量化都建立在同一空间前提上，即同拍并发访问的逻辑相邻元素在一维物理字节内存中真正连续紧挨且对齐边界。将多维逻辑张量坐标映射为一维线性物理偏移的静态规则称为数据布局（data layout）。对二维矩阵 $A \in \mathbb{R}^{M \times N}$，C 与 PyTorch 默认的行主序（row-major）令列下标 $c$ 连续变化（偏移 $r N + c$），Fortran 与传统基础线性代数子程序（Basic Linear Algebra Subprograms，简称 BLAS，规定向量与稠密矩阵核心运算标准接口的底层数值计算规范）沿用的列主序（column-major）则令行下标 $r$ 连续变化（偏移 $r + c M$）[^741-blas-transpose]。

[^741-blas-transpose]: 因行主序矩阵 $A \in \mathbb{R}^{M \times K}$ 的一维物理字节序列与列主序视角下的转置矩阵 $A^\top \in \mathbb{R}^{K \times M}$ 完全重合，框架在行主序内存上调用列主序 BLAS 计算 $C = A B$ 时无需复制转置，利用 $C^\top = B^\top A^\top$ 对调传入 `B` 与 `A` 指针即可原地得到行主序结果矩阵 $C$。

上升至包含批量 $N$、通道 $C$、高度 $H$ 与宽度 $W$ 的四维特征图时，空间邻域滑窗与跨通道向量化点积的不同诉求催生了三种主流排布。下图以 $N = 1, C = 4, H = 2, W = 2$ 且微块宽 $C_0 = 2$ 为例，展示了三种格式在一维物理偏移 0 至 15 上的精确落位。

![四维特征图在 NCHW 平面排布、NHWC 通道交错排布与分形分块 NC1HWC0 排布下映射为一维物理地址序列的落位对照。](fig/feature_map_layouts.svg){width=92%}

第一种是通道优先平面排布 NCHW（PyTorch 默认格式），按 $N \to C \to H \to W$ 展平，偏移为 $n(C H W) + c(H W) + h W + w$。同通道二维空间平面连续存放，利于单通道池化与深度可分离卷积；但在常规卷积与 $1 \times 1$ 通道投影中，汇集同一像素 $(h, w)$ 的各通道需跨步 $H \times W$ 读取（图中像素 $(0, 0)$ 的四通道散落在 0、4、8、12），阻断了沿通道维的宽向量加载。第二种是通道末位交错排布 NHWC（TensorFlow 与多数 GPU 张量核心卷积核首选格式），按 $N \to H \to W \to C$ 展平，偏移为 $n(H W C) + h(W C) + w C + c$。同一像素的全部 $C$ 个通道紧挨存放（图中像素 $(0, 0)$ 连续占据 0 至 3），当 $C$ 为 8 或 16 的倍数时可用单条宽向量指令加载并直通张量核心；短板在于首层小通道（如 $C = 3$）破坏 16 字节对齐，而深层大通道（如 $C = 2048$）又将同行相邻空间像素隔开数千字节。

第三种是兼顾两端的通道分块与硬件分形排布，在 CPU 宽向量库（如 oneDNN）中记作 NCHWc，在昇腾达芬奇架构（7.1.4 与 7.4.8）中标准化为五维格式 NC1HWC0。它将通道轴 $C$ 拆为外层组数 $C_1 = \lceil C / C_0 \rceil$ 与内层固定微块 $C_0$（匹配向量宽度或矩阵单元边长，如 FP16 Cube 单元固定取 $C_0 = 16$），按 $N \to C_1 \to H \to W \to C_0$ 展平，偏移为 $n(C_1 H W C_0) + c_1(H W C_0) + h(W C_0) + w C_0 + c_0$。如上图底行所示，最内层固定紧挨 $C_0$ 个通道以严格保障向量对齐与 DMA 突发粒度，往外一层紧接着仅相隔常数 $C_0$ 的相邻空间像素；在二维权重与矩阵上还可将输入输出两维一并按 $16 \times 16$ 二维方砖打包（如 FRACTAL_NZ 分形格式），使搬入片上的字节流免转置直通矩阵阵列。图编译器通常将与外部 NCHW 或 NHWC 交互的转换算子推至整网首尾，令骨干层全程保持原生分形布局。

## 形状步长布局代数与层次化分块复合

面对多级共享内存分块、线程束划分与分形打包，若为每种格式手工拼写扁平下标算式，既易出错也阻碍编译器统一推导向量化宽度。承接 7.2.1 的扁平步长视图，现代算子模板库（以 CUTLASS 3.x / 4.x 核心组件线性代数子程序 CUDA 模板库 CuTe，CUDA Templates for Linear Algebra Subroutines，所建立的布局代数为代表[^741-cute-algebra]）将形状与步长推广为支持任意层次嵌套的编译期代数结构。

[^741-cute-algebra]: CuTe 随英伟达 CUTLASS 3.0 推出，将张量分块、线程束数据映射与共享内存排布统一为层次化元组对 $L = (S, D)$ 上的编译期代数；CuTe C++ 默认按左起第一维最快变化的列主序解包一维序号，而对同构多维坐标求叶子内积 $\sum i_m d_m$ 的物理偏移公式在行主序与列主序下完全一致。

形式化地，布局 $L = (S, D)$ 由嵌套树结构完全同构的形状元组 $S$（正整数叶子）与步长元组 $D$（非负整数叶子）配对构成。扁平情形下，它将多维坐标 $(i_0, \dots, i_{k-1})$（$0 \le i_m < s_m$）映射为一维偏移 $L(i) = \sum_{m=0}^{k-1} i_m d_m$。在此记号下，$M \times N$ 行主序为 $((M, N), (N, 1))$，列主序为 $((M, N), (1, M))$，零拷贝转置等步长视图重排（strided view permutation，不搬动物理字节、仅同步置换形状与步长元组对应轴以生成新视图的变换）只需对调两轴为 $((N, M), (1, N))$。

当允许元组元素递归嵌套子元组时，多级分块便可直接写成单一布局对象。以下图左侧 $4 \times 8$ 行主序矩阵（物理偏移 $8 R + C$）按 $2 \times 4$ 子块切分为 $2 \times 2$ 分块网格为例，代入 $R = 2 r_t + r_i$ 与 $C = 4 c_t + c_i$ 得物理偏移 $16 r_t + 8 r_i + 4 c_t + 1 c_i$。未交换轴序时对应拆分布局 $L_{\text{split}} = (((2, 2), (2, 4)), ((16, 8), (4, 1)))$；将块间坐标 $(r_t, c_t)$ 归拢至外层、块内坐标 $(r_i, c_i)$ 归拢至内层并同步携带对应步长，即得层次分块视图

$$L_{\text{tiled}} = \big(((2, 2),\, (2, 4)),\; ((16, 4),\, (8, 1))\big)$$

![层次化形状步长布局代数将四行八列矩阵重组为二乘四子块视图，并通过同构坐标叶子内积求得一维物理偏移地址。](fig/hierarchical_layout_algebra.svg){width=92%}

对同构层次坐标递归求叶子内积即可一步算出物理偏移，例如右下灰块内绿框坐标 $((1, 1), (0, 2))$ 求值得 $1 \times 16 + 1 \times 4 + 0 \times 8 + 2 \times 1 = 22$；前文的 NC1HWC0 亦只是将通道轴拆为 $(C_1, C_0)$ 的标准布局实例。基于嵌套元组，编译器可在编译期完成三项核心推导。第一是连续维合并化简（coalescing，将物理地址紧邻无间隙的相邻逻辑子维度折叠为单一连续维度的化简运算），沿行主序从慢到快展开非平凡叶子后，凡相邻左右叶子满足 $d_{\text{left}} = s_{\text{right}} \cdot d_{\text{right}}$ 即可无损合并为 $(s_{\text{left}} s_{\text{right}},\, d_{\text{right}})$；由此 $L_{\text{split}}$ 可完全折叠回 $((32,), (1,))$，而 $L_{\text{tiled}}$ 在块内行步长 8 与列块宽 4 处不可合并，编译器据此自动判定该子块最高可按宽度 4 发射向量加载指令。第二是布局函数复合 $R = A \circ B$，将“全局张量至线程块再到线程寄存器”的多层寻址在编译期化简为单一元组对。第三是命名轴（绑定 `Channel`、`Device` 等显式语义标签防轴序错位）与零步长分布式扩展，在多卡设备轴 `Device` 上赋正步长表达跨卡分片（sharding），赋步长 0（如 4 卡复制布局 $((M, K, 4), (K, 1, 0))$）则令所有设备编号乘步长 0 后指向同一偏移，将多卡广播复制（replication）统一纳入同一布局代数。`Layout` 类与 `make_feature_layouts` 函数演示了该代数构造。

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

## 消除共享内存存储体冲突的异或混洗布局

纯线性步长布局进入加速器片上共享内存（shared memory）后会遭遇多路存储体冲突（bank conflict，片上共享内存中同一线程束内多条线程同拍访问同一独立存储体内不同字地址而被硬件拆分为多拍串行处理的停顿现象，硬件原理见 5.3.2）。常见 GPU 共享内存交错切分为 32 个按 4 字节单字轮流编址的独立存储体，字偏移 $a$ 落入第 $a \bmod 32$ 号存储体；同拍若有 $K$ 条线程访问同一存储体内的不同字地址，硬件须分 $K$ 拍串行响应。

考察共享内存中行步长为 32 的 $32 \times 32$ 单精度分块（下图左面板以 $4 \times 4$ 网格与 4 个存储体浓缩示意）。按行写入时地址 $32 r + c$ 模 32 等于 $c$，均匀命中全部存储体；但按列读取逻辑第 0 列时，32 条线程的地址 $32 r + 0$ 模 32 恒为 0，同拍争抢 `B0` 触发 32 路冲突。传统在每行末尾填补 1 个闲置字的行填充法（padding，步长改为 33）既耗费宝贵的片上 SRAM 容量，又令所有奇数行失去 16 字节（4 字）起始对齐，直接导致现代 128 位共享内存宽向量指令（如 `ld.shared.v4` 与矩阵加载指令 `ldmatrix`）因地址未对齐而无法发射。

![片上共享内存朴素行主序按列读取会触发多路同体冲突，复合按位异或混洗变换后各行元素沿对角散落至互异存储体。](fig/xor_swizzle_banks.svg){width=92%}

为在零额外空间开销且严格维持宽向量对齐的前提下双向消除冲突，现代布局代数在线性偏移 $a$ 外层复合了由位域参数 $(B, M, S)$（满足 $S \ge B$）定义的异或混洗（XOR swizzling，对片上缓冲区线性偏移的存储体列块位域与高位行号位域施加按位异或双射置换的地址变换）算子

$$\operatorname{Swizzle}_{B, M, S}(a) = a \oplus \Big(\big(a \gg S\big) \mathbin{\&} \big((2^B - 1) \ll M\big)\Big)$$

将字偏移 $a$ 的二进制位从低到高拆为三段即可看清其代数机理。最低 $M$ 位 $[0, M)$ 对应单条向量指令不可拆分地连续读写的 $2^M$ 个字（标量单字取 $M = 0$，128 位四字向量取 $M = 2$），掩码低 $M$ 位全为 0 保证了每个 $2^M$ 字微块内部连续且维持 16 字节起始对齐；中间 $B$ 位 $[M, M + B)$ 是决定存储体归属的列块位域；跨过移位 $S$ 后的高 $B$ 位 $[M + S, M + S + B)$ 是分块行号位域。因 $S \ge B$ 使高低两段位域互不重叠，高位行号自身不变，再做一次相同异或即精确还原 $\operatorname{Swizzle}_{B, M, S}(\operatorname{Swizzle}_{B, M, S}(a)) = a$，严格构成零填充的对合双射；同时按列遍历不同行时，原本恒定的列块位域与递增的行号位域异或后沿对角线均匀散落至全部 $2^B$ 组存储体（上图右面板绿色块依次命中 `B0` 至 `B3`），实现行列读写双向零冲突。`swizzle_offset` 与 `max_bank_conflict_ways` 函数的实现如下。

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

在具体分块检验中，$32 \times 32$ 标量字分块取 $\operatorname{Swizzle}_{5, 0, 5}$ 将逻辑第 0 列读取从 32 路冲突降至 1 路零冲突；面向 128 位四字向量列加载的 8 行 $\times$ 32 字分块取 $\operatorname{Swizzle}_{3, 2, 3}$，则在保持每组 4 字连续 16 字节对齐的同时将 8 路向量冲突降为 1 路全并行访问。至此，判定优化方向的屋顶线标尺、压缩重用距离的分块融合与双缓冲流水、以及统一分形连续性与无冲突片上访存的形状步长异或布局代数已全部就绪；下一小节 7.4.2 将首先运用整套工具深入剖析大模型最核心的计算受限型算子矩阵乘法。

## 参考来源

| 来源文献与公开课程 | 作者与年份 | 核心贡献与对应知识点 |
|---|---|---|
| Roofline, An Insightful Visual Performance Model for Multicore Architectures (*Communications of the ACM*) | Samuel Williams, Andrew Waterman, David Patterson（2009） | 提出双对数屋顶线性能上界方程、算术强度定义与机器平衡拐点，确立访存受限与计算受限两类瓶颈判据 |
| NVIDIA CUTLASS Documentation, *CuTe Layout Algebra*（CUTLASS 3.x / 4.x） | NVIDIA Corporation（2023–2025） | 建立层次化形状步长元组布局代数 $L = (S, D)$、连续维合并化简、布局复合以及参数化按位异或混洗 $\operatorname{Swizzle}_{B, M, S}$ |
| 《智能计算系统》（第 2 版，机械工业出版社） | 陈云霁、李玲、李威、郭崎、杜子东（2024） | 系统讲授深度学习处理器多级片上存储调度、分块局部性、乒乓双缓冲流水线以及达芬奇架构 NC1HWC0 与分形矩阵排布 |
| CMU 10-414/714 *Deep Learning Systems*；Stanford CS149 *Parallel Computing* 公开课程讲义 | Zico Kolter, Tianqi Chen；Kayvon Fatahalian, Kunle Olukotun（2022–2024） | 阐述循环重用距离与缓存容量失效条件、二维可分离滤波片上分块融合、硬件张量化映射以及 NCHW、NHWC 与 NCHWc 布局对比 |
