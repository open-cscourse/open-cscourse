# 张量程序中间表示、循环调度与自动调优

经过 7.3.2 的计算图捕获、等价代数改写与 7.3.3 的图级算子融合及静态工作区显存规划，全图层面的拓扑重组和跨子图显存地址绑定已经完成。此时交接到编译流水线下一阶段的，是一系列边界清晰、外部输入输出缓冲区均已确定的独立算子或融合子图。然而，高层图节点只规定了张量间的数学映射关系，尚未指明底层硬件按何种循环次序遍历张量元素，也未决定中间部分和暂存在哪一级片上高速缓存或寄存器中。对于同一个融合子图（例如矩阵乘法紧接偏置相加与线性整流激活，或者二维卷积），在真实的多核通用处理器、图形处理器与专用神经网络加速器上存在着成千上万种等价的多重循环执行顺序与数据分块方案，最优方案与朴素循环之间的运行速度往往相差一至两个数量级。本小节下降至显式暴露多重嵌套循环与缓冲区读写作用域的**张量程序中间表示**，系统阐述计算定义与循环调度解耦的核心思想、改写局部性与并行度的循环变换原语、保障变换前后数值严格等价的循环依赖与多面体分析，以及应对庞大候选空间的两代学习式自动寻优机制。

沿用 7.2.1 与 7.3.1 的术语约定，本小节下文提及“算子”（operator）时指计算图中的高层张量数学运算，提及“核函数”（kernel）时专门指发射到加速卡并行执行单元上运行的底层程序，提及“主机”时统一指运行编译器、代价模型与搜索算法的 CPU 主机。本小节按照“表示解耦—原语变换—合法判定—自动寻优”的四步脉络推进，整体逻辑结构如下图所示。

![本小节的逻辑结构导图。从同一融合子图在异构硬件上不同循环顺序性能悬殊的问题出发，依次建立计算与调度分离的张量程序中间表示、重组访存局部性与并行度的循环原语、校验语义等价性的依赖与多面体分析，以及突破组合爆炸墙的自动调优与自动调度机制。](fig/roadmap.svg){width=94%}

全节第一部分将从朴素多重循环在缓存层级上遭遇的跨步长失效瓶颈切入，阐明为何把数学公式与硬件优化硬编码在同一段命令式循环中会导致开发维护困境，由此引入源于 Halide 并在 TVM 中发扬光大的“计算定义与调度策略分离”范式；紧接着讲解无副作用的声明式张量表达式，以及显式携带循环嵌套、多级存储作用域与时空隔离块读写契约的现代张量程序中间表示（以 TensorIR 为代表）。

建立张量程序的结构化表示后，第二部分将展开编译器在不触碰原始数学公式的前提下改写循环树的正交调度原语体系。该部分先剖析循环拆分、循环重排与循环合并如何构造适配多级缓存的分块工作集，说明计算位置移动与算子内联如何在循环层兑现 7.3.3 的算子融合以消除片外中间缓冲区，再逐一分析并行线程绑定、单指令多数据向量化、定长循环展开以及面向长归约维度的归约轴分解原语。

掌握循环改写手段之后，盲目重排或并行化循环极易破坏数据读写先后次序而算出错误结果，第三部分将划定循环变换的合法性边界。该部分将界定跨迭代的先写后读、先读后写与写后写三类数据依赖，引入距离向量与方向向量给出循环并行化与相邻层交换的充要判据及循环不变代码外提条件，并介绍把多重循环迭代空间映射为高维整数凸多面体、通过仿射倾斜变换统一发掘波前并行性的多面体编译模型及其在深度学习工程中的编译耗时边界。

在合法变换边界之内，真实硬件的多级分块因子、嵌套排列与展开深度依然组合出百万至千万量级的候选程序，第四部分将探讨编译器如何依靠机器学习自动搜寻接近硬件极限的调度方案。该部分将对比两代技术演进，第一代是基于专家手写调度模板的自动调优器（以 AutoTVM 为代表），利用梯度提升决策树等轻量代理代价模型配合模拟退火初筛候选，再上目标硬件隔离实测并回填日志；第二代是免除人工编写模板的自动调度器（以 Ansor 与 MetaSchedule 为代表），通过静态结构规则自动派生高层多级分块草图，结合随机采样标注与原语变换轨迹的进化搜索覆盖任意融合子图拓扑。

读完本小节，读者应当能够阐明计算定义与调度策略分离的设计价值，并说明 TensorIR 时空隔离块与显式读写域契约所解决的校验问题；能够运用循环拆分、重排、计算位置移动、算子内联及归约轴分解等原语改写融合循环嵌套，定量说明分块与内联对片外显存流量的削减机理；能够依据距离向量与方向向量判定循环并行与相邻层交换的合法性，并解释多面体仿射倾斜变换解锁二维波前并行的几何原理及纯整数规划求解的工程局限；能够对比基于人工模板的自动调优与无模板草图轨迹演化自动调度的工作闭环，阐述统计代价模型与真机实测协同收敛的必要性（正文末尾附有简明参考解答，供学完对照自检）。

## 计算与调度分离的设计动因与张量表达式

为了看清张量程序层面临的核心矛盾，此处选取 7.3.3 融合得到的常见子图“矩阵乘法紧接偏置相加与线性整流激活”作为具体分析对象。设左输入矩阵为 $A \in \mathbb{R}^{M \times K}$，右输入矩阵为 $B \in \mathbb{R}^{K \times N}$，偏置向量为 $D \in \mathbb{R}^{N}$，该融合子图先沿共享维度 $k$ 归约求积得到中间矩阵

