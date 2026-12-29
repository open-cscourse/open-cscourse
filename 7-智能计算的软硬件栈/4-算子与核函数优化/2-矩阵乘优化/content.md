# 矩阵乘优化

设左矩阵 $A \in \mathbb{R}^{M \times K}$ 与右矩阵 $B \in \mathbb{R}^{K \times N}$ 相乘生成输出矩阵 $C \in \mathbb{R}^{M \times N}$，朴素三重循环通用矩阵乘法（general matrix-matrix multiplication，简称 GEMM，指稠密二维矩阵乘累加核心线性代数运算）共执行 $2 M N K$ 次浮点运算，却在缺乏跨输出点片上复用的情形下伴随 $\mathcal{O}(M N K)$ 次片外重复读数。每次内层乘加从片外高带宽显存（high bandwidth memory，简称 HBM，采用三维堆叠宽总线封装的大容量片外显存）重新拉取两个操作数时，16 位精度下的实际算术强度跌落至约 $0.5$ FLOP/Byte，不及现代张量核心（Tensor Core，专司固定尺寸小矩阵乘累加的高吞吐硬件计算单元）屋顶线算力拐点 $150$ 至 $350$ FLOP/Byte 的两百分之一（屋顶线模型见 5.2.3 与 7.4.1）。在现代深度学习与大语言模型中，无论是注意力与前馈网络的稠密线性投影、7.4.3 即将展开的经图像转列变换归约而成的卷积运算，还是 7.4.7 即将剖析的混合专家路由层，端到端训练与预填充推理阶段百分之七十以上的浮点耗时都集中于矩阵乘核函数（kernel，发射到加速器设备上并行执行的底层程序）。将矩阵乘的实际算术强度推过硬件算力拐点并维持计算单元持续满载，需要沿着多级二维外积分块、线程块共享内存与线程私有寄存器双层协同（衔接 5.3.1 与 5.3.2）、二级缓存二维分组重排、瘦长矩阵流式归约切分，一路演进至结合张量核心异步流水线（衔接 5.3.3）的集群多播、线程束角色分化以及严密的满空屏障同步验证。

## 算术强度瓶颈、多级外积分块与批量分组形态

考察标准矩阵乘法核心乘累加主循环 $C = A B$（通用线性代数接口常写为含标量系数 $\alpha, \beta$ 的 $D = \alpha A B + \beta C$）：

$$C_{i, j} = \sum_{k=0}^{K-1} A_{i, k} B_{k, j}, \quad 0 \le i < M,\; 0 \le j < N$$

输出矩阵共有 $M N$ 个元素，每个元素沿共享的归约维（reduction dimension）$K$ 执行 $K$ 次融合乘加（fused multiply-add，简称 FMA，在单条硬件指令内完成一次乘法与一次加法并仅做一次舍入，按行业通行口径单次融合乘加计为 $2$ 次浮点运算 FLOP），整次矩阵乘法的总浮点运算量精确等于 $2 M N K$。输入与输出三张矩阵占用的数据总量为 $(M K + K N + M N) b$ 字节，其中 $b$ 表示单个元素的字节宽度，例如半精度浮点数（half-precision floating-point，简称 FP16）或脑浮点数（brain floating-point，简称 BF16）下 $b = 2$，单精度浮点数（single-precision floating-point，简称 FP32）下 $b = 4$。假定芯片拥有容量无限大的片上静态随机存取存储器（static random-access memory，简称 SRAM，集成在计算芯片内部的高速低延迟缓存），只需把 $A$ 与 $B$ 从片外 HBM 各读入一次并在计算完成后把 $C$ 写出一次，在 $M = N = K$ 的方阵情形下，理想算术强度上限可达：

$$I_{\text{ideal}} = \frac{2 N^3}{(N^2 + N^2 + N^2) b} = \frac{2 N}{3 b} \;\; \text{FLOP/Byte}$$

当 $N = 4096$ 且采用半精度 $b = 2$ 时，理想算术强度高达约 $1365$ FLOP/Byte，显著高于当代任何一款图形处理器或专用 AI 加速器的屋顶线算力拐点。然而一旦落入按外层行下标 $i$、中层列下标 $j$、内层归约下标 $k$ 顺序遍历的朴素单点内积循环，计算第 $(i, j)$ 个输出元素时内层循环依次扫描 $A$ 的第 $i$ 行与 $B$ 的第 $j$ 列；当外层下标推进到 $i + 1$ 需要再次读取 $B$ 的第 $0$ 列时，中间已跨过整张 $B$ 矩阵全部 $K N b$ 字节的循环重用距离（见 7.4.1）。只要矩阵体积超出片上缓存容量，早先读入的 $B$ 列在被复用前便已被悉数驱逐。在完全丧失跨输出点片上复用的最坏情形下，每次融合乘加均触发 $2$ 个输入元素的片外读取，全局显存读取高达 $2 M N K$ 个元素，实际算术强度退化为：

$$I_{\text{naive}} = \frac{2 M N K}{(2 M N K + M N) b} \approx \frac{1}{b} \;\; \text{FLOP/Byte}$$

在 $b = 2$ 时，实际算术强度仅有约 $0.5$ FLOP/Byte，矩阵计算单元超过百分之九十九的周期处于停顿待数状态，吞吐受制于片外显存带宽。扭转这一访存劣势的核心手段是由 Kazushige Goto 与 Robert A. van de Geijn 奠定的多级二维外积分块（multi-level outer-product tiling）[^742-goto-2008]，其朴素单点内积与二维外积微块的访存重用对比如图所示。

![朴素单点内积重复读取片外显存与二维外积微块在片上高重用累加的访存结构对比。](fig/outer_product_reuse.svg){width=92%}

先考察最贴近算术流水线的寄存器分块（register tiling）。工程实现在最高速的寄存器堆中开辟一块形状为 $T_M \times T_N$ 的二维累加器微块；沿归约维 $K$ 每推进 $1$ 步（固定当前归约坐标 $p$），计算单元仅从上一级片上缓存读取左矩阵的一段列向量 $A_{i_0 : i_0 + T_M,\; p}$（含 $T_M$ 个元素）和右矩阵的一段行向量 $B_{p,\; j_0 : j_0 + T_N}$（含 $T_N$ 个元素），随即在寄存器内部两两相乘完成二维外积，一次性更新全部 $T_M T_N$ 个累加器并完成 $2 T_M T_N$ 次浮点运算。单个归约步从上一级存储读取的元素数从朴素内积的 $2 T_M T_N$ 缩减为 $T_M + T_N$，寄存器输入端口的数据重用比达到：

$$\text{Reuse}_{\text{reg}} = \frac{2 T_M T_N}{T_M + T_N}$$

