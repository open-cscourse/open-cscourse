# 局部性与通信优化

在 3.3.1 与 3.3.3 中，我们看到现代处理器依靠多级高速缓存弥合算术单元与片外主存之间的百倍延迟鸿沟，并通过硬件缓存一致性协议维护多核私有缓存的数据视图统一；在 5.2.3 的屋顶线模型中，本章统一的 16 核 `3.0 GHz` 双精度服务器拥有 `1536 GFLOP/s` 峰值算力与 `100 GB/s` 主存带宽，平衡点达 `15.36 FLOP/B`，意味着每从主存搬运 `1` 字节数据必须在片上支撑十五次以上浮点运算，算术部件才免于空等；在 5.2.5 中，循环展开、多累加器与单指令多数据流向量化打开了单核每周期 `32 FLOP` 的执行吞吐上限。当算术流水线的并行潜力被充分调动后，限制系统端到端速度与能效的核心矛盾便集中到数据移动上，既涵盖单核跨越寄存器、各级缓存与主存的垂直数据搬运，也涵盖多核跨片上互连与分布式节点跨网络链路的水平数据通信。如何在保持数学语义不变的前提下重塑访存次序、内存数据结构与并行划分拓扑，把垂直访存流量与水平通信争用同步压至物理下界附近，构成了本小节的核心问题。全节逻辑脉络如下图所示。

![本小节的逻辑结构导图。从存储层次带宽墙与多核一致性开销出发，依次建立循环级缓存友好代码变换、内存数据布局与理想缓存渐近访存下界理论，以及多核伪共享争用消除与避免通信的并行划分方法，衔接后续加速器核函数与分布式训练系统。](fig/roadmap.svg){width=94%}

全节第一部分将聚焦循环级的缓存友好代码变换。该部分将从 `64 B` 缓存行突发传输机制出发，定量推导跨步访问造成有效带宽按 $1 / \min(k, 8)$ 坍塌并打断硬件流式预取的物理过程，依次剖析循环交换、循环融合与缓存分块三大循环变换，阐明如何消除跨行跳跃、省去中间数组主存往返并将稠密矩阵乘的计算强度向右推过 `15.36 FLOP/B` 平衡点，同时界定过度融合引发寄存器溢出与组相联冲突的边界。

确立循环次序改造准则后，第二部分将深入内存数据结构设计与渐近访存复杂度理论。该部分将定量对比结构体数组、数组结构体与混合分块布局在单字段扫描及连续向量加载下的缓存行有效载荷利用率，讲解结构体字段重排对齐、连续内存池紧凑化与二维莫顿 Z 阶空间填充曲线，引入弗里戈等人的理想缓存模型及洪加威与孔祥重的红蓝卵石博弈证明矩阵乘的 $\Omega(N^3 / (B \sqrt{M}))$ 访存下界，并对比显式调参的缓存感知分块与自动拟合多级缓存的缓存无关递归分治算法。

第三部分将把单核垂直局部性推广至多核共享内存与多机分布式系统的水平通信与争用优化。该部分将结合 MESI 缓存一致性状态机剖析伪共享触发的无效化风暴与缓存行乒乓效应，给出 `64 B` 对齐填充与线程私有累加器两级根除方案；结合通用扩展性定律中的争用系数 $\alpha$ 与一致性串扰系数 $\beta$，设计分片锁、每线程本地缓冲归约与读多写少无锁快照；最后阐述避免通信的并行矩阵划分与非阻塞双缓冲流水线重叠机制，展示二维与 2.5D 划分如何利用表面积与体积比逐级降低跨处理器通信量。

读完本小节，读者应当能够推导 `64 B` 缓存行传输下跨步访问带宽坍塌规律，运用循环交换、循环融合与缓存分块改造数值循环并核算屋顶线计算强度跃迁；能够计算结构体数组、数组结构体与混合分块布局的缓存行利用率，运用连续内存池与莫顿 Z 阶曲线改善数据局部性，并阐明理想缓存模型、红蓝卵石访存下界以及缓存感知与缓存无关分治算法的机理；能够诊断并消除多核 MESI 伪共享与锁串行争用，推导一维、二维与 2.5D 并行矩阵乘的通信量缩放规律，并掌握计算与非阻塞通信双缓冲重叠的设计准则（正文末尾附有简明参考解答，供学完对照自检）。

## 缓存友好的代码

编写缓存友好代码的起点是理解硬件存储层次搬运数据的最小物理粒度。如 3.3.1 所述，访存局部性包含两个正交维度，时间局部性（temporal locality）指刚被访问过的数据在短期内极可能被再次访问，如内层循环反复读写的累加器或常驻片上的矩阵子块；空间局部性（spatial locality）指某地址被访问后其紧邻地址的数据在短期内也极可能被依次访问，如按连续下标扫描的一维数组。

现代处理器在各级缓存与片外动态随机存取存储器（DRAM）之间交换数据时，始终以固定长度的缓存行（cache line）作为不可分割的最小突发传输与标记管理单元。在本章统一的 16 核 `3.0 GHz` 双精度服务器上，缓存行宽度为 $L_{\text{line}} = 64\text{ B}$，恰可容纳 $B = 64 / 8 = 8$ 个连续存放的 `8 B` 双精度浮点数（`FP64`）。每当核心读某地址发生缓存缺失，内存控制器便一次性将包含该地址的整条对齐 `64 B` 缓存行搬入片上。顺序扫描在承受首元素一次缺失后，紧随其后的 $7$ 个双精度元素均在一级数据缓存（L1D，命中延迟约 `1.3 ns`）内直接命中，缓存行有效载荷利用率达 `100%`。

一旦代码按固定元素间隔跳跃读写，总线有效带宽便急剧折损。跨步访问（stride-$k$ access，指循环按固定步长 $k \ge 1$ 个元素跳跃访问序列 `a[0], a[k], a[2*k], ...`）是破坏空间局部性的典型根源。设单元素占 $s = 8\text{ B}$，每条缓存行含 $B = L_{\text{line}} / s = 8$ 个元素。扫描跨度远超缓存容量的大数组时，$k = 1$ 消费每条缓存行的全部 $8$ 个元素；$k = 2$ 每条缓存行仅消费 $4$ 个元素（`32 B`），其余半行在未被读取的情况下随替换丢弃，有效载荷利用率跌至 $1/2$；$k = 4$ 利用率跌至 $1/4$；一旦 $k \ge 8$（字节跨度 $8 k \ge 64\text{ B}$），每次读取都落入全新缓存行，硬件搬入 `64 B` 却仅消费 `8 B`，空间利用率触底坍塌至八分之一。一般地，跨步访问的缓存行空间利用率 $\eta(k)$ 与可持续有效带宽 $B_{\text{eff}}(k)$ 服从

