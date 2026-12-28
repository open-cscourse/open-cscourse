# DRAM 与内存控制器

在第 3.3 节介绍的存储层次中，处理器依靠片上多级静态随机存取存储器（static random-access memory，简称 SRAM）高速缓存与地址转换快表（translation lookaside buffer，简称 TLB），将大多数访存拦截在数纳秒内。由于标准 SRAM 每比特需六个晶体管组成双稳态锁存器，面积与漏电较大，单芯片缓存容量通常止步于数十至数百兆字节（$\text{MiB}$）。一旦工作集超出末级缓存或页表遍历未命中，硬件就必须访问容量达数十吉字节（$\text{GiB}$）至数太字节（$\text{TiB}$）的主存（main memory），取回 `64` 字节的高速缓存行。五十余年来，主存的核心介质始终是动态随机存取存储器（dynamic random-access memory，简称 DRAM）[^dennard-1968]。DRAM 凭“单晶体管加单电容”的极简单元换取了超高存储密度，同时也引入了破坏性读出、数十纳秒长位线延迟与周期性漏电刷新三大物理约束。如何依托多级并行微结构与片上内存控制器（memory controller），在成百上千亿个脆弱电容上兑现高带宽、低延迟与多核公平服务，正是本小节探讨的核心问题。

[^dennard-1968]: 单晶体管单电容 DRAM 单元由 Robert H. Dennard 于 1967 年发明并于 1968 年获批美国专利 US3387286《Field-Effect Transistor Memory》，奠定了现代高密度主存的工业基础。

为避免概念混淆，本小节预先明确三点表述约定。第一，“内存列”（rank）特指同一通道上共享命令地址总线、锁步拼出 `64` 位数据宽度的 DRAM 芯片组，有别于二维存储矩阵内的“列地址”（column）；第二，“内存控制器”特指集成在中央处理器（central processing unit，简称 CPU）主机或图形处理器（graphics processing unit，简称 GPU）等加速器系统级芯片（system on chip，简称 SoC）内的硬件调度单元，存储颗粒侧则称“DRAM 阵列与外围接口”；第三，配套仓库 `code/dram_controller.py` 中的 Python 代码为剥离模拟电气细节、精确刻画时序约束与队列调度的教学示意模型。全节按四步脉络递进展开，整体逻辑结构如下图所示。

![本小节的逻辑结构导图。围绕极简漏电单电容阵列如何依托多级并行微结构与智能内存控制器兑现大容量、高带宽、低延迟与服务质量这一核心问题，依次剖析 1T1C 单元与分层阵列、命令时序状态机与代际标准、乱序调度与多核干扰治理，以及分级刷新、子阵列并行与低功耗控能机制。](fig/roadmap.svg){width=94%}

第一部分将深入硅片底层，剖析单晶体管单电容单元经位线电荷共享完成破坏性读出、再由差分灵敏放大器放大并写回恢复的闭环，说明灵敏放大器阵列如何兼作“行缓冲”（row buffer），随后自顶向下拆解通道至子阵列的六级并行结构，并结合代码对比地址映射策略对局部性与并行度的权衡。

第二部分将建立存储体的核心命令状态机与时序约束模型，定量核算行命中、行关闭与行冲突三类延迟，并横向对比通用模块 DDR4 与 DDR5、移动低功耗 LPDDR5X 以及三维堆叠高带宽内存 HBM3 在通道拓扑、突发长度、片上纠错与接口位宽上的取舍。

第三部分将聚焦片上内存控制器，拆解分离式读写队列、高低水位线写排空与“行命中优先、就绪优先、先来先服务”（first-ready first-come-first-served，简称 FR-FCFS）乱序调度机制，揭示多核下高命中流饿死随机访存敏感核的线程间干扰根源，并介绍批处理调度、线程簇内存调度与硬件带宽分区等服务质量（quality of service，简称 QoS）技术。

第四部分将分析电容漏电的温度相关性与大容量颗粒的刷新损耗，阐述依托保持时间非均匀分布的布隆过滤器分级刷新机理，剖析 DRAM 延迟缩放停滞的电路根源及子阵列级并行（subarray-level parallelism，简称 SALP）微结构，最后讨论内存能耗构成与多级掉电自刷新控能策略。

读完本小节，读者应当能够阐述 1T1C 破坏性读出与行缓冲恢复过程，说明多级阵列与缓存行交错映射如何释放并行吞吐；能够依据 `tRCD`、`tCL`、`tRP` 与 `tRAS` 核算三类访存延迟，比较 DDR5、LPDDR5X 与 HBM3 的架构特征；能够解释 FR-FCFS 的吞吐收益与多核饥饿现象，说明公平调度的改进思路；能够计算高低温刷新开销与分级刷新收益，并阐明子阵列级并行与低功耗状态如何缓解延迟与能耗瓶颈（正文末尾附有简明参考解答，供学完对照自检）。

