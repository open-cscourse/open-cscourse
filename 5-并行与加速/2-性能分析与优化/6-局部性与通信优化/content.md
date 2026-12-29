# 局部性与通信优化

单核指令级并行与向量化算力充分释放之后，数值程序一旦把矩阵规模推过片上末级缓存（last-level cache，简称 LLC，即多核共享的最后一级片上高速缓存）容量，朴素三重循环的实际吞吐率便立刻从算力屋顶跌落回主存带宽斜坡；而在多核共享内存路径上，多个线程无锁并发递增紧邻存放的独立计数器，端到端耗时甚至比单核串行执行还要慢上数倍。在 5.2.3 建立的屋顶线模型中，本章统一的 16 核 3.0 GHz 服务器拥有 1536 GFLOP/s 双精度峰值算力与 100 GB/s 主存带宽，算力与带宽的平衡点高达 15.36 FLOP/B。这意味着每从片外主存搬入 1 B 数据，必须在片上寄存器与各级缓存内累计支撑十五次以上浮点运算，算术流水线才免于因等待数据而停顿。在 5.2.5 利用循环展开、多累加器与向量化打开单核每周期 32 FLOP 的执行上限后，制约系统速度与能效的核心瓶颈便集中到数据移动之上。数据移动既包含单核跨越寄存器、各级缓存与主存的垂直访存流量，也包含多核跨片上互连与分布式节点跨网络链路的水平通信争用。在不改变数学结果的前提下重塑循环访存次序、内存数据结构与并行划分拓扑，将垂直流量与水平通信同步压缩至物理下界附近，是高性能软件系统设计的核心基本功。

## 缓存行粒度与循环次序变换

优化访存局部性的物理起点是硬件存储层次搬运数据的最小粒度。如 3.3.1 所述，程序的局部性体现在两个正交维度上，时间局部性（temporal locality，指刚被读写过的数据在短期内很大概率被再次访问）依靠把热数据留存在片上寄存器与缓存中减少主存往返，空间局部性（spatial locality，指某地址被访问后其紧邻地址的数据在短期内很大概率被依次访问）则依靠单次突发传输捎带相邻有用元素。

现代处理器在片上高速缓存与片外动态随机存取存储器（dynamic random-access memory，简称 DRAM，由电容阵列构成的片外主存介质）之间交换数据时，始终以固定长度的缓存行（cache line，缓存标记管理与主存突发传输的不可分割连续字节块）为单位。在本章 16 核服务器上，缓存行宽度为 $L_{\text{line}} = 64\text{ B}$，恰好容纳 $B = 64 / 8 = 8$ 个连续存放的 8 B 双精度浮点数（double-precision floating-point，简称 FP64，遵循 IEEE 754 标准的 64 位浮点格式）。当核心读取某个地址发生缓存缺失时，内存控制器会一次性把包含该地址的整条对齐 64 B 缓存行拉入一级数据缓存（level-1 data cache，简称 L1D，紧贴算术核心的最快私有数据缓存，命中延迟约 1.3 ns）。顺序扫描一维数组时，首元素承受一次缺失后，紧随其后的 7 个双精度元素均在 L1D 内直接命中，缓存行有效载荷利用率达到 100%。

一旦循环按固定元素间隔跳跃读写，总线有效带宽便随步长急剧折损。跨步访问（strided access，指按固定步长 $k \ge 1$ 个元素依次访问 `a[0]`、`a[k]`、`a[2*k]` 等离散位置）是破坏空间局部性的常见根源。设单元素占 $s = 8\text{ B}$，每条缓存行容纳 $B = L_{\text{line}} / s = 8$ 个元素。扫描总体积远超末级缓存的大数组时，$k = 1$ 可消费每条缓存行的全部 8 个元素；$k = 2$ 每条缓存行仅消费 4 个元素即 32 B，其余半行数据在未被读取的情况下便随缓存替换被丢弃，有效载荷利用率跌至 $1/2$；$k = 4$ 时利用率跌至 $1/4$；一旦 $k \ge 8$（字节跨度 $8 k \ge 64\text{ B}$），每次访存都落入一条全新的缓存行，硬件耗费 64 B 总线传输带宽却只向算术单元交付 8 B 有效载荷，空间利用率触底跌至八分之一。一般地，步长 $k$ 跨步访问的缓存行空间利用率 $\eta(k)$ 与可持续有效带宽 $B_{\text{eff}}(k)$ 满足

$$\eta(k) = \frac{1}{\min(k,\; L_{\text{line}} / s)} = \frac{1}{\min(k,\; 8)}, \qquad B_{\text{eff}}(k) = B_{\text{peak}} \cdot \eta(k)$$

大步长跳跃还会引发两重微架构次生惩罚。第一重惩罚来自硬件流式预取器（hardware stream prefetcher，监测等差缺失地址流并提前把后续缓存行拉入片上的硬件单元，见 3.3.2）。为防止投机预取触碰未映射页面而触发非法页异常，硬件预取器不会跨越 4 KiB（4096 B）虚拟内存页边界；当 $k \ge 512$（字节步长达到 4096 B）时，每次读取直接跳入新页面，流式预取完全失效。第二重惩罚来自转译后备缓冲器（translation lookaside buffer，简称 TLB，缓存虚拟页号到物理页框号映射关系的高速查找表，见 4.1.6）颠簸，原本每读 512 个双精度元素才消耗一个页表项，大步长下退化为每读 1 个元素就占用一个独立 TLB 表项，频繁触发昂贵的多级页表遍历停顿。

