# 性能指标与定律

在线推理服务与大规模分布式存储的生产监控面板上，两类反直觉的性能现象频繁出现。其一，单次请求延迟（latency，又称响应时间 response time）的缩短并不等于系统总吞吐量（throughput）的提升；反之，把 64 笔独立推理请求凑成一个批次送入加速卡并发解码，整卡每秒生成的词元总吞吐量可放大数十倍，每位用户感知的单步延迟却小幅拉长。其二，监控大盘上的算术平均延迟稳定保持在 2 ms 的平滑水平，看似宽裕达标，一旦线上并发突破千人规模并触发跨节点子调用，最慢那百分之一请求对应的 P99 尾延迟（tail latency）便会陡升至数百毫秒甚至引发超时级联失败。单凭“更快”二字或单一平均值无法刻画系统真实表现，根源在于处理器跨层执行因子、并行争用开销、队列随机拥塞与总线协议粒度在底层各自遵循严格的数学约束。唯有建立量纲自洽的性能度量标尺与定量定律，系统工程师才能在改写代码或扩充硬件之前算清理论上限并定位真正的瓶颈部件。

## 处理器性能铁律与延迟吞吐解耦

度量单颗处理器核心运行一段确定性程序的快慢，最可靠的标尺是该程序从开始执行到退休最后一条指令所耗费的处理器时间（CPU execution time）。计算机体系结构领域确立的处理器性能铁律（Iron Law of Processor Performance）将一段程序的处理器执行时间精确分解为三个物理因子的乘积

$$\text{CPU Time} = \text{IC} \times \text{CPI} \times T_{\text{clk}} = \frac{\text{IC} \times \text{CPI}}{f_{\text{clk}}}$$

式中的动态指令数（instruction count，简称 IC）指程序一次完整运行期间实际流经流水线并提交的机器指令总条数，取决于算法复杂度、编译优化以及指令集架构（instruction set architecture，简称 ISA，即软硬件交界处规定的指令编码与寄存器规范）。每条指令平均时钟周期数（cycles per instruction，简称 CPI）指执行每条动态指令平均耗费的时钟拍数，工程中也常取其倒数记作每周期执行指令数（instructions per cycle，简称 IPC），由流水线发射宽度、乱序执行窗口与缓存命中率共同决定。时钟周期长度 $T_{\text{clk}}$（其倒数为时钟主频 $f_{\text{clk}}$）指相邻时钟边沿之间的物理时间间隔，受制于晶体管工艺与流水级内最长组合逻辑关键路径延迟。

处理器性能铁律的核心价值，在于揭示了指令集、编译器、微架构与电路工艺四个层级之间的反向拉扯。若指令集引入复合访存算术指令，动态指令数 IC 固然下降，但复杂指令常需微码拆解或跨周期访存，反而推高平均 CPI 甚至拉长译码关键路径 $T_{\text{clk}}$。在微架构层（见 3.2.2 与 3.2.4），将五级流水线切细为二十级超深流水线虽能缩短单级门延迟并推高主频 $f_{\text{clk}}$，一旦遭遇分支预测失误，冲刷重填十几级流水线的空泡拍数会直接抬升平均 CPI。在存储层次上（见 3.3.1），盲目扩大一级缓存容量虽能减少缺失停顿并压低 CPI，但大尺寸静态随机存取存储器（static random-access memory，简称 SRAM，依靠六晶体管触发器保存数据的高速片上存储阵列）译码变慢，又会迫使核心拉长时钟周期 $T_{\text{clk}}$。任何局部改动的净收益都必须回到三因子的乘积上整体结算，如下图所示。

![处理器性能铁律将执行时间分解为动态指令数、每指令周期数与时钟周期三因子的乘积，单层改进常引发跨层反向拉扯。](fig/cpu_iron_law.svg){width=90%}

当视角从单核顺序程序扩展到流水线部件与在线集群时，单一的“执行时间”分化为延迟与吞吐量两个正交维度。延迟度量单笔任务从发起请求到完整收到结果所经历的端到端墙上时间（wall-clock time），常用单位为纳秒（ns）、微秒（us）、毫秒（ms）或秒（s）。吞吐量（在传输通道中也称带宽 bandwidth）度量单位时间内系统成功完成的任务总量，在线微服务（见 4.3.8）常用每秒查询数（queries per second，简称 QPS），块存储设备（见 3.4.2）常用每秒输入输出操作数（input/output operations per second，简称 IOPS），内存与网络链路常用每秒传输字节数（GB/s），科学计算常用每秒浮点运算次数（floating-point operations per second，简称 FLOP/s），大语言模型推理则常用每秒生成词元数（tokens/s）。

