# 张量程序中间表示、循环调度与自动调优

经过 7.3.2 的计算图捕获、等价代数改写以及 7.3.3 的图级算子融合与静态工作区显存规划，全图拓扑重组和跨子图显存地址绑定已经完成，交接到下一编译阶段的是一系列边界清晰、外部输入输出缓冲区均已确定的融合子图。高层图节点只规定了张量间的数学映射关系，尚未指明底层处理器按何种循环嵌套顺序遍历张量坐标，也未决定中间部分和暂存在哪一级片上高速缓存或寄存器文件中。同一条融合算子的数学表达式，在多核通用中央处理器（central processing unit，简称 CPU）、图形处理器（graphics processing unit，简称 GPU）与专用神经网络加速器的多级缓存、向量寄存器与矩阵计算单元上，存在着数以亿计合法的分块尺度、循环排列、流水展开与线程绑定组合，最优循环程序与朴素直译循环之间的实测吞吐往往相差一至两个数量级。倘若按照传统手写算子库的做法把数学公式与硬件循环策略混写在同一段命令式源码中，不仅每逢非整除尾块边界或新型融合拓扑就会带来沉重的维护负担，编译器也无法跨越动态变化的输入张量形状与异构芯片代际自动搜寻高性能实现。

为了定量看清朴素循环遭遇的性能悬崖，考察 7.3.3 融合得到的典型子图“通用矩阵乘法（general matrix multiplication，简称 GEMM）紧接偏置相加与线性整流激活”。设左输入矩阵为 $A \in \mathbb{R}^{M \times K}$，右输入矩阵为 $B \in \mathbb{R}^{K \times N}$，偏置向量为 $D \in \mathbb{R}^{N}$，该融合子图先沿共享收缩维 $k$ 求和得到中间矩阵

$$C_{i, j} = \sum_{k=0}^{K-1} A_{i, k} B_{k, j}, \quad 0 \le i < M,\; 0 \le j < N$$

再逐元素加上偏置并截断负值产出输出矩阵

$$Y_{i, j} = \max(0, C_{i, j} + D_j)$$

若按字面顺序直译为两段衔接的命令式循环，第一段三重循环按 $i, j, k$ 次序算出整张 $C$ 写回片外主存或高带宽显存（high-bandwidth memory，简称 HBM），第二段双重循环再重读 $C$ 写出 $Y$。当取 $M = N = K = 2048$ 且采用 32 位单精度浮点数（FP32，每元素占 4 字节，单张矩阵占 16 MiB）在通用处理器上执行时，这段直译代码的实测算力通常不足芯片理论峰值的 5%。造成数量级吞吐跌落的根源来自两处访存失配。第一处是内层循环沿 $k$ 递增读取行优先存储的右矩阵 `B[k * N + j]` 时，相邻两次迭代的地址跨度高达 $2048 \times 4 = 8192$ 字节，每读一个浮点数都要跨越 128 条 64 字节高速缓存行（cache line，见 3.3.1）；在遍历完一整列 $K = 2048$ 个元素前，容量仅 32 KiB 至 48 KiB 的一级数据缓存早已被反复冲刷替换，右矩阵读取退化为低级缓存或片外内存访问。第二处是两段独立循环迫使 16 MiB 的中间矩阵 $C$ 全量写回片外存储后又被立即重读，额外消耗 32 MiB 片外访存带宽。

## 计算与调度分离及张量程序中间表示

在传统手写算子库中，性能工程师为消除上述访存失配，必须把数行数学循环改写为数百行同微架构深度绑定的代码，显式切分六至九层分块循环、重排子块布局、内嵌特定位宽的向量汇编并在最内层手工并入偏置与激活。这种将数学定义与硬件执行次序紧耦合的写法存在两项工程痛点，其一是非整除维度下的数十处尾块边界分支极易引入越界读写或累加错误，其二是每当上游图融合器拼入新算子，或目标硬件切换至配备片上共享内存（shared static random-access memory，简称共享 SRAM）的加速卡时，整套数百行循环都必须重新编写。

为了解耦算法表达与硬件映射，Jonathan Ragan-Kelley 等人在图像处理编译语言 Halide 中提出了计算定义与调度策略分离（decoupling algorithm from schedule，即将定义输出值由哪些输入经何种数学运算求得的纯函数声明，同规定循环遍历次序、缓存驻留层级与并行线程映射的执行策略拆分为两个正交层次）的范式，随后陈天奇等人在深度学习编译器 TVM 中将其拓展至高维归约算子与异构加速器生态[^734-halide-tvm]。在该范式下，上层计算定义采用张量表达式（tensor expression，简称 TE，一种仅通过输出形状与纯函数坐标映射声明张量数值关系的领域特定语言）。编写前述融合子图只需声明有界归约轴 $k \in [0, K)$、中间表达式 $C(i, j) = \sum_k A(i, k) \cdot B(k, j)$ 以及输出表达式 $Y(i, j) = \max(0, C(i, j) + D(j))$。由于张量表达式禁止对同一坐标重复任意赋值或携带可变副作用，编译器可直接识别出空间并行轴 $i, j$ 与满足结合律的归约轴 $k$，自动合成初始合法循环，再由下层调度原语在不改动数学声明的前提下派生面向不同芯片的高效变体。