选取主存峰值带宽 100 GB/s、64 B 缓存行、8 B 双精度元素的服务器参数，考察步长从 $k = 1$ 递增至 $k = 64$ 的大数组扫描。该步长序列完整覆盖了缓存行满载、半行折损直至单行单元素触底的全部区间，$k = 1, 2, 4, 8, 64$ 对应的可持续有效带宽依次为 100.0 GB/s、50.0 GB/s、25.0 GB/s、12.5 GB/s 与 12.5 GB/s。核算函数 `stride_bandwidth_efficiency` 如下所示。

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

在多维稠密算子中，三重循环轴序直接决定了最内层访存步长。考虑通用矩阵乘法（general matrix multiplication，简称 GEMM，计算 $C_{i,j} \leftarrow C_{i,j} + \sum_k A_{i,k} B_{k,j}$ 的核心线性代数算子）。C、C++ 与主流深度学习框架默认采用行优先存储（row-major order，即二维数组同行相邻列元素在物理内存中紧邻排列），此时 `B[k][j]` 与 `B[k][j+1]` 相隔 8 B，而同列相邻行 `B[k][j]` 与 `B[k+1][j]` 相隔整行 $8 N$ 字节。三重循环共有六种排列轴序，按最内层循环变量可归并成三组，其步长特征与缓存行有效载荷如下图所示。

![行优先矩阵乘法六种循环轴序的最内层访存步长分类，以及跨行跳跃与连续扫描在 64 B 缓存行上的有效载荷对比。](fig/gemm_loop_orders.svg){width=92%}

针对多维循环的空间浪费与重复搬运，编译器与高性能算子库提炼出循环交换、循环融合与缓存分块三项逐级递进的循环变换。

第一项变换是循环交换（loop interchange，在不改变循环携带依赖的前提下调换嵌套循环内外层顺序，使最内层沿数组连续存储维度推进）。取 $N = 2048$ 的 FP64 方阵乘法定量核算，单张矩阵占 32 MiB，超出整颗芯片的 24 MiB L3 缓存，单行占 16 KiB，可完整放入单核 48 KiB L1D。若采用内积组 i-j-k 轴序，最内层沿 $k$ 推进，`C[i][j]` 驻留标量寄存器，`A[i][k]` 沿行步长 1 连续读取，唯独 `B[k][j]` 沿列每步跨越 16 KiB（横跨 4 个虚拟页）。扫完一列触碰的 128 KiB 缓存行早已冲刷 L1D，扫完一整轮 $j$ 的 32 MiB 矩阵 $B$ 更将 L3 彻底换出。结果最内层每执行一次乘加（2 FLOP）都因 `B[k][j]` 缺失而从主存搬入整条 64 B 缓存行且仅消费 8 B，主存计算强度跌至 $I_{\text{ijk}} \approx 2 / 64 = 1 / 32\text{ FLOP/B}$，16 核屋顶吞吐上界仅 $100 \times (1 / 32) = 3.13\text{ GFLOP/s}$，不足峰值算力的 0.21%。若采用列流组 j-k-i 轴序，最内层同时跨行读写 $A$ 与 $C$，带宽浪费更为严重。反之，将内两层调换为行流组 i-k-j 轴序后，`A[i][k]` 提至内层循环外常驻寄存器，输出单行 `C[i][0..N-1]`（16 KiB）在整个 $k$ 循环期间稳驻 L1D，最内层 $j$ 对 `B[k][j]` 化为步长 1 的连续扫描。每搬入一条 64 B 缓存行，全部 8 个元素被悉数消费以支撑 16 FLOP，流式预取器与 512 位单指令多数据流（single instruction, multiple data，简称 SIMD，单条指令对向量寄存器内多个数据槽位并行运算的机制，见 2.3.5 与 5.2.5）连续加载顺畅激活，计算强度提升 8 倍至 $I_{\text{ikj}} \approx 16 / 64 = 1 / 4\text{ FLOP/B}$，整机吞吐上界升至 25.0 GFLOP/s。

第二项变换是循环融合（loop fusion，将迭代区间相同且先后扫描同一批大数组的相邻循环合并为单趟循环，令上游产出的中间值经寄存器直接交给下游消费）。例如对长度 $N = 10^7$（单数组 80 MB，远超 24 MiB L3）的双精度数组先后计算 $y_i = a x_i + b$ 与 $z_i = y_i^2$。分立两趟执行时，第一趟写出的中间数组 $y$ 在扫到尾部前早已被挤回主存，第二趟必须再从主存重读整条 $y$，每元素至少产生 32 B（计入写分配预读则达 48 B）主存流量；融合为单趟后，中间标量驻留寄存器，完全省去数组 $y$ 的主存往返，主存流量直接减半至 16 B（写分配下 24 B）。不过循环融合存在明确的硬件资源边界，倘若将十余条独立数组流盲目塞进同一个大循环，活跃变量数超出 32 个向量寄存器会诱发寄存器溢出（见 5.2.5），并发跨数组访问超出 L1D 的 8 路或 12 路组相联度会引发冲突缺失（见 3.3.1），流数超出硬件预取表容量也会打断预取，此时应当反向执行循环分裂（loop fission，将超载大循环拆回多个工作集紧凑的子循环）。

第三项变换是缓存分块（cache tiling，亦称 cache blocking，将长循环切分为边长 $b$ 的子块循环，使活跃子块工作集完整驻留高速缓存并在被替换前完成全部复用）。行流组 i-k-j 虽实现了 100% 缓存行空间利用率，但外层每推进一行 $i$ 仍需把 32 MiB 矩阵 $B$ 从主存重读一遍，时间局部性匮乏使计算强度停留在 0.25 FLOP/B。将矩阵切分为 $(N / b) \times (N / b)$ 个 $b \times b$ 方块后，内三层块乘每步仅活跃访问 $C_{i_0, j_0}$、$A_{i_0, k_0}$ 与 $B_{k_0, j_0}$ 三个子块。只要块宽 $b$ 满足目标缓存容量 $M_{\text{bytes}}$ 的驻留约束

