# 测量与剖析

面对运行缓慢的复杂系统，凭直觉猜热点十有八九会猜错；粗糙失真的计时方式更会把优化引向反方向。冷缓存与首次缺页会引起首轮耗时剧烈抖动，硬件动态睿频与散热降频会带来跨轮次性能漂移，过重的代码插桩则因观察者效应（observer effect，测量探针自身开销显著扭曲被测系统原本的执行时序与热点占比）掩盖真实瓶颈。在中央处理器（central processing unit，简称 CPU，运行操作系统与调度逻辑的通用主机处理器）与图形处理器（graphics processing unit，简称 GPU，集成数千并行计算通道的吞吐型异构加速设备）协同的异构系统中，设备异步命令队列还会让朴素的主机计时器只测到几微秒的命令入队耗时，与毫秒级真实硬件执行时间相差数百倍。5.2.1 确立的延迟分位数与阿姆达尔定律加速比上界，完全依赖可靠的实测耗时分布作为输入。从时钟语义辨析、稳态基准测试逐层下钻至硬件计数器采样、跨层异步时间线与设备核函数（kernel，发射到加速设备上由海量硬件线程并行执行的底层计算例程）剖析，构成了系统性能工程的观测根基。

## 性能测量方法

准确测量的前提是选对时钟源。可移植操作系统接口（Portable Operating System Interface，简称 POSIX，统一类 Unix 内核调用规范的标准接口）中的系统实时日历时钟 `CLOCK_REALTIME`（对应 Python `time.time()`）旨在与现实挂钟对齐，受后台网络时间协议（Network Time Protocol，简称 NTP，通过网络同步本机日历时间的校时协议）拨动影响，随时可能向前跳变或向后回拨而测出负耗时，绝不可用于性能计时。度量任务经历的真实物理流逝时间，即墙钟时间（wall-clock time，任务从启动到完成在物理世界中流逝的总时长），必须选用自开机起严格单调递增的单调挂钟时钟 `CLOCK_MONOTONIC`（对应 Python `time.perf_counter()`）或隔绝频率微调的 `CLOCK_MONOTONIC_RAW`。

分析多线程与输入输出（input/output，简称 I/O，处理器与磁盘、网卡等外设交换数据的过程）负载时，还须区分单调墙钟时间与进程 CPU 时间 `CLOCK_PROCESS_CPUTIME_ID`。墙钟时间包含计算、锁等待、调度挂起与外设阻塞的全部物理跨度；进程 CPU 时间仅累加本进程所有线程实际占用核心执行用户态与内核态指令的核时总和，两者在阻塞与并行下的背离如下图所示。单线程执行 0.1 秒用户态计算、0.1 秒内核态调用并等待磁盘休眠 0.8 秒时，进程 CPU 时间仅 0.2 秒，墙钟时间则为 1.0 秒；反之，4 线程在 4 颗核心上满载并行 1.0 秒墙钟时间，进程 CPU 时间会累加至 4.0 秒。评估请求响应延迟与系统加速比一律以单调墙钟时间为准。

![单线程输入输出阻塞与四核并行计算下，单调墙钟时间同用户态及内核态进程 CPU 时间的度量背离关系。](fig/clock_divergence.svg){width=90%}

当待测片段缩短至几十纳秒的指令序列（如无锁环形队列单次入队或向量化寄存器微核）时，即便调用通过虚拟动态共享对象映射至用户态的系统时钟接口，单次调用本身仍需二十余纳秒开销，与待测代码处于同一量级。此时可直接在用户态读取处理器恒定速率时间戳计数器（invariant time stamp counter，简称 TSC，按独立于核心动态调频的固定参考晶振频率持续递增的 64 位硬件周期寄存器），再按标称参考频率折算为纳秒时长。在 3.2.4 介绍的乱序超标量流水线中，直接插入读取指令 `RDTSC` 可能被重排序缓冲提前到待测指令之前或推迟到后续代码之后执行，规范做法是在计时起点用加载栅栏 `LFENCE` 排空前序指令流后再执行 `RDTSC`，在计时终点使用串行化读取指令 `RDTSCP` 等待前序指令全部退休后读取计数值，并紧跟一条 `LFENCE` 阻止后续指令前移越界。