[^734-halide-tvm]: 计算与调度分离思想由 Jonathan Ragan-Kelley 等人于 2013 年在论文《Halide: A Language and Compiler for Optimizing Parallelism, Locality, and Recomputation in Image Processing Pipelines》中提出；Tianqi Chen 等人于 2018 年在论文《TVM: An Automated End-to-End Optimizing Compiler for Deep Learning》中面向高维归约算子与异构加速器建立了张量表达式与原语调度体系。

早期张量表达式框架仅在后台维护隐式调度表，直到末尾生成代码时才一次性展开为循环抽象语法树（abstract syntax tree，简称 AST，以树状节点层级承载程序语法结构的编译器内部表示）。随着加速卡引入多级片上暂存器、异步拷贝流水与二维矩阵指令，隐式配置表暴露出中间循环结构不可见、多步变换冲突报错滞后及难以框定局部子循环做指令替换等局限。现代深度学习编译器由此演进出以 Apache TVM TensorIR（简称 TIR）为代表的显式张量程序中间表示（intermediate representation，简称 IR，编译器在源程序与目标机器码之间承载分析与等价改写的内部结构化表示）[^734-tensorir]，其三层解耦架构如下图所示。

[^734-tensorir]: TensorIR 由 Siyuan Feng 等人于 2023 年在论文《TensorIR: An Abstraction for Automatic Tensorized Program Optimization》中提出，通过显式声明读写缓冲区子域契约的时空隔离块支撑交互式原语改写、增量合法性验证与自动张量化。

![从声明式张量表达式到 TensorIR 时空隔离块契约再到多目标硬件调度变体的三层解耦架构。](fig/compute_schedule_ir.svg){width=88%}

对照上图中间一栏，一棵标准 TensorIR 语法树由三类核心构件嵌套组成。第一类是多维类型化缓冲区声明 `Buffer`，显式标注片外全局显存 `global`、线程块共享内存 `shared` 或线程私有寄存器 `local` 等物理存储作用域。第二类是显式循环节点 `For`，记录循环变量与区间 $[0, \text{extent})$，并携带串行、多核并行、短向量化、定长展开或硬件线程轴绑定等注解。第三类核心构件是时空隔离计算块 `Block`。传统循环树让内层算式直接使用外层循环变量寻址，历经多轮拆分重排后下标会膨胀为复杂的整除取模算式，极难逆向反推访存边界。TensorIR 的 `Block` 在头部声明局部块迭代元（如 `vi, vj, vk`），显式区分独立空间轴与累加归约轴，通过块绑定（如 `vi = i_o * 32 + i_i`）关联外层循环变量，并在块签名中显式列出精确的缓冲区读写子域契约 `reads` 与 `writes` 及归约清零子句 `init`。

这一设计带来两项工程收益。第一项收益体现在毫秒级增量合法性校验上，每施加一步原语变换，编译器只需核对生产者 `Block` 声明的 `writes` 子域是否覆盖消费者当前步所需的 `reads` 子域、块迭代元属性是否同外层并行注解相容，即可当场确认合法改写或拦截违例操作。第二项收益体现在可回溯的调度树结构上，从初始 TensorIR 根节点出发，每条调度原语都在搜索空间派生一棵新子节点并记录可重放的原语变换轨迹（trace），为自动调度器的采样与进化搜索提供了规整表示。

## 访存局部性重构与跨阶段计算位置内联

在 TensorIR 的显式树状骨架之上，第一组正交调度原语负责重塑循环遍历轨迹与跨算子缓冲区的驻留粒度，核心包含循环拆分 `split`、循环重排 `reorder`、循环合并 `fuse`、计算位置移动 `compute_at` 以及算子内联 `compute_inline`。

循环拆分原语 `split(loop, factor)` 将跨度为 $N$ 的单层循环 $i \in [0, N)$ 按正整数因子 $F$ 拆解为外层分块循环 $i_o \in [0, \lceil N / F \rceil)$ 与内层块内循环 $i_i \in [0, F)$，按 $i = i_o \cdot F + i_i$ 还原逻辑坐标，并在非整除尾块自动生成边界守卫条件 $i_o \cdot F + i_i < N$ 拦截越界。单独拆分单轴并不改变元素访问次序，紧接着调用 `reorder(*loops)` 跨维度调换内外层嵌套顺序，便构造出提升缓存命中率的循环分块（loop tiling）。对矩阵乘法的 $i, j, k$ 三轴分别按因子 $B_M, B_N, B_K$ 拆分并重排为 $(i_o, j_o, k_o, i_i, k_i, j_i)$ 六层循环后，访存轨迹的变化如下图所示。

![循环拆分与跨轴重排将冲刷一级缓存的长步长全宽扫描转化为常驻片上缓存的二维小块局部遍历。](fig/loop_tiling.svg){width=88%}

