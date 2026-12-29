# Roofline模型与负载核算

在同一颗现代多核中央处理器（central processing unit，简称 CPU）或图形处理器（graphics processing unit，简称 GPU）上运行两段浮点运算总次数完全相同的数值内核，一段是对超长一维数组执行流式乘加，另一段是对二维稠密矩阵执行分块乘加，硬件性能监控计数器测得的实际浮点吞吐率往往相差数十倍乃至两百倍以上。造成这一悬崖式吞吐落差的物理根源在于，当代微处理器算术流水线的峰值运算速率早已远超片外存储总线的供数速率，程序在真实硬件上的速度上限在多数场景下取决于每从片外搬运一字节数据能够在片上寄存器与高速缓存中支撑多少次有效算术运算。将算法与代码实现在运算和访存两个维度上的资源需求，同硬件平台的峰值算力与存储带宽供给置于同一个双对数定量坐标系中比对，便可直接判定核函数受制于数据搬运通道还是算术执行流水线，并进一步将这套单算子边界分析推广至由数百亿参数矩阵乘法堆叠而成的现代深度神经网络，完成从单步运算访存账本到千卡集群训练工期与资金成本的闭环推算。

## 计算强度与 Roofline 模型

一段数值程序在执行期间同时消耗算术运算部件与存储传输通道两类核心硬件资源。记工作量（work）$W$ 为程序完成预定计算任务所执行的浮点运算总次数，基本量纲为浮点运算次数（floating-point operations，简称 FLOP）。在体系结构定量核算口径下，一次标量浮点加法或标量浮点乘法各计为 $1\text{ FLOP}$，一条融合乘加（fused multiply-add，简称 FMA，在单条硬件指令内计算 $d \leftarrow a \times b + c$）同时完成一次乘法与一次加法，严格计为 $2\text{ FLOP}$。记访存字节量（memory traffic）$Q$ 为完成该工作量期间，跨越片上末级高速缓存与片外主存或显存之间的物理引脚总线实际读写的总数据量，基本量纲为字节（byte，简称 B）。工作量与实际总线访存字节量的比值定义为计算强度（operational intensity，在数值算法分析中亦称算术强度 arithmetic intensity），即

$$I = \frac{W}{Q}$$

其量纲为每字节浮点运算次数（$\text{FLOP/B}$），直接刻画从片外存储每搬运 $1$ 字节数据平均支撑片上执行多少次浮点运算。

2009 年，加州大学伯克利分校的 Samuel Williams、Andrew Waterman 与 David Patterson 系统提出了屋顶线模型（Roofline model）[^523-williams-roofline]，将处理器算力上限、存储通道带宽上限与程序算术强度统一在同一张几何剖面图中。设硬件平台的峰值浮点算力为 $P_{\text{peak}}$（常用单位为每秒十亿次浮点运算 $\text{GFLOP/s}$ 或每秒万亿次浮点运算 $\text{TFLOP/s}$），片外存储的可持续峰值带宽为 $B_{\text{peak}}$（常用单位为 $\text{GB/s}$ 或 $\text{TB/s}$，通常由可持续内存带宽基准测试（sustainable memory bandwidth benchmark，简称 STREAM）实测标定或取内存控制器物理通道上限）。在算术流水线与访存通道通过硬件预取、乱序执行（见 3.2.4）或细粒度多线程切换完全重叠的乐观假设下，程序总运行耗时 $T$ 绝不可能短于纯算术执行耗时 $W / P_{\text{peak}}$ 与纯总线传输耗时 $Q / B_{\text{peak}}$ 二者中的较大值。用工作量 $W$ 除以耗时下界 $T \ge \max(W / P_{\text{peak}}, Q / B_{\text{peak}})$ 并代入 $Q = W / I$，即可导出程序在给定平台上最高可达的浮点吞吐率上界 $P_{\text{att}}$

$$P_{\text{att}} = \frac{W}{T} \le \min\!\left(P_{\text{peak}},\; I \times B_{\text{peak}}\right)$$

在横轴取 $\log_{10} I$、纵轴取 $\log_{10} P$ 的双对数坐标系下，对上式两边同时取以 $10$ 为底的对数，得到 $\log_{10} P_{\text{att}} \le \min(\log_{10} P_{\text{peak}}, \log_{10} I + \log_{10} B_{\text{peak}})$。该上界由两条直线交汇而成，左侧是一条斜率严格等于 $1$、在 $I = 1\text{ FLOP/B}$ 处纵截距等于 $\log_{10} B_{\text{peak}}$ 的带宽斜坡，右侧是一条斜率严格等于 $0$、高度恒为 $\log_{10} P_{\text{peak}}$ 的算力平顶，整体轮廓酷似建筑物的斜坡屋顶，如下图所示。

![双对数坐标系下由斜率为 1 的带宽斜坡与斜率为 0 的算力平顶交汇而成的经典屋顶线几何边界及平衡拐点分区。](fig/roofline_geometry.svg){width=90%}

带宽斜坡与算力平顶交汇处的临界算术强度称为机器的平衡拐点（ridge point），记作

$$I^* = \frac{P_{\text{peak}}}{B_{\text{peak}}}$$

平衡拐点 $I^*$ 刻画了硬件平台的算力带宽配比门槛，即每从片外读写 $1$ 字节数据，至少需要在片上完成 $I^*$ 次浮点运算，外部存储的供数速率才足以匹配算术单元的消费速率。当程序的实测算术强度落在拐点左侧（$I < I^*$）时，程序处于带宽受限区（memory-bound region），吞吐率被斜坡 $I \times B_{\text{peak}}$ 封顶，算术单元大量周期处于等待数据的空闲状态，此时单纯删减算术指令无法缩短耗时，唯有改善数据局部性以缩减访存量 $Q$、推动落点向右迁移方可提速。当实测算术强度落在拐点右侧（$I \ge I^*$）时，程序进入算力受限区（compute-bound region），吞吐率被水平顶线 $P_{\text{peak}}$ 封顶，外部带宽不再构成瓶颈，优化重点转为充分调动芯片内部的各级并行执行单元以推动落点向上逼近屋顶。

核算访存字节量 $Q$ 时，必须严格区分“算法理论最小访存量”$Q_{\min}$ 与“硬件实际总线访存量”$Q_{\text{actual}}$。算法最小访存量假定片上高速缓存容量无限大，所有输入张量仅在冷启动时从主存强制读入一次（对应 3.3.1 的冷缺失），最终输出仅写回主存一次，体现算法固有的最高复用潜力。然而真实处理器的片上缓存容量有限，且主存与显存控制器均按固定缓存行粒度（如通用 CPU 的 $64\text{ B}$ 缓存行，或 GPU 显存控制器的 $32\text{ B}$ 至 $128\text{ B}$ 传输扇区）突发传输数据。以双精度浮点数（64-bit floating-point，简称 FP64，单元素占 $8\text{ B}$）的数组加法 $c_i = a_i + b_i$ 为例，三种典型访存行为对实际总线流量与算术强度的影响如下图所示。