在异构加速器系统中，最隐蔽的计时陷阱源于主从异步执行。现代加速器通过异步流（stream，设备端按先进先出顺序执行核函数与传输命令的硬件队列）解耦提交与运算。CPU 主机调用一次张量算子时，驱动程序仅将启动描述符写入环形命令缓冲区便立即返回，主机入队通常仅需 5 至 15 微秒，设备端核函数则在此后数百微秒至数十毫秒内异步执行。未加同步直接用 `time.perf_counter()` 包裹算子调用，测出的只是微秒级入队耗时。消除异步失真有两条途径：一是在计时起止点显式调用流同步（如 `cudaStreamSynchronize` 或 `torch.cuda.synchronize()`）阻塞主机直至设备流排空，但高频同步会打断主机超前发射流水线；二是使用低扰动的设备流硬件事件（如 `cudaEventRecord`），在核函数入队前后向同一流插入起止标记，由加速器硬件在执行流经标记瞬间直接记录设备侧时间戳，事后查询起止事件的硬件时间差。

单次测量即便时钟正确也无法代表稳态性能。程序刚启动的前几轮迭代通常叠加四重冷启动瞬态开销：即时编译（just-in-time compilation，简称 JIT，运行期将字节码或计算图动态编译为原生机器码的机制）与算子分派初始化、4.1.9 介绍的首次触页缺页异常、3.3.1 介绍的各级缓存与地址转换旁路缓冲（translation lookaside buffer，简称 TLB，缓存虚拟页号到物理页框号映射的高速硬件表）冷缺失，以及动态电压与频率调节（dynamic voltage and frequency scaling，简称 DVFS，硬件按负载与温度动态升降核心电压与主频的功耗管理机制）从节能低频向睿频工作点的爬升延迟。反之，持续高压运行数分钟触及功耗散热上限后，芯片又会触发热节流降频。此外，Mytkowicz 等人证实，目标文件链接顺序或环境变量字节数改变引起的虚拟地址平移，会改变硬件缓存冲突与分支预测别名分布，造成逾 10% 的系统性耗时偏移[^522-mytkowicz-2009]。

[^522-mytkowicz-2009]: Todd Mytkowicz、Amer Diwan、Matthias Hauswirth 与 Peter F. Sweeney 于 2009 年在 ASPLOS 发表论文《Producing Wrong Data Without Doing Anything Obviously Wrong!》，证明链接次序与环境变量引发的地址偏移会显著扰动缓存与分支行为，确立了受控环境与统计分布汇报准则。

因此，规范测量必须锁定调频策略、绑定核心亲和性并关闭重型调试探针，先运行若干轮不计入统计的预热迭代（warmup），再于热稳态窗口连续采样，如下图所示。由于系统中断与后台抢占只会单向拉长耗时，实测分布天然呈右偏长尾，汇报应以抗毛刺的中位数（median）和四分位距（interquartile range，简称 IQR，第 75 与第 25 百分位数之差）为主，辅以算术均值与 95% 置信区间半宽。

![锁定调频策略并利用设备流硬件事件打点后，剔除前三轮冷启动预热样本并以中位数抵抗单向中断毛刺的稳态测量流程。](fig/steady_warmup.svg){width=90%}

下面的函数剔除冷启动预热样本，计算稳态序列的中位数、四分位距与 95% 置信区间半宽。

```python
def summarize_steady_timings(samples_us, warmup_runs=3):
    """剔除前若干轮冷启动预热样本，计算稳态耗时的中位数、四分位距与置信区间半宽。"""
    steady = sorted(samples_us[warmup_runs:])
    n = len(steady)
    mean_val = sum(steady) / n
    median_val = _percentile_sorted(steady, 0.50)
    iqr_val = _percentile_sorted(steady, 0.75) - _percentile_sorted(steady, 0.25)
    variance = sum((x - mean_val) ** 2 for x in steady) / max(n - 1, 1)
    ci95_half = 1.96 * math.sqrt(variance / n)
    return {"n": n, "median_us": round(median_val, 2), "iqr_us": round(iqr_val, 2),
            "mean_us": round(mean_val, 2), "ci95_half_us": round(ci95_half, 2)}
```

对实测微秒序列 `[6800.0, 3500.0, 2600.0, 2405.0, 2398.0, 2402.0, 3180.0, 2396.0, 2401.0]` 丢弃前 3 轮冷启动样本后，单次 3180.0 微秒的中断毛刺将算术均值拉高至 2530.33 微秒，而中位数稳定在 2401.5 微秒，四分位距仅为 5.5 微秒。

## 基准测试

为了跨不同硬件代际与软件栈开展可复现的横向对比，工业界建立了微基准测试、核心算子基准与端到端宏基准三级基准测试（benchmark，以受控代表性负载与统一规则量化对比系统性能的标准测试集）体系，如下表所示。

