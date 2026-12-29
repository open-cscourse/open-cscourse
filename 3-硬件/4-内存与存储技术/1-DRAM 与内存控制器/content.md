# DRAM 与内存控制器

当处理器末级静态随机存取存储器（static random-access memory，简称 SRAM，依靠六只晶体管交叉耦合维持双稳态电位的片上高速存储介质）发生缓存缺失时，硬件必须越过片外总线，向容量达数十吉字节至数太字节的主存（main memory）取回一条 64 B 的高速缓存行。在主存颗粒内部，同样读取 64 B 的两笔请求却面临超过三倍的延迟鸿沟：若目标数据所在行已锁存在存储体的行缓冲（row buffer）中，颗粒只需约 14 ns 即可将首笔数据推上引脚；若该行缓冲正被另一行占据，硬件必须先写回并关闭旧行、将漫长的金属位线重新均衡至中间参考电位、再开启新行等待微弱电荷放大稳定，仅核心阵列耗时便拉长至 42 ns 至 50 ns 以上。这道悬殊的延迟阶梯，源于 Robert H. Dennard 于 1968 年发明的动态随机存取存储器（dynamic random-access memory，简称 DRAM，用微型电容电荷有无表示二进制位的易失性高密度存储器）单晶体管单电容（one-transistor one-capacitor，简称 1T1C）单元[^341-dennard-1968]。以一只微型电容替代六管静态锁存器，让指甲盖大小的硅裸片得以容纳 16 Gb 至 32 Gb 比特，同时也引入了每次读取都会摊平电容电压的破坏性读出、长位线数十纳秒充放电延迟以及周期性漏电刷新三大物理约束。现代计算机正是依靠从通道到子阵列的多级并行切分，配合集成在系统级芯片（system on chip，简称 SoC，将处理器核心、缓存与外设控制器整合在同一裸片上的集成芯片）内的内存控制器（memory controller）实施时序跟踪与乱序公平调度，在成百上千亿只漏电电容上兑现高带宽、低延迟与多核服务质量。

[^341-dennard-1968]: 单晶体管单电容 DRAM 单元由 Robert H. Dennard 于 1967 年提出并于 1968 年获批美国专利 US3387286《Field-Effect Transistor Memory》，奠定了高密度半导体主存的工业基础。

## 单晶体管单电容破坏性读出与多级并行阵列

现代 DRAM 裸片的高存储密度源于极简的 1T1C 单元版图。每个单元仅含一只访问晶体管（access transistor）和一只容值约 20 fF 至 30 fF（$1\ \text{fF} = 10^{-15}\ \text{F}$）的深沟槽或叠层存储电容 $C_s$。电容一端接固定参考电位，另一端经访问晶体管源漏沟道连往纵向金属位线（bitline，简称 BL），晶体管栅极连往横向贯通整行的字线（wordline，简称 WL）。电容充至核心电压 $V_{\text{DD}}$（约 1.1 V 至 1.2 V）代表逻辑 1，放空至 0 V 代表逻辑 0。为摊薄外围放大电路面积，单根纵向位线通常挂接 512 至 1024 个单元，累加的结电容与走线寄生电容令位线总电容 $C_{\text{BL}}$ 达 $C_s$ 的 5 倍至 10 倍。因此每次读取都必须经历“预充电均衡、电荷共享、差分感测再生回写”三步模拟闭环，如下图所示。

![1T1C 存储单元经高寄生电容位线完成电荷共享破坏性读出，再由交叉耦合差分灵敏放大器兼作行缓冲实施正反馈再生与满幅回写的物理闭环。](fig/cell_read_restore.svg){width=90%}

第一步预充电均衡中，所有字线关断，均衡电路将主位线 BL 与互补参考位线 $\overline{\text{BL}}$ 预先充至中间电位 $V_{\text{DD}} / 2$ 后浮空待命。第二步行激活与电荷共享中，行译码器抬高目标字线 WL，整行上万只访问晶体管同步导通，各单元电容 $C_s$ 与对应位线 $C_{\text{BL}}$ 连通并重分配电荷，主位线相对于 $V_{\text{DD}} / 2$ 产生的电压偏移 $\Delta V$ 为：

$$
\Delta V = \pm \frac{C_s}{C_s + C_{\text{BL}}} \cdot \frac{V_{\text{DD}}}{2}
$$

因 $C_{\text{BL}} \gg C_s$，有效压差 $\Delta V$ 极为微弱：以典型参数 $C_s = 25\ \text{fF}$、$C_{\text{BL}} = 225\ \text{fF}$、$V_{\text{DD}} = 1.1\ \text{V}$ 代入核算，位线偏移 $\Delta V$ 仅有 $\pm \frac{25}{25 + 225} \times 0.55\ \text{V} = \pm 55\ \text{mV}$；同时电容 $C_s$ 原有的满幅电位在连通瞬间即被摊平至约 $0.605\ \text{V}$ 或 $0.495\ \text{V}$，原始状态当场损毁，称为破坏性读出（destructive read）。高密度芯片普遍采用折叠位线（folded-bitline）版图，让互补位线 BL 与 $\overline{\text{BL}}$ 紧邻平行布线并周期性交叉扭转，使字线跳变耦合过来的电磁毛刺在两条位线上呈现为幅值一致的共模噪声。随后第三步感测再生启动：位线末端的交叉耦合差分灵敏放大器（sense amplifier，利用正反馈将微小输入压差拉大至电源轨满幅电位的模拟锁存器）相减抵消共模噪声，将 BL 拉至全摆幅 $V_{\text{DD}}$ 或 0 V；为防止访问晶体管传输高电平时产生阈值电压损失，片内电荷泵会将导通字线的驱动电压 $V_{\text{PP}}$ 抬高至约 2.5 V（显著高于 $V_{\text{DD}}$ 加晶体管阈值电压），让全摆幅 $V_{\text{DD}}$ 无损顺着位线反向给 $C_s$ 充放电直至恢复满幅电荷。整排锁存了全摆幅电位的灵敏放大器兼任容量为 2 KiB 至 8 KiB 的高速静态锁存区，即行缓冲。只要字线不关闭，后续对同行不同列的读写均可直接在行缓冲上高速完成。