![流式合并冷读、写分配额外回读与大步长跨行访问在 64 字节缓存行粒度下造成的总线流量膨胀及算术强度折损对比。](fig/traffic_inflation.svg){width=90%}

在理想流式合并访问下，程序连续读取数组 $A$ 与 $B$ 的相邻元素，并采用绕过缓存的流式直写指令（non-temporal store）写出 $C$，每条 $64\text{ B}$ 缓存行承载的 $8$ 个双精度元素被全部消费，单次加法均摊流量达到理论下界 $Q_{\min} = 24\text{ B}$，算术强度为 $1 / 24 \approx 0.042\text{ FLOP/B}$。若采用常规写回缓存的普通存储指令，当写入 $c_i$ 发生写缺失时，缓存控制器按照写分配（write-allocate）协议必须先从主存把目标地址所在的旧 $64\text{ B}$ 缓存行回读入片上，修改后再在后续替换时刷回主存，单元素均摊流量随即膨胀至 $32\text{ B}$，实测算术强度跌至 $1 / 32 \approx 0.031\text{ FLOP/B}$。倘若代码按 $8$ 个元素的跨步跳跃访问数组，每次跨总线搬入整条 $64\text{ B}$ 缓存行却仅消费其中 $8\text{ B}$（见 5.2.1），加上工作集溢出缓存引发的容量缺失与冲突缺失反复换入，实际物理流量 $Q_{\text{actual}}$ 会比 $Q_{\min}$ 膨胀 $8$ 倍乃至数十倍。因此，利用 5.2.2 的硬件计数器定位瓶颈时，必须以浮点运算总数除以内存控制器实测读写字节数 $Q_{\text{actual}}$ 来计算真实算术强度。

为了直观揭示硬件演进对算子瓶颈的塑造作用，下面选取 16 核双精度通用服务器处理器与 NVIDIA H100 SXM 人工智能加速器开展双平台定量对照。第一台 16 核 CPU 主频为 $3.0\text{ GHz}$，每核每周期可并发发射两条 $512$ 位宽的单指令多数据流（single instruction, multiple data，简称 SIMD，即单条指令同时对向量寄存器内的一组打包数据元素执行相同运算，见 3.2.6）双精度 FMA 指令；每条指令处理 $8$ 个 $8\text{ B}$ 的 FP64 元素并完成 $16\text{ FLOP}$，单核每周期峰值达 $32\text{ FLOP}$，16 核整机峰值算力为 $P_{\text{peak,CPU}} = 16 \times 3.0 \times 32 = 1536\text{ GFLOP/s} \approx 1.54\text{ TFLOP/s}$；配套第五代双倍数据率同步动态随机存取存储器（double data rate 5 synchronous dynamic random-access memory，简称 DDR5 DRAM）可持续带宽为 $B_{\text{peak,CPU}} = 100\text{ GB/s}$，对应平衡拐点 $I^*_{\text{CPU}} = 1536 / 100 = 15.36\text{ FLOP/B}$。第二台 H100 SXM GPU 集成了专用于二维小矩阵乘加的张量核心（Tensor Core），在单条硬件指令周期内直接对半精度矩阵块完成乘加并累加至单精度浮点数（32-bit floating-point，简称 FP32）寄存器；在脑浮点半精度（brain floating-point 16-bit，简称 BF16，保留与 FP32 相同的 $8$ 位指数以防数值溢出、尾数缩至 $7$ 位，单元素占 $2\text{ B}$）稠密模式下，整卡峰值算力高达 $P_{\text{peak,GPU}} = 989\text{ TFLOP/s} = 989000\text{ GFLOP/s}$，配套堆叠式第三代高带宽存储器（high bandwidth memory 3，简称 HBM3，见 3.4.2）带宽达 $B_{\text{peak,GPU}} = 3.35\text{ TB/s} = 3350\text{ GB/s}$，平衡拐点高达 $I^*_{\text{GPU}} = 989000 / 3350 \approx 295.2\text{ FLOP/B}$。典型数值线性代数算子在两套平台上的算术强度迁移轨迹如下图所示，定量核算结果汇总于下表。

![向量加法、稀疏矩阵向量乘、稠密矩阵向量乘与稠密矩阵乘随数据复用度提升在双平台屋顶线上向右迁移的定量落点。](fig/kernel_migration.svg){width=90%}

| 算子与数据精度 | 总运算量 $W$ | 理想最小访存 $Q_{\min}$ | 算术强度 $I$（FLOP/B） | 平台屋顶上限 | 占峰值比与受限区间 |
| --- | --- | --- | --- | --- | --- |
| FP64 向量加法（流式直写） | $n$ | $24 n$ | $1 / 24 \approx 0.042$ | CPU 4.17 GFLOP/s | 0.27%（深度带宽受限） |
| FP64 稀疏矩阵向量乘 SpMV | $2 \cdot \text{nnz}$ | $\approx 12 \cdot \text{nnz}$ | $1 / 6 \approx 0.167$ | CPU 16.7 GFLOP/s | 1.09%（深度带宽受限） |
| BF16 稠密矩阵向量乘 GEMV（$4096^2$） | $2 n^2$ | $2 n^2 + 4 n$ | $\approx 1.00$ | H100 3.35 TFLOP/s | 0.34%（深度带宽受限） |
| BF16 瘦高矩阵乘（$n=4096, B=64$） | $2 n^2 B$ | $2 n^2 + 4 n B$ | $\approx 62.1$ | H100 208 TFLOP/s | 21.0%（带宽受限） |
| FP64 方阵乘法 GEMM（$n=2048$） | $2 n^3$ | $24 n^2$ | $n / 12 \approx 170.7$ | CPU 1.54 TFLOP/s | 100%（算力受限） |
| BF16 方阵乘法 GEMM（$n=4096$） | $2 n^3$ | $6 n^2$ | $n / 3 \approx 1365.3$ | H100 989 TFLOP/s | 100%（算力受限） |