$$\eta(k) = \frac{1}{\min(k,\; L_{\text{line}} / s)} = \frac{1}{\min(k,\; 8)}, \qquad B_{\text{eff}}(k) = B_{\text{peak}} \cdot \eta(k)$$

大步长跨步访问还会触发两重微架构次生惩罚。其一是干扰硬件流式预取器（hardware stream prefetcher，见 3.3.2）。硬件预取器监测等差缺失地址提前拉取后续缓存行，但为避免投机访问触发非法页异常，硬件严禁跨越 `4 KiB`（`4096 B`）虚拟页边界预取；当 $k \ge 512$（字节步长 $\ge 4096\text{ B}$）时，每次访问直跳新页，预取器完全停摆。其二是转译后备缓冲器（TLB，见 4.1.6）颠簸，原本每 $512$ 个双精度元素才查一次页表缓存，退化为每读 $1$ 个元素就占用一个 TLB 表项，极易引发多级页表遍历停顿。

此处选取 16 核服务器（主存带宽 `100 GB/s`、`64 B` 缓存行、`8 B` 双精度元素）上步长从 $k = 1$ 增至 $k = 64$ 的长数组扫描作为示例。之所以选择该步长序列，是因为它完整覆盖了缓存行满载、半满折损直至单行单元素触底的区间，可直接验证 $1 / \min(k, 8)$ 坍塌规律（完整代码与测试见本小节目录 `code/locality_comm.py` 与 `code/test.py`）。$k = 1, 2, 4, 8, 64$ 时的有效带宽依次为 `100.0 GB/s`、`50.0 GB/s`、`25.0 GB/s`、`12.5 GB/s` 与 `12.5 GB/s`。配套核算函数 `stride_bandwidth_efficiency` 如下所示。

```python
def stride_bandwidth_efficiency(
    stride_elems: int, elem_bytes: int = 8, line_bytes: int = 64, peak_bw_gbps: float = 100.0,
) -> dict[str, float]:
    """核算跨步访问下每条缓存行的有效载荷利用率与可持续有效带宽。"""
    elems_per_line = line_bytes // elem_bytes
    utilization = 1.0 / float(min(stride_elems, elems_per_line))
    return {"elems_per_line": float(elems_per_line),
            "useful_bytes_per_line": line_bytes * utilization,
            "utilization": utilization, "effective_bw_gbps": peak_bw_gbps * utilization}
```

针对多维数值循环的局部性缺陷，系统编程提炼出循环交换、循环融合与缓存分块三项经典循环级变换，其访存机理如下图所示。

![稠密矩阵乘法在三种循环结构下的访存轨迹、缓存行有效载荷及循环融合机制对比。左面板展示 i-j-k 顺序内层按列跨整行读取矩阵 B 导致每条 64 B 缓存行仅消费 8 B；中面板展示 i-k-j 循环交换将内层改为步长 1 连续扫描使计算强度提升八倍；右面板展示满足容量约束的二维缓存分块实现片上 b 倍数据复用并越过屋顶线平衡点；底部横幅展示循环融合省去中间数组主存往返及容量冲突边界。](fig/gemm_loop_tiling.svg){width=94%}

第一项变换是循环交换（loop interchange，指在不破坏循环携带依赖的前提下调换嵌套循环内外次序，使最内层循环沿多维数组的内存连续维度推进）。C、C++ 与主流张量框架默认采用行优先存储（row-major order），同行相邻列元素 `B[k][j]` 与 `B[k][j+1]` 地址紧邻，同列相邻行元素 `B[k][j]` 与 `B[k+1][j]` 则相隔整行 $8 N$ 字节。取 $N = 2048$ 的双精度方阵乘法 $C_{i,j} \leftarrow C_{i,j} + \sum_k A_{i,k} B_{k,j}$ 分析，单矩阵占 $32\text{ MiB}$（超出全芯片 `24 MiB` 三级缓存），单行占 `16 KiB`（可完整装入单核 `48 KiB` L1D）。

在朴素 `i-j-k` 内积顺序中，最内层循环变量为 `k`。此时 `C[i][j]` 驻留寄存器，`A[i][k]` 沿行步长 $1$ 扫描且整行驻留 L1D，唯独 `B[k][j]` 沿列每步跳跃 `16 KiB`（跨越 $4$ 个内存页）。扫完一列触碰的 `128 KiB` 缓存行冲刷 L1D，扫完一整轮 $j$ 的 `32 MiB` 矩阵 $B$ 更将 L3 彻底冲刷。结果内层每做一次乘加（`2 FLOP`）都因 `B[k][j]` 缺失从主存搬入整条 `64 B` 缓存行且仅用 `8 B`，主存计算强度跌至 $I_{\text{ijk}} \approx 2 / 64 = 1 / 32\text{ FLOP/B}$，16 核屋顶上限仅 $100 \times (1 / 32) = 3.13\text{ GFLOP/s}$（不足峰值的 `0.21%`）。将内两层交换为 `i-k-j` 顺序后，`A[i][k]` 提至内层循环外驻留标量寄存器，输出单行 `C[i][0..N-1]`（`16 KiB`）在整个 `k` 周期内常驻 L1D，内层 `j` 对 `B[k][j]` 变为步长 $1$ 的连续扫描。每搬入一条 `64 B` 缓存行，全部 $8$ 个元素被悉数消费完成 `16 FLOP`，流式预取与 8 路 512 位 SIMD 向量化（见 2.3.5 与 5.2.5）顺畅激活，计算强度提升八倍至 $I_{\text{ikj}} \approx 16 / 64 = 1 / 4\text{ FLOP/B}$，整机带宽上限升至 `25.0 GFLOP/s`。