为截短单根字线与位线的电阻电容延迟并提供多路并发，DRAM 自顶向下按六级层次嵌套组织。需区分“内存列”（rank）与矩阵“列地址”（column）：前者指同一通道上共享命令地址总线、锁步并联拼出外部数据宽度的物理芯片组，后者则是二维存储阵列内的列选通索引，完整物理层级与地址映射对比如下图所示。

![从独立通道、锁步内存列、体组与存储体直至局部子阵列的六级物理层次，以及行连续映射、缓存行交错映射与异或存储体散列的地址位域对比。](fig/dram_hierarchy_mapping.svg){width=92%}

顶层是拥有独立控制器与独立命令、地址、数据总线的内存通道（channel）。第二层是主板插槽上的双列直插内存模块（dual in-line memory module，简称 DIMM，承载多颗封装颗粒的标准化内存条电路板）。第三层是内存列，例如由 8 颗 8 位宽（x8）颗粒并联接收同一命令地址，在同一时钟拍锁步收发拼出 64 位总线宽度，同通道多内存列分时复用数据线。第四与第五层是颗粒内部的体组（bank group）与存储体（bank），如 DDR4 含 4 体组共 16 个存储体，DDR5 扩展至 8 体组共 32 个存储体；各存储体均配独立行译码器与独立行缓冲，控制器可向不同存储体交错流水拍发命令，依托存储体级并行（bank-level parallelism，简称 BLP，多存储体并发重叠内部阵列操作以隐藏单存储体延迟的机制）填满外部数据总线。第六层则是存储体内切分出的数十个子阵列（subarray），各自配备局部灵敏放大器排以将局部位线限制在 512 至 1024 行以内。

物理地址如何切分为各级索引，直接决定空间局部性与多体并行度的权衡。除去对应 64 B 缓存行内偏移的最低 6 位，下面的 `map_dram_address` 函数对比了两种典型位域映射策略。

```python
def map_dram_address(byte_addr, policy="cacheline_interleave", num_banks=16, row_bytes=8192, line_bytes=64):
    """将字节物理地址按指定映射策略拆解为 (row, bank, col) 三元组。"""
    line_idx = byte_addr // line_bytes
    cols_per_row = row_bytes // line_bytes
    if policy == "row_locality":
        col = line_idx % cols_per_row
        bank = (line_idx // cols_per_row) % num_banks
    elif policy == "cacheline_interleave":
        bank = line_idx % num_banks
        col = (line_idx // num_banks) % cols_per_row
    else:
        raise ValueError(f"unknown policy: {policy}")
    row = line_idx // (cols_per_row * num_banks)
    return row, bank, col
```

行连续映射 `"row_locality"`（由高至低为行、体、列、偏移）令连续 16 个 64 B 缓存行全部落在第 0 号存储体同一行内，其余 15 个存储体在 8 KiB 跨度内闲置；缓存行交错映射 `"cacheline_interleave"` 则把存储体号紧贴在 6 位块偏移之上，使前 16 个相邻缓存行依次激活全部 16 个存储体并行流水，而第 17 个缓存行（偏移 1024 B）回绕至第 0 号存储体第 0 行第 1 列时照样命中已打开的行缓冲，兼顾多体并发与行命中。以一条挂载双内存列、总容量 32 GiB 的 DDR4 通道（35 位字节物理地址）为例，最低 6 位（位 5 至 0）为 64 B 缓存行内偏移，紧随其上的位 7 至 6 分配给 2 位体组号以优先满足更紧凑的跨体组列间隔，位 9 至 8 分配给体组内 2 位存储体号，位 10 分配给 1 位内存列索引，位 17 至 11 共 7 位定位 8 KiB 行内的 128 个列突发块，最高位 34 至 18 共 17 位则编码 131072 条字线行号。针对科学计算按 4096 B 或 65536 B 等二次幂步长按列遍历矩阵时低位存储体号不变、每步都撞入同一存储体不同行触发连续冲突的死角，商用控制器普遍叠加异或存储体散列（XOR bank hashing），将低位体号（位 9 至 6）与高位行地址的若干比特做按位异或生成最终物理体号，以极低门电路代价将大步长均匀打散至全部存储体。

## 存储体命令状态机与关键时序约束