| 基准层级 | 被测系统粒度 | 代表套件或负载 | 评测价值与外推局限 |
| --- | --- | --- | --- |
| 微基准测试 | 单指令序列、缓存步长、锁原语或系统调用 | Google Benchmark、lmbench | 精准标定单一原语延迟，无法外推复杂系统总吞吐 |
| 核心算子基准 | 稠密线性代数与主存流式读写核心循环 | STREAM、LINPACK、矩阵乘基准 | 检验峰值算力与可持续带宽，不含调度与前后处理 |
| 端到端宏基准 | 完整编译器、数据库引擎、模型训练与推理服务 | SPEC CPU、TPC-C/H、MLPerf | 反映全栈真实吞吐率与尾延迟，部署与复现成本高 |

编写微基准测试（microbenchmark）最常见的缺陷是触发 2.4.3 介绍的死代码消除与常量折叠。若循环体反复累加局部变量却不在循环外消费该结果，优化编译器会判定循环无外部可见副作用而将其直接删空；若输入全为编译期字面量常数，编译器会在编译期直接算出标量结果。规范防范手段是在计时结束后校验输出累加和，或调用微基准框架的黑盒驻留原语（如 `benchmark::DoNotOptimize`，底层利用带寄存器与内存约束的空内联汇编强制保留计算结果，且零运行期额外指令开销）。核心算子基准（kernel benchmark）抽取领域最核心的内循环单独标定硬件上限，例如测量可持续主存带宽的 STREAM 向量操作基准、测量稠密浮点算力的 LINPACK，以及测试通用矩阵乘法（general matrix multiplication，简称 GEMM，执行稠密矩阵乘加的核心算子）有效吞吐的算子基准。

端到端宏基准测试（macrobenchmark）直接运行生产级应用。通用处理器评测广泛采用标准性能评估公司（Standard Performance Evaluation Corporation，简称 SPEC，维护标准化系统性能评测套件的国际组织）的 SPEC CPU 套件，先计算待测机在编译、物理仿真、视频编码等数十项程序上相对于参考机的单项加速比，再以几何平均值汇总；几何平均具有比例无基准偏移性质，更换哪台机器作参考分母都不会改变被测机器间的相对名次。数据库领域采用事务处理性能委员会（Transaction Processing Performance Council，简称 TPC，制定事务与分析数据库评测标准的机构）套件，同时考核事务吞吐、延迟分位数与单位吞吐总拥有成本。

面向人工智能全栈系统，MLPerf 训练与推理套件确立了行业标尺[^522-mattson-2020]。由于盲目放大批大小或降低数值精度虽能提升单步速度却可能损害模型收敛，MLPerf Training 统一以“训练到达规定验证集目标精度的端到端墙钟时间”为核心指标，并划分封闭赛道（Closed Division，锁定模型结构与超参数以纯粹对比软硬件系统栈）与开放赛道（Open Division，允许算法与架构协同创新）。MLPerf Inference 针对 8.2.1 讨论的不同部署形态区分离线批处理模式（Offline，考核无延迟约束下的最大可持续吞吐率）与在线服务模式（Server，按泊松过程随机注入请求，考核满足第 99 百分位尾延迟等服务质量（quality of service，简称 QoS，系统承诺的延迟上界等级契约）硬上限下的最大每秒有效查询率）。

[^522-mattson-2020]: Peter Mattson 等人于 2020 年在《IEEE Micro》发表论文《MLPerf, An Industry Standard Benchmark Suite for Machine Learning Performance》，确立了以收敛至目标精度的端到端墙钟时间与尾延迟约束下有效吞吐率为核心的评测规范。

解读跑分须警惕古德哈特定律（Goodhart's Law），即当单一测量指标沦为盲目迎合的目标时便会丧失代表性。常见评测失真包括针对固定跑分尺寸硬编码特化分支、脱离热稳态刷出短时超功耗脉冲分数、以芯片手册峰值算力冒充实测有效吞吐，以及只挑选单次极值汇报而隐瞒方差。

## CPU 剖析与性能计数器

基准测试量化了整体快慢，剖析（profiling，运行期采集各函数、指令与微结构资源消耗分布的动态诊断技术）则负责定位瓶颈所在。CPU 剖析按采集机制分为编译代码插桩与硬件统计采样，两者的运行扰动对比如下图所示。

![编译插桩在高频短函数首尾植入钩子引发时序膨胀，对比硬件性能监控单元零插桩运行并按周期溢出中断采样的开销差异。](fig/pmu_vs_inst.svg){width=90%}

