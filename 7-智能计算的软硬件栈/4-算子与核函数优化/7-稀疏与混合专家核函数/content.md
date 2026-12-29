# 稀疏与混合专家核函数

在 7.4.2 的多级分块矩阵乘、7.4.3 经数据展开归约为矩阵乘的二维卷积以及 7.4.6 驻留片上共享内存的分块注意力中，计算单元逼近硬件峰值吞吐的共同前提，是输入张量在显存中保持连续规整的稠密排布，且每个元素都无差别地参与固定形状的乘加流水。当模型总参数规模向千亿乃至万亿级扩张，或者感知任务面向绝大部分空间为空的三维激光雷达点云时，稠密计算将总参数量或空间体积与单步运算量刚性绑定的模式便会撞上算力与显存带宽墙。为此，现代智能计算广泛采用三类条件与稀疏计算机制来解耦模型容量与单步算力，包括 6.3.2 介绍的连接权重剪枝稀疏化、6.3.6 涉及的三维体素表面稀疏卷积，以及 6.2.3 阐述的混合专家（Mixture-of-Experts，简称 MoE，即由门控网络按输入特征动态路由并仅激活少数专家子网络的条件计算架构）。这三类机制虽然大幅削减了理论浮点乘加次数，却打破了稠密张量的地址连续性与形状静态性，在底层加速器核函数（kernel，即按 7.1.3 编程模型发射到图形处理器或专用加速器上并行执行的设备程序）中同时引发三大硬件瓶颈，分别是由索引间接寻址（indirect addressing，即先读取内存中的下标数组再据此计算目标操作数地址的两级访存方式）导致的非合并内存事务、非零元素分布不均造成的线程束控制流发散，以及各专家动态词元数悬殊引发的矩阵单元空转或主机同步停顿。将这些不规则负载重新组织为硬件矩阵单元擅长的紧凑分块矩阵乘法，构成了稀疏与混合专家核函数设计的主线。

## 稀疏存储格式与非零元均衡划分核函数

在神经网络权重剪枝或图神经网络邻接聚合中，形状为 $M \times K$ 的左矩阵 $A$ 包含大量精确为零的元素。记非零元素总数为 $\text{nnz}$（number of nonzeros），则稀疏度（sparsity，即零元素占矩阵总元素数的比例）定义为

$$s = 1 - \frac{\text{nnz}}{M K}$$

当稀疏度 $s$ 达到 $90\%$ 时，矩阵乘法 $C = A B$（$B \in \mathbb{R}^{K \times N}$ 为稠密特征矩阵）的有效乘加次数理论上仅为稠密矩阵乘的十分之一。然而，若非零元素在矩阵中呈任意随机分布，形成无结构稀疏（unstructured sparsity，即非零元素位置不受局部窗口或分块约束的随机稀疏模式），在图形处理器上编写跳过零元素的核函数，当稀疏度低于 $85\%$ 时实测耗时往往慢于直接将零元素送入张量核心（Tensor Core，即单条指令并发完成固定尺寸稠密微块矩阵乘累加的专用硬件单元）执行完整稠密矩阵乘。

理论算量缩减与实测延迟倒挂的根源，在于无结构稀疏同时冲击了 5.3.1 至 5.3.3 与 7.4.1 建立的三项硬件效率支柱。第一项受损支柱是 5.3.2 强调的全局内存合并访存，稠密分块矩阵乘中同一线程束（warp）的 32 条线程总能按连续步长合并发起 128 字节缓存行事务；无结构稀疏下线程必须先读出列下标，再去右矩阵 $B$ 中间接寻址对应行，跳变的列号使每次内存事务仅命中缓存行内的零星字节。第二项受损支柱是单指令多线程（single instruction, multiple threads，简称 SIMT，即以线程束为单位锁步广播同一指令驱动多条标量线程的执行模型）的控制流一致性，各行非零元素个数参差不齐，束内分配到短行的线程提前结束后只能空等长行线程，造成束内分支发散。第三项受损支柱是矩阵单元调度门槛，如 7.1.2 与 7.4.2 所述，现代加速器的峰值算力高度集中在要求 $16 \times 8 \times 16$ 或更大规整寄存器片段的张量核心上，孤立散落的非零元素无法凑成稠密微块，迫使计算退回峰值吞吐低一个数量级的标量浮点流水线。

为了在显存中紧凑编码非零元素并逐步修复访存规整度，工程上常用三种递进存储格式，分别是坐标格式（coordinate format，简称 COO，即用三个等长数组显式记录每个非零元素的行号、列号与数值的稀疏表示）、压缩稀疏行格式（compressed sparse row，简称 CSR，即对按行排序的非零元素改用长度为行数加一的行偏移指针数组替代重复行号的紧凑表示）以及块压缩稀疏行格式（block compressed sparse row，简称 BSR，即以固定尺寸 $b_r \times b_c$ 的二维稠密微块为最小索引单元记录块行偏移与块列号的块稀疏表示）。三者的数组结构与访存粒度演进如下图所示。

![坐标格式、压缩稀疏行格式与二乘二块压缩稀疏行格式的索引数组结构演进及硬件矩阵单元访存粒度对比。](fig/sparse_formats.svg){width=88%}