DRAM 颗粒是听命于外部时钟的被动同步状态机。内存控制器遵照电子器件工程联合委员会（Joint Electron Device Engineering Council，简称 JEDEC，制定固态存储器接口与时序标准的国际组织）规范，将读写请求拆解为五类核心命令：行激活 `ACT` 开启目标字线将整行载入行缓冲；列读取 `RD` 与列写入 `WR` 在行已激活前提下从行缓冲突发传输一条缓存行（写入时同步回充对应电容）；预充电 `PRE` 关断当前字线并将位线均衡回 $V_{\text{DD}} / 2$；刷新 `REF` 在预充电态下按内部行计数器依次激活重写电荷。受模拟电阻电容常数与峰值电流制约，相邻命令须遵守下表所列的六项核心时序参数。

| 时序符号 | 英文全称与中文名称 | 底层物理电路约束根源 | DDR4-3200 / DDR5-4800 典型值 |
|---|---|---|---|
| $t_{\text{RCD}}$ | Row-to-Column Delay（行至列延迟） | 发 `ACT` 开启字线到行缓冲建立全摆幅电平、可发 `RD` 或 `WR` 的最短间隔 | 约 13.5 ns 至 16 ns |
| $t_{\text{CL}}$ | CAS Latency（列地址选通延迟） | 发 `RD` 选通列多路器到首拍数据抵达颗粒外部数据引脚的时间 | 约 13.5 ns 至 16 ns |
| $t_{\text{RAS}}$ | Row Active Time（行最小激活时间） | 发 `ACT` 到允许发 `PRE` 关断字线的下限，确保被破坏电容完成满幅电荷回充 | 约 32 ns 至 35 ns |
| $t_{\text{RP}}$ | Row Precharge Time（行预充电时间） | 发 `PRE` 关断旧字线到位线稳定在 $V_{\text{DD}} / 2$、允许下次 `ACT` 的最短时间 | 约 13.5 ns 至 16 ns |
| $t_{\text{RC}}$ | Row Cycle Time（行周期时间） | 同一存储体连续两次激活不同行的最短周期，满足 $t_{\text{RC}} = t_{\text{RAS}} + t_{\text{RP}}$ | 约 45.5 ns 至 50 ns |
| $t_{\text{FAW}}$ | Four Activate Window（四激活时间窗） | 同内存列滑动窗口内至多允许发四次 `ACT` 的宽度，限制浪涌电流防供电塌陷 | 约 16 ns 至 30 ns |

依据请求到达瞬间目标存储体的行缓冲状态，单笔读请求呈现出三级延迟阶梯，其同步状态机与时间线如下图所示。

![单存储体在预充电空闲态、行激活打开态与刷新态之间的同步命令状态转移，以及行命中、行关闭与行冲突三类场景的延迟阶梯时间线。](fig/cmd_timing_timeline.svg){width=92%}

第一类行命中（row hit）时，目标行已驻留行缓冲，直接拍发 `RD` 仅等 $t_{\text{CL}}$（约 14 ns）即输出数据。第二类行关闭（row closed）时，位线已预充就绪，依次拍发 `ACT` 与 `RD`，耗时 $t_{\text{RCD}} + t_{\text{CL}}$（约 28 ns）。第三类行冲突（row conflict）时，另一行正占据行缓冲，控制器须在旧行满足 $t_{\text{RAS}}$ 后依次发 `PRE`（等 $t_{\text{RP}}$）、`ACT`（等 $t_{\text{RCD}}$）与 `RD`（等 $t_{\text{CL}}$），延迟至少达 $t_{\text{RP}} + t_{\text{RCD}} + t_{\text{CL}}$（约 42 ns 以上）。下面的 `DramBank` 状态机以周期为单位精确核验了上述时序约束。

```python
class DramBank:
    """周期精确的单个 DRAM 存储体状态机，核验 tRCD、tCL、tRP、tRAS 与列突发约束。"""

    def __init__(self, t_rcd=14, t_cl=14, t_rp=14, t_ras=32, t_burst=4):
        self.t_rcd, self.t_cl, self.t_rp = t_rcd, t_cl, t_rp
        self.t_ras, self.t_burst = t_ras, t_burst
        self.open_row = None
        self.act_cycle = 0
        self.pre_done_cycle = 0
        self.col_free_cycle = 0

    def precharge(self, now):
        """若当前有激活行，满足 tRAS 与列突发完成后发出 PRE 关闭行缓冲。"""
        if self.open_row is not None:
            t_pre = max(now, self.act_cycle + self.t_ras, self.col_free_cycle)
            self.pre_done_cycle = t_pre + self.t_rp
            self.open_row = None
        return self.pre_done_cycle

    def access(self, arrival_cycle, target_row):
        """服务单笔读请求，返回 (状态分类, 首笔数据就绪周期)。"""
        if self.open_row == target_row:
            t_rd = max(arrival_cycle, self.act_cycle + self.t_rcd, self.col_free_cycle)
            self.col_free_cycle = t_rd + self.t_burst
            return "HIT", t_rd + self.t_cl
        if self.open_row is None:
            t_act = max(arrival_cycle, self.pre_done_cycle)
            outcome = "CLOSED"
        else:
            t_act = self.precharge(arrival_cycle)
            outcome = "CONFLICT"
        self.open_row, self.act_cycle = target_row, t_act
        t_rd = t_act + self.t_rcd
        self.col_free_cycle = t_rd + self.t_burst
        return outcome, t_rd + self.t_cl
```