对比表中四类基础内核可以清晰看到数据复用阶次如何决定硬件利用率。第一类逐元素流式算子（向量加法以及神经网络中未融合的激活函数与层归一化）完全没有跨元素复用，在 CPU 上上限仅为 4.17 GFLOP/s，不足整机峰值的千分之三。第二类采用压缩稀疏行（compressed sparse row，简称 CSR）格式存储的稀疏矩阵向量乘（sparse matrix-vector multiplication，简称 SpMV），每处理一个非零元执行 $2\text{ FLOP}$ 乘加，却至少需读取 $8\text{ B}$ 非零双精度值与 $4\text{ B}$ 整型列索引（合计 $12\text{ B}$，尚未计入右端向量的随机间接缓存缺失），理想强度仅约 $0.167\text{ FLOP/B}$，长期困于左斜坡底部。第三类通用矩阵向量乘（general matrix-vector multiplication，简称 GEMV，计算 $y = A x$，$A \in \mathbb{R}^{n \times n}$）共执行 $2 n^2\text{ FLOP}$，但庞大的权重矩阵 $A$（BF16 下占 $2 n^2\text{ B}$）每个元素从显存搬入后仅与向量元素相乘一次，算术强度恒约 $1.0\text{ FLOP/B}$，在 H100 上封顶于 3.35 TFLOP/s，仅兑现峰值算力的 0.34%；当把 $B = 64$ 个输入向量拼成瘦高矩阵同步相乘时，单次权重读取被 $64$ 列共享，算术强度随即右移至 $62.1\text{ FLOP/B}$，屋顶上限跃升至 208 TFLOP/s。第四类通用稠密矩阵乘（general matrix-matrix multiplication，简称 GEMM，计算 $C = A B + C$）对 $3 n^2$ 个矩阵元素执行 $2 n^3\text{ FLOP}$，理想复用下算术强度随矩阵维数 $n$ 线性增长（FP64 为 $n / 12$，BF16 为 $n / 3$），当 $n$ 达到数千时远超两平台平衡拐点而稳居算力平顶区。下面的函数 `roofline_bound` 给出了经典屋顶线吞吐上界与瓶颈区间的计算实现。

```python
def roofline_bound(work_flops: float, traffic_bytes: float,
                   peak_gflops: float, peak_bw_gbps: float) -> dict[str, float | str]:
    """计算给定工作量与实际访存字节下的计算强度、平衡点与经典屋顶线吞吐上界。"""
    intensity = work_flops / traffic_bytes
    ridge_point = peak_gflops / peak_bw_gbps
    attainable = min(peak_gflops, intensity * peak_bw_gbps)
    regime = "memory_bound" if intensity < ridge_point else "compute_bound"
    return {"intensity": intensity, "ridge_point": ridge_point,
            "attainable_gflops": attainable,
            "peak_fraction": attainable / peak_gflops, "regime": regime}
```

## Roofline 扩展与带宽平衡设计

未经底层调优的朴素代码即便算术强度早已越过平衡拐点，实测吞吐率仍经常悬停在理论算力平顶下方一至三个数量级。为了精确定位这类实现落差，Samuel Williams 等人在顶层屋顶下方引入了多层性能子天花板（performance ceilings），每一道水平子顶或倾斜子坡分别对应代码未能激活某项微架构并行机制或合并访存机制时的次级物理上限。

以前述 16 核 $3.0\text{ GHz}$ 双精度服务器为例，算力平顶下方依次横亘着四道算力阶梯，如下图所示。

![16 核双精度处理器上缺失多累加器展开、向量化指令或多核线程时逐级压低算力上限的四层内部子天花板。](fig/compute_ceilings.svg){width=90%}

最底层是单线程单累加器标量循环 `s += a[i] * b[i]`，由于下一次乘加依赖上一次写回累加器 `s` 的结果，而乱序处理器浮点乘加单元的流水线延迟通常为 $4$ 拍（见 3.2.5），每 $4$ 拍仅能推进 $1$ 次乘加（$2\text{ FLOP}$），单核吞吐被压在 $3.0 \times (2 / 4) = 1.5\text{ GFLOP/s}$。第二层是展开循环以激活指令级并行（instruction-level parallelism，简称 ILP，即单核在同一周期内重叠执行多条无依赖指令）与 FMA 指令；由 5.2.1 利特尔定律，填满延迟 $4$ 拍、每拍双发射的流水线需维护 $8$ 个独立累加器，单核标量上限升至 $12\text{ GFLOP/s}$。第三层是启用 $512$ 位宽 8 路双精度 SIMD 向量指令（见 3.2.6），单核上限再升 $8$ 倍至 $96\text{ GFLOP/s}$。第四层是分摊至 $16$ 颗物理核心并行（见 5.1.1），抵达 $1536\text{ GFLOP/s}$ 整机平顶。在 H100 上同样如此，989 TFLOP/s 专属于半精度张量核心指令，退回常规 FP32 向量单元即跌至 67 TFLOP/s。左侧带宽斜坡下方亦有三道折损子斜坡，包括跨步非对齐读取造成的缓存行有效载荷折损（步长 $8$ 时有效带宽跌至 12.5 GB/s）、单核缺失状态保持寄存器（miss status holding register，简称 MSHR，用于追踪并发未完成缓存缺失请求，见 3.3.2）并发度不足，以及多插槽非统一内存访问（non-uniform memory access，简称 NUMA，即跨插槽访问远端内存受限于窄互连链路）引发的带宽折损。

从算术核心向外纵观存储与互连层次，数据依次流经片上静态随机存取存储器（static random-access memory，简称 SRAM，含 CPU 一级缓存（level-1 cache，简称 L1）与加速器可编程共享内存）、片上二级缓存（level-2 cache，简称 L2）、片外主存或显存，直至高速外设组件互连标准（Peripheral Component Interconnect Express，简称 PCIe）总线与跨节点远程直接内存访问（remote direct memory access，简称 RDMA）网络。Aleksandar Ilic 等人与劳伦斯伯克利国家实验室提出的分层屋顶线模型（Hierarchical Roofline）[^523-hierarchical-roofline]将各级通道斜坡叠加在同一双对数图上。同一核函数单次运行的工作量 $W$ 与吞吐率 $P$ 固定，但在各边界 $k \in \{\text{SRAM}, \text{L2}, \text{HBM}, \text{PCIe}\}$ 处分别产生实测流量 $Q_k$ 与专属强度 $I_k = W / Q_k$，投影为同高度的一串落点 $(I_k, P)$，联合吞吐上界为

$$P_{\text{att}} \le \min\!\left(\min_{m} P_m,\; \min_{k} \left(I_k \times B_k\right)\right)$$

最贴近对应斜坡或水平顶线的层级即为制约核函数的最紧瓶颈。例如算子若每次经 PCIe 5.0 x16（$64\text{ GB/s}$）从主机拷入数据，H100 相对 PCIe 的拐点高达 $989000 / 64 \approx 15453\text{ FLOP/B}$，即便片内 $I_{\text{HBM}} = 400\text{ FLOP/B}$，只要 $I_{\text{PCIe}} = 100\text{ FLOP/B}$，总吞吐仍被限制在 $6.4\text{ TFLOP/s}$。下面的函数 `hierarchical_roofline` 实现了多级约束下的瓶颈自动归因。