$$3 \times b^2 \times 8\text{ B} \le M_{\text{bytes}}$$

累加子块 $C_{i_0, j_0}$ 便全程常驻片上，每步新搬入的 $A_{i_0, k_0}$ 与 $B_{k_0, j_0}$（合计 $16 b^2$ 字节）在片上各自被重复使用 $b$ 次，共同支撑 $2 b^3\text{ FLOP}$ 乘加运算。循环融合与二维缓存分块的工作集复用机理如下图所示。

![循环融合借寄存器直传省去中间数组主存往返，以及二维缓存分块将三块工作集驻留片上实现数据复用跃升的原理对比。](fig/multilevel_tiling.svg){width=92%}

当 $N \gg b$ 时，二维分块将总主存流量由 i-k-j 的 $8 N^3$ 字节压缩至 $16 N^3 / b$ 字节，实际计算强度跃升至 $I_{\text{tiled}}(b) = (2 b^3) / (16 b^2) = b / 8\text{ FLOP/B}$。取 $b = 64$ 时三块共占 96 KiB，计算强度升至 8.0 FLOP/B；取 $b = 128$ 时三块共占 384 KiB，稳稳装入单核 1 MiB 二级缓存（L2），计算强度达到 16.0 FLOP/B，成功向右越过 15.36 FLOP/B 屋顶线平衡点而转入算力受限区。工业级基础线性代数子程序库（如 OpenBLAS 与 BLIS）会进一步嵌套寄存器微块、L1 块、L2 块与 L3 块四级分块，同步调动每一级存储带宽。下表汇总了 $N = 2048$ 双精度矩阵乘法的四阶演进定量账本。

| 循环组织形态 | 主导主存传输行为 | 近似主存总流量 | 缓存行有效载荷 | 实际计算强度 $I$ | 16 核屋顶吞吐上界 |
| --- | --- | --- | --- | --- | --- |
| i-j-k 朴素内积 | $B$ 按列跨行每步缺失整条 64 B | $64 N^3 \approx 512\text{ GiB}$ | 12.5% | 0.03125 FLOP/B | 3.13 GFLOP/s（带宽受限） |
| i-k-j 循环交换 | $B$ 逐行步长 1 重读 $N$ 遍 | $8 N^3 \approx 64\text{ GiB}$ | 100% | 0.25 FLOP/B | 25.0 GFLOP/s（带宽受限） |
| 二维分块（$b = 64$） | 子块在 L2 内复用 64 次 | $16 N^3 / 64 \approx 2.0\text{ GiB}$ | 100% | 8.0 FLOP/B | 800 GFLOP/s（带宽受限） |
| 二维分块（$b = 128$） | 子块在 L2 内复用 128 次 | $16 N^3 / 128 \approx 1.0\text{ GiB}$ | 100% | 16.0 FLOP/B | 1536 GFLOP/s（越过平衡点） |

## 内存数据布局与空间局部性重塑

循环变换在既定数组结构上调整执行次序，而面对多字段业务对象、动态指针结构与多维空间网格时，数据结构在物理内存中的排布方式直接决定了缓存行有效载荷的上限。德雷珀（Ulrich Drepper）在系统存储综述中指出，围绕缓存行与虚拟页重塑内存数据布局，往往能获得远超指令级微调的端到端加速比[^526-drepper-memory-2007]。

面向对象程序最直观的组织形式是结构体数组（Array of Structures，简称 AoS，将单个实体的全部属性封装为一个结构体并连续排列 $N$ 个结构体实例）。假设物理仿真中的粒子结构体包含三维坐标、三维速度、质量 `mass` 与电荷共 8 个 FP64 字段，单个结构体恰好占满 64 B。当引力积分核函数仅需遍历全部粒子的 `mass` 字段时，AoS 每搬入一条 64 B 缓存行只消费 8 B 热字段，其余 56 B 冷字段全程陪跑，白白浪费了八分之七的主存带宽与片上缓存容量；同时相邻粒子的 `mass` 地址相隔 64 B，无法调用单条连续 512 位向量加载指令，只能退回高延迟的跨步收集指令 `VGATHERDPD`。

将其转置为数组结构体（Structure of Arrays，简称 SoA，将各个同名字段拆分为独立的连续一维数组）后，遍历 `mass` 数组时每条 64 B 缓存行紧密装满 8 个有效热元素，有效载荷利用率升至 100%，并由单条连续向量加载指令满载吞吐。不过，当另一条代码路径需要按随机下标同时读写单个实体的全部十余个字段时，纯 SoA 必须跨越十余个大数组分别寻址，极易同时触碰十余张不同的 4 KiB 虚拟页而引发 TLB 缺失。兼顾两种访问模式的工程折中是混合分块布局（Array of Structures of Arrays，简称 AoSoA，按硬件 SIMD 向量宽度 $V$ 将每 $V$ 个实体打包为一个宏结构体，块内各字段按长度 $V$ 的小数组连续排列）。对 512 位 FP64 向量取 $V = 8$，每个字段小数组恰占 $8 \times 8 = 64\text{ B}$ 整条缓存行，单字段流式扫描依然享受 100% 有效载荷与连续向量加载，而随机读取单实体全部字段时所有属性又收敛在同一张 4 KiB 页面之内。三种布局的对比如图所示。

![单字段热扫描下结构体数组 AoS、数组结构体 SoA 与混合分块 AoSoA 的 64 B 缓存行有效载荷及向量加载对比。](fig/aos_soa_layout.svg){width=92%}