推演一组定量账本：周期 0 请求空闲存储体第 5 行触发行关闭，第 28 周期返回数据；周期 20 复读第 5 行触发行命中，隔 14 周期便于第 34 周期返回；周期 25 改读第 8 行触发行冲突，因第 5 行距周期 0 激活尚不满 $t_{\text{RAS}} = 32$，`PRE` 被强制推迟至第 32 周期发出，经周期 46 激活、周期 60 列读，至第 74 周期才交付数据，单笔耗时达 49 周期。此外，即便不同存储体拥有各自独立的行缓冲，跨存储体连续拍发 `ACT` 仍受行到行激活间隔 $t_{\text{RRD}}$（约 4 ns 至 6 ns）与四激活时间窗 $t_{\text{FAW}}$ 双重节流，原因正是每一次行激活都瞬间唤醒上万个灵敏放大器并抽取高电压字线电荷泵 $V_{\text{PP}}$ 的电流，无节制并发激活会导致片内供电网络电压塌陷。在列操作一侧，列写突发落定后还须等待写恢复时间 $t_{\text{WR}}$（约 15 ns）让新电荷彻底充入电容方可发 `PRE`；连续列访问不同体组时仅需间隔 4 拍时钟的短距 $t_{\text{CCD\_S}}$ 以无缝填满数据总线，同体组内连续列访问则受局部全局总线复位限制须等 6 至 8 拍的 $t_{\text{CCD\_L}}$。围绕突发后是否保留打开行，强空间局部性负载适合维持字线导通的开放页策略（open-page），随机指针追踪负载则适合采用每次读写后自动预充电的关闭页策略（closed-page，如带自动关闭标志的 `RDA` 与 `WRA` 命令），提前把后续高概率异行冲突转化为耗时更短的行关闭；商用服务器控制器普遍为每个存储体维护动态命中率计数器与空闲超时计时器，依据近期局部性自适应调整打开行的保留时长。

## 内存控制器乱序调度与多核服务质量保障

片上内存控制器负责将多核乱序涌入的读写请求实时调度为合规且高效的底层命令序列，其分离队列流水线与重排效果如下图所示。

![片上内存控制器分离式读写队列、高低水位线写排空与 FR-FCFS 调度流水线，以及交替异行请求下队列重排消除预充电颠簸的周期对比。](fig/controller_frfcfs.svg){width=92%}

请求经地址译码后分流进入独立的读队列与写队列。读写分离有两项根源：一是读缺失直接占据处理器的缺失状态保持寄存器（miss status holding register，简称 MSHR）并阻塞重排序缓冲指令退休，处在执行关键路径上；而末级缓存脏行驱逐写回只需推入由按内容寻址存储器组织的写队列，即可在队列内部自动完成同地址重复写合并（write coalescing）与同名读请求旁路转发（新到达的读请求每次同步检索写队列，一旦命中尚未落盘的最新脏数据便直接转发返回处理器，既保障数据一致性又省去一次 DRAM 读取）。二是外部双向数据总线切换读写方向时，必须插入约 7.5 ns 至 12 ns 的防碰撞静默间隔（读转写 $t_{\text{RTW}}$ 与写转读 $t_{\text{WTR}}$）以防止两端驱动器短路直通。控制器因此采取高低水位线写排空（write drain）机制，常态下优先服务读队列，仅当写队列积压越过约 80% 高水位线或读空闲时，才翻转总线成批排空写请求直至低于约 30% 低水位线，将单次总线转向开销摊薄至数十笔连续写操作之上。

在队列内部，若按严格先来先服务（first-come first-served，简称 FCFS）顺序执行，6 笔交替访问第 0 行与第 7 行的请求将触发 5 次行冲突预充电颠簸，耗费 258 周期。Scott Rixner 等人提出的就绪优先先来先服务算法（first-ready first-come-first-served，简称 FR-FCFS）[^341-rixner-2000] 按三级准则乱序重排：第一优先提拔命中当前打开行缓冲的请求；无命中时第二优先挑选满足全部时序约束可立即发令的就绪请求；同级内第三优先服务最早到达请求。对同样 6 笔交替请求，FR-FCFS 先连续命中服务三笔第 0 行、再做一次切换服务三笔第 7 行，总耗时骤降至 82 周期。

[^341-rixner-2000]: 见 Scott Rixner、William J. Dally 等人于 2000 年在国际计算机体系结构研讨会（ISCA）发表的《Memory Access Scheduling》，确立了优先提拔行缓冲命中的 FR-FCFS 调度架构。

步入多核混部环境后，多核心共享存储体令 FR-FCFS 的行命中优先演变为严重的线程间内存干扰（inter-thread memory interference）[^341-mutlu-parbs]：高局部性流式核心甲率先打开第 0 行后源源不断注入同页请求持续插队，迫使随机访存敏感核心乙早已发出的单笔第 9 行请求无限期排队饥饿。下面的 `pick_next_request` 与 `simulate_scheduler` 函数对比了 FCFS、FR-FCFS 及限制连续插队上限的公平封顶策略 `"fair_cap"`。

[^341-mutlu-parbs]: 见 Onur Mutlu 与 Thomas Moscibroda 于 2008 年在 ISCA 发表的《Parallelism-Aware Batch Scheduling: Enhancing Both Performance and Fairness of Shared DRAM Systems》，揭示了多核下 FR-FCFS 引发的饥饿与存储体并行度受损问题。

