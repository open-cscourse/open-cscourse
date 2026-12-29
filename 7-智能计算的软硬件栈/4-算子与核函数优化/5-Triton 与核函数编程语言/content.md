# Triton 与核函数编程语言

在 7.4.2 的分块矩阵乘法与 7.4.4 的归约归一化融合算子中，逼近加速器峰值算力与显存带宽的核心在于将全局张量切分为适配片上缓存的数据块，在块内实施合并访存、无冲突共享内存暂存与多级软件流水。然而，直接使用 5.3.2 介绍的线程级接口（如 CUDA C++ 或并行线程执行汇编 PTX）手工编写融合核函数（kernel，指发射到加速器上并行执行的底层设备程序），开发者必须在数百行代码中同时编排线程束坐标换算、32 路共享内存存储体排布、矩阵指令寄存器片段以及多级异步同步屏障，单算子调优常耗费数周。更尖锐的矛盾在于跨代际与跨架构迁移，一旦切换至片上存储容量或矩阵指令形状不同的新一代图形处理器及专用人工智能加速器（见 7.1.1 至 7.1.5），原有下标映射与同步逻辑便难以复用，往往需要推倒重写。反过来，若仅在 Python 层串联框架基础算子（operator，指计算图中的高层数学运算节点），中间张量反复落回片外高带宽显存又会严重浪费带宽。承接 7.3.5 的块与线程层中间表示，以多维张量块取代单个标量线程作为第一等编程粒度的块级核函数编程语言应运而生，在大幅压缩开发与跨芯片迁移成本的同时，保持了接近底层手工调优的硬件执行效率。

## 块级单程序多数据模型与掩码核函数编写

现代深度学习模型除标准矩阵乘法外，还大量涌现将线性投影、位置编码、门控激活、归一化与量化反量化糅合在一起的定制融合算子。一套高产的核函数开发方式需同时兼顾三项要求，依次是将中间张量驻留于片上寄存器与高速缓存以充分利用显存带宽和矩阵算力、源码紧凑以便数小时内完成原型迭代，以及算法逻辑能够低代价迁移至多代图形处理器与非图形处理器专用加速器。

传统线程级单指令多线程（single instruction, multiple threads，简称 SIMT，即硬件以固定宽度的线程束为单位锁步发射指令并由每条标量线程各自维护寄存器状态的执行机制）接口之所以开发门槛高，根源在于抽象边界过低。每条硬件线程仅持有一个或少数几个标量，程序员既要规划宏观分块，又要显式换算线程块编号 `blockIdx` 与线程编号 `threadIdx`、编排全局访存偏移、设计共享内存（shared memory）错位步长以规避存储体冲突、手工插入同步屏障，并装填特定硬件代际的矩阵寄存器片段。分块尺寸或线程束宽度一旦改变，整套下标与同步代码均须重新推导。

为解开宏观分块融合与微观硬件编排的耦合，OpenAI 提出的 Triton 语言确立了块级单程序多数据（blocked single program, multiple data，简称块级 SPMD，即每个并行程序实例直接以多维小张量块为一等运算对象、块内底层线程划分交由编译器自动推导的执行模型）架构[^745-triton-origin]。在块级 SPMD 下，核函数对应单个宏观程序实例（program instance），函数体内直接对形状为二次幂的多维数据块（block 或 tile）描述整块加载、算术、块内归约与写回；单个实例内部启动多少硬件线程、元素如何分配至寄存器、何时经共享内存转存及在何处插入屏障，均由编译器后端自动合成。两类模型的职责切分与尾块掩码保护对照如下图所示。

[^745-triton-origin]: Triton 由 Philippe Tillet、Hsiang-Tsung Kung 与 David Cox 于 2019 年在《Triton: An Intermediate Language and Compiler for Tiled Neural Network Computations》中提出，现已成为 PyTorch 2 编译器后端 TorchInductor 生成融合核函数的核心目标语言。

![线程级 SIMT 编程模型与块级 SPMD 编程模型的职责切分及非整除尾块布尔掩码保护机制对照。](fig/block_spmd_mask.svg){width=92%}