编译代码插桩在每个函数首尾植入计时计数钩子（如 `-pg`），能精确记录全部调用次数，但几十纳秒的钩子开销对十余纳秒的高频短函数会带来数倍的观察者效应，严重扭曲热点排序。生产环境剖析器（如 Linux `perf` 以及基于扩展伯克利包过滤器（extended Berkeley Packet Filter，简称 eBPF，在内核沙箱验证保护下安全运行事件追踪字节码的内核虚拟机机制）的动态追踪工具）普遍采用依托硬件性能监控单元（performance monitoring unit，简称 PMU，核心内部专门监测流水线与缓存硬件事件的电路模块）的统计采样。核心内的性能监控计数器（performance monitoring counter，简称 PMC，由硬件每周期零开销旁路累加指定微结构事件的专用寄存器）按预设阈值每累计 $K$ 次周期、缓存缺失或分支误预测事件（常取 99 或 997 赫兹等非整百频率以避开操作系统百赫兹定时器拍频锁相）触发一次溢出中断，由内核记录当时的程序计数器（program counter，简称 PC，存放当前执行指令地址的寄存器）并回溯调用栈。在乱序流水线中，从事件溢出到精确停靠在某条架构指令边界响应中断存在数条至数十条指令的滞后，称为采样滑移（skid），常令引发长延迟主存加载缺失的读取指令逃过记录，反而使紧随其后等待数据的消费指令背上高额采样计数。现代处理器为此提供硬件精确事件采样机制，包括 Intel 的基于事件的精确采样（precise event-based sampling，简称 PEBS，在触发溢出后的下一条同类事件微指令退休瞬间由硬件微码直接把精确架构状态与指令地址写入专用内存缓冲区的硬件电路）与 AMD 的基于指令的采样（instruction-based sampling，简称 IBS，随机抽选流水线中的单条取指或执行指令全程记录其译码、缓存延迟与退休地址的硬件采样机制），将采样地址偏差彻底收敛至零。此外，单颗物理核心内可同时开启的可编程 PMC 寄存器通常仅有 4 至 8 个；当用户一次订阅十余项硬件事件时，内核会按毫秒级时间片轮流分时复用物理计数器并按生效时长比例外推总数，因此高精度微基准应每次只绑定不超过物理计数器数目的事件组，避免分时复用引入插值噪声。

为直观呈现数万条深层调用栈样本的汇聚比例，Brendan Gregg 提出了火焰图（Flame Graph），其几何编码如下图所示[^522-gregg-2016]。纵轴自底向上表示调用栈深度，父函数托举子函数；横轴在每一层按函数名字母序折叠归并相同祖先调用前缀，因此横轴绝不代表时间先后，每个框的水平宽度严格正比于该调用前缀占总样本的比例。底层宽框仅说明函数连同子孙合计耗时多，唯有处于最顶层且无子函数遮盖的“宽平顶高原”（如占 50% 宽度的 `gemm_pack`）才代表直接消耗核心周期的自身热点。

[^522-gregg-2016]: Brendan Gregg 于 2016 年在《Communications of the ACM》第 59 卷第 6 期发表论文《The Flame Graph》，系统阐述了调用栈前缀归并折叠算法与宽平顶热点判读准则。

![按字母序折叠归并相同调用前缀的统计采样火焰图，其中横轴框宽编码采样周期占比，无子函数遮盖的顶层宽平顶指示自身热点。](fig/flame_graph.svg){width=90%}

下面的函数实现了调用栈前缀折叠宽度与栈顶自身热点占比核算。

```python
def aggregate_flame_stacks(sampled_stacks):
    """将采样得到的调用栈序列聚合为前缀包含占比与栈顶自身热点占比。"""
    total = len(sampled_stacks)
    prefix_hits, self_hits = {}, {}
    for stack in sampled_stacks:
        for depth in range(1, len(stack) + 1):
            prefix = tuple(stack[:depth])
            prefix_hits[prefix] = prefix_hits.get(prefix, 0) + 1
        self_hits[stack[-1]] = self_hits.get(stack[-1], 0) + 1
    widths = {p: round(prefix_hits[p] / total, 4) for p in sorted(prefix_hits)}
    hotspots = {fn: round(cnt / total, 4) for fn, cnt in sorted(self_hits.items())}
    return {"widths": widths, "self_hotspots": hotspots}
```

