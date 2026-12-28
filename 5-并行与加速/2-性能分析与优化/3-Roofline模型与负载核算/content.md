# Roofline模型与负载核算

在 5.2.1 中，多部件串联系统的渐近吞吐上界表明，整体执行速度受服务需求最大的瓶颈资源支配，且缓存行访问粒度与协议开销会折损通道的有效带宽；在 5.2.2 中，硬件性能监控单元与加速器核函数剖析器提供了采集实际浮点指令数与各级总线传输字节数的实测手段。拿到运算次数与访存字节数之后，性能工程面临的核心问题在于，如何将算法与代码实现提出的多维资源需求，同硬件平台的峰值算力与存储带宽供给置于同一个定量坐标系中加以比对，判定程序受制于数据搬运通道还是算术执行流水线，并将这套单算子边界分析推广至由数百亿参数矩阵乘堆叠而成的现代深度神经网络，完成从单步运算访存账本到千卡集群训练周期与资金成本的闭环推算。本小节围绕屋顶线模型（Roofline model）与神经网络负载核算展开，整体逻辑脉络如下图所示。

![本小节的逻辑结构导图。从有效带宽定律与硬件性能计数器实测数据出发，依次建立计算强度与双对数屋顶线模型、多层算力带宽天花板与平衡系统分块下界、稠密神经网络参数运算访存账本，以及模型算力利用率与集群训练总成本核算闭环。](fig/roadmap.svg){width=94%}

全节第一部分将严格界定浮点工作量 $W$、实际总线访存字节量 $Q$ 及计算强度 $I = W / Q$，区分算法理论最小访存量与历经缓存缺失及缓存行粒度放大后的硬件真实传输字节量，推导双对数坐标经典屋顶线公式与平衡点 $I^*$ 的物理含义，并通过 16 核双精度服务器与高带宽半精度加速卡的双平台对照，定位向量加法、矩阵向量乘与稠密矩阵乘的瓶颈区间。

确立基础边界之后，第二部分将向微架构内部与系统外部两个方向扩展屋顶线模型。该部分将在平顶与斜线之下引入指令级并行、单指令多数据流向量化、张量核心以及跨步访存、非统一内存访问等多层子天花板，叠加片上静态随机存取存储器、二级缓存、片外主存及外设互连总线构成多级存储屋顶线，并结合阿姆达尔平衡系统经验法则分析平衡点演进趋势，推导分块矩阵乘跨越硬件平衡点所需的最小块尺寸与片上存储容量下界。

第三部分将以矩阵乘法与存储层次为基础，自底向上核算现代深度神经网络的资源账本。该部分将以标准稠密解码器层为定量核算对象，推导模型参数量 $N$、前向每词元每参数 2 次运算与反向 4 次运算构成的 $6 N D$ 训练工作量法则及自注意力二次项开销，拆解混合精度训练每参数 16 字节静态显存与激活重计算的折中，并定量揭示自回归推理中预填充与逐词元解码（含键值缓存访存）在屋顶线上的本质差异。

第四部分将把单步负载账本衔接至大规模集群的性能评估与经济成本核算。该部分将辨析模型算力利用率（MFU）与硬件算力利用率（HFU）两类口径，阐明激活重计算为何会推高硬件利用率却可能掩盖训练吞吐损失，最后打通从模型规模、总训练词元数与实测利用率到总加速卡时、墙钟天数、机房电耗及算力租赁成本的端到端工程核算链路。

读完本小节，读者应当能够区分算法最小访存量与硬件总线实际访存量，计算典型算子的计算强度并利用屋顶线平衡点判定带宽受限与算力受限区间；能够运用多层天花板与多级存储屋顶线归因实现瓶颈，并推导跑满加速器所需的矩阵分块尺寸与片上容量下界；能够独立推导稠密解码器模型的参数量、$6 N D$ 训练运算量、注意力二次项占比、混合精度显存占用以及推理预填充与解码键值缓存的计算强度差异；能够辨析 MFU 与 HFU 的防误导口径，并完成大规模模型训练的总卡时、机房电耗与资金成本核算（正文末尾附有简明参考解答，供学完对照自检）。

## 计算强度与 Roofline 模型

一段数值程序运行时同时消耗算术运算部件与存储传输通道两类核心资源。记工作量（work）$W$ 为程序完成预定任务执行的浮点运算总次数，单位为浮点运算次数（floating-point operations，简称 FLOP）。一次标量加法或乘法各计 $1\text{ FLOP}$，一条融合乘加指令（fused multiply-add，简称 FMA，计算 $d \leftarrow a \times b + c$）在单条指令内完成一次乘法与一次加法，严格计为 $2\text{ FLOP}$。记访存字节量（memory traffic）$Q$ 为执行该工作量期间，跨越片上末级缓存与片外主存或高带宽显存之间的物理引脚总线实际读写的总字节数，单位为字节（Byte，简称 B）。工作量与实际访存字节量的比值定义为计算强度（operational intensity，亦称算术强度 arithmetic intensity），即

$$I = \frac{W}{Q}$$

其量纲为每字节浮点运算次数（$\text{FLOP/B}$），刻画从片外每搬运一字节数据平均支撑的算术运算次数。

核算 $Q$ 与 $I$ 时必须严格区分“算法理论最小访存量”与“硬件实际总线访存量”。算法最小访存量假定片上缓存容量无限大，所有输入仅冷启动读入一次（对应 3.3.1 的强制性缺失），输出仅写回一次，反映算法固有的复用上限。而在真实硬件上，片上缓存容量有限且按固定缓存行粒度（如 CPU 的 $64\text{ B}$ 或 GPU 显存控制器的 $32\text{ B}$ 至 $128\text{ B}$ 扇区）传输。一旦工作集溢出缓存引发容量缺失或冲突缺失，同一数据便被反复换入，使实际传输量 $Q_{\text{actual}}$ 成倍超出理论下界 $Q_{\min}$；若代码按大步长跳跃读取，每搬入 $64\text{ B}$ 缓存行仅消费单个 $8\text{ B}$ 双精度数（见 5.2.1），总线流量更会放大 8 倍。在 5.2.2 的性能计数器剖析中，实测计算强度必须取浮点运算计数值除以内存控制器实测读写字节数 $Q_{\text{actual}}$。正因同一算法在不同分块与循环顺序下保持 $W$ 不变却具有相差百倍的 $Q_{\text{actual}}$，代码优化才能大幅提升实际计算强度。