```python
def hierarchical_roofline(
    work_flops: float, level_bytes: dict[str, float],
    level_bw_gbps: dict[str, float], compute_ceilings_gflops: dict[str, float],
) -> dict[str, float | str | dict[str, float]]:
    """在多级存储带宽与多层算力天花板叠加下定位最紧性能上界与瓶颈层级。"""
    candidates: dict[str, float] = {}
    intensities: dict[str, float] = {}
    for lvl, q_bytes in level_bytes.items():
        intensities[lvl] = work_flops / q_bytes
        candidates[f"bw_{lvl}"] = intensities[lvl] * level_bw_gbps[lvl]
    for cname, c_peak in compute_ceilings_gflops.items():
        candidates[f"compute_{cname}"] = c_peak
    bottleneck = min(candidates, key=lambda k: candidates[k])
    return {"bottleneck": bottleneck, "attainable_gflops": candidates[bottleneck],
            "intensities": intensities, "ceilings_gflops": candidates}
```

平衡拐点 $I^*$ 的剧增折射出微架构与“内存墙”的长期博弈。大型机时代，Gene Amdahl 总结出平衡系统经验法则[^523-amdahl-rules]，主张每 $1$ 每秒百万条指令（million instructions per second，简称 MIPS）处理速率配 $1\text{ MB}$ 主存与 $1\text{ Mbit/s}$ 输入输出带宽，早期向量超算更维持 $I^* \approx 0.125$ 至 $0.5\text{ FLOP/B}$。此后四十年间，二维矩阵阵列令芯片算力指数跃升，而封装引脚密度与功耗限制了片外带宽增速，使平衡拐点升至多核 CPU 的十余 $\text{FLOP/B}$ 与半精度加速器的近三百 $\text{FLOP/B}$。多级带宽斜坡与矩阵分块跨越机制如下图所示。

![加速器片上共享内存、二级缓存、高带宽显存与外设总线的四级带宽斜坡及矩阵分块两级嵌套跨越机制。](fig/hierarchical_slopes.svg){width=90%}

考察输出块常驻片上（output-stationary）的 $b \times b$ 分块矩阵乘（见 3.3.1 与 7.4.1），设单元素占 $s$ 字节。计算输出子块 $C_{i,j}$ 时将其累加器驻留片上，每步内积从下级存储读入 $A_{i,k}$ 与 $B_{k,j}$ 两块共 $Q_{\text{step}} = 2 s b^2$ 字节（当 $n \gg b$ 时 $C_{i,j}$ 首尾读写的 $2 s b^2$ 字节被 $n / b$ 步摊薄可略），在片上执行 $W_{\text{step}} = 2 b^3\text{ FLOP}$，实际算术强度为 $I(b) = b / s$。令 $I(b) \ge I^*$，即得最小块宽 $b_{\min}$ 与驻留 $A, B, C$ 三块的最小片上容量 $M_{\min}$

$$b_{\min} = \left\lceil s \cdot I^* \right\rceil = \left\lceil s \cdot \frac{P_{\text{peak}}}{B_{\text{peak}}} \right\rceil, \qquad M_{\min} = 3 s b_{\min}^2 \approx 3 s^3 (I^*)^2$$

平衡拐点 $I^*$ 每增大 $10$ 倍，所需片上缓存容量便按平方律膨胀 $100$ 倍。在 16 核 FP64 服务器上，$s = 8\text{ B}$、$I^* = 15.36$，解得 $b_{\min} = 123$（常取 $b = 128$，三块占 $384\text{ KiB}$），恰好装入单核 L2 缓存（$512\text{ KiB}$ 至 $1\text{ MiB}$），配合寄存器微核两级分块即可触顶。在 H100 上，$s = 2\text{ B}$、$I^*_{\text{HBM}} = 295.2$，单级直跨 HBM3 拐点需 $b_{\min} = 591$、三块占 $2.10\text{ MB}$，远超单个流多处理器（streaming multiprocessor，简称 SM，即 GPU 独立调度与共享内存核心单元，见 5.3.1）仅 $228\text{ KiB}$ 的片上 SRAM 上限。算子库分两级嵌套化解该矛盾，先相对带宽 $12\text{ TB/s}$ 的 L2（$I^*_{\text{L2}} \approx 82.4$）取单 SM 块宽 $b_{\min,\text{L2}} = 165$（三块占 $159.5\text{ KiB} < 228\text{ KiB}$）跨过 L2 拐点，再协同相邻 SM 在全芯片共享的 $50\text{ MB}$ L2 中跨核复用输入条带，使等效宏块超过 $600$ 而越过 HBM3 拐点（见 7.4.1）。下面的函数 `min_gemm_tile_size` 给出了最小块宽与片上容量的推导实现。

```python
def min_gemm_tile_size(peak_gflops: float, peak_bw_gbps: float,
                       elem_bytes: int, num_tiles: int = 3) -> dict[str, float]:
    """推导固定输出块的分块矩阵乘越过硬件平衡点所需的最小块宽与片上驻留容量。"""
    ridge_point = peak_gflops / peak_bw_gbps
    b_min = math.ceil(elem_bytes * ridge_point)
    sram_bytes = float(num_tiles * elem_bytes * b_min * b_min)
    return {"ridge_point": ridge_point, "b_min": float(b_min), "sram_bytes": sram_bytes}
```

## 模型的参数量、运算量与访存量

掌握了稠密矩阵乘的算术强度标尺后，便可对当代智算系统的主力负载，即标准稠密解码器神经网络（稠密 Transformer 架构），开展白盒资源核算。在数学本质上，该模型是由一组维度规整的稠密矩阵乘法与少量逐元素算子按层串联而成的流水线。

此处采用与第 8 章一致的结构与批次符号。输入文本切分为离散词元（token）；设单步输入含批大小 $B$ 条序列、每条长 $S$ 个词元，单步全局词元数为 $T = D_{\text{step}} = B S$（全程累计训练词元数记为 $D$）。首部形状为 $V \times d$（词表规模 $V$、隐藏维度 $d$）的词嵌入表将各词元映射为 $d$ 维向量，拼成激活矩阵 $X \in \mathbb{R}^{T \times d}$。主干顺序堆叠 $L$ 个相同解码器层，尾部乘输出词表矩阵（$d \times V$，以下按共享词嵌入权重的基准口径推导，独立输出头仅多一份 $V d$）生成词表分布。