对 10 条采样调用栈按正序或逆序聚合，均得出完全一致的前缀框宽（`train_step` 占 90%）与平顶自身热点（`gemm_pack` 占 50%），直接验证了火焰图与采样时间顺序无关。需要留意的是，基于核心周期采样的在核火焰图只记录正在处理器核心上运行的活跃线程；若多线程程序因激烈争抢互斥锁、等待条件变量或同步读写磁盘而长期处于睡眠挂起状态，在核采样几乎抓不到阻塞路径，此时必须配合在内核调度器上下文切换点记录睡眠挂起时长的离核火焰图（Off-CPU Flame Graph），将“在核繁忙”与“离核等待”拼合为完整的墙钟时间拼图。

锁定热点函数后，还需查明它受困于何种微结构停顿。针对零散查阅百余种 PMU 计数器难以分清主次的问题，Ahmad Yasin 提出了自顶向下微架构分析方法（top-down microarchitecture analysis method，简称 TMA 或 TMAM，基于超标量发射槽位守恒逐层下钻定位微结构停顿根源的结构化剖析体系）[^522-yasin-2014]。衔接 3.2.3 至 3.2.5 的超标量原理，设核心前端向后端交付微指令（micro-operation，简称 uop，架构指令经译码拆分后供乱序引擎调度的内部操作单元）的发射宽度为 $W$，在 $C_{\text{total}}$ 个核心周期内共提供 $N = W \times C_{\text{total}}$ 个发射槽位。TMAM 在一级将全部槽位守恒划分为四类互斥份额，再沿瓶颈分支二级下钻，如下图所示。

[^522-yasin-2014]: Ahmad Yasin 于 2014 年在 IEEE ISPASS 发表论文《A Top-Down Method for Performance Analysis and Counters Architecture》，建立了超标量流水线槽位守恒分解树与分层计数器架构。

![自顶向下微架构分析方法将超标量总发射槽位一级守恒划分为四类份额，并沿后端受限分支二级下钻定位访存受限瓶颈。](fig/tmam_tree.svg){width=90%}

一级四类份额中，提交槽位（Retiring）为顺利执行并从重排序缓冲（reorder buffer，简称 ROB，按程序顺序跟踪在途微指令并依次提交状态的硬件环形队列）正常退休的有效微指令占比；错误推测（Bad Speculation）为分支误预测或访存违例导致被冲刷丢弃的已发射微指令加上前端恢复气泡占比；前端受限（Frontend Bound）为后端尚有余量而前端因指令缓存缺失或译码受阻未能送出微指令的饥饿槽位占比；后端受限（Backend Bound）为前端已备妥微指令而后端因队列或运算端口满载无法接收的停顿槽位占比。二级按后端停顿周期内是否存在阻塞访存，将后端受限进一步拆分为等待各级缓存与主存的访存受限（Memory Bound）以及受困于运算端口争用或长依赖链的核心受限（Core Bound）。

下面的函数依据微架构计数器读数完成一级四项槽位守恒核算与二级后端瓶颈归因。

```python
def classify_tmam_slots(total_cycles, issue_width, retired_uops, recovery_bubbles,
                        issued_uops, frontend_stall_slots, mem_stall_cycles, backend_stall_cycles):
    """按自顶向下微结构分析方法将超标量总发射槽位分解为四类一级占比与两类后端子项。"""
    total_slots = float(total_cycles * issue_width)
    retiring = retired_uops / total_slots
    bad_spec = (issued_uops - retired_uops + recovery_bubbles) / total_slots
    frontend = frontend_stall_slots / total_slots
    backend = max(0.0, 1.0 - (retiring + bad_spec + frontend))
    memory_bound = backend * min(1.0, mem_stall_cycles / max(backend_stall_cycles, 1))
    core_bound = backend - memory_bound
    scores = [("retiring", retiring), ("bad_speculation", bad_spec),
              ("frontend_bound", frontend), ("memory_bound", memory_bound), ("core_bound", core_bound)]
    return {"retiring": round(retiring, 4), "bad_speculation": round(bad_spec, 4),
            "frontend_bound": round(frontend, 4), "backend_bound": round(backend, 4),
            "memory_bound": round(memory_bound, 4), "core_bound": round(core_bound, 4),
            "primary_bottleneck": max(scores, key=lambda x: x[1])[0]}
```