延迟与吞吐量仅在系统严格串行、任意时刻至多只有一笔任务在途且无重叠时才互为倒数。一旦引入空间并行、时间流水线（pipelining）或批处理（batching），两者便彻底解耦。正如 3.2.2 的五级流水线所示，插入级间寄存器使单条指令延迟微幅增加，五条指令重叠推进却让指令吞吐量提升近五倍。在线推理与磁盘写合并同样利用凑批摊薄权重读取与寻道开销，成倍提高系统总吞吐量，代价则是单笔请求付出了额外的凑批等待延迟。性能优化的起点始终是明确服务等级目标（service level objective，简称 SLO，即系统承诺的延迟上界或吞吐下界量化契约），界定当前是在延迟约束下最大化吞吐量，还是在给定流量下压缩单次响应耗时。

## 尾延迟扇出放大、均值准则与延迟阶梯

真实系统的请求延迟很少服从对称正态分布，普遍呈右偏长尾形态。绝大多数请求命中片上缓存快速返回，耗时仅 1 ms 至 2 ms；少数请求却因缺页中断、垃圾回收停顿、固态盘后台擦除或传输控制协议（transmission control protocol，简称 TCP，提供可靠字节流重传的传输层协议）丢包重传而停滞数十至数百毫秒。算术平均将极端慢请求平摊到海量快请求中，掩盖了尾部卡顿。系统工程因此采用分位数（percentile）刻画分布，将请求耗时升序排列后，50% 位置的中位数记作 P50，代表常规请求体验；95%、99% 与 99.9% 位置分别记作 P95、P99 与 P999，统称尾延迟，代表最慢的 5%、1% 与 0.1% 请求所经历的耗时上界。

在微服务与分布式检索架构（见 4.3.8）中，前端接收一次请求后常需向后端并发派发数十至上百路子查询（并行扇出 fan-out），并等齐全部返回结果才能聚合响应。设一次前端请求并行查询 $m = 100$ 台独立后端节点，每台节点的单机 P99 延迟均为 10 ms（单次在 10 ms 内返回的概率为 $0.99$）。整笔请求在 10 ms 内完成的充要条件是 100 路独立子查询全部按时返回，其联合概率为

$$\Pr(\max_{1 \le i \le 100} T_i \le 10\text{ ms}) = \prod_{i=1}^{100} \Pr(T_i \le 10\text{ ms}) = 0.99^{100} \approx 0.366$$

高达 $1 - 0.366 = 63.4\%$ 的用户请求会突破单机 P99 阈值。百路扇出把单节点的尾部毛刺放大成了前端的常态体验，这一乘积放大机制如下图所示。

![单节点右偏延迟分布中算术平均值掩盖了尾部慢请求，百路并行扇出同步等待进一步将单机 P99 违约概率放大至六成以上。](fig/fanout_tail.svg){width=90%}

把包含 $K$ 项负载的基准测试套件（benchmark suite，测量规范见 5.2.2）浓缩为单个综合分值时，均值公式必须严格匹配被汇总量的物理量纲。算术平均数（arithmetic mean）、加权调和平均数（harmonic mean）与几何平均数（geometric mean）分别定义为

$$\overline{T}_{\text{arith}} = \frac{1}{K} \sum_{i=1}^{K} T_i, \qquad \overline{R}_{\text{harm}} = \frac{\sum_{i=1}^{K} W_i}{\sum_{i=1}^{K} (W_i / R_i)}, \qquad \overline{S}_{\text{geom}} = \left(\prod_{i=1}^{K} S_i\right)^{1/K}$$

汇总顺序运行各测试一次的原始耗时 $T_i$ 须用算术平均，因为总耗时 $\sum T_i$ 与 $\overline{T}_{\text{arith}}$ 严格成正比。汇总处理速率 $R_i = W_i / T_i$（$W_i$ 为第 $i$ 项任务的工作量，等工作量时化简为 $K / \sum (1 / R_i)$）须用调和平均。例如连续执行两项各读取 1 GB 数据的任务，速率分别为 100 GB/s（耗时 0.01 s）与 10 GB/s（耗时 0.10 s），总计读取 2 GB 耗时 0.11 s，真实有效速率 $2 / 0.11 \approx 18.18\text{ GB/s}$ 恰好等于等权调和平均 $200 / 11 \approx 18.18\text{ GB/s}$；直接对速率取算术平均则会得出虚高三倍的 55.0 GB/s。