2009 年，加州大学伯克利分校的塞缪尔·威廉姆斯（Samuel Williams）、安德鲁·沃特曼（Andrew Waterman）与戴维·帕特森（David Patterson）系统提出了经典屋顶线模型（Roofline model）[^523-williams-roofline]。设硬件平台的峰值浮点算力为 $P_{\text{peak}}$（单位 $\text{GFLOP/s}$），片外存储可持续峰值带宽为 $B_{\text{peak}}$（单位 $\text{GB/s}$，常由 STREAM 基准标定或取通道物理上限）。假定算术流水线与访存通道可通过预取、乱序执行（见 3.2.4）或多线程切换完全重叠，运行耗时 $T$ 绝不短于纯计算耗时 $W / P_{\text{peak}}$ 与纯访存耗时 $Q / B_{\text{peak}}$ 中的较大者。用 $W$ 除以 $T \ge \max(W / P_{\text{peak}}, Q / B_{\text{peak}})$ 并代入 $Q = W / I$，即得最高可达浮点吞吐率上界 $P_{\text{att}}$

$$P_{\text{att}} = \frac{W}{T} \le \min\!\left(P_{\text{peak}},\; I \times B_{\text{peak}}\right)$$

在横轴取 $\log_{10} I$、纵轴取 $\log_{10} P$ 的双对数坐标系（log-log scale）下，对上式两边取对数可得 $\log_{10} P_{\text{att}} \le \min(\log_{10} P_{\text{peak}}, \log_{10} I + \log_{10} B_{\text{peak}})$。左侧段是斜率严格等于 $1$、在 $I = 1\text{ FLOP/B}$ 处纵截距等于 $\log_{10} B_{\text{peak}}$ 的上升斜线；右侧段是斜率等于 $0$ 的水平顶线。左斜线与右平顶交汇成屋顶剖面折线，交点处的临界计算强度称为硬件平台的平衡点（ridge point），记作

$$I^* = \frac{P_{\text{peak}}}{B_{\text{peak}}}$$

平衡点 $I^*$ 表示每从片外读写 $1$ 字节数据至少需在片上执行 $I^*$ 次浮点运算，内存供数速率才跟得上算术部件消费速率。平衡点左侧（$I < I^*$）为带宽受限区（memory-bound region），吞吐被斜线 $I \times B_{\text{peak}}$ 封顶，单纯缩减算术指令无法提速；平衡点右侧（$I \ge I^*$）为算力受限区（compute-bound region），吞吐被平顶 $P_{\text{peak}}$ 封顶，速度取决于能否充分调动各级算术并行硬件。

此处选取 16 核双精度通用服务器处理器与 NVIDIA H100 SXM 半精度人工智能加速器作为双平台对照示例。之所以选择这两款平台，是因为两者分别代表通用科学计算主机与智算中心主力加速卡，与 5.2 节导言、5.2.1 及 8.1.1 的硬件口径一致，且近二十倍的平衡点跨度能清晰揭示不同算子的瓶颈分野（完整代码见本小节目录 `code/roofline_accounting.py` 与 `code/test.py`）。

第一台 16 核 CPU 主频 $3.0\text{ GHz}$，每核每周期可发射两条 512 位宽的单指令多数据流（SIMD，见 3.2.6）双精度 FMA 指令（单条处理 $8$ 个 $8\text{ B}$ `FP64` 元素，完成 $16\text{ FLOP}$），单核每周期峰值 $32\text{ FLOP}$，16 核整机峰值 $P_{\text{peak,CPU}} = 16 \times 3.0 \times 32 = 1536\text{ GFLOP/s} \approx 1.54\text{ TFLOP/s}$；配套 DDR5 主存带宽 $B_{\text{peak,CPU}} = 100\text{ GB/s}$，平衡点为 $I^*_{\text{CPU}} = 1536 / 100 = 15.36\text{ FLOP/B}$。第二台 NVIDIA H100 SXM 集成了专用于二维矩阵乘加的张量核心（Tensor Core），与处理一维向量的传统 SIMD 不同，张量核心在单条硬件指令周期内直接对小型半精度矩阵块执行矩阵乘并累加至单精度寄存器；在稠密脑浮点半精度（`BF16`，每元素 $2\text{ B}$）下峰值算力达 $P_{\text{peak,GPU}} = 989\text{ TFLOP/s} = 989000\text{ GFLOP/s}$，配套堆叠式高带宽显存 HBM3（见 3.4.2）带宽达 $B_{\text{peak,GPU}} = 3.35\text{ TB/s} = 3350\text{ GB/s}$，平衡点高达 $I^*_{\text{GPU}} = 989000 / 3350 \approx 295.2\text{ FLOP/B}$。双平台屋顶线及三类基础线性代数算子的落点如下图所示，定量对照汇总于表内。

![双对数坐标系下的 16 核双精度 CPU 与 H100 半精度加速器屋顶线对照图。图中标出斜率为 1 的带宽斜线、斜率为 0 的算力平顶、两平台平衡点、内部子天花板，以及向量加法、单请求与批处理解码矩阵向量乘、大规模稠密矩阵乘的定量位置。](fig/roofline_dual_platform.svg){width=94%}