第二项变换是循环融合（loop fusion，指合并迭代范围相同、先后顺序扫描同一批大数组的相邻独立循环，使上游产出的中间值直接在寄存器内交给下游消费）。例如对长度 $N = 10^7$（单数组 `80 MB` > `24 MiB` L3）的双精度数组先后执行 `for i: y[i] = a * x[i] + b` 与 `for i: z[i] = y[i] * y[i]`。分立两趟执行时，第一趟写出的中间数组 `y` 在扫到末尾前早已被挤回主存，第二趟必须再从主存重读一遍 `y`，每元素产生至少 `32 B`（计入写分配预读则达 `48 B`）主存流量；融合为单趟 `for i: t = a * x[i] + b; z[i] = t * t` 后，临时标量 `t` 驻留寄存器，省去中间数组 `y` 的主存往返，流量减半至 `16 B`（写分配下 `24 B`）。不过融合受片上硬件资源边界制约，若盲目将十余个独立数组流揉进单个巨型循环，活跃变量超出 32 个 AVX-512 向量寄存器会引发寄存器溢出（见 5.2.5），并发跨数组访问超出 L1D 的 8 路或 12 路组相联度会引发冲突颠簸（见 3.3.1），并发流数超出硬件预取器流表上限也会导致预取失效，此时应反向实施循环分裂（loop fission）。

第三项变换是缓存分块（cache tiling / blocking，指将长循环切分为边长 $b$ 的小块循环，令内层活跃子块工作集完整驻留高速缓存并在被驱逐前完成全部复用）。`i-k-j` 顺序虽消除了空间浪费，但每推进一行 `i` 仍需重读整张 `32 MiB` 的矩阵 $B$，计算强度仅 `0.25 FLOP/B`。将矩阵切为 $(N / b) \times (N / b)$ 个 $b \times b$ 子块后，内三层循环每步仅触及 $C_{i_0, j_0}$、$A_{i_0, k_0}$ 与 $B_{k_0, j_0}$ 三个子块。只要块宽 $b$ 满足容量约束

$$3 \times b^2 \times 8\text{ B} \le M_{\text{bytes}}$$

输出块 $C_{i_0, j_0}$ 便全程常驻缓存，每步新搬入的 $A_{i_0, k_0}$ 与 $B_{k_0, j_0}$（共 $16 b^2$ 字节）在片上各被重复使用 $b$ 次以支撑 $2 b^3\text{ FLOP}$。当 $N \gg b$ 时，总主存流量由 `i-k-j` 的 $8 N^3$ 字节压缩约 $b / 2$ 倍至 $16 N^3 / b$ 字节（相较单核同时重读 $A, B$ 的无缓存基准则整整减少 $b$ 倍），实际计算强度升至 $I_{\text{tiled}}(b) = (2 b^3) / (16 b^2) = b / 8\text{ FLOP/B}$。取 $b = 64$ 时三块占 `96 KiB`，强度升至 `8.0 FLOP/B`；取 $b = 128$ 时三块占 `384 KiB`（稳驻单核 `1 MiB` L2 缓存），强度达 `16.0 FLOP/B`，向右跨过 `15.36 FLOP/B` 平衡点进入算力受限区。下表汇总了 $N = 2048$ 双精度方阵乘法的四阶演进账本。

| 循环组织形态 | 主导主存传输行为 | 近似主存总流量 | 缓存行有效载荷 | 实际计算强度 $I$ | 16 核屋顶吞吐上界 |
| --- | --- | --- | --- | --- | --- |
| `i-j-k` 朴素内积 | $B$ 按列跨行每步缺失整条 `64 B` | $64 N^3 \approx 512\text{ GiB}$ | `12.5%` | `0.03125 FLOP/B` | `3.13 GFLOP/s`（带宽受限） |
| `i-k-j` 循环交换 | $B$ 逐行步长 $1$ 重读 $N$ 遍 | $8 N^3 \approx 64\text{ GiB}$ | `100%` | `0.25 FLOP/B` | `25.0 GFLOP/s`（带宽受限） |
| 二维分块（$b = 64$） | 子块在 L2 内复用 $64$ 次 | $16 N^3 / 64 \approx 2.0\text{ GiB}$ | `100%` | `8.0 FLOP/B` | `800 GFLOP/s`（带宽受限） |
| 二维分块（$b = 128$） | 子块在 L2 内复用 $128$ 次 | $16 N^3 / 128 \approx 1.0\text{ GiB}$ | `100%` | `16.0 FLOP/B` | `1536 GFLOP/s`（越过平衡点） |

## 数据布局与缓存复杂度

循环变换在既定数组上调整语句次序，而在处理多字段复合对象、动态链表或多维空间网格时，数据结构自身的物理内存布局决定了缓存行有效载荷的上限。乌尔里希·德雷珀（Ulrich Drepper）指出，围绕缓存行与页表重塑数据布局往往能取得远超局部指令微调的吞吐收益[^526-drepper-memory-2007]。

面向对象代码最常采用结构体数组（Array of Structures，简称 AoS，即将单实体的全部字段封装为一个结构体，再连续排列 $N$ 个结构体）。设粒子结构体含位置、速度、质量 `mass` 与电荷共 $8$ 个 `FP64` 字段，单结构体恰占 `64 B`。当某核函数仅扫描全部粒子的 `mass` 字段时，AoS 每搬入一条 `64 B` 缓存行仅消费 `8 B` 热字段，其余 `56 B` 冷字段陪跑浪费了八分之七的带宽与缓存容量；同时相邻粒子的 `mass` 相隔 `64 B`，无法使用单指令连续 512 位 SIMD 加载，只能退回高延迟的跨步收集指令 `VGATHERDPD`（见 2.3.5 与 5.2.5）。

将其转置为数组结构体（Structure of Arrays，简称 SoA，即将同名字段各自抽离为独立的连续一维数组 `mass[0..N-1]`、`x[0..N-1]` 等）后，扫描 `mass` 时每条 `64 B` 缓存行紧密装满 $8$ 个有效热元素，有效载荷利用率达 `100%`，并直接匹配单条连续 SIMD 向量加载指令。但若另一路径需按随机下标读写单实体的全部十余个字段，纯 SoA 需跨越十余个大数组并发打开多个虚拟页，易诱发 TLB 缺失。兼顾两者的工程方案是混合分块布局（Array of Structures of Arrays，简称 AoSoA），以硬件 SIMD 向量宽度 $V$（512 位 `FP64` 取 $V = 8$）为单位将每 $8$ 个实体打包为一个宏块，块内依次连续存放 `x[8]`、`y[8]`……`mass[8]`。这样单字段扫描时每个字段子块仍精确占满整条 `64 B` 缓存行供连续 SIMD 满载读取，随机访问单实体全部字段时同组数据也收敛在同一个 `4 KiB` 页内。三种布局与二维空间填充曲线原理如下图所示。