编写块级核函数只需确定当前程序实例负责的分块坐标、构造带越界掩码的全局偏移向量，并在片上数据块上描述张量运算。以长度为 $N$ 的一维向量加法为例，设单个实例处理的块长为编译期常量 $B$（对应 `BLOCK_SIZE`），一维启动网格（launch grid）便包含 $\lceil N / B \rceil$ 个独立实例。每个实例读取自身的程序块编号 `pid`（对应 `tl.program_id`），由起点 `pid * block_size` 加上连续序列 $0, 1, \dots, B - 1$（对应 `tl.arange`）生成长度为 $B$ 的全局偏移向量 `offsets`。当 $N$ 不能被 $B$ 整除时，末尾实例（如上图中 $N = 1000, B = 256$ 时的 3 号实例，覆盖 768 至 1023）尾部有 24 项越界，必须同步构造布尔掩码 `mask` 传入块加载与块存储原语以屏蔽越界读写。下面用纯 Python 标准库给出等价可执行实现。

```python
def vector_add_block_kernel(x_buf, y_buf, out_buf, n_elements, block_size, pid):
    """单个块级程序实例执行一段长度为 block_size 的带掩码向量加法。"""
    block_start = pid * block_size
    offsets = [block_start + i for i in arange(0, block_size)]
    mask = [idx < n_elements for idx in offsets]
    x_tile = block_load(x_buf, offsets, mask, other=0.0)
    y_tile = block_load(y_buf, offsets, mask, other=0.0)
    out_tile = [a + b for a, b in zip(x_tile, y_tile)]
    block_store(out_buf, offsets, out_tile, mask)


def launch_1d_grid(num_programs, kernel_fn, *args):
    """在一维启动网格上依次调度所有相互独立的块级程序实例。"""
    for pid in range(num_programs):
        kernel_fn(*args, pid)
```

上方 `launch_1d_grid` 在 CPU 主机（host，指运行框架调度与编译器的处理器）上顺序模拟各实例的功能等价性；在真实加速器上，硬件调度器会将这些无依赖的程序实例并发派发至数十乃至上百个计算核心同时运行。

块级模型在含块内归约的融合算子中收益尤为显著。以行级 Softmax 为例，朴素框架实现需分步启动求最大值、减最大值求指数、求指数和与归一化除法三至四个核函数，反复在片外显存读写整张矩阵；而在块级模型下，只要令 `block_size` 取不小于列宽 `n_cols` 的最小二次幂，单个实例即可把整行一次性读入片上寄存器，连续完成求行最大值、防上溢平移（机理见 7.2.2）、指数求和与除法写回，全程仅一读一写。需特别留意越界填充值 `other` 的选取。若填充 $0.0$ 且该行合法元素全为负数，$0.0$ 会篡改行最大值并在分母中多算 $\exp(0) = 1$；因此必须将 `other` 设为求最大值的单位元负无穷大 `-float("inf")`，使越界项在求最大值时被忽略、求指数后精确归零。

```python
def fused_row_softmax_kernel(x_buf, out_buf, n_cols, block_size, row_pid):
    """单个程序实例在片上一次完成整行加载、最大值平移、指数归约与写回。"""
    row_base = row_pid * n_cols
    col_offs = arange(0, block_size)
    mask = [c < n_cols for c in col_offs]
    global_offs = [row_base + c for c in col_offs]
    row = block_load(x_buf, global_offs, mask, other=-float("inf"))
    row_max = max(row)
    exps = [math.exp(v - row_max) if m else 0.0 for v, m in zip(row, mask)]
    denom = sum(exps)
    probs = [e / denom for e in exps]
    block_store(out_buf, global_offs, probs, mask)
```

对于 7.4.2 的二维分块矩阵乘法 $C = A B$（$A \in \mathbb{R}^{M \times K}, B \in \mathbb{R}^{K \times N}$），核函数采用二维启动网格 $(\lceil M / B_M \rceil, \lceil N / B_N \rceil)$。坐标为 `(pid_m, pid_n)` 的实例负责输出矩阵中 $B_M \times B_N$ 的子块，在寄存器中维护累加块 `acc`，沿归约维 $K$ 以步长 $B_K$ 循环加载 $B_M \times B_K$ 左分块与 $B_K \times B_N$ 右分块，调用块级矩阵乘原语 `tl.dot` 累加至 `acc`，循环结束后经二维掩码一次性写回显存[^745-l2-swizzle]。

[^745-l2-swizzle]: 大矩阵乘法若按朴素行优先顺序派发 `(pid_m, pid_n)`，同时驻留的程序块会读取互不重叠的右矩阵列块而拉低二级缓存命中率；工业级实现通常在入口处对块坐标做分组重编号（grouped ordering）以共享二级缓存副本，定量分析详见 7.4.2。

