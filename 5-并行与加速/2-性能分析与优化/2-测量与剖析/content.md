# 测量与剖析

在 5.2.1 中，我们确立了延迟、吞吐率、尾延迟分位数等核心性能指标，并推导出阿姆达尔定律给出的理论加速比上界。这套定量定律能否指导真实的系统优化，取决于输入定律的那组耗时占比是否准确可靠。在现代多核处理器与异构加速器协同工作的系统中，操作系统抢占、动态调频、首次缺页异常与缓存冷启动会让同一段计算在相邻轮次间相差数倍；异构加速器的异步命令队列机制更会让朴素的 CPU 主机侧计时器只测到几微秒的命令入队开销，得出与真实硬件执行耗时相差数百倍的失真结论。即便总耗时测量无误，面对跨越 Python 框架、C++ 运行时、设备驱动与底层并行核函数的多层软件栈，开发者仍需掌握一套自顶向下逐层下钻的剖析（profiling）与调试方法，将耗时与故障精确归因到具体代码路径与微结构资源。

沿用前序章节约定，本小节提及“主机”时均指运行操作系统与调度代码的 CPU 主机，提及“设备”时指图形处理器（graphics processing unit，简称 GPU）或专用人工智能加速卡，提及“核函数”（kernel）时指发射到设备上由大量硬件线程并行执行的底层程序单元。本小节按由外及内的观测层次展开，整体逻辑如下图所示。

![本小节的逻辑结构导图。从阿姆达尔定律依赖准确实测输入与异构系统易生测量失真的矛盾出发，依次推进至稳态测量与基准测试、CPU 采样剖析与微结构槽位分解、深度学习多泳道时间线剖析以及核函数级硬件剖析与并发调试。](fig/roadmap.svg){width=94%}

全节前两部分将首先建立严谨的性能测量规程与分层基准测试体系，辨析软件与硬件时钟源语义，解决异构异步计时陷阱与冷启动热漂移干扰，并梳理从微基准防死代码消除到 SPEC、TPC 与 MLPerf 行业标准套件的设计规范；随后深入 CPU 主机内部，对比代码插桩与硬件性能监控单元统计采样的观测开销，结合 3.2.3 至 3.2.5 的微结构知识讲解火焰图判读与自顶向下微结构槽位分解方法。

后两部分将把视野拓展至异构深度学习全栈。时间线剖析部分将串联 Python 分派、C++ 运行时、直接内存访问传输流、设备计算流与集合通信流，诊断主机发射气泡、隐式同步停顿、可分页传输阻塞与通信暴露缺口；核函数剖析与调试部分将下沉至单个设备核函数内部，讲解如何联合峰值吞吐百分比、线程束停顿原因、扇区合并效率与寄存器溢出定位微架构瓶颈，并借助并发访存卫士与语句级异常溯源定位越界、竞争及非数值错误。

读完本小节，读者应当能够区分单调挂钟时钟、进程 CPU 时间与硬件周期计数器，利用设备流事件结合预热与中位数统计量准异步加速器耗时；能够防范微基准死代码消除陷阱，阐明 MLPerf 封闭与开放赛道及尾延迟服务质量约束的评测逻辑；能够判读统计采样火焰图并运用自顶向下微结构分析方法核算超标量流水线槽位瓶颈；能够从深度学习多泳道时间线中定位主机发射气泡、隐式同步与通信缺口，并运用核函数剖析指标与并发卫士诊断访存效率、线程束停顿与并发数值故障（正文末尾附有简明参考解答，供学完对照自检）。

## 性能测量方法

准确测量的前提是选对时钟源。系统实时日历时钟（如 POSIX `CLOCK_REALTIME` 或 Python `time.time()`）受网络时间协议（Network Time Protocol，简称 NTP）后台校时影响，可能发生向前或向后的突变，绝不可用于性能计时。测量任务经历的真实物理流逝时间（wall-clock time）必须选用自开机起严格单调递增的单调挂钟时钟 `CLOCK_MONOTONIC`（对应 Python `time.perf_counter()`）或不受频率微调干扰的 `CLOCK_MONOTONIC_RAW`。单调挂钟时间与进程 CPU 时间（`CLOCK_PROCESS_CPUTIME_ID`）度量维度不同。单调挂钟时间包含等待磁盘网络输入输出、锁阻塞与调度挂起的全部物理时长；进程 CPU 时间则累加本进程所有线程实际占用处理器核心的核时（例如 16 线程满载运行 1 秒挂钟时间会累计约 16 秒进程 CPU 时间，而休眠等待 0.9 秒的单线程程序仅有 0.1 秒 CPU 时间）。评估响应延迟与系统加速比一律以单调挂钟时间为准。当待测片段缩短至数十纳秒级指令序列时，为避开系统调用开销，可直接读取处理器恒定速率时间戳计数器（invariant Time Stamp Counter，简称 TSC），它以独立于核心调频的固定参考频率递增；在 3.2.4 介绍的乱序流水线中，读取指令 `RDTSC` 必须配合串行化屏障（如起始处 `LFENCE` 加 `RDTSC`、结束处 `RDTSCP`）排空重排序缓冲，防止计时指令越过待测代码边界。

