# 性能指标与定律

在 3.2.2 中，五级流水线通过重叠多条指令的执行阶段成倍提升了指令吞吐率，单条指令从取指到写回的延迟却未缩短；在 3.3.1 中，指针追逐实验测出片上一级缓存命中只需数纳秒，工作集一旦溢出至片外主存，单次访存延迟便陡增至百纳秒量级；在 5.1.1 中，多线程实验又表明不可并行的串行片段与共享缓存行争用会锁死加速比上限。这些跨越微结构、存储层次与并发编程的现象共同指向一个基础问题，即如何用一套自洽、无歧义的数学标尺与定量定律来度量系统快慢、推算性能上界并定位真正的限制因素。本小节作为性能分析与优化一节的理论起点，系统建立计算机系统的性能度量准则与四大基础性能定律，整体逻辑脉络如下图所示。

![本小节的逻辑结构导图。从标称峰值与实测表现之间的落差出发，依次建立性能度量标尺与跨九个数量级的延迟阶梯、并行与异构系统的三条扩展性定律、利特尔定律与排队尾延迟模型，以及系统瓶颈饱和点与有效带宽核算方法。](fig/roadmap.svg){width=94%}

全节第一部分将首先厘清延迟与吞吐率两类正交指标，阐明分布式在线系统为何必须用高分位尾延迟取代算术平均延迟，推导多基准测试汇总时算术平均、调和平均与几何平均各自的适用条件及基准机选择悖论，并梳理现代计算机与数据中心横跨九个数量级的延迟阶梯。

确立度量标尺之后，第二部分将分析硬件并发度增长时的扩展性边界。该部分将给出固定负载下的阿姆达尔定律及其在芯片面积预算约束下的异构多核推论，对比固定运行时间下放大负载的古斯塔夫森弱扩展定律，并引入同时刻画串行争用与缓存一致性串扰的冈瑟通用扩展性定律，解释并发度越过临界点后吞吐率见顶回落的数学机理。

第三部分将引入排队论与稳态流量守恒关系刻画请求在硬件管道和服务队列中的动态行为。该部分将阐述分布无关的利特尔定律，推导填满高带宽内存或高速互连管道所需的最小在途字节数，并借助单服务台马尔可夫队列与金曼一般队列近似公式揭示高利用率与流量突发如何引发尾延迟的非线性飙升。

第四部分将把扩展性与排队规律落实到多部件系统与数据传输通道的工程核算中。该部分将推导多资源系统的渐近吞吐上界与饱和并发度拐点，建立计入固定启动开销与半带宽消息长度的有效带宽方程，并量化缓存行访问粒度、总线协议包头与纠错码对可用带宽的折损，为 5.2.2 的性能剖析与 5.2.3 的屋顶线模型奠定定量基础。

读完本小节，读者应当能够区分延迟分位数与吞吐率口径，并依物理量纲选用算术平均、调和平均与几何平均汇总基准结果；能够掌握从寄存器到广域网的延迟数量级，并运用阿姆达尔定律、异构多核推论、古斯塔夫森定律与通用扩展性定律推算扩展上限；能够应用利特尔定律核算硬件管道所需的在途并发度，并解释高利用率下排队尾延迟急剧恶化的原因；能够判定多部件系统的饱和并发度，并结合半带宽消息长度与粒度放大效应核算通道有效带宽（正文末尾附有简明参考解答，供学完对照自检）。

## 延迟分位数、吞吐率与均值聚合准则

评价计算系统的快慢必须首先区分延迟（latency，又称响应时间 response time）与吞吐率（throughput，又称带宽 bandwidth）两个正交维度。延迟度量单个任务从发起请求到完整收到结果所经历的墙上时间（wall-clock time），常用单位为纳秒（ns）、微秒（us）、毫秒（ms）或秒（s）。吞吐率度量单位时间内系统成功完成的任务总量，具体单位随负载层级而异，在线微服务（见 4.3.8）常用每秒查询数（queries per second，简称 QPS），块存储设备（见 3.4.2）常用每秒输入输出操作数（input/output operations per second，简称 IOPS），内存总线与网络链路常用每秒字节数（GB/s），科学计算常用每秒浮点运算次数（floating-point operations per second，简称 FLOP/s），大语言模型推理则常用每秒生成词元数（tokens/s）。

延迟与吞吐率之间不存在简单的倒数关系。正如 3.2.2 的流水线所示，切分流水线级或将多笔独立请求凑成批次（batching）并发执行，能显著提高单位时间完成的任务数，但单笔请求跨越各级缓冲与等待凑批的端到端延迟往往不变甚至更长。以当代大语言模型在线推理服务为例，将六十四笔用户请求合并为一个批次同时送入加速卡解码，整卡每秒生成的总词元吞吐率（total tokens/s）可提升数十倍，但每位用户感知到的相邻两词元间隔延迟（inter-token latency）却会因批次计算加重而小幅上升。只有系统中始终仅有一笔任务串行执行且无重叠时，吞吐率才等于单次延迟的倒数。

单看延迟指标时，算术平均值也极易掩盖长尾毛刺。真实系统耗时常呈右偏长尾分布，绝大多数请求在微秒或毫秒内完成，少数请求却因缺页中断、垃圾回收停顿或网络重传而停滞数十毫秒。系统工程因此普遍采用分位数（percentile）刻画延迟分布。将观测窗口内的请求耗时升序排列后，百分之五十位置的中位数记作 `p50`，代表常规请求表现；百分之九十五、百分之九十九与千分之九百九十九位置的耗时分别记作 `p95`、`p99` 与 `p999`，统称尾延迟（tail latency），代表最慢的那小部分请求所经历的耗时上界。