定量核算可见，未分块时内层每算一个输出元素都要流式扫过长度为 $K$ 的整行与整列，算术强度停留在常数级。分块重排后，只要左子块 $B_M \times B_K$、右子块 $B_K \times B_N$ 与累加块 $B_M \times B_N$ 的总字节数能装入一级数据缓存或片上共享内存，每次从片外读入 $(B_M B_K + B_K B_N)$ 个元素就能在片上完成 $2 B_M B_N B_K$ 次乘加；取对称方阵分块 $B_M = B_N = B_K = B$ 时，每个读入片上的元素均被复用 $B$ 次，算术强度随块宽 $B$ 线性提升，且最内层沿 `j_i` 连续递增保证了步长为 1 的缓存行合并读写。同 `split` 方向相反的 `fuse(*loops)` 则将相邻外层循环（如 `i_o` 与 `j_o`）合并为单层循环，以拓宽线程池或加速卡线程块网格的并发分派粒度。

跨算子中间矩阵 $C$ 的 32 MiB 片外往返流量则由 `compute_at(producer_block, target_loop)` 与 `compute_inline(producer_block)` 协同消除，融合前后的数据流对比如图所示。

![计算位置移动配合存储折叠将片外全尺寸中间矩阵压缩为片上微块，算子内联则进一步实现零缓冲原地代换。](fig/compute_at_inline.svg){width=88%}

默认独立循环要求生产者算完完整的 $M \times N$ 矩阵 $C$ 写回片外显存后，消费者才能启动重读。当先对消费者 `bias_relu` 按 $(B_M, B_N)$ 完成二维分块，再对生产者调用 `compute_at(matmul_block, j_o)` 时，生产者计算块迁入消费者分块循环 `j_o` 内部，每轮仅按需算出当前 $B_M \times B_N$ 子块；编译器的存储折叠分析随即把 16 MiB 的全局缓冲区 `C[M, N]` 收缩为仅数千字节的片上局部微块 `C_tile[B_M, B_N]`。对于偏置相加与线性整流这类不含归约轴的纯单射逐元素算子，调用 `compute_inline` 会把算式直接代换进目标使用点，彻底消除中间缓冲区。下面给出对显式循环轴列表执行因子拆分与重排的可运行实现。

```python
def split_and_reorder(axes, split_factors, new_order):
    """对显式循环轴列表按给定因子执行拆分，并按目标嵌套次序重排循环树。"""
    expanded = {}
    bounds = {}
    for name, extent in axes:
        bounds[name] = extent
        if name in split_factors:
            factor = split_factors[name]
            expanded[name + "_o"] = math.ceil(extent / factor)
            expanded[name + "_i"] = factor
        else:
            expanded[name] = extent
    reordered = [(ax, expanded[ax]) for ax in new_order]
    return {"loops": reordered, "bounds": bounds, "splits": dict(split_factors)}
```

在非整除尺寸 $M = 13, N = 11, K = 15$ 上按因子 4 对三轴调用 `split_and_reorder` 重排为 `(i_o, j_o, k_o, i_i, k_i, j_i)` 六层循环并配合边界守卫执行时，分块循环输出与朴素三重循环输出的最大逐元素绝对误差严格为 0.0；进一步启用尾声内联后，片外全局写回元素总数由 $2 M N = 286$ 个精确降至 $M N = 143$ 个，省去了中间矩阵 $C$ 的全部片外往返。

## 硬件并行绑定、向量化展开与归约轴分解

第二组调度原语负责将不同层级的循环轴映射到目标硬件的多核线程、向量寄存器与指令流水线上，涵盖多核并行与线程绑定（`parallel` 与 `bind`）、向量化（`vectorize`）、循环展开（`unroll`）以及归约轴分解（`rfactor`）。

在多核通用处理器后端，对最外层纯空间分块循环调用 `parallel(loop)` 会生成多线程池分派代码，让多颗物理核心并行计算互不重叠的输出子块。在图形处理器后端，编译器通过 `bind(loop, thread_axis)` 将外层网格循环绑定至线程块坐标 `blockIdx.y` 与 `blockIdx.x`，将内层子块循环绑定至硬件线程坐标 `threadIdx.y` 与 `threadIdx.x`（硬件线程层级见 5.3.1），并配合 `cache_read` 生成全块协同搬运片外数据条带至 `shared` 共享内存的加载循环与同步屏障。这类直接并行绑定仅对无跨迭代写冲突的空间轴成立，未经变换直接将多线程绑定在归约轴上则会引发并发累加数据竞争。

针对最内层跨度为 4、8 或 16 等常量的连续空间循环，`vectorize(inner_loop)` 将标量循环替换为单条单指令多数据（single instruction, multiple data，简称 SIMD，由单条指令同时驱动宽向量寄存器内多个数据通道执行相同运算或访存的硬件机制）宽向量指令。`unroll(loop)` 则在编译期静态复制定长小循环体以消除循环跳转开销，并平铺独立乘加指令隐藏流水延迟。展开深度须受控于寄存器预算，过度展开既会膨胀指令体积，又会使同时活跃的临时变量超出单线程物理寄存器上限而溢出退回高延迟存储。