在异构加速器系统中，最隐蔽的测量错误来自主从异步执行机制。现代加速器依托异步流（stream，即设备上按先进先出顺序执行命令的硬件队列）解耦主从协同。当 CPU 主机调用一次核函数启动接口或深度学习张量算子时，驱动程序仅将启动描述符写入命令环形缓冲区便立即返回，主机侧入队通常仅耗时 5 至 15 微秒，而设备端核函数在此后数百微秒至数十毫秒内异步运行。若在未同步状态下直接用主机侧 `time.perf_counter()` 包裹算子调用，测得的仅是微秒级主机入队开销。消除异步失真有两种规范手段，其机理与稳态统计规程如下图所示。一种是在计时起止点显式调用流同步（如 `cudaStreamSynchronize` 或 `torch.cuda.synchronize()`）阻塞主机直至设备队列排空，但频繁同步会打断主机超前发射流水线；另一种更精准低扰动的手段是使用设备流硬件事件（如 `cudaEventRecord`），在核函数入队前后向同一异步流插入起止事件标记，由加速器片上硬件时钟在执行流经标记的瞬间直接打下设备时间戳，事后查询起止事件的硬件时间差。

![异构加速器异步执行下的主机侧计时陷阱以及多轮测量的预热丢弃与稳态分位数汇报规程。上半部对比仅包裹异步发射得到的微秒级入队耗时与基于设备流事件记录的真实核函数耗时；下半部展示剔除即时编译、缺页、缓存冷启动与频率爬升样本后采用中位数抵抗系统中断毛刺。](fig/async_timing.svg){width=94%}

单次计时即便时钟正确也无法代表稳态性能。程序冷启动的前几轮迭代通常叠加四重瞬态开销，包括即时编译（JIT）与算子分派初始化、4.1.9 介绍的虚拟内存首次触碰缺页异常（page fault）、3.3.1 介绍的各级缓存与地址转换旁路缓冲冷启动缺失，以及硬件动态电压与频率调节（Dynamic Voltage and Frequency Scaling，简称 DVFS）从节能低频向睿频工作点的爬升延迟。反之，持续满载数分钟触及功耗或散热上限后，芯片又会触发热节流降频（thermal throttling）。此外，Mytkowicz 等人的实证研究表明，链接顺序或环境变量长度改变引起的栈与代码段地址平移，都会改变硬件缓存冲突与分支预测别名分布并造成显著耗时偏移[^mytkowicz-asplos09]。

[^mytkowicz-asplos09]: Todd Mytkowicz、Amer Diwan、Matthias Hauswirth 与 Peter F. Sweeney 于 2009 年在 ASPLOS 会议发表论文《Producing Wrong Data Without Doing Anything Obviously Wrong!》，证明目标文件链接次序与进程环境变量字节数引发的内存地址偏移会显著改变微结构缓存与分支行为，确立了随机化或受控汇报多轮统计分布的实验准则。

因此，标准测量流程必须先运行若干轮不计入结果的预热迭代（warmup），关闭调试日志与高频探针以避免观察者效应（observer effect），再于热稳态窗口采集多轮样本。由于系统中断与后台抢占只会单向拉长耗时，实测分布天然右偏，工程汇报应以抗离群毛刺的中位数（median）和四分位距（interquartile range，简称 IQR，即第 75 与第 25 百分位数之差）为主，辅以均值与 95% 置信区间半宽。

此处选取包含 3 轮冷启动预热与 6 轮稳态采样的核函数微秒耗时序列作为示例。之所以选择这组含冷启动阶梯与单次中断毛刺的序列，是因为它直观展示了预热裁剪与分位数统计对右偏噪声的抑制作用（完整代码与测试见本小节目录 `code/profiler_sim.py` 与 `code/test.py`）。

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