| 算子与精度模式 | 总运算量 $W$ | 理想最小访存 $Q_{\min}$ | 计算强度 $I$（FLOP/B） | 平台屋顶上限 | 占峰值比与受限类型 |
| --- | --- | --- | --- | --- | --- |
| `FP64` 向量加法（流式写） | $n$ | $24 n$ | $1 / 24 \approx 0.042$ | CPU `4.17 GFLOP/s` | `0.27%`（深度带宽受限） |
| `BF16` 矩阵向量乘 GEMV（$4096^2$） | $2 n^2$ | $2 n^2 + 4 n$ | $\approx 1.00$ | H100 `3.35 TFLOP/s` | `0.34%`（深度带宽受限） |
| `BF16` 瘦高矩阵乘（$n=4096, B=64$） | $2 n^2 B$ | $2 n^2 + 4 n B$ | $\approx 62.1$ | H100 `208 TFLOP/s` | `21.0%`（带宽受限） |
| `FP64` 方阵乘法 GEMM（$n=2048$） | $2 n^3$ | $24 n^2$ | $n / 12 \approx 170.7$ | CPU `1.54 TFLOP/s` | `100%`（算力受限） |
| `BF16` 方阵乘法 GEMM（$n=4096$） | $2 n^3$ | $6 n^2$ | $n / 3 \approx 1365.3$ | H100 `989 TFLOP/s` | `100%`（算力受限） |

对比表中三类算子可见数据复用的决定性作用。第一类逐元素向量操作（如大数组双精度向量加法 $c_i = a_i + b_i$）每步读两个 $8\text{ B}$ 元素、流式写一个 $8\text{ B}$ 元素（共 $24\text{ B}$，若触发缓存写分配则为 $32\text{ B}$），仅做 $1\text{ FLOP}$ 加法，$I = 1 / 24\text{ FLOP/B}$，在 CPU 上封顶于 $4.17\text{ GFLOP/s}$；未融合的激活函数与归一化算子均属此类。第二类稠密矩阵向量乘（GEMV，$y = A x$，$A \in \mathbb{R}^{n \times n}$）执行 $2 n^2\text{ FLOP}$，但大矩阵 $A$（`BF16` 下占 $2 n^2\text{ B}$）每个元素从显存读入仅用一次，$I \approx 1.0\text{ FLOP/B}$，在 H100 上封顶于 $3.35\text{ TFLOP/s}$，仅达峰值算力的 $0.34\%$。第三类通用稠密矩阵乘（GEMM，$C = A B + C$）对 $3 n^2$ 个元素执行 $2 n^3\text{ FLOP}$，理想复用下 `FP64` 强度为 $n / 12$、`BF16` 强度为 $n / 3$，当 $n$ 达数千时远超两平台平衡点而进入算力平顶区，这也是人工智能软硬件均围绕大矩阵乘设计的根源。配套函数 `roofline_bound` 如下所示。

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

未加调优的代码即便位于算力受限区，实测点仍常悬停在屋顶下方一至三个数量级。为此，威廉姆斯等人在屋顶线下引入了多层性能天花板（performance ceilings），每一道水平或斜线子天花板对应缺失某项并行或访存特性时的次级上限。

在算力平顶下方，以前述 16 核 $3.0\text{ GHz}$ CPU 为例存在四级算力阶梯。最低层是单核单累加器标量循环 `s += a[i] * b[i]`，因每次乘加依赖上一拍结果且浮点乘加流水线延迟为 $4$ 拍（见 3.2.5），每 $4$ 拍仅完成 $2\text{ FLOP}$，上限仅 $1.5\text{ GFLOP/s}$。第二层为开启指令级并行（ILP）与 FMA 融合，由 5.2.1 利特尔定律，填满延迟 $4$ 拍、每拍双发射的流水线需展开至少 $8$ 个独立累加器，单核标量上限升至 $12\text{ GFLOP/s}$。第三层为启用 8 路双精度 SIMD 向量化（见 3.2.6），单核升至 $96\text{ GFLOP/s}$。第四层为分摊至 16 核并行（见 5.1.1），抵达 $1536\text{ GFLOP/s}$ 整机屋顶。在 H100 加速器上同理，`989 TFLOP/s` 专属于半精度张量核心指令；若退回常规 `FP32` 向量算术单元，算力天花板即跌至 `67 TFLOP/s`。在带宽斜线下方则存在三道常见折损子斜线，其一是跨步长非合并访问造成的缓存行粒度折损（每 $64\text{ B}$ 缓存行仅用 $8\text{ B}$ 时带宽跌至八分之一）；其二是单核缺失状态保持寄存器（MSHR，见 3.3.2）并发不足且未激活硬件预取，单核仅能拉出约 $20$ 至 $25\text{ GB/s}$；其三是多插槽服务器上的非统一内存访问（NUMA），线程跨插槽远端访存受制于较窄的插槽间互连带宽。

向存储层次与外部互连扩展，芯片内部包含一级缓存或片上可编程静态随机存取存储器（SRAM，如 GPU 共享内存）、二级缓存（L2）、片外主存或高带宽显存（DRAM / HBM），向外则衔接板级 PCIe 总线与节点间网络（NVLink / RDMA）。伊利奇（Aleksandar Ilic）等人与劳伦斯伯克利国家实验室提出的分层屋顶线模型（Hierarchical Roofline）[^523-hierarchical-roofline]将各级带宽斜线叠加在同一双对数图上，如下图所示。

![H100 加速器的多级存储与互连屋顶线模型及分块矩阵乘的右移优化轨迹。左图叠加片上共享 SRAM、二级缓存、高带宽显存与 PCIe 四级带宽斜线；右图推导固定输出块的分块矩阵乘跨越硬件平衡点所需的最小块尺寸与片上容量约束。](fig/hierarchical_tiling.svg){width=94%}