```python
def pick_next_request(ready_q, open_row, hit_streak, policy="fr_fcfs", streak_cap=4):
    """在已到达就绪队列中按 FCFS、FR-FCFS 或带插队上限的公平策略选出下一笔请求下标。"""
    if policy == "fcfs" or open_row is None:
        return 0, 0
    if policy == "fair_cap" and hit_streak >= streak_cap and ready_q[0][2] != open_row:
        return 0, 0
    for idx, (_, _, req_row) in enumerate(ready_q):
        if req_row == open_row:
            new_streak = hit_streak + (1 if idx > 0 else 0)
            return idx, new_streak
    return 0, 0


def simulate_scheduler(requests, policy="fr_fcfs", streak_cap=4):
    """在共享存储体上模拟多线程请求调度，返回各线程平均访存延迟字典与总完成周期。"""
    pending = sorted(requests, key=lambda r: r[0])
    ready_q, bank, now, hit_streak = [], DramBank(), 0, 0
    latencies = {}
    while pending or ready_q:
        if not ready_q and pending and now < pending[0][0]:
            now = pending[0][0]
        while pending and pending[0][0] <= now:
            ready_q.append(pending.pop(0))
        idx, hit_streak = pick_next_request(ready_q, bank.open_row, hit_streak, policy, streak_cap)
        arr, tid, row = ready_q.pop(idx)
        _, done_cycle = bank.access(now, row)
        now = bank.col_free_cycle
        while pending and pending[0][0] <= now:
            ready_q.append(pending.pop(0))
        latencies.setdefault(tid, []).append(done_cycle - arr)
    avg_lat = {tid: round(sum(v) / len(v), 2) for tid, v in latencies.items()}
    return avg_lat, done_cycle
```

当流式线程 `"stream"` 打开第 0 行并连续注入 20 笔命中请求、敏感线程 `"latency"` 在周期 1 请求第 9 行时，纯 `"fr_fcfs"` 令 `"latency"` 苦等 139.0 周期；启用 `streak_cap=3` 的 `"fair_cap"` 后最多容许连续插队 3 次即强制让出存储体，将 `"latency"` 延迟压低至 73.0 周期。围绕多核服务质量（quality of service，简称 QoS，多任务共享资源时兑现可预期延迟上界与带宽配额的保障机制），现代系统建立了下图所示的三层治理架构。

![多核共享存储体时高局部性流持续行命中插队引发跨核饥饿的定量过程，以及批处理调度、线程分簇与硬件带宽分区三层服务质量治理架构。](fig/multicore_qos.svg){width=92%}

第一层是并行感知批调度（parallelism-aware batch scheduling，简称 PAR-BS），周期性将已到达请求划入封闭时间批次优先清空以根除饥饿，并在批次内按“单存储体最大积压请求数最少者优先”排定全局一致的线程名次：例如当某乱序核心同时在 4 个存储体上各有 1 笔并发缺失时，只有全部 4 笔数据返回后其指令窗口才能解除停顿，全局统一名次促使这 4 个存储体协同优先服务该轻量线程，完整保全了单线程的存储体级并行度。第二层是线程簇内存调度（thread cluster memory scheduling，简称 TCM）[^341-kim-tcm]，在线统计各核心每千条指令末级缓存缺失次数（misses per kilo-instruction，简称 MPKI），把低带宽线程划入始终最高优先级的“延迟敏感簇”，把高带宽线程划入周期性按干扰权重轮转洗牌优先级的“吞吐密集簇”，兼顾交互响应速度与总带宽利用率。第三层是商用服务器硬件带宽分区（如 Intel 内存带宽分配 MBA 与 ARM MPAM 扩展），按虚拟机或容器（第 4.1 节）在控制器入口实施硬件令牌桶限流，配合操作系统按存储体映射规律实施物理页着色隔离，从源头阻断跨租户行缓冲冲突。

[^341-kim-tcm]: 见 Yoongu Kim、Michael Papamichael、Onur Mutlu 与 Mor Harchol-Balter 于 2010 年在国际微体系结构研讨会（MICRO）发表的《Thread Cluster Memory Scheduling: Exploiting Differences in Memory Access Behavior》。

## 周期性漏电刷新、子阵列级并行与读干扰防护

随制造工艺推进至十余纳米节点且单芯容量迈向 32 Gb 至 64 Gb，DRAM 面临漏电刷新膨胀、阵列延迟停滞与邻行电磁读干扰三项物理挑战，其机理与改进架构如下图所示。

![大容量高温场景下的周期刷新开销与布隆过滤器分级保持刷新，以及解耦同存储体预充电激活的子阵列级并行微结构与高频激活邻行读干扰防护。](fig/refresh_salp_rowhammer.svg){width=92%}