当取正方形微块 $T_M = T_N = T$ 时，每个读入寄存器的元素在丢弃前参与 $T$ 次乘加，寄存器端口带宽需求下降 $T$ 倍；同时在固定累加寄存器总数 $T_M T_N$ 的条件下，由均值不等式 $T_M + T_N \ge 2 \sqrt{T_M T_N}$ 可知，长宽接近相等的近似正方形微块能使分母最小，获得最高的数据重用率。

[^742-goto-2008]: Kazushige Goto 与 Robert A. van de Geijn 在 2008 年论文《Anatomy of High-Performance Matrix Multiplication》中证明，将矩阵乘逐层切分为驻留片上缓存的面块与驻留寄存器的二维外积微内核，可将慢速主存访问开销摊薄在算术流水线之下，该模型构成了 OpenBLAS、BLIS 与 NVIDIA CUTLASS 算子库的共同理论基石。

沿着相同的代数结构向外再套一层片上高速缓存分块（cache / SRAM tiling），令片上缓存每次围绕输出矩阵中一块尺寸为 $B_M \times B_N$ 的输出子块展开计算，并将长度为 $K$ 的归约维按步长 $B_K$ 切分为 $\lceil K / B_K \rceil$ 个阶段（假定整除以简化记号）。在每个阶段内，芯片从片外 HBM 将一块 $B_M \times B_K$ 的左子块和一块 $B_K \times B_N$ 的右子块搬入片上缓存，供内部全部 $B_M B_N B_K$ 次乘加反复读取，待全部 $K / B_K$ 个阶段累加完毕后再将 $B_M \times B_N$ 的结果子块写回片外。遍历完整张输出矩阵全部 $(M / B_M) \times (N / B_N)$ 个输出子块后，片外 HBM 读取的元素总数与分块后的实际算术强度分别为：

$$V_{\text{read, HBM}} = \frac{M}{B_M} \cdot \frac{N}{B_N} \cdot \frac{K}{B_K} \cdot (B_M B_K + B_K B_N) = M N K \left(\frac{1}{B_N} + \frac{1}{B_M}\right)$$

$$I_{\text{tiled}} = \frac{2 M N K}{\left[M N K \left(\frac{1}{B_N} + \frac{1}{B_M}\right) + M N\right] b} = \frac{2}{\left(\frac{1}{B_N} + \frac{1}{B_M} + \frac{1}{K}\right) b}$$

这组解析式揭示了两条贯穿矩阵乘调优的定量规律。第一，当归约维 $K$ 足够大（$1 / K \ll 1 / B_M$）且取正方形输出分块 $B_M = B_N = B$ 时，片外读取元素总数由朴素的 $2 M N K$ 缩减为 $2 M N K / B$，实际算术强度跃升至约 $B / b$ FLOP/Byte；在半精度 $b = 2$ 下，将片上分块边长扩大到 $B = 128$ 或 $B = 256$ 即可提供 $64$ 至 $128$ FLOP/Byte 的片上复用强度，再叠加芯片级缓存跨块复用便能跨过张量核心的屋顶线拐点。第二，归约步长 $B_K$ 在分子与分母中恰好约消，增大 $B_K$ 并不改变片外总读取字节数；工程上选取适度较大的 $B_K$（如 $32$ 或 $64$），其真实收益在于凑齐宽总线突发传输与张量核心指令的归约维宽度，并摊薄每轮内层循环的同步屏障与指针步进开销，同时受制于单阶段片上缓存占用量 $(B_M B_K + B_K B_N) b$ 不超出硬件物理容量。

在真实的大语言模型与多模态网络中，上述矩阵乘法根据批次结构与尺寸规整度分化为三种工程形态。第一种形态是展平二维稠密矩阵乘，例如 Transformer 前馈层与查询键值线性投影层的输入激活逻辑形状为三维元组 $(\text{batch\_size}, \text{seq\_len}, \text{hidden\_dim})$，全批次所有词元共享同一张二维权重矩阵 $W$；只要前两维在显存中按行优先连续存放，框架通过零拷贝形状视图（见 7.4.1）把前两维合并为总词元行数 $M = \text{batch\_size} \times \text{seq\_len}$，即可直接转化为单次大尺寸二维矩阵乘 $C_{M \times N} = A_{M \times K} W_{K \times N}$。第二种形态是批量矩阵乘法（batched matrix multiplication，简称 BMM，对应算子库中的 `GEMMStridedBatched` 接口），典型代表是多头自注意力机制（详见 7.4.6）中的 $Q K^\top$ 与 $P V$ 计算，共 $G$ 组独立子矩阵乘拥有完全相同的三维尺寸 $(M, N, K)$ 且相邻子矩阵起始地址间隔固定步长，核函数只需采用三维网格 $(\lceil M / B_M \rceil,\; \lceil N / B_N \rceil,\; G)$ 启动，由第三维块坐标 `blockIdx.z` 乘以固定步长定位各自子矩阵即可在单次发射中铺满全卡。

第三种形态是分组矩阵乘法（grouped matrix multiplication，简称 Grouped GEMM，专指同一批次内各组子矩阵乘形状动态不等的异构批量矩阵乘），广泛应用于混合专家模型（Mixture-of-Experts，简称 MoE，详见 7.4.7）以及同时挂载数十个不同秩低秩自适应（low-rank adaptation，简称 LoRA，通过注入低秩旁路矩阵实现高效微调与多租户推理的结构）的在线服务。在混合专家层中，门控路由器将词元动态分发给 $G$ 个专家，热门专家可能分到上千个词元而冷门专家仅分到十几个词元，致使各组矩阵乘 $C^{(g)} = A^{(g)} B^{(g)}$ 的行数 $M_g$ 悬殊且随批次动态变化。若由 CPU 主机循环发射 $G$ 次独立核函数，既会产生连续数十次设备启动调度气泡，又会让冷门专家仅生成的 $1$ 至 $2$ 个线程块在执行期间令全卡其余上百个核心闲置；若把所有专家零填充至 $\max_g M_g$ 凑成等长批量矩阵乘，则会耗费成倍的无效显存与无效乘加。分组矩阵乘通过统一虚拟分块网格消除了这两重损耗，其映射结构如图所示。

![不等长分组矩阵乘将词元行数悬殊的多个专家子问题展平映射至单次启动的一维统一虚拟分块网格。](fig/grouped_gemm_grid.svg){width=92%}

在单次发射分组矩阵乘核函数前，系统将各组子问题的矩阵指针数组与形状数组写入显存，把第 $g$ 个子问题所需的输出分块数 $\lceil M_g / B_M \rceil \times \lceil N_g / B_N \rceil$ 沿组编号累加为一张连续的一维虚拟分块索引表。每个硬件工作块领取一个全局虚拟块号，反查出对应的组号 $g$ 与组内分块坐标 `(pm, pn)` 后按该组真实边界完成乘加。下面的 `grouped_gemm_unified_grid` 函数给出了统一虚拟分块网格映射的参考实现。