## 存储单元物理机理与多级分层阵列结构

单颗指甲盖大小的现代 DRAM 裸片能够容纳 `16 Gb` 至 `32 Gb` 二进制位，根源在于极简的单晶体管单电容（one-transistor one-capacitor，简称 1T1C）存储单元。每个单元仅含一只访问晶体管（access transistor）和一只电容值约 `20` 至 `30` 飞法（$\text{fF}$，$10^{-15}\ \text{F}$）的微型存储电容 $C_s$。电容一极接固定参考电位，另一极经访问晶体管连往纵向金属位线（bitline，简称 `BL`），晶体管栅极连往横向字线（wordline，简称 `WL`）。电容充至阵列电压 $V_{\text{DD}}$ 代表逻辑 `1`，放空至 `0 V` 代表逻辑 `0`。由于单根纵向位线挂接了数百个单元的结电容与走线寄生电容，位线总电容 $C_{\text{BL}}$ 通常达 $C_s$ 的 `5` 至 `10` 倍，每一次读取都必须经历“预充电、电荷共享、感测放大与回写恢复”三步物理闭环，如下图所示。

![1T1C 存储单元电荷共享恢复闭环与多级分层阵列结构及地址映射对比图。左栏展示字线开启后存储电容与高寄生电容位线之间的破坏性电荷共享，以及差分灵敏放大器兼作行缓冲实施感测放大与满幅回写的三步过程；右栏展示从通道、内存列、体组与存储体直至子阵列的多级并行结构，以及行连续映射与缓存行交错映射的位域布局。](fig/cell_hierarchy.svg){width=94%}

第一步预充电态中，所有字线关闭，均衡电路预先将位线 `BL` 与互补参考位线 $\overline{\text{BL}}$ 充至中间电位 $V_{\text{DD}} / 2$。第二步行激活与电荷共享中，行译码器抬高目标字线 `WL`，整行上万只访问晶体管同步导通，各单元电容 $C_s$ 与对应位线 $C_{\text{BL}}$ 连通并重分配电荷，位线相对 $V_{\text{DD}} / 2$ 产生的电压偏移 $\Delta V$ 为

$$
\Delta V = \pm \frac{C_s}{C_s + C_{\text{BL}}} \cdot \frac{V_{\text{DD}}}{2}
$$

因 $C_{\text{BL}} \gg C_s$ 且现代阵列电压仅约 `1.1` 至 `1.2 V`，压差 $\Delta V$ 仅有数十毫伏，同时原电容电压被摊平，原始满幅状态在读出瞬间即遭破坏，称为破坏性读出（destructive read）。第三步感测放大与恢复中，位线末端的交叉耦合差分灵敏放大器（sense amplifier）启动正反馈再生放大，将 `BL` 与 $\overline{\text{BL}}$ 之间的微小压差拉至全摆幅 $V_{\text{DD}}$ 或 `0 V`；因字线仍保持导通，全摆幅电压顺着位线反向给 $C_s$ 充放电直至恢复原有电荷。在实际版图设计中，现代高密度芯片普遍采用折叠位线（folded-bitline）架构，将互补位线 `BL` 与 $\overline{\text{BL}}$ 紧挨着平行布线并周期性交叉扭转，使字线跳变耦合过来的电磁毛刺在两条互补位线上呈现为幅值相等的共模噪声，恰被差分灵敏放大器相减抵消，大幅提升了数十毫伏微弱信号的抗干扰鲁棒性。整排锁存了全摆幅电位的灵敏放大器兼任容量为 `2 KiB` 至 `8 KiB` 的高速静态锁存区，即行缓冲（row buffer）。

为缩短单根字线与位线的电阻电容（RC）延迟并提供高并发度，DRAM 按上图右栏所示的六级层次嵌套组织。顶层是拥有独立命令、地址与数据总线及独立控制器的内存通道（channel）；第二层是插槽上的双列直插内存模块（dual in-line memory module，简称 DIMM）；第三层是内存列（rank），将同一通道内例如 `8` 颗 `x8` 位宽颗粒并联接收同一命令地址，锁步拼出 `64` 位总线宽度，同通道多个内存列分时复用外部数据线。第四与第五层是颗粒内部的体组（bank group）与存储体（bank），如 DDR4 含 `4` 体组共 `16` 个存储体，DDR5 扩展至 `8` 体组共 `32` 个存储体；每个存储体拥有独立的行译码器与行缓冲，控制器可向不同存储体交错拍发命令，利用存储体级并行（bank-level parallelism，简称 BLP）隐藏阵列延迟，而跨体组连续列访问间隔（`tCCD_S`）又比同体组内（`tCCD_L`）更紧凑。第六层则是存储体内的数十个子阵列（subarray）与矩阵块（mat），将局部位线长度限制在 `512` 至 `1024` 行以内以保障感测信噪比。