同一核函数单次运行的工作量 $W$ 与实测吞吐 $P$ 固定，但在各存储边界 $k \in \{\text{SRAM}, \text{L2}, \text{HBM}, \text{PCIe}\}$ 处分别具有实测流量 $Q_k$ 与专属计算强度 $I_k = W / Q_k$，在图上呈现为同一水平高度的一串点 $(I_k, P)$，联合上界为

$$P_{\text{att}} \le \min\!\left(\min_{m} P_m,\; \min_{k} \left(I_k \times B_k\right)\right)$$

哪一个层级点最贴近同色斜线，哪一级通道就是真正的传输瓶颈。例如算子若每次经 PCIe 5.0 x16（$64\text{ GB/s}$）从主机内存拷入数据，H100 相对于 PCIe 的平衡点高达 $989000 / 64 \approx 15453\text{ FLOP/B}$，即便片内 HBM 复用极佳（$I_{\text{HBM}} = 400$），只要 $I_{\text{PCIe}} = 100\text{ FLOP/B}$，总吞吐仍被 PCIe 虚线斜顶限制在 $6.4\text{ TFLOP/s}$。配套函数 `hierarchical_roofline` 如下所示。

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

平衡点 $I^*$ 的剧增折射出体系结构与“内存墙”的长期博弈。大型机时代，基因·阿姆达尔提出阿姆达尔平衡系统经验法则（Amdahl's balanced system rules）[^523-amdahl-rules]，主张每 $1\text{ MIPS}$ 算力配 $1\text{ MB}$ 主存与 $1\text{ Mbit/s}$ 输入输出带宽，早期向量超算更保持 $I^* \approx 0.125$ 至 $0.5\text{ FLOP/B}$。此后四十年间，二维矩阵阵列令芯片算力指数跃升，而封装引脚密度与功耗限制了片外带宽增速，使平衡点从不足 $1$ 升至多核 CPU 的十余倍，再升至当代人工智能加速器的数百 $\text{FLOP/B}$。这一演进给出两条工程推论。在硬件选型上，低计算强度业务（图遍历、稀疏查表、小批次解码）应按“单位成本显存带宽与容量”选型，高计算强度业务（稠密预训练）才按峰值张量算力选型。在算法实现上，要在平衡点为 $I^*$ 的硬件上跑满矩阵乘，分块尺寸必须满足严格的容量下界。

采用输出块常驻片上（output-stationary）的 $b \times b$ 分块矩阵乘（详见 3.3.1 与 7.4.1），设单元素占 $s$ 字节。计算输出子块 $C_{i,j}$ 时将其累加器驻留片上，每步内积循环从下级存储流式读入 $A_{i,k}$ 与 $B_{k,j}$ 两块共 $Q_{\text{step}} = 2 s b^2$ 字节（当矩阵维数 $n \gg b$ 时，$C_{i,j}$ 首尾读写的 $2 s b^2$ 字节被 $n / b$ 步摊薄可略），在片上执行 $W_{\text{step}} = 2 b^3\text{ FLOP}$，实际计算强度为 $I(b) = (2 b^3) / (2 s b^2) = b / s$。令 $I(b) \ge I^*$，即得最小分块边长 $b_{\min}$ 与片上同时驻留 $A, B, C$ 三个工作子块的最小高速存储容量 $M_{\min}$

$$b_{\min} = \left\lceil s \cdot I^* \right\rceil = \left\lceil s \cdot \frac{P_{\text{peak}}}{B_{\text{peak}}} \right\rceil, \qquad M_{\min} = 3 s b_{\min}^2 \approx 3 s^3 (I^*)^2$$

平衡点 $I^*$ 每增大 $10$ 倍，跑满算力所需的片上高速缓存容量便按平方律膨胀 $100$ 倍。

此处选取前述 16 核双精度 CPU 与 H100 半精度加速器上的矩阵分块容量下界作为对比示例。之所以选择这两组平台参数，是因为它定量解释了现代矩阵库为何必须采用多级嵌套分块。在 16 核 CPU 上，$s = 8\text{ B}$、$I^* = 15.36$，解得 $b_{\min} = 123$（常取 $b = 128$，三块占 $384\text{ KiB}$），超出单核一级缓存（$32$ 至 $48\text{ KiB}$）但恰好装入单核二级缓存（$512\text{ KiB}$ 至 $1\text{ MiB}$），配合寄存器微核（见 5.2.5）两级分块即可触顶。在 H100 上，$s = 2\text{ B}$、$I^*_{\text{HBM}} = 295.2$，一步直跨 HBM 平衡点要求 $b_{\min} = 591$，三块占 $2.10\text{ MB}$，远超单个流多处理器（SM，见 5.3.1）仅 $228\text{ KiB}$ 的片上共享内存上限。工程解法是利用分层屋顶线分两级跨越，先相对于带宽 $12\text{ TB/s}$ 的 L2 缓存（$I^*_{\text{L2}} \approx 82.4$）求得单 SM 最小块宽 $b_{\min,\text{L2}} = 165$（三块占 $159.5\text{ KiB} < 228\text{ KiB}$），在片上 SRAM 内跑 $128 \times 128$ 或 $128 \times 256$ 子块跨过 L2 平衡点；再调度相邻 SM 协同计算邻近输出块，在 $50\text{ MB}$ 芯片级共享 L2 中跨核复用输入条带，使片外 HBM 看到的等效宏块超过 $600$ 而越过显存平衡点（见 7.4.1）。配套函数 `min_gemm_tile_size` 如下所示。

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

借助矩阵乘的计算强度标尺，可以对当代智算系统的核心负载，即标准稠密解码器神经网络（稠密 Transformer 架构），开展不依赖后续框架黑盒的自底向上核算。在数学结构上，该模型是由固定维度的稠密矩阵乘法与少量逐元素算子按层串联而成的流水线。