```python
def grouped_gemm_unified_grid(problems, BM, BN):
    """将多组尺寸不等的矩阵乘展平为单次启动的统一虚拟分块网格并完成计算。"""
    tile_table, outputs = [], []
    for g_idx, (a_g, b_g, m_g, n_g, k_g) in enumerate(problems):
        outputs.append([0.0] * (m_g * n_g))
        for pm in range(math.ceil(m_g / BM)):
            for pn in range(math.ceil(n_g / BN)):
                tile_table.append((g_idx, pm, pn))
    for g_idx, pm, pn in tile_table:
        a_g, b_g, m_g, n_g, k_g = problems[g_idx]
        for r in range(pm * BM, min((pm + 1) * BM, m_g)):
            for c in range(pn * BN, min((pn + 1) * BN, n_g)):
                outputs[g_idx][r * n_g + c] = sum(a_g[r * k_g + k] * b_g[k * n_g + c] for k in range(k_g))
    return outputs, len(tile_table)
```

真实设备核函数无需显式展开整张分块表，只需读取长度为 $G + 1$ 的分块数前缀和数组，通过十余条标量二分查找指令即可将线性块号解算为 `(g_idx, pm, pn)`，使大专家与小专家的分块无缝拼接在同一批计算波次内满载执行。

## 共享内存与寄存器双层分块及多级访存协同

将多级外积分块映射到图形处理器物理存储层次时，必须严格匹配各级片上存储的容量与端口带宽约束（底层微架构详见 5.3.1 与 5.3.2）。现代图形处理器在片外 HBM 与算术单元之间设有三级片上存储，由外向内依次为供全卡所有流式多处理器（streaming multiprocessor，简称 SM，具备独立取指调度器、寄存器堆与片上共享存储的硬件计算核心）共享的数兆至数十兆字节二级缓存（level-2 cache，简称 L2 缓存）、每个 SM 内部供同一线程块（thread block，底层架构文档亦称协作线程阵列 cooperative thread array，简称 CTA，驻留在同一 SM 上共享片上内存并可同步协作的一组硬件线程）共用的共享内存（shared memory，典型容量为每 SM $164$ KiB 至 $228$ KiB），以及访问带宽最高且按线程严格私有隔离的寄存器堆（register file，典型容量为每 SM $65536$ 个 $32$ 位寄存器即 $256$ KiB，硬件架构限制单条线程最多寻址 $255$ 个 $32$ 位寄存器）。

这两级可编程片上存储的物理边界决定了单靠其中任何一级都无法独立支撑高吞吐矩阵乘。假定跳过共享内存、仅凭单条线程的私有寄存器直接分块读取全局显存，受限于单线程 $255$ 个寄存器的上限，扣除循环指针与预取暂存后至多只能容纳 $8 \times 8 = 64$ 个或 $12 \times 8 = 96$ 个单精度累加器（即 $T \approx 8$），片外显存读取仅能缩减 $8$ 倍，半精度算术强度停留在约 $4$ FLOP/Byte，远低于张量核心的算力拐点。反之，假定只做 $128 \times 128$ 的线程块共享内存分块而不做寄存器外积分块，每次乘加均从共享内存现取两个操作数，虽然片外 HBM 读取确实缩减了 $128$ 倍，但共享内存的总端口带宽仅为寄存器堆的数分之一，正如 5.3.3 周期级模型机实测所揭示的那样，密集的共享内存取数会占满片上存储端口九成以上周期，把瓶颈从片外总线转移到片上共享内存端口。

高性能核函数因此普遍采用线程块共享内存分块嵌套线程二维外积寄存器分块的双层结构（工业级模板如 CUTLASS 还会在中间显式划分由 $32$ 条相邻线程组成的线程束 warp 级分块，形成线程块、线程束与张量指令三层嵌套），其完整数据流如图所示。

![线程块级共享内存分块与线程级二维外积寄存器分块嵌套协同的存储层次数据流。](fig/hierarchical_tiling.svg){width=92%}

在双层嵌套结构下，一个包含 $128$ 或 $256$ 条线程的线程块共同负责输出矩阵中一块 $B_M \times B_N$（典型取值为 $128 \times 128$ 或 $128 \times 256$）的子块。块内全体线程先协作将 $B_M \times B_K$ 的左子块与 $B_K \times B_N$ 的右子块搬入容量宽裕的共享内存，依托跨线程数据共享先把片外 HBM 流量压低 $B$ 倍；随后每条线程（或张量核心模式下每个线程束）在私有寄存器堆中常驻 $T_M \times T_N$ 的累加微块，沿共享内存中的 $B_K$ 步逐拍读取长度为 $T_M$ 与 $T_N$ 的边缘片段做二维外积，将共享内存端口流量再压低 $T$ 倍。下面的 `hierarchical_tiled_gemm` 函数对双层嵌套分块过程及任意非整除边界下的全局显存读取次数 `hbm_reads`、共享内存读取次数 `sram_reads` 做了精确建模统计。

```python
def hierarchical_tiled_gemm(a_buf, b_buf, M, N, K, BM, BN, BK, TM, TN):
    """模拟线程块共享内存分块嵌套线程二维外积寄存器分块，精确统计两级读取次数。"""
    c_buf = [0.0] * (M * N)
    hbm_reads = 0
    sram_reads = 0
    for bm0 in range(0, M, BM):
        bm_eff = min(BM, M - bm0)
        for bn0 in range(0, N, BN):
            bn_eff = min(BN, N - bn0)
            block_acc = [[0.0] * bn_eff for _ in range(bm_eff)]
            for bk0 in range(0, K, BK):
                bk_eff = min(BK, K - bk0)
                # 第一层由线程块协作从全局显存合并读取有效子块装入片上共享内存
                s_a = [[a_buf[(bm0 + r) * K + (bk0 + p)] for p in range(bk_eff)] for r in range(bm_eff)]
                s_b = [[b_buf[(bk0 + p) * N + (bn0 + c)] for c in range(bn_eff)] for p in range(bk_eff)]
                hbm_reads += bm_eff * bk_eff + bk_eff * bn_eff
                # 第二层在每个寄存器微块上沿当前归约步长执行二维外积更新
                for tm0 in range(0, bm_eff, TM):
                    tm_eff = min(TM, bm_eff - tm0)
                    for tn0 in range(0, bn_eff, TN):
                        tn_eff = min(TN, bn_eff - tn0)
                        for p in range(bk_eff):
                            reg_a = [s_a[tm0 + ir][p] for ir in range(tm_eff)]
                            reg_b = [s_b[p][tn0 + ic] for ic in range(tn_eff)]
                            sram_reads += tm_eff + tn_eff
                            for ir in range(tm_eff):
                                for ic in range(tn_eff):
                                    block_acc[tm0 + ir][tn0 + ic] += reg_a[ir] * reg_b[ic]
            for r in range(bm_eff):
                for c in range(bn_eff):
                    c_buf[(bm0 + r) * N + (bn0 + c)] = block_acc[r][c]
    return c_buf, {"hbm_reads": hbm_reads, "sram_reads": sram_reads}
```

