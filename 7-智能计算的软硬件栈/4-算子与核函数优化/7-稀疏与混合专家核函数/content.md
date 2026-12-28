# 稀疏与混合专家核函数

在 7.4.2 至 7.4.6 中，无论是多级分块的通用矩阵乘法、经数据展开归约为矩阵乘的二维卷积，还是驻留片上共享内存的分块注意力，其高吞吐执行的共同前提都是输入张量在内存中呈现连续规整的稠密排布，且每个元素都无差别地参与固定的乘加流水。然而，随着深度学习模型参数规模向千亿乃至万亿级扩张，以及三维激光雷达点云等几何感知任务的普及，稠密计算中“总参数量或空间体积与单步计算量严格线性绑定”的模式遭遇了算力与显存墙。为了在不成倍增加单步算术开销的前提下扩展模型容量或处理大尺度三维空间，现代智能计算广泛引入三类稀疏与条件计算机制，包括剪除冗余连接权重的模型稀疏化、仅在非空几何表面展开运算的三维空间稀疏卷积，以及按输入词元动态激活少数专家子网络的混合专家模型（Mixture-of-Experts，简称 MoE）。这些机制在算法层面显著削减了理论浮点运算次数，却打破了稠密张量的规则性，使底层加速器核函数同时面临间接寻址带宽膨胀、并行线程负载偏斜以及固定形状矩阵计算单元闲置三重硬件挑战。

沿用 7.2.1 与 7.4.1 的术语约定，本小节下文提及“算子”时指计算图中的高层数学运算（如稀疏线性投影或混合专家前馈层），提及“核函数”（kernel）时专门指发射到图形处理器或专用 AI 加速器上并行执行的底层设备程序；提及“主机”时均指负责运行驱动与下发调度指令的 CPU 主机。围绕“如何将不规则的稀疏与动态路由负载重新组织为硬件擅长的紧凑分块矩阵乘法”这一主线，本小节分为三个紧密衔接的部分展开，整体逻辑结构如下图所示。

![本小节的逻辑结构导图。围绕稀疏与条件计算引发的间接寻址、负载偏斜与张量核心闲置三类硬件瓶颈，依次剖析稀疏存储格式与硬件二比四结构化稀疏、三维子流形稀疏卷积规则表流水以及无丢弃混合专家的三步核函数链。](fig/roadmap.svg){width=94%}

全节第一部分将从权重与图结构稀疏切入，先剖析无结构随机稀疏为何在现代图形处理器上难以把理论算量缩减转化为实测加速，对比坐标格式、压缩稀疏行格式与块压缩稀疏行格式在索引空间开销和合并访存粒度上的定量权衡；在此基础上，针对图神经网络与剪枝矩阵中普遍存在的幂律长尾行分布，该部分将讲解按非零元总数均分工作量的稀疏矩阵乘划分策略，并深入剖析现代图形处理器原生支持的二比四（`2:4`）半结构化稀疏如何借助两位索引硬件多路选择器同时实现权重显存减半与张量核心双倍峰值算力。

掌握静态二维稀疏矩阵如何重获分块规整性之后，第二部分将把视野拓展到自动驾驶与三维视觉中空间占用率常低于百分之五的三维体素点云数据。该部分将对比朴素稠密三维卷积造成的立方级空算浪费与非零边界膨胀现象，阐述子流形稀疏卷积如何利用空间坐标哈希表生成输入输出活跃站点与卷积核偏移之间的规则映射表，把零散的三维邻域卷积解耦为无零值空转的邻域收集、紧凑小矩阵乘与结果散射累加三步流水。

前两部分处理的稀疏位置在单次前向传播开始前均已固定或仅由输入几何坐标决定，而在当今大语言模型最核心的混合专家架构中，每个词元流向哪些专家完全取决于运行期门控网络的动态打分。第三部分将重点剖析这一动态条件路由问题。该部分将先分析各专家分到的词元数动态波动且彼此悬殊时，“逐专家同步启动小核函数”与“按静态最大容量补零拼成三维批量矩阵乘”两种朴素方案各自遭遇的同步停顿、词元丢弃或算力空转困境；随后完整拆解无丢弃（dropless）混合专家的三步协同核函数链，依次讲解基于并行直方图与前缀和的分块对齐重排派发核函数、依托持久化线程块与设备端虚拟分块表零同步消费不等长分块的分组矩阵乘核函数，以及按反向索引表原位归约的门控加权合并核函数，并交代单卡核函数链与 8.1.2、8.1.5 及 8.2.4 跨节点专家并行通信融合的系统衔接。

读完本小节，读者应当能够解释无结构稀疏在图形处理器上遭遇的三类硬件效率瓶颈，定量核算常见稀疏存储格式的索引空间开销，并阐述按非零元均衡划分与硬件二比四半结构化稀疏的执行机理；能够说明三维子流形稀疏卷积中规则映射表的生成过程以及收集、紧凑矩阵乘与散射流水的零空算优势；能够分析混合专家动态路由引发的填充与同步两难困境，并完整推导无丢弃混合专家三步核函数链中块对齐前缀和重排、持久化分组矩阵乘二分寻址与反向索引加权合并的协同设计（正文末尾附有简明参考解答，供学完对照自检）。

## 无结构稀疏的硬件困境与稀疏存储格式对比

在神经网络权重剪枝或图邻接矩阵运算中，一个形状为 $M \times K$ 的二维矩阵 $A$ 往往包含大量精确为零的元素。设矩阵中非零元素的总数为 $\text{nnz}$（number of nonzeros），则该矩阵的稀疏度（sparsity）定义为零元素占总元素数的比例