坐标格式 COO 由长度均为 $\text{nnz}$ 的 `row_idx`、`col_idx` 与 `vals` 三个平行数组构成，便于图数据加载或三维体素化入口处动态追加与排序，但每个非零元需附带两个整型索引，跨线程按行累加输出时常需分段归约或全局原子加法（atomic add）。压缩稀疏行格式 CSR 将有序行号压缩为长度 $M + 1$ 的行偏移指针数组 `row_ptr`，配合长度 $\text{nnz}$ 的 `col_idx` 与 `vals`，由 `row_ptr[r]` 至 `row_ptr[r + 1]` 界定第 $r$ 行的切片区间。设数值采用 2 字节半精度浮点（FP16 或 BF16），索引采用 4 字节 32 位整数（INT32），稠密存储 $M \times K$ 矩阵占 $2 M K$ 字节，而 CSR 总字节数为

$$S_{\text{CSR}} = 4 (M + 1) + (4 + 2)\,\text{nnz} \approx 6\,\text{nnz} + 4 M$$

忽略行指针项 $4 M$ 后，每保存 2 字节有效权重都需额外付出 4 字节列下标，合计 6 字节。唯有当 $\text{nnz} < \frac{1}{3} M K$、即稀疏度超过 $66.7\%$ 时，标量 CSR 才开始比稠密矩阵省显存；若再计入间接寻址损耗与标量单元算力落差，标量 CSR 核函数通常需要稀疏度达 $85\%$ 至 $95\%$ 以上才能在端到端延迟上胜过稠密张量核心矩阵乘。

块压缩稀疏行格式 BSR 将稀疏粒度抬升为 $b_r \times b_c$ 稠密微块（如 $16 \times 16$）。凡含非零元素的微块均按连续小矩阵存入 `b_vals`，索引层仅用长为 $M / b_r + 1$ 的 `b_row_ptr` 与长为非零微块数 $\text{nnzb}$ 的 `b_col_idx` 定位。整个微块 $b_r b_c$ 个元素共同分摊单个 4 字节块列号（$16 \times 16$ 微块将每元素列索引摊薄至约 0.0156 字节），且微块内部完全连续，可直接合并加载并驱动张量核心。由于散点非零元素会在微块内引入补零计算，BSR 常与 6.3.2 的块结构化剪枝或 7.4.6 的块稀疏注意力协同设计。三种格式的定量指标对比如下表所示。

| 对比维度 | 坐标格式（COO） | 压缩稀疏行格式（CSR） | 块压缩稀疏行格式（BSR，$b_r \times b_c$） |
| --- | --- | --- | --- |
| 索引数组字节数（按 INT32 计） | $8\,\text{nnz}$ | $4(M + 1) + 4\,\text{nnz}$ | $4(M / b_r + 1) + 4\,\text{nnzb}$ |
| 数值数组字节数（按 FP16 计） | $2\,\text{nnz}$ | $2\,\text{nnz}$ | $2\,\text{nnzb} \cdot b_r b_c$（含微块内补零） |
| 内存合并度与张量核心适配 | 逐元随机寻址，仅用标量单元 | 行内连续而右矩阵跳变，难用张量核心 | 微块内连续合并，直接驱动张量核心 |
| 典型工程应用场景 | 稀疏图与三维体素读入排序 | 超高稀疏度（常超 $90\%$）图邻接聚合 | 块剪枝权重与块稀疏注意力计算 |

取含 80 个非零元素（稀疏度 $68.75\%$）且聚集于 5 个 $4 \times 4$ 微块的 $16 \times 16$ 半精度矩阵核算账本，原稠密矩阵占 512 字节；标量 CSR 因 68 字节行指针与 320 字节列索引拖累，连同 160 字节数值共占 548 字节；而 $4 \times 4$ BSR 仅需 20 字节块行指针、20 字节块列索引与 160 字节微块数值，合计 200 字节，压缩逾六成体积并恢复了微块连续性。

面对图卷积特征聚合等缺乏稠密块聚集性的超高稀疏度负载，核心运算仍是基于 CSR 的稀疏矩阵乘稠密矩阵（sparse-dense matrix multiplication，简称 SpMM，即稀疏左矩阵乘稠密右矩阵输出稠密矩阵的算子）$C = A_{\text{CSR}} B_{\text{dense}}$。朴素核函数按行均分任务，令每个线程块固定负责连续若干行。然而真实社交图谱与剪枝矩阵的行长普遍呈幂律分布（power-law distribution），九成以上普通行仅含几个非零元，少数中心节点所在的超长重行却独占上万个非零元。按行均分下，大批短行线程块瞬间退场，唯独领到超长重行的单个线程块在单个流式多处理器（streaming multiprocessor，简称 SM，即图形处理器内具备独立寄存器、共享内存与调度器的核心执行单元）上串行循环上万步，其余流式多处理器全部空等。

为打破行边界束缚，Duane Merrill 与 Michael Garland 提出了基于归并路径的稀疏矩阵负载均衡（merge-based SpMM，即将非零元工作流等长切分给各线程块并通过二分查找反解行坐标的均衡调度策略）[^747-merrill-2016]，其负载对比如下图所示。