控制器如何把字节物理地址切分为各级索引，直接决定了空间局部性与多体并行度的折中。除最低 `6` 位对应 `64 B` 缓存行内偏移外，配套代码 `code/dram_controller.py` 中的 `map_dram_address` 对比了两种典型位域映射策略。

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

如 `code/test.py` 验证所示，`"row_locality"`（自高向低为行、体、列、偏移）让连续 `16` 个 `64 B` 缓存行全部落在 `Bank 0` 同一行内，单流行命中率虽高，其余 `15` 个存储体却在 `8 KiB` 跨度内闲置；相比之下，现代控制器普遍采用 `"cacheline_interleave"`（将存储体号置于紧邻 `64 B` 块偏移之上），使前 `16` 个相邻缓存行均匀散列激活全部 `16` 个存储体并行流水，而第 `17` 个缓存行（`+1024 B`）回绕至 `Bank 0` 的 `(Row 0, Col 1)` 时照样命中已打开的行缓冲，兼收并行吞吐与行命中之利。更进一步，倘若应用程序按 $2$ 的整数次幂步长（例如按列遍历宽为 `4096 B` 或 `65536 B` 的二维矩阵）跳跃访存，单纯截取固定低位作为体号仍会导致每一步都撞进同一个存储体的不同行，触发灾难性的行冲突退化；因此商用处理器控制器普遍叠加“异或存储体散列”（XOR bank hashing），将低位体索引与若干高位行地址比特做按位异或运算生成最终物理体号，无需额外存储开销即可把固定二次幂步长打散到全部存储体上。

## DRAM 命令状态机、关键时序参数与代际标准

DRAM 颗粒本身属于被动同步状态机，内存控制器必须遵照电子器件工程联合委员会（Joint Electron Device Engineering Council，简称 JEDEC）规范，把读写请求转译为满足最小物理时间间隔的五类核心底层命令。行激活命令 `ACT` 开启指定存储体的目标字线，把整行数据载入行缓冲；列读取命令 `RD` 与列写入命令 `WR` 在行已打开的前提下从行缓冲突发读写一个缓存行（写入时同步回充对应电容）；预充电命令 `PRE` 关闭当前字线并将位线重新均衡至 $V_{\text{DD}} / 2$；刷新命令 `REF` 则在预充电态下按内部行计数依次激活重写电荷。受模拟充放电 RC 常数制约，相邻命令须严守下表列出的六项基础时序参数。

| 时序符号 | 英文全称与中文含义 | 物理约束根源 | DDR4-3200 / DDR5-4800 典型值 |
|---|---|---|---|
| `tRCD` | Row-to-Column Delay（行至列延迟） | 从发 `ACT` 开启字线到行缓冲建立稳定数字电平、可发 `RD` 或 `WR` 的最短时间 | 约 `13.5` 至 `16 ns` |
| `tCL`（`CL`） | CAS Latency（列地址选通延迟） | 从发 `RD` 选通列多路器到首笔数据抵达颗粒外部数据引脚的时间 | 约 `13.5` 至 `16 ns` |
| `tRAS` | Row Active Time（行最小激活时间） | 从发 `ACT` 到允许发 `PRE` 关断字线的下限，确保被破坏电容完成满幅电荷回充 | 约 `32` 至 `35 ns` |
| `tRP` | Row Precharge Time（行预充电时间） | 从发 `PRE` 到位线重新稳定在 $V_{\text{DD}} / 2$、允许发下次 `ACT` 的最短时间 | 约 `13.5` 至 `16 ns` |
| `tRC` | Row Cycle Time（行周期时间） | 同存储体连续两次激活不同行的最短周期下界，满足 $\text{tRC} = \text{tRAS} + \text{tRP}$ | 约 `45.5` 至 `50 ns` |
| `tFAW` | Four Activate Window（四激活时间窗） | 同内存列内至多允许发四次 `ACT` 的滑动窗口，限制瞬时峰值电流防供电塌陷 | 约 `16` 至 `30 ns` |

