# 块与线程层中间表示与后端代码生成

经过 7.3.2 的计算图捕获与代数改写、7.3.3 的算子融合与显存复用规划，以及 7.3.4 的循环分块与自动调优，AI 编译器已将高层神经网络计算图转化为结构规整的多重嵌套循环张量程序。然而，从单线程视角的标量循环嵌套到在 5.3.1 图形处理器（graphics processing unit，简称 GPU）或 7.1.1 至 7.1.5 专用 AI 加速器上逼近物理峰值算力，仍横亘着最后一道体系结构映射鸿沟。现代加速芯片将主力算力集中于需要整个线程束（warp）数十条硬件线程协同馈送二维分块的专用矩阵单元（如 5.3.3 的 NVIDIA 张量核心 Tensor Core，或 7.1.4 昇腾达芬奇架构的立方体矩阵单元 Cube Unit），其片上高速静态随机存取存储器（static random-access memory，简称 SRAM）又被划分为由软件显式编排地址的共享内存（shared memory）、局部暂存器与寄存器片段。要在这一物理层跑出高吞吐，生成代码必须同时完成四项超越传统单线程循环抽象的底层工作，包括发射跨线程协作的矩阵乘累加（matrix multiply-accumulate，简称 MMA）指令、通过片上地址按位异或混洗消除 5.3.2 与 5.3.3 分析的共享内存多路存储体冲突（bank conflict）、驱动异步直接内存访问（direct memory access，简称 DMA）引擎重叠搬运并自动注入同步屏障，以及在单线程存活寄存器配额与并发线程束占用率之间取得定量平衡。传统标量或一维单指令多数据（single instruction, multiple data，简称 SIMD）编译器无法从三重标量循环中凭空合成这套协作机制，现代 AI 编译器因而引入专门的块级与线程布局级中间表示，在保持上层分块编程简洁性的同时自动推导分布式内存排布、合成硬件同步屏障与内联原语，并在全栈层面与成熟厂商高性能算子库协同分派。

## 张量化指令匹配与片上专用存储域下降

在 7.3.4 中，循环调度器通过对三重矩阵乘循环施加多级分块（tiling）与循环轴重排，将大尺寸矩阵乘法切分为外层网格遍历循环与最内层固定尺寸的微块（micro-tile）乘加循环。如果目标设备是一颗仅配备一维向量寄存器的通用中央处理器（central processing unit，简称 CPU），后端只需沿最内层连续内存轴做常规一维向量化，即可产出高吞吐向量指令。

当目标硬件切换为配备张量核心的 GPU 或配备脉动阵列与立方体矩阵单元的专用 AI 加速器（见 7.1.2、7.1.4 与 7.1.5）时，一维向量化立即遭遇维度抽象错位。专用矩阵计算单元以二维乃至三维小张量块作为单条硬件指令的原子操作数，例如单条半精度矩阵乘累加指令 `mma.sync` 可在一个线程束执行周期束内一次性消费一块 $16 \times 16$ 的左输入矩阵片段与一块 $16 \times 16$ 的右输入矩阵片段，原位累加进一块 $16 \times 16$ 的累加器寄存器片段，等价完成 $16 \times 16 \times 16$ 共 4096 次标量乘加运算。在 5.3.2 所述的单指令多线程（single instruction, multiple threads，简称 SIMT）执行模型中，这几百个输入与累加元素分散驻留在同一线程束 32 条物理线程各自的私有寄存器内，或者存放在独立编址的片上矩阵缓冲区中，仅检查最内层单轴连续性的传统向量化器无法跨越三重循环维度拼装出二维协作矩阵指令。

为了在保持高层数学定义与硬件解耦的前提下调用底层矩阵单元，以 TVM 为代表的张量编译器提出了张量化（tensorization，亦称硬件内联原语匹配 intrinsic matching）机制[^735-chen-2018]。张量化把目标硬件矩阵指令的代数语义与存储约束形式化声明为一棵小规模参考循环子树；当 7.3.4 的拆分与重排原语将最内层循环切分为吻合硬件规格的微块尺寸后，后端在抽象语法树（abstract syntax tree，简称 AST）或低层循环中间表示上执行子树同构核验，将整棵最内层三重标量循环一次性替换为单条硬件矩阵原语调用。内层微块循环子树经四项结构核验替换为硬件矩阵原语的过程如下图所示。

[^735-chen-2018]: 张量化原语匹配与显式片上存储改写机制由陈天奇等人在 2018 年操作系统设计与实现研讨会（OSDI）论文《TVM: An Automated End-to-End Optimizing Compiler for Deep Learning》中提出，通过声明式硬件原语规约将循环调度的后端映射推广至多维矩阵加速指令。

![编译器定位分块后的最内层微块循环子树，依次核验微块尺寸、仿射归约语义、片上存储域与物理行步长对齐约束，通过后整体替换为单条硬件矩阵指令。](fig/tensorize_ast_match.svg){width=92%}