空间轴并行在宽矩阵上运转良好，却会在窄空间维、长归约维算子上遭遇并行度不足。典型场景是大语言模型在线推理中的单请求或极小批量自回归逐词解码（见 8.2.2），当活跃批大小 $M = 1$ 时，线性投影退化为通用矩阵向量乘（general matrix-vector multiplication，简称 GEMV），输出空间维仅为 $1 \times N$，而内积归约维 $K$ 高达 4096 至 16384。若仅在空间轴上分配线程块，加速卡大量流式多处理器会陷入闲置，单线程却要在上万步归约循环 $k$ 上串行累加。归约轴分解原语 `rfactor(reduction_loop, factor_axis)` 通过两阶段结构变换解锁归约维内部并行度，机理如下图所示。

![归约轴分解原语将长归约循环拆解为多线程无冲突并行写入片上部分和数组与片上树状短归约两个阶段。](fig/rfactor_parallel.svg){width=88%}

如上图右半部分所示，编译器先调用 `split(k, 32)` 将长归约轴拆分为外层 $k_o$ 与对齐硬件线程束宽度（32 条线程）的内层 $k_i \in [0, 32)$，随后对 $k_i$ 施加 `rfactor` 引入片上部分和数组 `C_rf[k_i, j]`，将单步累加拆解为前后两个 `Block`。第一阶段中 $k_i$ 被正式升格为无写冲突的数据并行空间轴，32 条硬件线程绑定在 $k_i$ 上沿 $k_o$ 无锁并发累加各自的私有槽位；第二阶段仅需在线程束内部对长度为 32 的 `C_rf` 执行五步寄存器树状洗牌短归约即可写出最终结果。串联 `split`、`reorder`、`compute_at`、`compute_inline`、`bind`、`rfactor`、`vectorize` 与 `unroll`，编译器无需修改上层数学表达式即可覆盖从稠密方阵到瘦长向量归约的硬件映射。

## 循环携带依赖、距离向量判据与多面体倾斜变换

当算子包含跨步状态递推、前缀扫描或原地缓冲区复用时，未经检验地重排或并行循环就会破坏程序语义。对比两段一维循环，循环 `C[i] = A[i] + B[i]`（$1 \le i < N$）各次迭代地址正交，任意次序或并行执行结果一致；而在一阶递推循环 `A[i] = A[i - 1] + B[i]` 中，第 $i$ 步读取的 `A[i - 1]` 恰是第 $i - 1$ 步刚写出的新值，若强行并行读取，各线程都会读到尚未更新的初始旧值而算出错误结果。

设 $m$ 层嵌套循环的动态迭代实例由整数坐标向量 $\vec{p} = (p_1, \dots, p_m) \in \mathbb{Z}^m$ 标识。对按原串行次序先后执行的两个不同迭代实例 $\vec{p} \prec_{\text{lex}} \vec{q}$（字典序严格小于，首个不等分量位置 $k$ 满足 $p_k < q_k$），只要二者访问同一物理内存地址且至少含一次写操作，就存在循环携带依赖（loop-carried dependence，区别于同一次迭代 $\vec{p} = \vec{q}$ 内的循环独立依赖）。按读写先后顺序，数据依赖分为三类，分别是先执行的 $\vec{p}$ 写入、后执行的 $\vec{q}$ 读取新值的先写后读依赖（read-after-write，简称 RAW，传递真实数值的真依赖），$\vec{p}$ 先读旧值、$\vec{q}$ 后覆写的先读后写依赖（write-after-read，简称 WAR，反依赖），以及两次迭代先后覆写同一地址的写后写依赖（write-after-write，简称 WAW，输出依赖）。反依赖与输出依赖源于存储槽位复用，可通过私有临时数组消除，唯独先写后读真依赖构成了任何等价变换都不可颠倒的次序硬约束。

在仿射下标前提下，编译器对每对跨迭代依赖 $(\vec{p}, \vec{q})$ 计算依赖距离向量

$$\vec{d} = \vec{q} - \vec{p} = (q_1 - p_1,\; q_2 - p_2,\; \dots,\; q_m - p_m)$$

并将各分量正负号映射为符号集 $\{<, =, >\}$ 上的依赖方向向量 $\vec{\theta}$，其中 $d_r > 0, d_r = 0, d_r < 0$ 分别记为 $<, =, >$。因源迭代 $\vec{p}$ 在原合法串行程序中早于 $\vec{q}$ 执行，所有原始距离向量必定字典序严格为正，其首个非零分量 $d_k > 0$（方向向量前 $k - 1$ 位全为 $=$ 且第 $k$ 位为 $<$），此时称该依赖由第 $k$ 层循环携带。