在包含并行扇出（fan-out）的分布式架构中，单节点尾延迟会被显著放大。设一次前端请求需并发查询 $m = 100$ 台独立的后端服务器并等齐全部返回结果（见 4.3.8）。即便每台后端服务器的单机 `p99` 延迟均为 $10\text{ ms}$（单次在 $10\text{ ms}$ 内返回的概率为 $0.99$），一百个独立子查询全部在 $10\text{ ms}$ 内返回的联合概率也仅为 $0.99^{100} \approx 0.366$，意味着高达 $1 - 0.366 = 63.4\%$ 的用户请求会突破单机 `p99` 阈值。

把包含 $K$ 项负载的基准测试套件（benchmark suite，测量方法见 5.2.2）浓缩为单个综合分值时，均值公式必须严格匹配被汇总量的物理量纲。算术平均数（arithmetic mean）、调和平均数（harmonic mean）与几何平均数（geometric mean）的定义分别为

$$\overline{T}_{\text{arith}} = \frac{1}{K} \sum_{i=1}^{K} T_i, \qquad \overline{R}_{\text{harm}} = \frac{\sum_{i=1}^{K} W_i}{\sum_{i=1}^{K} (W_i / R_i)}, \qquad \overline{S}_{\text{geom}} = \left(\prod_{i=1}^{K} S_i\right)^{1/K}$$

算术平均适用于汇总顺序执行各测试一次的原始耗时 $T_i$，因为总耗时 $\sum T_i$ 与 $\overline{T}_{\text{arith}}$ 严格成正比。调和平均适用于汇总速率指标 $R_i = W_i / T_i$（其中 $W_i$ 为第 $i$ 项任务的工作量，等工作量时化简为 $K / \sum (1 / R_i)$）。例如连续执行两项各读取 $1\text{ GB}$ 数据的任务，第一项速率为 $100\text{ GB/s}$（耗时 $0.01\text{ s}$），第二项速率为 $10\text{ GB/s}$（耗时 $0.10\text{ s}$）；总计读取 $2\text{ GB}$ 耗时 $0.11\text{ s}$，真实有效速率 $2 / 0.11 \approx 18.18\text{ GB/s}$ 恰好等于等权调和平均 $200 / 11 \approx 18.18\text{ GB/s}$，而对速率直接取算术平均则会得出虚高三倍的 $55.0\text{ GB/s}$。

当各测试耗时跨越多个数量级时，标准基准（如 SPEC CPU）通常先选定参考基准机（reference machine），计算被测机在各测试上的无量纲归一化加速比 $S_i = T_{\text{ref}, i} / T_{\text{sys}, i}$ 再作汇总。此时若对归一化加速比误用算术平均，便会引发基准机选择悖论[^fleming-1986]。

[^fleming-1986]: Philip J. Fleming 与 John J. Wallace 于 1986 年在《Communications of the ACM》第 29 卷第 3 期发表的论文《How Not to Lie with Statistics, The Correct Way to Summarize Benchmark Results》中证明，汇总无量纲归一化性能比值时，几何平均数是唯一保持两台机器相对优劣排名不随参考基准机改变而翻转的统计量。

此处选取两台机器在两项等权测试上的对称耗时作为示例。之所以选择 `(10 秒, 100 秒)` 与 `(100 秒, 10 秒)` 这组对称数据，是因为两机总耗时同为 `110 秒`、整体严格打平，能够直观揭示算术平均对归一化比值的扭曲（完整代码见配套仓库本小节目录下的 `code/perf_laws.py` 与 `code/test.py`）。设甲机两项耗时为 $10\text{ s}$ 与 $100\text{ s}$，乙机为 $100\text{ s}$ 与 $10\text{ s}$。以甲机为基准时，乙机两项加速比为 $0.1$ 与 $10.0$，算术平均高达 $5.05$，宣称乙机快五倍；改以乙机为基准时，甲机两项加速比变为 $10.0$ 与 $0.1$，算术平均同样给出 $5.05$，又宣称甲机快五倍。相比之下，几何平均利用乘积可分解性消去了参考机耗时 $T_{\text{ref}, i}$，无论选哪台机器作基准，两机几何平均加速比之比恒为 $(0.1 \times 10.0)^{1/2} = 1.00$。配套函数 `summarize_metrics` 实现了三类均值的核算逻辑，如下所示。

```python
def summarize_metrics(times_s, ref_times_s, work_units=None):
    """计算耗时算术平均、速率调和平均与归一化加速比几何平均。"""
    k = len(times_s)
    arith_time = sum(times_s) / k
    if work_units is None:
        work_units = [1.0] * k
    rates = [w / t for w, t in zip(work_units, times_s)]
    harm_rate = sum(work_units) / sum(w / r for w, r in zip(work_units, rates))
    speedups = [t_ref / t for t_ref, t in zip(ref_times_s, times_s)]
    geom_speedup = math.exp(sum(math.log(s) for s in speedups) / k)
    arith_speedup = sum(speedups) / k
    return {"arith_time": arith_time, "harm_rate": harm_rate,
            "geom_speedup": geom_speedup, "arith_speedup": arith_speedup}
```

## 现代计算机与数据中心的延迟量级阶梯

确立指标后，系统设计者还需建立跨层级的延迟数量级直觉。从处理器寄存器访问到跨洋光纤通信，现代计算系统的基本操作延迟横跨九个数量级（$10^{-10}\text{ s}$ 至 $10^{-1}\text{ s}$）。杰夫·迪恩（Jeff Dean）与科林·斯科特（Colin Scott）等人推广了直观的时间放大法，将 $3.0\text{ GHz}$ 处理器的单个时钟周期（约 $0.33\text{ ns}$）按三十亿倍（$3 \times 10^9$）放大为人类感知的 `1 秒`（即 `1 ns` 对应 `3 秒`）。各层级物理延迟及放大时间对照如下图所示。