![单字段扫描下结构体数组 AoS、数组结构体 SoA 与混合分块布局 AoSoA 的 64 B 缓存行有效载荷对比，以及右侧二维莫顿 Z 阶空间填充曲线的位交织地址映射。左侧展示四字段双精度结构体扫描单字段时 AoS 仅利用四分之一缓存行且受制于收集指令，SoA 与 V=8 分块的 AoSoA 则达到百分之百有效载荷与单指令连续向量加载；右侧展示莫顿 Z 曲线令任意二的幂次二维子块在一维内存中连续存放。](fig/data_layout_aos_soa.svg){width=94%}

此处选取含 $10^6$ 条粒子记录、每条记录含 $8$ 个 `8 B` 字段、仅扫描单个质量字段的场景作为示例。之所以选择百万条 `64 B` 记录，是因为 `64 MB` 总体积完全穿透三级缓存，能准确度量主存总线的真实传输量差异（见 `code/locality_comm.py`）。AoS 需搬运 `64.0 MB`（有效载荷 `12.5%`），而 SoA 仅传输 `8.0 MB`（有效载荷 `100%`），主存流量直降 `8.0` 倍。配套核算函数 `aos_vs_soa_traffic` 如下所示。

```python
def aos_vs_soa_traffic(
    num_records: int, field_bytes: list[int], active_fields: list[int], line_bytes: int = 64,
) -> dict[str, float]:
    """对比结构体数组 AoS 与数组结构体 SoA 在扫描部分热字段时的主存缓存行传输量。"""
    max_align = max(field_bytes)
    struct_stride = ((sum(field_bytes) + max_align - 1) // max_align) * max_align
    useful_total = float(num_records * sum(field_bytes[idx] for idx in active_fields))
    aos_bytes = float(math.ceil((num_records * struct_stride) / line_bytes) * line_bytes)
    soa_lines = sum(math.ceil((num_records * field_bytes[idx]) / line_bytes) for idx in active_fields)
    soa_bytes = float(soa_lines * line_bytes)
    return {"struct_stride": float(struct_stride), "useful_bytes": useful_total,
            "aos_bytes": aos_bytes, "soa_bytes": soa_bytes,
            "aos_utilization": useful_total / aos_bytes,
            "soa_utilization": useful_total / soa_bytes, "traffic_reduction": aos_bytes / soa_bytes}
```

在单结构体内，硬件自然对齐要求宽 $s$ 字节的成员位于 $s$ 整数倍偏移处。交替声明 `char`（`1 B`）与 `double`（`8 B`）两次会插入两处 `7 B` 填充空洞（padding），使 `18 B` 原始数据膨胀至 `32 B`；按成员对齐宽度从大到小降序重排后体积即缩至 `24 B`，再配合冷热字段分离将低频调试字段外移，可大幅提高缓存热对象密度。对于链表与树图结构，离散 `malloc` 堆分配导致节点跨页零散分布，指针追逐因地址前后依赖使在途请求数退化为 $L = 1$（由 5.2.1 利特尔定律，每跳串行承受 `80 ns` 主存延迟，有效带宽仅 `0.10 GB/s`）；改用预分配连续数组的竞技场内存池（arena / pool allocation）并以 `4 B` 整数下标替代 `8 B` 裸指针，既压缩一半指针体积，又令相邻节点紧凑落入相邻缓存行以激活预取。对于二维或三维网格，莫顿 Z 阶曲线（Morton Z-order curve）对坐标 $(x, y)$ 的二进制位执行奇偶位交织映射 $z = (\dots y_1 x_1 y_0 x_0)_2$，使任意 $2^m \times 2^m$ 二维正方形子象限在一维内存中严格占据长度 $4^m$ 的连续区间，消除了行优先存储按列遍历的跨步惩罚，配套函数 `morton2d_encode` 如下所示。

```python
def morton2d_encode(x: int, y: int, bits: int = 16) -> int:
    """通过位交织将二维网格坐标 (x, y) 映射为一维莫顿 Z 阶曲线线性索引。"""
    z = 0
    for bit in range(bits):
        z |= ((x >> bit) & 1) << (2 * bit)
        z |= ((y >> bit) & 1) << (2 * bit + 1)
    return z
```

为建立独立于具体机型的渐近访存下界标尺，1999 年马泰奥·弗里戈（Matteo Frigo）、查尔斯·莱瑟森（Charles E. Leiserson）、哈拉尔德·普罗科普（Harald Prokop）与斯里达尔·拉马钱德兰（Sridhar Ramachandran）提出了理想缓存模型（Ideal-Cache Model）[^526-frigo-cache-oblivious-1999]。模型由容量为 $M$ 个元素的全相联快速缓存与无界慢速主存组成，按每行 $B$ 个元素传输，采用最优离线替换策略并满足高瘦缓存假设（tall-cache assumption，$M = \Omega(B^2)$，确保缓存足以同时驻留 $B \times B$ 二维微块的 $B$ 条缓存行），以缓存行缺失总次数定义缓存复杂度（亦称 I/O 复杂度）$Q(N; M, B)$。由竞争分析定理，容量 $2 M$ 的硬件 LRU 缺失数不超过容量 $M$ 理想替换缺失数的 $2$ 倍，故渐近阶可平迁至真实 LRU 硬件。在该模型下，一维顺序扫描复杂度为 $\Theta(N / B)$；满足高瘦假设的分块矩阵转置复杂度为 $\Theta(N^2 / B)$（未分块朴素转置在 $N > M / B$ 时退化至 $\Theta(N^2)$）。理想缓存模型、红蓝卵石下界与缓存无关分治如下图所示。