[^747-merrill-2016]: 基于归并路径的稀疏矩阵并行负载均衡算法由 Duane Merrill 与 Michael Garland 于 2016 年在高性能计算大会论文《Merge-Based Parallel Sparse Matrix-Vector Multiplication》中提出，已成为 cuSPARSE 及图学习库 DGL、PyG 处理幂律图 SpMM 的标准底座。

![幂律长尾行分布下朴素按行均分引发的单核拖尾现象，以及基于行指针二分查找的按非零元总数均衡划分机制。](fig/spmm_nnz_balance.svg){width=88%}

由于 CSR SpMM 的实际工作量严格正比于 $\text{nnz}$，该策略直接将长度为 $\text{nnz}$ 的非零元序列均分为 `num_blocks` 份等长切片，令每个线程块认领 $\lceil \text{nnz} / \text{num\_blocks} \rceil$ 个非零元（完整归并路径变体还将 $M$ 次行步进与 $\text{nnz}$ 次非零元消费合成为长 $M + \text{nnz}$ 的路径等分，一并均摊连续空行的扫描开销）。第 `bid` 号线程块确定非零元区间 `[nz_start, nz_end)` 后，只需在单调非递减的 `row_ptr` 上执行两次 $O(\log M)$ 二分查找，即可定位起止行号。由此，连续短行被自动合并进同一线程块，独占上万非零元的超长重行则被拆给数十个线程块并发归约，仅在跨块切分边界行处汇总部分和；同时线程束沿稠密右矩阵 `b_dense` 的列维 $N$ 并行展开，使每次间接寻址读取在列维保持 128 字节合并事务。具体定位与均衡计算逻辑如下所示。

```python
def partition_csr_by_nnz(row_ptr, num_blocks):
    """按非零元总数均分工作量，用二分查找定位每个线程块的起止非零元与行号。"""
    total_nnz = row_ptr[-1]
    chunk = math.ceil(total_nnz / num_blocks) if total_nnz > 0 else 0
    tasks = []
    for bid in range(num_blocks):
        nz_start = min(bid * chunk, total_nnz)
        nz_end = min((bid + 1) * chunk, total_nnz)
        if nz_start >= nz_end:
            continue
        r_start = bisect.bisect_right(row_ptr, nz_start) - 1
        r_end = bisect.bisect_right(row_ptr, nz_end - 1) - 1
        tasks.append((nz_start, nz_end, r_start, r_end))
    return tasks


def spmm_csr_balanced(row_ptr, col_idx, vals, b_dense, m, n, num_blocks):
    """基于非零元均衡划分执行稀疏矩阵乘稠密矩阵 C = A_csr * B_dense。"""
    c_out = [0.0] * (m * n)
    for nz_start, nz_end, r_start, r_end in partition_csr_by_nnz(row_ptr, num_blocks):
        for r in range(r_start, r_end + 1):
            seg_lo = max(row_ptr[r], nz_start)
            seg_hi = min(row_ptr[r + 1], nz_end)
            for nz in range(seg_lo, seg_hi):
                k = col_idx[nz]
                a_val = vals[nz]
                for j in range(n):
                    c_out[r * n + j] += a_val * b_dense[k * n + j]
    return c_out
```

在极端长尾边界下，若 $8 \times 24$ 矩阵把全部 24 个非零元集中于第 2 行、其余 7 行全空，启动 6 个线程块时二分查找会自动将第 2 行拆为 6 段各含 4 个非零元的并行切片，彻底消除单核串行拖尾。

## 硬件二比四半结构化稀疏与多路选择通路

纯软件稀疏方案始终面临精度与硬件效率的拉锯，标量无结构稀疏对精度友好却丧失张量核心加速，大微块 BSR 能驱动张量核心却因整块清零易伤及预训练模型精度。为从微架构层调和这一矛盾，现代图形处理器（自英伟达 Ampere 架构引入，并在 Hopper 与 Blackwell 架构扩展至 FP8 与 FP4 精度）设计了原生支持 2:4 半结构化稀疏（semi-structured sparsity，即在固定长度连续局部窗口内强制限定非零元个数上限的细粒度结构化稀疏模式）的稀疏张量核心（Sparse Tensor Core，即前端集成位索引硬件多路选通阵列、支持以双倍峰值算力执行半宽压缩矩阵乘的专用矩阵单元）[^747-mishra-2021]。

[^747-mishra-2021]: 硬件原生 2:4 半结构化稀疏通路与重训练方法详见英伟达 Ampere 架构白皮书及 Asit Mishra 等人 2021 年论文《Accelerating Sparse Deep Neural Networks》。如 6.3.2 所述，每连续 4 个权重保留幅值最大的 2 个并配合简短微调，通常可无损保持稠密基线精度。

在 2:4 半结构化稀疏约束下，形状为 $M \times K$ 的权重矩阵 $W$ 沿归约维 $K$ 每连续 4 个元素组成一个四元组，至多保留 2 个非零元素（局部稀疏度至少 $50\%$）；若剪枝后不足 2 个非零元则在空闲槽位补零，使每个四元组固定压缩为 2 个数值。每 4 个相邻位置留有 $\binom{4}{2} = 6$ 种组合，精度保持能力远优于大块 BSR，同时压缩后权重形状严格固定为规整的 $M \times (K / 2)$，彻底根除了行长不均引发的控制流发散。