如上图中间模块所示，一次合法的张量化替换须依次通过四项静态结构核验。第一项是微块迭代域尺寸核验，硬件后端在目标规约库中登记原语要求的三维跨度（如 `(16, 16, 16)`），匹配器检查待替换最内层三重循环各轴跨度是否严格相等。第二项是仿射下标与归约代数核验，验证循环体内读写下标是否为关于内层循环变量的线性仿射映射且无跨通道写冲突，并确认归约轴更新符合结合律乘加语义。第三项是物理存储作用域核验，现代矩阵单元通常不能直接从片外高带宽显存（high bandwidth memory，简称 HBM）取数运算，规约限定输入缓冲区必须位于片上共享内存域或专用矩阵暂存域，累加器位于寄存器片段域。第四项是物理行步长（leading stride）对齐核验，例如半精度下要求二维缓冲区行步长必须是 8 个元素（即 16 字节）的整数倍。任一条件失配时，匹配器立即拦截替换并报告失配原因，防止产出触发总线对齐异常的非法指令。

下方的 `match_and_tensorize` 函数刻画了后端对内层循环子树执行四项规约核验并统计原语调用次数的过程，`execute_tensorized_gemm` 函数则演示了改写后的外层分块循环如何以 $16 \times 16 \times 16$ 微块为单位驱动片上累加器片段完成矩阵乘法，并保持与标量三重循环严格一致的数值结果。

```python
def match_and_tensorize(loop_desc, spec):
    """校验最内层三重循环子树是否满足硬件矩阵原语规约并生成张量化改写计划。"""
    if loop_desc["inner_tile"] != spec["tile"]:
        return {"matched": False, "intrinsic": None, "num_calls": 0, "reason": "tile_mismatch"}
    if loop_desc["reduce_op"] != "fma" or not loop_desc["affine_axes"]:
        return {"matched": False, "intrinsic": None, "num_calls": 0, "reason": "pattern_mismatch"}
    if loop_desc["scope"] != spec["scope"]:
        return {"matched": False, "intrinsic": None, "num_calls": 0, "reason": "scope_mismatch"}
    if (loop_desc["stride_a"] % spec["align"] != 0) or (loop_desc["stride_b"] % spec["align"] != 0):
        return {"matched": False, "intrinsic": None, "num_calls": 0, "reason": "unaligned_stride"}
    tm, tn, tk = spec["tile"]
    M, N, K = loop_desc["problem_size"]
    calls = (M // tm) * (N // tn) * (K // tk)
    return {"matched": True, "intrinsic": spec["name"], "num_calls": calls, "reason": "ok"}


def execute_tensorized_gemm(a_mat, b_mat, M, N, K, tm=16, tn=16, tk=16):
    """模拟张量化改写后的外层分块循环按微块尺寸调用硬件矩阵乘累加原语。"""
    c_mat = [[0.0 for _ in range(N)] for _ in range(M)]
    intrinsic_calls = 0
    for m0 in range(0, M, tm):
        for n0 in range(0, N, tn):
            # 片上累加寄存器片段初始化为零
            frag_c = [[0.0 for _ in range(tn)] for _ in range(tm)]
            for k0 in range(0, K, tk):
                intrinsic_calls += 1
                for mi in range(tm):
                    for ni in range(tn):
                        frag_c[mi][ni] += sum(
                            a_mat[m0 + mi][k0 + ki] * b_mat[k0 + ki][n0 + ni]
                            for ki in range(tk)
                        )
            for mi in range(tm):
                for ni in range(tn):
                    c_mat[m0 + mi][n0 + ni] = frag_c[mi][ni]
    return c_mat, intrinsic_calls
```

对于规模为 $64 \times 48 \times 32$ 的半精度矩阵乘，当内层微块切分为 $16 \times 16 \times 16$、输入提升至 `"shared"` 域且行步长分别为 32 与 48（均整除 8）时，原本 98304 次标量乘加迭代被压缩为 $(64 / 16) \times (48 / 16) \times (32 / 16) = 24$ 次硬件矩阵原语调用；若行步长变为非对齐的 50 或存储域仍为 `"global"`，核验器立即返回 `"unaligned_stride"` 或 `"scope_mismatch"` 予以拦截。

单靠替换内层计算指令尚不足以维持矩阵单元连续运转，后端还须配套完成片上专用存储域分配、异步 DMA 搬运生成与硬件同步屏障注入，其数据通路如下图所示。

![编译器后端将片外到片上的分块拷贝下降为硬件异步搬运指令，并依据跨迭代读写依赖自动在矩阵单元消费前注入同步等待屏障。](fig/dma_barrier_pipeline.svg){width=92%}

不同于拥有硬件透明缓存的通用 CPU，GPU 与专用 AI 加速器将片上高速 SRAM 暴露为受软件显式寻址的独立存储域，如 GPU 的共享内存与寄存器片段，或 7.1.4 达芬奇架构中彼此隔离的 L1 缓冲区、L0A 左矩阵缓冲区、L0B 右矩阵缓冲区与 L0C 累加器。后端存储改写遍（storage rewrite pass）按存储作用域标签静态规划物理片上偏移，并按生命周期复用无重叠分块的片上空间。