考察包含 $10^6$ 条粒子记录、每条记录含 8 个 8 B 字段、仅扫描单个热字段的定量场景。百万条 64 B 记录总计 64.0 MB，完全穿透 24 MiB L3 缓存，可真实反映主存总线传输负担。AoS 布局必须从主存搬运全部 64.0 MB（有效载荷 12.5%），SoA 布局则仅需传输 8.0 MB（有效载荷 100%），主存流量削减 8.0 倍。流量对比核算函数 `aos_vs_soa_traffic` 如下所示。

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

在单个结构体内部，硬件自然对齐规则要求宽度为 $s$ 字节的基本类型位于 $s$ 整数倍地址偏移处。若交替声明两次 1 B 字符与 8 B 双精度字段，编译器会在每个字符后插入 7 B 填充空洞（padding），令 18 B 真实数据膨胀至 32 B；只需按成员对齐宽度从大到小降序重排字段，结构体体积即缩减至 24 B，再配合冷热字段分离把低频异常日志指针移至旁路表，即可显著提高缓存热对象密度。

对于链表、树与图等动态数据结构，逐节点调用 `malloc` 离散堆分配会导致逻辑相邻节点散落在不同虚拟页上。遍历时的指针追逐（pointer chasing，必须等当前节点缓存行从主存返回并解出 `next` 指针后才能发出下一跳访存请求）使存储系统的并发在途请求数退化为 $L = 1$。根据 5.2.1 的利特尔定律 $L = \lambda W$，每次跨越 80 ns 主存延迟仅取回 8 B 有效值时，单核实际带宽仅有 $8\text{ B} / 80\text{ ns} = 0.10\text{ GB/s}$，不足主存峰值带宽的千分之一。工程上改用竞技场内存池（arena allocation，预先申请整块连续大数组并按遍历顺序紧凑分配节点槽位），同时在节点总数不超过 $2^{32}$ 时用 4 B 无符号整数下标替代 8 B 裸指针，既把指针存储开销压缩一半，又令逻辑相邻节点高概率共处同一或相邻缓存行，重新激活硬件流式预取。

对于图像纹理、四叉树与偏微分方程二维网格，行优先布局在横向扫描时连续，纵向访问却承受整行跨步惩罚。莫顿 Z 阶曲线（Morton Z-order curve，通过交织多维整数坐标的二进制位将多维邻近格点映射到一维连续区间的空间填充曲线）将二维坐标 $(x, y)$ 的二进制位 $(x_{m-1}\dots x_1 x_0)_2$ 与 $(y_{m-1}\dots y_1 y_0)_2$ 按奇偶位交织编码为一维线性地址 $z = (y_{m-1} x_{m-1}\dots y_1 x_1 y_0 x_0)_2$。在此映射下，任意边长 $2^k \times 2^k$ 的对齐二维正方形子象限在一维内存中严格占据长度 $4^k$ 的连续地址区间（例如子象限 $x \in [4, 7], y \in [4, 7]$ 精确对应连续线性索引 48 至 63），无论沿横向、纵向还是递归子块访问都能保持优异的空间局部性。竞技场连续内存池与莫顿 Z 阶曲线的原理如下图所示。

![离散堆分配链表的跨页串行指针追逐与竞技场连续内存池对比，以及二维莫顿 Z 阶曲线的位交织连续地址映射。](fig/morton_arena_layout.svg){width=92%}

莫顿 Z 阶曲线的位交织编码实现 `morton2d_encode` 如下所示。

```python
def morton2d_encode(x: int, y: int, bits: int = 16) -> int:
    """通过位交织将二维网格坐标 (x, y) 映射为一维莫顿 Z 阶曲线线性索引。"""
    z = 0
    for bit in range(bits):
        z |= ((x >> bit) & 1) << (2 * bit)
        z |= ((y >> bit) & 1) << (2 * bit + 1)
    return z
```

## 理想缓存访存下界与缓存无关分治

前两节的优化围绕给定机器的缓存行与缓存容量展开。为确立独立于具体处理器型号的渐近访存下界标尺，1999 年弗里戈（Matteo Frigo）、莱瑟森（Charles E. Leiserson）、普罗科普（Harald Prokop）与拉马钱德兰（Sridhar Ramachandran）建立了理想缓存模型（Ideal-Cache Model）[^526-frigo-cache-oblivious-1999]。该模型将存储层次抽象为容量 $M$ 个元素的全相联快速缓存与无界慢速主存，两者以每行 $B$ 个元素的缓存行为单位传输数据，采用知晓未来访存序列的最优离线替换策略，并满足高瘦缓存假设（tall-cache assumption，要求 $M = \Omega(B^2)$，即缓存容量足以同时容纳一个 $B \times B$ 二维微块的 $B$ 条独立缓存行）。算法在主存与快速缓存之间触发的缓存行缺失总次数定义为缓存复杂度（亦称 I/O 复杂度）$Q(N; M, B)$。由斯利托（Daniel Sleator）与塔扬（Robert Tarjan）的竞争分析定理，容量为 $2 M$ 的真实硬件最近最少使用（least recently used，简称 LRU，淘汰最久未被访问缓存行的在线替换策略）缓存所产生的缺失次数绝不超过容量 $M$ 理想替换缺失次数的 2 倍，因此理想缓存模型导出的渐近复杂度阶可直接平移至真实 LRU 硬件。在理想缓存模型下，长度 $N$ 数组顺序扫描的缓存复杂度为 $\Theta(N / B)$；满足高瘦假设时，$N \times N$ 矩阵分块转置的缓存复杂度为 $\Theta(N^2 / B)$，而未分块朴素转置在 $N > M / B$ 时会退化至 $\Theta(N^2)$。