$$C_{i, j} = \sum_{k=0}^{K-1} A_{i, k} B_{k, j}, \quad 0 \le i < M,\; 0 \le j < N$$

再逐元素加上偏置并截断负值产出最终输出矩阵

$$Y_{i, j} = \max(0, C_{i, j} + D_j)$$

若按字面顺序直译为命令式循环，第一段三重循环按 `i, j, k` 算出整张 $C$ 写入全局内存，第二段双重循环再重读 $C$ 写出 $Y$。当 $M = N = K = 2048$、采用单精度浮点数（每元素 4 字节，单张矩阵占 `16 MiB`）在通用处理器上运行时，这段直译代码的实测吞吐通常不足芯片峰值算力的百分之五。造成数量级性能坍塌的根源来自两处访存失配。第一处是内层循环沿 `k` 递增读取行优先存储的右矩阵 `B[k * N + j]` 时，相邻迭代的地址跨度高达 $2048 \times 4 = 8192$ 字节，每读一个浮点数都要跨过 128 条 64 字节高速缓存行（cache line，见 3.3.1）；在遍历完一整列 $K = 2048$ 个元素前，容量仅 `32 KiB` 至 `48 KiB` 的一级数据缓存早已被反复冲刷，右矩阵读取退化为低级缓存或片外主存访问。第二处是两段独立循环迫使 `16 MiB` 的中间矩阵 $C$ 完整写回片外内存后又被重新读回，白白浪费 `32 MiB` 片外带宽。

在传统手写算子库中，性能工程师会把上述短短六行循环改写为数百行深度耦合的微架构专用代码，包括切分六至九层分块循环、打包右矩阵子块、内嵌特定宽度的单指令多数据汇编并在最内层揉入偏置激活。把“算什么数学公式”与“按什么循环次序去算”缠绕在同一份源码中会带来两项沉重代价，其一是非整除维度下的几十处尾块边界分支极易引入越界或累加错误，其二是每当上游融合进新算子或迁移至配备共享内存与张量核心的异构加速卡时，整套数百行循环都必须推倒重写。

为了解开算法逻辑与硬件映射之间的死结，Jonathan Ragan-Kelley 等人在图像处理编译语言 Halide 中提出了**计算定义与调度策略分离**（decoupling algorithm from schedule）的思想，随后陈天奇等人在深度学习编译器 TVM 中将其扩展至高维张量算子与专用加速器生态[^halide-tvm]。在该范式下，上层计算定义只以纯函数式、无副作用的数学语言声明输出每个坐标由输入哪些坐标经何种运算求得，绝不混入循环顺序、分块大小或线程映射指令；下层调度策略则从自动合成的初始合法循环出发，通过施加一系列语义保持的调度原语变换，将同一份数学声明重塑为面向不同芯片的高性能目标代码。

[^halide-tvm]: 计算与调度分离思想由 Jonathan Ragan-Kelley 等人于 2013 年在论文《Halide, A Language and Compiler for Optimizing Parallelism, Locality, and Recomputation in Image Processing Pipelines》中奠基；Tianqi Chen 等人于 2018 年在论文《TVM, An Automated End-to-End Optimizing Compiler for Deep Learning》中针对深度学习归约算子、片上暂存器与矩阵单元建立了张量表达式与原语调度体系。

在计算定义层，Halide 与早期 TVM 采用**张量表达式**（tensor expression，简称 TE）作为声明式语言。编写张量表达式只需给出输出形状元组与空间坐标映射函数，涉及跨通道求和或求最大值时额外声明具有明确上下界的归约轴（reduction axis）。上述融合子图仅需声明归约轴 $k \in [0, K)$、中间表达式 $C(i, j) = \sum_k A(i, k) \cdot B(k, j)$ 与输出表达式 $Y(i, j) = \max(0, C(i, j) + D(j))$。由于张量表达式禁止对同一坐标重复任意赋值或携带跨坐标可变状态，编译器直接确知空间轴 $i, j$ 上各元素彼此独立且轴 $k$ 满足结合律求和，据此自动生成初始规范循环嵌套。

## 张量程序中间表示、时空隔离块与调度树

随着异构加速硬件向多级片上共享内存、异步拷贝流水与二维矩阵乘累加指令演进，仅在张量表达式背后维护隐式调度配置表的早期设计显露出表达瓶颈。程序员调用调度接口时无法即时查看变换后的真实循环语法树，编译器也只能在最后集中生成代码时才检查多步变换是否冲突，报错滞后且难以表达精细的子块张量化替换。

为此，以 Apache TVM 新一代张量程序中间表示 **TensorIR** 为代表的现代循环级 IR 确立了“显式循环抽象语法树配合时空隔离块契约”的结构化设计[^tensorir-ref]。在 TensorIR 中，中间表示本身就是一棵随时可打印、随时可校验的显式语法树，每一步调度原语都表现为从一棵合法 TensorIR 语法树到另一棵等价语法树的原地改写，整体三层解耦架构如下图所示。

[^tensorir-ref]: TensorIR 由 Siyuan Feng 等人于 2023 年在论文《TensorIR, An Abstraction for Automatic Tensorized Program Optimization》中提出，通过显式包裹计算体并声明精确读写缓冲区子域的时空隔离块（spatial-temporal block），统一支撑了交互式循环调度、增量合法性验证与自动张量化匹配。