紧接着，访存下降遍将从片外 HBM 向片上 SRAM 装载分块的拷贝循环映射为由独立搬运硬件后台执行的异步 DMA 原语，代表机制包括现代 GPU 的异步拷贝指令 `cp.async`、张量内存加速器（Tensor Memory Accelerator，简称 TMA）多维块传输指令（详见 5.3.3），以及达芬奇架构的内存传输引擎（memory transfer engine，简称 MTE）队列指令。由于异步传输与矩阵计算并发推进，缺少同步会导致矩阵单元提前读取未写完分块的写后读冒险，或下一轮 DMA 提前覆盖上一轮在用分块的读后写冒险。编译器通过跨迭代读写依赖分析自动计算最小同步集合，在异步搬运发起后与矩阵原语消费前精准注入等待屏障（如 GPU 的 `cp.async.wait_group` 与 `bar.sync`，或达芬奇架构的跨管道标志 `set_flag` 与 `wait_flag`），在确保内存序正确的同时避免人工漏加或冗余同步。

## 块与线程层中间表示及连续向量化推导

面向 GPU 生成融合核函数时，若直接从循环级张量程序一步跨入单线程标量视角的低层虚拟机中间表示（low-level virtual machine intermediate representation，简称 LLVM IR），二维分块的轴向连续性、片上共享内存与 32 路存储体的映射相位以及线程束间的协作划分都会被打散在线程下标求余算术中。承接 7.3.1 的多层中间表示（multi-level intermediate representation，简称 MLIR）渐进下降原则，现代块级编译后端（以作为 PyTorch 2 默认 GPU 代码生成层的 Triton 编译栈为代表[^735-tillet-2019]）设立了块级方言与设备线程布局方言，逐级具象化并行执行细节。

[^735-tillet-2019]: 面向分块神经网络计算的块级中间表示与下降架构由 Philippe Tillet 等人在 2019 年机器学习与编程语言研讨会（MAPL）论文《Triton: An Intermediate Language and Compiler for Tiled Neural Network Computations》中提出，后演进为基于 MLIR 的 TTIR 与 TTGIR 方言体系。

在此厘清本小节与 7.4.5 的分工。7.4.5 将站在核函数开发者视角讲解块级单程序多数据核函数编写与超参数调优；本小节则聚焦编译器内部，剖析块级中间表示如何自动推导出线程级寄存器排布、无冲突共享内存混洗与宽向量化访存指令。从块级方言直达目标架构指令的四级下降链条与核心改写遍如下图所示。

![从块级方言 TTIR 经线程布局方言 TTGIR、LLVM IR 直至目标架构指令的四级下降管线，右侧对应分布式布局混洗、对齐格推导与指令寄存器分配三项后端核心遍。](fig/ttir_ttgir_lowering.svg){width=92%}

沿上图左列自顶向下观察，第一层是以 Triton 中间表示（Triton intermediate representation，简称 TTIR）为代表的块级方言。在 TTIR 的静态单赋值（static single assignment，简称 SSA，即每个中间变量仅被定义赋值一次）数据流图中，基本运算值直接是二次幂形状的多维张量块（如 `tensor<128x64xf16>`）与块指针张量，完全不暴露物理线程束或线程通道（lane），编译器在此执行与芯片微架构无关的死代码消除、广播对齐与块级代数化简。

第二层下降至以 Triton GPU 中间表示（Triton GPU intermediate representation，简称 TTGIR）为代表的设备线程布局方言。TTGIR 保持块算子语义不变，但在每个块张量类型上显式挂载分布式内存布局属性，规定块内每个坐标点由哪一个线程束、哪一条线程通道及哪一个寄存器槽位持有，常见布局涵盖面向全局合并访存的阻塞连续布局（`blocked` layout）、对齐张量核心输入输出寄存器分布的矩阵片段布局（`mma` layout）以及共享内存暂存布局。

在 TTGIR 层，编译器自动完成两项关键硬件适配。其一是布局传播与冗余转换消去遍，对上下游兼容的逐元素运算直接贯通寄存器排布，仅在全局 `blocked` 加载排布与张量核心 `mma` 交错片段排布互不兼容的边界处按需插入共享内存转存节点。其二是自动合成消除存储体冲突的共享内存按位异或混洗（XOR swizzling）。如 5.3.2 与 5.3.3 所述，GPU 共享内存由 32 个 4 字节宽存储体（bank）组成，按朴素行主序写入分块再按矩阵片段跨行读取时，同一线程束内的多条线程极易落入同一存储体不同行，触发多路串行冲突。TTGIR 根据分块列宽与元素位宽自动推导出混洗相位，将逻辑列号与行号高位按位异或后再生成物理偏移，在不增加片上内存消耗的前提下令读写双向均散列至 32 个不同存储体。