当各子项耗时跨越多个数量级时，标准评测（如 SPEC CPU）先选定参考基准机（reference machine），算出被测机在各子项上的无量纲归一化加速比 $S_i = T_{\text{ref}, i} / T_{\text{sys}, i}$ 再作汇总。弗莱明（Philip J. Fleming）与华莱士（John J. Wallace）证明，对归一化加速比误用算术平均会引发基准机选择悖论[^521-fleming-1986]。

[^521-fleming-1986]: Philip J. Fleming 与 John J. Wallace 于 1986 年在《Communications of the ACM》第 29 卷第 3 期发表的论文《How Not to Lie with Statistics, The Correct Way to Summarize Benchmark Results》中证明，汇总无量纲归一化性能比值时，几何平均数是唯一保持两台机器相对优劣排名不随参考基准机改变而翻转的统计量。

设甲机在两项测试上耗时 10 s 与 100 s，乙机对称耗时 100 s 与 10 s，两机总耗时同为 110 s、整体严格打平。以甲机为基准时，乙机两项加速比为 $0.1$ 与 $10.0$，算术平均给出 $5.05$，宣称乙机快五倍；改以乙机为基准时，甲机加速比变为 $10.0$ 与 $0.1$，算术平均同样给出 $5.05$，又宣称甲机快五倍。几何平均则利用乘积可分解性消去了参考机耗时 $T_{\text{ref}, i}$，无论更换哪台参考机，甲乙两机的几何平均加速比之比恒为 $(0.1 \times 10.0)^{1/2} = 1.00$。三类均值的量纲对应准则如下图所示，下方的 `summarize_metrics` 函数实现了完整的核算逻辑。

![原始耗时、处理速率与无量纲归一化加速比分别对应算术平均、调和平均与几何平均，错配均值会导致虚高速率或排名翻转。](fig/means_aggregation.svg){width=90%}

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

除度量公式外，系统设计者还需建立跨层级的绝对延迟数量级直觉。从处理器寄存器访问到跨洋海底光缆往返，现代计算操作延迟横跨九个数量级（$10^{-10}\text{ s}$ 至 $10^{-1}\text{ s}$）。迪恩（Jeff Dean）等人推广了人类时间放大法，将 3.0 GHz 处理器单周期 0.33 ns 按三十亿倍（$3 \times 10^9$）放大为 1 秒（1 ns 对应 3 秒）。下表汇总了裸机服务器与数据中心各层级的典型延迟与物理机制（具体机器随主频与虚拟化略有浮动，如 3.3.1 在 2.20 GHz 云虚拟机上实测的一级、二级缓存与主存延迟分别为 2.3 ns、5.8 ns 与 107 ns，量级完全一致）。

| 系统层级与典型操作 | 典型物理延迟 | 约合周期数 | 放大三十亿倍 | 主导物理与架构机制 |
| --- | --- | --- | --- | --- |
| 寄存器读写与简单整数运算 | 0.33 ns | 1 | 1 秒 | 核心内触发器翻转与极短金属走线 |
| 一级数据缓存（L1 cache）命中 | 1.3 ns | 4 | 4 秒 | 紧邻执行单元的小容量 6T SRAM 阵列 |
| 二级缓存（L2 cache）命中 | 4.0 ns | 12 | 12 秒 | 单核私有中容量 SRAM 译码与走线 |
| 分支预测失误流水线冲刷 | 5.0 ns | 15 | 15 秒 | 排空错误投机指令并重填前端流水线 |
| 三级共享缓存（L3 cache）命中 | 15 ns | 45 | 45 秒 | 跨片上互连网络访问多核共享 SRAM |
| 本地主存（DRAM）随机访问 | 80 ns | 240 | 4 分钟 | 跨封装引脚、行激活与电容电荷感测放大 |
| 同机架远程直接内存访问（RDMA）读 | 2 us | 6,000 | 1.7 小时 | 绕过内核、网卡硬件直读邻近节点内存 |
| 本地 NVMe 固态硬盘随机 4 KiB 读 | 25 us | 75,000 | 20.8 小时 | PCIe 总线交互与闪存浮栅阈值电压感测 |
| 同数据中心内核协议栈 TCP 往返 | 150 us | 450,000 | 5.2 天 | 内核态上下文切换、协议栈处理与交换转发 |
| 跨大洋广域网（WAN）光纤往返 | 150 ms | 450,000,000 | 14.3 年 | 万余公里石英光纤中的光速传播与多跳路由 |