![理想缓存模型、红蓝卵石几何体积访存下界与缓存无关递归二分矩阵分治原理图。左半图展示容量 M、行宽 B 的两级理想缓存抽象，以及基于卢米斯与惠特尼几何投影不等式导出的矩阵乘访存下界；右半图展示不含任何硬件容量参数的递归二分分治树如何在 L3、L2 与 L1 拟合阈值层自然收敛，使同一份代码在所有缓存层级同时达到渐近最优访存阶。](fig/ideal_cache_oblivious.svg){width=94%}

对执行 $N^3$ 次标量乘加的经典稠密矩阵乘法，洪加威（Jia-Wei Hong）与孔祥重（H. T. Kung）于 1981 年利用红蓝卵石博弈（Red-Blue Pebble Game，至多 $M$ 颗红卵石代表快速缓存驻留元素，蓝卵石代表主存元素）证明了严格的访存下界[^526-hong-kung-1981]。将算法执行序列切分为每发生 $M$ 次主存元素读写的连续时间段，任意单段内核心能触及的片上旧留存与新换入元素总计不超过 $2 M$ 个，故在 $A, B, C$ 三个二维下标平面上的有效投影面积均不超过 $2 M$。由三维卢米斯与惠特尼（Loomis-Whitney）几何不等式，单段内能完成的三维格点 $(i, j, k)$ 乘加次数至多为 $\sqrt{(2 M)^3} = 2\sqrt{2}\, M^{3/2}$。覆盖全部 $N^3$ 次乘加至少需 $\Omega(N^3 / M^{3/2})$ 个时间段，每段传输 $M$ 个元素即 $M / B$ 条缓存行，由此导出任何经典矩阵乘不可逾越的缓存复杂度下界

$$Q_{\text{GEMM}}(N; M, B) = \Omega\!\left(\frac{N^3}{B \sqrt{M}} + \frac{N^2}{B}\right)$$

显式按某级缓存容量 $M$ 设定块宽 $b \approx \sqrt{M / 3}$ 的缓存感知（cache-aware）分块算法虽能达到 $\Theta(N^3 / (B \sqrt{M}))$，但硬编码参数难以跨机型移植，也难以同时适配多级共享缓存。弗里戈等人的缓存无关（cache-oblivious）矩阵乘完全不编码参数 $M$ 与 $B$，仅在每步递归中找出当前三维子区间 $(\Delta i, \Delta j, \Delta k)$ 的最长边从中点折半拆为两个子调用，直至极小常数叶阈值 `base_thr`（仅用于摊薄调用开销并与寄存器微核衔接）。在递归树逐层折半途中，对任意未知容量 $M_k$ 的缓存层级（L1、L2 或 L3），必在唯一临界规模 $n_0 = \Theta(\sqrt{M_k})$ 处首次满足 $3 n_0^2 \le M_k$ 使整个子树常驻该级缓存（仅需 $O(n_0^2 / B)$ 次冷缺失）；临界层之上按 $Q(n) = 8 Q(n / 2) + O(1)$ 展开，使同一份无参代码在所有缓存层级同时达到 $\Theta(N^3 / (B \sqrt{M_k}))$ 渐近最优阶。

此处选取 $N = 32$ 双精度矩阵乘在理想 LRU 缓存模拟器（`line_bytes = 64` 即 $B = 8$，基准容量 `2048 B` 即 $M = 256$ 元素）上的缺失计数作为示例。之所以选择该微缩比例，是因为单行 `256 B` 装入缓存而整矩阵 `8192 B` 溢出缓存，与真实服务器拓扑同构（见 `code/locality_comm.py` 与 `code/test.py`）。四种实现数值误差低于 $10^{-12}$，缺失次数由 `i-j-k` 的 `34048` 次经 `i-k-j` 降至 `4352` 次，再经 $b = 8$ 显式分块降至 `1152` 次（吻合理论估计 `1015` 次）；无参递归函数 `gemm_oblivious_rec` 取得 `1280` 次缺失，且不改代码将缓存容量由 `1024 B` 扩至四倍 `4096 B` 时，缺失数自动由 `1840` 减半至 `920`，精确符合 $\sqrt{4} = 2.00$ 倍缩放律。配套递归核函数如下所示。

```python
def gemm_oblivious_rec(
    a: list[float], b: list[float], c: list[float], n: int,
    box: tuple[tuple[int, int], tuple[int, int], tuple[int, int]],
    cache: IdealLRUCache, base_thr: int = 4,
) -> None:
    """不编码任何硬件缓存容量参数的递归二分缓存无关矩阵乘核函数。"""
    (i0, i1), (j0, j1), (k0, k1) = box
    spans = (i1 - i0, j1 - j0, k1 - k0)
    if max(spans) <= base_thr:
        _gemm_leaf(a, b, c, n, i0, i1, j0, j1, k0, k1, cache)
        return
    axis = spans.index(max(spans))
    lo, hi = box[axis]
    for sub in ((lo, (lo + hi) // 2), ((lo + hi) // 2, hi)):
        gemm_oblivious_rec(a, b, c, n, box[:axis] + (sub,) + box[axis + 1:], cache, base_thr)
```

## 并行程序的通信与争用

当程序扩展至多核共享内存处理器与多节点分布式集群，单核跨越存储层级的垂直搬运便延伸为执行体之间的水平数据通信与同步争用，其核心机理与工程消除方案如下图所示。

![多核 MESI 缓存一致性伪共享乒乓失效隔离，以及避免通信的一维、二维与 2.5D 并行矩阵划分与双缓冲重叠时间线。左半图展示多个核心高频修改共处同一条 64 B 缓存行内的独立数组槽位时引发的独占权争夺与失效风暴，以及通过 64 B 对齐填充、线程私有寄存器累加和分片锁消除串扰的方案；右半图展示二维与 2.5D 矩阵划分依靠表面积与体积比逐级降低每处理器通信量，并通过非阻塞异步传输与双缓冲计算流水线隐藏通信耗时。](fig/false_sharing_ca_parallel.svg){width=94%}