第三层与第四层分别下降至 LLVM IR 与目标架构指令集，包括 NVIDIA 并行线程执行虚拟指令集（Parallel Thread Execution，简称 PTX，再由汇编器 `ptxas` 生成物理流式汇编机器码 streaming assembler，简称 SASS）或 AMD 图形核心下一代指令集（AMD Graphics Core Next，简称 AMDGCN）。多维块张量在此拆解为线程私有标量与短向量寄存器，不同存储域映射为带地址空间编号的指针（如 NVPTX 中全局显存为 `addrspace(1)`、共享内存为 `addrspace(3)`），块内归约与矩阵乘分别下降为线程束洗牌指令（warp shuffle）与内联汇编原语。

在下降管线中，决定片外带宽利用率的首要分析是轴向连续性与整除对齐格推导（axis contiguity and divisibility lattice analysis）。在现代 GPU 上，单线程逐次发射 2 字节半精度标量读取会迅速令指令发射与内存事务队列饱和；唯有静态证明单线程连续负责的 8 个半精度元素在显存中严格相邻（内轴步长为 1）且起始地址恒为 16 字节（128 位）整数倍时，后端才能把 8 次读取合并为单条 128 位宽向量加载指令（如 `ld.global.v4.b32`）。

由于核函数地址常由动态传入的行步长 `row_stride`、程序块编号乘分块尺寸及循环偏移相加而成，编译器在 TTIR 到 TTGIR 期间运行前向数据流抽象解释，为每个整数与指针值维护“最大二次幂整除因子”（divisibility）与“连续步长元素长度”（contiguity）两项格属性。当前端守卫条件（7.3.2）保证起始元素偏移 `base_offset` 与行步长 `row_stride` 均可被 8 整除、分块列宽 `block_cols` 可被 8 整除且内轴步长为 1 时，编译器沿加法与乘法整除保持律即可严格证明任意第 $r$ 行首地址 `base_offset + r * row_stride` 恒满足 8 元素（16 字节）对齐，安全合成 8 元素宽向量加载；若某次张量切片令 `base_offset` 变为 68（仅整除 4）或内轴步长变为 2，推导器自动降级为 4 元素加载或标量 1，杜绝硬件对齐故障。下方的 `infer_vector_width` 函数给出了这一静态格推导逻辑。

```python
def infer_vector_width(base_offset, row_stride, inner_stride, block_cols, max_vec=8):
    """基于指针基址对齐度、行步长对齐度与内轴连续性静态推导最大合法向量化宽度。"""
    if inner_stride != 1:
        return 1
    base_align = greatest_pow2_divisor(base_offset, max_vec)
    stride_align = greatest_pow2_divisor(row_stride, max_vec)
    tile_align = greatest_pow2_divisor(block_cols, max_vec)
    return min(max_vec, base_align, stride_align, tile_align)
```

## 多级加载前置预取流水与物理寄存器配额权衡

即便合成了 128 位宽向量指令并消除了共享内存冲突，单次片外 HBM 读取仍需经历 300 至 500 个核心时钟周期的往返延迟。若在每轮 $K$ 维归约循环内串行执行“发出加载、停顿等待到达、执行矩阵乘”，矩阵单元绝大部分周期都将空等显存数据。

为此，TTGIR 后端实施结合定长循环展开的软件加载前置预取流水遍（software pipelining and load hoisting），在片上共享内存开辟 $S$ 槽环形缓冲区（ring buffer），将未来访存请求提早 $S - 1$ 拍非阻塞发出。多级预取流水的三阶段时间轴，以及流水级数 $S$ 对单线程存活寄存器与并发占用率的定量影响如下图所示。

![上方为编译器合成的多级软件加载前置环形流水线，下方展示预取级数从 2 级增至 7 级时单线程存活寄存器上升、驻留线程束占用率下降直至触发寄存器溢出的定量变化。](fig/prefetch_occupancy_tradeoff.svg){width=92%}

如上图上层所示，编译器将归约循环自动重构为三段流水。进入主循环前的序言预取阶段（prologue）连续提前发出前 $S - 1$ 步异步全局拷贝，填入环形缓冲第 0 至第 $S - 2$ 号槽位；进入稳态主循环（steady-state loop）的第 $t$ 步时，线程块仅等待最早的第 $t \bmod S$ 号槽位就绪并加载进寄存器驱动矩阵乘累加，同时后台提前发出第 $t + S - 1$ 步异步加载填入空闲槽位；最后在循环尾声（epilogue）排空剩余的 $S - 1$ 批片上分块，将漫长的片外访存延迟隐藏在连续的矩阵乘算术周期之下。