权重离线打包格式与稀疏张量核心选通数据通路如下图所示。离线压缩时，每组四元组提取 2 个保留值紧凑存入半宽数组 `w_comp`，并为每个保留值记录一个 2 比特相对列偏移索引（二进制 00、01、10、11 对应槽位 0 至 3），每 4 个权重仅需 4 比特（半字节 nibble）索引存入 `meta_nibbles`。以 16 比特 FP16 核算，原稠密四元组占 64 比特，2:4 压缩后占 32 比特数值加 4 比特索引共 36 比特，计入索引后仍净省 $43.75\%$ 的权重显存容量与读取带宽。

![硬件二比四半结构化稀疏的四元组压缩编码与稀疏张量核心前端四选二多路选择器单拍乘加数据通路。](fig/semi_structured_2to4.svg){width=88%}

运行期计算 $Y = X W^{\top}$（稠密激活 $X \in \mathbb{R}^{T \times K}$ 保持原排布）时，线程束以合并指令将稠密激活四元组、半宽权重 `w_comp` 及 4 比特索引读入寄存器。在稀疏张量核心前端，4 比特索引直接门控硬件四选二多路选择器（multiplexer，简称 MUX，即按多位控制信号从多路并行输入中单周期选通指定子集的数字组合逻辑电路），单拍内挑出与保留权重原列号匹配的 2 个激活项并跳过零权重对应项，送入后端乘加树完成点积。原本需两拍归约的 $K$ 维跨度现在单拍算完，省去了软件间接寻址开销，使稀疏张量核心等效数学峰值算力达到稠密模式的 2 倍。下面的 `compress_2to4` 与 `sparse_gemm_2to4` 展示了位级打包与多路选通机理。

```python
def compress_2to4(w_dense, m, k):
    """将满足 2 比 4 约束的权重压缩为半宽数值数组与 4 比特两位索引元数据。"""
    assert k % 4 == 0
    w_comp = []
    meta_nibbles = []
    for r in range(m):
        for g in range(0, k, 4):
            quad = w_dense[r * k + g : r * k + g + 4]
            nz_pairs = [(idx, val) for idx, val in enumerate(quad) if val != 0.0]
            if len(nz_pairs) > 2:
                raise ValueError("违反 2 比 4 结构化稀疏约束")
            while len(nz_pairs) < 2:
                used = {p[0] for p in nz_pairs}
                pad_idx = next(i for i in range(4) if i not in used)
                nz_pairs.append((pad_idx, 0.0))
            nz_pairs.sort(key=lambda item: item[0])
            (idx0, val0), (idx1, val1) = nz_pairs
            w_comp.extend([val0, val1])
            meta_nibbles.append((idx0 & 0x3) | ((idx1 & 0x3) << 2))
    return w_comp, meta_nibbles


def sparse_gemm_2to4(x_dense, w_comp, meta_nibbles, n_tokens, m_out, k_in):
    """模拟稀疏张量核心的两位索引多路选择器计算 Y = X * W^T。"""
    y_out, groups = [0.0] * (n_tokens * m_out), k_in // 4
    for t in range(n_tokens):
        for r in range(m_out):
            acc = 0.0
            for g in range(groups):
                nib = meta_nibbles[r * groups + g]
                i0, i1 = nib & 0x3, (nib >> 2) & 0x3
                w0, w1 = w_comp[(r * groups + g) * 2 : (r * groups + g) * 2 + 2]
                acc += x_dense[t * k_in + g * 4 + i0] * w0 + x_dense[t * k_in + g * 4 + i1] * w1
            y_out[t * m_out + r] = acc
    return y_out
```

在底层编译生成层（衔接 7.3.5），底层稀疏矩阵指令（如 `mma.sp.sync.aligned`）严格规定了束内特定线程持有对应分块的索引半字节。厂商库 cuSPARSElt 会在离线打包阶段按硬件寄存器拓扑预先对 `meta_nibbles` 做交错重排，在大批次计算受限场景下可兑现 1.5 至 1.8 倍实测加速，在小批次解码等带宽受限场景下也能凭借近半权重读取缩减显著降低延迟。

## 三维点云子流形稀疏卷积与规则映射表

6.3.6 讨论的车载激光雷达点云感知与三维重建天然具备极高空间稀疏度。反射点仅附着在道路、车辆与建筑外表面，若将周围空间划分为 $1000 \times 1000 \times 40$ 的三维体素（voxel，即将连续三维空间按固定步长离散化划分得到的规则立方体网格单元）阵列，四千万总体素中非空活跃站点（active sites）常仅数十万个，空间占用率不足 $1\%$ 至 $5\%$。

若直接套用 7.4.3 的稠密卷积与 Im2Col 展开处理三维网格，会立即遭遇两重困境。其一是立方级显存膨胀与无效空算，展开四千万体素的 27 邻域矩阵耗费数十吉字节显存，且逾 $95\%$ 算力都在做零值空乘。其二是子流形膨胀（submanifold dilation，即标准卷积在非零体素毗邻空白网格上持续产生新非零响应，致使稀疏几何表面随层数加深迅速向四周弥散填满三维空间的现象），仅堆叠三五层标准三维卷积便会模糊几何边界并退化回稠密计算。