四发射核心在 1000 个周期（4000 个槽位）内若测得 `retired_uops` 取 1000、`issued_uops` 取 1280、`recovery_bubbles` 取 120、`frontend_stall_slots` 取 400，则提交占 25%、错误推测占 10%、前端受限占 10%、后端受限占 55%；结合 550 个后端停顿周期中有 420 个周期等待访存，二级算出访存受限达 42%、核心受限为 13%，指示应优先实施 5.2.6 的缓存局部性优化。反之，若一段标量浮点循环测出提交槽位高达 75% 以上而程序依然偏慢，说明流水线并未停顿，慢因在于每条标量指令处理的数据宽度太窄导致总退休微指令数庞大，此时唯有改用 5.2.5 的单指令多数据向量化指令，把完成同等数学任务所需的总微指令数成倍削减，才能突破提交槽位上限。

## 深度学习程序的时间线剖析

深度学习训练与推理横跨多层异步硬件队列，单看 CPU 火焰图既看不见线程离核阻塞，也看不清跨设备依赖。一次分布式训练步协同推进四条轨道：CPU 主机线程执行 Python 算子分派、C++ 形状检查、显存池分配与驱动命令提交；外围组件高速互连（Peripheral Component Interconnect Express，简称 PCIe，连接主机处理器与外部高速加速卡的点对点串行总线）上的直接内存访问（direct memory access，简称 DMA，无需 CPU 逐字节搬运即可在主存与显存间异步批量直传的硬件引擎）负责主机至设备（H2D）与设备至主机（D2H）拷贝；设备计算流执行前反向核函数；集合通信流依托 NVIDIA 集合通信库（NVIDIA Collective Communications Library，简称 NCCL，面向多卡拓扑优化的跨设备通信库）并发执行全归约（All-Reduce，将各卡局部梯度求和后同步回每张卡的集合通信原语，详见 8.1.2）。跨层多泳道时间线剖析器（如 PyTorch `torch.profiler`、Perfetto 与 Nsight Systems）在统一单调时间轴上并列绘制上述泳道，并通过发射关联号将主机算子调用与设备核函数连线配对，以定位端到端关键路径（critical path，并发依赖图中无法被并行分支掩盖的最长串行耗时链），如下图所示。

![跨层多泳道时间线对齐主机分派、锁页 DMA 传输、设备计算与集合通信四条异步流，暴露发射气泡、隐式同步空窗与通信缺口。](fig/async_timeline.svg){width=92%}

跨层时间线可直观识别四类典型协同病灶。第一类是主机受限的发射气泡（host-bound launch bubbles），当网络充斥仅运行 3 至 8 微秒的细粒度逐元素小算子，而主机 Python 动态分派与驱动入队却需 20 至 35 微秒时，主机提交速率低于设备核函数退出速率，令计算流呈现窄核函数夹杂宽空白间隙的梳状饥饿，需通过 7.4.5 的算子融合将多步运算合并为单次核函数启动，或借助计算图整体捕获重放（CUDA Graphs）把整段迭代的数百次入队合并为单次底层图发射。第二类是隐式主从同步空窗，在训练循环内调用 `loss.item()`、打印设备张量、调用 `.cpu()` 拷回标量或拿设备张量做主机条件判断，都会强制触发全流阻塞同步并冻结 CPU 主机线程，待此前积压在设备队列里的核函数全部跑完后主机才恢复分派，在设备流上制造明显的空闲断层，工程上应改为在设备端异步累加标量并每隔数十步批量读取一次。第三类是可分页内存传输阻塞，结合 4.1.9 虚拟内存机制，普通可分页主机内存随时可能被内核换出，DMA 硬件引擎无法直接对其发起异步直传，驱动被迫先占用 CPU 将数据同步复制进内部临时锁页缓冲区；唯有预先分配禁止换出的页锁定内存并启用异步传输（`pin_memory=True` 配合 `non_blocking=True`），DMA 传输流才能与主机分派及设备计算完全并行。第四类是计算与通信暴露缺口，数据并行反向传播中顶层参数率先算出梯度后即可在独立通信流异步启动分桶 All-Reduce，与计算流继续向输入侧推进的底层反向核函数重叠；若梯度分桶过大导致首包通信启动过晚，迭代尾部未被反向计算掩盖的通信尾巴便会直接计入端到端关键路径。

下面的函数对主机入队、设备计算流与集合通信流区间做归并核算，对比朴素主机计时与真实端到端跨度，并量化发射气泡与计算通信重叠率。