![从声明式张量表达式到 TensorIR 显式循环块结构再到多目标硬件调度变体的三层解耦架构。左侧仅声明无副作用的数学语义，中间通过外层循环树与携带显式读写域契约的时空隔离块组织张量程序，右侧施加正交调度原语链在不改动数学定义的前提下派生多核处理器与图形处理器专用循环代码。](fig/compute_schedule_ir.svg){width=94%}

对照上图中间一栏，一棵标准 TensorIR 程序由三类构件嵌套组成。第一类是多维类型化**缓冲区声明**（`Buffer`），除记录形状、数据类型与步长外，还显式标注物理存储作用域（storage scope），如片外全局显存（`global`）、线程块共享内存（`shared`）或线程私有寄存器（`local`）。第二类是**显式循环节点**（`For`），记录循环变量与区间 `[0, extent)`，并携带串行（`serial`）、多核并行（`parallel`）、短向量化（`vectorized`）、定长展开（`unrolled`）或硬件线程轴绑定（`thread_binding`）等执行注解。第三类核心构件是嵌在循环树内部的**时空隔离计算块**（`Block`）。传统循环树让内层算式直接使用外层循环变量寻址，多轮拆分重排后下标会膨胀为复杂的整除取模算式，极难逆向反推访存范围。TensorIR 的 `Block` 在自身头部声明局部的**块迭代元**（block iterators，如 `vi, vj, vk`），显式标注每个迭代元属于彼此独立的数据并行**空间轴**（`spatial`）还是累加**归约轴**（`reduction`），通过块绑定（如 `vi = i_o * 32 + i_i`）关联外层循环变量，并在块签名中显式列出精确的**读写子域契约**（`reads` 与 `writes`）及归约初始化子句（`init`）。

这种“外层调度树加内层隔离块契约”设计带来两项关键工程收益。其一是**毫秒级增量合法性校验**，每次施加原语变换时，编译器只需核对上下游 `Block` 声明的 `writes` 区间是否覆盖下游当前步所需的 `reads` 区间、块迭代元属性是否与并行注解相容，即可当场放行合法变换或拦截错误。其二是**自然形成可回溯的调度树**（schedule tree），从初始 TensorIR 出发，每条调度原语都在搜索空间中派生一个新子节点并完整记录变换轨迹（trace），为后文自动调度器的随机采样与进化变异提供了规整的状态表示。

## 循环拆分、重排、合并与跨阶段计算位置内联

在 TensorIR 的树状骨架上，第一大类正交调度原语专门负责**重塑循环迭代空间的遍历几何轨迹与跨算子缓冲区驻留粒度**，核心包含循环拆分（`split`）、循环重排（`reorder`）、循环合并（`fuse`）、计算位置移动（`compute_at`）以及算子内联（`compute_inline`）。

循环拆分原语 `split(loop, factor)` 将跨度为 $N$ 的循环 $i \in [0, N)$ 按正整数因子 $F$ 等价拆解为外层块循环 $i_o \in [0, \lceil N / F \rceil)$ 与内层偏移循环 $i_i \in [0, F)$，代换坐标 $i = i_o \cdot F + i_i$，并在非整除尾块自动生成守卫条件 $i_o \cdot F + i_i < N$ 拦截越界。单独拆分单轴并不改变元素访问次序，紧接着配合 `reorder(*loops)` 跨维度调换内外层嵌套顺序，便构造出提升缓存局部性的**多级循环分块**（loop tiling）。以前文矩阵乘法为例，对 $i, j, k$ 分别按因子 $B_M, B_N, B_K$ 拆分并调用 `reorder(i_o, j_o, k_o, i_i, k_i, j_i)` 后，访存轨迹与中间缓冲区的变化如下图所示。

![循环分块重排与跨阶段计算位置内联的访存优化机理对比。（a）展示对二维空间轴施加 `split` 与 `reorder` 后，遍历轨迹从反复冲刷缓存行的全宽长步长扫描转变为驻留高速缓存的二维小块局部扫描；（b）展示 `compute_at` 与 `compute_inline` 将原本全尺寸落地片外显存的中间张量压缩为片上微小暂存块并直接代换内联。](fig/loop_primitives.svg){width=94%}

定量核算可见，未分块时每算一个输出元素都要流式扫过 $K$ 个元素，算术强度停留在常数级；分块重排后，只要左子块 $B_M \times B_K$、右子块 $B_K \times B_N$ 与累加块 $B_M \times B_N$ 的总体积装得进一级缓存或片上共享内存，完成 $2 B_M B_N B_K$ 次乘加仅需从片外读取 $(B_M B_K + B_K B_N)$ 个输入元素，算术强度随分块宽度线性跃升，同时最内层 `j_i` 保证了右矩阵与输出矩阵均为步长为 1 的连续访存。与 `split` 互逆的 `fuse(*loops)` 则把相邻多层外层循环（如 `(i_o, j_o)`）压平为单层循环，用于扩大线程池或加速卡一维线程块网格的并发分派粒度。

跨算子带宽削减则由 `compute_at(producer_block, target_loop)` 与 `compute_inline(producer_block)` 共同完成。如上图右侧面板所示，初始状态下生产者须先把整张 $M \times N$ 矩阵 $C$ 写回片外全局显存，消费者才能启动重读。当对消费者做好二维分块并对生产者调用 `compute_at(matmul_block, j_o)` 后，生产者计算块被搬入消费者外层分块循环 `j_o` 内部，每次仅按需算出当前 $B_M \times B_N$ 子块；编译器随即执行存储折叠，将 `16 MiB` 的全局缓冲区 `C[M, N]` 缩减为仅数千字节的片上微块 `C_tile[B_M, B_N]`。对于不含归约轴的纯单射逐元素算子（如偏置相加与激活），调用 `compute_inline` 会把算式直接代换进使用点，彻底消除中间缓冲区及其全部读写。此处选取纯 Python 标准库编写的教学示意实现演示显式循环轴的拆分与重排（完整代码与测试见配套仓库本小节目录下的 `code/tensor_ir_schedule.py` 与 `code/test.py`），如下所示。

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