据此可导出两条核心合法性判据。在单层循环并行化方面，第 $k$ 层循环可无同步直接并行或向量化，当且仅当不存在由第 $k$ 层自身携带的依赖，即不存在前 $k - 1$ 位全为 0 且第 $k$ 位大于 0 的距离向量（结合律归约由编译器单独识别处理）。例如 `A[i, j] = A[i - 1, j] + 1` 的距离向量为 $(1, 0)$，外层 $i$ 携带依赖故禁止并行，而固定 $i$ 后的内层 $j$ 不携带依赖，可安全并行或向量化。在循环交换重排方面，对循环层施加置换后新程序保持语义等价，当且仅当所有距离向量同步置换分量后依然全部保持字典序严格为正；交换相邻第 $k$ 与第 $k + 1$ 层时，唯一会翻转字典序正负的非法形态是前 $k - 1$ 位全为 $=$ 且该两层方向为 $(<, >)$ 的反斜向依赖。以下函数实现了这两项合法性判定。

```python
def analyze_loop_legality(num_loops, distance_vectors):
    """依据循环携带依赖的距离向量，判定各层可否直接并行以及相邻两层可否交换。"""
    can_parallel = [
        not any(all(d[p] == 0 for p in range(k)) and d[k] > 0 for d in distance_vectors)
        for k in range(num_loops)
    ]
    can_swap_adj = []
    for k in range(num_loops - 1):
        swapped_vecs = [d[:k] + (d[k + 1], d[k]) + d[k + 2:] for d in distance_vectors]
        swap_ok = all(next((v for v in sv if v != 0), 0) >= 0 for sv in swapped_vecs)
        can_swap_adj.append(swap_ok)
    return {"can_parallel": can_parallel, "can_swap_adj": can_swap_adj}
```

读写依赖分析同样支撑后端的循环不变代码外提（loop-invariant code motion，简称 LICM，将循环内取值不随当前层循环变量改变且无写冲突的子算式提取至循环入口前求值的优化）。分块后最内层循环常包含仅依赖外层变量的基址偏移（如 `(i_o * BM + i_i) * K`）或只读量化缩放系数加载，确认无内层写冲突后外提至外层寄存器即可省去海量重复运算。

面对多轴耦合的二维空间递推（如 `A[i, j] = 0.5 * (A[i - 1, j] + A[i, j - 1])`），仅靠原坐标轴拆分重排无法解锁并行度，其依赖结构与几何倾斜变换如下图所示。

![反斜向依赖的非法交换违例与多面体仿射倾斜变换在二维波前递推网格上解锁同列全并行的几何机理。](fig/dependence_polyhedral.svg){width=88%}

如面板（a）所示，`A[i, j] = A[i - 1, j + 1] + 1` 的距离向量为 $(1, -1)$，强行交换内外层会翻转为负距离向量 $(-1, 1)$，令 $(1, 1)$ 抢在 $(0, 2)$ 写入前误读旧值。面板（b）中的二维波前递推同时携带 $(1, 0)$ 与 $(0, 1)$ 两条距离向量，原轴上内外两层均不可直接并行；唯独沿蓝色虚线反对角线 $i + j = t$ 排列的格点仅读取上一波前 $t - 1$ 的输出，彼此完全独立。为了自动化发掘斜向并行与分块变换，编译领域建立了多面体编译模型（polyhedral model，将仿射循环迭代集、数据依赖与时空调度映射表示为高维整数凸多面体并借助线性规划求解合法变换的几何编译框架）[^734-polyhedral]。该模型将仿射循环抽象为线性不等式围成的迭代域多面体 $\mathcal{D}_S = \{ \vec{i} \in \mathbb{Z}^m \mid A_S \vec{i} + \vec{b}_S \ge \vec{0} \}$、刻画冲突读写对的依赖多面体 $\mathcal{P}_{S \to T}$ 以及映射至新逻辑时空坐标的仿射调度函数 $\Theta_S(\vec{i}) = T_S \vec{i} + \vec{c}_S$，只要所有依赖对满足 $\Theta_T(\vec{q}) \succ_{\text{lex}} \Theta_S(\vec{p})$ 即严格保义。

[^734-polyhedral]: 多面体自动并行与分块代表算法为 Uday Bondhugula 等人于 2008 年提出的 Pluto 算法（《A Practical Automatic Polyhedral Parallelizer and Locality Optimizer》），利用法卡斯引理（Farkas Lemma）将合法性与通信最小化归约为整数线性规划；循环依赖向量理论详见 Randy Allen 与 Ken Kennedy 著《Optimizing Compilers for Modern Architectures》。

针对面板（b），多面体求解器选取非奇异线性变换实施循环倾斜（loop skewing）

$$\begin{bmatrix} t \\ p \end{bmatrix} = \begin{bmatrix} 1 & 1 \\ 1 & 0 \end{bmatrix} \begin{bmatrix} i \\ j \end{bmatrix} = \begin{bmatrix} i + j \\ i \end{bmatrix}$$