统一约定与 8.1.1 一致的结构与批次符号。输入文本被切分为离散词元（token）；设单步输入含批大小 $B$ 条独立序列、每条序列长 $S$ 个词元，则单步总词元数为 $T = D_{\text{step}} = B S$（全程累计训练词元数记为 $D$）。形状为 $V \times d$（词表大小 $V$、隐藏维度 $d$）的词嵌入矩阵将每个词元映射为 $d$ 维向量，组成进入主干的激活矩阵 $X \in \mathbb{R}^{T \times d}$。主干顺序堆叠 $L$ 个相同的解码器层，末尾经输出词表矩阵（$d \times V$，以下按与输入词嵌入共享权重的基准口径推导，独立词表头仅多出一份 $V d$）映射回词表分布。

单层解码器串联多头自注意力与前馈网络两个子层，流向如下图所示。多头自注意力子层先用 $W_Q, W_K, W_V$ 将 $X$ 线性投影为查询（$Q$）、键（$K$）、值（$V$）矩阵（标准多头注意力三矩阵均为 $d \times d$；采用分组查询注意力 GQA 压缩键值头数时，记键值头与查询头数之比为 $g \in (0, 1]$，则 $W_K, W_V$ 尺寸为 $d \times g d$）；接着在每条长 $S$ 的序列内（分 $h$ 个头，每头宽 $d_h = d / h$）执行序列位置相似度矩阵乘 $Q_i K_i^\top$ 与归一化加权聚合矩阵乘 $A_i V_i$；最后乘以输出投影矩阵 $W_O \in \mathbb{R}^{d \times d}$。前馈网络子层（FFN）逐词元将维度扩展至中间维 $d_{\text{ff}}$ 再投回 $d$；经典双矩阵前馈取 $d_{\text{ff}} = 4 d$（参数 $2 d d_{\text{ff}} = 8 d^2$），主流门控三矩阵前馈（如 SwiGLU）含三张 $d \times d_{\text{ff}}$ 级矩阵并取 $d_{\text{ff}} \approx \frac{8}{3} d$，参数量同样为 $3 d d_{\text{ff}} \approx 8 d^2$。层归一化仅含一维缩放向量 $O(d)$，不足二次项万分之一可略去。

![单层稠密解码器的张量变换流向以及混合精度训练、推理预填充与推理逐词元解码三种运行模态的访存及计算强度对比。上半部给出单层参数构成与前反向运算系数；下半部对比训练静态显存与重计算、预填充算力平顶状态及解码键值缓存带宽瓶颈。](fig/transformer_workload.svg){width=94%}

汇总各层矩阵元素数，总参数量 $N$ 为

$$N = L \left((2 + 2 g) d^2 + 3 d d_{\text{ff}}\right) + V d \approx 12 L d^2 + V d$$

接下来推导前向传播与反向传播运算量及 $6 N D$ 训练法则[^523-kaplan-chinchilla]。对含 $N_{\text{mat}} = d_{\text{in}} d_{\text{out}}$ 个参数的线性层矩阵乘 $Y = X W$（$X \in \mathbb{R}^{T \times d_{\text{in}}}$），前向计算 $T \times d_{\text{out}}$ 个长度为 $d_{\text{in}}$ 的内积，每内积耗 $2 d_{\text{in}}\text{ FLOP}$，总计 $2 T N_{\text{mat}}\text{ FLOP}$，即每个权重参数对每个词元前向贡献 $2\text{ FLOP}$（输入词嵌入查表不消耗浮点运算，末尾词表输出投影矩阵乘恰好消费 $2 T V d\text{ FLOP}$，故全网线性层前向共 $2 N T\text{ FLOP}$）。反向传播依链式法则由输出梯度 $\nabla_Y$ 执行两次矩阵乘，其一是算输入激活梯度 $\nabla_X = \nabla_Y W^\top$ 传向上游（$2 T N_{\text{mat}}\text{ FLOP}$），其二是算权重梯度 $\nabla_W = X^\top \nabla_Y$ 供参数更新（$2 T N_{\text{mat}}\text{ FLOP}$），合计每参数每词元反向贡献 $4\text{ FLOP}$。前向 $2\text{ FLOP}$ 加反向 $4\text{ FLOP}$ 得单词元每参数 $6\text{ FLOP}$，累计训练 $D$ 个词元的线性主干总运算量即为 $C_{\text{linear}} \approx 6 N D$。

自注意力中的序列两两交互 $Q_i K_i^\top$ 与 $A_i V_i$ 不含权重参数，单序列单头前向各耗 $2 S^2 d_h\text{ FLOP}$，对 $h$ 个头、$B$ 条序列与 $L$ 层求和得全矩阵前向运算量 $4 L B S^2 d$（若利用自回归因果下三角掩码跳过上三角零区则有效前向折半为 $2 L B S^2 d$），加上两倍反向梯度运算（$8 L B S^2 d$），单步完整前反向最小模型运算量为

$$W_{\text{train,step}} = 6 N (B S) + 12 L B S^2 d$$

注意力二次项与非嵌入主干线性项 $72 L B S d^2$ 之比为 $S / (6 d)$（因果折半口径为 $S / (12 d)$）。常规短序列（$S = 2048, d = 4096$ 至 $8192$）下该比值仅为 $4\%$ 至 $8\%$，$6 N D$ 近似高度准确；当长上下文训练推进至 $S = 65536$（$d = 4096$）时，$S / (6 d) \approx 267\%$，二次注意力超越全部线性层主导总算力。