多核编程中最隐蔽的性能杀手是伪共享（false sharing，指多个线程无锁高频修改逻辑上互不相干的独立变量，仅因它们在物理地址上共处同一条 `64 B` 缓存行内，迫使硬件一致性协议将该行在多核私有缓存间反复作废搬运）。依 3.3.3 的 MESI 协议，缓存一致性以整条 `64 B` 缓存行为最小追踪单元；任意核心写入行内哪怕 `1` 字节，都必须广播独占读取请求（RFO）将其他核心持有的该行副本强制置为无效态 `I`，自身方能升为已修改态 `M`。若 8 个线程高频更新紧凑全局数组 `int64_t counts[8]` 中的各自槽位 `counts[tid]++`，`8` 个 `8 B` 计数器恰好挤在同一条 `64 B` 缓存行内。核心 0 刚写完 `counts[0]`，核心 1 写偏移 `+8 B` 处的 `counts[1]` 即触发整行冲突夺权，引发跨片上互连（单跳数十纳秒）的缓存行乒乓效应（cache-line ping-pong）与无效化风暴，使多核耗时反慢于单核，在 5.2.2 硬件计数器中呈现极高的跨核已修改行命中（HITM）。根除手段有两级，一是在数据结构上用 `alignas(64)`（考虑相邻行预取器时可取 `128 B`）填充对齐，令每线程写入结构独占缓存行；二是在热循环内改用线程私有栈变量（寄存器累加器）做无通信累加，循环结束后仅向共享数组写回一次。

此处选取 `8` 线程对各自 `8 B` 计数器交错递增 `1000` 次的 MESI 模拟器作为示例。之所以选择 `8` 线程与 `8 B` 步长，是因为它们恰填满一条 `64 B` 缓存行，能直观对比三种写法的总线账本（见 `code/locality_comm.py`）。紧凑排列触发 `7999` 次跨核无效化与 `8000` 次总线行传输；按 `64 B` 对齐后无效化次数直接归零（仅 `8` 次冷加载）；采用线程私有累加器在末尾合并同样仅发生 `7` 次无效化与 `8` 次传输，开销削减千倍。配套模拟函数如下所示。

```python
def simulate_mesi_false_sharing(
    num_threads: int, updates_per_thread: int, stride_bytes: int,
    line_bytes: int = 64, use_local_acc: bool = False,
) -> dict[str, int]:
    """模拟多核 MESI 协议下各线程更新各自独立计数器时的缓存行无效化与总线传输次数。"""
    states: list[dict[int, str]] = [{} for _ in range(num_threads)]
    invalidations, bus_transfers = 0, 0
    for _ in range(1 if use_local_acc else updates_per_thread):
        for tid in range(num_threads):
            line = (tid * stride_bytes) // line_bytes
            if states[tid].get(line, "I") != "M":
                bus_transfers += 1
                for ot in range(num_threads):
                    if ot != tid and states[ot].pop(line, "I") != "I":
                        invalidations += 1
                states[tid][line] = "M"
    return {"invalidations": invalidations, "bus_transfers": bus_transfers,
            "coherence_bytes": bus_transfers * line_bytes}
```

当多线程必须修改同一逻辑共享结构时，5.1.4 的互斥锁与硬件原子读改写指令（`LOCK XADD`、比较并交换 CAS，见 5.1.5）都会遭遇真共享争用。原子指令同样要求底层独占目标 `64 B` 缓存行的 `M` 态，高并发热点地址上的 CAS 失败重试广播与互斥锁临界区排队分别推高了 5.2.1 冈瑟通用扩展性定律 $C(P) = P / [1 + \alpha (P - 1) + \beta P (P - 1)]$ 中的二次一致性串扰系数 $\beta$ 与一次串行争用系数 $\alpha$，令吞吐越过 $P^* = \sqrt{(1 - \alpha) / \beta}$ 后倒退下滑。工程化解之道包含三项设计，第一是分片锁（lock striping），将共享表拆为 $S \ge 4 P$ 个各自按 `64 B` 对齐的独立分片以稀释碰撞率；第二是每线程本地缓冲与分批归约（如 `jemalloc` 线程缓存与私有直方图缓冲），攒满整批再执行一次合并以分摊同步税；第三是读多写少场景采用不可变快照原子换指针（读拷贝更新 RCU 思想），令海量读线程长期共享只读 `S` 态缓存行。

推广至分布式多节点集群，跨网消息耗时服从霍克尼方程 $T_{\text{comm}} = \alpha_{\text{net}} N_{\text{msg}} + Q_{\text{bytes}} / B_{\text{net}}$（见 5.1.7 与 5.2.1）。格雷·巴拉德（Grey Ballard）与詹姆斯·德梅尔（James Demmel）等人创立了避免通信的并行算法（communication-avoiding algorithms）体系[^526-ballard-ca-2011]。以 $P$ 处理器并行计算 $N \times N$ 矩阵乘 $C = A B$（每处理器算力工作量恒为 $2 N^3 / P$）为例，一维行块划分将矩阵切成 $P$ 条横带，每处理器为算完本地输出横带必须沿环路收齐其余 $P - 1$ 份右矩阵 $B$ 条带，通信元素数高达 $\frac{P - 1}{P} N^2 = \Theta(N^2)$，不随 $P$ 增加而缩减。改用 $\sqrt{P} \times \sqrt{P}$ 网格的二维棋盘划分（如 SUMMA 算法）后，依靠正方形更小的表面积与体积比，每处理器仅在规模 $\sqrt{P}$ 的行子网与列子网内接收广播分块，通信元素数骤降 $\Theta(\sqrt{P})$ 倍至 $2 \frac{\sqrt{P} - 1}{P} N^2 = \Theta(N^2 / \sqrt{P})$，达到无额外内存冗余时的理论下界。若集群内存允许存放 $c \in [1, P^{1/3}]$ 份输入副本，埃德加·所罗门尼克（Edgar Solomonik）与德梅尔提出的 2.5D 复制划分[^526-solomonik-25d-2011]组织 $\sqrt{P / c} \times \sqrt{P / c} \times c$ 三维网格，每层分担 $1 / c$ 内积步并在末尾跨 $c$ 层做一次规约散射，将每处理器通信量再压低约 $\sqrt{c}$ 倍至 $\frac{2(\sqrt{P / c} - 1) + (c - 1)}{P} N^2 = \Theta(N^2 / \sqrt{c P})$。三种划分渐近阶对照如下表。