对序列 `[6800.0, 3500.0, 2600.0, 2405.0, 2398.0, 2402.0, 3180.0, 2396.0, 2401.0]` 丢弃前 3 轮预热后，单次 `3180.0` 微秒的中断毛刺将算术均值拉高至 `2530.33` 微秒，而中位数稳定在 `2401.5` 微秒，四分位距仅为 `5.5` 微秒。

## 基准测试

为了跨硬件与软件版本开展可复现的横向对比，工业界建立了由微基准测试、核心算子基准与端到端宏基准组成的三级基准测试（benchmark）体系，如下表所示。

| 基准层级 | 被测范围 | 代表套件或程序 | 评测价值与主要局限 |
| --- | --- | --- | --- |
| 微基准测试 | 单指令序列、缓存步长、锁原语或系统调用 | Google Benchmark、lmbench | 精确标定单一原语延迟，无法外推复杂系统总体吞吐 |
| 核心算子基准 | 密集线性代数与主存带宽核心循环 | STREAM、LINPACK、GEMM 基准 | 检验算力上限与可持续带宽，不含调度与前后处理开销 |
| 端到端宏基准 | 完整编译器、数据库引擎、模型训练与推理服务 | SPEC CPU、TPC-C/H、MLPerf | 反映全栈真实业务吞吐与尾延迟，部署与复现成本较高 |

编写微基准测试（microbenchmark）最常见的缺陷是触发 2.4.3 介绍的死代码消除（dead-code elimination）与常量折叠（constant folding）。若待测循环反复计算局部变量却不在循环外读取它，优化编译器会判定该计算无外部可见副作用而将整段循环直接删空；若输入全为编译期字面量常数，编译器会在编译期直接算出标量结果。规范防范手段是在计时区间结束后输出或校验累加结果，或者调用微基准框架的黑盒消费原语（如 `benchmark::DoNotOptimize`，底层利用带内存与寄存器约束的空内联汇编强制编译器保留结果寄存器，同时零额外运行期指令开销）。核心算子基准（kernel benchmark）抽取领域最核心的计算密集子程序，例如测量可持续主存带宽的 STREAM 向量三元组循环与测量稠密浮点算力的 LINPACK。

端到端宏基准测试（macrobenchmark）直接运行真实生产级负载。通用处理器评测采用 SPEC CPU 套件，涵盖编译、物理仿真、视频编码等数十项大型程序，计算待测机相对于参考机的单项加速比并以几何平均值（geometric mean）汇总，从而保证任意更换参考基准机均不改变被测机器间的相对名次。数据库领域采用 TPC 系列套件，同时考核事务吞吐量、响应延迟分位数与单位成本性价比。面向人工智能全栈系统，MLPerf 训练与推理套件确立了行业公认标尺[^mlperf-micro20]。鉴于改用大批量或低精度可能提速单步执行却损害收敛，MLPerf Training 统一以“训练到达规定验证集目标精度的端到端时间”为核心指标，并划分封闭赛道（Closed Division，锁定模型结构与超参数以公平对比软硬件系统栈）与开放赛道（Open Division，允许算法与架构自由协同创新）。MLPerf Inference 针对不同服务形态（详见 8.2.1）区分离线批处理模式（Offline，考核最大可持续吞吐率）与在线服务模式（Server，按泊松过程随机注入请求，考核在满足 P99 等尾延迟服务质量 QoS 硬上限前提下的最大有效查询吞吐率）。

[^mlperf-micro20]: Peter Mattson 等人于 2020 年在《IEEE Micro》发表论文《MLPerf, An Industry Standard Benchmark Suite for Machine Learning Performance》，确立了机器学习系统以收敛至目标精度的端到端时间与尾延迟约束下有效吞吐率为核心的基准评测规范。

审视基准分数须警惕古德哈特定律（Goodhart's Law），即当单一测量指标沦为追逐目标时便容易因针对性迎合而失去代表性。典型评测谬误包括仅针对固定跑分尺寸硬编码特化核函数、脱离热稳态刷出瞬时脉冲分数、以理论峰值算力替代实测有效吞吐，以及只挑选最快单次极值汇报而隐瞒方差。

## CPU 剖析与性能计数器