在训练显存与访存账上，混合精度训练（详见 8.1.4）用 `BF16`（$2\text{ B}$）存前向权重与反向梯度以调用张量核心并省带宽；但为防止学习率乘梯度的微小更新量在加到 7 位尾数的 `BF16` 权重时因对齐舍入下溢归零，Adam 优化器必须为每参数维护 `FP32`（$4\text{ B}$）主权重副本、一阶动量均值（$4\text{ B}$）与二阶方差（$4\text{ B}$），每参数静态显存共 $2 + 2 + 4 + 4 + 4 = 16\text{ B}$（70 亿参数模型静态占 $112\text{ GB}$，超出单张 $80\text{ GB}$ 加速卡）。同时，反向求 $\nabla_W = X^\top \nabla_Y$ 需保留各层前向中间激活，使动态显存随 $L B S d$ 剧增。激活重计算（activation recomputation）在前向时仅保留每层入口激活而丢弃层内大张量，反向退至该层时重算一遍前向以恢复中间值，代价是单步实际硬件运算量由 $6 N D_{\text{step}}$ 增至约 $8 N D_{\text{step}}$。此外，未融合的层内逐元素归一化与激活算子反复读写 HBM，需要靠 7.4.2 的算子融合消除。

转入自回归推理时，仅需保留 $2 N$ 字节只读权重，运行过程拆分为屋顶线特征截然相反的两个阶段。第一阶段为预填充（prefill），用户输入的 $S_{\text{prompt}}$ 个提示词元（$B$ 并发请求共 $T = B S_{\text{prompt}}$ 个词元）一次性并行入卡，每层权重读一次即可服务全部 $T$ 个词元，计算强度 $I_{\text{prefill}} \approx B S_{\text{prompt}}\text{ FLOP/B}$；即便 $B = 1, S_{\text{prompt}} = 1024$ 也已超 $900\text{ FLOP/B}$，稳居 H100 算力平顶区。第二阶段为逐词元解码（decode），受因果生成依赖制约，每步每请求仅推进 $1$ 个新词元（$T = B$）；为免重复计算历史词元的键与值，系统将全部 $L$ 层历史 $S$ 个位置的键值张量驻留显存构成键值缓存（KV Cache，管理详见 8.2.2），总体积为

$$Q_{\text{KV}} = 2 \times L \times B \times S \times (g d) \times 2 = 4 g L B S d\;\text{B}$$

此处选取 32 层、$d = 4096$、$d_{\text{ff}} = 11008$、$V = 32000$ 的 66 亿参数模型在上下文 $S = 4096$ 下以 $B = 1$ 与 $B = 64$ 解码作为示例。之所以选择该组参数，是因为它直观揭示了批处理对权重访存与键值缓存访存的不对称作用。解码单步中，线性层读 $2 N$ 字节权重做 $2 B N\text{ FLOP}$，强度 $I_{\text{linear}} = B\text{ FLOP/B}$；$B = 1$ 时仅 $1.0\text{ FLOP/B}$（受 HBM 带宽限制在 `3.35 TFLOP/s`），凑批至 $B = 64$ 时权重共享使 $I_{\text{linear}}$ 升至 $64\text{ FLOP/B}$。然而在键值缓存注意力部分，每条请求各有独立历史上下文，每步须读出全部 $4 g L B S d$ 字节 KV Cache 以执行 $4 L B S d\text{ FLOP}$ 注意力运算，其子模块强度为

$$I_{\text{KV}} = \frac{4 L B S d}{4 g L B S d} = \frac{1}{g}\;\text{FLOP/B}$$

批大小 $B$ 在分子分母中抵消。标准多头注意力（$g = 1$）下 $I_{\text{KV}}$ 恒为 $1.0\text{ FLOP/B}$，将 $B = 64, S = 4096$ 解码步的整网综合计算强度拉低至 $6.5\text{ FLOP/B}$；采用 8 倍分组查询注意力（$g = 0.125$）方可压缩缓存流量并将 $I_{\text{KV}}$ 抬升至 $8.0\text{ FLOP/B}$。配套函数 `transformer_accounting` 与 `decode_step_intensity` 如下所示。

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

在多卡分布式训练集群中，单核函数表现需叠加带宽受限算子、激活重计算、流水线气泡与集合通信暴露开销（见 5.2.2 与 8.1.1），最终凝结为集群端到端有效算力。乔德里（Aakanksha Chowdhery）等人在 PaLM 论文中确立了模型算力利用率（Model FLOPs Utilization，简称 MFU）标准指标[^523-palm-mfu]，以区别于硬件算力利用率（Hardware FLOPs Utilization，简称 HFU）。

设 $M$ 卡集群单卡标称峰值算力为 $P_{\text{peak}}$，单步处理全局词元数 $D_{\text{step}}$ 的稳态墙钟耗时为 $t_{\text{step}}$。记算法必需的理论最小前反向运算量为 $W_{\text{model}}$（常规取 $6 N D_{\text{step}}$ 或补入 $12 L B S^2 d$，严禁计入重计算冗余），记硬件算术部件实际执行的总运算量为 $W_{\text{hw}}$（全量激活重计算下多算一遍前向，$W_{\text{hw}} \approx \frac{4}{3} W_{\text{model}} \approx 8 N D_{\text{step}}$），则两类利用率定义为

$$\text{MFU} = \frac{W_{\text{model}}}{M \cdot P_{\text{peak}} \cdot t_{\text{step}}}, \qquad \text{HFU} = \frac{W_{\text{hw}}}{M \cdot P_{\text{peak}} \cdot t_{\text{step}}}$$

HFU 反映硬件流水线物理繁忙度，而 MFU 度量峰值算力转化为模型有效训练进展的比例，与实际词元吞吐率 $D_{\text{step}} / t_{\text{step}}$ 严格成正比。若在显存充裕时无谓开启全量重计算，大矩阵乘重算会让单步耗时拉长 $25\%$、实际运算量增加 $33.3\%$，此时 MFU 实质下跌 $20\%$，HFU 却反升 $6.7\%$。唯有重计算省下的显存成功换取了更大批次或消除了昂贵的跨卡切分通信、令每词元墙钟耗时净缩短时，MFU 才会提升。成熟工业框架在千卡 H100 集群上的实测 MFU 通常介于 $35\%$ 至 $50\%$。口径对比与训练成本核算链路如下图所示。