然而在底层寄存器分配阶段，流水级数 $S$ 与展开度数并非越深越快，过高的单线程指令级并行（instruction-level parallelism，简称 ILP）会直接挤占硬件的线程级并行（thread-level parallelism，简称 TLP）。在 5.3.1 与 5.3.2 所述的 GPU 微架构中，每颗流式多处理器（streaming multiprocessor，简称 SM）的物理寄存器堆总容量严格固定（主流架构单 SM 配备 65536 个 32 位寄存器，每束 32 条线程，单 SM 最多并发驻留 64 束，且单线程受指令编码限制最多寻址 255 个寄存器）。预取每加深一级，单线程同一时刻必须保活（live）的在途指针、掩码与预取寄存器片段便随之递增。

上图下层的定量账本揭示了两级性能退化效应。设累加器与控制基础开销为 64 个寄存器，每加深一级预取新增 32 个存活寄存器。在 $S = 2$ 级浅流水下，单线程存活 $64 + 32 \times 2 = 128$ 个寄存器，单束耗用 4096 个寄存器，单 SM 可同时驻留 $65536 / 4096 = 16$ 束，驻留占用率（occupancy）为 $16 / 64 = 25.0\%$。加深至 $S = 4$ 级时，单线程存活升至 192 个寄存器，单束耗用 6144 个寄存器，单 SM 驻留上限跌至 $\lfloor 65536 / 6144 \rfloor = 10$ 束，占用率降至约 $15.6\%$，压缩了硬件调度器切换就绪线程束掩盖短延迟的空间。一旦过度加深至 $S = 7$ 级，单线程存活需求达 $64 + 32 \times 7 = 288$ 个，突破单线程 255 个物理寄存器的硬件上限，触发严重的寄存器溢出（register spilling），底层汇编器被迫将超出的 33 个高频存活变量换出，在内层循环中反复读写物理上落回慢速显存层次的线程局部内存（local memory），造成吞吐大幅滑坡。下方的 `estimate_warp_occupancy` 函数刻画了这一制约关系。

```python
def estimate_warp_occupancy(base_regs, regs_per_stage, num_stages,
                            sm_total_regs=65536, warp_size=32, max_warps=64, max_thread_regs=255):
    """估算多级加载前置预取下的单线程存活寄存器数、溢出量与流式多处理器占用率。"""
    live_regs = base_regs + regs_per_stage * num_stages
    spilled_regs = max(0, live_regs - max_thread_regs)
    alloc_regs = min(live_regs, max_thread_regs)
    warps_by_reg = sm_total_regs // (alloc_regs * warp_size)
    active_warps = max(1, min(max_warps, warps_by_reg))
    return {
        "live_regs": live_regs,
        "spilled_regs": spilled_regs,
        "active_warps": active_warps,
        "occupancy": round(active_warps / max_warps, 4),
    }
```

现代编译后端因此将零寄存器溢出作为硬性底线，结合局部指令重调度缩短加载到消费的寄存器存活窗口，并在 $S \in \{2, 3, 4\}$ 与不同 `num_warps` 配置间协同自动寻优。

## 算子集收编、前反向联合划分与厂商库择优分派

将视野从单个核函数拉回端到端深度学习编译栈，现代框架编译器还须解决两项全局架构矛盾，即如何以可控成本让逾两千种框架算子适配多芯片后端，以及如何在自动生成融合核函数与调用芯片厂商精调算子库之间定量取舍。以 PyTorch 2 编译栈（由前端字节码捕获器 TorchDynamo、中端提前自动微分引擎 ahead-of-time autograd，简称 AOTAutograd，以及循环级后端 TorchInductor 构成[^735-ansel-2024]）与 OpenXLA 为代表的系统，通过算子集收编、前反向联合图最小割重算划分以及混合后端分派给出了工程回答。前两步中端机制如下图所示。

[^735-ansel-2024]: PyTorch 2 编译架构由 Jason Ansel 等人在 2024 年编程语言与操作系统体系结构国际会议（ASPLOS）论文《PyTorch 2: Faster Machine Learning Through Dynamic Python Bytecode Transformation and Graph Compilation》中阐述，确立了 Core ATen 算子收编、AOTAutograd 联合图最小割划分与 TorchInductor 协同 Triton 及厂商库的分层范式。

![左侧算子集收编将两千余种复合算子拆解为约 250 个核心原语，右侧 AOTAutograd 在前反向联合图上求解最小割，裁决高算力张量跨割保存与轻量激活反向重算。](fig/decomp_mincut_partition.svg){width=92%}

第一步是算子集收编（operator decomposition）。针对 7.3.1 所述的算子与硬件组合爆炸问题，主流框架累积了超过 2000 种高层算子签名（涵盖各类激活、归一化变体及原地更新重载版本）。算子集收编遍在进入后端前，依数学定义将绝大多数复合算子递归拆解为约 250 个基础运算组成的闭合核心原语集（如 PyTorch 2 的 Core ATen 或 OpenXLA 的 StableHLO）。以大语言模型（large language model，简称 LLM）中高频串联的均方根层归一化（root mean square layer normalization，简称 RMSNorm）与 Sigmoid 线性单元（Sigmoid Linear Unit，简称 SiLU）为例，二者经收编后统一化归为平方均值 `mean_sq`、加常数 `add`、平方根倒数 `rsqrt`、取反 `neg`、指数 `exp` 与逐元素乘除 `mul` / `div` 等 11 个基础原语节点。后端 TorchInductor 无需针对 RMSNorm 或 SiLU 编写专门下降代码，仅凭面向基础原语的“归约接逐元素内联”通用融合规则，就能将整条原语链合并为单次显存读写的单个 Triton 融合核函数。下方的 `decompose_graph` 函数展示了这一化归过程。