$$s = 1 - \frac{\text{nnz}}{M K}$$

当稀疏度 $s$ 达到 $90\%$ 时，矩阵乘法 $C = A B$（其中 $B \in \mathbb{R}^{K \times N}$ 为稠密激活或特征矩阵）所需的有效乘加次数理论上仅为稠密矩阵乘的十分之一。然而，如果非零元在矩阵中呈任意随机分布（称为无结构稀疏，unstructured sparsity），在现代图形处理器上直接跳过零元素编写核函数，实测耗时在稀疏度低于 $85\%$ 时经常慢于直接把零元素当作普通浮点数送入张量核心（Tensor Core）算完整个稠密矩阵乘法。

造成这一现象的根源在于无结构稀疏同时破坏了 5.3.1 至 5.3.3 与 7.4.1 建立的三项底层硬件效率支柱。第一项受损支柱是全局与共享内存的合并连续访存，在稠密矩阵乘中，同一线程束（warp）的 32 条线程总能按固定步长合并读取一整条 128 字节缓存行；而在无结构稀疏下，程序必须先从显存读出非零元的列下标数组，再以列下标作为偏移去右矩阵 $B$ 中间接寻址（indirect addressing）对应的行，随机跳变的列下标使每次内存事务仅命中缓存行中的零星字节，有效显存带宽骤降。第二项受损支柱是单指令多线程（SIMT）执行束的控制流一致性与负载均衡，不同行包含的非零元个数参差不齐，同一线程束内分配到短行的线程提前结束后只能等待分配到长行的同束线程，产生线程束内控制流发散。第三项受损支柱是硬件矩阵单元的利用率，如 7.1.2 与 7.4.2 所述，现代加速器的峰值算力高度集中在每次强制执行 $16 \times 8 \times 16$ 或更大规整微块乘加的张量核心上，通用标量浮点流水线的峰值吞吐往往不及其十分之一；随机散落的单个非零元无法凑成规整的稠密寄存器片段，迫使计算退回慢速标量乘加单元，令张量核心闲置。

为了在显存中紧凑表达稀疏矩阵并改善访存局部性，工程上最基础且应用最广的三种编码格式是坐标格式（coordinate format，简称 COO）、压缩稀疏行格式（compressed sparse row，简称 CSR）以及块压缩稀疏行格式（block compressed sparse row，简称 BSR）。三者的编码结构演进与下文即将讨论的负载均衡划分对照如下图所示。

![三种常见稀疏矩阵存储格式的索引演进（左）与幂律行长分布下稀疏矩阵乘的线程块划分对比（右）。从 COO 到 CSR 再到 BSR，单位非零元分摊的索引开销逐级下降且访存粒度对齐硬件矩阵单元；在核函数调度层，按非零元总数均分可彻底消除超长重行造成的单核拖尾。](fig/sparse_formats_spmm.svg){width=94%}

在坐标格式 COO 中，数据结构由三个长度均为 $\text{nnz}$ 的平行一维数组组成，分别记录每个非零元的行号 `row_idx`、列号 `col_idx` 与浮点数值 `vals`。COO 追加新非零元与按坐标排序极为直观，常作为图数据加载或三维体素化入口的交换格式；但每个非零元都必须附带两个整型索引，且按行累加输出时往往依赖跨线程分段归约或全局内存原子加法（atomic add）。

压缩稀疏行格式 CSR 将按行排序后充斥重复值的行号数组压缩为一个长度固定为 $M + 1$ 的行偏移指针数组 `row_ptr`，配合长度仍为 $\text{nnz}$ 的列号数组 `col_idx` 与数值数组 `vals`。其中 `row_ptr[r]` 与 `row_ptr[r + 1]` 分别给出第 $r$ 行非零元在 `col_idx` 和 `vals` 中的起止下标，满足 `row_ptr[0] = 0` 且 `row_ptr[M] = nnz`。CSR 省去了近半索引空间，并支持以 $O(1)$ 时间直接切片定位任意一行。我们可以通过显存开销核算来认清标量级 CSR 的盈亏平衡点。设矩阵元素采用 2 字节的半精度浮点（`fp16` 或 `bf16`），索引采用 4 字节的 32 位整数（`int32`），稠密存储 $M \times K$ 矩阵共占 $2 M K$ 字节，而 CSR 存储占用的总字节数为

$$S_{\text{CSR}} = 4 (M + 1) + (4 + 2)\,\text{nnz} \approx 6\,\text{nnz} + 4 M$$

忽略较小的行指针项 $4 M$，每保存一个 2 字节的有效权重，就必须额外付出 4 字节的列索引代价，合计 6 字节。只有当 $\text{nnz} < \frac{1}{3} M K$、即稀疏度 $s > 66.7\%$ 时，CSR 的总显存占用才开始低于稠密矩阵。若再计入间接寻址损耗与无法调用张量核心的算力落差，标量级 CSR 核函数通常需要稀疏度超过 $85\%$ 至 $95\%$ 才能在端到端延迟上胜过稠密张量核心矩阵乘。