单层解码器串联多头自注意力与前馈网络两个子层。自注意力先用 $W_Q, W_K, W_V$ 将 $X$ 线性映射为查询（$Q$）、键（$K$）、值（$V$）；标准多头注意力三矩阵均为 $d \times d$，而采用分组查询注意力（grouped-query attention，简称 GQA，让多个查询头共享一组键值头以压缩推理缓存）时，记键值头与查询头数之比为 $g \in (0, 1]$，则 $W_K, W_V$ 缩为 $d \times g d$。随后在每条长 $S$ 的序列内（分 $h$ 个头，单头宽 $d_h = d / h$）执行相似度矩阵乘 $Q_i K_i^\top$ 与加权聚合矩阵乘 $A_i V_i$，再乘输出投影矩阵 $W_O \in \mathbb{R}^{d \times d}$。前馈网络（feed-forward network，简称 FFN）逐词元将特征维扩展至 $d_{\text{ff}}$ 再投回 $d$；经典双矩阵结构取 $d_{\text{ff}} = 4 d$（参数量 $8 d^2$），主流门控线性单元前馈结构（Swish-gated linear unit，简称 SwiGLU，以并行门控分支与上投影分支逐元素相乘后再降维）含三张 $d \times d_{\text{ff}}$ 级矩阵并取 $d_{\text{ff}} \approx \frac{8}{3} d$，单层参数同样为 $3 d d_{\text{ff}} \approx 8 d^2$。层归一化仅含一维缩放向量可略去，整网总参数量 $N$ 为

$$N = L \left((2 + 2 g) d^2 + 3 d d_{\text{ff}}\right) + V d \approx 12 L d^2 + V d$$

由矩阵内积计数可直接导出前反向工作量及 $6 N D$ 训练法则[^523-kaplan-chinchilla]。对含 $N_{\text{mat}} = d_{\text{in}} d_{\text{out}}$ 个权重的线性层 $Y = X W$（$X \in \mathbb{R}^{T \times d_{\text{in}}}$），前向计算 $T \cdot d_{\text{out}}$ 个长 $d_{\text{in}}$ 的内积共耗 $2 T N_{\text{mat}}\text{ FLOP}$，即每参数每词元前向贡献 $2\text{ FLOP}$（首部嵌入查表无浮点运算，尾部词表投影耗 $2 T V d\text{ FLOP}$，全网线性层前向共 $2 N T\text{ FLOP}$）。反向传播依链式法则由输出梯度 $\nabla_Y$ 执行两次矩阵乘，分别求输入激活梯度 $\nabla_X = \nabla_Y W^\top$（$2 T N_{\text{mat}}\text{ FLOP}$）与权重梯度 $\nabla_W = X^\top \nabla_Y$（$2 T N_{\text{mat}}\text{ FLOP}$），每参数每词元反向贡献 $4\text{ FLOP}$。前向 $2\text{ FLOP}$ 加反向 $4\text{ FLOP}$ 得单词元每参数 $6\text{ FLOP}$，累计训练 $D$ 个词元的线性主干总运算量即为 $C_{\text{linear}} \approx 6 N D$。

自注意力内部的序列交互 $Q_i K_i^\top$ 与 $A_i V_i$ 不含权重参数，单序列单头前向各耗 $2 S^2 d_h\text{ FLOP}$，对 $h$ 头、$B$ 序列及 $L$ 层求和得全矩阵前向运算量 $4 L B S^2 d$（若利用因果下三角掩码跳过上三角零区则折半为 $2 L B S^2 d$），加上两倍反向梯度矩阵乘（$8 L B S^2 d$），单步完整最小模型运算量为

$$W_{\text{train,step}} = 6 N (B S) + 12 L B S^2 d$$

注意力二次项与非嵌入主干线性项 $72 L B S d^2$ 之比为 $S / (6 d)$（因果折半口径为 $S / (12 d)$）。常规短序列（$S = 2048$，$d = 4096$ 至 $8192$）下该比值仅占 $4\%$ 至 $8\%$，$6 N D$ 近似高度准确；当长上下文训练推至 $S = 65536, d = 4096$ 时，$S / (6 d) \approx 267\%$，二次注意力反超全部线性层主导总算力。将这套运算账本投射到加速器的混合精度屋顶线上，会触发算子落点与硬件顶线的双重跳变，并在训练、预填充与逐词元解码间拉开显著分野，如下图所示。

![半精度降位宽与张量核心引发的算术强度右移及算力平顶跃升双重效应，以及神经网络预填充与键值缓存解码的模态分野。](fig/precision_and_modes.svg){width=90%}

在模型训练阶段，现代混合精度训练（详见 8.1.4）将前向权重、激活与反向梯度由 FP32（$4\text{ B}$）降为 BF16（$2\text{ B}$）参与矩阵乘法。这一精度转换在屋顶线上产生双重放大效应，一方面数据位宽减半使相同维度矩阵乘法的显存流量 $Q$ 缩减一半，算子自身的算术强度 $I = W / Q$ 向右翻倍；另一方面硬件执行路径从 FP32 向量单元（峰值 67 TFLOP/s，平衡拐点 $20\text{ FLOP/B}$）切换至 BF16 张量核心（峰值 989 TFLOP/s，平衡拐点 $295.2\text{ FLOP/B}$），算力天花板一举抬高近 $15$ 倍。由于训练单步的全局词元数 $T = B S$ 通常高达数千乃至数百万，线性层矩阵乘的算术强度远超 $295.2\text{ FLOP/B}$，稳居新算力平顶区。但在静态显存开销上，为避免学习率乘梯度的微小更新量在累加到仅有 $7$ 位尾数的 BF16 权重时因指数对齐舍入而下溢归零，自适应矩估计优化器（adaptive moment estimation，简称 Adam）必须为每个参数额外维护一份 FP32 主权重副本（$4\text{ B}$）、一份 FP32 一阶动量均值（$4\text{ B}$）与一份 FP32 二阶梯度方差（$4\text{ B}$），加上前向 BF16 权重（$2\text{ B}$）与反向 BF16 梯度（$2\text{ B}$），每参数静态显存占用固定为 $2 + 2 + 4 + 4 + 4 = 16\text{ B}$（例如 $70$ 亿参数模型仅静态状态即占 $112\text{ GB}$，超出单张 $80\text{ GB}$ 加速卡容量）。与此同时，反向计算权重梯度 $\nabla_W = X^\top \nabla_Y$ 要求保留全部 $L$ 层的前向中间激活张量，导致动态激活显存随 $L B S d$ 急剧增长。激活重计算（activation recomputation）技术在前向传播时仅保留每层入口处的轻量输入激活而主动丢弃层内大体积中间张量，待反向传播回退至该层时再临时重跑一遍该层前向计算以恢复中间值，代价是单步实际硬件执行的浮点运算量由 $6 N D_{\text{step}}$ 膨胀三分之一至约 $8 N D_{\text{step}}$。