依目标存储体行缓冲当前状态，单笔访存呈现出下图上半部所示的三类延迟阶梯。第一类为“行命中”（row hit），目标行已在行缓冲中，直接发 `RD`，仅需 `tCL`（约 `14 ns`）即输出首笔数据；第二类为“行关闭”（row closed），位线已预充就绪，依次发 `ACT` 与 `RD`，耗时 $\text{tRCD} + \text{tCL}$（约 `28 ns`）；第三类为“行冲突”（row conflict），另一行正占用行缓冲，须在满 `tRAS` 后依次发 `PRE`（等 `tRP`）、`ACT`（等 `tRCD`）与 `RD`（等 `tCL`），基础延迟即达 $\text{tRP} + \text{tRCD} + \text{tCL}$（约 `42` 至 `48 ns`）。

![存储体三类访存状态的命令序列与关键时序约束及主流 DRAM 代际标准取舍图。上半部直观对比行命中、行关闭与行冲突三种状态下的命令流与延迟跨度；下半部横向展示通用模块 DDR5、移动低功耗 LPDDR5X 与三维堆叠高带宽 HBM3 的架构形态差异。](fig/cmd_timing_standards.svg){width=94%}

配套代码 `code/dram_controller.py` 中的 `DramBank` 类以周期为单位精确执行了上述状态转移与 `tRAS` 保护逻辑。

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

在 `code/test.py` 中，周期 `0` 读第 `5` 行触发行关闭，第 `28` 周期就绪；周期 `20` 复读第 `5` 行触发行命中，隔 `14` 周期即返回；周期 `25` 改读第 `8` 行触发行冲突，因距周期 `0` 激活尚不满 `tRAS = 32`，`PRE` 被推迟至第 `32` 周期发出，经 `46` 周期激活、`60` 周期列读，至第 `74` 周期才返回数据。真实硬件在此之外还受两类细粒度时序制约，一类是列写入完成后必须额外等待写恢复时间 `tWR`（约 `15 ns`）让新电荷彻底充入电容，方可拍发 `PRE` 关断字线；另一类是列到列连续突发间隔 `tCCD`，访问不同体组时仅需较短的 `tCCD_S`（`4` 拍时钟，可无缝填满外部数据总线），连续访问同一体组内部则需等待较长的 `tCCD_L`（`6` 至 `8` 拍时钟），凸显出地址映射跨体组交错的必要性。由此也派生出两类页管理策略，高空间局部性负载适合读后保持行打开的开放页策略（open-page），强随机指针追踪负载则适合每次突发后自动预充电的关闭页策略（closed-page，如发出带自动关闭标志的 `RDA` 或 `WRA` 命令），以便把后续大概率发生的异行冲突提前降级为延迟更短的行关闭。

尽管核心阵列周期 `tRC` 长期停留在近 `50 ns`，依托内部宽位预取与时钟双边沿传输的双倍数据速率（double data rate，简称 DDR）接口，现代 DRAM 分化出如前图下半部所示的三大标准家族。第一类是通用可插拔模块 DDR4 与 DDR5。DDR4 单条提供 `64` 位单通道、突发长度 `BL8`（恰传 `64 B`）；DDR5（`4800` 至 `8800 MT/s`）则将单条 DIMM 拆为两个独立的 `32` 位子通道并将突发翻倍至 `BL16`（仍对齐 `64 B`），并发度翻倍且供电降至 `1.1 V`，同时在颗粒内部强制集成每 `128` 位配 `8` 位校验的片上纠错码（On-Die ECC）以掩蔽高密度微缩工艺的单比特缺陷（服务器级高可靠容错仍需额外附加每子通道 `8` 位侧带总线纠错码）。第二类是移动低功耗标准 LPDDR5X，采用板载短走线焊接、极低信号摆幅、随路时钟与深度睡眠门控，兼顾高引脚速率与毫瓦级待机。第三类是面向人工智能加速器（第 7.1 节）的三维堆叠高带宽内存（high bandwidth memory，简称 HBM3 与 HBM3E）。为规避超高频串行总线的功耗爆炸，HBM 利用硅穿孔（through-silicon via，简称 TSV）垂直叠封 `8` 至 `12` 层裸片，经硅中介层（silicon interposer）紧贴计算核心，单堆栈提供 `16` 个 `64` 位通道共 `1024` 位超宽接口，以温和时钟频率实现单堆栈逾 `819 GB/s` 至 `1.2 TB/s` 带宽，并将每比特传输能耗降至传统板级显存的三分之一左右，代价则是先进封装成本与受中介层面积限制的单卡容量。四大代表性代际规格的关键架构指标对照如下表所示。