选取 $M = N = K = 64$、共享内存分块 $B_M = B_N = 32, B_K = 16$ 与二维外积寄存器分块 $T_M = T_N = 4$ 作为定量算例，这组小规模二的幂次方阵参数既能完整走完两级嵌套循环，又便于直接核对各级访存缩减倍数。在该配置下，朴素实现的全局显存读取总数为 $2 \times 64^3 = 524288$ 个元素；启用双层分块后输出数值逐位一致，全局显存读取精确降至 $16384$ 个元素（缩减为三十二分之一，对应 $B = 32$），共享内存读取降至 $131072$ 个元素（较无寄存器外积时的 $524288$ 次缩减为四分之一，对应 $T = 4$）。

搭建起双层分块骨架后，要将真实硬件核函数的实测吞吐从理论峰值的三四成推升至八成以上，还须顺着数据从片外流入寄存器再刷回显存的完整生命周期扫清四道微架构访存障碍。第一道环节是块内全体线程协作的向量化合并全局加载（cooperative vectorized coalesced load）。若同一线程束的 $32$ 条相邻线程访问不连续地址，内存控制器将被迫拆分为数十次独立扇区传输；即便地址连续，若每线程只发 $16$ 位标量加载指令 `ld.global.b16`，单线程束一拍仅搬回 $64$ 字节，既填不满 $128$ 字节高速缓存行，又多消耗四倍取指发射槽。高性能核函数因此将搬运坐标与计算坐标解耦。以 $256$ 条线程协作搬运 $B_M \times B_K = 128 \times 32$ 行优先 FP16 左子块（共 $4096$ 个元素即 $8192$ 字节）为例，由于单行 $64$ 字节与总体积 $8$ KiB 恰为 $128$ 位宽向量指令（如 `float4` 或 `uint4`，单次搬运 $16$ 字节即 $8$ 个连续 FP16 元素）及 $128$ 字节缓存行的整数倍，每行 $32$ 个元素恰由 $4$ 条相邻线程用 $1$ 条 $128$ 位加载指令并排读完，单个 $32$ 线程束一拍即可合并读取连续 $8$ 行共 $512$ 字节（对齐 $4$ 条缓存行），全块 $256$ 条线程仅用两轮向量化指令便将 $8192$ 字节无浪费地装入片上。

第二道环节是消除片上共享内存的存储体冲突（shared memory bank conflict）。共享内存由 $32$ 个宽度为 $4$ 字节的独立存储体组成，同一拍内若同一线程束的不同线程访问落入同一存储体的不同地址，硬件只能串行拆分处理。按行优先写入步长为 $64$ 个 FP16 元素（$128$ 字节）的子块时，行内相邻向量均匀散落在 $32$ 个存储体上而无冲突；但随后按列取数或调用 5.3.3 介绍的矩阵片段装载指令 `ldmatrix` 跨 $8$ 至 $16$ 行并发提取 $16$ 字节片段时，不同行同一列的物理地址在模 $32$ 存储体编号下高度重合，引发 $8$ 路至 $16$ 路串行冲突。传统的行尾附加填充列（padding）为维持 $128$ 位向量对齐每行至少多耗费 $16$ 字节，在多级流水下挤占数千字节片上容量并破坏硬件异步搬运引擎所需的二次幂行步长。现代核函数普遍改用 7.4.1 建立的零空间开销按位异或交错重排（XOR swizzle），以 $16$ 字节（跨越 $4$ 个存储体）为一个不可拆分的向量单元，当每行含 $8$ 个向量单元（共 $128$ 字节覆盖全部 $32$ 个存储体）时，将第 `row` 行第 `logical_vec_col` 个逻辑向量单元映射至物理向量列：

$$\text{phys\_vec\_col} = \text{logical\_vec\_col} \oplus (\text{row} \bmod 8)$$

固定 `row` 时异或映射在 $\{0, 1, \dots, 7\}$ 上构成双射，按行向量化写入保持一拍零冲突；跨 $8$ 行读取同一 `logical_vec_col` 时，$8$ 个连续行的 `row mod 8` 取遍 $0$ 至 $7$，异或后的物理向量列同样取遍 $0$ 至 $7$，将 $128$ 字节均匀铺满 $32$ 个存储体，在不浪费一字节容量的前提下实现读写双向零冲突。

第三道环节是跨线程块的二级缓存分组派发重排（L2 cache tile swizzling）。大型矩阵乘通常启动成百上千个线程块，由硬件调度器按网格序号分波次派发至数十至上百个 SM 并发执行。若直接按行优先顺序将一维块号映射为输出分块坐标 $(0, 0), (0, 1), \dots$，便会诱发严重的二级缓存重复驱逐，其对比机理如图所示。

![朴素行优先派发与按固定行数二维分组派发在单波次并发下二级缓存拉取输入带数的定量对比。](fig/l2_tile_swizzle.svg){width=92%}

选取 $16 \times 16$ 输出分块网格、单波次并发驻留 $16$ 个线程块的情形作为最小完全平方算例。按朴素行优先顺序派发时，首批同时上卡的 $16$ 个线程块全部挤在第 $0$ 行 $(0, 0)$ 至 $(0, 15)$，它们虽共享左矩阵 $A$ 的第 $0$ 条水平行带，却各自读取右矩阵 $B$ 中互异的 $16$ 条垂直列带，整批波次共需从片外向 L2 缓存拉取 $1 + 16 = 17$ 条输入分块带；一旦超出 L2 缓存容量，等到下一波次 $(1, 0)$ 至 $(1, 15)$ 上卡重读这 $16$ 条 $B$ 列带时数据早已被逐出。若保持块内算术代码不变，仅在核函数入口将一维块号 `pid` 重排为每次先沿列扫过 `group_m = 4` 行再向右推进的二维分组序列，首批 $16$ 个并发块便聚拢为 $4 \times 4$ 的正方形区域，合计只需拉取 $A$ 的 $4$ 条行带与 $B$ 的 $4$ 条列带共 $8$ 条输入带，使 L2 缓存跨块输入复用率提升一倍以上。下面的 `l2_grouped_tile_schedule` 函数给出了兼顾末尾非整除行边界的分组坐标重排实现。