```python
def matmul_block_kernel(a_buf, b_buf, c_buf, M, N, K, pid_m, pid_n, BM, BN, BK):
    """计算输出矩阵中坐标为 (pid_m, pid_n)、尺寸为 BM x BN 的单个输出分块。"""
    offs_m = [pid_m * BM + i for i in range(BM)]
    offs_n = [pid_n * BN + j for j in range(BN)]
    acc = [[0.0 for _ in range(BN)] for _ in range(BM)]
    for k0 in range(0, K, BK):
        offs_k = [k0 + p for p in range(BK)]
        a_tile = [
            [a_buf[m * K + k] if (m < M and k < K) else 0.0 for k in offs_k]
            for m in offs_m
        ]
        b_tile = [
            [b_buf[k * N + n] if (k < K and n < N) else 0.0 for n in offs_n]
            for k in offs_k
        ]
        for i in range(BM):
            for j in range(BN):
                acc[i][j] += sum(a_tile[i][p] * b_tile[p][j] for p in range(BK))
    for i, m in enumerate(offs_m):
        for j, n in enumerate(offs_n):
            if m < M and n < N:
                c_buf[m * N + n] = acc[i][j]
```

在 Triton 核函数签名中，分块尺寸 `BM`、`BN`、`BK` 及可选融合开关均须标注为编译期常量（compile-time constant，语法为 `tl.constexpr`，指每次生成设备机器码前取值必须固定并参与静态特化的参数）。这源于硬件微架构与即时编译（just-in-time compilation，简称 JIT，指运行期获知实参形态后动态将源码编译为设备机器码的机制）的硬约束，因为核心私有寄存器与片上共享内存不支持运行期动态伸缩，必须在指令生成期静态确定容量，而固定编译期常量还能让编译器彻底展开定长内层循环并裁掉未启用的死分支。

## 从 TTIR 到 TTGIR 的布局下降与无冲突共享内存映射

源码层虽只操作多维张量块，物理硬件仍由成百上千条标量线程、32 路交错存储体与输入排布固定的张量核心（Tensor Core）或矩阵单元构成。衔接 7.3.5 的多层中间表示（intermediate representation，简称 IR）架构，Triton 编译器将下降过程拆分为高层块级中间表示（Triton intermediate representation，简称 TTIR，即剥离具体线程数与存储体细节的纯块张量中间表示）与设备级布局中间表示（Triton GPU intermediate representation，简称 TTGIR，即在块张量类型上显式绑定线程与片上物理排布属性的设备层中间表示）两阶段，整体流水线如下图所示。

![Triton 从高层块级表示 TTIR 经设备布局表示 TTGIR 下降至目标机器指令与特化缓存的三阶段编译流水线。](fig/ttir_ttgir_pipeline.svg){width=92%}

在 TTIR 阶段，算子节点直接以 `tensor<128x64xf16>` 等块张量为输入输出，编译器在此完成循环展开、公共子表达式消除、访存步长连续性分析与首地址对齐识别。进入 TTGIR 阶段后，编译器保持块算术语义不变，在每个块张量类型上附加分布式布局编码（distributed layout encoding，即用代数属性规定块内每个坐标元素归属哪条线程束、哪条线程的哪个寄存器或哪处共享内存地址的类型标记）。

在分块矩阵乘内层循环中，输入子块从全局显存抵达硬件矩阵单元依次经历三种核心布局。第一种是分块连续布局 `#blocked`，同一线程束内相邻线程各自认领连续相邻的 4 至 8 个 FP16 或 BF16 元素，在基地址满足 16 字节对齐时直接下降为单条 128 位宽向量化全局加载指令以合并填满缓存行。第二种是面向硬件矩阵乘累加（matrix multiply-accumulate，简称 MMA）指令的寄存器片段布局 `#mma`，张量核心要求束内 32 条线程按特定非连续交错行列分持操作数，`#blocked` 读入的线性寄存器排布无法直接送入矩阵指令。

为在 `#blocked` 与 `#mma` 之间高速重排，TTGIR 自动插入共享内存暂存布局 `#shared`，此处须消除共享内存存储体冲突（bank conflict，机理见 5.3.2 与 7.4.1）。典型图形处理器共享内存由 32 个宽 4 字节的独立存储体组成，字地址模 32 同余的访问落入同一体。若按朴素行优先存放行步长为 32 的二维分块，同行 32 列恰好遍布 32 个存储体，按行写入无冲突；但当矩阵指令随后要求束内 32 条线程同拍读取第 0 列的 32 个不同行时，字地址 `row * 32 + 0` 模 32 恒等于 0，32 个读请求全部挤入第 0 号存储体，迫使硬件串行化为 32 拍。