为此，Benjamin Graham 等人提出了子流形稀疏卷积（submanifold sparse convolution，即严格约束输出活跃空间站点集合与输入活跃站点集合完全一致的三维稀疏卷积算子）及规则映射表（rulebook，即按卷积核空间偏移分组记录输入与输出同时活跃的紧凑站点序号配对表）流水线[^747-graham-2018]。系统仅存储 $N_{\text{act}}$ 个活跃站点的三维坐标列表与紧凑特征表 $F^{\text{in}} \in \mathbb{R}^{N_{\text{act}} \times C_{\text{in}}}$，输出同样保持为 $F^{\text{out}} \in \mathbb{R}^{N_{\text{act}} \times C_{\text{out}}}$（仅在跨步下采样层更新活跃集）。为避免逐点遍历 27 个邻域引发线程束发散，规则映射表将视角反转为以卷积核偏移为中心，拆解为如下图所示的四个阶段。

[^747-graham-2018]: 子流形稀疏卷积与规则映射表引擎由 Benjamin Graham、Martin Engelcke 与 Laurens van der Maaten 于 2018 年在《3D Semantic Segmentation with Submanifold Sparse Convolutional Networks》中提出，后经 SpConv 与 TorchSparse 系列演进为融合收集散射寻址的点云算子库。

![三维点云子流形稀疏卷积借助空间坐标哈希表构建偏移规则映射表并执行收集、紧凑矩阵乘与散射累加的四阶段流水。](fig/submanifold_rulebook.svg){width=90%}

在第一与第二阶段，设备核函数构建并行空间坐标哈希表，将每个活跃坐标映射至紧凑行序号 $s \in [0, N_{\text{act}})$；随后遍历 $3 \times 3 \times 3$ 卷积核的 27 个空间偏移 $\delta_k = (\Delta x, \Delta y, \Delta z)$，并行探测每个活跃输出坐标平移后的源坐标 $p_{\text{out}} + \delta_k$ 是否命中哈希表，将命中的紧凑序号对 `(in_id, out_id)` 记入偏移规则表 $R_k$。由于子流形卷积不改变活跃坐标集，同空间分辨率下连续堆叠的十余层卷积可全程共享同一张规则映射表，彻底摊薄哈希建表开销。

在第三与第四阶段，零散三维卷积被化归为至多 27 次无零行稠密矩阵乘。中心偏移 $(0, 0, 0)$ 下输入输出序号一一重合，无需搬移即可直接执行整表矩阵乘 $F^{\text{in}} W_{\text{center}}$；其余非空偏移 $k$ 先按 `in_id` 收集（gather）连续特征块 $G_k \in \mathbb{R}^{|R_k| \times C_{\text{in}}}$，调用张量核心算出 $U_k = G_k W_k$，再按互不重复的 `out_id` 无原子锁冲突地散射（scatter）累加回 $F^{\text{out}}$。具体建表与卷积流水实现如下所示。

```python
def build_submanifold_rulebook(coords, kernel_size=3):
    """利用三维活跃体素坐标哈希表生成子流形稀疏卷积的偏移规则映射表。"""
    radius = kernel_size // 2
    coord_to_id = {pt: idx for idx, pt in enumerate(coords)}
    rulebook = {}
    offsets = [
        (dx, dy, dz)
        for dx in range(-radius, radius + 1)
        for dy in range(-radius, radius + 1)
        for dz in range(-radius, radius + 1)
    ]
    for k_idx, (dx, dy, dz) in enumerate(offsets):
        pairs = []
        for out_id, (x, y, z) in enumerate(coords):
            in_id = coord_to_id.get((x + dx, y + dy, z + dz))
            if in_id is not None:
                pairs.append((in_id, out_id))
        if pairs:
            rulebook[(k_idx, (dx, dy, dz))] = pairs
    return rulebook


def submanifold_spconv3d(features, weights, rulebook, c_in, c_out):
    """按规则映射表执行收集-紧凑矩阵乘-散射累加，跳过全部空白空间与空偏移。"""
    num_sites = len(features)
    out_feats = [[0.0] * c_out for _ in range(num_sites)]
    for (k_idx, offset), pairs in rulebook.items():
        w_k = weights[k_idx]
        if offset == (0, 0, 0):
            for s in range(num_sites):
                for co in range(c_out):
                    out_feats[s][co] += sum(features[s][ci] * w_k[ci][co] for ci in range(c_in))
            continue
        gathered = [features[in_id] for in_id, _ in pairs]
        gemm_buf = [
            [sum(row[ci] * w_k[ci][co] for ci in range(c_in)) for co in range(c_out)]
            for row in gathered
        ]
        for pair_i, (_, out_id) in enumerate(pairs):
            for co in range(c_out):
                out_feats[out_id][co] += gemm_buf[pair_i][co]
    return out_feats
```

在 $10 \times 10 \times 10 = 1000$ 网格仅激活 25 个体素（占用率 $2.5\%$）的场景下，规则映射表跳过了全部 975 个空白体素与空偏移。TorchSparse++ 与 SpConv v2 等算子库进一步采用隐式矩阵乘融合，将 `in_id` 收集与 `out_id` 散射寻址直接并入 7.4.2 分块矩阵乘核函数的加载与写回阶段，省去显式中间缓冲区 $G_k$ 与 $U_k$ 的片外显存往返。