原始距离向量 $(1, 0)^\top$ 与 $(0, 1)^\top$ 左乘该矩阵后变为 $(1, 1)^\top$ 与 $(1, 0)^\top$。如面板（c）所示，第一维 $\Delta t$ 恒等于 $+1 > 0$，全部跨迭代依赖均由外层时间步 $t$ 承担；固定任意 $t$ 后，绿框同列各点 $p$ 无垂直依赖，可全速并行更新。Pluto 等优化器借助法卡斯引理消去全称量词，将最优超平面搜索归约为整数线性规划（integer linear programming，简称 ILP，在整数变量与线性不等式约束下极值化线性目标函数的规划方法）全局求解。下方函数演示了倾斜后的波前并行推进，在 $6 \times 6$ 网格上与串行双重循环逐点误差严格为 0.0。

```python
def run_wavefront_skewed_2d(init_grid):
    """通过多面体仿射倾斜变换 t = i + j, p = i 并行推进二维波前依赖循环。"""
    rows, cols = len(init_grid), len(init_grid[0])
    grid = [list(r) for r in init_grid]
    for t in range(2, rows + cols - 1):
        p_range = range(max(1, t - cols + 1), min(rows - 1, t - 1) + 1)
        # 同一时间步 t 内各点 p 彼此无依赖，同时读取上一波前算出新值
        updates = {(p, t - p): 0.5 * (grid[p - 1][t - p] + grid[p][t - p - 1]) for p in p_range}
        for (i, j), val in updates.items():
            grid[i][j] = val
    return grid
```

尽管多面体模型代数完备，主流深度学习编译器（如 TVM/MetaSchedule、TorchInductor 与 Triton）仍以显式原语调度树配统计搜索为主力架构，原因在于纯多面体整数规划受制于三道工程边界。首先，多算子融合加多级缓存切分使多面体升至十余维，傅里叶莫茨金消元与整数线性规划的指数级最坏复杂度易造成分钟至小时级编译停顿；其次，大模型中的词表查表收集散射（`gather` 与 `scatter`）、块稀疏动态掩码及专家动态路由均属非仿射动态间接寻址；再者，线性通信目标难以刻画 32 路共享内存存储体冲突、寄存器溢出阈值及张量核心寄存器排布等硬件非线性跳变。现代编译器因此将多面体区间与依赖验证沉淀在底层合法性检查器中，而把上层性能寻优交给学习式自动调优。

## 参数化模板自动调优与代理代价模型

沿着 7.3.1 确立的“手工规则对比自动搜索”脉络审视，合法循环程序的候选空间依然呈现剧烈的组合膨胀。即便是 $1024 \times 1024 \times 1024$ 的标准矩阵乘，映射到 GPU 网格线程块、虚拟线程块、共享内存条带与内层展开步四级层次时，三维切分因子组合便超万种，叠加循环顺序、向量宽度与展开深度后合法候选高达 $10^6$ 至 $10^8$ 量级。况且最优参数随张量长宽比显著漂移，在 1024 阶方阵上满载的 $128 \times 128 \times 32$ 大分块一旦用于扁平矩阵 $32 \times 4096 \times 1024$，就会因线程块不足令八成以上计算核闲置。

以 AutoTVM 为代表的第一代学习式系统提出了基于专家参数化调度模板的自动调优架构（template-based auto-tuning）[^734-autotvm-ansor]，寻优闭环如下图所示。

[^734-autotvm-ansor]: 参数化模板调优框架 AutoTVM 由 Tianqi Chen、Lianmin Zheng 等人于 2018 年在论文《Learning to Optimize Tensor Programs》（NeurIPS 2018）中提出；无模板草图派生与变换轨迹进化自动调度器 Ansor 由 Lianmin Zheng 等人于 2020 年在论文《Ansor: Generating High-Performance Tensor Programs for Deep Learning》（OSDI 2020）中提出，后与 TensorIR 融合为 MetaSchedule。

![第一代参数化模板自动调优依托统计代理代价模型与模拟退火快速初筛候选，再经隔离真机实测闭环更新模型。](fig/autotvm_loop.svg){width=88%}

编译器专家先为每类核心算子手写固定宏观调度模板，把切分因子、重排次序与展开步长声明为离散可调参数（如 `cfg.define_split` 与 `cfg.define_knob`）。若将千万候选逐一编译上卡实测（每次约 1 秒）需耗时数月，AutoTVM 因而在搜索器与物理硬件之间引入毫秒级推理的机器学习代理代价模型（learned surrogate cost model）。编译器从底层循环语法树静态提取各层算术计数、工作集触达字节数、访存步长、缓存复用距离与线程并发度等结构特征，送入采用成对排序损失（pairwise rank loss）训练的梯度提升决策树（gradient boosted decision tree，简称 GBDT，通过串行拟合多棵浅层回归树累加残差捕捉非线性交互的集成树模型）预测相对吞吐排序。排序损失专注于挑出排名前列的优胜配置而免受算子总计算量跨度干扰，且 GBDT 在数百条样本冷启动下数秒即可重训完毕，每秒可评估上万个候选。