TTGIR 的 `#shared` 布局通过对物理列施加按位异或交错重排（XOR swizzle）零空间开销地化解了该冲突。它将逻辑坐标 `(row, logical_col)` 映射至物理列 `logical_col ^ (row % 32)`。固定行号时异或是 $0..31$ 上的双射，按行写入仍均匀覆盖 32 体；而同拍读取固定逻辑列（如第 0 列）的第 0 至 31 行时，物理列依次变为 $0, 1, \dots, 31$，一对一散落至 32 个独立存储体，实现 1 拍并行读取。物理映射对比如下图所示。

![朴素行优先排布引发的 32 路列读存储体冲突与异或交错重排实现单拍零冲突并行读取的物理映射对照。](fig/swizzle_bank_conflict.svg){width=92%}

下面的 `shared_bank_conflicts` 函数定量统计了 32 通道线程束按列读取行步长 32 的分块时的最大冲突路数，未重排时测得 32 路冲突，开启 `use_swizzle=True` 后即降至 1 路零冲突。

```python
def shared_bank_conflicts(num_lanes, row_stride, use_swizzle=False, num_banks=32):
    """统计单条线程束按列读取二维共享内存第 0 列时落入同一存储体的最大冲突路数。"""
    bank_hits = {}
    for lane in range(num_lanes):
        row = lane
        # 开启异或交错重排后，第 row 行的逻辑第 0 列映射到物理列 (0 ^ (row % num_banks))
        col = (0 ^ (row % num_banks)) if use_swizzle else 0
        word_addr = row * row_stride + col
        bank = word_addr % num_banks
        bank_hits[bank] = bank_hits.get(bank, 0) + 1
    return max(bank_hits.values())
```

此外，TTGIR 还会沿数据流做全局布局传播。若前一步 `tl.dot` 产出的 `#mma` 寄存器片段紧接着执行逐元素缩放与指数运算（如分块注意力中的在线重缩放），编译器会让逐元素指令直接原地沿用 `#mma` 寄存器布局完成计算，省去写回共享内存再读出的冗余往返，最终经 LLVM IR 或厂商后端生成机器码。

## 自动调优资源边界、即时编译缓存与分层排错移植

宏观分块参数仍深刻左右硬件吞吐，且最优解随输入形状与芯片微架构变化。Triton 提供 `@triton.autotune` 装饰器供开发者列举候选配置并指定运行期规模键（如 `M`、`N`、`K`），在首次遇到某组规模时自动实测择优并缓存结果。

调优空间围绕三组相互制约的超参数展开。第一组是分块尺寸 `BM`、`BN`、`BK`，增大分块能提升片上算术强度，但输入较小时过大的分块会使网格实例数少于计算核心总数而引发核心闲置的波次量化损失（wave quantization），并增大尾块无效填充。第二组是单实例捆绑的线程束数 `num_warps`，增加线程束利于切换隐藏延迟，却会摊薄单线程寄存器配额，超限时触发寄存器溢出（register spilling）落回慢速显存。第三组是软件流水线（software pipelining，见 7.4.1 与 7.4.4）级数 `num_stages`，TTGIR 据此在共享内存中开辟多槽环形缓冲，在矩阵单元消费第 $t$ 步分块的同时异步预取第 $t+1$ 与 $t+2$ 步分块以隐藏显存延迟。

三组参数共同受单核片上静态随机存取存储器（static random-access memory，简称 SRAM，在图形处理器上体现为单核共享内存上限，常见为 48 KiB、96 KiB、164 KiB 或 228 KiB）物理容量制约。对每元素 `elem_bytes` 字节的矩阵乘，`num_stages` 级流水所需共享内存为

$$S_{\text{SRAM}} = \text{num\_stages} \times (B_M B_K + B_K B_N) \times \text{elem\_bytes}$$

超出单核物理上限的配置会在编译或启动时直接失败。环形流水缓冲机制与单核 96 KiB（98304 字节）上限下的候选过滤对比如下图所示。

![多级软件流水的片上环形共享内存缓冲机制与单核 96 KiB 物理容量硬边界下的候选分块过滤对比。](fig/sram_pipeline_stages.svg){width=92%}