## 混合专家动态路由失衡与块对齐派发合并

前文剪枝权重与点云体素的非零位置在单层计算前均已确定，而在当代前沿大语言模型（如 Mixtral、DeepSeek-V2 与 V3、Qwen-MoE，模型结构详见 6.2.3）中，占总参数量八成以上的前馈层普遍采用运行期数据依赖的混合专家架构。在含 $E$ 个专家的 MoE 层中，对 $T$ 个隐藏维为 $H$ 的输入词元激活 $X \in \mathbb{R}^{T \times H}$，线性门控路由器实时为每个词元选出得分最高的 $K$ 个专家（Top-$K$ 路由，如 $E = 64$ 选 $K = 8$）及归一化门控权重 $g_{t, 0}, \dots, g_{t, K-1}$，输出概率加权和

$$y_t = \sum_{s=0}^{K-1} g_{t, s} \, \text{Expert}_{e(t, s)}(x_t)$$

每个词元仅激活 $K \ll E$ 个专家，使模型在单词元算量基本不变下将参数容量放大十余倍。但在底层核函数与 7.1.3 主机异步流调度视角下，每步总共 $T \times K$ 次调用分落到各专家的词元计数 $n_0, \dots, n_{E-1}$ 完全由输入语义在 GPU 上动态产生，CPU 主机事先无从知晓，且热门专家与冷门专家词元数极度悬殊，冷门专家甚至完全为空（$n_e = 0$）。

面对这 $E$ 个行数 $n_e$ 动态波动的矩阵乘法，两种朴素方案均存在严重缺陷。若先把计数数组拷回 CPU 主机再循环启动 $E$ 次单矩阵乘核函数，会强行插入设备到主机同步屏障，造成数十至上百微秒的设备等待气泡，且大批小核函数启动开销高、流式多处理器填充率低。若采用 GShard 与 Switch Transformer 早期的静态容量裁剪方案，预设单专家容量上限 $C = \lceil \alpha \cdot \frac{T K}{E} \rceil$ 强行拼成统一三维形状 $[E, C, H]$ 调用等尺寸批量矩阵乘，则会陷入如下图所示的两难困境。以 19 个词元经 Top-2 路由形成偏斜计数 $[15, 12, 0, 11]$ 为例，设小容量 $C = 12$ 会直接截断丢弃专家 0 超出的 3 个词元并损伤长文本推理精度，同时空专家 2 仍空算 12 行零；设包络最热专家并对齐块高 4 的大容量 $C = 16$ 虽无丢弃，却需分配 $4 \times 16 = 64$ 行，其中 26 行为全零填充，浪费逾四成张量核心算力。

![混合专家动态路由产生偏斜词元计数后，静态小容量截断丢弃词元与静态最大包络填充浪费算力的两难对照。](fig/moe_routing_dilemma.svg){width=88%}

为同时实现零词元丢弃、零主机同步与极小填充浪费，Trevor Gale 等人在 MegaBlocks 中确立了无丢弃混合专家（dropless MoE，即不设静态截断上限、依靠设备端块对齐动态重排与不等长分组矩阵乘完整处理全部路由词元的执行架构）[^747-gale-2023]，现已成为 Megatron-LM、vLLM 与 SGLang 标准的三步协同核函数链，依次由块对齐重排派发、持久化分组矩阵乘与门控加权合并串联而成。首尾两步的数据流如下图所示。

[^747-gale-2023]: 无丢弃混合专家的块对齐前缀和重排与零主机同步算子设计由 Trevor Gale、Deepak Narayanan、Cliff Young 与 Matei Zaharia 于 2023 年在《MegaBlocks: Efficient Sparse Training with Mixture-of-Experts》中提出，化解了静态容量方案在词元丢弃与大面积补零之间的矛盾。

![无丢弃混合专家利用块对齐排他前缀和构造紧凑重排缓冲区，并由反向索引表驱动寄存器内无争用加权合并的数据流。](fig/dropless_moe_align.svg){width=90%}

第一步是词元块对齐重排派发核函数（permute / dispatch）。由于后续分组矩阵乘以固定行分块高度 $B_M$（如张量核心常用的 64 或 128 行，示意账本取 $B_M = 4$）切分任务，若不同专家词元首尾紧挨存放，单个 $B_M$ 分块就会混入两个专家的词元并破坏地址对齐。为此，派发核函数统计出真实词元数 $n_e$ 后，仅将非空专家尾块向上补齐为 $B_M$ 的最小整数倍，空专家严格保持 0 行

$$n_e^{\text{pad}} = \left\lceil \frac{n_e}{B_M} \right\rceil B_M \quad (n_e > 0), \qquad n_e^{\text{pad}} = 0 \quad (n_e = 0)$$

随后在设备端调用 5.1.8 与 7.4.4 介绍的排他前缀和（exclusive prefix sum，即将序列映射为每个位置之前所有元素累加和且首项为零的并行扫描原语），生成对齐起始偏移表 `expert_offsets`。由此，空专家占 0 行，非空专家尾部至多补 $B_M - 1$ 行零，总填充严格小于 $E (B_M - 1)$ 行，与最热专家词元数彻底脱钩。搬移词元进入 `permuted_x` 时，核函数同步将目标行号记入形状为 $T \times K$ 的反向索引表 `inv_map`，如下所示。