针对执行 $N^3$ 次标量乘加的经典稠密矩阵乘法，洪加威（Jia-Wei Hong）与孔祥重（H. T. Kung）早在 1981 年便借助红蓝卵石博弈（Red-Blue Pebble Game，在计算有向无环图上用至多 $M$ 颗红卵石标记快速缓存驻留数据、用无界蓝卵石标记慢速主存数据，通过红蓝互换次数度量主存数据传输下界的形式化博弈模型）证明了严格的访存下界[^526-hong-kung-1981]。将任意经典矩阵乘的执行轨迹按主存读写切分为连续时间段，令每一段内恰好发生 $M$ 次主存元素换入与换出。在任意单个时间段内，算术核心能够读取或更新的数据仅限于段初已留在缓存内的至多 $M$ 个旧元素与本段新换入的至多 $M$ 个元素，活跃元素总数不超过 $2 M$。这意味着该时间段在输入输出矩阵 $A, B, C$ 三个二维下标平面 $(i, k)$、$(k, j)$ 与 $(i, j)$ 上触及的有效格点投影面积 $|S_A|, |S_B|, |S_C|$ 均不超过 $2 M$。根据三维卢米斯-惠特尼（Loomis-Whitney）几何投影不等式，三维计算格点集 $V \subseteq \{(i, j, k)\}$ 的体积受限于三个正交平面投影面积乘积的平方根：

$$|V| \le \sqrt{|S_A| \cdot |S_B| \cdot |S_C|} \le \sqrt{(2 M)^3} = 2\sqrt{2}\, M^{3/2}$$

单个时间段至多完成 $2\sqrt{2}\, M^{3/2}$ 次标量乘加，要覆盖全部 $N^3$ 次乘加至少需要 $\Omega(N^3 / M^{3/2})$ 个时间段；每个时间段在主存与缓存间搬运 $M$ 个元素，折合 $M / B$ 条缓存行。两者相乘并加上读写输入输出矩阵本身的冷缺失项，即导出任何经典 $O(N^3)$ 矩阵乘法不可逾越的缓存复杂度下界

$$Q_{\text{GEMM}}(N; M, B) = \Omega\!\left(\frac{N^3}{B \sqrt{M}} + \frac{N^2}{B}\right)$$

理想缓存模型、红蓝卵石下界与递归二分缓存无关分治的对应关系如下图所示。

![理想缓存模型与红蓝卵石几何体积下界推导，以及递归二分缓存无关分治树自动命中各级未知缓存容量边界的机制。](fig/cache_oblivious_tree.svg){width=92%}

对比两类达到上述渐近下界的算法设计范式可以发现深刻的系统权衡。第一类是缓存感知（cache-aware）算法，即显式读取目标机器某一级缓存容量 $M$ 并硬编码分块边长 $b \approx \sqrt{M / 3}$，其缓存缺失数精确达到 $\Theta(N^3 / (B \sqrt{M}))$。然而硬编码块宽既难以跨不同微架构处理器无缝移植，在面对 L1、L2、L3 三级乃至多租户共享缓存动态争用时也必须手工维护繁琐的多层嵌套分块参数。

第二类是弗里戈等人提出的缓存无关（cache-oblivious）算法，其源码中完全不出现硬件参数 $M$ 与 $B$，仅依靠递归分治不断缩小子问题规模。对于三维下标盒 $[i_0, i_1) \times [j_0, j_1) \times [k_0, k_1)$ 上的矩阵乘，每步递归挑选当前跨度 $(\Delta i, \Delta j, \Delta k)$ 中最长的一条轴从中点折半，拆成两个规模减半的递归调用，直至最大边长落入极小常数叶阈值 `base_thr`（仅用于摊薄函数调用开销并衔接向量化微核，与缓存容量无关）。在分治树自顶向下逐层折半的过程中，对于机器中任意一级容量未知的缓存 $M_k$（无论 L3、L2 还是 L1），必然存在唯一临界子问题边长 $n_0 = \Theta(\sqrt{M_k})$ 首次满足 $3 n_0^2 \le M_k$。一旦递归进入该临界层，三块工作集便完整装入该级缓存，整棵子树只需承受 $O(n_0^2 / B)$ 次冷缺失即可完成全部 $n_0^3$ 次乘加；而在临界层之上，每层三维各折半共展开为 8 个子问题，递推关系 $Q(n) = 8 Q(n / 2) + O(1)$ 终止于 $n_0$ 层后求得总缺失数为 $(N / n_0)^3 \cdot O(n_0^2 / B) = \Theta(N^3 / (B \sqrt{M_k}))$。这意味着同一份无硬件容量参数的递归代码，能够自动且同时在 L1、L2、L3 所有未知缓存层级达到渐近最优访存阶。

在行宽 64 B（$B = 8$）、基准容量 2048 B（$M = 256$ 个 FP64 元素）的理想全相联 LRU 缓存模拟器上运行 $N = 32$ 方阵乘法（单行 256 B 可装入缓存，整矩阵 8192 B 溢出缓存，与真实服务器层次比例同构），四种实现的数值最大偏差均低于 $10^{-12}$。缓存行缺失次数从 i-j-k 的 34048 次经 i-k-j 降至 4352 次，再经 $b = 8$ 显式分块降至 1152 次（与理论主项加冷缺失估计值 1015 次高度吻合）；不含任何容量参数的递归函数 `gemm_oblivious_rec` 取得 1280 次缺失，且在源码一行不改的前提下将模拟缓存容量从 1024 B 扩大四倍至 4096 B 时，缺失次数自动从 1840 次减半至 920 次，精确符合 $\sqrt{4} = 2.00$ 倍平方根缩放律。缓存无关递归核函数 `gemm_oblivious_rec` 如下所示。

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

## 多核一致性争用与避免通信的并行划分

当计算从单核扩展到多核共享内存处理器乃至多机分布式集群，单核跨越存储层级的垂直数据搬运便与多执行体之间的水平数据通信交织在一起。