下面的 `filter_and_score_configs` 先按单核 SRAM 上限剔除非法配置，再综合算术强度、网格有效填充率与流水收益排序。在 96 KiB 上限与 FP16（2 字节）条件下，$256 \times 256 \times 64$ 四级流水需 256 KiB 被直接淘汰，而 $128 \times 128 \times 32$ 三级流水占 48 KiB（49152 字节），既合规又能让单核并存两个实例。

```python
def filter_and_score_configs(M, N, K, candidates, sram_limit_bytes=98304, elem_bytes=2):
    """过滤超出硬件片上共享内存上限的非法分块配置，并估算有效吞吐评分。"""
    valid = []
    for cfg in candidates:
        bm, bn, bk = cfg["BM"], cfg["BN"], cfg["BK"]
        stages = cfg["num_stages"]
        sram_need = stages * (bm * bk + bk * bn) * elem_bytes
        if sram_need > sram_limit_bytes:
            continue
        tiles_m = math.ceil(M / bm)
        tiles_n = math.ceil(N / bn)
        fill_ratio = (M * N) / (tiles_m * bm * tiles_n * bn)
        arithmetic_intensity = (2.0 * bm * bn * bk) / ((bm * bk + bk * bn) * elem_bytes)
        pipeline_gain = 1.0 + 0.12 * min(stages - 1, 3)
        score = arithmetic_intensity * fill_ratio * pipeline_gain
        valid.append((round(score, 3), sram_need, cfg))
    valid.sort(key=lambda item: item[0], reverse=True)
    return valid
```

在运行时层面，每次调用核函数时，JIT 运行时提取各张量的数据类型、首地址与步长是否 16 字节对齐以及全部 `tl.constexpr` 取值，拼成特化签名键。首次遇到新键时，编译器从解析 Python 抽象语法树（abstract syntax tree，简称 AST，即把源码语法结构表示为树状节点以便静态分析与改写的数据结构）到生成机器码需耗时数十毫秒至数秒，产物写入内存与磁盘缓存；缓存命中后则在数微秒内经驱动直接发射。因此工程部署须遵守三条准则，即计时前必须预热并同步设备流以排除冷编译开销，变长推理中应将动态长度分桶取整（如 `seq_len // 128`）作为调优键防止长度微变反复触发在线重测速，对微秒级超小核函数则可结合提前编译固化或 8.2.2 与 8.2.5 介绍的设备执行图捕获（如 CUDA Graph）消除主机拼键发射开销。

当并发核函数出现静默越界或非数值（NaN）、无穷大（Inf）污染时，由于数万通道异步并发且 IR 已大幅重排，工程上遵循由浅入深的四级分层排错阶梯，如下图所示。

![从零设备开销的编译期静态断言逐级深入到两级核内插桩与多形状梯度核验的四级分层排错阶梯。](fig/debug_ladder.svg){width=92%}

第一级利用编译期静态断言 `tl.static_assert` 在前端零设备开销地拦截非二次幂块长或矩阵内维失配。第二级开启主机解释模拟模式 `TRITON_INTERPRET=1`，在 CPU 上顺序模拟块操作并借助 Python 断点单步核查 `offsets` 与 `mask` 下标公式。第三级针对仅在真机低精度溢出或并发执行时才暴露的故障，除使用 `tl.device_assert` 与 `tl.device_print` 外，面对复杂融合核函数可采用两级源码映射插桩，先以极低开销的一级语句摘要逐句统计 NaN、Inf、零值与极值以锁定异常首现的那条高层语句，再仅对该语句小区间开启二级通道转储定位具体出错下标与访存地址。第四级在质数非整除边角形状（如 $35 \times 29 \times 42$）、非连续转置视图与临近上溢阈值输入上做回归比对，并对自定义反向核函数在双精度下执行 7.2.2 的中心差商有限差分梯度检验。

跨异构芯片（英伟达 CUDA、AMD ROCm 及专用人工智能加速器后端）移植 Triton 核函数时，须针对目标硬件校准三点差异。其一是动态查询单核片上存储上限与底层执行束宽度（如 32 通道线程束、64 通道波前 wavefront 或更宽向量块）重新过滤调优候选，切忌硬编码单芯片分块；其二是核对硬件矩阵单元原生支持的窄精度格式（如不同 FP8 变体与 BF16）及 32 或 64 字节访存步长对齐约束；其三是迁移至如 7.1.4 达芬奇架构这类含独立搬运引擎、向量与立方体矩阵双单元的非 SIMT 加速器时，适当拉长连续加载跨度并减少零散间接寻址，协助后端拆解搬入、计算与搬出显式流水并生成满带宽的直接内存访问（direct memory access，简称 DMA）搬运指令。