为了同时压低索引开销并重新利用硬件张量核心，块压缩稀疏行格式 BSR 将稀疏粒度从单个标量提升为尺寸为 $b_r \times b_c$ 的二维稠密微块（例如 $16 \times 16$ 或 $32 \times 32$）。只要某个 $b_r \times b_c$ 子区域内存在非零元，BSR 就将该微块作为连续稠密小矩阵存入 `b_vals`，在索引层仅用长为 $M / b_r + 1$ 的块行指针 `b_row_ptr` 与长为非零微块数 $\text{nnzb}$ 的块列号 `b_col_idx` 记录微块位置。借此，整整 $b_r \times b_c$ 个元素共同分摊一个 4 字节块列号（如 $16 \times 16$ 微块将每元素平均列索引降至 `0.0156` 字节），且微块内部完全恢复连续排布，线程束可用 128 位向量指令合并加载并直接驱动张量核心。当然，如果原始非零元毫无空间聚集性，微块内仅有零星非零元时也必须补齐存储并计算其余填充零，因此 BSR 通常与块结构化剪枝或注意力块稀疏掩码（见 7.4.6）协同使用。三种格式的核心特征对比如下表所示。

| 对比维度 | 坐标格式（COO） | 压缩稀疏行格式（CSR） | 块压缩稀疏行格式（BSR，$b_r \times b_c$） |
| --- | --- | --- | --- |
| 索引数组开销（以 `int32` 计） | $8\,\text{nnz}$ 字节（行号与列号各一） | $4(M + 1) + 4\,\text{nnz}$ 字节 | $4(M / b_r + 1) + 4\,\text{nnzb}$ 字节 |
| 非零数值存储开销（以 `fp16` 计） | $2\,\text{nnz}$ 字节 | $2\,\text{nnz}$ 字节 | $2\,\text{nnzb} \cdot b_r b_c$ 字节（含块内补零） |
| 访存连续性与张量核心适配 | 逐标量随机跳转，仅用标量单元 | 行内连续但右矩阵随机，难用张量核心 | 块内完全连续合并，直接驱动张量核心 |
| 典型适用场景 | 稀疏图与三维体素初始生成排序 | 高稀疏度（常超 $90\%$）图邻接聚合 | 块剪枝权重、块稀疏注意力与科学计算网格 |

此处选取含 80 个非零元（稀疏度 $68.75\%$）且聚集在 5 个 $4 \times 4$ 子块内的 $16 \times 16$ 半精度矩阵作为示例（完整实现与测试见配套仓库本小节目录下的 `code/sparse_moe.py` 与 `code/test.py`）。之所以选择刚好跨过 $66.7\%$ 理论临界点的小规模分块稀疏矩阵，是因为它能直观对比标量索引开销与微块索引摊薄效果：稠密格式占 `512` 字节，标量 CSR 因列索引开销占用 `548` 字节，而 $4 \times 4$ BSR 仅占 `200` 字节，清晰展示了分块对摊薄元数据开销的作用。

## 稀疏矩阵乘的非零元均衡划分

在图卷积网络节点特征聚合以及高稀疏度无结构权重推理中，核心运算通常表现为基于 CSR 格式的稀疏矩阵乘稠密矩阵（sparse-dense matrix multiplication，简称 SpMM），即计算 $C = A_{\text{CSR}} B_{\text{dense}}$，其中稀疏左矩阵 $A$ 形状为 $M \times K$，稠密右矩阵 $B$ 形状为 $K \times N$。编写 GPU 上的 CSR SpMM 核函数时，最朴素的网格划分是“按行均分”，让每个线程束或线程块固定负责连续若干行，遍历 `row_ptr[r] .. row_ptr[r + 1]` 区间内的非零元并读取右矩阵对应行完成乘加。

当各行非零元个数大致均匀时，按行均分简洁高效；然而真实社交网络、知识图谱及幅度剪枝层的行长分布普遍呈现极度偏斜的幂律长尾（power-law distribution）。在一张大规模图邻接矩阵中，九成以上的普通行可能仅含寥寥几个非零元，而少数中心节点所在的“超长重行”却独占数千乃至数万个非零元。按行均分下，分到普通短行的成百上千个线程块在几微秒内便执行完毕，唯独领到超长重行的线程块在单个流式多处理器（SM）上串行循环数万步，其余数十个流式多处理器全部空转等待，核函数总耗时完全受限于最长的单行。

为了打破行边界对并行度的束缚，Duane Merrill 与 Michael Garland 提出了面向 CSR 稀疏运算的基于归并路径的非零元均衡划分（Merge-based SpMV / SpMM）策略[^merge-spmm]。由于 CSR 矩阵乘的实际算术与访存工作量正比于非零元总数 $\text{nnz}$，该策略直接把总数为 $\text{nnz}$ 的非零元数组切分为 `num_blocks` 份等长连续切片，让每个线程块严格认领 $\lceil \text{nnz} / \text{num\_blocks} \rceil$ 个非零元（完整归并路径实现还可将 $M$ 个行边界步进与 $\text{nnz}$ 个非零元消费合并为长 $M + \text{nnz}$ 的路径等分，连大批连续空行的扫描开销也一并均摊）。

[^merge-spmm]: 基于归并路径的稀疏矩阵负载均衡算法由 Duane Merrill 与 Michael Garland 于 2016 年在国际高性能计算大会论文《Merge-Based Parallel Sparse Matrix-Vector Multiplication》中系统提出，现已成为厂商稀疏库 cuSPARSE 及图学习库 DGL、PyG 处理幂律图 SpMM 的标准底座技术。