第一项挑战是温度敏感的刷新损耗。关断态下访问晶体管的亚阈值与结漏电持续抽走 $C_s$ 电荷。常规结温（不超过 85 °C）下标准数据保持时间（retention time）为 64 ms（部分高密度颗粒为 32 ms）；因温度每升高约 10 °C 漏电流近似翻倍，跨入 85 °C 以上高温区后保持窗口减半，刷新频率必须翻倍。控制器采用分布式刷新，每隔平均刷新间隔 $t_{\text{REFI}}$（常温 $64\ \text{ms} / 8192 = 7.8\ \mu\text{s}$，超 85 °C 缩至 $3.9\ \mu\text{s}$）发一条 `REF` 命令，在刷新周期时间 $t_{\text{RFC}}$ 内暂停目标体正常读写。随单芯容量升至 16 Gb、32 Gb 与 64 Gb，单次刷新行数倍增令 $t_{\text{RFC}}$ 拉长至 295 ns、410 ns 乃至近 600 ns。

实测表明芯片内逾 99.9% 的强行在高温下仍能保持电荷超 256 ms，仅极少数弱行真需 64 ms 刷新。若在片上为 32 GiB 通道内的数百万个存储行逐一维护 2 比特保持时间分档表，表项本身便会吞噬逾兆字节的宝贵片上 SRAM。按需保持感知智能刷新（Retention-Aware Intelligent DRAM Refresh，简称 RAIDR）[^341-liu-raidr] 转而利用一块仅占约 1.25 KiB 至 2 KiB 片上 SRAM 的布隆过滤器（Bloom filter，用多组独立哈希函数将元素映射入位向量、保证零漏报且误报率极低的可控紧凑结构）压缩记录弱行集合：刷新计数器推进到任意行时先以多个哈希索引探查位向量，仅当对应比特全为 1（涵盖全部真实弱行及不足 1% 哈希碰撞误报强行）时才维持 64 ms 原频发出 `REF`，其余逾 99% 未命中强行直接跳过四分之三的刷新轮次，放宽 4 倍至 256 ms 周期刷新。下面的 `calc_refresh_overhead` 函数给出了定量核算。

[^341-liu-raidr]: 见 Jamie Liu、Ben Jaiyen、Richard Veras 与 Onur Mutlu 于 2012 年在 ISCA 发表的《RAIDR: Retention-Aware Intelligent DRAM Refresh》。

```python
def calc_refresh_overhead(trefi_ns, trfc_ns, weak_row_ratio=0.01, slow_mult=4):
    """核算全行统一刷新与基于布隆过滤器的分级保持刷新（RAIDR）吞吐率损耗及节降比例。"""
    if trefi_ns <= 0 or trfc_ns < 0 or slow_mult < 1:
        raise ValueError("invalid refresh timing parameters")
    uniform_loss = trfc_ns / trefi_ns
    freq_scale = weak_row_ratio + (1.0 - weak_row_ratio) / slow_mult
    tiered_loss = uniform_loss * freq_scale
    saved_ratio = 1.0 - freq_scale
    return round(uniform_loss, 4), round(tiered_loss, 4), round(saved_ratio, 4)
```

对 $t_{\text{RFC}} = 410\ \text{ns}$ 的 32 Gb 颗粒，常温统一刷新吞吐损耗为 5.26%，超 85 °C 翻倍至 10.51%；计入哈希误报按 1% 行保原频、99% 强行放宽 4 倍周期后，直接消除 74.25% 的刷新命令并将高温损耗压回 2.71%。针对极个别晶体管氧化层缺陷随机俘获电荷导致漏电速率偶发跳变的可变保持时间（variable retention time，简称 VRT）现象，工程上配合颗粒内置的片上纠错码兜底纠正单比特软错误；同时 DDR5、LPDDR5 与 HBM3 引入同编号存储体刷新（Same-Bank Refresh），每次仅锁定各体组内同一编号存储体做局部刷新，允许其余存储体照常并发响应读写以削平尾延迟毛刺。

第二项挑战是延迟缩放停滞。二十余年来单芯容量与带宽增长逾百倍，$t_{\text{RCD}}$ 与 $t_{\text{RC}}$ 却仅缩短不足三成，根源在于为摊薄大尺寸灵敏放大器面积，单根局部位线始终维持挂接 512 至 1024 行单元的高电容比例。子阵列级并行（subarray-level parallelism，简称 SALP）[^341-kim-salp] 指出，单个存储体内部本就物理划分为数十个拥有独立局部灵敏放大器排的子阵列，传统设计仅仅因为让所有子阵列共用同一根全局预充电线与单一全局行地址锁存器，才迫使异子阵列访问退化为串行行冲突。SALP 以不足 0.2% 的裸片面积开销分三阶逐步释放并发：基础形态 SALP-1 仅独立各子阵列的预充电复位线，允许子阵列甲执行 `PRE` 均衡位线期间并行向子阵列乙拍发 `ACT` 开启新行；进阶形态 SALP-2 进一步在子阵列侧增设伪双锁存器，使子阵列甲即便尚在等待漫长的 $t_{\text{RAS}}$ 或写恢复期 $t_{\text{WR}}$ 尚未发 `PRE`，子阵列乙也能先行激活读出；完备形态多子阵列激活（MASA）则为每个子阵列增配独立的全局位线选通晶体管与一比特局部激活锁存器，让同一存储体内的多个子阵列同时各自驻留打开的局部行缓冲、按列命令分时接入存储体全局数据总线，不仅大幅隐藏了同体冲突停顿，也直接启发了第 3.4.3 节依托同一子阵列多行电荷共享的存内批量按位计算。第三项挑战是纳米级紧邻字线的高频电磁耦合读干扰：短时对同一攻击行反复 `ACT` 数万至数十万次会经寄生耦合撬动相邻受害行晶体管势垒、加速电荷流失并诱发跨页比特翻转（即 RowHammer 漏洞），现代控制器与颗粒内置高频激活行计数采样与定向邻行刷新加以拦截，其完整攻防体系将在第 9.1.7 节专节展开。