每轮寻优时，搜索器运行多条并行模拟退火（simulated annealing，简称 SA，高温期按玻尔兹曼概率接受次优试探以跳出局部极值并随降温收敛的随机搜索算法）链，在离散参数网格上扰动单维参数并查询代价模型分差 $\Delta E$，筛选出预测最高的前 $B$ 个（如 64 个）候选编译送入锁定频率、清空缓存并充分预热的目标加速卡隔离计时。实测吞吐随即回填调优日志库并在线增量重训 GBDT，通常经历 10 至 20 轮闭环（累计真机实测 500 至 1000 次，耗时十余分钟）即可收敛并导出静态配置表。下方两段代码给出了片上容量硬约束评分与模拟退火搜索的可运行实现。

```python
def estimate_tiled_matmul_score(M, N, K, cfg, sram_limit_bytes=65536, elem_bytes=2):
    """在片上缓存硬约束下估算分块矩阵乘法的有效吞吐评分，超限配置返回零分。"""
    bm, bn, bk, unroll = cfg["BM"], cfg["BN"], cfg["BK"], cfg["unroll"]
    sram_bytes = (bm * bk + bk * bn) * elem_bytes
    if sram_bytes > sram_limit_bytes or bm * bn > 16384:
        return 0.0
    tiles_m, tiles_n = math.ceil(M / bm), math.ceil(N / bn)
    hbm_read_bytes = tiles_m * tiles_n * (bm * K + K * bn) * elem_bytes
    hbm_total_bytes = hbm_read_bytes + M * N * elem_bytes
    arith_intensity = (2.0 * M * N * K) / hbm_total_bytes
    fill_eff = (M * N) / (tiles_m * bm * tiles_n * bn)
    vec_gain = 1.15 if (bn % 16 == 0) else (1.05 if (bn % 8 == 0) else 0.85)
    unroll_gain = 1.0 + 0.06 * min(unroll, 4) - (0.18 if unroll > 8 else 0.0)
    return round(arith_intensity * fill_eff * vec_gain * unroll_gain, 4)


def simulated_annealing_autotune(candidates, score_fn, budget=28, seed=42):
    """使用模拟退火在离散候选调度空间内以有限评估预算搜索高吞吐分块配置。"""
    rng = random.Random(seed)
    curr_idx = rng.randrange(len(candidates))
    curr_score = score_fn(candidates[curr_idx])
    best_cfg, best_score = candidates[curr_idx], curr_score
    temp = 6.0
    for _ in range(budget - 1):
        step = rng.choice([-64, -16, -4, -1, 1, 4, 16, 64])
        next_idx = (curr_idx + step) % len(candidates)
        next_score = score_fn(candidates[next_idx])
        delta = next_score - curr_score
        if delta >= 0 or rng.random() < math.exp(delta / max(temp, 0.05)):
            curr_idx, curr_score = next_idx, next_score
            if curr_score > best_score:
                best_cfg, best_score = candidates[curr_idx], curr_score
        temp *= 0.88
    return best_cfg, best_score
```

在 512 阶半精度矩阵乘（每元素 2 字节）与 64 KiB 片上缓存上限下，超限大块 $256 \times 256 \times 128$（需 128 KiB 片上暂存）被判 0.0 分剔除，极小块 $4 \times 4 \times 4$ 评分仅 1.795；在 256 组四维候选空间中，`simulated_annealing_autotune` 仅评估 28 次（占全空间 10.9%）便命中全局最优配置 $128 \times 128 \times 64$（展开因子 4，评分 81.1236），吞吐评分较极小块提升逾 45 倍。

## 无模板草图演化调度与动态形状应对

迈向整网端到端编译时，模板调优面临两处结构瓶颈，一方面 7.3.3 自动算子融合会涌现大量新型复合子图拓扑，人工逐一补写模板难以为继；另一方面人工模板预先固化了哪些算子内联及暂存挂载层等宏观骨架，限制了跨算子联合分块的上限。以 Ansor 与 MetaSchedule 为代表的第二代无模板自动调度器（template-free auto-scheduler）由此升级为分层草图派生与轨迹进化架构，如下图所示。

![第二代无模板自动调度器直接从融合子图派生高层分块草图，经变换轨迹进化搜索与全局梯度预算分配实现整网寻优。](fig/ansor_sketch_search.svg){width=88%}

无模板自动调度通过三层机制协同工作。在高层结构草图派生（sketch generation）阶段，编译器直接分析融合子图各 `Block` 的空间归约属性与依赖边，按算子无关的通用静态规则自动为密集归约块展开面向多级存储的 `SSRSRS`（空间与归约交替分块）骨架并插入共享内存暂存块，将单射块标记为可内联，为轻量二次归约块枚举不同 `compute_at` 挂载深度，在数毫秒内派生出数个宏观草图。进入随机采样标注与原语变换轨迹进化搜索阶段后，调度器在草图上随机采样切分因子与线程绑定，填入数千棵通过 TensorIR 块契约校验的完整循环程序并编码为原语变换轨迹；进化引擎在 GBDT 代价模型引导下对优胜轨迹实施交叉与变异，同时调整切分比例、翻转跨块 `compute_inline` 开关或上下移动 `compute_at` 层级。MetaSchedule 进一步引入 `SamplePerfectTile` 等概率调度原语，支持架构师用十余行概率约束注入特定硬件单元偏好。在外层全局测速预算动态分配阶段，面对整网数十个子图，调度器追踪各子图调用频次 $w_i$ 与当前最优延迟 $t_i$，按整网总延迟 $\sum_i w_i t_i$ 的预期下降率梯度将真机测速配额优先倾斜给高频瓶颈子图。