定位主机程序热点与微结构瓶颈依赖 CPU 剖析技术，按采集原理分为代码插桩（instrumentation）与统计事件采样（statistical sampling）。代码插桩在函数出入口植入计时计数指令，能精确记录全部调用次数，但对几十纳秒的短小高频函数会引入数倍于函数本身的观测开销并严重扭曲热点排序。生产环境剖析器（如 Linux `perf` 与 eBPF 动态追踪工具）普遍采用依托硬件性能监控单元（Performance Monitoring Unit，简称 PMU）的统计采样。核心内的性能监控计数器（Performance Monitoring Counters，简称 PMC）在硬件层面零开销累加时钟周期、退休指令、缓存缺失或分支误预测等事件；设定每累计 $K$ 次事件触发一次溢出中断（或取 `99`、`997` 赫兹等非整百采样频率以避开系统定时器拍频锁相），内核中断处理程序随即记录当时的指令指针（PC）并回溯函数调用栈。在 3.2.4 介绍的乱序超标量流水线中，从事件溢出到流水线精确停靠在某条指令边界响应中断存在若干条指令的滞后，称为采样滑移（skid），常使长延迟加载指令的样本落在紧随其后的消费指令上；现代处理器为此提供硬件精确事件采样（如 Intel PEBS 与 AMD IBS），在触发事件的微指令提交瞬间由硬件直接锁存精确指令地址。

为直观呈现数万条深层调用栈样本的汇聚关系，Brendan Gregg 提出了火焰图（Flame Graph），其几何结构与右侧微结构槽位分解如下图所示[^gregg-cacm16]。火焰图纵轴自底向上表示调用栈嵌套深度，父函数托举子函数；横轴将各层相同调用前缀按函数名字母序归并排列，因此横轴绝不表示时间先后顺序，每个矩形的水平宽度严格正比于包含该调用前缀的样本占总样本的比例。底层宽框仅说明该函数连同其子孙合计耗时多，唯有处于最顶层且未被子函数遮盖的“宽平顶高原”（如图中占 50% 宽度的 `gemm_pack`）才代表函数自身直接消耗大量处理器周期的自身热点。

[^gregg-cacm16]: Brendan Gregg 于 2016 年在《Communications of the ACM》第 59 卷第 6 期发表论文《The Flame Graph》，系统阐述了调用栈前缀归并可视化算法、热点判读准则及离核阻塞火焰图变体。

![统计采样调用栈火焰图与自顶向下微结构槽位分析（TMAM）的联合诊断视角。左图将相同调用前缀归并，横轴宽度严格对应采样周期份额而与时间先后无关，唯有顶层宽平顶矩形才代表函数自身消耗大量周期；右图将超标量核心每周期发射槽位守恒划分为提交、错误推测、前端受限与后端访存或核心受限。](fig/flame_tmam.svg){width=94%}

此处选取 10 次周期采样捕获的训练步调用栈序列作为示例。之所以选择对同一组样本实施正序与逆序聚合检验，是因为它能直接从代码层面验证火焰图宽度与采样时间次序无关（见 `code/profiler_sim.py`）。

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

锁定热点函数后，还需查明该函数受困于何种处理器微结构停顿。针对盲目查阅零散硬件计数器难以判断主次矛盾的痛点，Ahmad Yasin 提出了自顶向下微结构分析方法（Top-Down Microarchitecture Analysis Method，简称 TMAM）[^yasin-ispass14]。衔接 3.2.3 至 3.2.5 的超标量与多线程微结构原理，设处理器发射重命名宽度为 $W$，在 $C_{\text{total}}$ 个核心周期内前端向后端交付微指令（uop）的交界处共提供 $N = W \times C_{\text{total}}$ 个流水线槽位（pipeline slots）。TMAM 在第一层将全部 $N$ 个槽位守恒划分为四类互斥份额。第一类是提交槽位（Retiring），即正常执行完毕并从重排序缓冲退休的有效微指令占比；第二类是错误推测（Bad Speculation），即分支误预测或访存违例导致被冲刷丢弃的已发射微指令加上前端恢复空转气泡占比；第三类是前端受限（Frontend Bound），即后端尚有余量而前端因指令缓存缺失或译码受阻未能交付微指令的饥饿槽位占比；第四类是后端受限（Backend Bound），即前端已备妥微指令而后端因重排序缓冲、访存队列或运算端口满载无法接收的停顿槽位占比。在第二层，后端受限按停顿周期内是否存在阻塞访存进一步拆分为等待各级缓存与主存的访存受限（Memory Bound）以及受困于执行端口争用或长运算依赖链的核心受限（Core Bound）。