在 `code/test.py` 的验证中，对非整除尺寸 $M = 13, N = 11, K = 15$ 按因子 `4` 拆分重排为六层循环后，输出与朴素循环最大绝对误差严格为 `0.0`；开启尾声内联后，片外全局写回元素数从 $2 M N = 286$ 降至 $M N = 143$，精确消除了中间矩阵 $C$ 的全部片外往返。

## 硬件并行绑定、向量化、循环展开与归约轴分解

第二大类调度原语专门负责**将不同层级的循环轴映射到目标硬件的多核线程、单指令多数据通道与指令流水线上**，涵盖并行化与线程绑定（`parallel` 与 `bind`）、向量化（`vectorize`）、循环展开（`unroll`）以及归约轴分解（`rfactor`）。

在多核通用处理器后端，对最外层纯空间循环调用 `parallel(loop)` 会生成线程池并发分派代码，让多颗物理核心各自计算互不重叠的输出分块。在图形处理器后端，编译器通过 `bind(loop, thread_axis)` 将外层分块循环绑定至线程块坐标 `blockIdx.y / x`、将内层子块循环绑定至硬件线程坐标 `threadIdx.y / x`（硬件层级见 5.3.1），并配合 `cache_read` 生成全块协同搬运数据至 `shared` 共享内存的加载循环与同步屏障。上述并行绑定仅对无跨迭代写冲突的空间轴直接成立，若将多线程直接绑定在归约轴上而无同步保护则会引发数据竞争。

针对最内层长度为 4、8 或 16 等常量的连续空间循环，`vectorize(inner_loop)` 将标量循环替换为单条单指令多数据（SIMD）宽向量运算与合并访存指令；`unroll(loop)` 则在编译期静态复制定长小循环体以消除循环跳转分支开销，并向指令调度器平铺独立乘加指令以挖掘指令级并行度。在工程实践中，循环展开深度需要严格控制在适度范围内，过度展开既会膨胀核函数体积挤占指令缓存，又会令同时保活的临时变量超出单线程物理寄存器预算而触发寄存器溢出退化。

面对大语言模型单批次自回归解码（见 7.5.1）中的矩阵乘向量运算（GEMV，空间维 $M = 1$ 极小而归约维 $K$ 长达数千），若仅在空间轴上分配并行线程，加速卡绝大多数计算核心都会闲置。此时**归约轴分解原语** `rfactor(reduction_loop, factor_axis)` 通过两步变换释放归约维内部的并行度，先用 `split(k, 32)` 将长归约轴拆分为外层 $k_o$ 与对齐线程束宽度的内层 $k_i$，再调用 `rfactor` 引入片上部分和数组 `C_rf[k_i, i, j]`，将原本单步累加拆解为前后两个计算块。第一阶段中 $k_i$ 被正式转化为互不冲突的数据并行空间轴，32 条硬件线程绑定在 $k_i$ 上并发累加各自的部分和槽位；第二阶段再对长度仅为 32 的 `C_rf` 执行一次片上洗牌或树状短归约写出最终结果。串联 `split -> reorder -> compute_at / compute_inline -> parallel / bind / rfactor -> vectorize -> unroll`，编译器即可在不改动原始数学公式一字一句的前提下完成从朴素循环到高性能并行代码的重塑。

## 循环携带依赖、距离方向向量与不变代码外提

前文原语能在矩阵乘与逐元素激活上自由交换空间轴或并行分派，前提是不同空间坐标之间无读写次序冲突。一旦算子包含跨步状态递推、前缀扫描或原地缓冲区复用，盲目重排或并行就会破坏程序语义。对比两段一维循环即可看清本质，循环 `C[i] = A[i] + B[i]`（$1 \le i < N$）各次迭代读写完全隔离，正序、倒序或多线程并行结果严格一致；而一阶递推循环 `A[i] = A[i - 1] + B[i]` 中第 `i` 步读取的 `A[i - 1]` 正是第 `i - 1` 步刚写出的新值，若强行并行执行，各线程都会读到尚未更新的初始旧值而算出错误结果。

设 $m$ 层嵌套循环的动态迭代实例由整数坐标向量 $\vec{p} = (p_1, \dots, p_m) \in \mathbb{Z}^m$ 标识。对按原程序次序先后执行的两个不同迭代点 $\vec{p} \prec_{\text{lex}} \vec{q}$（字典序严格小于，首个不等分量满足 $p_k < q_k$），只要二者访问同一内存物理地址且至少包含一次写操作，就称存在**循环携带依赖**（loop-carried dependence，与同一次迭代 $\vec{p} = \vec{q}$ 内的循环独立依赖相对）。按先后读写次序，数据依赖分为三类，第一类是先执行的 $\vec{p}$ 写入、后执行的 $\vec{q}$ 读取新值的**先写后读依赖**（read-after-write，简称 RAW，又称真依赖）；第二类是 $\vec{p}$ 先读旧值、$\vec{q}$ 后覆写的**先读后写依赖**（write-after-read，简称 WAR，又称反依赖）；第三类是两次迭代先后覆写同一地址的**写后写依赖**（write-after-write，简称 WAW，又称输出依赖）。反依赖与输出依赖源于存储单元复用，可通过扩展私有临时数组消除，而先写后读真依赖构成了任何等价变换都不可颠倒的先后次序硬约束。