```python
def l2_grouped_tile_schedule(grid_m, grid_n, group_m):
    """将一维线程块编号重排为按 group_m 行分组的二维输出分块坐标序列。"""
    coords = []
    num_pid_in_group = group_m * grid_n
    for pid in range(grid_m * grid_n):
        group_id = pid // num_pid_in_group
        first_pid_m = group_id * group_m
        group_size_m = min(grid_m - first_pid_m, group_m)
        in_group = pid % num_pid_in_group
        pid_m = first_pid_m + (in_group % group_size_m)
        pid_n = in_group // group_size_m
        coords.append((pid_m, pid_n))
    return coords
```

第四道环节是主循环结束后的尾声融合（epilogue fusion）与写回缓存提示。归约维累加完毕后，$B_M \times B_N$ 的单精度累加结果已驻留在各线程寄存器中；若下游紧接偏置相加、残差连接、逐元素激活或量化缩放，核函数直接在寄存器刷回前原地完成这些轻量运算（详见 7.3.3 与 7.4.4），即可省去整张输出矩阵的一次片外往返读写。由于张量核心寄存器片段在线程束各通道间呈交错排布（见 5.3.3），直接散乱写出将破坏合并访存，工程实现通常复用此时已空闲的共享内存作为尾声中转区，重排为连续行后以 $128$ 位向量化存储指令或异步块写回引擎刷入显存，并附带流式优先淘汰（evict-first / streaming）缓存提示符，避免只写一次的输出块驱逐 L2 缓存中正被高频复用的输入分块。

## 瘦长矩阵归约维切分与集群级异步角色分化流水

单纯沿输出外维 $(M, N)$ 划分线程块隐含着输出分块总数 $G_{\text{out}} = \lceil M / B_M \rceil \times \lceil N / B_N \rceil$ 远大于芯片 SM 总数 $N_{\text{SM}}$（现代高端 GPU 典型配备 $108$ 至 $132$ 个 SM）的前提。在大语言模型的真实负载中，频繁出现外维较小而归约维 $K$ 极大、或者总输出分块数略超 $N_{\text{SM}}$ 整数倍的非均衡形状。小批量自回归解码或低秩旁路投影常出现 $M = 64, N = 256, K = 8192$ 这类瘦长尺寸，按 $128 \times 128$ 分块仅能生成 $2$ 个线程块，在 $108$ 个 SM 的加速卡上有 $106$ 个核心全程闲置，算力利用率不足百分之二；反向传播计算权重梯度 $\Delta W = X^\top \Delta Y$ 时，两个外维对应层内特征维（如 $M = 1024, N = 2048$）而归约维 $K$ 对应微批次总词元数（如 $K = 32768$），若切出 $140$ 个输出块派发至 $132$ 个 SM 上，首波 $132$ 个块算完后，第二波仅剩 $8$ 个尾块在卡上执行漫长的 $K$ 维循环，其余 $124$ 个 SM 空闲等待，造成近半算力损耗的波次量化损失（wave quantization）。

释放归约维 $K$ 的并行度是消除上述核心闲置的根本途径，纯输出维划分、固定归约维切分（Split-K）与流式工作单元均摊（Stream-K）三种调度模式的对比如图所示。

![瘦长矩阵在纯输出维划分下的核心闲置与归约维固定切分及流式工作单元均摊的调度对比。](fig/splitk_streamk.svg){width=92%}

第一种方案 Split-K 引入整数切分因子 $P_K$（代码中记为 `split_k`），将长度为 $K$ 的归约区间均匀切为 $P_K$ 段，把启动网格扩充为三维 $(G_M, G_N, P_K)$。坐标为 `(pm, pn, pid_k)` 的线程块仅累加第 `pid_k` 段子区间的乘积部分和，使原先只有 $2$ 个输出块的瘦长矩阵在取 $P_K = 64$ 时立即扩展为 $128$ 个并发线程块占满全卡。下面的 `split_k_gemm` 函数展示了分段并行累加与跨段合并的计算结构。

```python
def split_k_gemm(a_buf, b_buf, M, N, K, BM, BN, split_k):
    """沿归约维 K 均匀切分为 split_k 段并行计算部分和，再经归约合并为最终输出矩阵。"""
    grid_m = math.ceil(M / BM)
    grid_n = math.ceil(N / BN)
    k_slice = math.ceil(K / split_k)
    partials = [[0.0] * (M * N) for _ in range(split_k)]
    for pid_k in range(split_k):
        k_start = pid_k * k_slice
        k_end = min(K, k_start + k_slice)
        for pm in range(grid_m):
            for pn in range(grid_n):
                for r in range(pm * BM, min((pm + 1) * BM, M)):
                    for c in range(pn * BN, min((pn + 1) * BN, N)):
                        partials[pid_k][r * N + c] = sum(
                            a_buf[r * K + k] * b_buf[k * N + c] for k in range(k_start, k_end)
                        )
    c_out = [sum(partials[s][idx] for s in range(split_k)) for idx in range(M * N)]
    return c_out, split_k * grid_m * grid_n
```

由于不同 `pid_k` 分段块指向同一片输出坐标，Split-K 必须付出额外的跨块归约成本。工程上或采用两阶段显存工作区归约，由各分段块写出单精度部分和再启动轻量归约核函数按固定顺序累加，保证加法结合顺序确定可复现；或采用单核函数内的全局原子加法 `atomicAdd` 与自旋信号量顺序接力，省去二次核函数启动，其中无序原子加法因硬件到达时序微秒级抖动会引入细微浮点舍入非确定性，在要求逐位确定性的分布式训练（见 8.1.8）中须选用固定顺序的工作区归约或有序信号量接力。

面对 $132$ 个 SM 运行 $140$ 个输出块这类非整除尾波问题，固定整数倍的 Split-K 仍会残留低效尾波（如 $P_K = 2$ 时 $280 = 2 \times 132 + 16$ 仍余 $16$ 个尾块）。为此，Muhammad Osama 等人在 2023 年提出了以基本乘加步为调度粒度的流式分解算法 Stream-K[^742-osama-2023]。设全图共有 $G_{\text{out}} = G_M G_N$ 个输出分块，每块含 $K_{\text{tiles}} = \lceil K / B_K \rceil$ 个归约步，整次矩阵乘共包含 $U = G_{\text{out}} \cdot K_{\text{tiles}}$ 个耗时均等的基本乘加步。Stream-K 固定启动 $N_{\text{SM}}$ 个常驻持久化线程块，将一维展平后的 $U$ 个基本步均匀切分给各核心，使每个 SM 严格分到 $\lfloor U / N_{\text{SM}} \rfloor$ 或 $\lceil U / N_{\text{SM}} \rceil$ 个连续工作步，核心间负载最多相差 $1$ 步，消除了波次尾块空泡；同时由于各核心领取连续区间，仅有横跨在相邻核心分界点上的输出分块才被拆开，全图需要跨核归约的边界输出块总数严格不超过 $N_{\text{SM}} - 1$ 个。下面的 `stream_k_partition` 函数刻画了这一均摊分配与边界归约块数统计。