一旦第 `bid` 号线程块确定了自己负责的非零元全局下标区间 `[nz_start, nz_end)`，只需在单调非递减的 `row_ptr` 数组上执行两次耗时仅为 $O(\log M)$ 的二分查找（取最后一个满足 `row_ptr[r] <= nz_idx` 的行号 $r$），即可在核函数入口迅速算出 `nz_start` 与 `nz_end - 1` 各自所属的行号。如此一来，连续数十个短行会自动打包进同一线程块处理，而独占上万个非零元的单个超长重行则会被自动横跨切分给数十个线程块并发消费，仅需在跨块切分的边界行上通过原子累加或两阶段边界归约汇总部分和。下面的教学示意代码（完整实现见 `code/sparse_moe.py`）展示了这一定位与均衡计算过程。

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

在 `code/test.py` 的极端偏斜测试中，$8 \times 24$ 稀疏矩阵将全部 24 个非零元集中在第 2 行、其余 7 行全空；启动 6 个线程块时，二分查找自动把第 2 行拆解为 6 段各含 4 个非零元的并行任务，输出与稠密参考实现严格一致。在真实 GPU 核函数中，线程束还会沿稠密右矩阵的列维 $N$ 并行分块（让 32 条线程连续负责右矩阵同一行的 32 列），使每次间接寻址读出的 `b_dense[k, j .. j+31]` 在列维保持 128 字节合并内存事务。

## 硬件原生二比四结构化稀疏核函数

纯软件层面的稀疏方案始终存在精度与硬件效率的拉锯，标量级无结构稀疏对模型精度友好，却因失去张量核心而在中低稀疏度下无加速收益；大微块 BSR 虽能驱动张量核心，但整块置零对预训练模型精度冲击较大。为了从微架构层调和这一矛盾，现代图形处理器（自英伟达 Ampere 架构引入，并在 Hopper 与 Blackwell 架构延伸至 `fp8` 与 `fp4` 精度）设计了原生支持二比四（`2:4`）半结构化稀疏（semi-structured sparsity）的稀疏张量核心（Sparse Tensor Core）[^ampere-2to4]。

[^ampere-2to4]: 硬件原生 `2:4` 结构化稀疏数据通路与微调流程详见英伟达 Ampere 架构白皮书及 Asit Mishra 等人 2021 年论文《Accelerating Sparse Deep Neural Networks》。在连续 4 个权重中保留幅值最大的 2 个并配合简短微调，通常可无损保持稠密基线精度。

在 `2:4` 半结构化稀疏约束下，形状为 $M \times K$ 的权重矩阵 $W$ 沿公共归约维 $K$ 每连续切分出 4 个元素组成的四元组，至多保留 2 个非零元素（局部稀疏度至少 $50\%$）。若某四元组在剪枝后仅含 1 个或 0 个非零元，压缩器会在剩余零位置补入 `0.0`，使每个四元组都整齐压缩为固定 2 个存储值。每 4 个相邻权重留有 $\binom{4}{2} = 6$ 种非零位置组合，灵活性显著高于大块 BSR，同时压缩后的权重矩阵形状严格固定为规整的 $M \times (K / 2)$，彻底消除了行长不均导致的控制流发散。

稀疏张量核心的打包格式与硬件数据通路如下图所示。离线打包时，每组 4 个权重提取 2 个保留值紧凑存入半宽矩阵 `w_comp`，并为每个保留值记录一个 2 比特的列内相对位置索引（`00`、`01`、`10`、`11` 对应槽位 `0..3`），每组 4 个权重仅需 $2 \times 2 = 4$ 比特（半字节 nibble）索引元数据。以 16 比特半精度 `fp16` 计，4 个稠密权重原占 $64$ 比特，按 `2:4` 压缩后仅占 $2 \times 16 + 4 = 36$ 比特，计入索引后仍净省 $43.75\%$ 的权重显存与读取带宽。

![硬件原生二比四（2:4）半结构化稀疏的权重打包与稀疏张量核心多路选择数据通路。每连续 4 个权重压缩为 2 个保留值与两个 2 比特列偏移索引，在硬件内部直接门控四选二多路选择器从稠密输入激活中单周期挑出匹配项，使乘加阵列等效峰值算力翻倍。](fig/semi_structured_2to4.svg){width=94%}

进入运行期计算 $Y = X W^{\top}$（稠密输入激活 $X \in \mathbb{R}^{T \times K}$ 保持原样）时，线程束以合并指令将稠密激活四元组 `[x0, x1, x2, x3]`、半宽权重 `[w0, w1]` 及 4 比特索引读入寄存器。在稀疏张量核心前端，4 比特索引直接门控物理四选二多路选择器（4-to-2 multiplexer）阵列，单周期内从 `[x0, x1, x2, x3]` 中挑出与 `w0`、`w1` 原列号对齐的两个激活项（例如索引 `00` 与 `10` 直接选通 `x0` 与 `x2`，跳过零权重对应的 `x1` 与 `x3`），送入半宽乘加树完成点积。原本需两拍归约的 $K$ 维跨度现在一拍即可算完，稀疏张量核心的等效数学峰值算力由此达到稠密张量核心的两倍。配套代码中的 `compress_2to4` 与 `sparse_gemm_2to4` 模拟了这一位级索引打包与多路选通机理，如下所示。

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

实际部署时，由于底层稀疏矩阵指令（如 PTX 中的 `mma.sp.sync.aligned`）要求特定线程持有对应分块的元数据半字节，厂商库（如 cuSPARSElt）会在离线打包阶段对 `meta_nibbles` 预先做一次寄存器交错重排；在大批次计算受限场景下可兑现约 $1.5$ 至 $1.8$ 倍实测加速，在单批次解码等权重带宽受限场景下也能凭借近半显存缩减显著降低延迟。