[^341-kim-salp]: 见 Yoongu Kim、Vivek Seshadri、Donghyuk Lee、Jamie Liu 与 Onur Mutlu 于 2012 年在 ISCA 发表的《A Case for Exploiting Subarray-Level Parallelism (SALP) in DRAM》。

## 代际接口演进谱系与主存多级控能

尽管核心阵列周期 $t_{\text{RC}}$ 长期停留在近 50 ns，依托单次从行缓冲并行切出 $8n$ 或 $16n$ 位宽数据的内部预取架构与时钟上升下降双边沿采样的双倍数据速率（double data rate，简称 DDR）接口，现代 DRAM 分化出面向服务器大容量、移动端低功耗与人工智能超高带宽的三大标准家族，关键指标对照如下表所示。

| 代表标准规格 | 通道拓扑与单封装总位宽 | 默认突发长度与预取深度 | 核心供电与纠错体系 | 单模块或单堆栈峰值带宽 | 典型部署场景 |
|---|---|---|---|---|---|
| DDR4-3200 | 单 64 位通道（服务器 72 位） | BL8（$8n$ 预取，传 64 B） | 1.2 V，可选通道级侧带纠错 | 约 25.6 GB/s（单条 DIMM） | 存量通用主机与常规服务器 |
| DDR5-6400 | 双 32 位独立子通道（服务器双 40 位） | BL16（$16n$ 预取，每子通道传 64 B） | 1.1 V，强制片上纠错加可选侧带纠错 | 约 51.2 GB/s（单条 DIMM） | 多核数据中心服务器与工作站 |
| LPDDR5X-8533 | 多路 16 位板载窄通道（常见 64 位封装） | BL16 或 BL32（$16n$ 预取） | 核心约 1.05 V、低摆幅接口加链路纠错 | 约 68.3 GB/s（64 位封装） | 移动终端、轻薄主机与高能效异构板 |
| HBM3-6400 | 单堆栈 16 个 64 位通道（总宽 1024 位） | BL8（双 32 位伪通道模式） | 核心约 1.1 V、硅中介层微凸点加双重纠错 | 约 819.2 GB/s（多栈逾 5 TB/s） | 大模型训练推理 GPU 与专用加速器 |

三大标准谱系的封装与通路取舍，连同主存空闲期的多级低功耗状态转换共同展示于下图中。

![DDR5、LPDDR5X 与三维堆叠 HBM3 在通道拓扑、位宽与比特能耗上的三维取舍，以及主存活跃态、掉电态与自刷新态的多级控能切换。](fig/ddr_lpddr_hbm_spectrum.svg){width=92%}

通用可插拔模块由 DDR4 单通道 64 位配突发长度 BL8（以 3200 MT/s 计，单通道峰值带宽为 $3200 \times 10^6 \times 8\ \text{B} = 25.6\ \text{GB/s}$），演进为 DDR5 将单条 DIMM 拆成两个独立 32 位子通道配突发长度 BL16：每个子通道单次突发传输 $4\ \text{B} \times 16 = 64\ \text{B}$ 仍精准对齐一条高速缓存行，在 6400 MT/s 下双子通道合计兑现 $51.2\ \text{GB/s}$ 带宽，同时令模块独立并发事务数翻倍、供电降至 1.1 V，并在每颗裸片内部强制集成每 128 位配 8 位汉明校验的片上纠错码以掩蔽微缩制造单比特缺陷；由于片上纠错码在数据离开裸片前已完成解码，无法保护外部印刷电路板走线信号翻转或整颗芯片损毁，数据中心服务器仍需叠加每子通道额外 8 位侧带校验颗粒构成双层容错体系。移动低功耗标准 LPDDR5X 改用紧贴主控芯片的板载短走线焊接、约 0.5 V 极低接口信号摆幅、随路数据时钟与深度睡眠门控，在 64 位封装下兼顾 68.3 GB/s 带宽与毫瓦级待机。面向人工智能算力芯片（第 7.1 节）的三维堆叠高带宽内存（high bandwidth memory，简称 HBM3 与 HBM3E）则为规避超高频串行引脚的功耗陡升，采用硅穿孔（through-silicon via，简称 TSV，穿透减薄硅晶圆实现多层裸片垂直微米级导电互连的金属通孔）叠封 8 至 12 层裸片，经高密度硅中介层紧贴图形处理器（graphics processing unit，简称 GPU）核心封装，单堆栈引出 16 个 64 位通道共 1024 位（128 B）超宽接口，仅在 6400 MT/s 温和速率下即可输出 $6400 \times 10^6 \times 128\ \text{B} = 819.2\ \text{GB/s}$ 乃至逾 1.2 TB/s 带宽，并将每比特传输能耗压至板载显存的三分之一，代价则是先进封装成本与受中介层周长限制的单卡容量。