```python
def decompose_graph(high_level_nodes):
    """将包含复合激活与归一化的高层算子序列收编改写为核心基础原语图。"""
    prim_nodes = []
    for node in high_level_nodes:
        op, name, args = node["op"], node["name"], node["args"]
        if op in CORE_PRIMITIVES:
            prim_nodes.append(dict(node))
        elif op == "silu":
            x = args[0]
            prim_nodes.extend([
                {"op": "neg", "name": f"{name}_neg", "args": [x]},
                {"op": "exp", "name": f"{name}_exp", "args": [f"{name}_neg"]},
                {"op": "const", "name": f"{name}_one", "args": [], "val": 1.0},
                {"op": "add", "name": f"{name}_den", "args": [f"{name}_one", f"{name}_exp"]},
                {"op": "div", "name": name, "args": [x, f"{name}_den"]},
            ])
        elif op == "rms_norm":
            x, eps = args[0], node.get("eps", 1e-5)
            prim_nodes.extend([
                {"op": "mean_sq", "name": f"{name}_msq", "args": [x]},
                {"op": "const", "name": f"{name}_eps", "args": [], "val": eps},
                {"op": "add", "name": f"{name}_var", "args": [f"{name}_msq", f"{name}_eps"]},
                {"op": "rsqrt", "name": f"{name}_inv", "args": [f"{name}_var"]},
                {"op": "mul", "name": name, "args": [x, f"{name}_inv"]},
            ])
        else:
            raise ValueError(f"Unsupported composite op {op}")
    return prim_nodes
```

第二步是训练场景下的前反向联合图捕获与最大流最小割重算划分（joint forward-backward graph capture and max-flow min-cut partitioning）。在 7.2.2 反向模式自动微分中，若割裂编译前向图与反向图，前向融合核函数只因反向求导公式引用了若干逐元素中间激活，就不得不把这些庞大张量全部写回片外 HBM 保存并在反向重读，抵消大半融合收益。AOTAutograd 预先一次性追踪展开前反向联合计算图，将“哪些中间张量写入显存保存、哪些丢弃并在反向核函数内原地重算（selective recomputation）”建模为最大流最小割问题，令割边容量正比于张量字节数。对于通用矩阵乘法（general matrix multiplication，简称 GEMM）与卷积等重算极昂贵的高算力节点，编译器赋予无穷大禁止重算权重，迫使最小割切过其输出并保存在显存中；对于缩放、指数与门控乘法等算术极轻而读写显存极耗带宽的逐元素节点，最小割自动绕开它们并将其并入反向融合核函数开头原地重算，同步压低峰值激活显存与跨阶段带宽流量。

第三步进入循环级代码生成与成熟厂商算子库的混合择优分派。TorchInductor 对逐元素与常规归约子图采用携带符号下标读取函数的缓冲表示（`ComputedBuffer` 与 `Reduction`），直接内联输出 Triton 块级核函数（在 CPU 上输出 OpenMP 加 SIMD C++ 循环）。面对紧跟偏置、激活或残差相加等尾声算子（epilogue）的矩阵乘法或卷积时，编译器在两条路径间定量裁决，其延迟构成与临界反转如下图所示。

![带尾声后处理的矩阵乘法在厂商算子库加独立尾声核函数与编译器块级全融合代码生成两条路径间的定量延迟对比与胜出区间反转。](fig/hybrid_dispatch_crossover.svg){width=92%}

路径一是分派厂商算子库加独立尾声核函数（如 NVIDIA cuBLAS / cuDNN、AMD rocBLAS / MIOpen 或华为昇腾 CANN，见 7.4.8），其微架构汇编精调可逼近很高的算力效率 $\eta_{\text{lib}}$（如峰值的 85%），但遇到超出库预置模板的自定义复合尾声时，须先将 $M \times N$ 结果写回 HBM，再额外启动第二个融合尾声核函数重读并写出（多付出 $2 M N \cdot \text{elem\_bytes}$ 显存流量与一次启动开销）。路径二是编译器块级全融合代码生成，在累加器尚未离开片上寄存器时原地完成全部自定义尾声，省去中间显存往返与二次启动，但通用块级矩阵乘模板的算力效率 $\eta_{\text{cg}}$（如 68%）略低于厂商汇编内核。下方的 `select_execution_backend` 函数基于 5.2.3 与 7.4.1 的 Roofline 模型（设峰值半精度算力 312 TFLOPS、显存带宽 2000 GB/s、单次启动 5.0 微秒）刻画了这一择优判据。