为批量检验多重循环变换的合法性，编译器对每对跨迭代依赖 $(\vec{p}, \vec{q})$ 计算**依赖距离向量**（distance vector）

$$\vec{d} = \vec{q} - \vec{p} = (q_1 - p_1,\; q_2 - p_2,\; \dots,\; q_m - p_m)$$

并将各分量按正负号映射为符号集 $\{<, =, >\}$ 的**依赖方向向量**（direction vector）$\vec{\theta}$，其中 $d_r > 0$ 记为“$<$”，$d_r = 0$ 记为“$=$”，$d_r < 0$ 记为“$>$”。由于源迭代 $\vec{p}$ 在原串行程序中早于 $\vec{q}$ 执行，原始合法依赖的距离向量必定**字典序严格为正**，其首个非零分量 $d_k > 0$（对应方向前缀全为“$=$”且第 $k$ 位为“$<$”），此时称该依赖由第 $k$ 层循环携带。

据此可严格给出两项核心调度合法性定理。第一条是**单层循环并行化判据**，第 $k$ 层循环可无同步直接并行（施加 `parallel` 或 `vectorize`），当且仅当不存在由第 $k$ 层自身携带的依赖（不存在前 $k - 1$ 位全为 `0` 且第 $k$ 位大于 `0` 的距离向量；纯结合律归约由编译器单独识别并生成私有累加或树状归约）。例如 `A[i, j] = A[i - 1, j] + 1` 的距离向量为 $(1, 0)$，依赖由外层 `i` 携带，故外层 `i` 禁止并行，而固定 `i` 后的内层 `j` 不携带依赖，可安全并行或向量化。第二条是**相邻循环交换（`reorder`）合法性判据**，对所有依赖距离向量同步施加坐标置换后，只要新距离向量**全部保持字典序严格为正**，重排即严格保义；具体到交换相邻第 $k$ 与第 $k + 1$ 层，唯一会翻转字典序正负的非法形态是前 $k - 1$ 位全为 `0` 且该两层方向为 `(<, >)` 的反斜向依赖。例如 `A[i, j] = A[i - 1, j + 1] + 1` 的距离向量为 `(1, -1)`，若强行交换 `i, j` 则变为 `(-1, 1)`，导致原本晚执行的 `(1, 1)` 抢在 `(0, 2)` 写入前先读旧值而篡改结果。配套代码中的 `analyze_loop_legality` 实现了这两项判定，如下所示。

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

此外，依赖分析还直接支撑后端代码生成前的**循环不变代码外提**（loop-invariant code motion，简称 LICM）。多层分块后，最内层循环（如 `for k_i`）常包含仅依赖外层变量的基址偏移算式（如 `(i_o * BM + i_i) * K`）或内层期间只读不变的量化缩放系数加载；编译器确认其操作数与内层循环变量无关且窗口内无写冲突后，便将其整体外提至内层循环入口前的寄存器标量中，省去成千上万次重复地址计算。

## 多面体编译模型的几何抽象与工程边界

面对多轴耦合的动态规划或二维空间递推时，仅靠在原坐标轴之间拆分重排往往无法解锁并行性。典型算例是二维波前递推 `A[i, j] = 0.5 * (A[i - 1, j] + A[i, j - 1])`，其依赖结构与几何变换如下图所示。

![二维循环迭代空间的依赖向量形态与多面体仿射倾斜变换机理。（a）展示距离向量为 `(1, -1)` 的反斜向依赖在交换循环后翻转为负距离向量并破坏读写次序；（b）展示同时携带 `(1, 0)` 与 `(0, 1)` 依赖的二维波前网格在原坐标轴上无法直接并行任何一层；（c）展示施加多面体仿射倾斜变换 $t = i + j, p = i$ 后，外层沿逻辑波前时间步推进、内层同列节点无依赖全速并行。](fig/dependence_polyhedral.svg){width=94%}

如面板（b）所示，该循环同时携带 $(1, 0)$ 与 $(0, 1)$ 两条距离向量，无论按 `(i, j)` 还是交换为 `(j, i)`，内外层均被依赖锁死，轴对齐矩形分块也会因边界互等而死锁；唯独沿蓝色虚线反对角线 $i + j = t$（等时间波前）排列的各格点仅读取上一波前 $t - 1$ 的输出，彼此完全独立。为了自动化发掘这类斜向并行与分块变换，编译领域建立了**多面体编译模型**（polyhedral model）[^polyhedral-pluto]。该模型要求循环上下界与数组下标均为外层循环变量和符号常量的仿射线性组合，据此将程序映射为三组高维几何对象，第一是围成动态迭代格点集的**迭代域凸多面体** $\mathcal{D}_S = \{ \vec{i} \in \mathbb{Z}^m \mid A_S \vec{i} + \vec{b}_S \ge \vec{0} \}$，第二是刻画全部冲突读写迭代对 $(\vec{p}, \vec{q})$ 的**依赖多面体** $\mathcal{P}_{S \to T}$，第三是将原坐标映射为新逻辑时空坐标的**仿射调度函数** $\Theta_S(\vec{i}) = T_S \vec{i} + \vec{c}_S$。只要依赖多面体内所有依赖对在新坐标下均满足 $\Theta_T(\vec{q}) \succ_{\text{lex}} \Theta_S(\vec{p})$，仿射变换便严格保持计算语义。