![单卡标称峰值算力的拆解口径对比与 700 亿参数模型预训练端到端成本核算闭环。上半部对比纯算法有效进展 MFU、计入激活重计算的 HFU 与未兑现峰值损耗；下半部展示从总运算量到有效算力、总加速卡时、集群墙钟周期与机房总电耗及资金租金的五步定量推导。](fig/mfu_cost_pipeline.svg){width=94%}

基于实测 MFU 可完成端到端工程容量与预算核算。由总运算量 $C = 6 N D$ 与单卡有效速率 $P_{\text{eff}} = P_{\text{peak}} \cdot \text{MFU}$，求得总加速卡时（GPU-hours，单卡运行 $3600$ 秒为一卡时）与 $M$ 卡集群连续墙钟天数 $T_{\text{days}}$

$$\text{GPU-hours} = \frac{6 N D}{3600 \cdot P_{\text{peak}} \cdot \text{MFU}}, \qquad T_{\text{days}} = \frac{\text{GPU-hours}}{24 \cdot M}$$

在能耗与资金端，8 卡 H100 服务器除 GPU 芯片（每卡热设计功耗 $0.70\text{ kW}$）外还含双路主机 CPU、主存、高速网卡、NVSwitch 与风扇，整机满载 IT 功率分摊至每卡约 $P_{\text{IT}} \approx 1.05\text{ kW}$；再乘以数据中心电能使用效率（Power Usage Effectiveness，简称 PUE，定义为机房总输入电功率除以 IT 设备电功率，液冷机房约 $1.15$ 至 $1.25$，风冷约 $1.30$ 至 $1.50$），即得机房总电耗 $E_{\text{total}}$（兆瓦时 $\text{MWh}$）及按单卡时单价 $p_{\text{gpu-h}}$ 折算的算力租赁成本 $C_{\text{rent}}$

$$E_{\text{total}}\;(\text{MWh}) = \frac{\text{GPU-hours} \times P_{\text{IT}}\;(\text{kW}) \times \text{PUE}}{1000}, \qquad C_{\text{rent}} = \text{GPU-hours} \times p_{\text{gpu-h}}$$

此处选取在 $M = 8192$ 张 H100 SXM 集群上以 $D = 15 \times 10^{12}$（15 万亿）词元预训练 $N = 70 \times 10^9$（700 亿）参数稠密模型作为综合示例。之所以选择该组生产级参数，是因为它与 8.1.1 开篇算力账严格对应，便于跨章核验。总运算量 $C = 6 \times 7.0 \times 10^{10} \times 1.5 \times 10^{13} = 6.30 \times 10^{24}\text{ FLOP}$。设全局批 $D_{\text{step}} = 16777216$ 词元、实测单步耗时 $2.161\text{ s}$，单卡有效算力为 $395.6\text{ TFLOP/s}$，对应 $\text{MFU} = 40.0\%$（全量重计算下 $\text{HFU} = 53.3\%$）。总需 $4.424 \times 10^6$ 卡时（约 $442$ 万卡时），$8192$ 卡连续训练需 $22.50$ 天；按 $P_{\text{IT}} = 1.05\text{ kW}$、$\text{PUE} = 1.25$ 计，机房持续功率达 $10.75\text{ MW}$，总耗电约 $5806\text{ MWh} = 5.81\text{ GWh}$；按每卡时 $2.50$ 美元计，算力成本约 $1106$ 万美元。若通过后续算子融合与通信重叠将 MFU 从 $40.0\%$ 提升至 $50.0\%$，总卡时即降至 $353.9$ 万卡时，立省 $88.5$ 万卡时、$4.5$ 天工期与约 $221$ 万美元成本。配套函数 `training_cost_accounting` 如下所示。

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

定位了程序在屋顶线上受制于斜线带宽还是平顶下的并行子天花板后，接下来的 5.2.4 至 5.2.6 将具体讲解性能优化的系统方法论、单核指令级并行调优以及缓存数据局部性与并发争用优化手段。

## 本节核心问题参考解答

对应开篇学习目标中的四组核心问题，下面给出简明参考解答，供学完本小节后对照自检。

关于计算强度口径与经典屋顶线判定准则，计算强度定义为浮点工作量 $W$ 与跨越特定存储边界的实际传输字节量 $Q$ 之比 $I = W / Q$（$\text{FLOP/B}$）。算法最小访存量仅计强制冷启动读写，硬件实际访存量则包含缓存容量冲突缺失重读与固定缓存行跨步访问放大，剖析须以物理实测流量为准。双对数屋顶线 $P_{\text{att}} \le \min(P_{\text{peak}}, I \times B_{\text{peak}})$ 由斜率 $1$ 的带宽斜线与斜率 $0$ 的算力平顶交于平衡点 $I^* = P_{\text{peak}} / B_{\text{peak}}$（16 核双精度服务器约 $15.4$，H100 半精度张量核心约 $295$）。$I < I^*$ 的向量加法与 GEMV 受带宽限制须减访存右移，$I \ge I^*$ 的大矩阵乘受算力限制须开并行上移。

关于分层屋顶线扩展与矩阵分块尺寸下界，在平顶与斜线下添设多累加器 ILP、SIMD 或张量核心、合并访存与本地 NUMA 等子天花板可定位实现短板；同图叠加片上 SRAM、L2、HBM 与 PCIe 斜线可由各层级实测点 $(I_k, P)$ 锁定受限通道。元素宽 $s$ 字节、输出驻留片上的 $b \times b$ 分块矩阵乘强度为 $I(b) = b / s$，跨越平衡点要求最小块宽 $b_{\min} = \lceil s \cdot I^* \rceil$、驻留三块最小容量 $M_{\min} = 3 s b_{\min}^2 \approx 3 s^3 (I^*)^2$；加速器高平衡点使单核 SRAM 装不下整块，须靠片上子块跨过 L2 平衡点并借大容量共享 L2 跨核复用跨过 HBM 平衡点。