## 三维稀疏卷积与规则映射表流水

另一类天然具备极高稀疏度的负载来自三维几何感知。在自动驾驶车载激光雷达（LiDAR）点云检测与三维重建中，传感器采集的有效反射点仅薄薄附着在道路、车辆与建筑外表面，其余空间全部为空。例如将车身周围划分为 $1000 \times 1000 \times 40$ 的三维体素（voxel）网格，总单元数达四千万，但非空活跃体素（active sites）通常仅有数十万个，空间占用率普遍不足 $1\%$ 至 $5\%$。

若直接套用 7.4.3 的稠密卷积与 `Im2Col` 展开处理此类三维网格，会立即遭遇两重困境。第一重是立方级显存膨胀与无效空算，对四千万体素展开 $3 \times 3 \times 3$ 邻域矩阵需耗费数十吉字节显存，且逾 $95\%$ 的算力都在做零值空乘。第二重是子流形膨胀效应（submanifold dilation），在标准卷积下，空白体素只要紧挨着任意一个非零体素，卷积后便会变为非零；仅堆叠三五层后，纤薄的物体表面点云就会逐层向外扩展并填满三维空间，破坏后续各层的稀疏性并模糊几何边界。

为此，Benjamin Graham 等人提出了子流形稀疏卷积（Submanifold Sparse Convolution）及其规则映射表（rulebook）核函数流水线[^submanifold-spconv]。子流形稀疏卷积规定输出特征图的活跃站点集合与输入的 $N_{\text{act}}$ 个活跃站点严格一致，仅存储三维整型坐标列表 $P = \{p_0, \dots, p_{N_{\text{act}}-1}\}$ 与紧凑特征表 $F^{\text{in}} \in \mathbb{R}^{N_{\text{act}} \times C_{\text{in}}}$，输出同样只在这 $N_{\text{act}}$ 个站点上计算为 $F^{\text{out}} \in \mathbb{R}^{N_{\text{act}} \times C_{\text{out}}}$（仅在跨步下采样过渡层才改变活跃集）。为了避免让每个点各自遍历 27 个邻域方向引发分支发散，规则映射表流水线将视角反转为“以卷积核偏移为中心”，拆解为如下图所示的四个阶段。

[^submanifold-spconv]: 子流形稀疏卷积与规则映射表引擎由 Benjamin Graham、Martin Engelcke 与 Laurens van der Maaten 于 2018 年在《3D Semantic Segmentation with Submanifold Sparse Convolutional Networks》中提出，后经 SpConv 与 TorchSparse 系列工作演进为支持隐式矩阵乘融合的高性能点云算子库。

![三维点云子流形稀疏卷积的规则映射表生成与收集、紧凑矩阵乘及散射累加四阶段流水线。系统利用空间哈希表找出每个卷积核偏移下输入与输出均活跃的配对列表，将零散空间邻域运算转化为一系列无零行的稠密矩阵乘，并支持进一步融合为隐式矩阵乘核函数。](fig/submanifold_spconv.svg){width=94%}

在第一与第二阶段，核函数先在显存中建立并行空间坐标哈希表（spatial hash table），将每个活跃坐标 $p_s = (x_s, y_s, z_s)$ 映射至紧凑行序号 $s \in [0, N_{\text{act}})$。随后遍历 $3 \times 3 \times 3$ 卷积核的每个空间偏移 $\delta_k = (\Delta x, \Delta y, \Delta z)$（$k = 0, \dots, 26$），并行查询所有活跃输出点加上偏移后的源坐标 $p_{\text{out}} + \delta_k$ 是否命中哈希表；凡命中活跃源点，便将紧凑序号对 `(in_id, out_id)` 记入第 $k$ 号偏移的规则列表 $R_k$。由于子流形卷积不改变活跃坐标集，主干网络中连续堆叠的十余层同分辨率卷积层可直接共享同一张规则映射表，将哈希建表开销彻底摊薄。

进入第三与第四阶段后，不规则三维卷积即化归为至多 27 次紧凑稠密矩阵乘。对中心偏移 $\delta_{13} = (0, 0, 0)$，每个活跃点自身必然活跃且输入输出序号一一对应，无需任何搬移，直接执行一次整表稠密矩阵乘 $F^{\text{in}} W_{\text{center}}$ 即可初始化输出。对非中心偏移 $k$，若列表 $R_k$ 为空则直接跳过；若含 $|R_k|$ 对有效连接，则先按 `in_id` 收集（gather）连续无零行的临时矩阵 $G_k \in \mathbb{R}^{|R_k| \times C_{\text{in}}}$，调用张量核心算出 $U_k = G_k W_k \in \mathbb{R}^{|R_k| \times C_{\text{out}}}$，最后按 `out_id` 将结果散射（scatter）累加回 $F^{\text{out}}$（固定偏移下各配对的 `out_id` 互不重复，散射无需原子锁）。示意实现如下所示（完整代码见 `code/sparse_moe.py`）。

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

在 `code/test.py` 中，$10 \times 10 \times 10 = 1000$ 的三维网格仅激活 25 个体素（占用率 $2.5\%$），规则映射表流水线跳过了全部 975 个空白体素，结果与三维稠密掩码参考卷积完全吻合。此外，TorchSparse 与 SpConv v2 等算子库还将 `in_id` 收集与 `out_id` 散射寻址直接融合进分块矩阵乘核函数的加载与写回阶段（隐式矩阵乘），省去了显式临时缓冲区 $G_k$ 与 $U_k$ 的片外显存往返。