```python
def select_execution_backend(M, N, K, elem_bytes=2, peak_tflops=312.0, bw_gbps=2000.0,
                             lib_eff=0.85, codegen_eff=0.68, launch_us=5.0):
    """对比厂商库加独立尾声核函数与编译器全融合代码生成两套方案的端到端延迟。"""
    flops = 2.0 * M * N * K
    base_bytes = (M * K + K * N + M * N) * elem_bytes
    t_lib_gemm = max(flops / (peak_tflops * lib_eff * 1e6), base_bytes / (bw_gbps * 1e3))
    t_epilogue = (2.0 * M * N * elem_bytes) / (bw_gbps * 1e3)
    total_lib_us = t_lib_gemm + t_epilogue + 2.0 * launch_us
    t_cg_fused = max(flops / (peak_tflops * codegen_eff * 1e6), base_bytes / (bw_gbps * 1e3))
    total_cg_us = t_cg_fused + 1.0 * launch_us
    choice = "library_plus_epilogue" if total_lib_us <= total_cg_us else "fused_codegen"
    return {"choice": choice, "library_us": round(total_lib_us, 2), "fused_codegen_us": round(total_cg_us, 2)}
```

当 $M = N = K = 4096$ 时，高达 $1.374 \times 10^{11}$ 次浮点运算占主导，厂商库在矩阵乘主体省下的近 130 微秒远超独立尾声读写 64 MiB 显存（约 33.55 微秒）加二次启动的附加成本，以 561.8 微秒胜过全融合生成的 652.81 微秒。反之，在窄归约维场景 $M = N = 4096, K = 64$ 下，矩阵乘耗时仅 17.30 微秒，独立尾声的 33.55 微秒显存往返反成最大瓶颈，使厂商库方案耗时达 60.86 微秒，而编译器寄存器内全融合生成仅需 22.3 微秒，提速逾 2.7 倍。TorchInductor 的 `max-autotune` 模式与 TVM 的自带代码生成插件（bring your own codegen，简称 BYOC）正是将厂商库与多套融合模板并列纳入候选池按形状择优。

依托“上层闭合原语收编加下层插件化后端分派”架构，多芯片生态无需改动上层前端与自动微分，只需接入块级编译后端与核心算子库分派规则。纵览三大主流编译栈，OpenXLA 基于封闭世界静态整图假设与 StableHLO 原语集（承接 JAX、TensorFlow 与 PyTorch/XLA），擅长跨层整图融合、7.3.3 全局静态显存规划及 8.1.7 多卡自动分片通信融合，是谷歌张量处理单元（tensor processing unit，简称 TPU，见 7.1.5）原生主力编译栈；Apache TVM（Relax 与 TensorIR）支持在同一模块内并存动态形状图、7.3.4 循环调度轨迹、张量化原语与 BYOC 库卸载，广泛用于异构端侧与新兴加速器适配；PyTorch 2 则贴合动态 Python 生态，借 `torch.compile` 按需捕图（7.3.2）、AOTAutograd 最小割省存与 TorchInductor 生成 Triton 协同调用厂商库，实现零改码编译加速。

## 通用图编译器的覆盖边界与核函数协同架构

走完 7.3 全节的多层中间表示下降链条，审视现代大模型训练集群（如 Megatron-LM）与高吞吐推理引擎（如 vLLM 与 SGLang）的真实运行剖面，可以看到清晰的分工格局。通用图编译器已在外围常规子图上实现了高水平自动化，但决定整网吞吐与上下文显存上限的少数核心复合算子，在生产环境中依然普遍由系统工程师运用底层语言（如 CUDA C++、CUTLASS 或 7.4.8 的 Ascend C）及块级核函数语言（如 7.4.5 的 Triton 与 TileLang）专门定制。两者的能力边界与协同方式如下图所示。

![左侧为通用图编译器全自动融合的优势适用区（7.3 主场），右侧为突破常规编译假设的四类专用精调核函数定制区（7.4 主场），二者通过自定义核心原语接口协同构建现代大模型系统。](fig/compiler_kernel_boundary.svg){width=92%}

左半侧通用图编译器优势适用区内的负载具备两项共性，即循环迭代空间规整对齐（或仅含标准单轴归约），且性能收益来自消除算子间片外 HBM 往返而无需改变数学归约递推次序。高频演化的门控激活（SwiGLU、GeGLU）、旋转位置编码（rotary position embedding，简称 RoPE）逐元素变换、偏置残差长链、常规层归一化（LayerNorm 与 RMSNorm）、交叉熵损失以及前反向最小割重算均在此列，`torch.compile` 或 OpenXLA 能在数秒内自动合成高带宽利用率的融合核函数。

右半侧的四类核心瓶颈算子之所以令通用图编译器难以自动匹敌手写专用核函数，根源在于它们分别突破了通用编译器的四项基础假设。