在多核共享内存系统中，最容易令并行加速比发生倒退的隐患是伪共享（false sharing，多个线程并发改写逻辑上互不相关的独立变量，仅因这些变量恰好坐落在同一条 64 B 物理缓存行内，迫使硬件缓存一致性协议在多核私有缓存间反复作废并来回搬运整条缓存行的现象）。按照 3.3.3 的 MESI 缓存一致性协议（Modified-Exclusive-Shared-Invalid protocol，简称 MESI，通过已修改 M、独占 E、共享 S 与无效 I 四种缓存行状态维护多核数据视图统一的硬件协议），一致性状态追踪的最小物理粒度同样是整条 64 B 缓存行。任何一个核心只要向行内写入哪怕 1 B，就必须先在片上互连总线上广播独占读取请求（read for ownership，简称 RFO，向其他所有核心宣告作废该缓存行副本并索取写独占权的一致性事务），等其他核心的副本全部降为无效态 I 后，本核才能将该行升为已修改态 M 并完成写入。

设 8 个工作线程在紧耦合循环内无锁统计各自事件数 `counts[tid]++`，其中全局数组含 8 个紧凑相连的 8 B 整数。这 8 个独立计数器总共占 64 B，不偏不倚挤在同一条缓存行里。核心 0 刚更新完偏移 0 B 处的 `counts[0]`，核心 1 更新偏移 8 B 处的 `counts[1]` 时便立即发出 RFO 抢走整行独占权并将核心 0 的副本强制置为无效；紧接着核心 2 与核心 0 的后续写入又轮番抢回该行，引发单跳耗时数十纳秒的缓存行乒乓效应（cache-line ping-pong）。在 5.2.2 的硬件性能计数器剖析中，此类代码会暴露出极高比例的跨核已修改行命中（hit modified，简称 HITM，访问另一核心私有缓存中处于 M 态脏缓存行的昂贵跨核一致性事件），令 8 核并行耗时反而比单核串行慢数倍。多核 MESI 伪共享乒乓与两级解耦方案如下图所示。

![紧凑计数器数组引发的多核 MESI 伪共享乒乓失效风暴，以及缓存行填充隔离、线程私有累加与分片锁解耦方案。](fig/mesi_false_sharing.svg){width=92%}

根除伪共享具备两级工程手段。第一级是在数据结构定义处通过 `alignas(64)`（若考虑硬件相邻缓存行成对预取器则可对齐到 128 B）插入填充字节，保证每个线程高频写入的状态块各自独占完整的缓存行，物理切断跨核状态干扰；第二级是在热循环内部彻底避免写共享内存，改用线程栈上的私有局部变量（直接映射为核内标量寄存器）在无任何总线通信的状态下完成成千上万次累加，仅在循环退出时向共享结果表执行单次写回。考察 8 个线程交错递增各自 8 B 计数器 1000 次的一致性状态机模拟，紧凑排列共触发 7999 次跨核无效化与 8000 次总线行传输（512.0 KB 一致性流量）；按 64 B 填充对齐后跨核无效化直接归零，仅保留 8 次初始冷加载；改用线程私有累加器在末尾单次写回同样仅产生 7 次无效化与 8 次行传输，总线一致性开销削减千倍。一致性模拟函数 `simulate_mesi_false_sharing` 如下所示。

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

当多个线程确需协同更新同一逻辑共享状态（如全局任务队列、哈希表或并发内存分配器）时，5.1.4 的互斥锁与 5.1.5 的硬件原子读改写指令（如 `LOCK XADD` 与比较并交换 compare-and-swap，简称 CAS，仅当内存旧值等于预期值时才原子写入新值的同步指令）都会面临真共享争用。硬件原子指令在微架构底层同样必须先通过 RFO 夺取目标 64 B 缓存行的 M 态独占权；数十个核心同时对同一热点地址循环发起 CAS 重试时，失败重试激起的一致性广播风暴与互斥锁临界区串行排队，会分别抬升 5.2.1 冈瑟通用扩展性定律 $C(P) = P / [1 + \alpha (P - 1) + \beta P (P - 1)]$ 中的二次一致性串扰系数 $\beta$ 与一次串行争用系数 $\alpha$，导致系统吞吐越过临界核数 $P^* = \sqrt{(1 - \alpha) / \beta}$ 后掉头回落。降低真共享争用依托三项架构设计，第一项是分片锁（lock striping），将单一全局共享表按键哈希拆分为 $S \ge 4 P$ 个独立分片且每把分片锁按 64 B 缓存行隔离，把锁碰撞概率稀释 $S$ 倍；第二项是每线程本地缓冲与分批归约（如并发分配器 `jemalloc` 的线程私有空闲链表与并行直方图的线程私有计数桶），在本地攒满整批后再获取一次全局同步完成批量归并；第三项是针对读多写少配置表的读拷贝更新（read-copy-update，简称 RCU，写线程在旁路构造新版本副本并原子切换根指针，使海量读线程全程无锁并发共享只读 S 态缓存行的同步机制）。

继续扩展到分布式多节点集群，跨节点消息传输耗时遵循霍克尼（Hockney）线性延迟带宽方程 $T_{\text{comm}} = \alpha_{\text{net}} N_{\text{msg}} + Q_{\text{bytes}} / B_{\text{net}}$（见 5.1.7 与 5.2.1），其中 $\alpha_{\text{net}}$ 为单条消息启动延迟，$N_{\text{msg}}$ 为同步消息轮数，$Q_{\text{bytes}}$ 为总传输字节数，$B_{\text{net}}$ 为节点网络注入带宽。巴拉德（Grey Ballard）与德梅尔（James Demmel）等人证明，红蓝卵石与卢米斯-惠特尼几何不等式不仅支配单核垂直存储层次，同样支配分布式处理器的水平跨网通信，只要某颗处理器拥有本地内存容量 $M_{\text{local}}$ 且分担 $W_{\text{flops}}$ 次经典矩阵乘加，其跨节点通信字数便受限于统一下界 $\Omega(W_{\text{flops}} / \sqrt{M_{\text{local}}})$，由此奠定了避免通信的并行算法（communication-avoiding algorithms）理论体系[^526-ballard-ca-2011]。