## 混合专家模型的动态路由与批量计算困境

前文讨论的剪枝权重与点云体素在单次前向计算前均已确定稀疏位置，而在当代前沿大语言模型（如 Mixtral、DeepSeek-V2 / V3 与 Qwen-MoE）中，占总参数量八成以上的前馈网络普遍采用运行期数据依赖的混合专家模型（MoE）条件计算架构。

在包含 $E$ 个独立专家前馈子网络的 MoE 层中，给定 $T$ 个隐藏维为 $H$ 的输入词元激活 $X \in \mathbb{R}^{T \times H}$，轻量级线性门控路由器（gating router）会先为每个词元 $x_t$ 对 $E$ 个专家打分，选出得分最高的 $K$ 个目标专家（Top-$K$ 路由，如 $E = 64$ 选 $K = 8$，或 $E = 8$ 选 $K = 2$）及归一化路由概率 $g_{t, 0}, \dots, g_{t, K-1}$。第 $t$ 个词元的输出定义为所激活的 $K$ 个专家输出结果的概率加权和

$$y_t = \sum_{s=0}^{K-1} g_{t, s} \, \text{Expert}_{e(t, s)}(x_t)$$

通过让每个词元仅激活 $K \ll E$ 个专家，模型在保持单词元计算量基本不变的前提下将参数容量放大十余倍。但在底层核函数视角下，Top-$K$ 路由带来了棘手的动态性，每轮前向传播中总共 $T \times K$ 次调用落到各专家头上的词元计数 $n_0, n_1, \dots, n_{E-1}$（满足 $\sum_{e=0}^{E-1} n_e = T K$）完全由输入文本语义在 GPU 上实时产生，不仅 CPU 主机事先无从知晓，而且各专家词元数极度悬殊，热门专家可能一次涌入数千词元，冷门专家可能仅分到几个词元甚至为空（$n_e = 0$）。

面对这 $E$ 个行数 $n_e$ 互不相等且动态波动的矩阵乘法，两种朴素路径均存在严重缺陷。第一种朴素路径是先把设备端统计出的计数数组 `[n_0, ..., n_{E-1}]` 经总线拷回 CPU 主机，再由主机循环跳过空专家、逐一启动 $E$ 次单矩阵乘核函数。该路径强制引入了设备到主机的同步屏障（stream synchronization），迫使异步下发算子的 CPU 主机停顿等待 GPU 跑完前序门控核函数，产生数十至数百微秒的设备等待空泡，且连续发射数十个小核函数启动开销高、流式多处理器填充率低。

第二种早期折中路径（见于 GShard 与 Switch Transformer）是静态容量因子裁剪与统一补零，在编译期固定单专家容量上限 $C = \lceil \alpha \cdot \frac{T K}{E} \rceil$（$\alpha \ge 1$ 为容量因子），强行将所有专家输入重整为统一三维形状 $[E, C, H]$ 以调用标准三维等尺寸批量矩阵乘（batched GEMM）。然而静态容量 $C$ 难以兼顾精度与效率：若 $\alpha$ 设得较小，超载专家（$n_e > C$）多出的词元会被直接丢弃（token dropping），损伤长上下文与专业领域精度；若为避免丢弃将 $C$ 设为包络最热专家的 $\max_e n_e$，所有冷门与空专家都不得不对大量全零填充词元执行无效乘加，常浪费整层 $40\%$ 至 $70\%$ 以上的张量核心算力与显存带宽。

## 无丢弃混合专家的三步核函数链与分组矩阵乘

为了同时实现零词元丢弃、零 CPU 主机同步等待与零大面积填充浪费，Trevor Gale 等人在 MegaBlocks 中确立了基于块对齐与设备端动态调度的无丢弃混合专家（dropless MoE）执行架构，并发展为主流训练与推理引擎（如 Megatron-LM、vLLM 与 SGLang）标准的三步协同核函数链[^megablocks-moe]。该核函数链由词元重排派发（permute / dispatch）、持久化分组矩阵乘（persistent Grouped GEMM）以及门控加权合并（unpermute / combine）三个紧耦合设备核函数串联而成，全链路如下图所示。

[^megablocks-moe]: 无丢弃混合专家的块对齐与零主机同步算子设计由 Trevor Gale、Deepak Narayanan、Cliff Young 与 Matei Zaharia 于 2023 年在《MegaBlocks, Efficient Sparse Training with Mixture-of-Experts》中系统提出，化解了早期静态容量方案在词元丢弃与填充空转之间的两难。

![无丢弃混合专家（Dropless MoE）的三步协同核函数链与块对齐紧凑排布对照。系统先经并行直方图与块对齐前缀和将动态路由词元重排为连续紧凑的对齐分块，再由单个持久化分组矩阵乘核函数在设备端通过二分查找虚拟分块表零同步消费不等长专家矩阵，最后按反向索引表原位加权合并还原。](fig/dropless_moe_pipeline.svg){width=94%}

第一步是词元重排派发核函数（permute / dispatch）。原始输入 $X$ 中发往同一专家的词元散落在非连续行上，派发核函数需在设备端将发往专家 $0, 1, \dots, E-1$ 的词元依次紧凑聚集到一起。此处有一项关键的硬件对齐设计，下一步分组矩阵乘将以固定行分块尺寸 $B_M$（如张量核心常用的 $64$ 或 $128$ 行）切分任务，若前一个专家有 $15$ 个词元而下一个专家紧挨着从第 $15$ 行存放，同一个 $B_M$ 分块就会混入两个专家的词元或破坏起始地址的向量化对齐。