第一道边界是在线代数递推重排与非对称线程束角色分工，代表算子是注意力机制 $\text{Softmax}(Q K^\top / \sqrt{d}) V$。朴素归约顺序下两次矩阵乘之间夹着须遍历整行的归一化分母求和，不改写递推公式就会被迫写回 $O(L^2)$ 中间矩阵或因片上 SRAM 容量不足而放弃融合。7.4.6 将详述的分块注意力核函数（FlashAttention 系列）利用在线最大值跟踪与指数重缩放恒等式将两遍扫描重构为单遍分块在线更新，并在新一代硬件上将同一线程块内的线程束拆分为专职异步 TMA 搬运的生产者与专职驱动张量核心的消费者（线程束特化 warp specialization），这种跨代数恒等重构与异构线程分工超出了通用图编译器的自动搜索空间。

第二道边界是低比特量化微布局与矩阵原语的寄存器级交织。在 4 比特权重乘 16 比特激活的 W4A16 量化推理（见 7.4.2 与 7.4.4）中，打包在整型字内的 4 比特权重加载进寄存器后须靠按位掩码、移位与浮点偏置加法高速反量化，且离线打包阶段就须按目标 `mma.sync` 寄存器片段的线程交错次序预先重排（pre-swizzling），使整数位解包与张量核心指令双发射重叠，通用编译器难以跨离线存储格式与寄存器微布局自动合成此类微内核。

第三道边界是与运行期显存管理耦合的动态页表间接寻址。在线推理服务中并发请求长度各异且逐词增长，现代推理引擎（见 7.4.6 与 8.2.2）采用分页键值缓存（PagedAttention）将键值缓存离散存放在非连续物理块中并由运行期页表实时索引。形如 `KV_Pool[page_table[seq_id, block], offset]` 的运行期二级间接寻址切断了通用循环编译器赖以推导合并访存与预取的编译期静态仿射下标链，须由面向分页块表与变长批次（ragged batch）的定制核函数接管。

第四道边界是数据依赖的动态稀疏与混合专家路由（Mixture of Experts，简称 MoE，见 7.4.7）。每个词元发往哪几个专家由运行期门控动态前 $K$ 大激活值实时决定，各专家分到的词元数剧烈波动。系统须先以词元重排派发核函数（token dispatch）聚拢词元并补齐微块边界，再调用单次并发处理数十组不等高矩阵的分组矩阵乘（grouped GEMM）核函数，静态形状或有限分桶守卫管线难以独立承担这套动态数据驱动流水。

看清这四道边界，7.3 AI 编译器与 7.4 算子与核函数优化的协同关系便清晰浮现。现代生产系统将分块注意力、低比特量化矩阵乘、分页键值缓存与混合专家分组矩阵乘等精调核函数注册为图级中间表示中的不透明自定义核心原语（custom opaque primitives），同时将外围数以千计的逐元素变换、归一化、损失函数与反向激活重算交由通用 AI 编译器全自动融合并统筹静态显存规划。下一节 7.4 将从算子优化性能模型与数据布局代数（7.4.1）起步，系统展开这些核心核函数的设计与实现。

## 参考来源

| 来源 | 文献或课程名称 | 核心对应内容 |
| --- | --- | --- |
| Tianqi Chen 等（OSDI 2018） | *TVM: An Automated End-to-End Optimizing Compiler for Deep Learning* | 声明式硬件原语规约、最内层循环子树张量化同构匹配、显式片上存储改写与异步搬运同步屏障注入 |
| Philippe Tillet 等（MAPL 2019）与 Chris Lattner 等（CGO 2021） | *Triton: An Intermediate Language and Compiler for Tiled Neural Network Computations*；*MLIR: Scaling Compiler Infrastructure for Domain Specific Computation* | 多层方言渐进下降、TTIR 到 TTGIR 线程束分布式布局编码、共享内存异或混洗消除存储体冲突、整除对齐格推导与多级软件加载前置预取 |
| Jason Ansel 等（ASPLOS 2024） | *PyTorch 2: Faster Machine Learning Through Dynamic Python Bytecode Transformation and Graph Compilation* | Core ATen 算子集收编、AOTAutograd 前反向联合计算图最大流最小割重算划分，以及 TorchInductor 循环级生成与 Triton 及厂商算子库混合分派 |
| OpenXLA 社区技术文档 | *OpenXLA & StableHLO Specification*（openxla.org） | 封闭世界静态整图编译、跨框架高层代数原语集设计、编译期全局静态缓冲区规划与算子库卸载策略 |
| 陈天奇等公开课程与加州大学圣迭戈分校课程 | *Machine Learning Compilation*（mlc.ai）；UCSD CSE 234 *Data Systems for Machine Learning* | 跨层张量程序模块抽象、自动代码生成对比厂商算子库分派的定量临界分析，以及通用图编译器在分块注意力、分页键值缓存与混合专家负载上的覆盖边界 |