```python
def analyze_async_timeline(host_enqueues, compute_kernels, comm_ops):
    """对比主机异步入队计时与真实异构端到端耗时，并核算发射气泡与计算通信重叠率。"""
    comp, comm = _merge_intervals(compute_kernels), _merge_intervals(comm_ops)
    t0 = min(s for s, _ in host_enqueues)
    naive_host_us = max(e for _, e in host_enqueues) - t0
    true_e2e_us = max([e for _, e in comp] + [e for _, e in comm] + [e for _, e in host_enqueues]) - t0
    host_bubble_us = sum(comp[i][0] - comp[i - 1][1] for i in range(1, len(comp)))
    overlap_us = sum(max(0.0, min(ke, ce) - max(ks, cs)) for ks, ke in comp for cs, ce in comm)
    comm_total_us = sum(e - s for s, e in comm)
    ratio = (overlap_us / comm_total_us) if comm_total_us > 0 else 0.0
    return {"naive_host_us": round(naive_host_us, 2), "true_e2e_us": round(true_e2e_us, 2),
            "host_bubble_us": round(host_bubble_us, 2), "overlap_us": round(overlap_us, 2),
            "comm_overlap_ratio": round(ratio, 4)}
```

对于主机入队 `[(0.0, 10.0), (45.0, 55.0), (60.0, 70.0)]`、计算流 `[(12.0, 30.0), (58.0, 180.0), (185.0, 310.0)]` 与通信流 `[(200.0, 360.0)]` 微秒轨迹，主机 70.0 微秒即返回，真实端到端跨度达 360.0 微秒；计算流累计暴露 28.0 加 5.0 共 33.0 微秒发射气泡；160.0 微秒集合通信中有 110.0 微秒被反向计算掩盖，重叠率 68.75%，尾部暴露 50.0 微秒关键路径通信。

## 核函数级剖析与调试

当时间线锁定某几个设备核函数占据主要耗时或引发并发数值故障时，需调用核函数级硬件剖析器（如 NVIDIA Nsight Compute、AMD `rocprof` 与昇腾 Ascend Profiler）及并发卫士下沉至核内。受限于单次运行可同时开启的物理计数器路数，核函数剖析器会自动备份输入显存并重放目标核函数数次至十余次以收齐全部指标，工程上应先由时间线筛出前二至三个热点核函数再定向剖析。核内硬件剖析与并发排错路径如下图所示。

![核函数级硬件剖析串联峰值吞吐占比、线程束停顿与扇区合并效率，配合并发卫士与源码映射归约定位越界、竞争及非数值首现语句。](fig/kernel_diagnosis.svg){width=90%}

核函数性能诊断分三步递进。第一步审视算力与存储子系统的峰值吞吐百分比（speed of light percentage，简称 SOL，实测算力或带宽占芯片硬件物理峰值的百分比，与 5.2.3 的 Roofline 模型直接对应），若算力 SOL 超过六七成且显著高于显存占比则属计算受限，若高带宽显存（high bandwidth memory，简称 HBM，立体堆叠封装在加速芯片旁以提供每秒数太字节带宽的片外显存）SOL 逼近上限而算力低迷则属片外访存受限，若两项 SOL 均不足两三成则指向并发线程块不足引起的低占用率或高频同步延迟受限。第二步查阅线程束停顿原因，主流 GPU 每 32 条相邻硬件线程组成一个锁步调度的线程束（warp，详见 5.3.2），其中长记分牌停顿（Long Scoreboard）代表指令源寄存器正在等待片外显存读取返回，短记分牌停顿（Short Scoreboard）代表等待片上共享内存（由静态随机存取存储器（static random-access memory，简称 SRAM，低延迟高速片上晶体管存储阵列）构成，供同一线程块内线程高速共享读写）或特殊数学单元输出，屏障停顿（Barrier）代表先完成的线程束在块级栅栏处等待慢速线程束，存储输入输出节流（MIO Throttle）多由共享内存多体交叉存储体冲突引起队列拥塞。第三步核查全局显存合并效率与寄存器配额权衡，全局显存以 32 字节扇区（sector）为最小物理传输粒度，32 条通道连续对齐读取 128 字节单精度数据仅需激活 4 个扇区，理想字节除以实传扇区字节所得的合并效率为 100%；若按列主序大跨步分散落入 32 个互不相邻的独立扇区，实传字节膨胀至 1024 字节，合并效率跌至 12.5%，八成七以上物理带宽浪费在无用填充字节上。同时每个流式多处理器拥有的物理寄存器总量恒定，单线程占用寄存器越多，可并发驻留掩盖访存延迟的活跃线程束上限（即理论占用率）就越低；一旦单线程局部变量超出硬件单线程寄存器上限，编译器更会将其溢出至物理介质位于片外显存的局部存储（local memory），在内层热点循环中激发出高昂的寄存器溢出往返流量。