```python
def moe_permute_align(tokens, topk_ids, num_experts, block_m):
    """统计各专家词元数，按 block_m 向上取整求前缀和，重排词元并记录反向索引。"""
    num_tokens, hidden, top_k = len(tokens), len(tokens[0]), len(topk_ids[0])
    counts = [sum(e == idx for row in topk_ids for e in row) for idx in range(num_experts)]
    expert_offsets = [0]
    for c in counts:
        expert_offsets.append(expert_offsets[-1] + (((c + block_m - 1) // block_m) * block_m if c else 0))
    permuted_x = [[0.0] * hidden for _ in range(expert_offsets[-1])]
    inv_map = [[0] * top_k for _ in range(num_tokens)]
    cursors = list(expert_offsets[:-1])
    for t, row in enumerate(topk_ids):
        for slot, e in enumerate(row):
            permuted_x[cursors[e]], inv_map[t][slot] = list(tokens[t]), cursors[e]
            cursors[e] += 1
    return permuted_x, expert_offsets, inv_map, counts
```

在中间专家计算产出 `permuted_y` 后，第三步门控加权合并核函数（unpermute / combine）负责还原词元顺序。若从专家输出主动向原始词元行散射累加，同一词元的 $K$ 个分支会争写同一地址而触发慢速全局原子加法。借助反向索引表 `inv_map`，合并核函数改以原始词元 $t \in [0, T)$ 为并行维度，每个词元线程束按 `inv_map[t]` 读回 $K$ 行结果，在片上单精度寄存器内算完概率加权和并单次合并写回，尾部对齐补零行因不被引用而自然丢弃，如下所示。

```python
def moe_unpermute_combine(permuted_y, inv_map, topk_weights):
    """按反向索引读取每个词元激活的多个专家输出，乘以门控概率权重原位归约还原。"""
    num_tokens = len(inv_map)
    top_k = len(inv_map[0])
    out_dim = len(permuted_y[0])
    combined = [[0.0] * out_dim for _ in range(num_tokens)]
    for t in range(num_tokens):
        for slot in range(top_k):
            src_row = inv_map[t][slot]
            gate_w = topk_weights[t][slot]
            for c in range(out_dim):
                combined[t][c] += gate_w * permuted_y[src_row][c]
    return combined
```

## 持久化分组矩阵乘与跨卡专家并行衔接

衔接派发与合并的核心算力引擎是不等长分组矩阵乘（Grouped GEMM，即单次核函数启动内并发执行多组具有独立权重且行维不等的稠密矩阵乘法的复合算子，基础概念见 7.4.2）。重排后每个活跃专家 $e$ 的输入都是 `permuted_x` 中行高为 $B_M$ 整数倍的连续子矩阵，需右乘专家权重 $W_e \in \mathbb{R}^{H \times N_{\text{out}}}$。由于 `expert_offsets` 刚在 GPU 显存内生成，各专家行分块数 $t_e = (\text{expert\_offsets}[e + 1] - \text{expert\_offsets}[e]) / B_M$ 对异步下发指令的 CPU 主机仍属未知。

为免除主机同步，现代算子库结合 7.4.4 的持久化线程块网格（persistent thread-block grid，即仅固定启动与物理流式多处理器数量相当的常驻线程块、在设备端循环拉取计算分块的调度模式）与 7.4.6 的动态寻址机制，构建出如下图所示的持久化分组矩阵乘核函数。

![持久化分组矩阵乘在设备端构造虚拟分块偏移表，由常驻流式多处理器线程块经二分查找零主机同步消费不等长专家矩阵。](fig/persistent_grouped_gemm.svg){width=88%}

主机始终以流式多处理器数量 `num_sms` 作为固定网格大小异步启动核函数。核函数在设备端扫描 `expert_offsets`，跳过空专家并对活跃专家行分块数求排他前缀和，就地构造虚拟行分块偏移表 `tile_offsets` 及总二维分块数 `total_tiles`。随后各常驻线程块跨步轮询线性任务号 `linear_tile`，解出全局虚拟行块号 `m_tile_global` 与列块号 `n_tile`，在短表 `tile_offsets` 上执行一次纳秒级二分查找反解出活跃专家编号 $e$ 与局部行起点，随即加载 `permuted_x` 与权重 $W_e$ 驱动张量核心连续完成乘加，如下所示。