转入自回归部署推理后，梯度与优化器状态全部卸除，显存仅需驻留 $2 N$ 字节的 BF16 只读权重，但生成过程分裂为屋顶线定位截然相反的两个阶段。第一阶段为预填充（prefill），用户提交的整段提示词序列（长 $S_{\text{prompt}}$，$B$ 条并发请求共 $T = B S_{\text{prompt}}$ 个词元）一次性并行送入各层，每层 $2 N_{\text{layer}}$ 字节权重从 HBM3 读入一次即可服务全部 $T$ 个词元，线性主干算术强度约为 $I_{\text{prefill}} \approx B S_{\text{prompt}}\text{ FLOP/B}$；哪怕单请求输入 $S_{\text{prompt}} = 1024$ 个词元，算术强度也已超过 $900\text{ FLOP/B}$，与训练阶段一同稳居 H100 的算力平顶区。第二阶段为逐词元解码（decode），受自回归因果生成依赖制约，每条请求每步只能根据上一词元生成 $1$ 个新词元（单步输入词元数骤降至 $T = B$）；为避免每生成一个新词元都将此前 $S$ 个历史词元重新送入网络投影，推理引擎将全部 $L$ 层历史 $S$ 个位置的键向量与值向量持久驻留在显存中构成键值缓存（key-value cache，简称 KV 缓存，精细分页管理见 8.2.2），其显存占用与每步必读字节量为

$$Q_{\text{KV}} = 2 \times L \times B \times S \times (g d) \times 2 = 4 g L B S d\;\text{B}$$

以 $L = 32$、$d = 4096$、$d_{\text{ff}} = 11008$、$V = 32000$ 的 $66$ 亿参数模型在上下文长度 $S = 4096$ 下执行解码为例，批处理对线性权重访存与 KV 缓存访存呈现显著的不对称效应。在线性层部分，每步读取 $2 N$ 字节共享权重执行 $2 B N\text{ FLOP}$，子模块算术强度为 $I_{\text{linear}} = B\text{ FLOP/B}$；单请求解码（$B = 1$）时强度仅为 $1.0\text{ FLOP/B}$，吞吐被 HBM3 斜坡限制在 3.35 TFLOP/s，而将并发请求凑批至 $B = 64$ 时，权重复用使 $I_{\text{linear}}$ 同步提升 $64$ 倍至 $64\text{ FLOP/B}$。然而在读取历史 KV 缓存计算注意力得分的部分，批内每条用户请求各自拥有完全独立的历史对话上下文，无法跨请求共享缓存，每步必须从显存完整读出 $4 g L B S d$ 字节的 KV 缓存以完成 $4 L B S d\text{ FLOP}$ 的查询键值内积与加权求和，该子模块的算术强度恒为

$$I_{\text{KV}} = \frac{4 L B S d}{4 g L B S d} = \frac{1}{g}\;\text{FLOP/B}$$

批大小 $B$ 在分子与分母中被彻底约去。在标准多头注意力（$g = 1$）下，无论批大小增加到多少，KV 缓存注意力的算术强度始终钉在 $1.0\text{ FLOP/B}$，直接把 $B = 64, S = 4096$ 解码步的整网综合算术强度从 $64\text{ FLOP/B}$ 拽回 $6.5\text{ FLOP/B}$ 的深度带宽受限区；采用 8 倍共享的分组查询注意力（$g = 0.125$）将缓存搬运量压缩至八分之一，方可将 $I_{\text{KV}}$ 抬升至 $8.0\text{ FLOP/B}$ 并缓解长上下文解码的显存带宽瓶颈。下面的函数 `transformer_accounting` 与 `decode_step_intensity` 分别给出了训练预填充与逐词元解码阶段的定量核算实现。

```python
def transformer_accounting(
    n_layers: int, d_model: int, d_ff: int, vocab_size: int,
    batch_size: int, seq_len: int, ffn_matrices: int = 3,
    kv_group_ratio: float = 1.0, causal_half: bool = False, weight_bytes: int = 2,
) -> dict[str, float]:
    """核算稠密解码器模型的参数量、单步前反向浮点运算量、混合精度静态显存与预填充强度。"""
    attn_params = (2.0 + 2.0 * kv_group_ratio) * d_model * d_model
    non_emb_params = n_layers * (attn_params + float(ffn_matrices * d_model * d_ff))
    total_params = non_emb_params + float(vocab_size * d_model)
    tokens = float(batch_size * seq_len)
    fwd_linear = 2.0 * total_params * tokens
    fwd_attn = (2.0 if causal_half else 4.0) * n_layers * batch_size * (seq_len ** 2) * d_model
    fwd_total = fwd_linear + fwd_attn
    prefill_bytes = weight_bytes * (total_params + 2.0 * tokens * d_model)
    return {"non_emb_params": non_emb_params, "total_params": total_params,
            "fwd_linear_flops": fwd_linear, "fwd_attn_flops": fwd_attn,
            "train_model_flops": 3.0 * fwd_total, "train_recompute_flops": 4.0 * fwd_total,
            "state_mem_bytes": 16.0 * total_params,
            "prefill_intensity": fwd_total / prefill_bytes}


def decode_step_intensity(
    n_layers: int, d_model: int, d_ff: int, vocab_size: int,
    batch_size: int, context_len: int, ffn_matrices: int = 3,
    kv_group_ratio: float = 1.0, weight_bytes: int = 2,
) -> dict[str, float]:
    """核算自回归逐词元解码单步的权重访存、键值缓存访存及各子模块计算强度。"""
    attn_params = (2.0 + 2.0 * kv_group_ratio) * d_model * d_model
    total_params = n_layers * (attn_params + float(ffn_matrices * d_model * d_ff)) + vocab_size * d_model
    linear_flops = 2.0 * total_params * batch_size
    attn_flops = 4.0 * n_layers * batch_size * context_len * d_model
    weight_traffic = float(weight_bytes * total_params)
    kv_traffic = 2.0 * n_layers * batch_size * context_len * (d_model * kv_group_ratio) * weight_bytes
    return {"kv_cache_bytes": kv_traffic,
            "linear_intensity": linear_flops / weight_traffic,
            "kv_attn_intensity": attn_flops / kv_traffic,
            "total_intensity": (linear_flops + attn_flops) / (weight_traffic + kv_traffic)}
```

## 算力利用率与训练成本

当单卡上的模型层扩展为运行在数千张加速卡上的分布式预训练任务时，单个矩阵乘核函数的屋顶线效率还会进一步受到未融合逐元素访存算子、激活重计算额外开销、流水线并行气泡以及跨节点集合通信暴露时间（见 5.2.2 与 8.1.1）的综合折损。为了建立不受底层重计算实现策略干扰的跨系统客观效率基准，Aakanksha Chowdhery 等人在 PaLM 大模型研究中正式确立了模型算力利用率（model FLOPs utilization，简称 MFU）指标[^523-palm-mfu]，以严格区分于传统的硬件算力利用率（hardware FLOPs utilization，简称 HFU）。