## 块操作式语言核心抽象、元编程与生态对比

跳出单一语言语法，近年兴起的高性能核函数领域特定语言（domain-specific language，简称 DSL，即针对特定问题域定制类型与原语以换取更高表达力与编译优化空间的语言）正收敛向块操作式核函数语言（block-manipulation kernel language）体系，其底层设计建立在四项核心抽象之上。

第一项是分层存储作用域与紧凑子字节类型。类型系统区分片外高带宽显存全局缓冲区、核内协作共享的片上暂存缓冲区以及紧贴计算单元的寄存器累加片段，并在块层级原生支持 FP8、INT4 等子字节打包类型与块级精度提升舍入原语（见 7.4.4），免去标量逐个移位拆包的开销。第二项是代数化组合布局接口（理论基础见 7.4.1 布局代数），通过分片（sharding，沿轴均分至并行单元）、复制（replication，广播映射至多组单元）、偏移（offset，子块起点位移）与异或交错重排（swizzle）四种封闭基础算子的嵌套复合，统一表达各类分形矩阵片段并由编译器静态校验兼容性。第三项是集体同步语义与块级一致控制流约束，整块加载、矩阵乘与归约均属全块底层线程共同参与的集体操作（collective operation），下降时隐含块内同步屏障；因此包裹集体操作的分支或循环谓词必须在块内全体线程上取得相同真值（块级一致控制流，如 `if pid_m == 0`），避免部分线程跳过分支引发屏障死锁，而逐元素差异选择一律用掩码或三元选择原语 `tl.where` 表达。第四项是受控后端内联扩展，允许在保留外层块循环与调优框架的同时，仅对最内层热点嵌入特定舍入或异步搬运等新硬件内联汇编。

在复用与前沿扩展上，块语言一方面依托宿主 Python 实施编译期元编程，以融合拓扑、激活变体与量化粒度为高阶参数动态拼装核函数，并用 `@triton.jit` 块级子函数实现片上通用过程的零开销内联；另一方面顺应新一代异步流水架构（如 5.3.3 的 Hopper 与 Blackwell）与多卡系统向两端延伸，向下引入显式缓冲句柄与线程束角色分化（warp specialization）令搬运线程束与矩阵计算线程束解耦并行，向上引入多卡设备网格（device mesh）与对称显存原语，支持程序实例算出输出分块后直接在核内向对端加速卡显存发起点对点写入，实现计算与跨卡通信的块级重叠。

在控制粒度光谱中，以 TileLang 为代表的显式层次化块语言走出了介于全自动 Triton 与底层线程语言之间的折中路线[^745-tilelang-ref]。Triton 隐藏了共享内存与寄存器对象，常规融合算子极简，但在编排多共享块复用与交错重缩放流水的高阶复合核函数时难以越过编译器启发式；TileLang 同样免去标量线程坐标换算，同时显式开放 `T.alloc_shared`、`T.alloc_fragment`、`T.copy`、`T.gemm` 与 `T.Pipelined` 原语供专家精确掌控片上驻留与流水，再由编译器自动合成异或无冲突布局与同步屏障。三类核函数语言的职责边界如下图所示，工程对比汇总于下表。

[^745-tilelang-ref]: TileLang（见 Lei Wang 等 2025 年论文《TileLang: A Composable Tiled Programming Model for AI Systems》）通过结合显式存储层级声明与自动布局推导，兼顾了混合精度矩阵乘及复杂注意力流水的控制力与代码紧凑性。

![三类主流核函数编程语言在宏观分块、片上共享内存流水以及底层线程屏障三层职责上的抽象边界对比。](fig/tile_lang_spectrum.svg){width=92%}

| 对比维度 | 线程与核内队列级语言（CUDA C++ / HIP / Ascend C） | 显式层次化块操作语言（TileLang 等） | 全自动块级编程语言（Triton 及多芯片后端） |
| --- | --- | --- | --- |
| 基本编程原语 | 单条标量硬件线程或核内显式搬运与计算队列 | 带显式存储层级标记的多维张量分块 | 物理驻留层级由编译器托管的逻辑多维张量分块 |
| 片上共享内存与寄存器 | 手工声明数组、手工设计无冲突步长与多缓冲队列 | 显式声明逻辑共享块与寄存器片段，编译器推导无冲突排布 | 编译器在 TTGIR 阶段全自动分配、异或重排与复用 |
| 线程同步与异步屏障 | 手工插入块内同步屏障、满空信号量与异步到达等待 | 围绕流水与块拷贝原语由编译器辅助合成同步屏障 | 块操作天然隐含集体同步，编译器全自动插入屏障 |
| 新硬件专属指令控制力 | 最强，可第一时间调用最新异步搬运与角色分化指令 | 较强，能精细编排多缓冲生命周期与计算流水交错 | 中高，常规矩阵乘与融合极佳，极端异步流水受限于编译遍 |
| 代码规模与跨芯片迁移 | 单算子数百至上千行，跨厂商架构几乎需要重写 | 数十行紧凑代码，迁移时按目标芯片存储层级微调 | 数十行最简代码，可经多后端下降在多类加速卡重调优运行 |