[^polyhedral-pluto]: 多面体编译的实用化算法以 Uday Bondhugula 等人于 2008 年提出的 Pluto 算法（《A Practical Automatic Polyhedral Parallelizer and Locality Optimizer》）为代表，利用法卡斯引理（Farkas Lemma）将跨依赖多面体的合法性与分块通信最小化归约为整数线性规划；循环依赖向量理论详见 Randy Allen 与 Ken Kennedy 著《Optimizing Compilers for Modern Architectures》。

对应面板（c），多面体求解器选取非奇异线性变换实施**循环倾斜**（loop skewing）

$$\begin{bmatrix} t \\ p \end{bmatrix} = \begin{bmatrix} 1 & 1 \\ 1 & 0 \end{bmatrix} \begin{bmatrix} i \\ j \end{bmatrix} = \begin{bmatrix} i + j \\ i \end{bmatrix}$$

原始距离向量 $(1, 0)^T$ 与 $(0, 1)^T$ 左乘该矩阵后变为 $(1, 1)^T$ 与 $(1, 0)^T$，第一维 $\Delta t$ 恒等于 $+1 > 0$，所有跨迭代依赖均由外层时间步 $t$ 承担；在固定 $t$ 的单步内，内层坐标 $p$ 绿框同列各点无任何依赖，可全速并行计算。Pluto 等优化器进一步借助法卡斯引理消除全称量词，把寻找合法且跨块通信量最小的最优超平面组 $T_S$ 转化为**整数线性规划**（integer linear programming，简称 ILP）全局求解。配套代码中的 `run_wavefront_skewed_2d` 演示了倾斜后的波前并行推进，如下所示。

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

尽管多面体模型在代数上高度统一，当今主流深度学习编译器（如 TVM/Ansor、TorchInductor 与 Triton）仍以显式原语调度树配合统计搜索为主力架构，原因在于纯多面体整数规划面临三道工程边界。第一是**高维编译耗时爆炸**，多算子融合加多级缓存切分会令多面体维度升至十余维，傅里叶—莫茨金投影与整数线性规划的最坏指数复杂度极易造成分钟至小时级的编译停滞；第二是**静态仿射下标前提受限**，大模型中的词表查表（`gather` / `scatter`）、块稀疏动态掩码与专家动态路由均属非仿射间接寻址；第三是**线性目标与硬件非线性脱节**，线性规划难以刻画 32 路共享内存存储体冲突、寄存器溢出悬崖及张量核心寄存器片段布局等微架构非线性跳变。因此现代编译器通常将多面体边界消元与依赖检验沉淀于底层合法性校验器中，而将上层性能寻优交给学习式自动调优机制。

## 调度空间组合爆炸与基于模板的自动调优

回到 7.3.1 确立的“手工规则还是自动搜索”分析横轴，在张量程序层，确定性手工启发式规则全面遭遇了**调度空间的组合爆炸墙**。即便是 $1024 \times 1024 \times 1024$ 的标准三维矩阵乘法，映射到图形处理器网格线程块、虚拟线程寄存器块、共享内存加载条带与最内层展开步四级层次时，三维切分因子组合就有上万种；再乘以循环排列次序、向量化加载宽度、流水级数与展开深度，单算子单形状的合法候选程序便高达 $10^6$ 至 $10^8$ 量级。况且最优参数随张量长宽比与硬件代际剧烈漂移，在方阵上满载的 `128 x 128 x 32` 大分块一旦用于瘦矩阵 $32 \times 4096 \times 1024$ 就会因线程块不足令九成计算核闲置。为攻克这一难题，社区发展出两代学习式自动寻优架构，闭环对比如下图所示。

![两代学习式张量程序自动寻优架构的闭环对比。（a）第一代基于人工调度模板的自动调优（AutoTVM）依赖专家手写骨架暴露离散参数旋钮，借助梯度提升决策树代价模型与模拟退火快速初筛后再送入目标真机隔离实测并增量更新模型；（b）第二代无模板自动调度（Ansor 与 MetaSchedule）免除手写模板，直接由静态结构规则从融合子图派生高层草图，经随机标注与原语变换轨迹进化变异搜索更广阔的跨算子融合空间。](fig/autotune_evolution.svg){width=94%}

如上半泳道（a）所示，以 **AutoTVM** 为代表的第一代架构采用**基于专家参数化调度模板的自动调优**（template-based auto-tuning）[^autotvm-ref]。编译器专家为每类核心算子手写固定宏观调度骨架，将切分因子、重排顺序与展开步长声明为可调旋钮（如 `cfg.define_split` 与 `cfg.define_knob`），张成百万至千万级离散参数空间。若将千万候选逐一编译上卡实测（每次约 `1` 秒）需耗时数月，AutoTVM 因而在搜索器与物理硬件之间引入了毫秒级推理的**机器学习代理代价模型**（learned surrogate cost model）。编译器从变换后的底层循环语法树中提取各层算术运算计数、工作集触达字节数、访存步长与复用距离、线程并发度等结构特征，输入搭配成对排序损失（rank loss）训练的**梯度提升决策树**（gradient boosted decision tree，简称 GBDT）预测相对吞吐高低。排序损失聚焦挑出排名前列的优胜者而免受不同算子计算量跨度干扰，且梯度提升决策树在数百样本的小数据冷启动下数秒即可重训完毕，每秒可评估上万个候选配置。