[^742-osama-2023]: Muhammad Osama、Duane Merrill、Cris Cecka、Michael Garland 与 John D. Owens 在 PPoPP 2023 论文《Stream-K, Work-Centric Parallel Decomposition for Dense Matrix-Matrix Multiplication on the GPU》中系统提出该算法并合入 NVIDIA CUTLASS 算子库，成为现代算子库与编译器消除波次量化抖动的通用调度方案。

```python
def stream_k_partition(grid_m, grid_n, k_tiles, num_sms):
    """将全局所有乘加迭代步均匀摊派给常驻处理器，并统计跨处理器共享的边界输出块数。"""
    total_iters = grid_m * grid_n * k_tiles
    base = total_iters // num_sms
    rem = total_iters % num_sms
    assignments = []
    cursor = 0
    tile_owners = {}
    for sm in range(num_sms):
        span = base + (1 if sm < rem else 0)
        start, end = cursor, cursor + span
        assignments.append((start, end))
        for it in range(start, end):
            out_tile = it // k_tiles
            tile_owners.setdefault(out_tile, set()).add(sm)
        cursor = end
    shared_tiles = sum(1 for owners in tile_owners.values() if len(owners) > 1)
    return assignments, shared_tiles
```

解决了全卡核心的负载均衡后，现代图形处理器（如 NVIDIA Hopper 与 Blackwell 架构）进一步将单核与跨核效率推向异步硬件引擎协同。5.3.3 已介绍过新一代张量核心原语，包括绕过寄存器直达共享内存的张量内存加速器（Tensor Memory Accelerator，简称 TMA，依据多维张量描述符在全局显存与共享内存之间后台异步搬运数据块的专用硬件单元）、由四个连续线程束组成线程束组异步发起矩阵乘的 `wgmma.mma_async`（以及 Blackwell 上将累加器移入专属张量内存的单线程发起指令 `tcgen05.mma`），还有协同驻留在同一图形处理簇（GPU Processing Cluster，简称 GPC，芯片内经局部高速互连聚合若干 SM 的硬件分区）内的线程块簇（thread block cluster，保证同时调度在同一 GPC 内并支持跨核片上直连的一组相邻线程块）。工业级矩阵乘模板（如 CUTLASS 3.x 与 4.x）将这三项硬件原语组织为簇内多播、线程束角色分化与双消费者乒乓交替三层流水架构，如图所示。

![结合张量内存加速器多维异步搬运、线程块簇分布式共享内存多播与角色分化乒乓交替的流水架构。](fig/async_cluster_gemm.svg){width=94%}

第一层协同机制是 TMA 硬件异步搬运与分布式共享内存（distributed shared memory，简称 DSM，允许同一线程块簇内的不同 SM 跨核直接写入或硬件广播片上共享内存的互连机制）多播。CPU 主机在核函数启动前预先构造描述全局张量形状、步长、分块尺寸与异或换址模式的张量映射描述符，设备端只需单条线程传入二维块坐标发起一次请求，TMA 硬件便在后台独立完成多维地址换算、越界自动补零与硬件级异或物理写数，不占用 SM 算术与取指流水线。在 $2 \times 2$ 线程块簇协同计算相邻 $2 \times 2$ 输出分块时，同行两个 SM 共享同一块 $A$ 分块，同列两个 SM 共享同一块 $B$ 分块；TMA 跨 DSM 的硬件多播令 L2 缓存只需读出一次共享输入块，便在同拍内广播写入同行或同列两个 SM 的共享内存环形槽位，将簇内对 L2 缓存的读取带宽需求直接缩减一半（一般地，在 $M_{\text{cluster}} \times N_{\text{cluster}}$ 簇下，$A$ 与 $B$ 的 L2 读取流量分别降至 $1 / N_{\text{cluster}}$ 与 $1 / M_{\text{cluster}}$）。

第二层协同机制是 SM 内部的线程束角色分化（warp specialization）。传统同构写法让块内所有线程束既发搬运指令又做张量核心乘加，面临两重硬件制约：其一是统一寄存器配额制约，大尺寸张量核心累加要求每线程占用两百个以上寄存器，若所有线程束均按峰值配额申请寄存器，每 SM $65536$ 个寄存器的物理上限将显著压缩驻留线程束数；其二是指令流耦合制约，地址步进、屏障等待与矩阵乘指令交织在同一指令流中易在循环边界诱发发射停顿。线程束角色分化将全块例如 $3$ 个线程束组（每组 $4$ 个线程束共 $128$ 条线程，全块 $384$ 条线程）在核函数入口分流至独立持久分支：第 $0$ 组专职担任生产者线程束组，调用并行线程执行指令集（Parallel Thread Execution，简称 PTX，连接设备高级源码与底层机器码的虚拟汇编层）中的动态寄存器重分配指令 `setmaxnreg.dec` 将自身配额缩减至每线程 $24$ 至 $40$ 个寄存器，专门监听环形空槽位并向 TMA 下发搬运命令；省出的上万个物理寄存器通过 `setmaxnreg.inc` 转配给第 $1$ 组与第 $2$ 组消费者计算线程束组（扩充至每线程 $232$ 个以上寄存器，或在 Blackwell 上配合每块专属的 $128 \times 512$ 字张量内存驻留累加器）。

第三层协同机制是双消费者乒乓持久化调度（Ping-Pong persistent schedule）。单组消费者在完成主循环转入数百周期尾声写回时会导致张量核心闲置；配备双消费者组并采用常驻持久化网格后，当消费者组 $0$ 退出第 $t$ 个输出块主循环转入尾声融合与 TMA 写回时，就绪的消费者组 $1$ 即刻接管张量核心执行第 $t + 1$ 个输出块的主循环，使 TMA 搬运、张量核乘加与尾声写回三条物理流水线端到端重叠，实测算力利用率稳定达到硬件峰值的八至九成以上。

## 环形缓冲区满空屏障、命名屏障与异步代理栅栏

当生产者线程束、TMA 搬运引擎、双消费者线程束与异步张量核心各自在独立通路并发推进，传统全块栅栏 `__syncthreads()` 已无法统一对齐时序，核函数必须依靠四类硬件同步原语建立无竞态握手契约。

第一类原语是架设在 $S$ 槽位共享内存环形缓冲区（典型深度 $S$ 取 $3$ 至 $7$，第 `step` 步映射至槽位 `slot = step % S`）上的满屏障 `full[s]` 与空屏障 `empty[s]`。成对配置源于双向竞态防护：TMA 将第 `step` 步分块字节全部写妥前，消费者不能提前取数（防未写先读，由 `full[s]` 把关）；生产者回绕一圈准备装填第 `step + S` 步新数据前，异步张量核心可能仍在读取槽位 $s$ 中第 `step` 步旧数据，生产者不能提前覆写（防未读先覆写，由 `empty[s]` 把关）。在硬件异步屏障 `mbarrier` 中，生产者调用 `arrive_and_expect_tx` 向 `full[s]` 登记预期写入字节数（如 $32768$ 字节）后即可继续预取，TMA 硬件每写完数据包自动扣减剩余字节计数，归零时唤醒消费者；消费者则须确认关联的 `wgmma.mma_async` 或 `tcgen05.mma` 指令组已读毕片上操作数（簇多播下还须簇内所有共享消费者块全部报到），方可触发 `empty[s]` 到达以放行覆写。