| 标准规格代表 | 通道拓扑与单封装总位宽 | 默认突发长度与预取深度 | 核心电压与纠错机制 | 单模块或单堆栈峰值带宽量级 | 典型部署场景 |
|---|---|---|---|---|---|
| `DDR4-3200` | 单 `64` 位通道（服务器 `72` 位） | `BL8`（`8n` 预取，传 `64 B`） | `1.2 V`，可选通道级侧带 ECC | 约 `25.6 GB/s`（单条 DIMM） | 存量通用台式机与常规服务器 |
| `DDR5-6400` | 双 `32` 位独立子通道（服务器双 `40` 位） | `BL16`（`16n` 预取，每子通道传 `64 B`） | `1.1 V`，强制片上 ECC 加可选侧带 ECC | 约 `51.2 GB/s`（单条 DIMM） | 多核数据中心服务器与高端主机 |
| `LPDDR5X-8533` | 多路 `16` 位板载窄通道（常见 `64` 位封装） | `BL16` 或 `BL32`（`16n` 预取） | 核心约 `1.05 V`、低摆幅 I/O，链路 ECC | 约 `68.3 GB/s`（`64` 位封装） | 移动终端、轻薄主机与高能效异构板卡 |
| `HBM3-6400` | 单堆栈 `16` 个 `64` 位独立通道（共 `1024` 位） | `BL8`（双 `32` 位伪通道模式） | 核心约 `1.1 V`、硅中介层微凸点，片上加通道 ECC | 约 `819.2 GB/s`（`6` 至 `8` 栈可达 `5` 至 `6.5 TB/s`） | 大模型训练推理 GPU 与专用 AI 加速器 |

## 内存控制器架构、多线程干扰与服务质量保障

将多核乱序涌来的物理地址请求实时转译为合法、高效且公平的底层命令序列，由集成在处理器裸片内的内存控制器全权负责，其内部流水架构如下图所示。

![现代片上内存控制器内部架构、FR-FCFS 乱序调度与多核干扰服务质量管控机制图。上半部展示地址映射译码、分离式读写请求队列、高低水位线写排空、FR-FCFS 调度器以及时序状态跟踪流水线；下半部揭示流式高局部性线程持续行命中插队饿死随机访存敏感核的机理，以及批处理、线程分簇与硬件带宽配额三类防饥饿方案。](fig/controller_qos.svg){width=94%}

请求经物理地址映射器译码后，分流进入“读请求队列”与“写请求队列”。读写分离基于两项物理与微结构原因，一是读缺失直接阻塞处理器指令退休或挂起线程束，处在关键路径上，而末级缓存脏行驱逐产生的写回只需推入控制器写队列即可后台异步落盘；二是外部数据引脚为双向分时总线，读写方向切换须插入约 `7.5` 至 `12 ns` 的防碰撞静默间隔（`tRTW` 与 `tWTR`）。控制器因此采取高低水位线写排空（write drain）策略，常态下完全优先服务读请求（新读请求同时在写队列内检索同名最新脏数据做旁路转发），仅当写队列积压突破高水位线（如 `80%`）或读空闲时，才翻转总线一口气排空写请求直至回落到低水位线（如 `30%`）以下，将总线转向损耗压至最低。

在队列内部，若机械采取先来先服务（FCFS），交错到达的异行请求会引发频繁预充电颠簸。Scott Rixner 等人于 2000 年提出的“就绪优先、先来先服务”算法（FR-FCFS）[^rixner-2000] 确立了现代控制器的三级调度准则，第一优先提拔目标行恰好命中当前打开行缓冲的请求；无命中时第二优先挑选已满足 `tRP`、`tRCD`、`tFAW` 等全部时序约束、可立即拍发底层命令的就绪请求；同级内第三优先服务最早到达的最老请求。

[^rixner-2000]: 见 Scott Rixner、William J. Dally 等人于 2000 年在国际计算机体系结构研讨会（ISCA）发表的《Memory Access Scheduling》，确立了最大化行缓冲命中率的 FR-FCFS 调度架构。

进入多核与多租户混部时代后，多核心共享存储体使 FR-FCFS 的“行命中无条件优先”演变为严重的线程间内存干扰（inter-thread memory interference）[^mutlu-parbs]。如前图下半部所示，当流式核心甲连续扫描大数组率先打开 `Row 0` 后，其源源不断到来的后续 `Row 0` 请求持续触发行命中插队，迫使随机指针访问核心乙早已发出的单笔 `Row 9` 请求排在数十笔后到请求身后苦等，尾延迟恶化数倍。配套代码 `code/dram_controller.py` 中的 `pick_next_request` 与 `simulate_scheduler` 对比了 FCFS、FR-FCFS 以及限制连续插队次数的公平封顶策略。