![现代计算机与数据中心横跨九个数量级的典型操作延迟及三十亿倍人类时间尺度换算。绿色与橙色虚线分别标出片上静态随机存取存储器到板级动态随机存取存储器、板级内存到机架网络与闪存外设两道物理延迟断层。](fig/latency_hierarchy.svg){width=94%}

下表汇总了典型现代裸机服务器与数据中心各层级操作的物理延迟、折合 $3.0\text{ GHz}$ 周期数、三十亿倍放大时间及主导物理机制（具体机器会随主频与虚拟化略有浮动，例如 3.3.1 在 $2.20\text{ GHz}$ 云虚拟机上实测的一级、二级缓存与主存延迟分别为 `2.3 ns`、`5.8 ns` 与 `107 ns`，处于同一量级）。

| 系统层级与典型操作 | 典型物理延迟 | 约合周期数 | 放大三十亿倍 | 主导物理与架构机制 |
| --- | --- | --- | --- | --- |
| 寄存器读写与简单整数运算 | `0.33 ns` | `1` | `1 秒` | 核心内触发器翻转与极短金属走线 |
| 一级数据缓存（L1 cache）命中 | `1.3 ns` | `4` | `4 秒` | 紧邻执行单元的小容量 6T SRAM 阵列 |
| 二级缓存（L2 cache）命中 | `4.0 ns` | `12` | `12 秒` | 单核私有中容量 SRAM 译码与走线 |
| 分支预测失误流水线冲刷 | `5.0 ns` | `15` | `15 秒` | 排空错误投机指令并重填前端流水线 |
| 三级共享缓存（L3 cache）命中 | `15 ns` | `45` | `45 秒` | 跨片上互连网络访问多核共享 SRAM |
| 本地主存（DRAM）随机访问 | `80 ns` | `240` | `4 分钟` | 跨封装引脚、行选通激活与电容电荷放大 |
| 同机架远程直接内存访问（RDMA）读 | `2 us` | `6,000` | `1.7 小时` | 绕过内核、网卡硬件直读邻近节点内存 |
| 本地 NVMe 固态硬盘随机 4 KiB 读 | `25 us` | `75,000` | `20.8 小时` | PCIe 控制器交互与 NAND 闪存电压感知 |
| 同数据中心内核协议栈 TCP 往返 | `150 us` | `450,000` | `5.2 天` | 内核态上下文切换、协议栈处理与交换转发 |
| 跨大洋广域网（WAN）光纤往返 | `150 ms` | `450,000,000` | `14.3 年` | 万余公里石英光纤中的光速传播与多跳路由 |

这张阶梯表揭示了三条核心系统边界。第一道边界位于片上缓存（数秒至数十秒）与板级主存（四分钟）之间，单次主存缺失令核心空等两百余拍，构成了 3.3.1 缓存分块与 3.2.4 乱序执行窗口的物理动因。第二道边界处出现了存储与网络的倒挂，借助远程直接内存访问（remote direct memory access，简称 RDMA，见 4.2.5），读取同机架远端节点内存（`2 us`）已比读取本机非易失性内存主机控制器接口固态硬盘（non-volatile memory express solid-state drive，简称 NVMe SSD，约 `25 us`）快十倍以上。第三道边界受石英光纤中的光速（约 $200\text{ km/ms}$）刚性锁定，一万五千公里跨洋往返仅传播就需 $75\text{ ms}$ 以上，任何芯片工艺微缩都无法突破，跨洲系统只能依赖边缘缓存与异步复制。

## 阿姆达尔定律、异构多核与通用扩展性定律

当单核性能受限时，系统通常依靠局部加速或多处理器并行来提升速度。1967 年，基因·阿姆达尔（Gene M. Amdahl）提出了支配局部优化与固定规模并行的阿姆达尔定律（Amdahl's law）[^521-amdahl-1967]。

[^521-amdahl-1967]: Gene M. Amdahl 于 1967 年在春季联合计算机会议（AFIPS Spring Joint Computer Conference，第 30 卷）发表的论文《Validity of the Single Processor Approach to Achieving Large Scale Computing Capabilities》中指出，生产负载中固有的顺序开销锁死了并行机器的加速上限。

本小节统一记 $f \in [0, 1]$ 为原始单处理器运行时间 $T_1$ 中可被加速或可并行化的时间占比，剩余 $1 - f$ 为严格串行或不受优化影响的时间占比（留意部分文献及 5.1.1 曾将串行比例直接记作 $f$，两式仅互换 $f$ 与 $1 - f$ 的符号）。将占比为 $f$ 的部分提速 $P$ 倍后，新运行时间 $T_P = T_1 (1 - f) + T_1 f / P$，由此导出固定负载加速比及其渐近上界

$$S(P) = \frac{T_1}{T_P} = \frac{1}{(1 - f) + \frac{f}{P}} \le \frac{1}{1 - f}$$

该式给出两条工程推论。其一是优先加速常见路径，把占总时间 $30\%$ 的函数加速 $10$ 倍仅获 $1 / (0.70 + 0.03) \approx 1.37$ 倍总加速，而把占 $60\%$ 的主干热点加速 $2$ 倍即可获 $1 / (0.40 + 0.30) \approx 1.43$ 倍总加速。其二是串行比例对大规模并行的硬封顶，若程序保留 $1 - f = 0.04$ 的串行片段，即便投入上万张加速卡，总加速比也绝不超过 $1 / 0.04 = 25$ 倍。