第二类机制是免除显式清零竞态的奇偶相位位（parity phase bit）翻转协议。若用软件写内存重置屏障，快速生产者极易在慢速消费者核验状态前将屏障清零而诱发永久阻塞。硬件屏障为此维护 $1$ 位单调翻转的奇偶相位标志（初值 $0$），每当本轮到达数与字节数归零时原子重装填配额并将相位异或翻转（$0$ 翻为 $1$，下一圈再翻回 $0$）。双方在寄存器中维护期望阻塞相位 `phase = (step // S) % 2`，每当槽位从 $S - 1$ 回绕至 $0$ 时执行 `phase ^= 1`；硬件相位与期望阻塞相位相等时继续等待，翻转为相异值即刻放行。初始化时预先将 `empty[0..S-1]` 置为已完成首轮翻转的空闲相位，即可令前 $S$ 步预取无阻塞填满队列，随后自动切入满空交替握手，其状态流转与双槽位回绕时序如图所示。

![环形缓冲区单槽位的满空双屏障奇偶相位翻转状态机与双槽位连续四步回绕握手时序。](fig/ring_barrier_phase.svg){width=94%}

第三类原语是面向角色分化子线程束集合的命名屏障（named barrier）。角色分化后，块内 $128$ 条生产者线程与两组各 $128$ 条消费者线程驻留在不同持久分支；若消费者尾声区误调等待全块 $384$ 条线程的 `__syncthreads()`，从不进入尾声分支的生产者将令全块永久死锁。现代 SM 提供多达 $16$ 个硬件命名屏障槽位（PTX 指令 `bar.sync`），支持同时指定屏障编号与参与线程数，使单个消费者组的 $128$ 条线程能独立对齐共享内存尾声区，并编排双消费者进出张量核心的乒乓接力次序。

第四类原语是保障跨引擎内存一致性的异步代理栅栏（asynchronous proxy fence）。图形处理器中普通线程加载存储走通用内存代理通路（generic memory proxy），而 TMA 读写与张量核心共享内存描述符直读走独立的异步内存代理通路（async memory proxy），两者拥有独立写缓冲，命名屏障不会跨代理刷新缓冲。消费者用普通存储指令把融合激活结果写入共享内存并经命名屏障对齐后，发起 TMA 块写回前必须插入 `fence.proxy.async.shared::cta` 强制刷出通用代理写缓冲；持久化分组矩阵乘在设备端动态改写全局显存中的 TMA 张量映射描述符后，同样必须插入 `fence.proxy.async.global` 以防异步引擎读到陈旧元数据。

## 同步协议状态机校验、挂死排错与混合精度数值核验

满空双屏障、奇偶相位位、命名屏障与异步代理栅栏交织并行时，许多写后读竞态在常规压测中因消费者算得比 TMA 搬运快而潜伏，直至线上遭遇微秒级 L2 缓存抖动才引发静默数值损坏。工业级异步矩阵乘开发为此建立了协议状态机验证、硬件挂死二分隔离与大归约维混合精度核验三层防线。

第一层防线是利用有限状态机（finite-state machine，简称 FSM，用有限离散状态与合法事件转移规则刻画并发协议行为的形式化模型）不变量对环形同步骨架做可执行轨迹验证。$S$ 槽位环形队列中每个槽位 $s$ 仅处于空闲态 `EMPTY` 或满载态 `FULL`，携带一对硬件奇偶相位与读写就绪标志。合法事件流每步转移均须保持三条不变量：互斥读写要求生产者写完成时槽位处于已完成等空的 `EMPTY` 态，消费者读完成时处于已完成等满的 `FULL` 态；有界滞后要求在途满槽位数 `in_flight` 时刻满足 $0 \le \text{in\_flight} \le S$；跨圈相位匹配要求每次回绕复用槽位时等待相位随圈数奇偶翻转。下面的 `step_ring_slot` 与 `verify_ring_trace` 函数实现了该状态机检查器。

```python
def step_ring_slot(st, op, phase):
    """校验单个环形槽位在一次满空屏障等待或到达事件下的状态与奇偶相位转移。"""
    if op == "wait_empty" and st["mode"] == "EMPTY" and st["empty_p"] != phase:
        st["p_ready"] = True
    elif op == "produce_arrive_full" and st["mode"] == "EMPTY" and st["p_ready"]:
        st.update(mode="FULL", full_p=st["full_p"] ^ 1, p_ready=False)
    elif op == "wait_full" and st["mode"] == "FULL" and st["full_p"] != phase:
        st["c_ready"] = True
    elif op == "consume_arrive_empty" and st["mode"] == "FULL" and st["c_ready"]:
        st.update(mode="EMPTY", empty_p=st["empty_p"] ^ 1, c_ready=False)
    else:
        return False
    return True


def verify_ring_trace(num_stages, events):
    """用有限状态机校验环形多缓冲满空双屏障与奇偶相位翻转事件序列的并发安全性。"""
    slots = [{"mode": "EMPTY", "full_p": 0, "empty_p": 1, "p_ready": False, "c_ready": False}
             for _ in range(num_stages)]
    in_flight = 0
    for idx, (op, s, phase) in enumerate(events):
        if not step_ring_slot(slots[s], op, phase):
            return {"ok": False, "step": idx, "error": op + "_violation"}
        in_flight += (1 if op == "produce_arrive_full" else -1 if op == "consume_arrive_empty" else 0)
        if not (0 <= in_flight <= num_stages):
            return {"ok": False, "step": idx, "error": "bounded_lag_violation"}
    return {"ok": True, "in_flight": in_flight, "error": "none"}
```

该检查器在 $S = 3$ 级缓冲、连续 $10$ 步跨圈回绕的标准交错轨迹上逐拍通过核验；一旦注入生产者漏等空屏障、消费者漏等满屏障或回绕漏翻奇偶相位三类典型缺陷，均在违规发生当拍拦截并报告违规类型。