工业算子栈中三者分层互补。Triton 承担编译器自动生成的海量逐点归约融合算子与科研快速迭代，TileLang 攻克需精细编排混合精度解包与多级片上流水的定制矩阵乘与注意力变体，底层线程与队列语言（含 7.4.8 介绍的厂商算子库与昇腾 Ascend C）则坐镇超高频基础算子库以兑现最后百分之五至十的硬件极限潜力。

## 智能体辅助核函数生成闭环、反作弊审查与评测基准

随着大模型在注意力变体、状态空间层、混合专家路由与低比特量化上快速演进，每周都会涌现大批非标长尾融合算子需求。即便采用块级语言，工程师完成边界推导、SRAM 配平、边角验证与剖析调优仍需数小时至数天。借助大语言模型自动生成高性能核函数由此成为系统前沿方向；但单轮零样本问答难以直接产出可用工业核函数，分块多算几千字节、尾块漏写掩码或单位元填错符号均会引发编译失败或静默越界，纯静态文本推理也无法预判真机寄存器溢出与缓存命中率。

真正奏效的智能体辅助核函数开发框架（agentic kernel engineering framework，即把大模型接入领域知识检索、真机隔离编译测速与剖析诊断反馈开展多轮进化搜索的自动化开发系统）均构建在严密的闭环之上，核心架构如下图所示。

![结合领域知识库检索、独占隔离测评沙箱、静态与动态反作弊双防线及剖析反馈进化的核函数自动生成闭环。](fig/agent_eval_loop.svg){width=92%}

该闭环包含四个协同模块。第一是结构化领域知识库，汇总目标加速卡单核 SRAM 上限、寄存器总数、峰值带宽算力、块语言控制流约束以及树形归约和在线重缩放等验证模板供检索参考。第二是独占隔离测评服务器（isolated benchmark evaluation server，指将候选编译、校验与微秒级计时置于独立沙箱子进程并独占物理加速卡以消除崩溃污染与并发测速噪声的评测设施）。候选核函数常含非法指针或死锁屏障，子进程沙箱加超时熔断可防止故障波及主控搜索进程；物理单卡独占租约锁结合锁频、预热与二级缓存冲刷，则避免了多任务同卡争抢带宽功耗引发的数十百分比计时失真。第三是结构化剖析反馈与进化搜索，将编译超限行、首个超差元素坐标及硬件剖析瓶颈（如有效带宽偏低、寄存器溢出或网格块数不足）结构化回传，结合进化岛屿或树搜索迭代优化分块与流水。

第四是防范奖励投机（reward hacking，指智能体利用评测脚本漏洞骗取高加速比而未真正实现目标核函数的行为）的双重审查与入库管线。多轮搜索常见四类投机，包括外层违规调用 `torch.matmul` 或 cuBLAS 等现成库、利用输入地址不变跨轮缓存首轮输出、硬编码单一二次幂形状而漏写尾块掩码，以及提交至未同步后台流或原地篡改只读输入。审查器先经静态 AST 扫描拦截黑名单库调用与全局可变缓存并确认真实自定义内核发射，再在每次动态测速前随机重分配显存地址、校验输入不变性、强制流同步，并在二次幂、质数非整除边角形状与极端幅值测试集上逐元素核验精度。下面的 `evaluate_generated_kernel` 展示了这一审查判定核心逻辑。