为此，派发核函数先通过并行直方图统计各专家真实词元数 $n_e$，随后仅对非空专家（$n_e > 0$）将其尾部分块向上补齐为 $B_M$ 的最小整数倍，补齐后的行数为

$$n_e^{\text{pad}} = \left\lceil \frac{n_e}{B_M} \right\rceil B_M \quad (n_e > 0), \qquad n_e^{\text{pad}} = 0 \quad (n_e = 0)$$

接着在设备端对 $[n_0^{\text{pad}}, \dots, n_{E-1}^{\text{pad}}]$ 求排他前缀和（exclusive prefix sum，原理见 7.4.4），即得各专家在重排缓冲区 `permuted_x` 中的对齐起始偏移 `expert_offsets[e]`。由此，空专家精确占 `0` 行，非空专家尾部至多补 $B_M - 1$ 行零，总填充严格小于 $E (B_M - 1)$ 行，与最热专家词元数彻底脱钩。在把第 $t$ 个词元的第 `slot` 个副本写入目标行时，核函数同步将该目标行号记入形状为 $T \times K$ 的反向索引表 `inv_map[t][slot]`。示意实现如下所示。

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

第二步是持久化分组矩阵乘核函数（persistent Grouped GEMM）。重排后每个活跃专家 $e$ 的输入都是 `permuted_x` 中一段行数为 $B_M$ 整数倍的连续矩阵，需乘上专家专属权重 $W_e \in \mathbb{R}^{H \times N_{\text{out}}}$。由于各专家的行分块数 $t_e = n_e^{\text{pad}} / B_M$ 仅驻留在 GPU 显存中，CPU 主机无法在启动前获知总输出分块数。

结合 7.4.4 的持久化线程块网格（persistent grid）与 7.4.6 的动态调度思想，分组矩阵乘核函数由主机统一启动固定 `num_sms` 个常驻线程块（匹配加速卡流式多处理器数量），彻底免除主机同步。核函数在设备端先对各活跃专家的行分块数 $t_e$ 求前缀和构造虚拟分块偏移表 `tile_offsets`，算出本轮总二维输出分块数 `total_tiles`。随后每个常驻线程块循环认领下一个线性分块号 `linear_tile`，解出全局行块号 `m_tile_global` 与列块号 `n_tile`，在长至多 $E + 1$ 的 `tile_offsets` 上做一次纳秒级二分查找，即可定位当前分块所属的活跃专家 $e$ 及局部行起点，随后加载 `permuted_x` 与 $W_e$ 的对应分块驱动张量核心完成乘加。示意实现如下所示。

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

在标准大模型的双层专家前馈网络（上投影与门控线性层、SwiGLU 激活、下投影线性层）中，第一级分组矩阵乘、SwiGLU 激活核函数与第二级分组矩阵乘全程保持在重排后的紧凑对齐空间内连续执行，整套前馈网络仅需经历一次头部重排派发与一次尾部合并还原。

第三步是结果加权合并核函数（unpermute / combine）。倘若让各专家线程从 `permuted_y` 主动往原始词元行 `combined[t]` 散射累加，同一词元的 $K$ 个专家分支就会争写同一内存位置而触发慢速全局原子加法。借助第一步记录的反向索引表 `inv_map`，合并核函数直接以原始词元 $t \in [0, T)$ 为并行维度，让负责第 $t$ 个词元的线程束按 `inv_map[t][0 .. K-1]` 读回 $K$ 行专家结果，在片上单精度寄存器内一次性算完门控概率加权和 $\sum_{s=0}^{K-1} g_{t, s} \, \text{permuted\_y}[\text{inv\_map}[t][s]]$ 并无冲突合并写回（尾部对齐填充零行不会被任何 `inv_map` 引用而自然丢弃）。示意实现如下所示。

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

此处选取 19 个词元经 Top-2 路由发往 4 个专家、真实词元分布为 `[15, 12, 0, 11]` 且行分块尺寸 `BM = 4` 的场景作为示例（见 `code/test.py` 的端到端验证）。之所以选择这组同时包含非整除热门专家、整除专家与零词元空专家的偏斜分布，是因为它能在一组极简参数内同时检验块对齐补齐与空专家跳过两条边界。在 `BM = 4` 下，静态最大容量填充需统一分配 $4 \times 16 = 64$ 行，额外产生 26 行无效计算；无丢弃核函数链将其对齐为 `[16, 12, 0, 12]` 共 `40` 行（仅 2 行填充，直接跳过空专家 2），结果与逐词元参考值完全一致。

此外，这套单卡三步核函数链直接构成了 8.1.5 与 8.2.4 跨节点专家并行（Expert Parallelism，简称 EP）系统的单机执行内核（跨卡集合通信原语见 8.1.2）。当专家分布于多台服务器的加速卡上时，本地重排先按目标设备号打包词元，经跨卡全对全（All-to-All）集合通信派发至目标卡；目标卡在本地完成块对齐重排与持久化分组矩阵乘后，再经反向全对全通信送回源卡执行门控加权合并，前沿系统更将分块通信与分组矩阵乘在核内深度重叠以隐藏跨网延迟。紧接着的 7.4.8 将从单算子核函数拓展至工业级算子库架构、工程精度验证以及昇腾 Ascend C 流水线开发范式，完成整节算子与核函数优化的收束。

## 本节核心问题参考解答

对应开篇学习目标中的三组核心问题，下面给出简明参考解答，供学完本小节后对照自检。