第二层防线是硬件异步核函数挂死或偶发脏数据的三步排错法。首先将网格收缩至单线程块并关闭簇多播，对比归约总步数等于 $S$（无回绕）与等于 $S + 1$（首次回绕）两组最小尺寸，若 $S$ 步通过而 $S + 1$ 步挂死或算错，故障即锁定在回绕相位翻转或空屏障释放逻辑。其次借助 `cuda-gdb` 或 Compute Sanitizer 的 `synccheck` 与 `racecheck` 检视共享内存中 `mbarrier` 状态字的剩余到达计数、剩余传输字节数与当前相位位：若 `full[s]` 剩余字节数非零，多为生产者登记字节数超出 TMA 描述符实际搬运字节数或簇多播掩码漏配；若 `empty[s]` 剩余到达计数非零，则是某消费者分支提前退出漏发到达通知。最后通过退化为单槽同步并逐条插入显式等待与全代理栅栏，二分隔离异或寻址坐标错误与流水重叠漏加栅栏。

第三层防线是低精度输入、大归约维累加下的数值正确性核验。现代张量核心普遍以 FP16、BF16 或 8 位浮点数（8-bit floating-point，简称 FP8）输入、内部 FP32 累加再转换写回低精度输出；分块步长 $B_K$、Split-K 与 Stream-K 改变了浮点连加结合次序，必然与闭源库存在合法舍入差异。核验须规避两类误区：一是拿低精度库输出当真值或无视 $K$ 套用 $10^{-5}$ 固定绝对阈值，在大 $K$ 半精度输出下（单位舍入误差 $u_{\text{FP16}} = 2^{-11} \approx 4.88 \times 10^{-4}$，$u_{\text{BF16}} = 2^{-8} \approx 3.91 \times 10^{-3}$）误判正确实现；二是用 $[0, 1]$ 均匀正随机数构造输入，导致均值随 $K / 4$ 膨胀而在 $K = 65536$ 时超出 FP16 上限 $65504$ 溢出，同时因缺乏正负抵消掩盖漏加偏置或截断缺陷。

严谨的数值核验遵循三项规范：第一，参考真值 $C_{\text{ref}}$ 先将实际传入核函数的量化输入精确上转为双精度浮点数（double-precision floating-point，简称 FP64，单位舍入误差约 $1.11 \times 10^{-16}$）再累加；第二，测试集涵盖零均值且方差按 $1 / \sqrt{K}$ 缩放的正负均衡分布、模拟大模型激活离群值（见 7.2.2）的放大行列，以及不被 $B_M, B_N, B_K$ 整除的素数边角尺寸（如 $M = 127, N = 251, K = 509$）；第三，容差显式关联单位舍入误差 $u$ 与归约长度 $K$，最坏确定性连加相对误差按 $K u$ 增长，零均值随机输入下正负舍入误差随机游走抵消，均方根相对误差按 $\sqrt{K} u$ 标度增长[^742-higham-2002]。下面的 `verify_gemm_numerical` 函数联合校验无非数与无穷大、逐元素混合容差及整矩阵相对弗罗贝尼乌斯范数误差。

[^742-higham-2002]: 参见 Nicholas J. Higham《Accuracy and Stability of Numerical Algorithms》（第二版，第 3 章矩阵乘法误差界与概率舍入分析），确定性内积误差因子 $\gamma_K = K u / (1 - K u)$ 给出最坏上界，零均值独立输入下的期望经验误差遵循 Connolly 与 Higham 证明的 $\mathcal{O}(\sqrt{K} u)$ 概率标度律；当内部采用 FP32 累加并转换写回 FP16 时，主循环累加误差由 $\sqrt{K} u_{\text{FP32}}$ 控制，输出端再叠加一次 $u_{\text{FP16}}$ 量化舍入。

```python
def verify_gemm_numerical(c_cand, a_vals, b_vals, M, N, K, unit_roundoff, abs_floor=1e-5):
    """以双精度浮点参考积为基准，结合归约维长度 K 校验混合精度矩阵乘的数值误差上界。"""
    c_ref = [sum(float(a_vals[i * K + k]) * float(b_vals[k * N + j]) for k in range(K))
             for i in range(M) for j in range(N)]
    rel_bound = 4.0 * math.sqrt(K) * unit_roundoff
    diff_sq, ref_sq = 0.0, 0.0
    for cand_v, ref_v in zip(c_cand, c_ref):
        if math.isnan(cand_v) or math.isinf(cand_v):
            return {"ok": False, "reason": "nan_or_inf", "rel_frob": float("inf")}
        err = abs(cand_v - ref_v)
        if err > abs_floor + rel_bound * abs(ref_v):
            return {"ok": False, "reason": "elem_exceeded", "rel_frob": float("inf")}
        diff_sq, ref_sq = diff_sq + err * err, ref_sq + ref_v * ref_v
    rel_frob = math.sqrt(diff_sq) / max(math.sqrt(ref_sq), 1e-12)
    return {"ok": rel_frob <= rel_bound, "reason": "ok", "rel_frob": rel_frob}
```

从多级二维外积分块、向量化合并访存、异或无冲突共享内存排布、L2 缓存分组派发，到 Stream-K 全局工作单元均摊、TMA 簇内多播、线程束角色分化乒乓流水以及满空奇偶相位屏障验证，短短三行矩阵乘公式在现代加速器上凝聚了一整套精密协同的系统工程机制。建立起这座高吞吐通用矩阵乘底座之后，7.4.3 将转向视觉与多模态骨干网络中的卷积算子，剖析工程界如何通过图像转列变换直接复用本小节高度优化的矩阵乘引擎，并针对展开显存开销衍生出空间分块卷积与 Winograd 快速算法。

## 参考来源

| 来源 | 文献或课程章节 | 对应核心机制 |
| --- | --- | --- |
| Kazushige Goto, Robert A. van de Geijn | Anatomy of High-Performance Matrix Multiplication, ACM TOMS, Vol. 34, No. 3, 2008 | 多级高速缓存分块与二维外积寄存器微内核的数据重用解析推导 |
| NVIDIA CUTLASS Team | CUTLASS Documentation and Architecture Guide (CUTLASS 3.x / 4.x) | 分级嵌套分块、分组矩阵乘、TMA 线程块簇多播与线程束角色分化乒乓持久化核函数 |
| Muhammad Osama et al. | Stream-K, Work-Centric Parallel Decomposition for Dense Matrix-Matrix Multiplication on the GPU, PPoPP 2023 | 消除波次量化损失的流式基本乘加步均摊调度与跨核归约边界上界 |
| NVIDIA | CUDA C++ Programming Guide & Parallel Thread Execution (PTX) ISA | 异步内存屏障 `mbarrier` 字节计数与奇偶相位翻转、命名屏障 `bar.sync` 及异步代理栅栏 `fence.proxy.async` |
| Nicholas J. Higham / CMU 10-414 & GPU Mode | Accuracy and Stability of Numerical Algorithms (2nd ed., SIAM, 2002) & Deep Learning Systems GEMM Lectures | 大归约维矩阵乘法的确定性与概率浮点舍入误差标度律及混合精度数值核验 |