[^yasin-ispass14]: Ahmad Yasin 于 2014 年在 IEEE ISPASS 研讨会发表论文《A Top-Down Method for Performance Analysis and Counters Architecture》，建立了基于超标量发射流水线槽位守恒的分层微结构瓶颈归因树与计数器体系。

此处选取发射宽度 $W = 4$ 的超标量核心在 $1000$ 个周期（共 $4000$ 个槽位）内的计数器读数作为示例。之所以选择这组混合了分支冲刷与高比例主存停顿的数据，是因为它完整展示了四项一级槽位的精确守恒与二级访存归因（见 `code/profiler_sim.py`）。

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

当 `retired_uops = 1000`、`issued_uops = 1280`、`recovery_bubbles = 120`、`frontend_stall_slots = 400` 时，提交占 $25\%$，错误推测占 $10\%$，前端受限占 $10\%$，后端受限占 $55\%$；结合 $550$ 个后端停顿周期中有 $420$ 个周期等待访存，访存受限达 $42\%$、核心受限为 $13\%$，明确指示应优先实施 5.2.6 的缓存局部性优化。

## 深度学习程序的时间线剖析

深度学习训练与推理横跨多层异步硬件队列，单看 CPU 火焰图无法看清跨设备等待关系。一次迭代依次流经 CPU 主机上的 Python 算子分派、C++ 框架运行时形状检查与显存池分配、底层驱动命令提交、3.5.2 介绍的 PCIe 直接内存访问（DMA）传输引擎、设备计算流，以及多卡并行下的集合通信流（例如基于 NCCL 通道执行全归约 `All-Reduce`，将各卡局部梯度求和后同步回每张卡，通信算法将在 8.1.2 展开）。跨层多泳道时间线剖析器（如 PyTorch `torch.profiler`、Perfetto 跟踪视图与 Nsight Systems）在统一物理时间横轴上将上述组件并排绘为水平泳道，并通过唯一发射关联号将主机侧框架算子调用与数百微秒后设备流上真正启动的核函数连线对应，其暴露出的四类典型跨层病灶如下图所示。

![深度学习训练步的跨层多泳道时间线剖析与四种典型瓶颈形态。自上而下并列主机运行时线程、PCIe DMA 传输流、设备计算流与集合通信流四条时间泳道，直观呈现可分页内存同步拷入阻塞、Python 分派过慢引发的主机发射气泡、隐式流同步导致的设备空窗以及反向计算与跨卡梯度归约的重叠与暴露缺口。](fig/dl_timeline.svg){width=94%}

第一类病灶是主机受限的发射气泡（host-bound launch bubbles）。当网络充斥细粒度逐元素小算子时，单个核函数在加速器上仅运行数微秒，而主机 Python 动态分派与驱动入队却需二三十微秒；主机供活速度慢于设备消化速度，导致设备计算流泳道呈现窄核函数之间夹杂宽空白间隙的梳状空闲，需通过算子融合（见 7.4.5）或计算图整体捕获重放（CUDA Graphs）消除。第二类病灶是非预期的隐式同步停顿。在训练循环内调用 `loss.item()`、打印设备张量、`.cpu()` 拷回标量或以设备张量值作主机分支条件，都会强制调用流同步冻结 CPU 主机，待此前积压的设备核函数全部算完后才恢复分派，在设备流上制造明显的同步空窗。第三类病灶是主从数据传输串行化。结合 4.1.9 的虚拟内存机制，普通可分页内存（pageable memory）随时可能被内核换出，DMA 硬件无法直接安全读取，发起主机至设备（`H2D`）或反向（`D2H`）拷贝时驱动被迫先由 CPU 同步复制到内部临时锁页区；唯有预先分配禁止换出的页锁定内存（pinned memory）并启用非阻塞传输（`pin_memory=True` 配合 `non_blocking=True`），DMA 传输流才能与主机分派及设备计算完全并行。第四类病灶是计算与通信重叠缺口。数据并行反向传播中，输出端各层先算完梯度后即可在集合通信流上并发启动 `All-Reduce`，与计算流继续向输入端推进的底层反向核函数重叠；若通信启动过晚或分桶过大，迭代尾部便会拖出未被计算掩盖的暴露通信缺口。