关于无结构稀疏的硬件瓶颈、存储格式权衡、非零元均衡划分与硬件二比四稀疏，无结构随机稀疏在图形处理器上会同时引发列下标间接寻址破坏合并访存、行长度参差不齐导致线程束控制流发散，以及零散标量无法装填固定形状张量核心三类效率瓶颈。在存储格式上，坐标格式 COO 为每个非零元存储行列两个整型索引，开销最大；压缩稀疏行格式 CSR 用长 $M + 1$ 的 `row_ptr` 省去重复行号，但在半精度数值配 32 位列索引时每非零元仍占约 6 字节，稀疏度需超过 $66.7\%$ 才能比稠密矩阵省显存；块压缩稀疏行格式 BSR 以 $b_r \times b_c$ 稠密微块为单位共享单个块列号，大幅摊薄索引开销并直接驱动张量核心。面对幂律长尾行分布的 CSR 稀疏矩阵乘，按非零元总数均分工作量并在 `row_ptr` 上用 $O(\log M)$ 二分查找定位起止行，可将超长重行自动拆给多个线程块协同处理以消除单核拖尾。现代图形处理器的 `2:4` 半结构化稀疏在归约维每连续 4 个权重中保留至多 2 个非零值配两个 2 比特相对列索引（半精度下计入索引净省 $43.75\%$ 权重显存），运行期由 2 比特索引直接门控四选二硬件多路选择器单周期挑出匹配激活，在零线程发散下使稀疏张量核心达到稠密模式两倍的等效峰值算力。

关于三维子流形稀疏卷积的规则映射表与无空算流水，针对空间占用率常低于 $5\%$ 的三维点云体素，朴素稠密卷积会带来立方级空白空间乘加浪费，且标准卷积会令非零边界逐层向外膨胀填满空间。子流形稀疏卷积强制输出活跃站点集合与输入 $N_{\text{act}}$ 个活跃站点完全相同，利用空间坐标哈希表在 $O(1)$ 均摊时间内查询每个卷积核偏移 $\delta_k$ 下输入与输出同时活跃的紧凑序号配对表 $R_k$（同空间分辨率的多层子流形卷积可全程共享同一张规则映射表）。执行时中心偏移 $(0, 0, 0)$ 直接对整张紧凑特征表做一次稠密矩阵乘，其余非空偏移依次按 $R_k$ 收集连续特征块、调用稠密张量核心算矩阵乘再按目标序号无冲突散射累加写回，彻底跳过全部空白体素与空偏移。

关于混合专家动态路由困境与无丢弃三步核函数链，Top-$K$ 门控路由后各专家分到的词元数 $n_e$ 在运行期动态变化且严重偏斜；若把计数拷回 CPU 主机逐一启动矩阵乘会遭遇昂贵的主机设备同步停顿，若按静态容量上限拼成三维批量矩阵乘则要么在小容量下丢弃超载专家词元损伤精度，要么在大容量下为冷门和空专家填充海量零行浪费算力。无丢弃混合专家三步核函数链在设备端自包含地解开这一困局，第一步派发核函数统计直方图后仅将每个非空专家尾块向上补齐至分块行数 $B_M$ 的整数倍（空专家占 0 行，总填充严格小于 $E B_M$ 行），求前缀和重排激活并记录反向索引表 `inv_map`；第二步分组矩阵乘启动固定数量的持久化线程块，在设备端对各活跃专家的行分块数前缀和表做二分查找，零主机同步地连续消费全部不等长专家分块；第三步合并核函数以原始词元为并行维度，按 `inv_map` 读回对应的 $K$ 份专家输出并在寄存器内乘上路由概率一次性加权归约写回，实现零丢弃、零主机同步与零全局原子冲突。

## 参考来源

- Duane Merrill 与 Michael Garland，Merge-Based Parallel Sparse Matrix-Vector Multiplication，《Proceedings of the International Conference for High Performance Computing, Networking, Storage and Analysis》（SC，2016 年），幂律长尾稀疏矩阵在图形处理器上的归并路径与非零元均衡划分方法
- Asit Mishra、Jorge Albericio Latorre、Jeff Pool 等，Accelerating Sparse Deep Neural Networks（arXiv 2104.08378，2021 年）及英伟达 Ampere 架构白皮书，硬件原生 `2:4` 半结构化稀疏权重打包、两位索引多路选择张量核心数据通路与微调方法
- Benjamin Graham、Martin Engelcke 与 Laurens van der Maaten，3D Semantic Segmentation with Submanifold Sparse Convolutional Networks，《Proceedings of the IEEE/CVF Conference on Computer Vision and Pattern Recognition》（CVPR，2018 年），抑制稀疏膨胀的子流形稀疏卷积定义与空间哈希规则映射表（rulebook）收集矩阵乘散射流水
- Haotian Tang、Zhijian Liu、Xiuyu Li、Yujun Lin 与韩松，TorchSparse++, Efficient Point Cloud Engine，《Proceedings of the IEEE/CVF Conference on Computer Vision and Pattern Recognition Workshops》（CVPRW，2023 年），面向三维点云稀疏卷积的隐式矩阵乘收集散射融合与自适应分组批处理核函数
- Trevor Gale、Deepak Narayanan、Cliff Young 与 Matei Zaharia，MegaBlocks, Efficient Sparse Training with Mixture-of-Experts，《Proceedings of Machine Learning and Systems》（MLSys，2023 年），无丢弃混合专家（dropless MoE）的块对齐前缀和重排、零主机同步分块矩阵乘与反向加权合并核函数架构