[^mutlu-parbs]: 见 Onur Mutlu 与 Thomas Moscibroda 于 2008 年在 ISCA 发表的《Parallelism-Aware Batch Scheduling, Enhancing Both Performance and Fairness of Shared DRAM Systems》，揭示了多核下 FR-FCFS 引发的饥饿与存储体并行度受损问题。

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

据 `code/test.py` 实测，对 `6` 笔交替访问 `Row 0` 与 `Row 7` 的请求，`"fcfs"` 因每拍切换均行冲突耗时 `258` 周期，`"fr_fcfs"` 聚拢同页请求后仅需 `82` 周期；而在流式线程 `"stream"` 打开 `Row 0` 后连续注入 `20` 笔命中请求、延迟敏感线程 `"latency"` 于周期 `1` 请求 `Row 9` 的干扰场景下，纯 `"fr_fcfs"` 令 `"latency"` 苦等 `139.0` 周期，启用 `streak_cap=3` 的 `"fair_cap"` 后最多容许 `3` 次插队即让出存储体，把 `"latency"` 延迟压低至 `73.0` 周期。学术界与工业界在此基础上发展出三层服务质量治理机制。第一层是并行感知批调度（PAR-BS），周期性把已就绪请求划为一个优先批次以杜绝无限饥饿，并在同一批次内按“单存储体最大请求数最少者优先”（近似最短作业优先）为各线程排定全局一致的服务次序；这样一来，若某线程同时在 `4` 个存储体上各有 `1` 笔缺失请求，这 `4` 个存储体便会协同优先服务该线程，使其乱序执行窗口一次全部解锁继续推进，避免了在某 `3` 个存储体虽早早取回数据却因第 `4` 个存储体排队而整体空等的并行度折损。第二层是线程簇内存调度（TCM）[^kim-tcm]，在线监测各核心末级缓存每千条指令缺失次数（MPKI）与行缓冲命中率，将线程动态分入始终高优先级的“低带宽延迟敏感簇”与周期性随机或加权轮转洗牌优先级的“高带宽吞吐密集簇”，兼顾交互响应速度与系统总吞吐公平性。第三层是商用服务器处理器硬件内存带宽分区（如 Intel 资源导向技术中的内存带宽分配 MBA 与 ARM MPAM 扩展），按容器或虚拟机（第 4.1 节）配额在控制器入口前实施硬件令牌桶限流，配合操作系统按存储体实施物理页着色隔离，从源头阻断高噪声批处理租户抢占关键业务带宽。

[^kim-tcm]: 见 Yoongu Kim、Michael Papamichael、Onur Mutlu 与 Mor Harchol-Balter 于 2010 年在国际微体系结构研讨会（MICRO）发表的《Thread Cluster Memory Scheduling, Exploiting Differences in Memory Access Behavior》。

## DRAM 刷新与数据保持、延迟缩放瓶颈及智能能耗控制

随制造工艺微缩至十余纳米，DRAM 面临刷新开销膨胀、阵列延迟停滞与整机内存功耗攀升三大挑战，其机理与改进微结构如下图所示。

![DRAM 温度依赖漏电刷新与分级保持刷新、子阵列级并行（SALP）及多级低功耗控能机制图。左列展示高温与大容量放大的刷新阻塞代价以及依托布隆过滤器的按需分级刷新（RAIDR）；中列展示长局部位线引发的延迟缩放停滞与子阵列级并行微结构；右列展示主存四大能耗来源与活跃、预充电掉电及自刷新状态切换策略。](fig/refresh_salp_power.svg){width=94%}

第一项挑战是温度敏感的电容漏电与刷新损耗。关断态下访问晶体管的亚阈值沟道与结漏电仍会缓慢抽走 $C_s$ 电荷。常规温度（不超过 `85 °C`）下标准数据保持时间（retention time）为 `64 ms`（部分高密度颗粒为 `32 ms`）；由于温度每升高约 `10 °C` 漏电近似翻倍，一旦颗粒跨入 `85 °C` 以上的扩展高温区，保持窗口即减半，刷新频率必须翻倍。控制器采用分布式刷新策略，每隔平均刷新间隔 `tREFI`（常温 $64\ \text{ms} / 8192 = 7.8\ \mu\text{s}$，超 `85 °C` 缩至 $3.9\ \mu\text{s}$）发一条 `REF` 命令，每次占用刷新周期时间 `tRFC` 暂停目标内存列或同编号存储体的正常读写。随单芯容量升至 `16 Gb`、`32 Gb` 与 `64 Gb`，单次 `REF` 需充电恢复的行数倍增，`tRFC` 拉长至 `295 ns`、`410 ns` 乃至近 `600 ns`，使高温刷新损耗突破一成。