此处选取包含 3 次主机异步入队、3 段设备计算流区间与 1 段集合通信区间的时间线轨迹作为示例。之所以选择这组微秒区间数据，是因为它能同时定量对比朴素主机入队计时与真实端到端跨度，并精确算出设备发射气泡与通信重叠率（见 `code/profiler_sim.py`）。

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

对于主机入队 `[(0, 10), (45, 55), (60, 70)]`、计算流 `[(12, 30), (58, 180), (185, 310)]` 与通信流 `[(200, 360)]` 微秒轨迹，主机仅花 `70.0` 微秒便返回，真实端到端耗时却达 `360.0` 微秒；计算流暴露了 `(58 - 30) + (185 - 180) = 33.0` 微秒发射气泡，而 `160.0` 微秒的集合通信中有 `110.0` 微秒被反向计算掩盖，重叠率为 `68.75%`。

## 核函数级剖析与调试

当时间线锁定单个设备核函数为主要耗时瓶颈或数值故障源时，需借助核函数级硬件剖析器（如 NVIDIA Nsight Compute、AMD `rocprof` 与华为昇腾 Ascend Profiler）及并发正确性工具深入核内。受限于加速器单核可同时开启的物理计数器数目，核函数剖析器通常自动保存输入显存并重放目标核函数数次至十余次以收齐全部微架构指标，因此工程上应先由时间线筛出前二至三个热点核函数再定向剖析。核内性能诊断与并发排错双翼体系如下图所示。

![核函数级硬件性能剖析与并发正确性调试双翼方法体系。左翼从宏观算力与带宽峰值吞吐百分比出发，结合线程束停顿原因、扇区合并访存效率、存储体冲突与寄存器溢出定位微架构性能瓶颈；右翼借助非法访存检查、共享内存数据竞争与屏障检查以及语句级非数值异常溯源定位大规模并行核函数中的隐蔽缺陷。](fig/kernel_debug.svg){width=94%}

核函数性能剖析分三步递进。第一步审视算力与显存带宽的峰值吞吐百分比（Speed of Light percentage，简称 `SOL%`，与 5.2.3 的 Roofline 模型直接对应）。算力 `SOL%` 高代表计算受限；显存 `SOL%` 高而算力低代表片外访存受限；两者双低则指向网格并发块不足引起的低占用率或高延迟同步受限。第二步查阅线程束停顿原因（warp stall reasons）。主流 GPU 每 32 条相邻硬件线程组成一个锁步调度的线程束（warp，详见 5.3.2），其中长记分牌停顿（`Long Scoreboard`）代表等待片外高带宽显存数据返回；短记分牌停顿（`Short Scoreboard`）代表等待片上共享内存（供同一线程块高速共享的片上 SRAM）读取或特殊数学单元结果；屏障停顿（`Barrier`）代表部分线程在块级同步点等待块内慢速线程束；存储输入输出节流（`MIO Throttle`）则多由共享内存多路存储体冲突（bank conflict）引起队列拥塞。第三步核查细粒度访存合并与寄存器溢出。全局显存以 32 字节扇区（sector）为最小传输单位，若 32 条通道连续读取 128 字节有效数据，仅传输 4 个扇区，合并效率为 $100\%$；若大跨步分散落入 32 个独立扇区，实传字节膨胀至 1024 字节，合并效率跌至 $12.5\%$，浪费七成八以上的物理带宽。同时若单线程局部变量过多超出了物理寄存器配额，编译器会将变量溢出至物理位于片外显存的局部存储（local memory），产生高昂的溢出读写流量（register spilling）。

此处选取五维硬件指标联合诊断函数作为示例。之所以选择联合 `SOL%`、长短记分牌占比、扇区合并效率与溢出字节数，是因为它能精准区分“高合并有效带宽饱和”与“未合并跨步带宽浪费”两类处方迥异的访存瓶颈（见 `code/profiler_sim.py`）。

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