关于稠密解码器参数运算访存与训推差异，标准模型参数量约 $N \approx 12 L d^2 + V d$。每个线性参数对每词元前向做 $2\text{ FLOP}$、反向算激活与权重梯度做 $4\text{ FLOP}$，单步训练最小运算量为 $6 N (B S) + 12 L B S^2 d$；注意力二次项与线性项之比约 $S / (6 d)$，短序列遵循 $6 N D$，超长序列由注意力主导。混合精度 Adam 训练每参数静态占 $16\text{ B}$ 显存，全量激活重计算将硬件实际运算量推至约 $8 N D$ 以节省激活显存。推理预填充并行处理 $B S_{\text{prompt}}$ 词元共享一次权重读取，落入算力平顶；逐词元解码权重强度跌至 $B\text{ FLOP/B}$，且读取 $4 g L B S d$ 字节历史键值缓存的注意力强度恒为 $1 / g\text{ FLOP/B}$，不随批大小提升，构成长上下文带宽瓶颈。

关于 MFU 与 HFU 辨析及训练总成本闭环，MFU 分子仅计算法必需最小运算量 $W_{\text{model}}$，与有效训练词元吞吐率严格成正比；HFU 计入激活重计算额外运算，盲目重计算会虚高 HFU 却降低真实训练速度 MFU。由 $C = 6 N D$ 与实测 MFU 求得总卡时 $C / (3600 \cdot P_{\text{peak}} \cdot \text{MFU})$，除以 $24 M$ 得集群天数，乘以单卡分摊整机 IT 功率与机房 PUE 得总电耗，乘以单卡时单价即得直接算力资金成本。

## 参考来源

- Samuel Williams、Andrew Waterman 与 David Patterson，Roofline, An Insightful Visual Performance Model for Multicore Architectures，《Communications of the ACM》第 52 卷第 4 期（2009 年），计算强度、平衡点、双对数屋顶线边界与多层算力带宽子天花板的奠基论文
- John L. Hennessy 与 David A. Patterson，《Computer Architecture, A Quantitative Approach》第 6 版（Morgan Kaufmann，2017 年），第 1 章与第 4 章关于屋顶线模型、存储层次数据局部性及向量与图形处理器带宽平衡的定量阐述
- Aleksandar Ilic、Frederico Pratas 与 Leonel Sousa，Cache-aware Roofline Model, Upgrading the Loft，《IEEE Computer Architecture Letters》第 13 卷第 1 期（2014 年），以及 Charlene Yang 等人，Hierarchical Roofline Analysis for GPUs（Lawrence Berkeley National Laboratory，2020 年），多级缓存与加速器片上存储层次屋顶线建模与硬件计数器实测方法
- Gene M. Amdahl，Storage and IO Parameters and Systems Potential，《IEEE International Computer Group Conference》（1970 年），阿姆达尔平衡系统经验法则与内存墙演进对比依据
- Jared Kaplan 等人，Scaling Laws for Neural Language Models（arXiv 2001.08361，2020 年），以及 Jordan Hoffmann 等人，Training Compute-Optimal Large Language Models（NeurIPS 2022，Chinchilla 论文），Transformer 解码器参数量与前反向 $6 N D$ 训练运算量法则
- Aakanksha Chowdhery 等人，PaLM, Scaling Language Modeling with Pathways，《Journal of Machine Learning Research》第 24 卷（2023 年），附录 B 关于模型算力利用率（MFU）与硬件算力利用率（HFU）的标准定义及重计算辨析
- Deepak Narayanan 等人，Efficient Large-Scale Language Model Training on GPU Clusters Using Megatron-LM，《SC '21》（2021 年），稠密解码器单步完整前反向浮点运算公式（含自注意力二次项）与千卡集群实测利用率基准

[^523-williams-roofline]: Samuel Williams、Andrew Waterman 与 David Patterson 于 2009 年在《Communications of the ACM》第 52 卷第 4 期发表论文《Roofline, An Insightful Visual Performance Model for Multicore Architectures》，将处理器峰值算力、片外内存带宽与程序计算强度统一到双对数屋顶线图中，并确立了多层天花板归因方法。

[^523-hierarchical-roofline]: Aleksandar Ilic、Frederico Pratas 与 Leonel Sousa 于 2014 年提出感知缓存层次的屋顶线模型，随后劳伦斯伯克利国家实验室的 Charlene Yang 等人将其推广为同时采集片上共享内存、二级缓存与高带宽显存计数器的 GPU 多级存储屋顶线，现已集成入主流核函数剖析工具。

[^523-amdahl-rules]: 基因·阿姆达尔于 1970 年前后总结出通用大型机的资源配比经验准则（每 $1\text{ MIPS}$ 算力配 $1\text{ MB}$ 主存与 $1\text{ Mbit/s}$ 输入输出带宽）；随着二维矩阵阵列算力增速远超芯片引脚带宽增速，当代加速器的平衡点较早期平衡机器抬升了两个数量级以上。

[^523-kaplan-chinchilla]: Jared Kaplan 等人（2020 年）与 Jordan Hoffmann 等人（2022 年 Chinchilla 论文）在推导神经语言模型缩放定律时系统确立了稠密 Transformer 前向约 $2 N$、反向约 $4 N$、单词元训练约 $6 N$ 次浮点运算的核算口径。

[^523-palm-mfu]: Aakanksha Chowdhery 等人在 PaLM 论文附录中正式提出以不含重计算的算法必需最小浮点运算速率除以硬件标称峰值来定义模型算力利用率（MFU），消除了激活重计算策略差异造成的硬件利用率不可比偏差。