| 并行划分拓扑 | 处理器逻辑网格 | 每处理器内存占用 | 每处理器通信元素量 | 同步消息轮数阶 |
| --- | --- | --- | --- | --- |
| 1D 行块划分 | $P \times 1$ | $\Theta(N^2 / P)$ | $\frac{P - 1}{P} N^2 = \Theta(N^2)$ | $\Theta(P)$ |
| 2D 棋盘划分（SUMMA） | $\sqrt{P} \times \sqrt{P}$ | $\Theta(N^2 / P)$ | $2 \frac{\sqrt{P} - 1}{P} N^2 = \Theta(N^2 / \sqrt{P})$ | $\Theta(\sqrt{P})$ |
| 2.5D 避免通信划分 | $\sqrt{P / c} \times \sqrt{P / c} \times c$ | $\Theta(c N^2 / P)$ | $\Theta(N^2 / \sqrt{c P})$（$1 \le c \le P^{1/3}$） | $\Theta(\sqrt{P / c} + \log c)$ |

压缩通信总量之后，系统层进一步通过非阻塞通信与双缓冲流水线重叠（double buffering）隐藏网络延迟。为输入分块配置 `buf[0]` 与 `buf[1]` 乒乓双缓冲区，在算术核心计算 `buf[k % 2]` 当前块的同时，由独立网卡直接内存访问（DMA）引擎通过非阻塞异步调用（如 `MPI_Isend` / `MPI_Irecv` 或异步集合通信流）并行预收第 $k + 1$ 块填入 `buf[(k + 1) % 2]`，将单步墙钟耗时由阻塞串行的 $T_{\text{comp}} + T_{\text{comm}}$ 压缩至 $\max(T_{\text{comp}}, T_{\text{comm}})$。

此处选取单核峰值 `96 GFLOP/s`、网络带宽 `25 GB/s`、延迟 `2.0 us` 的集群在 `64` 核（$N = 8192, c = 4$）与 `4096` 核（$N = 16384, c = 16$）下的双精度并行矩阵乘作为示例。之所以选择这两组完全平方与完全立方核数，是因为它们直观展示了强扩展下表面积与体积比降阶以及双缓冲隐藏通信的效果（见 `code/locality_comm.py`）。`64` 核下每核计算耗时 `179.0 ms`，通信量由 1D 的 `528.5 MB` 经 2D 降至 `117.4 MB`（通信 `4.73 ms`），2.5D 再降至 `75.5 MB`（通信 `3.04 ms`），开启双缓冲后总耗时由阻塞 `183.7 ms` 压回纯计算下界 `179.0 ms`；扩至 `4096` 核时，通信量由 1D 的 `2147.0 MB` 经 2D 骤降 `32.5` 倍至 `66.1 MB`，2.5D 再降 `2.80` 倍至 `23.6 MB`。配套核算函数如下所示。

```python
def parallel_gemm_comm_cost(
    n: int, p: int, c_copies: int = 1, elem_bytes: int = 8,
    peak_per_proc_gflops: float = 96.0, alpha_us: float = 2.0, bw_gbps: float = 25.0,
) -> dict[str, dict[str, float]]:
    """对比 1D、2D 与 2.5D 并行矩阵乘每处理器通信字节量、消息轮数及双缓冲重叠耗时。"""
    t_comp_ms = (2.0 * (n ** 3) / p) / (peak_per_proc_gflops * 1e6)
    g2, g25 = math.sqrt(p), math.sqrt(p / c_copies)
    red_m = float(math.ceil(math.log2(c_copies))) if c_copies > 1 else 0.0
    specs = (("1d", float(p - 1), (p - 1.0) / p),
             ("2d", 2.0 * (g2 - 1.0), 2.0 * (g2 - 1.0) / p),
             ("2.5d", 2.0 * (g25 - 1.0) + red_m, (2.0 * (g25 - 1.0) + c_copies - 1.0) / p))
    out: dict[str, dict[str, float]] = {}
    for tag, msgs, frac in specs:
        b_vol = float(elem_bytes * (n ** 2) * frac)
        t_comm_ms = (msgs * (alpha_us * 1e-6) + b_vol / (bw_gbps * 1e9)) * 1e3
        out[tag] = {"messages": msgs, "comm_bytes": b_vol, "t_comp_ms": t_comp_ms,
                    "t_comm_ms": t_comm_ms, "t_blocking_ms": t_comp_ms + t_comm_ms,
                    "t_overlapped_ms": max(t_comp_ms, t_comm_ms)}
    return out
```

本小节建立的缓存行连续合并访存、多级分块数据复用、避免通信的多维网格划分以及计算通信双缓冲重叠原理，构成了现代高性能算子与分布式系统的共同支柱，将在 7.4.1、7.4.2 的加速器张量分块与融合注意力核函数以及 8.1.2、8.1.5 的分布式集合通信与张量并行训练架构中全面落地。

## 本节核心问题参考解答

对应开篇学习目标中的四组核心问题，下面给出简明参考解答，供学完本小节后对照自检。

关于 `64 B` 缓存行跨步带宽坍塌与三大循环级变换，主存与缓存以 `64 B`（含 `8` 个 `8 B` 双精度数）为最小传输单元，步长 $k$ 访问的空间利用率与有效带宽按 $1 / \min(k, 8)$ 坍塌至最低八分之一，跨 `4 KiB` 页边界时还会打断硬件流式预取并加剧 TLB 缺失。行优先大矩阵乘中，`i-j-k` 按列跨整行读 $B$，计算强度仅 $1 / 32\text{ FLOP/B}$；循环交换为 `i-k-j` 改为步长 $1$ 连续扫描并令 $C$ 单行驻留 L1，强度升至 $1 / 4\text{ FLOP/B}$；循环融合省去中间数组主存往返，但过度融合会引发寄存器溢出与组相联冲突；满足 $3 b^2 \times 8 \le M_{\text{bytes}}$ 的二维缓存分块令子块复用 $b$ 次，主存流量缩减约 $b$ 倍，强度升至 $b / 8\text{ FLOP/B}$，$b = 128$（`384 KiB`）即可越过 `15.36 FLOP/B` 平衡点。