[^autotvm-ref]: 基于统计代价模型与模拟退火的模板调优框架 AutoTVM 由 Tianqi Chen、Lianmin Zheng 等人于 2018 年在《Learning to Optimize Tensor Programs》（NeurIPS 2018）中提出；无模板草图派生与变换轨迹进化自动调度器 Ansor 由 Lianmin Zheng 等人于 2020 年在《Ansor, Generating High-Performance Tensor Programs for Deep Learning》（OSDI 2020）中提出，后续与 TensorIR 融合为 MetaSchedule 框架。

在每一轮寻优中，搜索器启动多条并行**模拟退火**（simulated annealing，简称 SA）链在旋钮空间游走，每次随机扰动单个旋钮并查询代价模型评分差 $\Delta E$，升温跳出局部陷阱、降温收敛挑出每轮前 $B$（如 `64`）个高分候选。唯有这数十个精选候选才被交叉编译送上锁定频率、清空缓存并充分预热的目标加速卡隔离实测真实耗时，实测记录随即回填调优日志库并在线增量重训梯度提升决策树。经历 10 至 20 轮闭环（累计真机实测约 `500` 至 `1000` 次，耗时十余分钟）即可收敛并导出静态 JSON 配置供部署零搜索加载。配套代码中的 `estimate_tiled_matmul_score` 与 `simulated_annealing_autotune` 演示了这一片上容量硬约束评分与模拟退火搜索机制，如下所示。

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

在 `code/test.py` 的验证中，面对 $512 \times 512 \times 512$ 半精度矩阵乘与 `64 KiB` 片上缓存上限，超限大块 `256 x 256 x 128` 被判零分剔除，瘦小块 `4 x 4 x 4` 评分仅 `1.795`；在 `256` 组四维旋钮候选空间中，模拟退火仅评估 `28` 次（占全空间约 $10.9\%$）便命中全局最优配置 `128 x 128 x 64`（展开因子 4，评分 `81.1236`），吞吐评分较瘦小分块提升逾 45 倍。

## 无模板自动调度器与变换轨迹演化搜索

基于模板的调优器在迈向整网任意融合子图时遭遇了两项结构性瓶颈，一是 7.3.3 自动算子融合会涌现大量新型复合子图拓扑，人工逐一补写专用模板难以为继；二是人工模板提前钉死了哪些算子内联、挂在哪层缓存下等宏观骨架，限制了跨算子联合分块的搜索上限。为此，以 **Ansor** 与 **MetaSchedule** 为代表的第二代**无模板自动调度器**（template-free auto-scheduler）将搜索机制升级为前图下半泳道（b）所示的三步分层架构。

第一步是**高层结构草图生成**（sketch generation）。编译器直接分析融合子图各 `Block` 的空间与归约属性及依赖边，依靠与具体算子无关的通用静态派生规则（例如对密集重用归约块自动展开面向多级缓存的 `SSRSRS` 空间—归约交替分块草图并插入共享内存暂存块，对单射逐元素块标记可内联，对小归约节点枚举不同挂载深度），在数毫秒内自动派生出 2 至 10 个宏观循环骨架草图。

第二步是**随机采样标注与原语变换轨迹进化搜索**（random annotation and evolutionary trace search）。调度器在抽象草图上随机采样切分因子、线程绑定与内联位置，填入数千份通过 TensorIR 块契约校验的完备循环程序，每份程序均编码为一条可重放的**调度原语变换轨迹**（transformation trace）。随后进化搜索引擎在梯度提升决策树代价模型引导下对优胜轨迹实施多代交叉与定向变异，既微调整数切分比例，又直接变异跨算子 `compute_inline` 开关或上下移动 `compute_at` 挂载层，自主搜出深层跨算子融合方案。MetaSchedule 进一步通过概率变换原语（如 `SamplePerfectTile`）统一了全自动派生与专家局部定制，允许硬件专家按需注入十几行面向特定硬件单元的概率约束规则并接入同一进化引擎。

第三步是**面向整图端到端延迟的全局预算动态调度**（gradient-based task scheduling）。整网编译常包含数十个子图任务，平均平摊测速预算会在占比极小的细碎子图上浪费算力。Ansor 外层调度器实时追踪各子图调用频次 $w_i$ 与当前最优延迟 $t_i$，按整网总延迟预期下降梯度 $|\Delta (\sum_i w_i t_i)|$ 动态将下一轮真机测速配额优先倾斜给调用频繁且性能仍在攀升的瓶颈子图，使整网端到端延迟快速收敛。

在完成张量程序层的循环分块与自动调度之后，还有一道通往现代 AI 芯片峰值算力的关键鸿沟有待跨越。面对占据加速卡九成算力的二维或三维粗粒度专用矩阵硬件（如图形处理器的张量核心 Tensor Core 与达芬奇架构的立方体矩阵单元 Cube Unit），仅靠标量乘加与一维短向量化仍无法唤醒它们。如何将分块后的最内层小矩阵循环整体匹配替换为单条硬件矩阵指令（张量化），如何在更贴近硬件的块与线程层中间表示（如 Triton 的 TTIR 与 TTGIR）中编排寄存器片段与无冲突共享内存，以及工业编译栈如何在自动代码生成与调用成熟厂商算子库之间做出权衡，正是下一小节 7.3.5 即将展开的主题。

## 本节核心问题参考解答

对应开篇学习目标中的四组核心问题，下面给出简明参考解答，供学完本小节后对照自检。