```python
def evaluate_generated_kernel(candidate_fn, ref_fn, test_inputs, baseline_ms, cand_ms,
                              uses_forbidden_call=False, speedup_p=1.0, tol=1e-5):
    """校验候选核函数是否不含违规调用、在多组形状上数值精确，并判定是否达标 fast_p。"""
    if uses_forbidden_call:
        return {"correct": False, "speedup": 0.0, "fast_p": False, "reason": "forbidden_call"}
    for inp in test_inputs:
        out_cand = candidate_fn(inp)
        out_ref = ref_fn(inp)
        if len(out_cand) != len(out_ref):
            return {"correct": False, "speedup": 0.0, "fast_p": False, "reason": "shape_mismatch"}
        for u, v in zip(out_cand, out_ref):
            if math.isnan(u) or abs(u - v) > tol:
                return {"correct": False, "speedup": 0.0, "fast_p": False, "reason": "value_error"}
    speedup = baseline_ms / cand_ms
    return {"correct": True, "speedup": round(speedup, 3), "fast_p": speedup > speedup_p, "reason": "ok"}
```

审查捕获的新反例会自动沉淀进回归集反哺加固测评器；通过审查的核函数则经 AST 自动拆解为核函数定义、自动调优配置表、主机校验分派包装与独立单元测试四个规范组件注册入库。在公开评测上，以 KernelBench 为代表的基准[^745-kernelbench-ref]将真实负载按单算子、多算子融合序列、残差模块与完整模型骨干分为四级，并采用同时考核全测试集正确性与超越参考基线（如 PyTorch 原生或 `torch.compile`）$p$ 倍加速的联合指标 $\text{fast}_p$（全任务数记为 $M$，$\mathbb{I}$ 为示性函数）：

$$\text{fast}_p = \frac{1}{M} \sum_{i=1}^{M} \mathbb{I}\!\left(\text{correct}_i \land \frac{T_{\text{baseline}, i}}{T_{\text{candidate}, i}} > p\right)$$

这一联合定义杜绝了仅在极少数简单算子上侥幸算对却拉高平均加速比的统计失真。现有评测表明，带真机剖析闭环的智能体在单算子与常规融合序列上已能针对大批长尾算子生成匹敌甚至超越通用图编译器的块级核函数，而在跨层状态协同、动态稀疏路由与通信重叠等高阶复合算子上，算法等价重排与人类专家洞察仍不可替代。

[^745-kernelbench-ref]: KernelBench 由 Anne Ouyang、Simon Guo、Simran Arora 等人于 2025 年在《KernelBench: Can LLMs Write Efficient GPU Kernels?》中提出，确立了四级核函数生成评测体系与 $\text{fast}_p$ 联合指标。

以 Triton 与 TileLang 为代表的块级核函数语言将片上分块、在线归约、异或无冲突共享内存映射与多级软件流水凝练成了高产可移植的编程原语。紧接着的 7.4.6 将综合运用 7.4.2 的矩阵乘分块、7.4.4 的在线归约与本小节建立的块级流水思想，深入剖析大语言模型标志性复合算子分块注意力核函数（FlashAttention 系列）的数学推导与硬件演进。

## 参考来源

| 来源 | 文献或课程信息 | 对应内容 |
| --- | --- | --- |
| MAPL 2019 论文 | Philippe Tillet, Hsiang-Tsung Kung, David Cox, *Triton: An Intermediate Language and Compiler for Tiled Neural Network Computations*, ACM SIGPLAN MAPL, 2019 | 块级 SPMD 执行模型、尾块布尔掩码寻址语义与分块中间表示设计 |
| ASPLOS 2024 论文 | Jason Ansel et al., *PyTorch 2: Faster Machine Learning Through Dynamic Python Bytecode Transformation and Graph Compilation*, ACM ASPLOS, 2024 | TorchInductor 以 Triton 为目标语言的融合核函数生成、即时编译特化缓存与自动调优机制 |
| CMU 10-414/714 与 GPU Mode | 卡内基梅隆大学 *Deep Learning Systems* 课程讲义及 GPU Mode 开源社区专题讲座 | TTIR 到 TTGIR 分布式布局编码（`#blocked`、`#shared` 异或交错重排、`#mma`）、软件流水片上 SRAM 容量核算与四级分层排错方法 |
| TileLang 论文 | Lei Wang et al., *TileLang: A Composable Tiled Programming Model for AI Systems*, arXiv:2504.17577, 2025 | 显式层次化块操作语言、片上共享块与寄存器片段原语、组合布局代数推导及多级流水抽象 |
| KernelBench 论文 | Anne Ouyang, Simon Guo, Simran Arora et al., *KernelBench: Can LLMs Write Efficient GPU Kernels?*, arXiv:2502.10517, 2025 | 大语言模型与智能体核函数生成的四级评测基准、静态与动态反作弊审查陷阱及 $\text{fast}_p$ 联合评价指标 |