在配置数百吉字节内存的服务器中，主存功耗常占整机 25% 至 40%，由激活预充电位线翻转、总线突发传输、行缓冲打开期背景漏电与周期刷新四部分构成。控制器利用多级低功耗状态机配合内存动态调压调频（memory dynamic voltage and frequency scaling，简称内存 DVFS）实施按需成比例节能[^341-david-memdvfs]：活跃态（Active）保持锁相环与输入缓冲全开以维持零唤醒延迟；检测到百纳秒级空闲即拉低时钟使能切入掉电态（Power-Down），门控关断外部输入缓冲削减近半背景功耗，唤醒仅需数纳秒，若进入掉电前已将空闲打开行提前预充电关闭，还可进一步关断字线驱动泵浦电流；空闲达微秒至毫秒级则切入自刷新态（Self-Refresh），彻底关断外部时钟与延迟锁相环，交由片内低功耗振荡器结合温度传感器自动按真实结温调节刷新节拍保活数据，使背景功耗骤降逾一个数量级（唤醒重锁外部时钟相位需数百纳秒）。与此同时，当硬件监测到当前工作负载处于计算受限或低带宽区间时，内存 DVFS 主动调降外部输入输出总线频率与接口供电电压（核心阵列保持电容电荷并不受接口降频影响），在不明显拉长应用端到端耗时的前提下显著压降高频总线与端接网络耗能。

[^341-david-memdvfs]: 见 Howard David、Chris Fallin、Eugene Gorbatov、Ulf R. Hanebutte 与 Onur Mutlu 于 2011 年在国际自动计算会议（ICAC）发表的《Memory Power Management via Dynamic Voltage/Frequency Scaling》。

从 25 fF 电容的电荷共享再生到多体交错散列、从多核 QoS 乱序调度到三维硅穿孔超宽堆叠，DRAM 与片上内存控制器在易失性硅介质上构筑了兼顾高吞吐与几十纳秒延迟的主存中枢。然而电容断电即失的物理本质与单机百吉字节至太字节的封装边界，决定了存储层次必须在主存之下衔接断电非易失的大容量持久化介质。下一小节将进入基于三维闪存阵列的固态硬盘架构，探究浮栅电荷俘获物理、异地写入闪存转换层与高并发非易失存储协议如何承接主存之下的海量持久数据。

## 参考来源

| 来源类型 | 文献、课程或标准名称 | 核心对应内容 |
|---|---|---|
| 经典专著 | Bruce Jacob, Spencer Ng, David Wang, *Memory Systems: Cache, DRAM, Disk*, Morgan Kaufmann, 2007 | 1T1C 电荷共享物理、折叠位线、JEDEC 时序状态机、地址映射与内存控制器架构 |
| 教材章节 | John L. Hennessy, David A. Patterson, *Computer Architecture: A Quantitative Approach* (6th ed.), Morgan Kaufmann, 2017, Chapter 2 | SRAM 与 DRAM 层次权衡、时序核算、DDR4/DDR5 与三维堆叠 HBM 带宽能效量化分析 |
| 公开课程 | Onur Mutlu, *ETH Zürich Computer Architecture*（苏黎世联邦理工学院计算机体系结构主存系列讲次） | 多核内存干扰与 QoS 调度、RAIDR 分级保持刷新、SALP 子阵列级并行与 RowHammer 机理 |
| 奠基专利 | Robert H. Dennard, *Field-Effect Transistor Memory*, US Patent 3,387,286, 1968 | 单晶体管单电容（1T1C）动态随机存取存储单元发明原型 |
| 学术论文 | Scott Rixner et al., *Memory Access Scheduling*, ISCA 2000 | 分离队列与优先提拔行缓冲命中及就绪命令的 FR-FCFS 乱序内存调度器 |
| 学术论文 | Onur Mutlu, Thomas Moscibroda, *Parallelism-Aware Batch Scheduling: Enhancing Both Performance and Fairness of Shared DRAM Systems*, ISCA 2008 | 多核共享存储体跨线程饥饿分析与保全存储体级并行度的批处理公平调度 PAR-BS |
| 学术论文 | Yoongu Kim et al., *Thread Cluster Memory Scheduling: Exploiting Differences in Memory Access Behavior*, MICRO 2010 | 基于 MPKI 与行缓冲局部性的延迟敏感簇与吞吐密集簇动态洗牌调度 TCM |
| 学术论文 | Jamie Liu et al., *RAIDR: Retention-Aware Intelligent DRAM Refresh*, ISCA 2012 | 温度依赖漏电特性与利用紧凑布隆过滤器标记弱行的按需分级保持刷新架构 |
| 学术论文 | Yoongu Kim et al., *A Case for Exploiting Subarray-Level Parallelism (SALP) in DRAM*, ISCA 2012 | 核心阵列延迟缩放瓶颈分析与解耦同存储体多子阵列预充电及激活控制的 SALP 结构 |
| 学术论文 | Howard David et al., *Memory Power Management via Dynamic Voltage/Frequency Scaling*, ICAC 2011 | 服务器主存功耗构成建模、多级掉电自刷新状态转换与内存动态调压调频策略 |
| 工业标准 | JEDEC JESD79-5 (DDR5 SDRAM), JESD209-5B (LPDDR5/5X), JESD238 (HBM3) | 双 32 位子通道、片上纠错码、同编号存储体刷新与 1024 位三维堆叠接口规范 |