设分布式训练集群共投入 $M$ 张同构加速卡，单卡在目标训练精度下的标称峰值算力为 $P_{\text{peak}}$，完成一个全局批次 $D_{\text{step}}$ 个词元端到端前反向更新的实测稳态墙钟耗时为 $t_{\text{step}}$。记完成该步更新在数学算法上必需的理论最小浮点运算量为 $W_{\text{model}}$（常规短序列口径取 $6 N D_{\text{step}}$，长上下文口径补入 $12 L B S^2 d$，严禁计入任何为节省显存而重复执行的重计算开销），记底层张量核心等算术硬件在该步内实际物理执行的总浮点运算量为 $W_{\text{hw}}$（开启全量激活重计算时多跑一遍前向传播，故 $W_{\text{hw}} \approx \frac{4}{3} W_{\text{model}} \approx 8 N D_{\text{step}}$），则两类算力利用率分别定义为

$$\text{MFU} = \frac{W_{\text{model}}}{M \cdot P_{\text{peak}} \cdot t_{\text{step}}}, \qquad \text{HFU} = \frac{W_{\text{hw}}}{M \cdot P_{\text{peak}} \cdot t_{\text{step}}}$$

两套口径的物理分野极其鲜明。HFU 度量的是算术硬件在采样周期内的物理繁忙程度，而 MFU 度量的是集群标称峰值算力真正转化为模型训练有效推进速率的比例，在给定模型与上下文长度下与实际训练词元吞吐率 $D_{\text{step}} / t_{\text{step}}$ 严格成正比。倘若在显存尚有富余时盲目开启全量激活重计算，额外插入的高算术强度前向矩阵乘会让单步墙钟耗时 $t_{\text{step}}$ 拉长约 $25\%$，同时硬件实际运算量 $W_{\text{hw}}$ 增加 $33.3\%$；代入上式可知，真实训练速度与 MFU 实质下跌了 $20\%$，而剖析器报告的 HFU 反而逆势虚增了 $6.7\%$。唯有当激活重计算省下的动态显存成功换取了更大的微批次以越过矩阵乘平衡拐点，或者消除了高昂的跨节点张量切分通信、从而令单步每词元墙钟耗时实现净缩短时，重计算才真正提升了 MFU。经过深度通信重叠与算子融合优化的工业级分布式训练系统（详见 8.1.3），在数千张 H100 规模集群上的稳态实测 MFU 通常介于 $35\%$ 至 $50\%$ 之间。单卡峰值算力拆解与千卡集群训练预算闭环如下图所示。

![单卡标称峰值算力的模型有效利用率与硬件利用率拆解口径，以及 700 亿参数模型千卡预训练的卡时、工期与成本核算链路。](fig/mfu_cost_closure.svg){width=90%}

依靠单步剖析或小规模试跑测得的稳态 MFU，系统架构师便可在立项阶段精确推算大规模预训练的集群工期、供电容量与资金预算。由全程总有效模型运算量 $C = 6 N D$ 与单卡实际兑现的有效推进算力 $P_{\text{eff}} = P_{\text{peak}} \cdot \text{MFU}$，可直接求得全程所需的总加速卡时（GPU-hours，定义为单张加速卡满载连续运行 $3600$ 秒所提供的算力工时）以及投入 $M$ 张加速卡连续训练的理论墙钟天数 $T_{\text{days}}$

$$\text{GPU-hours} = \frac{6 N D}{3600 \cdot P_{\text{peak}} \cdot \text{MFU}}, \qquad T_{\text{days}} = \frac{\text{GPU-hours}}{24 \cdot M}$$

在机房基础设施供电与财务预算侧，一台标准的 8 卡 H100 SXM 智算服务器除 8 颗加速卡芯片本体（单卡热设计功耗 $0.70\text{ kW}$）外，还搭载了双路主控 CPU、大容量主存、8 张高速 RDMA 网卡、片间高速交换芯片与散热风扇组，整机满载信息技术设备（information technology，简称 IT）电功率分摊到每张加速卡上约为 $P_{\text{IT}} \approx 1.05\text{ kW}$。在此基础上乘以数据中心电能使用效率（power usage effectiveness，简称 PUE，定义为机房变压器总输入电功率与机房内 IT 计算设备输入电功率之比，先进液冷机房约为 $1.15$ 至 $1.25$，传统风冷机房约为 $1.30$ 至 $1.50$），即可折算出整场训练消耗的机房总电能 $E_{\text{total}}$（单位为兆瓦时 $\text{MWh}$，千兆瓦时记为 $\text{GWh}$）以及按商业云每卡时单价 $p_{\text{gpu-h}}$ 核算的算力租赁总成本 $C_{\text{rent}}$

$$E_{\text{total}}\;(\text{MWh}) = \frac{\text{GPU-hours} \times P_{\text{IT}}\;(\text{kW}) \times \text{PUE}}{1000}, \qquad C_{\text{rent}} = \text{GPU-hours} \times p_{\text{gpu-h}}$$

考察在 $M = 8192$ 张 H100 SXM 集群上使用 $D = 15 \times 10^{12}$（$15$ 万亿）词元预训练一个 $N = 70 \times 10^9$（$700$ 亿）参数稠密语言模型的真实工程账本。全程模型总有效运算量为 $C = 6 \times 7.0 \times 10^{10} \times 1.5 \times 10^{13} = 6.30 \times 10^{24}\text{ FLOP}$。设全局批次词元数取 $D_{\text{step}} = 16777216$（即 $16\text{M}$ 词元）、实测单步耗时 $t_{\text{step}} = 2.161\text{ s}$，则单卡兑现的有效模型算力为 $395.6\text{ TFLOP/s}$，对应 $\text{MFU} = 40.0\%$（若开启全量激活重计算则对应 $\text{HFU} = 53.3\%$）。完成全部训练共需 $4.424 \times 10^6$ 卡时（约 $442$ 万卡时），在 $8192$ 卡集群上不间断满载运行的墙钟工期为 $22.50$ 天（实际生产还需预留约一成的故障恢复与检查点读写裕度）；按单卡分摊整机功率 $P_{\text{IT}} = 1.05\text{ kW}$、液冷机房 $\text{PUE} = 1.25$ 核算，集群运行期间机房持续总输入电功率达 $8192 \times 1.05 \times 1.25 / 1000 \approx 10.75\text{ MW}$，累计消耗工业电能约 $5806\text{ MWh} \approx 5.81\text{ GWh}$；按每卡时 $2.50$ 美元市场单价估算，直接算力租赁成本约为 $1106$ 万美元。倘若性能工程团队通过后续章节讲授的算子融合与通信掩盖优化将集群 MFU 从 $40.0\%$ 提升至 $50.0\%$，总消耗卡时立即下降至 $353.9$ 万卡时，单次训练即可直接节省 $88.5$ 万卡时、缩短 $4.5$ 天研发周期并节约超过 $221$ 万美元算力开支。下面的函数 `training_cost_accounting` 给出了上述端到端指标的闭环核算实现。