这张阶梯表划出了三道系统物理边界。第一道边界位于片上 SRAM（45 秒以内）与板级动态随机存取存储器（dynamic random-access memory，简称 DRAM，利用单晶体管配单电容存储电荷的主存芯片，放大后达 4 分钟）之间，单次主存缺失令核心停顿两百余拍，构成了 3.3.1 数据分块与 3.2.4 乱序窗口的动因。第二道边界出现了“远端内存快于本地外存”的倒挂，借助远程直接内存访问（remote direct memory access，简称 RDMA，由智能网卡硬件直读远端主机内存而绕过双方内核的技术，见 4.2.5），同机架跨机读内存（2 us）已比经由快捷外设互连标准（peripheral component interconnect express，简称 PCIe，连接处理器与高速外设的串行点对点总线）读取本机非易失性内存主机控制器接口固态硬盘（non-volatile memory express solid-state drive，简称 NVMe SSD，约 25 us）快十倍以上。第三道边界受石英光纤光速（约 200 km/ms）刚性限制，一万五千公里广域网（wide area network，简称 WAN）单程传播即需 75 ms 以上，跨洲系统只能依赖边缘缓存与异步复制。

## 阿姆达尔定律、异构多核与通用扩展性定律

当单核纵向提速受阻时，系统依靠局部硬件加速或多处理器横向并行继续扩展。1967 年，阿姆达尔（Gene M. Amdahl）提出了支配局部优化与固定规模并行的阿姆达尔定律（Amdahl's law）[^521-amdahl-1967]。

[^521-amdahl-1967]: Gene M. Amdahl 于 1967 年在春季联合计算机会议（AFIPS Spring Joint Computer Conference，第 30 卷）发表的论文《Validity of the Single Processor Approach to Achieving Large Scale Computing Capabilities》中指出，生产负载中固有的顺序执行片段限制了并行机器的加速上限。

记原始单处理器运行时间 $T_1$ 中可被加速或并行化的时间占比为 $f \in [0, 1]$，剩余严格串行或不受优化影响的时间占比为 $1 - f$（部分文献及 5.1.1 将串行比例记为 $f$，两式仅互换 $f$ 与 $1 - f$ 的符号）。将占比为 $f$ 的部分提速 $P$ 倍后，新耗时 $T_P = T_1 (1 - f) + T_1 f / P$，对应固定负载加速比及其渐近上界

$$S(P) = \frac{T_1}{T_P} = \frac{1}{(1 - f) + \frac{f}{P}} \le \frac{1}{1 - f}$$

该式揭示了两条核心准则。其一是优先加速常见路径，把占总时间 $30\%$ 的模块提速 10 倍仅获 $1 / (0.70 + 0.03) \approx 1.37$ 倍总加速，而把占 $60\%$ 的主干热点提速 2 倍即可获 $1 / (0.40 + 0.30) \approx 1.43$ 倍收益。其二是串行残余对大规模并行的硬性封顶，包含 $1 - f = 0.04$ 串行片段的程序，即便投入上万张计算卡，总加速比也绝不超过 $1 / 0.04 = 25$ 倍。

2008 年，希尔（Mark D. Hill）与马蒂（Michael R. Marty）将阿姆达尔定律推广至固定硅片面积预算下的多核架构设计，定量阐明了异构多核的优势[^521-hill-marty-2008]。设芯片总面积至多容纳 $N$ 个性能为 $1$ 的基准小核等效单元（base core equivalents，简称 BCE）。受微架构波拉克法则（Pollack's rule）制约，耗费 $r$ 份面积建造一颗宽乱序窗口大核仅能换来亚线性单核性能 $\text{perf}(r) = r^{\gamma}$（典型取平方根 $\gamma = 0.5$）。对称同构方案铺设 $N / r$ 颗相同大核；非对称异构方案仅用 1 颗耗费 $r$ 份面积的大核攻坚串行段 $1 - f$，其余 $N - r$ 份面积铺设高面积效率的基准小核，并在并行段让大小核协同工作（总并行算力达 $r^{\gamma} + N - r$），两种方案的加速比分别为

$$S_{\text{sym}}(N, r) = \frac{1}{\frac{1 - f}{r^{\gamma}} + \frac{f}{r^{\gamma} (N / r)}}, \qquad S_{\text{asym}}(N, r) = \frac{1}{\frac{1 - f}{r^{\gamma}} + \frac{f}{r^{\gamma} + N - r}}$$

[^521-hill-marty-2008]: Mark D. Hill 与 Michael R. Marty 于 2008 年在《IEEE Computer》第 41 卷第 7 期发表的论文《Amdahl's Law in the Multicore Era》中建立了固定片上资源预算下同构多核与非对称异构多核的加速比上界模型。