2008 年，马克·希尔（Mark D. Hill）与迈克尔·马蒂（Michael R. Marty）将阿姆达尔定律推广至固定芯片面积预算下的多核微架构设计，定量解释了异构多核的优越性[^hill-marty-2008]。设芯片总面积预算可容纳 $N$ 个性能为 $1$ 的基准小核等效单元（base core equivalents，简称 BCE）。受微架构波拉克法则（Pollack's rule）制约，耗费 $r$ 份面积造一个具备更宽乱序窗口与更大缓存的复杂大核，仅能换来亚线性单核性能 $\text{perf}(r) = r^{\gamma}$（典型取平方根 $\gamma = 0.5$）。若采用对称同构方案放置 $N / r$ 个相同大核，并行总算力为 $(N / r) r^{\gamma}$；若采用非对称异构方案，仅用 $1$ 个耗费 $r$ 份面积的大核攻坚串行段 $1 - f$，其余 $N - r$ 份面积全部铺设高面积效率的基准小核，并在并行段让大小核协同工作（总并行算力为 $r^{\gamma} + N - r$），则同构与异构多核的加速比分别为

$$S_{\text{sym}}(N, r) = \frac{1}{\frac{1 - f}{r^{\gamma}} + \frac{f}{r^{\gamma} (N / r)}}, \qquad S_{\text{asym}}(N, r) = \frac{1}{\frac{1 - f}{r^{\gamma}} + \frac{f}{r^{\gamma} + N - r}}$$

[^hill-marty-2008]: Mark D. Hill 与 Michael R. Marty 于 2008 年在《IEEE Computer》第 41 卷第 7 期发表的论文《Amdahl's Law in the Multicore Era》中建立了固定片上资源预算下同构多核与非对称异构多核的加速比上界模型。

取芯片预算 $N = 16$、可并行占比 $f = 0.90$、$\gamma = 0.5$ 核算可知，铺满 $16$ 个同构小核（$r = 1$）加速比为 $6.40$；改放 $4$ 个四倍面积的同构大核（$r = 4, \text{perf}(4) = 2$）因并行总算力缩至 $8$，加速比降至 $6.15$；而配置 $1$ 个大核加 $12$ 个小核的异构芯片，串行段获 $2$ 倍提速且并行段保有 $14$ 份总算力，加速比跃升至 $8.75$。现代处理器的性能核加能效核设计，以及智算节点以强单核 CPU 搭配海量轻量核 GPU（见 5.3.1），皆遵循这一面积分配法则。