下面的函数联合峰值吞吐占比、长短记分牌停顿、扇区合并效率与溢出字节数，区分计算受限与两类处方迥异的访存受限。

```python
def diagnose_kernel_profile(compute_sol_pct, mem_sol_pct, long_sb_pct, short_sb_pct,
                            ideal_bytes, sector_bytes, spilled_bytes=0):
    """结合峰值吞吐占比、线程束停顿分布、合并访存效率与寄存器溢出量诊断核函数瓶颈。"""
    coalescing_eff = ideal_bytes / max(sector_bytes, 1)
    if compute_sol_pct >= 65.0 and compute_sol_pct >= mem_sol_pct:
        regime = "compute_bound"
    elif mem_sol_pct >= 60.0 or long_sb_pct >= 35.0:
        regime = "uncoalesced_memory_bound" if coalescing_eff < 0.5 else "bandwidth_memory_bound"
    elif short_sb_pct >= 30.0:
        regime = "shared_or_short_latency_bound"
    else:
        regime = "latency_or_occupancy_bound"
    return {"regime": regime, "coalescing_eff": round(coalescing_eff, 4),
            "has_register_spill": spilled_bytes > 0}
```

跨步访存核函数在算力 SOL 14.0%、显存 SOL 72.0%、长记分牌 58.0%、理想 4096 字节对应实传 32768 字节且含 64 字节溢出时，被准确归入合并效率 12.5% 的未合并访存受限；经片上分块消除跨步与溢出后，算力 SOL 升至 81.0%，转入计算受限状态。

在并发正确性调试上，设备端数万线程并发交错，单线程断点会改变调度时序而掩盖 5.1.4 讨论的数据竞争，且越界写常延迟至后续主机同步时才报笼统异步错误。工程上依托硬件辅助并发卫士（如 Compute Sanitizer）排错：`memcheck` 逐指令拦截越界与未对齐读写并报告精确三维线程块与线程坐标；`racecheck` 追踪共享内存缺少同步保护的读写与写写冲突；`synccheck` 拦截分支发散路径上仅部分线程到达块级屏障的非法同步。针对低精度融合算子中极易传染扩散的非数值（not a number，简称 NaN，表示零除零等未定义结果的特殊浮点位模式）与无穷大（infinity，简称 Inf，超出有限表示范围的特殊浮点位模式）异常，现代算子调试器（如 7.4.5 介绍的分层排错栈与 FlagPrism）在编译期建立源码语句静态映射表，并在核内浮点语句后织入轻量有限性检测与线程束布尔归约，运行后直接锁定首条产生 NaN 或 Inf 的核内语句、尾块掩码缺陷与异常线程坐标。

有了本小节建立的稳态计时、硬件计数器流量采集与跨层瓶颈归因工具链，下一小节 5.2.3 将把实测有效浮点运算量、各级存储搬运字节数与稳态耗时统一纳入 Roofline 屋顶线模型，为通用算子与大模型负载建立定量的算力带宽性能上界。

## 参考来源

| 来源 | 文献或手册 | 核心内容 |
| --- | --- | --- |
| ASPLOS 2009 | Todd Mytkowicz, Amer Diwan, Matthias Hauswirth, Peter F. Sweeney, *Producing Wrong Data Without Doing Anything Obviously Wrong!* | 内存布局偏移对微结构测量的系统性扰动与多轮统计分布实验准则 |
| IEEE Micro 2020 | Peter Mattson et al., *MLPerf, An Industry Standard Benchmark Suite for Machine Learning Performance* | 目标精度端到端收敛时间、封闭与开放赛道及尾延迟服务质量推理评测体系 |
| CACM 2016 | Brendan Gregg, *The Flame Graph* (Communications of the ACM, Vol. 59, No. 6) | 硬件计数器周期采样、调用栈前缀归并折叠算法与宽平顶热点判读准则 |
| IEEE ISPASS 2014 | Ahmad Yasin, *A Top-Down Method for Performance Analysis and Counters Architecture* | 超标量发射流水线槽位一级四分类守恒分解与多级微架构瓶颈定位树 |
| NVIDIA 官方文档 | *Nsight Systems User Guide*, *Nsight Compute Profiling Guide*, *Compute Sanitizer Documentation* | 异构多泳道时间线追踪、核函数吞吐与线程束停顿归因及并发访存竞争检测机制 |