以 $P$ 个处理器并行计算 $N \times N$ 稠密矩阵乘 $C = A B$（每处理器算术工作量恒为 $2 N^3 / P$）对照三种并行划分拓扑。一维行块划分（1D row-block）将 $A, B, C$ 按行切成 $P$ 条宽度 $N / P$ 的横带，每个处理器为算完本地输出横带必须沿环路依次接收其余 $P - 1$ 份右矩阵 $B$ 横带，每处理器接收元素量高达 $\frac{P - 1}{P} N^2 = \Theta(N^2)$，同步轮数达 $P - 1$ 轮；随着处理器数 $P$ 扩大，单核计算量按 $1 / P$ 缩减，通信量却丝毫不降，成为强扩展的致命障碍。改用排列成 $\sqrt{P} \times \sqrt{P}$ 二维网格的棋盘划分，即经典的可扩展通用矩阵乘法算法（Scalable Universal Matrix Multiplication Algorithm，简称 SUMMA，将二维矩阵子块沿处理器网格行子网与列子网分步流水广播累加的分布式算法）后，正方形子块远优于细长横带的表面积与体积比发挥威力，每个处理器只需在规模 $\sqrt{P}$ 的行子网和列子网内各接收 $\sqrt{P} - 1$ 块大小为 $(N / \sqrt{P})^2 = N^2 / P$ 的子矩阵，每处理器通信元素量骤降 $\Theta(\sqrt{P})$ 倍至 $2 \frac{\sqrt{P} - 1}{P} N^2 = \Theta(N^2 / \sqrt{P})$，精确触及无额外内存副本时的 $M_{\text{local}} = \Theta(N^2 / P)$ 通信下界。当集群总内存富余、允许存放 $c \in [1, P^{1/3}]$ 份输入矩阵副本时，所罗门尼克（Edgar Solomonik）与德梅尔提出的 2.5D 复制划分[^526-solomonik-25d-2011]将处理器组织为 $\sqrt{P / c} \times \sqrt{P / c} \times c$ 三维网格，每层独立承担 $1 / c$ 的内积归约深度并在最后跨 $c$ 层执行一次规约散射，用 $c$ 倍可控内存换取每处理器通信量再降约 $\sqrt{c}$ 倍至 $\frac{2(\sqrt{P / c} - 1) + (c - 1)}{P} N^2 = \Theta(N^2 / \sqrt{c P})$，在极端情况 $c = P^{1/3}$（即 3D 矩阵乘）下同步消息轮数更收敛至对数阶 $\Theta(\log P)$。统一通信下界、三种多维划分及非阻塞双缓冲重叠机制如下图所示。

![垂直存储层与水平跨节点统一的几何通信下界、多维矩阵划分通信降阶及非阻塞双缓冲计算通信重叠时间线。](fig/ca_parallel_overlap.svg){width=92%}

三种分布式矩阵乘划分拓扑的渐近资源与通信阶对比如下表所示。

| 并行划分拓扑 | 处理器逻辑网格 | 每处理器内存占用 | 每处理器通信元素量 | 同步消息轮数阶 |
| --- | --- | --- | --- | --- |
| 1D 行块划分 | $P \times 1$ | $\Theta(N^2 / P)$ | $\frac{P - 1}{P} N^2 = \Theta(N^2)$ | $\Theta(P)$ |
| 2D 棋盘划分（SUMMA） | $\sqrt{P} \times \sqrt{P}$ | $\Theta(N^2 / P)$ | $2 \frac{\sqrt{P} - 1}{P} N^2 = \Theta(N^2 / \sqrt{P})$ | $\Theta(\sqrt{P})$ |
| 2.5D 避免通信划分 | $\sqrt{P / c} \times \sqrt{P / c} \times c$ | $\Theta(c N^2 / P)$ | $\Theta(N^2 / \sqrt{c P})$（$1 \le c \le P^{1/3}$） | $\Theta(\sqrt{P / c} + \log c)$ |

把算法通信总量压到多维网格下界之后，系统软件还要利用非阻塞异步通信与双缓冲重叠（double buffering，配置一对乒乓交替缓冲区令当步算术核函数与下一步异步数据传输并行推进的流水线技术）隐藏剩余的通信耗时。具体而言，在内存中开辟 `buf[0]` 与 `buf[1]` 两块接收缓冲区，当处理器算术核心读取 `buf[k % 2]` 执行第 $k$ 步分块矩阵乘时，独立的网卡直接内存访问（direct memory access，简称 DMA，外设或网卡不占用处理器算术流水线而直接读写主存物理页的硬件引擎）通道同时经消息传递接口（Message Passing Interface，简称 MPI，分布式内存高性能计算的标准消息通信规范）的非阻塞原语 `MPI_Isend` 与 `MPI_Irecv` 异步拉取第 $k + 1$ 步输入块写入 `buf[(k + 1) % 2]`。如此一来，原本阻塞串行的单步墙钟耗时 $T_{\text{comp}} + T_{\text{comm}}$ 被压缩至 $\max(T_{\text{comp}}, T_{\text{comm}})$；只要分块后的计算耗时 $T_{\text{comp}} \ge T_{\text{comm}}$，跨节点网络通信延迟便被算术执行完全掩盖。