关于数据结构布局与非规则多维局部性，结构体数组 AoS 在扫描少数热字段时受冷字段陪跑拖累且阻碍连续 SIMD 加载；数组结构体 SoA 将同名字段连续紧排，有效载荷达 `100%` 并匹配单指令连续向量加载；按 SIMD 宽度 $V$ 分组的混合分块 AoSoA 兼顾连续向量加载与单实体多字段同页 TLB 局部性。按对齐宽度降序重排字段可消除填充空洞，连续数组竞技场内存池可化解串行指针追逐延迟，二维莫顿 Z 阶曲线通过坐标位交织令任意 $2^m \times 2^m$ 子象限在线性内存中严格连续。

关于理想缓存模型、红蓝卵石下界及缓存感知与缓存无关对比，容量 $M$ 元素、行宽 $B$ 元素且满足高瘦假设 $M = \Omega(B^2)$ 的理想缓存模型下，顺序扫描为 $\Theta(N / B)$，分块转置为 $\Theta(N^2 / B)$；红蓝卵石博弈与卢米斯和惠特尼几何不等式证明每搬运 $O(M)$ 个元素至多支撑 $O(M^{3/2})$ 次乘加，导出经典矩阵乘缺失下界 $\Omega(N^3 / (B \sqrt{M}))$。缓存感知分块显式按单级参数 $M$ 设块宽 $b \approx \sqrt{M / 3}$，缓存无关算法则靠不含参数 $M$ 的递归二分分治自然跨过各级 $3 n_0^2 \le M_k$ 阈值，在 L1、L2、L3 同时达到 $\Theta(N^3 / (B \sqrt{M_k}))$。

关于多核伪共享争用消除、避免通信划分与双缓冲重叠，多线程高频写同一 `64 B` 缓存行内的独立变量会触发 MESI 独占请求失效风暴与缓存行乒乓，可用 `alignas(64)` 对齐隔离或线程私有寄存器累加根除。锁排队与热点原子重试分别推高通用扩展性定律系数 $\alpha$ 与 $\beta$，可借分片锁、每线程本地缓冲归约与只读快照缓解。并行矩阵乘中，2D 棋盘划分依靠表面积与体积比将每核通信量从 1D 的 $\Theta(N^2)$ 压至 $\Theta(N^2 / \sqrt{P})$，持 $c$ 份副本的 2.5D 划分再压至 $\Theta(N^2 / \sqrt{c P})$，配合非阻塞异步传输与乒乓双缓冲重叠可将单步耗时由 $T_{\text{comp}} + T_{\text{comm}}$ 压至 $\max(T_{\text{comp}}, T_{\text{comm}})$。

## 参考来源

- Randal E. Bryant 与 David R. O'Hallaron，《Computer Systems, A Programmer's Perspective》第 3 版（Pearson，2016 年），第 6 章存储器层次结构关于时空局部性、跨步访问与矩阵乘循环交换分块的经典推演
- Ulrich Drepper，What Every Programmer Should Know About Memory（Red Hat 技术长文，2007 年），关于缓存行物理机制、结构体对齐、AoS 与 SoA 向量化访存及多核 MESI 伪共享调优的系统阐述
- Jia-Wei Hong（洪加威）与 H. T. Kung（孔祥重），I/O Complexity, The Red-Blue Pebble Game，《STOC '81》（1981 年），红蓝卵石博弈与稠密矩阵乘法 $\Omega(N^3 / \sqrt{M})$ 访存下界的奠基论文
- Matteo Frigo、Charles E. Leiserson、Harald Prokop 与 Sridhar Ramachandran，Cache-Oblivious Algorithms，《FOCS '99》（1999 年），理想缓存模型、高瘦缓存假设与递归分治缓存无关算法的奠基论文
- MIT 6.172 Performance Engineering of Software Systems 公开课程（Charles E. Leiserson 与 Julian Shun 主讲），关于缓存高效数据结构、莫顿 Z 阶空间填充曲线与多核争用消除的讲义
- Grey Ballard、James Demmel、Olga Holtz 与 Oded Schwartz，Minimizing Communication in Numerical Linear Algebra，《SIAM Journal on Matrix Analysis and Applications》第 32 卷第 3 期（2011 年），以及 Edgar Solomonik 与 James Demmel，Communication-Optimal Parallel 2.5D Matrix Multiplication and LU Factorization Algorithms，《Euro-Par 2011》，避免通信的并行线性代数下界与 2.5D 复制划分算法

[^526-drepper-memory-2007]: Ulrich Drepper 于 2007 年撰写的系统文献《What Every Programmer Should Know About Memory》详尽剖析了 DRAM 行缓冲、组相联缓存、TLB、硬件预取器、结构体内存对齐以及多核 MESI 伪共享的底层交互与软件优化方法。

[^526-frigo-cache-oblivious-1999]: Matteo Frigo、Charles E. Leiserson、Harald Prokop 与 Sridhar Ramachandran 于 1999 年在 IEEE FOCS 会议发表论文《Cache-Oblivious Algorithms》，正式建立了理想缓存模型 $(M, B)$ 与高瘦缓存假设，证明不含缓存容量参数的递归分治算法可在任意多级未知缓存层次上同时取得渐近最优访存次数。

[^526-hong-kung-1981]: 洪加威（Jia-Wei Hong）与孔祥重（H. T. Kung）于 1981 年在 ACM STOC 会议发表论文《I/O Complexity, The Red-Blue Pebble Game》，首次利用计算有向无环图上的双色卵石博弈证明了标准 $O(N^3)$ 矩阵乘法与快速傅里叶变换的严格数据移动下界。

[^526-ballard-ca-2011]: Grey Ballard、James Demmel、Olga Holtz 与 Oded Schwartz 于 2011 年在《SIAM Journal on Matrix Analysis and Applications》发表综述长文《Minimizing Communication in Numerical Linear Algebra》，利用卢米斯与惠特尼几何不等式统一了串行存储层次垂直访存与并行处理器水平通信的下界证明。

[^526-solomonik-25d-2011]: Edgar Solomonik 与 James Demmel 于 2011 年在 Euro-Par 会议发表论文《Communication-Optimal Parallel 2.5D Matrix Multiplication and LU Factorization Algorithms》，提出利用 $c \in [1, P^{1/3}]$ 份受控内存副本构造三维分层网格，使每处理器通信带宽较经典二维算法再降 $\sqrt{c}$ 倍并触及并行通信下界。