取预算 $N = 16$、$f = 0.90$、$\gamma = 0.5$ 核算，铺满 16 颗同构小核（$r = 1$）加速比为 $6.40$；改放 4 颗四倍面积同构大核（$r = 4, \text{perf}(4) = 2$）因并行总算力缩至 $8$，加速比降至 $6.15$；而 1 颗大核搭配 12 颗小核的异构芯片使串行段提速 2 倍且并行段保有 $14$ 份总算力，加速比跃升至 $8.75$。现代处理器的性能核加能效核架构，以及智算节点以强单核 CPU 搭配海量轻量核 GPU（见 5.3.1），皆遵循这一面积分配法则。

阿姆达尔定律假定问题总规模固定不变，称为强扩展（strong scaling）。1988 年，古斯塔夫森（John L. Gustafson）指出，高分辨率科学仿真与大模型训练通常保持墙上运行时间预算固定，让计算工作量随处理器数 $P$ 同比例放大，称为弱扩展（weak scaling）[^521-gustafson-1988]。记在 $P$ 处理器并行机上实测的并行段耗时占比为 $f'$、串行段占比为 $1 - f'$，将这份放大后的任务退回单核执行需耗时 $(1 - f') + P f'$，从而导出随 $P$ 线性增长的放大加速比

$$S_{\text{scaled}}(P) = (1 - f') + P f' = P - (P - 1)(1 - f')$$

当 $P = 64$ 且 $f = f' = 0.95$ 时，固定负载阿姆达尔强扩展加速比为 $15.42$ 倍，而放大负载的古斯塔夫森弱扩展加速比可达 $60.85$ 倍。

[^521-gustafson-1988]: John L. Gustafson 于 1988 年在《Communications of the ACM》第 31 卷第 5 期发表的论文《Reevaluating Amdahl's Law》中确立了固定运行时间下随处理器规模放大负载的弱扩展加速比定律。

不过，前两条定律均预测吞吐量随 $P$ 单调不减，无法解释真实压测中并发越过临界点后吞吐掉头下跌的倒退扩展（retrograde scaling）。冈瑟（Neil J. Gunther）为此提出了通用扩展性定律（Universal Scalability Law，简称 USL）[^521-gunther-usl]，将并发度 $P$ 下的相对吞吐容量 $C(P) = X(P) / X(1)$ 建模为

$$C(P) = \frac{P}{1 + \alpha (P - 1) + \beta P (P - 1)}, \qquad P^* = \sqrt{\frac{1 - \alpha}{\beta}}$$

[^521-gunther-usl]: Neil J. Gunther 在专著《Guerrilla Capacity Planning, A Tactical Approach to Planning for Highly Scalable Applications and Services》（Springer，2007 年）中系统阐述了通用扩展性定律及争用与一致性退化参数回归方法。

三条扩展性定律的变化轨迹对照如下图所示。分母中的串行争用系数 $\alpha \ge 0$ 度量共享互斥锁（见 5.1.2）或集中队列排队，$\beta = 0$ 时退化为 $1 - f = \alpha$ 的阿姆达尔定律；一致性串扰系数 $\beta \ge 0$ 度量多核缓存一致性失效广播（见 3.3.3）、伪共享乒乓弹跳（见 5.1.1）或节点两两同步代价。因 $P$ 个执行体间存在 $P(P - 1) / 2$ 对交互，二次项 $\beta P^2$ 终将压倒分子 $P$，使吞吐在导数为零的最优并发度 $P^*$ 处见顶回落。

![古斯塔夫森弱扩展线性增长、阿姆达尔强扩展渐近封顶与冈瑟通用扩展性定律在一致性串扰下越过最优并发度后见顶回落的轨迹对比。](fig/scalability_laws.svg){width=90%}

对 $\alpha = 0.04$、$\beta = 0.00375$ 的共享内存服务，峰值并发度为 $P^* = \sqrt{0.96 / 0.00375} = 16$，对应最大相对吞吐 $C(16) = 6.40$ 倍；若盲目开到 $P = 64$ 条线程，阿姆达尔公式预测 $18.18$ 倍，计入一致性广播风暴后的真实吞吐却跌至 $C(64) \approx 3.43$ 倍。工程中只需在 $P = 1, 2, 4, 8$ 等低并发点实测吞吐并回归拟合出 $\alpha$ 与 $\beta$，即可提前诊断锁争用或一致性退化瓶颈（代码优化手段见 5.2.6）。下方函数实现了上述扩展性模型的定量计算。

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

## 利特尔定律在途并发与排队尾延迟拐点

在内存控制器、磁盘队列与网络交换机中，吞吐量与驻留延迟受稳态流量守恒与排队随机拥塞支配。1961 年，利特尔（John D. C. Little）证明了稳态系统的普遍守恒关系，即利特尔定律（Little's law）[^521-little-1961]

$$L = \lambda W$$

其中 $\lambda$ 为稳态平均到达率（即实际吞吐量），$W$ 为请求在系统内的平均总驻留时间（含排队等待与实际服务），$L$ 为系统内平均同时存在的在途请求数。只要系统长期处于平均到达率等于平均离开率的稳态，无论流量分布与内部调度顺序如何，该恒等式均严格成立。

[^521-little-1961]: John D. C. Little 于 1961 年在《Operations Research》第 9 卷第 3 期发表的论文《A Proof for the Queuing Formula L = λW》中给出了稳态流量恒等式的严格证明；同年 John F. C. Kingman 在《Mathematical Proceedings of the Cambridge Philosophical Society》第 57 卷提出了一般单服务台队列 G/G/1 的重负载等待时间近似公式。

将利特尔定律应用于数据通道，即可导出带宽延迟积（bandwidth-delay product）准则。要持续填满峰值带宽为 $\text{BW}$、单次往返延迟（round-trip time，简称 RTT）确定的硬件管道而不产生空闲气泡，管道内必须时刻维持至少 $B_{\text{flight}} = \text{BW} \times \text{RTT}$ 的在途字节数（bytes in flight）。

这一乘积直接揭示了通用 CPU 与 AI 加速器的微架构分野。对双倍数据速率同步动态随机存取内存（double data rate synchronous DRAM，简称 DDR），设整机 DDR5 主存带宽为 $100\text{ GB/s}$、往返延迟为 $80\text{ ns}$，填满管道需同时保持 $100 \times 80 = 8000\text{ B}$ 在途数据，折合 $125$ 条 64 B 缓存行；而单颗 CPU 核心的缺失状态保持寄存器（miss status holding register，简称 MSHR，追踪未完成缓存缺失的硬件表项，见 3.3.2）通常仅有 16 至 32 个槽位，单核至多拉出约 25 GB/s，必须靠多核并发与硬件预取才能填满整机主存带宽。对配备高带宽显存（high bandwidth memory，简称 HBM，采用三维堆叠超宽接口的显存器件）的加速卡，其 HBM3 带宽高达 $3350\text{ GB/s}$、延迟约 $100\text{ ns}$，所需在途字节跃升至 $335000\text{ B}$（逾 2600 笔 128 B 显存事务同时在途），这正是 GPU 在片上常驻数万条硬件线程通过单周期零开销切换来掩盖显存延迟的定量依据（见 5.3.1 与 5.3.2），如下图所示。

![利特尔定律揭示流水线管道重叠并发可在不缩短单次往返延迟的前提下提升吞吐，填满高带宽内存管道需要充足的在途字节。](fig/little_pipeline.svg){width=90%}

当请求到达或服务耗时存在随机起伏时，即便平均到达率 $\lambda$ 小于最大服务速率 $\mu = 1 / S$（$S$ 为空载单次平均服务时间），短时突发仍会引发排队。记服务部件利用率为 $\rho = \lambda / \mu \in [0, 1)$。在泊松到达、指数服务时间的单服务台 M/M/1 队列中，稳态总驻留时间服从参数为 $\mu - \lambda$ 的指数分布，其平均总驻留延迟 $W$ 与 $q$ 分位尾延迟 $W(q)$ 为

$$W = \frac{1}{\mu - \lambda} = \frac{S}{1 - \rho}, \qquad W(q) = \frac{-\ln(1 - q)}{1 - \rho} S$$

对一般分布的 G/G/1 队列，金曼（John F. C. Kingman）给出的重负载平均纯排队等待时间 $W_q = W - S$ 近似公式为

$$W_q \approx \left(\frac{\rho}{1 - \rho}\right) \left(\frac{c_a^2 + c_s^2}{2}\right) S$$

其中 $c_a$ 与 $c_s$ 分别为到达间隔与服务时间的变异系数（标准差除以均值）。指数分布满足 $c_a = c_s = 1$，退化为 M/M/1 的 $\frac{\rho}{1 - \rho} S$；定长同步节拍系统满足 $c_a = c_s = 0$，在 $\rho < 1$ 时零排队；而突发流量（$c_a = 2$）叠加垃圾回收或重查询（$c_s = 3$）使变异因子达到 $(4 + 9) / 2 = 6.5$，在同利用率下将等待时间放大 6.5 倍。

分母 $1 - \rho$ 决定了高利用率下的非线性陡升拐点。以 $S = 1.0\text{ ms}$（$\mu = 1000\text{ QPS}$）的 M/M/1 服务为例，$\rho = 0.50$ 时平均延迟仅 $2.0\text{ ms}$、P99 尾延迟（$4.605$ 倍均值）为 $9.21\text{ ms}$；$\rho = 0.80$ 时平均延迟仍仅 $5.0\text{ ms}$，P99 已升至 $23.03\text{ ms}$；一旦压至 $\rho = 0.95$ 与 $\rho = 0.99$，平均延迟陡增至 $20.0\text{ ms}$ 与 $100.0\text{ ms}$，P99 更恶化至 $92.10\text{ ms}$ 与 $460.52\text{ ms}$。因此交互式在线服务必须预留 20% 至 30% 的利用率裕度，并同步压低变异系数 $c_a$ 与 $c_s$，如下图所示。

![服务部件利用率越过 0.75 至 0.80 区间后排队延迟呈非线性陡升，P99 尾延迟与突发流量方差会将平均延迟成倍放大。](fig/queue_hockey_stick.svg){width=90%}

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

对依次流经 $K$ 个异构部件的多阶段系统，记单笔任务对第 $k$ 个部件的平均累计服务需求为 $D_k$。单任务空载最小响应时间为 $D_{\text{sum}} = \sum_{k=1}^{K} D_k$，服务需求最大的瓶颈部件需求为 $D_{\max} = \max_{1 \le k \le K} D_k$。因瓶颈部件利用率 $X(N) \cdot D_{\max} \le 1$，结合利特尔定律 $R(N) = N / X(N)$ 可得并发度 $N$ 下的吞吐渐近上界、响应时间渐近下界与饱和并发度拐点 $N^*$

$$X(N) \le \min\!\left(\frac{N}{D_{\text{sum}}},\; \frac{1}{D_{\max}}\right), \qquad R(N) \ge \max\!\left(D_{\text{sum}},\; N \cdot D_{\max}\right), \qquad N^* = \frac{D_{\text{sum}}}{D_{\max}}$$

例如某在线识别流水线每笔请求需 CPU 预处理 $2\text{ ms}$、GPU 推理 $8\text{ ms}$、网卡回传 $2\text{ ms}$，则 $D_{\text{sum}} = 12\text{ ms}$、$D_{\max} = 8\text{ ms}$，极限吞吐被 GPU 封顶在 $1 / 0.008 = 125\text{ QPS}$，饱和拐点为 $N^* = 12 / 8 = 1.5$。并发度越过 $N^*$ 后继续加压只会让请求堆积在瓶颈队列中，使延迟按 $N \cdot D_{\max}$ 线性膨胀；只要不削减瓶颈需求 $D_{\max}$，优化其他非瓶颈部件均无法抬升系统极限吞吐。

在内存总线、直接内存访问（direct memory access，简称 DMA，无需处理器核心逐字节干预即可批量搬运数据的硬件引擎）与高速网络传输中，硬件标称峰值带宽 $\text{BW}_{\text{peak}}$ 与应用实测有效载荷带宽（effective bandwidth，又称有效吞吐 goodput）之间同样隔着固定启动延迟、访问粒度放大与协议包头三重折损。传输 $B$ 字节有效载荷的总耗时 $T(B)$ 包含固定启动开销 $T_0$ 与流式传输耗时 $B / \text{BW}_{\text{peak}}$，由此导出霍克尼（Roger W. Hockney）半带宽方程

$$T(B) = T_0 + \frac{B}{\text{BW}_{\text{peak}}}, \qquad \text{BW}_{\text{eff}}(B) = \text{BW}_{\text{peak}} \cdot \frac{B}{B + B_{1/2}}, \qquad B_{1/2} = T_0 \cdot \text{BW}_{\text{peak}}$$

特征尺度 $B_{1/2} = T_0 \cdot \text{BW}_{\text{peak}}$ 称为半带宽消息长度（half-bandwidth message length）。当 $B = B_{1/2}$ 时有效带宽恰为峰值的 $50\%$；要达到硬件峰值带宽的 $90\%$，单次连续传输载荷必须满足 $B \ge 9 B_{1/2}$。以经由 PCIe 5.0 x16 总线向加速卡发起异步 DMA 拷贝为例，单向峰值带宽约 $\text{BW}_{\text{peak}} = 64\text{ GB/s}$（$64\text{ B/ns}$），描述符提交与握手启动开销约 $T_0 = 2.0\text{ us} = 2000\text{ ns}$，对应半带宽长度 $B_{1/2} = 128000\text{ B}$（125 KiB）。逐次拷贝 4 KiB（4096 B）小张量需耗时 $2064\text{ ns}$，有效带宽仅 $1.98\text{ GB/s}$（不足峰值的 $3.1\%$）；唯有通过张量融合缓冲拼接至 $9 B_{1/2} = 1.152\text{ MB}$ 以上整块搬运，有效带宽才能攀升至九成峰值的 $57.6\text{ GB/s}$。

即便大批次摊薄了启动时间 $T_0$，物理链路实际传输的字节数 $B_{\text{wire}}$ 仍常大于算法消费的有效字节 $B_{\text{useful}}$。第一项放大源于最小访问粒度，CPU 内存以 64 B 缓存行为突发粒度（见 3.3.1），NVMe 固态盘以 4 KiB 页为粒度；大步长稀疏读取若在每条 64 B 缓存行中仅取 1 个 8 B 双精度数（`double`），即便物理内存总线满载运行在 100 GB/s，供给算子的有效带宽也仅剩 $12.5\text{ GB/s}$。第二项放大源于协议封装与校验开销，包括 PCIe 事务包头与循环冗余校验（cyclic redundancy check，简称 CRC，检测传输位翻转的校验码）、融合以太网远程直接内存访问（RDMA over Converged Ethernet，简称 RoCE，在以太网帧上承载 RDMA 报文的协议）帧头，以及服务器主存标配的纠错码（error-correcting code，简称 ECC，每 64 bit 数据附加 8 bit 校验位，见 3.4.1）。有效带宽曲线与流量放大模型如下图所示，下方函数给出了计入三重折损的核算实现。

![单次传输载荷达到半带宽消息长度的九倍方可获得九成峰值带宽，跨缓存行稀疏读取与协议包头会进一步放大物理总线流量。](fig/effective_bw.svg){width=90%}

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

从处理器性能铁律、尾延迟扇出放大与均值汇总准则，到界定横向并发边界的扩展性三定律，再到支配动态管道与总线效率的利特尔定律、排队拐点与半带宽方程，这些定量法则共同构建了性能工程的理论基座。真实调优现场不能靠猜测向公式填数，必须精准实测程序在各部件上的串行耗时、排队水位与物理总线流量放大比例。5.2.2 将讲解高精度时钟计时、无偏基准测试规范与软硬件性能剖析工具，提取上述定律所需的实测参数；5.2.3 则进一步将处理器算力峰值与通道有效带宽融合为计算强度屋顶线（Roofline）模型，指导算子级与系统级性能优化。

## 参考来源

| 作者或机构 | 文献、专著或课程章节 | 核心技术贡献与本节对应内容 |
| --- | --- | --- |
| John L. Hennessy, David A. Patterson | 《Computer Architecture, A Quantitative Approach》第 6 版（Morgan Kaufmann，2017 年）第 1 章 | 处理器性能铁律三因子分解、量化设计常见路径原则与基准测试汇总方法 |
| Philip J. Fleming, John J. Wallace | How Not to Lie with Statistics, The Correct Way to Summarize Benchmark Results，《Communications of the ACM》29(3)，1986 年 | 无量纲归一化基准测试汇总中几何平均数的唯一排名不变性证明与基准机悖论分析 |
| Jeffrey Dean, Luiz André Barroso | The Tail at Scale，《Communications of the ACM》56(2)，2013 年 | 大规模分布式扇出架构中的高分位尾延迟乘积放大机理与工程抑制策略 |
| Gene M. Amdahl | Validity of the Single Processor Approach to Achieving Large Scale Computing Capabilities，《AFIPS Conference Proceedings》第 30 卷，1967 年 | 固定问题规模下串行执行比例对并行加速比渐近上限的定量约束 |
| Mark D. Hill, Michael R. Marty | Amdahl's Law in the Multicore Era，《IEEE Computer》41(7)，2008 年 | 固定芯片面积预算与波拉克法则约束下同构多核与非对称异构多核的加速比模型 |
| John L. Gustafson | Reevaluating Amdahl's Law，《Communications of the ACM》31(5)，1988 年 | 固定墙上运行时间预算下随处理器规模同比例放大负载的弱扩展线性加速定律 |
| Neil J. Gunther | 《Guerrilla Capacity Planning, A Tactical Approach to Planning for Highly Scalable Applications and Services》（Springer，2007 年） | 计入串行争用系数与缓存一致性二次串扰系数的通用扩展性定律及倒退峰值回归 |
| John D. C. Little, John F. C. Kingman | A Proof for the Queuing Formula L = λW，《Operations Research》9(3)，1961 年；The Single Server Queue in Heavy Traffic，《Math. Proc. Cambridge Philos. Soc.》第 57 卷，1961 年 | 分布无关的稳态在途并发守恒定律及一般单服务台队列重负载等待时间变异放大公式 |