在并发正确性调试方面，设备端成千上万条线程并发运行，传统单线程断点会改变线程束交错时序而掩盖 5.1.4 讨论的数据竞争，且显存越界写往往延迟到后续主机同步时才报出笼统异步错误。为此工程上使用硬件辅助并发卫士（如 Compute Sanitizer），其中 `memcheck` 逐指令拦截全局、共享与局部内存越界及未对齐访问并精确报告三维线程块与线程坐标；`racecheck` 追踪片上共享内存无屏障保护的先写后读、写后写等并发竞争；`synccheck` 拦截发散条件分支内仅部分线程到达块级屏障的非法同步。针对混合精度与融合核函数中易传染扩散的非数值（`NaN`）或无穷大（`Inf`）异常，现代核函数调试器（如 7.4.5 介绍的分层排错栈与 FlagPrism）在编译期建立静态源码语句映射表，并在核内浮点语句后织入轻量有限性检测与线程束状态归约，运行后直接锁定首个产生非数值的源码语句、尾块掩码填充缺陷与异常通道坐标。

本小节建立的稳态计时、计数器流量采集与跨层瓶颈归因方法，直接为下一小节 5.2.3 建立计算强度与硬件算力带宽双屋顶的 Roofline 模型并开展大模型负载核算提供了实测基石。

## 本节核心问题参考解答

关于时钟源与异步加速器稳态计时，实时日历时钟易受校时跳变干扰，进程 CPU 时间累加多线程核时且不含阻塞等待，延迟测量须用单调挂钟时钟 `CLOCK_MONOTONIC`（`time.perf_counter()`），纳秒级短指令序列采用带串行化屏障的恒定速率 `TSC`。针对加速器异步流机制，主机侧直接包裹算子调用仅测到微秒级入队耗时，须用起止设备流事件记录硬件时间戳或显式流同步；实测前须经预热迭代消除即时编译、首次缺页、缓存冷启动与调频爬升开销，并在热稳态窗口汇报抵抗中断毛刺的中位数与四分位距。

关于微基准防消除与 MLPerf 宏基准设计，微基准须在计时区外校验累加结果或借助黑盒读写约束原语阻止编译器死代码消除与常量折叠。MLPerf 训练以到达目标精度的端到端时间为准，封闭赛道锁定模型与超参数以公平对比软硬件栈，开放赛道允许算法协同创新；在线推理服务模式在泊松到达流量下考核满足 P99 等尾延迟服务质量上限的最大有效查询吞吐率。

关于火焰图判读与 TMAM 槽位分解，火焰图横轴按字母序归并相同调用前缀，框宽对应采样周期份额而与时间先后无关，唯顶层未被子函数遮盖的宽平顶高原代表自身处理器热点。TMAM 将总发射槽位 $W \times C_{\text{total}}$ 一级守恒划分为有效退休的提交槽位、误预测冲刷浪费的错误推测、取指译码饥饿的前端受限与资源满载的后端受限，再将后端受限二级拆分为等待缓存主存的访存受限与端口争用或依赖链导致的核心受限。

关于深度学习时间线与核函数剖析调试，多泳道时间线可直观识别细粒度算子 Python 分派慢引发的主机发射气泡、`.item()` 触发的隐式流同步空窗、可分页内存阻塞拷贝（需改用锁页内存异步 DMA）以及反向计算与 `All-Reduce` 通信的暴露缺口。核内剖析通过 `SOL%`、长短记分牌与屏障停顿、32 字节扇区合并效率及寄存器溢出流量定位微架构瓶颈；并发调试依靠 `memcheck`、`racecheck`、`synccheck` 拦截越界、共享内存竞争与非法发散屏障，并借编译期源码映射锁定首条产生 `NaN` 或 `Inf` 的核内语句。

## 参考来源

- Todd Mytkowicz、Amer Diwan、Matthias Hauswirth 与 Peter F. Sweeney，Producing Wrong Data Without Doing Anything Obviously Wrong!，《Proceedings of ASPLOS》（2009 年），内存布局偏移引起的测量偏差与统计实验准则
- Peter Mattson 等，MLPerf, An Industry Standard Benchmark Suite for Machine Learning Performance，《IEEE Micro》第 40 卷第 2 期（2020 年），机器学习收敛时间指标、封闭与开放赛道及尾延迟服务质量规范
- Brendan Gregg，The Flame Graph，《Communications of the ACM》第 59 卷第 6 期（2016 年），硬件计数器统计采样、调用栈前缀聚合与火焰图判读体系
- Ahmad Yasin，A Top-Down Method for Performance Analysis and Counters Architecture，《IEEE ISPASS》（2014 年），超标量流水线槽位守恒分解与分层计数器架构
- NVIDIA《Nsight Systems User Guide》《Nsight Compute Profiling Guide》与《Compute Sanitizer Documentation》，异构时间线追踪、核函数吞吐与停顿归因及并发访存检测机制