当编译产物部署至大语言模型线上推理系统时，编译器还须化解动态输入形状（dynamic shapes）对静态分块的冲击。如 7.3.2 变长图捕获与 8.2.2 连续批处理自回归解码所示，推理服务的提示词序列长度与每步活跃解码批大小 $M$ 时刻动态跳变，面向大批量预填充（$M \ge 512$）调优的 $128 \times 128$ 大分块核函数在解码期小批量（$M \in [1, 16]$）下会令九成块内行坐标落入无效填充区且无法启用 `rfactor` 归约并行，而对每个整数 $M$ 逐一跑真机调优又不现实。现代 AI 编译器普遍采用“符号形状 TensorIR 编译配合分桶区间分派表”，一方面以符号变量 $m$ 与边界谓词保证单份核函数在任意连续尺寸下数值正确，另一方面按 2 的幂次形状桶（如 $m \in \{1, 8, 32, 128, 512\}$）搜出少量互补特化变体（如在 $m \le 8$ 区间分派启用 `rfactor` 的归约并行核函数，在 $m \ge 64$ 区间分派二维大分块核函数），实现微秒级运行时区间查表分派。

至此，单融合子图在标量与一维短向量层面的循环分块、依赖校验与学习式自动调度已形成闭环。然而在当今智能计算加速卡上，超过八成的峰值浮点算力集中于单周期完成整块二维或三维小矩阵乘累加的粗粒度专用矩阵硬件（如 GPU 张量核心 Tensor Core 与神经网络处理器立方体单元 Cube Unit），传统标量单元与一维 SIMD 通道仅占较小算力比例。如何将分块后的最内层三重小循环整体匹配替换为单条硬件矩阵指令（张量化），如何在块与线程层中间表示（如 Triton 的 TTIR 与 TTGIR）中编排寄存器片段布局与无冲突共享内存流水，以及工业编译栈如何在自动代码生成同调用厂商算子库之间划定边界，将在下一小节 7.3.5 中系统展开。

## 参考来源

| 来源文献与课程讲义 | 核心技术贡献与对应内容 |
| --- | --- |
| Jonathan Ragan-Kelley et al., "Halide: A Language and Compiler for Optimizing Parallelism, Locality, and Recomputation in Image Processing Pipelines", PLDI 2013 | 奠定声明式计算定义与硬件循环调度策略相分离的编译范式，系统刻画局部性、并行度与重计算三者间的调度权衡 |
| Tianqi Chen et al., "TVM: An Automated End-to-End Optimizing Compiler for Deep Learning", OSDI 2018 | 将张量表达式与正交循环调度原语扩展至深度学习高维归约算子与异构加速器，提出 `rfactor` 归约轴分解与硬件线程绑定机制 |
| Siyuan Feng et al., "TensorIR: An Abstraction for Automatic Tensorized Program Optimization", ASPLOS 2023 | 提出包含显式读写缓冲区子域契约与块迭代元的时空隔离块 `Block` 中间表示，支撑毫秒级增量合法性校验与可回溯调度树 |
| Randy Allen & Ken Kennedy, *Optimizing Compilers for Modern Architectures*, Morgan Kaufmann, 2001; Uday Bondhugula et al., "A Practical Automatic Polyhedral Parallelizer and Locality Optimizer", PLDI 2008 | 建立循环携带依赖的距离向量与方向向量合法性判定定理体系，以及基于法卡斯引理与整数线性规划的 Pluto 多面体仿射倾斜与分块算法 |
| Tianqi Chen, Lianmin Zheng et al., "Learning to Optimize Tensor Programs", NeurIPS 2018 | 提出 AutoTVM 参数化模板自动调优架构、底层循环语法树特征提取、成对排序损失 GBDT 代理代价模型与并行模拟退火寻优闭环 |
| Lianmin Zheng et al., "Ansor: Generating High-Performance Tensor Programs for Deep Learning", OSDI 2020 | 提出免除人工模板的高层 `SSRSRS` 分块草图派生、随机采样标注与原语变换轨迹进化搜索，以及按整网延迟梯度分配真机测速预算算法 |
| 陈天奇等公开课程《Machine Learning Compilation》（MLC.ai）讲义 | 张量程序抽象、TensorIR 交互式循环变换轨迹、MetaSchedule 概率调度原语与大模型动态形状分桶分派工程实践 |