```python
def training_cost_accounting(
    total_params: float, total_tokens: float, step_tokens: int, step_time_s: float,
    num_gpus: int, peak_tflops: float = 989.0, recompute_ratio: float = 4.0 / 3.0,
    it_kw_per_gpu: float = 1.05, pue: float = 1.25, usd_per_gpu_h: float = 2.50,
) -> dict[str, float]:
    """由单步实测耗时与集群规模核算 MFU、HFU、总卡时、训练天数、机房总电耗与租赁成本。"""
    per_gpu_tflops = (6.0 * total_params * step_tokens / step_time_s) / (num_gpus * 1e12)
    mfu = per_gpu_tflops / peak_tflops
    total_flops = 6.0 * total_params * total_tokens
    gpu_hours = total_flops / (per_gpu_tflops * 1e12 * 3600.0)
    return {"per_gpu_tflops": per_gpu_tflops, "mfu": mfu, "hfu": mfu * recompute_ratio,
            "total_flops": total_flops, "gpu_hours": gpu_hours,
            "wall_days": gpu_hours / (num_gpus * 24.0),
            "energy_mwh": (gpu_hours * it_kw_per_gpu * pue) / 1000.0,
            "rental_usd": gpu_hours * usd_per_gpu_h}
```

屋顶线模型与负载核算为性能工程提供了精准的坐标系与上限标尺，指明了任何落后于硬件峰值的代码究竟是被困在左侧的某一级存储带宽斜坡上，还是被压在右侧平顶下方的某一道并行子天花板之下。接下来的 5.2.4 至 5.2.6 将顺着这两个优化方向展开实战，依次探讨受控实验与迭代优化的系统方法论、打破单核流水线依赖与激活向量化指令的计算密集型调优手段，以及改善缓存局部性与消除多线程同步争用的访存密集型优化技术。

## 参考来源

| 来源类型 | 文献或课程章节 | 核实内容与对应口径 |
| --- | --- | --- |
| 奠基论文 | Samuel Williams, Andrew Waterman, David Patterson, *Roofline: An Insightful Visual Performance Model for Multicore Architectures*, Communications of the ACM 52(4), 2009 | 算术强度、双对数屋顶线边界、平衡拐点与多层算力及带宽子天花板归因方法 |
| 经典教材 | John L. Hennessy, David A. Patterson, *Computer Architecture: A Quantitative Approach* (6th Edition), Morgan Kaufmann, 2017, Ch. 1 & Ch. 4 | 存储层次有效带宽、缓存写分配流量放大以及通用多核处理器与图形处理器的平衡点对比 |
| 分层扩展 | Aleksandar Ilic, Frederico Pratas, Leonel Sousa, *Cache-aware Roofline Model: Upgrading the Loft*, IEEE CAL 13(1), 2014; Charlene Yang et al., *Hierarchical Roofline Analysis for GPUs*, LBNL, 2020 | 片上共享内存、多级缓存与片外高带宽显存的分层屋顶线建模及硬件性能计数器实测准则 |
| 系统法则 | Gene M. Amdahl, *Storage and IO Parameters and Systems Potential*, IEEE International Computer Group Conference, 1970 | 阿姆达尔平衡系统经验配比法则及算力增速超越带宽增速引发的平衡点长期右移规律 |
| 缩放定律 | Jared Kaplan et al., *Scaling Laws for Neural Language Models*, arXiv:2001.08361, 2020; Jordan Hoffmann et al., *Training Compute-Optimal Large Language Models* (Chinchilla), NeurIPS, 2022 | 稠密 Transformer 解码器参数量公式与前向 $2 N$、反向 $4 N$、合计 $6 N D$ 训练运算量核算口径 |
| 利用率标准 | Aakanksha Chowdhery et al., *PaLM: Scaling Language Modeling with Pathways*, JMLR 24, 2023, Appendix B | 模型算力利用率（MFU）与硬件算力利用率（HFU）的标准数学定义及激活重计算失真辨析 |
| 集群实测 | Deepak Narayanan et al., *Efficient Large-Scale Language Model Training on GPU Clusters Using Megatron-LM*, SC '21, 2021 | 含自注意力二次项的完整单步前反向浮点工作量公式与千卡加速集群实测算力利用率基准 |

[^523-williams-roofline]: Samuel Williams、Andrew Waterman 与 David Patterson 于 2009 年在《Communications of the ACM》第 52 卷第 4 期发表论文《Roofline: An Insightful Visual Performance Model for Multicore Architectures》，将处理器峰值算力、片外内存带宽与程序算术强度统一到双对数屋顶线图中，并确立了多层子天花板归因体系。

[^523-hierarchical-roofline]: Aleksandar Ilic、Frederico Pratas 与 Leonel Sousa 于 2014 年提出感知缓存层次的屋顶线模型，随后劳伦斯伯克利国家实验室的 Charlene Yang 等人将其推广为同时采集片上共享内存、二级缓存与高带宽显存计数器的 GPU 分层存储屋顶线，现已内置于主流核函数性能剖析工具。

[^523-amdahl-rules]: Gene Amdahl 于 1970 年总结出通用大型机的资源平衡配比经验法则（每 $1\text{ MIPS}$ 处理速率配 $1\text{ MB}$ 主存容量与 $1\text{ Mbit/s}$ 输入输出带宽）；随着二维矩阵乘加阵列算力增速远超芯片引脚带宽增速，当代加速器的平衡拐点较早期平衡机器抬升了两个数量级以上。

[^523-kaplan-chinchilla]: Jared Kaplan 等人（2020 年）与 Jordan Hoffmann 等人（2022 年 Chinchilla 论文）在推导神经语言模型缩放定律时系统确立了稠密解码器每参数每词元前向约 $2$ 次、反向约 $4$ 次、单步训练合计约 $6$ 次浮点运算的标准核算口径。

[^523-palm-mfu]: Aakanksha Chowdhery 等人在 PaLM 论文附录中正式提出以不含重计算的算法必需最小浮点运算速率除以硬件标称峰值来定义模型算力利用率（MFU），从而消除了激活重计算策略差异对跨框架真实吞吐对比造成的失真。