实测表明，受工艺微观涨落影响，芯片内逾 `99.9%` 的强行在高温下也能保持电荷超 `256 ms`，仅极少数弱行（weak rows）真需 `64 ms` 高频刷新。按需分级刷新架构（RAIDR）[^liu-raidr] 利用一块仅占数千字节片上 SRAM 的布隆过滤器（Bloom filter，具零漏报与极低误报特性）记录弱行集合，仅对命中过滤器的弱行保持原频刷新，将逾 `99%` 强行放宽 `4` 倍周期刷新。配套代码 `code/dram_controller.py` 中的 `calc_refresh_overhead` 给出了定量核算。

[^liu-raidr]: 见 Jamie Liu、Ben Jaiyen、Richard Veras 与 Onur Mutlu 于 2012 年在 ISCA 发表的《RAIDR, Retention-Aware Intelligent DRAM Refresh》。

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

对于 `tRFC` 为 `410 ns` 的 `32 Gb` 颗粒，常温统一刷新吞吐损耗为 `5.26%`，高温翻倍至 `10.51%`；计入误报按 `1%` 弱行原频、`99%` 强行降频 `4` 倍后，可消除 `74.25%` 的刷新命令并将高温损耗压回 `2.71%`。在工程落地上，分级刷新还需克服可变保持时间（variable retention time，简称 VRT）现象，即极个别晶体管受氧化层缺陷电荷随机俘获影响会在高低漏电态之间偶发跳变，因此必须与 DDR5 或 HBM3 内置的片上纠错码协同配合以兜底纠正偶发单比特软错误；与此同时，DDR5、LPDDR5 与 HBM3 标准还将传统冻结整列的“全存储体刷新”（All-Bank Refresh）细化为“同编号存储体刷新”（Same-Bank Refresh），每次仅锁定各个体组内的同一个编号存储体做局部刷新，允许其余存储体继续并发响应正常读写请求，显著削减了刷新引发的尾延迟毛刺。此外，十纳米级高密度阵列中对同一行短时反复激活数十万次还会经字线间电磁耦合加速邻近受害行漏电翻转，该读干扰机理与防护将在第 9.1.7 节“RowHammer 与内存读干扰”专节讲授。

第二项挑战是延迟缩放停滞。过去二十余年单芯容量与带宽提升逾百倍，`tRCD` 与 `tRC` 却仅缩短不足三成，症结在于为摊薄大面积灵敏放大器的成本，单根局部位线始终挂接 `512` 至 `1024` 行单元，高寄生电容 $C_{\text{BL}}$ 限制了充放电速度。前图中列所示的子阵列级并行（SALP）[^kim-salp] 以不足 `0.2%` 的裸片面积开销，解耦了同一存储体内数十个独立子阵列的局部预充电与全局位线选通逻辑，允许子阵列甲执行 `PRE` 恢复位线的同时并行向子阵列乙拍发 `ACT` 开启新行（`SALP-1`），甚至让多子阵列同时各自保持局部打开行并分时复用全局总线（`MASA`），大幅隐藏了同体行冲突延迟，同时也启发了第 3.4.3 节基于子阵列电荷共享的存内批量计算。

[^kim-salp]: 见 Yoongu Kim、Vivek Seshadri、Donghyuk Lee、Jamie Liu 与 Onur Mutlu 于 2012 年在 ISCA 发表的《A Case for Exploiting Subarray-Level Parallelism (SALP) in DRAM》。

第三项挑战是约占服务器整机功耗 `25%` 至 `40%` 的内存能耗。主存功耗源自激活预充电位线翻转、读写总线传输、行缓冲打开期背景漏电以及周期刷新四部分。控制器依靠前图右列所示的多级状态机实施精细节能，活跃态零唤醒延迟但背景电流最高；检测到百纳秒级空闲即拉低时钟使能切入掉电态（Power-Down），门控关断外部输入缓冲，唤醒仅需数纳秒；空闲达微秒至毫秒级则切入自刷新态（Self-Refresh），关断外部接口与锁相环，交由片内低功耗振荡器与温度补偿自刷新电路保活数据，背景功耗骤降逾一个数量级（唤醒需数百纳秒重锁时钟）。结合自适应空闲行关闭预测与内存动态调压调频（memory DVFS）[^david-memdvfs]，系统得以在守住延迟约束的同时实现按需成比例耗能。

[^david-memdvfs]: 见 Howard David、Chris Fallin、Eugene Gorbatov、Ulf R. Hanebutte 与 Onur Mutlu 于 2011 年在国际自动计算会议（ICAC）发表的《Memory Power Management via Dynamic Voltage/Frequency Scaling》。