```python
def grouped_gemm_persistent(permuted_x, expert_weights, expert_offsets, block_m, block_n, num_sms):
    """持久化线程块通过设备端虚拟分块偏移表连续消费各专家不等长分块，零主机同步。"""
    hidden = len(permuted_x[0]) if permuted_x else 0
    out_dim = len(expert_weights[0][0])
    total_rows = expert_offsets[-1]
    permuted_y = [[0.0] * out_dim for _ in range(total_rows)]
    tile_offsets = [0]
    active_experts = []
    for e in range(len(expert_weights)):
        rows_e = expert_offsets[e + 1] - expert_offsets[e]
        if rows_e > 0:
            active_experts.append(e)
            tile_offsets.append(tile_offsets[-1] + rows_e // block_m)
    total_m_tiles = tile_offsets[-1]
    n_tiles = math.ceil(out_dim / block_n)
    total_tiles = total_m_tiles * n_tiles
    for sm_id in range(num_sms):
        for linear_tile in range(sm_id, total_tiles, num_sms):
            m_tile_global = linear_tile // n_tiles
            n_tile = linear_tile % n_tiles
            idx = bisect.bisect_right(tile_offsets, m_tile_global) - 1
            e = active_experts[idx]
            local_m_tile = m_tile_global - tile_offsets[idx]
            row_base = expert_offsets[e] + local_m_tile * block_m
            col_base = n_tile * block_n
            col_end = min(col_base + block_n, out_dim)
            w_e = expert_weights[e]
            for r in range(row_base, row_base + block_m):
                for c in range(col_base, col_end):
                    permuted_y[r][c] = sum(permuted_x[r][h] * w_e[h][c] for h in range(hidden))
    return permuted_y
```

回看计数为 $[15, 12, 0, 11]$ 且 $B_M = 4$ 的定量账本，派发核函数将行数对齐为 $[16, 12, 0, 12]$ 共 40 行（仅 2 行填充），较静态最大包络的 64 行削减了 $92.3\%$ 的填充浪费；持久化分组矩阵乘在设备端自动跳过空专家 2，构造出值为 $[0, 4, 7, 10]$ 的 `tile_offsets` 零同步算完 10 个有效行分块。在双层门控专家前馈网络（上投影与门控线性层、SwiGLU 激活、下投影线性层）中，两级分组矩阵乘与中间 SwiGLU 激活核函数全程驻留在紧凑重排空间内接力执行，整层仅需一次头部派发与一次尾部合并。

当总专家权重超出单卡显存容量时，该单卡三步核函数链直接构成第 8 章分布式系统的单机执行内核。分布式训练与推理中，非专家稠密层常采用 8.1.3 的数据并行同步梯度，而专家层采用 8.1.5 详述的专家并行（Expert Parallelism，简称 EP，即将不同专家权重分片放置于不同加速卡并在运行期跨卡交换路由词元的并行策略）。源卡先按目标设备号打包词元，调用 8.1.2 的全对全集合通信（All-to-All，即通信组内每张卡向其余各卡分别发送独立定制数据切片的通信原语）投递至目标卡；目标卡在本地执行块对齐重排与持久化分组矩阵乘后，再经反向全对全通信发回源卡完成加权合并。在 8.2.4 讨论的高吞吐分布式推理引擎中，跨节点收发更与持久化分组矩阵乘在核内分流式多处理器并行重叠，将网络延迟隐藏于矩阵乘流水之下。至此，从稠密矩阵乘、卷积、归约、分块注意力到稀疏与混合专家核函数的单算子优化体系已完整闭合；紧接着的 7.4.8 将升维至工业级算子库分派架构、数值精度验证流程以及昇腾 Ascend C 三级流水线开发范式，完成整节算子与核函数优化的工程收束。

## 参考来源

| 来源类型 | 文献、手册或课程名称 | 核心对应内容 |
| --- | --- | --- |
| 学术论文 | Duane Merrill, Michael Garland. *Merge-Based Parallel Sparse Matrix-Vector Multiplication* (SC 2016) | 幂律长尾稀疏矩阵在图形处理器上的归并路径切分与基于 `row_ptr` 二分查找的非零元负载均衡核函数 |
| 学术论文与白皮书 | Asit Mishra et al. *Accelerating Sparse Deep Neural Networks* (arXiv:2104.08378, 2021) 及 *NVIDIA A100 Tensor Core GPU Architecture Whitepaper* | 硬件原生 2:4 半结构化稀疏权重打包格式、两位索引四选二多路选择器张量核心通路与一步微调流程 |
| 学术论文 | Benjamin Graham, Martin Engelcke, Laurens van der Maaten. *3D Semantic Segmentation with Submanifold Sparse Convolutional Networks* (CVPR 2018) | 抑制三维空间稀疏边界膨胀的子流形稀疏卷积定义，以及空间哈希规则映射表驱动的收集、矩阵乘与散射流水 |
| 学术论文 | Haotian Tang, Zhijian Liu, Xiuyu Li, Yujun Lin, Song Han. *TorchSparse++: Efficient Point Cloud Engine* (CVPRW 2023) | 三维点云稀疏卷积中的隐式矩阵乘收集散射融合核函数与自适应偏移分组批处理调度 |
| 学术论文 | Trevor Gale, Deepak Narayanan, Cliff Young, Matei Zaharia. *MegaBlocks: Efficient Sparse Training with Mixture-of-Experts* (MLSys 2023) | 无丢弃混合专家的块对齐排他前缀和重排派发、设备端零主机同步分块矩阵乘与反向索引加权合并架构 |
| 大学公开课程 | MIT 6.5940 *TinyML and Efficient Deep Learning Computing* (Song Han, Lectures on Pruning and Sparsity) | 细粒度剪枝、块稀疏与硬件 2:4 半结构化稀疏的存储带宽账本及稀疏点云加速引擎设计 |