关于计算与调度分离的价值以及 TensorIR 时空隔离块的作用，将数学公式与特定缓存分块、向量化和线程同步硬编码在同一段命令式循环中，极易在非整除边界出错且跨融合拓扑与跨硬件移植时须推倒重写。计算与调度分离令上层张量表达式仅以无副作用纯函数声明“算什么”，将“按何种循环次序与存储层级去算”解耦为下层正交调度原语链。TensorIR 引入时空隔离块 `Block`，通过局部块迭代元及头部显式声明的 `reads` 与 `writes` 读写子域契约隔离外层调度循环与内层算式，使每步原语变换均可完成毫秒级增量合法性校验，并将变换序列组织为可回溯、可演化的调度树。

关于核心循环调度原语的作用机理与访存削减效果，`split` 配合跨维 `reorder` 将冲刷缓存的全宽扫描重塑为驻留片上缓存的多维小块遍历，令输入元素在块内被复用 $B$ 次、算术强度随块宽线性提升并保持最内层连续访存。`compute_at` 将生产者移入消费者外层分块循环按需计算子块，配合存储折叠把占满 $M \times N$ 片外显存的全局中间张量压缩为片上微块；`compute_inline` 将纯单射逐元素表达式直接代换进使用点，彻底消除中间缓冲区及其片外读写。当空间维极小而归约维极长时，拆分归约轴后调用 `rfactor` 引入片上部分和数组，把内层归约子轴转化为数据并行空间轴供多线程并发累加，再经短归约汇总释放深层并行度。

关于循环依赖的距离方向向量判据、多面体倾斜变换与工程边界，对先后访问同一地址且含写操作的迭代对 $\vec{p} \prec_{\text{lex}} \vec{q}$，原程序距离向量 $\vec{d} = \vec{q} - \vec{p}$ 必定字典序严格为正。第 $k$ 层循环可无同步直接并行，当且仅当不存在前 $k - 1$ 位全为 `0` 且第 $k$ 位大于 `0` 的携带依赖；交换相邻第 $k$ 与 $k + 1$ 层合法，当且仅当置换后所有距离向量仍保持字典序为正（不存在前 $k - 1$ 位为 `=` 且该两层为 `(<, >)` 的反斜向依赖）。面对同时携带 `(1, 0)` 与 `(0, 1)` 依赖的二维波前网格，多面体模型施加仿射倾斜变换 $t = i + j, p = i$ 使新距离首维 $\Delta t = 1 > 0$，在每个时间步 $t$ 内解锁内层 $p$ 的全并行。纯多面体整数规划在现代 AI 编译中受制于高维融合下的指数级求解耗时、非仿射动态间接寻址失效以及线性目标难以刻画存储体冲突和张量核心布局等微架构非线性效应。

关于两代学习式自动寻优架构的闭环对比与真机协同原因，多级分块、排列与展开组合出千万级候选且硬件效应高度非线性，手工调优与固定公式均难胜任。第一代模板调优（AutoTVM）依赖专家手写骨架暴露参数旋钮，提取底层循环静态特征训练配排序损失的梯度提升决策树作为毫秒级代理代价模型，经模拟退火初筛少量候选送上隔离真机实测并回填重训，但受限于新融合子图须重写模板且骨架固定。第二代无模板自动调度（Ansor 与 MetaSchedule）由静态结构规则从任意融合子图自动派生高层草图，随机采样标注生成完备原语变换轨迹，靠交叉变异同时探索跨算子内联落点与分块参数，并按端到端延迟下降梯度将真机测速预算动态倾斜给整网瓶颈子图。

## 参考来源

- Jonathan Ragan-Kelley 等，Halide, A Language and Compiler for Optimizing Parallelism, Locality, and Recomputation in Image Processing Pipelines，《Proceedings of the 34th ACM SIGPLAN Conference on Programming Language Design and Implementation》（PLDI，2013 年），计算定义与调度策略解耦范式及局部性与并行性权衡
- Tianqi Chen 等，TVM, An Automated End-to-End Optimizing Compiler for Deep Learning，《Proceedings of the 13th USENIX Symposium on Operating Systems Design and Implementation》（OSDI，2018 年），面向异构加速器的张量表达式、循环调度原语体系（含 `rfactor` 与线程绑定）及端到端编译架构
- Tianqi Chen、Lianmin Zheng 等，Learning to Optimize Tensor Programs，《Advances in Neural Information Processing Systems》（NeurIPS，2018 年），AutoTVM 参数化调度模板、循环语法树特征提取、排序统计代价模型与并行模拟退火调优闭环
- Lianmin Zheng 等，Ansor, Generating High-Performance Tensor Programs for Deep Learning，《Proceedings of the 14th USENIX Symposium on Operating Systems Design and Implementation》（OSDI，2020 年），无模板高层草图派生、随机标注与原语变换轨迹进化搜索及多子图预算全局调度算法
- Siyuan Feng 等，TensorIR, An Abstraction for Automatic Tensorized Program Optimization，《Proceedings of the 28th ACM International Conference on Architectural Support for Programming Languages and Operating Systems》（ASPLOS，2023 年），显式循环树与携带读写域契约的时空隔离块（`Block`）中间表示及增量合法性验证
- Uday Bondhugula 等，A Practical Automatic Polyhedral Parallelizer and Locality Optimizer，《Proceedings of the 29th ACM SIGPLAN Conference on Programming Language Design and Implementation》（PLDI，2008 年），以及 Randy Allen 与 Ken Kennedy 著《Optimizing Compilers for Modern Architectures》，循环依赖距离与方向向量判定定理及 Pluto 多面体仿射倾斜与分块整数线性规划算法
- 陈天奇等公开课程《Machine Learning Compilation》（MLC.ai），张量程序抽象、TensorIR 交互式循环变换轨迹与 MetaSchedule 概率自动调度教学讲义