## 本节核心问题参考解答

关于 1T1C 破坏性读出恢复闭环、多级并行层次与地址映射权衡。1T1C 单元靠数十飞法电容存电荷，读前位线预充至 $V_{\text{DD}} / 2$；字线开启后与大电容位线电荷共享产生数十毫伏压差且原态被破坏；差分灵敏放大器将其再生放大至全摆幅锁存为行缓冲，并顺着导通字线满幅回写电容。DRAM 按通道、内存条、内存列、体组、存储体与子阵列六级组织；将存储体号置于紧邻 `64 B` 缓存行偏移之上的缓存行交错映射，能让顺序流立即散列激活全部存储体并行流水，并在回绕同体时继续命中行缓冲。

关于三类访存时序核算以及 DDR5、LPDDR5X 与 HBM3 的架构取舍。行命中仅发 `RD` 等 `tCL`；行关闭依次发 `ACT` 与 `RD`，耗时 `tRCD` 加 `tCL`；行冲突须满 `tRAS` 后依次发 `PRE`（等 `tRP`）、`ACT`（等 `tRCD`）与 `RD`（等 `tCL`）。DDR5 拆分为双 `32` 位子通道、突发翻倍至 `BL16` 并内置片上纠错码；LPDDR5X 凭板载短走线、低摆幅与深度睡眠严控移动功耗；HBM3 利用硅穿孔堆叠多层裸片配硅中介层提供 `1024` 位超宽接口，以较低频率兑现太字节级高带宽与高能效。

关于 FR-FCFS 调度原理、多核干扰根源与公平服务质量机制。控制器分离读写队列并以高低水位线写排空摊薄双向总线转向损耗，内部用 FR-FCFS 优先提拔命中当前打开行的请求以消除颠簸。多核共享存储体时，高局部性流式核持续涌入的同页命中会无限插队饿死随机访存的延迟敏感核。通过限制连续插队上限、组建优先时间批（PAR-BS）、区分低带宽敏感簇与高带宽吞吐簇（TCM）以及施加硬件带宽配额限流，可兼顾高吞吐与尾延迟隔离。

关于温度依赖刷新开销、分级刷新、子阵列级并行与智能控能。超 `85 °C` 时漏电倍增使 `tREFI` 从 `7.8 us` 减半至 `3.9 us`，叠加高容量颗粒 `tRFC` 拉长加剧吞吐损耗；利用逾 `99.9%` 行保持时间远超阈值的特征，以紧凑布隆过滤器仅标记弱行原频刷新、强行降频刷新（RAIDR），可削减逾七成刷新命令。子阵列级并行（SALP）解耦同存储体内不同子阵列的预充电与激活控制以重叠隐藏行冲突停顿；控制器再结合掉电态、自刷新态切换与动态调压调频实现高能效主存管理。

## 参考来源

- Bruce Jacob, Spencer Ng, David Wang，《Memory Systems, Cache, DRAM, Disk》，Morgan Kaufmann 出版，2007 年（DRAM 电路物理、时序状态机、地址映射与内存控制器架构经典专著）。
- Onur Mutlu，苏黎世联邦理工学院公开课程《ETH Zürich Computer Architecture》主存系列讲次（DRAM 基础、多核 QoS 调度、RAIDR 刷新、SALP 微结构与控能核心教学来源）。
- John L. Hennessy, David A. Patterson，《Computer Architecture, A Quantitative Approach》（第 6 版，中译本《计算机体系结构，量化研究方法》），Morgan Kaufmann 出版，2017 年（第 2 章关于 SRAM、DRAM 时序、DDR5 与 HBM 演进的量化分析）。
- Scott Rixner, William J. Dally 等，《Memory Access Scheduling》，发表于《ISCA》，2000 年；Onur Mutlu, Thomas Moscibroda，《Parallelism-Aware Batch Scheduling, Enhancing Both Performance and Fairness of Shared DRAM Systems》，发表于《ISCA》，2008 年；Yoongu Kim 等，《Thread Cluster Memory Scheduling, Exploiting Differences in Memory Access Behavior》，发表于《MICRO》，2010 年。
- Jamie Liu, Ben Jaiyen, Richard Veras, Onur Mutlu，《RAIDR, Retention-Aware Intelligent DRAM Refresh》，发表于《ISCA》，2012 年；Yoongu Kim, Vivek Seshadri, Donghyuk Lee, Jamie Liu, Onur Mutlu，《A Case for Exploiting Subarray-Level Parallelism (SALP) in DRAM》，发表于《ISCA》，2012 年。