以单处理器峰值算力 96 GFLOP/s、节点注入带宽 25 GB/s、消息启动延迟 2.0 us 的集群参数定量核算两组规模。在 $P = 64$ 核计算 $N = 8192$ 双精度矩阵乘（取副本数 $c = 4$）时，单核纯计算耗时为 179.0 ms，每核通信数据量从 1D 划分的 528.5 MB（通信耗时 21.3 ms）经 2D 棋盘划分降至 117.4 MB（通信耗时 4.73 ms），2.5D 划分进一步降至 75.5 MB（通信耗时 3.04 ms）；配合非阻塞双缓冲流水线后，端到端耗时由阻塞串行的 183.7 ms 压回纯计算理论下界 179.0 ms。当集群规模强扩展至 $P = 4096$ 核计算 $N = 16384$ 矩阵乘（取 $c = 16$）时，每核通信量从 1D 划分的 2147.0 MB 经 2D 划分大幅缩减 32.5 倍至 66.1 MB，2.5D 划分再降 2.80 倍至 23.6 MB。多维并行通信与双缓冲耗时核算函数 `parallel_gemm_comm_cost` 如下所示。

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

至此，从单核 64 B 缓存行连续合并访存、多级缓存分块复用、紧凑连续与空间填充数据布局，到理想缓存红蓝卵石下界、多核 MESI 伪共享消除以及避免通信的多维划分与双缓冲流水线，垂直访存与水平通信优化在统一的数据移动几何法则下闭环贯通。这套定量工程方法不仅支撑着现代多核处理器上的基础数值库，还将在第七章加速器编程的共享内存张量分块与融合注意力核函数（7.4.1 与 7.4.2），以及第八章大模型分布式训练的高性能集合通信与多维张量并行架构（8.1.2 与 8.1.5）中发挥决定性作用。

## 参考来源

| 来源类型 | 文献或公开课程章节 | 对应本节核心内容 |
| --- | --- | --- |
| 经典教材 | Randal E. Bryant, David R. O'Hallaron, *Computer Systems: A Programmer's Perspective* (3rd ed., Pearson, 2016), Chapter 6 | 时空局部性、跨步访问带宽折损与矩阵乘法循环交换及缓存分块推演 |
| 系统长文 | Ulrich Drepper, *What Every Programmer Should Know About Memory* (Red Hat, 2007) | 缓存行突发传输、结构体对齐、AoS 与 SoA 向量化访存及多核 MESI 伪共享调优 |
| 奠基论文 | Jia-Wei Hong（洪加威）, H. T. Kung（孔祥重）, *I/O Complexity: The Red-Blue Pebble Game* (ACM STOC, 1981) | 红蓝卵石博弈形式化模型与经典稠密矩阵乘法 $\Omega(N^3 / (B \sqrt{M}))$ 访存下界 |
| 奠基论文 | Matteo Frigo, Charles E. Leiserson, Harald Prokop, Sridhar Ramachandran, *Cache-Oblivious Algorithms* (IEEE FOCS, 1999) | 理想缓存模型 $(M, B)$、高瘦缓存假设与无硬件容量参数的递归二分缓存无关算法 |
| 公开课程 | MIT 6.172 *Performance Engineering of Software Systems*（Charles E. Leiserson 与 Julian Shun 主讲） | 缓存高效数据结构、竞技场内存池、二维莫顿 Z 阶曲线与多核锁争用消除 |
| 并行算法 | Grey Ballard, James Demmel, Olga Holtz, Oded Schwartz, *Minimizing Communication in Numerical Linear Algebra* (*SIMAX*, 2011); Edgar Solomonik, James Demmel, *Communication-Optimal Parallel 2.5D Matrix Multiplication and LU Factorization Algorithms* (*Euro-Par*, 2011) | 垂直访存与水平通信统一几何下界、2D SUMMA 与 2.5D 复制划分避免通信算法 |

[^526-drepper-memory-2007]: Ulrich Drepper 于 2007 年撰写的系统文献《What Every Programmer Should Know About Memory》详尽剖析了 DRAM 行缓冲、组相联缓存、TLB、硬件预取器、结构体内存对齐以及多核 MESI 伪共享的底层交互与软件优化方法。

[^526-frigo-cache-oblivious-1999]: Matteo Frigo、Charles E. Leiserson、Harald Prokop 与 Sridhar Ramachandran 于 1999 年在 IEEE FOCS 会议发表论文《Cache-Oblivious Algorithms》，正式建立了理想缓存模型 $(M, B)$ 与高瘦缓存假设，证明不含缓存容量参数的递归分治算法可在任意多级未知缓存层次上同时取得渐近最优访存次数。

[^526-hong-kung-1981]: 洪加威（Jia-Wei Hong）与孔祥重（H. T. Kung）于 1981 年在 ACM STOC 会议发表论文《I/O Complexity: The Red-Blue Pebble Game》，首次利用计算有向无环图上的双色卵石博弈证明了标准 $O(N^3)$ 矩阵乘法与快速傅里叶变换的严格数据移动下界。

[^526-ballard-ca-2011]: Grey Ballard、James Demmel、Olga Holtz 与 Oded Schwartz 于 2011 年在《SIAM Journal on Matrix Analysis and Applications》发表综述长文《Minimizing Communication in Numerical Linear Algebra》，利用卢米斯-惠特尼几何不等式统一了串行存储层次垂直访存与并行处理器水平通信的下界证明。

[^526-solomonik-25d-2011]: Edgar Solomonik 与 James Demmel 于 2011 年在 Euro-Par 会议发表论文《Communication-Optimal Parallel 2.5D Matrix Multiplication and LU Factorization Algorithms》，提出利用 $c \in [1, P^{1/3}]$ 份受控内存副本构造三维分层网格，使每处理器通信带宽较经典二维算法再降 $\sqrt{c}$ 倍并触及并行通信下界。