阿姆达尔定律假定问题总规模固定不变（强扩展 strong scaling）。1988 年，约翰·古斯塔夫森（John L. Gustafson）与埃德温·巴西斯（Edwin H. Barsis）指出，实际大模型训练与高分辨率科学仿真往往保持墙上运行时间不变，让工作量随处理器数 $P$ 同比例放大（弱扩展 weak scaling）[^gustafson-1988]。记在 $P$ 处理器并行机上实测的并行段耗时占比为 $f'$、串行段占比为 $1 - f'$，将这份放大后的任务退回单核执行需耗时 $(1 - f') + P f'$，从而得到随 $P$ 线性增长的放大加速比

$$S_{\text{scaled}}(P) = (1 - f') + P f' = P - (P - 1)(1 - f')$$

当 $P = 64$ 且 $f = f' = 0.95$ 时，固定负载阿姆达尔加速比为 $15.42$ 倍，而放大负载古斯塔夫森加速比可达 $60.85$ 倍。

[^gustafson-1988]: John L. Gustafson 于 1988 年在《Communications of the ACM》第 31 卷第 5 期发表的论文《Reevaluating Amdahl's Law》中确立了固定运行时间下随处理器规模放大负载的弱扩展加速比定律。

不过，阿姆达尔定律与古斯塔夫森定律均预测吞吐率随 $P$ 单调不减，无法解释真实压测中线程数越过临界点后总吞吐率反而下滑的倒退扩展（retrograde scaling）现象。为此，尼尔·冈瑟（Neil J. Gunther）提出了通用扩展性定律（Universal Scalability Law，简称 USL）[^gunther-usl]，将并发度 $P$ 下的相对吞吐容量 $C(P) = X(P) / X(1)$ 建模为

$$C(P) = \frac{P}{1 + \alpha (P - 1) + \beta P (P - 1)}$$

[^gunther-usl]: Neil J. Gunther 在专著《Guerrilla Capacity Planning, A Tactical Approach to Planning for Highly Scalable Applications and Services》（Springer，2007 年）中系统阐述了通用扩展性定律及争用与一致性退化参数回归方法。

分母中的串行争用系数 $\alpha \ge 0$ 度量共享互斥锁（见 5.1.2）或集中式队列引发的排队等待，当 $\beta = 0$ 时上式精确退化为 $1 - f = \alpha$ 的阿姆达尔定律。一致性串扰系数 $\beta \ge 0$ 度量维持多核缓存一致性失效广播（见 3.3.3）、伪共享缓存行乒乓弹跳（见 5.1.1）或分布式全连接协调所需的两两交互代价。因 $P$ 个执行体之间存在 $P(P - 1) / 2$ 对交互，分母二次项 $\beta P^2$ 终将压倒分子的一次项 $P$。对 $C(P)$ 求导令其为零，即可解出 $\beta > 0$ 时吞吐触顶的最优并发度

$$P^* = \sqrt{\frac{1 - \alpha}{\beta}}$$

此处选取 $\alpha = 0.04$、$\beta = 0.00375$ 的共享内存服务作为示例。之所以选择这组参数，是因为其峰值并发度 $P^* = \sqrt{0.96 / 0.00375} = 16$ 恰为常见单插槽服务器核数，便于与串行占比 $0.04$ 的阿姆达尔曲线对照。在 $P = 16$ 时系统达最大相对吞吐 $C(16) = 16 / 2.50 = 6.40$ 倍；若盲目开到 $P = 64$ 条线程，阿姆达尔曲线预测 $18.18$ 倍，计入一致性风暴后的真实吞吐却跌至 $C(64) = 64 / 18.64 \approx 3.43$ 倍。在工程容量规划中，只需在 $P = 1, 2, 4, 8$ 等低并发度点实测吞吐并回归拟合出 $\alpha$ 与 $\beta$，便能提前预判集群规模扩大后是否会撞上锁争用天花板或一致性倒退拐点（消除争用与伪共享的代码手段见 5.2.6）。三条扩展性定律的对比如下图所示，配套代码紧随其后。

![古斯塔夫森弱扩展定律、阿姆达尔强扩展定律与冈瑟通用扩展性定律的曲线轨迹与硬件机理对照。当一致性串扰系数大于零时，分母中的二次交互项使吞吐曲线在最优并发度处见顶回落。](fig/scalability_laws.svg){width=94%}

```python
def amdahl_speedup(p, f):
    """固定负载下可并行比例为 f 时 p 个处理器的阿姆达尔加速比。"""
    return 1.0 / ((1.0 - f) + f / p)


def hill_marty_asymmetric_speedup(f, total_bce, big_bce, gamma=0.5):
    """固定芯片面积预算下单个大核加若干小核的异构多核阿姆达尔加速比。"""
    big_perf = big_bce ** gamma
    small_cores = total_bce - big_bce
    serial_term = (1.0 - f) / big_perf
    parallel_term = f / (big_perf + small_cores)
    return 1.0 / (serial_term + parallel_term)


def gustafson_speedup(p, f_prime):
    """固定运行时间下并行机并行时间占比为 f_prime 时的古斯塔夫森放大加速比。"""
    return (1.0 - f_prime) + p * f_prime


def usl_capacity(p, alpha, beta):
    """冈瑟通用扩展性定律在并发度 p、争用系数 alpha 与一致性系数 beta 下的相对吞吐。"""
    return p / (1.0 + alpha * (p - 1.0) + beta * p * (p - 1.0))


def usl_peak_concurrency(alpha, beta):
    """当一致性系数 beta 大于零时返回通用扩展性定律的理论吞吐峰值并发度。"""
    if beta <= 0.0:
        return float("inf")
    return math.sqrt((1.0 - alpha) / beta)
```

## 利特尔定律与排队系统的尾延迟拐点

在内存总线、磁盘控制器与网络交换机等各类通道中，吞吐与延迟受在途并发量与排队拥塞的严格支配。1961 年，约翰·利特尔（John D. C. Little）证明了稳态系统的普遍流量守恒关系，即利特尔定律（Little's law）[^little-1961]

$$L = \lambda W$$

其中 $\lambda$ 为稳态平均到达率（即实际吞吐率），$W$ 为请求在系统内的平均驻留时间（含等待与服务），$L$ 为系统内平均同时存在的在途请求数。只要系统处于到达率等于离开率的稳态，无论到达分布、服务分布与内部调度策略如何，该恒等式均严格成立。

[^little-1961]: John D. C. Little 于 1961 年在《Operations Research》第 9 卷第 3 期发表的论文《A Proof for the Queuing Formula L = λW》中给出了稳态流量恒等式的严格证明；同年 John F. C. Kingman 在《Mathematical Proceedings of the Cambridge Philosophical Society》第 57 卷提出了一般单服务台队列 G/G/1 的重负载等待时间近似公式。

将利特尔定律直接用于硬件数据通道，即可导出带宽延迟积（bandwidth-delay product）法则。要持续填满峰值带宽为 $\text{BW}$、单次访问往返延迟为 $\text{RTT}$ 的内存或网络管道，系统中必须时刻保持至少

$$B_{\text{flight}} = \text{BW} \times \text{RTT}$$

的在途字节数（bytes in flight）。若硬件或程序允许挂起的独立请求量低于 $B_{\text{flight}}$，管道便会出现空闲气泡。

此处选取 CPU 访问 DDR5 主存与 AI 加速器访问高带宽显存（HBM3）作为对比示例。之所以选择这两类内存通道，是因为两者往返延迟同处百纳秒量级而带宽相差三十余倍，能直接解释 CPU 与 GPU 微架构的分途演进。对带宽 $100\text{ GB/s}$、延迟 $80\text{ ns}$ 的 DDR5 主存，填满管道需维持 $100 \times 80 = 8000\text{ B}$ 在途数据，折合 $125$ 条 $64\text{ B}$ 缓存行；单个 CPU 核的缺失状态保持寄存器（MSHR，见 3.3.2）通常仅能追踪 $16$ 至 $32$ 笔未完成缺失，单核至多拉出约 $25\text{ GB/s}$，必须靠多核并发或硬件预取才能用满整机内存带宽。对带宽高达 $3350\text{ GB/s}$、延迟约 $100\text{ ns}$ 的加速卡 HBM3 子系统，所需在途数据跃升至 $335000\text{ B}$（逾两千六百笔 $128\text{ B}$ 显存事务同时在途），这正是 GPU 在片上常驻数万条硬件线程通过零开销切换来掩盖访存延迟的定量依据（见 5.3.1 与 5.3.2）。

当请求到达或服务耗时存在随机波动时，即便平均到达率 $\lambda$ 小于最大服务速率 $\mu = 1 / S$（$S$ 为空载单次平均服务时间），短时突发仍会引发排队。记服务部件利用率为 $\rho = \lambda / \mu \in [0, 1)$。在泊松到达、指数服务时间的单服务台 M/M/1 队列中，稳态总驻留时间服从参数为 $\mu - \lambda$ 的指数分布，其平均总驻留时间 $W$ 与 $q$ 分位尾延迟 $W(q)$ 为

$$W = \frac{1}{\mu - \lambda} = \frac{S}{1 - \rho}, \qquad W(q) = \frac{-\ln(1 - q)}{1 - \rho} S$$

对一般到达与服务分布的 G/G/1 队列，约翰·金曼（John F. C. Kingman）给出的重负载平均排队等待时间 $W_q = W - S$ 近似公式为

$$W_q \approx \left(\frac{\rho}{1 - \rho}\right) \left(\frac{c_a^2 + c_s^2}{2}\right) S$$

其中 $c_a$ 与 $c_s$ 分别为到达间隔与服务时间的变异系数（标准差除以均值）。泊松到达与指数服务满足 $c_a = c_s = 1$，上式还原为 M/M/1 的 $\frac{\rho}{1 - \rho} S$；严格定长周期系统满足 $c_a = c_s = 0$，在 $\rho < 1$ 时零等待；而突发流量（$c_a = 2$）叠加垃圾回收或长尾重查询（$c_s = 3$）会使变异因子达到 $(4 + 9) / 2 = 6.5$，在同利用率下将等待时间放大 $6.5$ 倍。

分母 $1 - \rho$ 决定了共享资源的“曲棍球棒”延迟拐点。以 $S = 1.0\text{ ms}$（$\mu = 1000\text{ QPS}$）的 M/M/1 服务为例，利用率 $\rho = 0.50$ 时平均延迟仅 $2.0\text{ ms}$、`p99` 尾延迟（$4.605$ 倍均值）为 $9.21\text{ ms}$；$\rho = 0.80$ 时升至 $5.0\text{ ms}$ 与 $23.03\text{ ms}$；一旦压至 $\rho = 0.95$ 与 $\rho = 0.99$，平均延迟陡增至 $20.0\text{ ms}$ 与 $100.0\text{ ms}$，`p99` 尾延迟更恶化至 $92.10\text{ ms}$ 与 $460.52\text{ ms}$。因此交互式在线服务容量规划必须预留 $20\%$ 至 $30\%$ 的利用率裕度，并同步削减服务耗时方差 $c_s$。管道模型与排队拐点曲线如下图所示，配套代码列于图后。

![利特尔定律在途字节硬件管道模型与 M/M/1 排队系统的利用率—延迟非线性拐点。左图对比填满 DDR5 与 HBM3 内存管道所需的在途并发量；右图展示利用率越过 0.75 至 0.80 区间后平均延迟与 p99 尾延迟的急剧飙升。](fig/little_queue.svg){width=94%}

```python
def required_bytes_in_flight(bandwidth_gbps, rtt_ns):
    """由利特尔定律计算填满给定带宽（GB/s）与往返延迟（ns）管道所需的在途字节数。"""
    return bandwidth_gbps * rtt_ns


def mm1_queue_latency(arrival_rate, service_rate, quantile=0.99):
    """计算 M/M/1 队列的利用率、平均驻留时间与指定分位尾延迟。"""
    rho = arrival_rate / service_rate
    if rho >= 1.0:
        raise ValueError("arrival_rate must be strictly less than service_rate")
    mean_w = 1.0 / (service_rate - arrival_rate)
    quantile_w = -math.log(1.0 - quantile) * mean_w
    return {"rho": rho, "mean_w": mean_w, "quantile_w": quantile_w}


def kingman_wait_time(arrival_rate, service_rate, ca, cs):
    """由金曼公式近似一般 G/G/1 队列在变异系数 ca 与 cs 下的平均排队等待时间。"""
    rho = arrival_rate / service_rate
    if rho >= 1.0:
        raise ValueError("arrival_rate must be strictly less than service_rate")
    mean_service = 1.0 / service_rate
    variability = 0.5 * (ca * ca + cs * cs)
    return (rho / (1.0 - rho)) * variability * mean_service
```

## 瓶颈饱和并发度与有效带宽核算

对于依次流经 $K$ 个异构部件的串联或闭环系统，记单笔任务对第 $k$ 个部件的平均累计服务需求为 $D_k$。单任务空载总响应时间为 $D_{\text{sum}} = \sum_{k=1}^{K} D_k$，服务需求最大的瓶颈部件需求为 $D_{\max} = \max_{1 \le k \le K} D_k$。因瓶颈部件利用率 $X \cdot D_{\max} \le 1$，结合利特尔定律 $R(N) = N / X(N)$ 可得并发度 $N$ 下的吞吐渐近上界、响应时间渐近下界与饱和并发度拐点 $N^*$

$$X(N) \le \min\!\left(\frac{N}{D_{\text{sum}}},\; \frac{1}{D_{\max}}\right), \qquad R(N) \ge \max\!\left(D_{\text{sum}},\; N \cdot D_{\max}\right), \qquad N^* = \frac{D_{\text{sum}}}{D_{\max}}$$

例如某推理服务每笔请求需 CPU 预处理 $2\text{ ms}$、GPU 推理 $8\text{ ms}$、网络回传 $2\text{ ms}$，则 $D_{\text{sum}} = 12\text{ ms}$、$D_{\max} = 8\text{ ms}$，极限吞吐被 GPU 封顶在 $1 / 0.008 = 125\text{ QPS}$，饱和拐点 $N^* = 12 / 8 = 1.5$。并发度越过 $N^*$ 后继续加压只会让请求堆积在瓶颈队列中使延迟按 $N \cdot D_{\max}$ 线性膨胀；只要不降低 $D_{\max}$，优化非瓶颈部件无法提高系统极限吞吐。

在总线、DMA 与网络传输中，硬件标称峰值带宽 $\text{BW}_{\text{peak}}$ 与应用实测有效带宽（effective bandwidth，又称 goodput）之间同样隔着固定启动延迟、访问粒度与协议开销三重折损。传输 $B$ 字节有效载荷的总耗时 $T(B)$ 包含固定启动开销 $T_0$ 与流式传输时间 $B / \text{BW}_{\text{peak}}$，由此导出霍克尼半带宽方程

$$T(B) = T_0 + \frac{B}{\text{BW}_{\text{peak}}}, \qquad \text{BW}_{\text{eff}}(B) = \text{BW}_{\text{peak}} \cdot \frac{B}{B + B_{1/2}}, \qquad B_{1/2} = T_0 \cdot \text{BW}_{\text{peak}}$$

特征尺度 $B_{1/2} = T_0 \cdot \text{BW}_{\text{peak}}$ 称为半带宽消息长度（half-bandwidth message length）。当 $B = B_{1/2}$ 时有效带宽恰为峰值的 $50\%$；当 $B \ll B_{1/2}$ 时传输完全受延迟支配；要达到峰值带宽的 $90\%$，单次连续传输载荷必须满足 $B \ge 9 B_{1/2}$。

此处选取经由 PCIe 5.0 x16 总线向加速卡发起 DMA 拷贝作为示例。之所以选择 PCIe 5.0 x16 通道，是因为频繁逐次搬运小张量是异构计算中最典型的低效根源。该链路单向峰值带宽约 $\text{BW}_{\text{peak}} = 64\text{ GB/s}$（$64\text{ B/ns}$），单次描述符提交与总线握手启动延迟约 $T_0 = 2.0\text{ us} = 2000\text{ ns}$，对应半带宽长度 $B_{1/2} = 2000 \times 64 = 128000\text{ B}$（$125\text{ KiB}$）。单次拷贝 $4\text{ KiB}$（$4096\text{ B}$）小张量需耗时 $2064\text{ ns}$，有效带宽仅 $1.98\text{ GB/s}$（不足峰值的 $3.1\%$）；唯有将零碎缓冲合并至 $9 B_{1/2} = 1.152\text{ MB}$ 以上整块搬运，有效带宽才能达到九成峰值的 $57.6\text{ GB/s}$。

即便消息足够大而摊薄了 $T_0$，物理链路实际搬运的字节数 $B_{\text{wire}}$ 仍常大于算法消费的有效字节 $B_{\text{useful}}$。第一项放大来自最小访问粒度，CPU 内存以 $64\text{ B}$ 缓存行为粒度（见 3.3.1），NVMe 固态盘以 $4\text{ KiB}$ 页为粒度；跨步长稀疏读取若在每条 $64\text{ B}$ 缓存行中仅取一个 $8\text{ B}$ 双精度数，即便物理内存总线跑满 $100\text{ GB/s}$，算法有效带宽也仅剩 $12.5\text{ GB/s}$。第二项放大来自协议包头与校验开销，包括 PCIe 事务层包头与循环冗余校验、以太网与 RoCEv2 帧头，以及服务器 DRAM 纠错码（ECC，每 $64\text{ bit}$ 数据附加 $8\text{ bit}$ 校验位，见 3.4.1）。在读取 5.2.2 的硬件性能计数器与建立 5.2.3 的屋顶线模型时，必须严格区分物理总线流量与算法有效流量。有效带宽曲线与放大模型如下图所示，配套核算函数列于图后。

![半带宽消息长度决定的有效带宽饱和曲线及访问粒度与协议开销造成的物理流量放大。单次载荷达到半带宽消息长度的九倍以上方可逼近九成峰值，而跨缓存行稀疏读取会把可用带宽按粒度比例成倍折损。](fig/effective_bw.svg){width=94%}

```python
def bottleneck_asymptotes(demands, concurrency):
    """由各资源服务需求列表计算饱和并发度拐点、吞吐渐近上界与响应时间渐近下界。"""
    d_sum = sum(demands)
    d_max = max(demands)
    n_star = d_sum / d_max
    x_upper = min(concurrency / d_sum, 1.0 / d_max)
    r_lower = max(d_sum, concurrency * d_max)
    return {"n_star": n_star, "x_upper": x_upper, "r_lower": r_lower}


def effective_bandwidth_gbps(payload_bytes, t0_ns, peak_bw_gbps,
                             header_bytes=0, granularity_bytes=1):
    """计入启动延迟、协议包头与最小访问粒度放大后的有效载荷带宽（GB/s）。"""
    aligned = math.ceil(payload_bytes / granularity_bytes) * granularity_bytes
    wire_bytes = aligned + header_bytes
    transfer_ns = t0_ns + wire_bytes / peak_bw_gbps
    return payload_bytes / transfer_ns


def half_bandwidth_bytes(t0_ns, peak_bw_gbps):
    """计算达到峰值带宽一半所需的半带宽消息长度 B_1/2（字节）。"""
    return t0_ns * peak_bw_gbps
```

本小节建立的度量准则与四大性能定律构成了后续性能工程的定量底座。下一小节 5.2.2 将讲解高精度计时、基准测试规范与软硬件剖析工具，获取定律所需的实测参数；5.2.3 则进一步将计算峰值与有效带宽结合为计算强度屋顶线模型，指导算子与系统级优化。

## 本节核心问题参考解答

对应开篇学习目标中的四组核心问题，下面给出简明参考解答，供学完本小节后对照自检。

关于性能度量口径与均值聚合准则，延迟度量单笔任务的端到端墙上耗时，吞吐率度量单位时间完成的任务数，流水线与批处理可在不缩短单次延迟的前提下提升吞吐率。因耗时呈右偏长尾分布且并行扇出受最慢节点制约，在线服务须监控 `p95`、`p99`、`p999` 尾延迟。跨负载汇总时，原始耗时用算术平均，速率指标用调和平均，相对于参考机的无量纲归一化加速比须用几何平均，以消除更换参考机导致的排名翻转悖论。

关于延迟量级阶梯与扩展性三定律，现代系统延迟跨越寄存器（`0.33 ns`，放大三十亿倍为 `1 秒`）、片上三级缓存（`1.3 ns` 至 `15 ns`）、本地 DRAM（`80 ns`，`4 分钟`）、同机架 RDMA（`2 us`）、本地 NVMe 固态盘（`25 us`）、数据中心 TCP（`150 us`）直至跨洋广域网（`150 ms`，`14.3 年`）。固定负载强扩展服从阿姆达尔定律 $S(P) = 1 / ((1 - f) + f / P) \le 1 / (1 - f)$；固定芯片面积下以单大核攻坚串行段、多小核协同并行段的异构架构能突破同构上限；固定时间弱扩展服从古斯塔夫森定律 $S_{\text{scaled}}(P) = (1 - f') + P f'$；存在核间一致性串扰（$\beta > 0$）时，通用扩展性定律 $C(P) = P / (1 + \alpha(P - 1) + \beta P(P - 1))$ 在 $P^* = \sqrt{(1 - \alpha) / \beta}$ 处见顶回落。

关于利特尔定律与排队尾延迟，利特尔定律 $L = \lambda W$ 导出填满带宽 $\text{BW}$、往返延迟 $\text{RTT}$ 管道需保持 $B_{\text{flight}} = \text{BW} \times \text{RTT}$ 在途字节，解释了 CPU 多核访存与 GPU 数万并发线程掩盖显存延迟的必要性。M/M/1 公式 $W = S / (1 - \rho)$ 与金曼 G/G/1 公式 $W_q \approx (\rho / (1 - \rho))((c_a^2 + c_s^2) / 2) S$ 表明，当利用率 $\rho$ 越过 $0.75$ 至 $0.80$ 逼近 $1$ 时，分母 $1 - \rho$ 趋零并叠加突发变异放大，引发尾延迟非线性剧增。

关于系统瓶颈与有效带宽，多部件系统的渐近吞吐上界为 $\min(N / D_{\text{sum}}, 1 / D_{\max})$，饱和并发度拐点为 $N^* = D_{\text{sum}} / D_{\max}$，仅削减瓶颈需求 $D_{\max}$ 才能抬升极限吞吐。计入启动开销 $T_0$ 后有效带宽服从 $\text{BW}_{\text{eff}}(B) = \text{BW}_{\text{peak}} \cdot B / (B + B_{1/2})$，其中 $B_{1/2} = T_0 \cdot \text{BW}_{\text{peak}}$，单次传输达 $9 B_{1/2}$ 方可获九成峰值，且跨缓存行稀疏读取、协议包头与 ECC 校验会进一步折损算法有效带宽。

## 参考来源

- John L. Hennessy 与 David A. Patterson，《Computer Architecture, A Quantitative Approach》第 6 版（Morgan Kaufmann，2017 年），第 1 章量化设计分析基础、性能汇总与阿姆达尔定律
- Gene M. Amdahl，Validity of the Single Processor Approach to Achieving Large Scale Computing Capabilities，《AFIPS Conference Proceedings》第 30 卷（1967 年），固定负载串行比例限制与并行加速比上界
- John L. Gustafson，Reevaluating Amdahl's Law，《Communications of the ACM》第 31 卷第 5 期（1988 年），固定运行时间下放大问题规模的弱扩展加速比定律
- Mark D. Hill 与 Michael R. Marty，Amdahl's Law in the Multicore Era，《IEEE Computer》第 41 卷第 7 期（2008 年），芯片面积预算约束下同构与异构多核的加速比模型
- Neil J. Gunther，《Guerrilla Capacity Planning, A Tactical Approach to Planning for Highly Scalable Applications and Services》（Springer，2007 年），通用扩展性定律（USL）的争用与一致性退化参数建模
- John D. C. Little，A Proof for the Queuing Formula L = λW，《Operations Research》第 9 卷第 3 期（1961 年），以及 John F. C. Kingman，The Single Server Queue in Heavy Traffic，《Mathematical Proceedings of the Cambridge Philosophical Society》第 57 卷（1961 年），稳态流量守恒定律与一般队列重负载等待时间近似
- Philip J. Fleming 与 John J. Wallace，How Not to Lie with Statistics, The Correct Way to Summarize Benchmark Results，《Communications of the ACM》第 29 卷第 3 期（1986 年），归一化基准测试汇总中的几何平均唯一不变性证明
- Jeffrey Dean 与 Luiz André Barroso，The Tail at Scale，《Communications of the ACM》第 56 卷第 2 期（2013 年），分布式扇出系统的尾延迟放大机理与延迟阶梯工程实践
