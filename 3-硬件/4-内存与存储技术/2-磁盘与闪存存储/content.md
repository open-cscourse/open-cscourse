# 磁盘与闪存存储

在一块每分钟旋转 7200 圈的企业级机械硬盘（hard disk drive，简称 HDD）上，连续读取大文件的稳态吞吐率可达 200 MiB/s；一旦负载切换为 4 KiB 随机小块读写，实测每秒输入输出操作数（input/output operations per second，简称 IOPS）便骤降至不足百次，有效带宽跌至约 0.31 MiB/s，与顺序流相差四百至六百余倍。这道悬殊的性能悬崖源自毫秒级机械摆臂寻道与盘片旋转等待。为挣脱机械束缚而诞生的 NAND 型闪存固态硬盘（solid-state drive，简称 SSD）虽将单次随机读取推进至数十微秒量级，却引入了半导体电荷捕获介质独有的物理不对称约束，即读取与写入按数千字节的页执行、擦除必须按数兆字节的整块执行，且擦除前严禁原地覆盖写。

在第 3.3 节的存储层次与第 3.4.1 节的动态随机存取存储器（dynamic random-access memory，简称 DRAM）主存体系中，单晶体管单电容单元虽具备数十纳秒的字节寻址能力，却受制于断电即失的易失性（volatility）以及高昂的单位比特成本与静态刷新功耗。单台服务器的主存通常止步于数百吉字节（GiB）至数太字节（TiB），远不足以持久容纳企业数据库、视频对象库以及百太字节级大模型预训练语料与训练检查点（checkpoint，第 8.1.8 节）。因此，主存之下必须配备掉电不丢数据、单位成本低一至两个数量级的非易失外存（non-volatile secondary storage）。下文对内存页、闪存页与吞吐速率采用 $2^{10}$ 二进制前缀（KiB、MiB、GiB、TiB），引述商用整盘标称容量时沿用工业界 $10^3$ 十进制前缀（TB，满足 $1\ \text{TiB} \approx 1.0995\ \text{TB}$），循序拆解磁盘与闪存系统如何协同硬件并行、冗余编码与固件间接寻址化解底层介质约束。

## 温彻斯特磁盘几何、三段延迟与电梯调度

自 1956 年 IBM 研制首台商用磁盘 RAMAC 305 及 1973 年确立磁头悬浮于密封盘面纳米气垫之上的温彻斯特（Winchester）架构以来，磁记录机械硬盘长期承担海量在线与近线数据的载体[^342-ibm-hdd]。现代 3.5 英寸充氦密封企业盘内部由无刷主轴电机带动约 10 张双面铁磁薄膜盘片（platter）以每分钟 7200 转（revolutions per minute，简称 RPM）恒速旋转，依托垂直磁记录（perpendicular magnetic recording，简称 PMR）与激光瞬时局部加热辅助翻转的热辅助磁记录（heat-assisted magnetic recording，简称 HAMR）工艺，将单盘容量推升至 20 TB 至 30 TB。

[^342-ibm-hdd]: 温彻斯特密封悬浮磁头架构在 IBM 3340 项目中确立，配合巨磁阻与隧道磁阻读磁头演进，支撑磁盘面记录密度提升了逾七个数量级。

单张盘面划分为数十万条同心圆磁道（track），每条磁道沿圆周切分为固定长度的扇区（sector，从早期 512 B 演进至现代高级格式化 4 KiB 物理扇区以提升帧头与纠错效率）。各盘面同半径磁道在空间围成柱面（cylinder），梳状磁头臂（actuator arm）由音圈电机驱动沿径向同步摆动，一次定位即可对齐同一柱面。因外圈周长远大于内圈，现代磁盘采用分区位记录（zoned bit recording，简称 ZBR）在外圈排布更多扇区；恒定角速度下外圈线速度与持续传输带宽约为内圈的 1.8 倍。

音圈摆臂与主轴旋转两重机械运动，决定了单次磁盘输入输出（input/output，简称 I/O）耗时 $T_{\text{I/O}}$ 由三段串行延迟相加构成：

$$
T_{\text{I/O}} = T_{\text{seek}} + T_{\text{rot}} + T_{\text{xfer}}, \qquad T_{\text{rot}} = \frac{1}{2} \times \frac{60\ \text{s}}{\text{RPM}} \times 1000 = \frac{30000}{\text{RPM}}\ \text{ms}
$$

其中寻道时间 $T_{\text{seek}}$ 是磁臂跨柱面移动并稳定在目标磁道上的耗时，7200 RPM 企业盘随机平均寻道约为 8.5 ms；旋转等待时间 $T_{\text{rot}}$ 是盘片将目标起始扇区转至磁头正下方的期望半圈耗时，在 7200 RPM（单圈 8.3333 ms）下约为 4.1667 ms；扇区传输时间 $T_{\text{xfer}}$ 则是请求字节数除以磁道连续传输率（外圈约 200 MiB/s）。温彻斯特盘片三段串行延迟与电梯磁道调度轨迹如下图所示。

![温彻斯特盘片由寻道、半圈旋转与扇区传输构成三段串行延迟，单向循环扫描调度通过触边快速归零消除往返抖动与边缘磁道饥饿。](fig/hdd_latency_cscan.svg){width=92%}

下面的函数 `hdd_io_metrics` 按三段串行延迟模型定量核算单次磁盘访问的延迟、吞吐率与有效带宽。

```python
def hdd_io_metrics(size_bytes, rpm=7200, seek_ms=8.5, xfer_mib_s=200.0):
    """按寻道、半圈旋转等待与扇区传输三段模型计算单次磁盘 I/O 延迟、IOPS 与有效带宽。"""
    rot_ms = 0.5 * (60000.0 / rpm)
    mib = size_bytes / (1024.0 * 1024.0)
    xfer_ms = (mib / xfer_mib_s) * 1000.0
    total_ms = seek_ms + rot_ms + xfer_ms
    iops = 1000.0 / total_ms
    eff_mib_s = mib / (total_ms / 1000.0)
    return round(total_ms, 4), round(iops, 2), round(eff_mib_s, 4)
```

在 7200 RPM、平均寻道 8.5 ms、连续传输 200 MiB/s 条件下，随机读取 4 KiB 时真正扫过扇区的 $T_{\text{xfer}}$ 仅 0.0195 ms，机械定位却耗去 12.6667 ms（占总耗时 12.6862 ms 的 99.85%），导致随机吞吐仅 78.83 IOPS、有效带宽仅 0.3079 MiB/s。反之，顺序读取 64 MiB 连续分片只需开头定位一次，随后连续传输 320.0 ms，有效带宽跃升至 192.3848 MiB/s，高出随机小块 624.8 倍。这一物理账本直接决定了操作系统文件系统（第 4.1 节）必须采用连续盘区（extent）分配，而数据库系统必须用顺序追加的预写日志（write-ahead logging，简称 WAL）替代随机原地落盘。

面对并发积压的跨柱面请求，先来先服务（first-come, first-served，简称 FCFS）会令磁臂剧烈往返空跑；最短寻道时间优先（shortest seek time first，简称 SSTF）虽贪心就近服务，却易把磁头困在热点区并使盘面内外边缘磁道长期饥饿。扫描算法（SCAN）模拟电梯单向推进服务沿途请求、触边后反向折回，但折返两端仍存在等待不均。单向循环扫描（circular SCAN，简称 C-SCAN）规定磁头仅沿磁道号递增方向单向服务请求，触及最大磁道后立即无服务快速归零继续同向扫描，赋予全盘柱面均匀的响应上界；现代磁盘原生命令队列（native command queuing，简称 NCQ）更结合实时盘片旋转角做二维最短定位时间重排。

```python
def cscan_schedule(head, requests, max_track=199):
    """按单向循环扫描（C-SCAN）调度磁道请求，返回服务次序与磁头累计跨轨距离。"""
    upper = sorted(t for t in requests if t >= head)
    lower = sorted(t for t in requests if t < head)
    if not lower:
        dist = (upper[-1] - head) if upper else 0
        return upper, dist
    dist = (max_track - head) + max_track + lower[-1]
    return upper + lower, dist
```

当磁头从 50 号磁道处理 180、30、115、10、150 号请求（最大磁道 199）时，先来先服务往返累计横跨 610 轨，而 `cscan_schedule` 按 115、150、180、10、30 次序单向循环服务，含触边归零全程仅跨 378 轨。在持续旋转耗电（单盘闲置约 5 至 9 W）的在线磁盘之下，大型数据中心还部署线性磁带开放协议（Linear Tape-Open，简称 LTO）磁带库与蓝光光盘库（optical disc library）承载冷归档数据。LTO 磁带单盒原生容量达 18 TB 至 36 TB、流式带宽达 400 MB/s，蓝光归档盘则具备一次写入多次读取（write once, read many，简称 WORM）的激光物理防篡改特性；尽管机械手装带卷绕定位需 30 至 90 秒，但它们离架静置时静态功耗严格为零、单位容量成本极低、离线物理气隙可隔绝在线勒索攻击且保存寿命达 30 至 50 年，稳居温冷分层存储底座。

## 冗余磁盘阵列、纠删码与存储网络架构

在挂载数万块硬盘的数据中心内，单盘故障与坏扇区属于每日必发的常态事件。1988 年戴维·帕特森（David Patterson）等人提出冗余独立磁盘阵列（Redundant Array of Independent Disks，简称 RAID）体系结构[^342-patterson-raid]，通过跨盘条带化（striping）聚合多盘并发带宽，并借受控数据冗余在线容忍物理盘失效。

[^342-patterson-raid]: 详见 David A. Patterson、Garth Gibson 与 Randy H. Katz 于 1988 年在 ACM SIGMOD 发表的论文《A Case for Redundant Arrays of Independent Disks (RAID)》。

常见 RAID 级别体现了空间利用率、读写吞吐与容错能力的定量权衡。RAID 0 按固定条带单元交错铺设于 $N$ 块盘上，空间利用率 100%、带宽放大 $N$ 倍，但无任何冗余，坏一盘即全卷丢数据。RAID 1 采用双盘全量镜像（常与条带化组合为 RAID 10），双盘可并发分担读取、写入同步落双盘，容许每对镜像坏一盘，代价是空间利用率恒为 50%。奇偶校验阵列在同条带 $N-1$ 个数据块之外按位异或生成 1 个校验块 $P = D_0 \oplus D_1 \oplus \cdots \oplus D_{N-2}$，空间利用率升至 $\frac{N-1}{N}$；任一单盘损坏时，读取同条带其余 $N-1$ 块幸存盘异或即可在线还原。RAID 4 将全部校验块集中放在专用校验盘上，致使并发写争抢同一校验盘；RAID 5 将各条带校验块 `P0`、`P1`、`P2` 轮转散列至全部成员盘，彻底消除了单一校验盘写热点。RAID 5 小写惩罚、大盘重建风险与纠删码机制如下图所示。

![RAID 5 轮转分布校验块但单块小写需两次预读加两次回写，大容量盘长重建窗口风险推动存储系统演进至里德-所罗门纠删码。](fig/raid_ec_rebuild.svg){width=92%}

尽管消除了校验盘争用，RAID 5 处理未凑满整行条带的随机小块覆写时仍受制于沉重的小写惩罚（small-write penalty）。当仅把旧块 $D_0$ 更新为新块 $D'_0$ 时，控制器利用异或自反律执行增量“读改写”（read-modify-write）计算新校验 $P'_0 = P_0 \oplus D_0 \oplus D'_0$：若无缓存命中，必须先发 2 次物理读取回旧块 $D_0$ 与旧校验 $P_0$，异或算完后再发 2 次物理写落盘新块 $D'_0$ 与新校验 $P'_0$，使 1 次逻辑小写膨胀为 4 次物理盘 I/O。唯有凑齐整行发起满条带写（full-stripe write）或借带超级电容掉电保护的阵列写缓存合并写入，才能省去预读。下面的函数 `raid5_small_write` 与 `raid5_rebuild_missing` 演示了该四步闭环与单盘异或重构。

```python
def raid5_small_write(stripe_blocks, data_idx, parity_idx, new_val):
    """模拟 RAID 5 单块小写读改写闭环，返回更新后条带及物理读、物理写次数。"""
    old_data = stripe_blocks[data_idx]
    old_parity = stripe_blocks[parity_idx]
    phys_reads = 2
    new_parity = old_parity ^ old_data ^ new_val
    updated = list(stripe_blocks)
    updated[data_idx] = new_val
    updated[parity_idx] = new_parity
    phys_writes = 2
    return updated, phys_reads, phys_writes


def raid5_rebuild_missing(stripe_blocks, failed_idx):
    """利用同条带全部幸存盘块的按位异或重构失效单盘的数据或校验块。"""
    recovered = 0
    for idx, val in enumerate(stripe_blocks):
        if idx != failed_idx:
            recovered ^= val
    return recovered
```

当单盘容量增至 20 TB 以上而顺序带宽仍约 200 MiB/s 时，单盘替换后的全盘扫描重建耗时逾十余至数十小时；在连续读取上百 TB 幸存扇区的重建窗口内，极易遭遇不可恢复读错误（unrecoverable read error，简称 URE）或并发损坏第二块盘而导致单校验重建崩溃。为此单机阵列引入伽罗瓦域第二校验块 $Q$ 升级为可容双盘同时失效的 RAID 6（单块小写升至 6 次物理 I/O）。在跨机架百拍字节（PB）级分布式存储（第 4.3.6 节与第 9.1.8 节）中，这一机制推广为广义 $(k + m)$ 里德-所罗门纠删码（Reed-Solomon erasure coding，简称 RS 码）[^342-reed-solomon-1960]：将对象切分为 $k$ 个数据块并在有限域上编码出 $m$ 个校验块分散部署，任意损毁不超过 $m$ 块皆可由任选 $k$ 块求逆矩阵重构。例如 $(8 + 3)$ 里德-所罗门码可容忍 3 节点同时失效，空间冗余开销仅 37.5%（总空间 1.375 倍），远低于三副本 200% 的额外空间开销；折中代价是写入与降级读需消耗中央处理器（central processing unit，简称 CPU）向量算力执行有限域矩阵乘加，且修复单个损坏块须跨网读取 $k$ 个幸存块。

[^342-reed-solomon-1960]: 里德-所罗门码由 Irving S. Reed 与 Gustave Solomon 于 1960 年提出，是现代光存储与百 PB 级分布式对象存储的核心代数纠删编码工具。

跨机存储连接拓扑按文件系统所处边界分为三层。第一层是直连存储（Direct-Attached Storage，简称 DAS），硬盘经串行高级技术附件（SATA）、串行连接小型计算机系统接口（SAS）或外围组件互连标准（Peripheral Component Interconnect Express，简称 PCIe，第 3.5 节）总线直挂本机，延迟最低但容量局限于单台主机。第二层是存储区域网络（Storage Area Network，简称 SAN），经光纤通道（FC）、互联网小型计算机系统接口（iSCSI）或基于远程直接内存访问（remote direct memory access，简称 RDMA）高速网络的远程非易失内存主机控制器接口规范（NVMe over Fabrics，简称 NVMe-oF）向计算节点导出远程裸块设备接口；文件系统仍运行在主机侧，其中 NVMe-oF 将跨网端到端附加延迟压至 10 微秒级，兑现了高性能存算分离池化。第三层是网络附加存储（Network-Attached Storage，简称 NAS），文件系统运行在存储服务器端，经以太网导出网络文件系统（NFS）或服务器消息块（SMB）文件目录协议，便于多机直接共享同一文件命名空间。

## NAND 闪存物理机理与固态硬盘并行架构

要将持久随机访存从毫秒推进至微秒量级，必须摒弃活动机械部件，转向纯半导体非易失存储。1987 年东芝舛冈富士雄团队发明 NAND 型闪存（NAND flash memory）[^342-masuoka-nand]，将数十只存储晶体管串联在位线与源极线之间以消减金属接触孔面积。现代固态硬盘的存储单元历经了从多晶硅浮栅晶体管（floating-gate transistor，简称 FG）向百层至两百余层三维堆叠闪存（3D NAND）主流采用的氮化硅电荷陷阱晶体管（charge-trap transistor，简称 CT）的演进：控制栅与硅沟道之间夹有被上下二氧化硅绝缘层严密包围的电荷捕获层，断电后被绝缘势垒囚禁的电子仍可留存数年，由此实现非易失记忆。

[^342-masuoka-nand]: 详见 Fujio Masuoka 等人于 1987 年在 IEEE IEDM 发表的奠基论文《New Ultra High Density EPROM and Flash EEPROM with NAND Structured Cell》。

跨越绝缘层注入或抽离电子依靠量子福勒-诺德海姆隧穿效应（Fowler-Nordheim tunneling）。执行写入（专称编程，program）时，控制栅施加约 16 至 20 V 正高压脉冲将沟道电子拉穿薄隧穿氧化层注入捕获层，负电荷屏蔽栅极电场使导通阈值电压 $V_{\text{th}}$ 抬高（代表已编程态，单比特下记为逻辑 0）。执行擦除（erase）时，控制栅接地、衬底 P 阱施加约 20 V 反向高压将电子抽回衬底，使 $V_{\text{th}}$ 退回低电平空白擦除态（逻辑 1）。执行读取（read）时，目标字线施加参考判读电压 $V_{\text{ref}}$，同串其余未选中字线施加约 6 V 无条件导通高压 $V_{\text{pass}}$，感测位线电流通断即可判读目标单元的 $V_{\text{th}}$ 区间。

为提升存储密度，工程师在约 4 至 6 V 的有限总电压摆幅内精细划分出 $2^b$ 个离散阈值电压态以在单单元内存放 $b$ 个比特。单层单元（single-level cell，简称 SLC）存 1 比特（2 态），电压裕度宽，页读约 25 微秒（$\mu\text{s}$），耐受 50000 至 100000 次编程擦除周期（program/erase cycle，简称 P/E 周期）；多层单元（multi-level cell，简称 MLC）存 2 比特（4 态），寿命约数千至 10000 次 P/E；当今主力三层单元（triple-level cell，简称 TLC）存 3 比特（以格雷码 111、110、100 等编码 8 态），页读升至 40 至 70 微秒、页编程约 400 至 800 微秒，寿命降至约 1000 至 3000 次 P/E；高密四层单元（quad-level cell，简称 QLC）存 4 比特（16 态），相邻状态保护窗缩至两三百毫伏，编程须采用增量步进脉冲编程（incremental step pulse programming，简称 ISPP）边微步注入边校验数十轮，页编程耗时逾毫秒且寿命降至数百至千余次 P/E（商用 TLC 与 QLC 盘常动态划出部分空闲块模拟高速伪 SLC 缓存吸收突发写入）。多电平电压窗口与页块层级如下图所示。

![闪存单元随每单元比特数增加面临阈值电压保护窗收窄，物理阵列受制于按页读编程、按整块原子擦除且擦除前禁止原地覆写的不对称铁律。](fig/nand_vth_hierarchy.svg){width=92%}

阵列电路布线规定了闪存核心的读写擦粒度不对称与禁止原地覆写铁律。如上图右栏所示，同一水平字线控制的一整排数万只存储单元构成闪存页（flash page），页是读取与编程的最小物理原子粒度，用户数据区通常为 4 KiB、8 KiB 或 16 KiB，尾部附带不对主机暴露逻辑地址的数百字节带外元数据区（out-of-band area，简称 OOB，随页硬件存入纠错校验码与反向逻辑页号标签）。在垂直串联方向上，共享同一硅衬底 P 阱的 128 至 512 个页组成数兆字节至十余兆字节规模的闪存块（flash block）。因 20 V 擦除反向高压直接加在整块共享衬底阱上，单次脉冲会无差别抽空阱内全部闪存页的捕获电子，决定了擦除必须以整个闪存块为最小原子粒度（单块擦除耗时约 2 至 5 ms）。与此同时，对已编程注入电荷的非空白页，无法靠单向追加栅极高压脉冲把特定单元的阈值电压单独退回低电平，强行重复编程还会经字线与位线电容耦合干扰邻近单元电荷分布；故在整块原子擦除回全 1 空白态之前，任何已写闪存页严禁原地覆盖写（no in-place overwrite），一切数据修改必须异地更新（out-of-place update）写入另一空白空闲页并将旧页标记为失效。

按照单颗 TLC 闪存裸片单页读取耗时 50 微秒核算，若仅靠单颗裸片串行执行 4 KiB 随机读，每秒最多只能完成两万次操作（约 80 MiB/s），单页 500 微秒的串行编程吞吐更是低至每秒两千页。然而一块现代企业级 PCIe 5.0 固态硬盘却能向上层持续交付 14 GiB/s 顺序带宽与突破两百万的随机 4 KiB 读 IOPS，弥合这一百倍性能跨度的工程根基在于下图所示的无锁多队列前端与三级空间交错并发后端。

![固态硬盘前端通过多核无锁 NVMe 深队列直连 PCIe 总线，后端依托多通道、多裸片与多平面三级交错并发掩盖单页微秒级访问延迟。](fig/ssd_parallel_nvme.svg){width=92%}

在主机前端，专为半导体非易失存储定制的非易失内存主机控制器接口规范（Non-Volatile Memory Express，简称 NVMe）取代了早期面向机械盘的单队列高锁争用高级主机控制器接口（AHCI），经高速 PCIe 链路允许每颗 CPU 核心绑定专属环形提交队列与完成队列对（最高支持逾六万对独立队列、每队列逾六万条命令深度）。应用线程在主存队列填好命令描述符后，仅需轻写一次 PCIe 内存映射门铃寄存器即可无锁通知设备，配合内核块层多队列或用户态轮询驱动彻底消除跨核锁争用与上下文切换开销。在盘体中枢，多核 SSD 控制器统筹直接内存访问（direct memory access，简称 DMA）队列拉取与回写、闪存转换层固件调度、高级加密标准（AES）线速透明加密与纠错编解码流水线，并外挂数 GiB 板载 DRAM 常驻高频映射表与聚合并发写缓冲（低成本无 DRAM 消费盘可借主机内存缓冲机制 Host Memory Buffer，简称 HMB，经 PCIe 借用数十 MiB 主存按需缓存活跃映射项；企业盘则专门焊接一排大容量钽电容或超级电容构成硬件掉电保护电路 power-loss protection，简称 PLP，确保服务器意外断电瞬间依靠电容残余电能支撑控制器继续工作数十毫秒，将板载 DRAM 写缓冲与映射表变更完整刷入非易失闪存，根除断电丢数据与元数据撕裂隐患）。在盘体后端，控制器扇出 8 至 16 条拥有独立数据总线的闪存通道（channel），每条通道并联挂载 2 至 8 颗闪存裸片（die）：因通道总线传送 16 KiB 页数据仅需十余微秒，而裸片内部高压步进编程耗时五百微秒，控制器发完首颗裸片数据后立即流水交错向同通道后续裸片下发命令，令多颗裸片的漫长内部阵列操作在时间轴上高度重叠；每颗裸片内部又对称切分为 2 至 4 个配备独立页缓冲寄存器的平面（plane）同步执行跨平面并发页读写与块擦除，依靠两百余路硬件并行彻底掩盖单元微秒级延迟。

## 闪存转换层页级映射、垃圾回收与写放大

为使期望“任意扇区随时原地覆写”的传统文件系统（第 4.1 节）无缝运行在禁止原地覆写的闪存上，SSD 控制器固件内嵌了闪存转换层（Flash Translation Layer，简称 FTL），将主机侧线性逻辑块地址（logical block address，简称 LBA）动态重映射到闪存颗粒上的真实物理页地址（physical page address，简称 PPA），统筹异地更新、垃圾回收与磨损均衡。

若为省内存而采用纯块级映射，单页随机小写也会迫使同块数百个未改有效页整块搬移；现代 SSD 普遍以精细的页级映射（page-level mapping）为主体，在板载 DRAM 中维护逻辑至物理页映射表（logical-to-physical table，简称 L2P 表）。

```python
    def write_lba(self, lba, payload):
        """执行主机逻辑页异地写入，空闲块不足预留阈值时自动触发贪心垃圾回收。"""
        if self.cur_blk is None or len(self.free_blocks) == 0:
            self.collect_garbage()
        if lba in self.l2p:
            old_b, old_p = self.l2p[lba]
            self.states[old_b][old_p] = "INVALID"
        self.host_writes += 1
        self._append_phys_page(lba, payload)

    def trim_lba(self, lba):
        """响应主机 TRIM 通知，立即将目标逻辑页关联的物理页标记为失效以省去无效搬移。"""
        if lba in self.l2p:
            old_b, old_p = self.l2p.pop(lba)
            self.states[old_b][old_p] = "INVALID"

    def waf(self):
        """计算累计写放大系数 WAF（物理闪存总写入页数除以主机逻辑写入页数）。"""
        return round(self.flash_writes / self.host_writes, 4) if self.host_writes else 1.0
```

如上方 `SimpleFTL` 的 `write_lba` 方法及下图所示，主机覆写某 LBA 时，FTL 直接在当前活跃空闲块写指针处顺序追加编程新页（同时在页尾 OOB 区记下反向逻辑页号），原子改写 `l2p[lba]` 指向新物理页，并将旧物理页标为失效（`"INVALID"`）。页级映射的代价是表体积庞大：按 4 KiB 逻辑页计，4 TiB 固态盘含 $2^{30}$ 页、每项 4 B 指针即占整整 4 GiB 板载 DRAM（约 1000 比 1 配比）。为此混合映射与按需页级映射（demand-based page-level FTL，简称 DFTL）[^342-gupta-dftl]将全量页表存于闪存，仅在控制器小容量片上内存中像处理器转译后备缓冲器（TLB）一样缓存高局部性热表项。

[^342-gupta-dftl]: 详见 Aayush Gupta、Youngjae Kim 与 Bhuvan Urgaonkar 于 2009 年在 ACM ASPLOS 发表的论文《DFTL, A Flash Translation Layer Employing Demand-based Selective Caching of Page-level Address Mappings》。

![页级闪存转换层将逻辑块覆写重定向至活跃空闲块顺序追加并改写映射指针，主机下发 TRIM 命令可即时标死已删文件物理页。](fig/ftl_l2p_outofplace.svg){width=92%}

持续异地覆写不断消耗空白空闲块池，同时在先前写满封闭的旧物理块内留下有效页（`"VALID"`）与历史失效页（`"INVALID"`）交错混杂的碎片。一旦空闲块余量跌破安全水位阈值，FTL 就必须启动垃圾回收（garbage collection，简称 GC）再生空白块。由于整块擦除会无差别清空块内所有页面，控制器绝不能直接擦除仍含有效数据的块，而必须先抢救迁出残存有效页。经典贪心回收策略（greedy policy）扫描全部已封闭物理块，优先挑选残存有效页数量 $v$ 最少的待回收脏块（victim block）以使单次回收的内部抄写开销最小（在冷热高度倾斜的实际业务负载下，固件还会引入兼顾块年龄与有效页占比的成本收益评估，避免把刚写入的热块过早回收）。选定脏块后，控制器读取每页尾部 OOB 区自描述的反向逻辑页号（同时该反向标签也用于在异常崩溃重启后顺序扫描日志重构最新 L2P 映射表），将这 $v$ 个残存有效页依次读出并重新编程抄写到当前周转空闲块的新物理页上，同步刷新 L2P 表指针并将原位置标为失效，最后对已无任何有效数据的原脏块下发整块原子擦除指令将其归还空闲池。

```python
    def _select_victim(self):
        """贪心扫描已写满的封闭闪存块，返回残存有效页数量最少的待回收块编号。"""
        closed = [
            b for b in range(self.num_blocks)
            if b != self.cur_blk and b not in self.free_blocks and "FREE" not in self.states[b]
        ]
        return min(closed, key=lambda b: self.states[b].count("VALID"))

    def collect_garbage(self):
        """搬移待回收脏块中的残存有效页，完成后整块擦除回收到空闲池。"""
        victim = self._select_victim()
        for p in range(self.ppb):
            if self.states[victim][p] == "VALID":
                self.states[victim][p] = "INVALID"
                self.gc_moved += 1
                self._append_phys_page(self.p2l[victim][p], self.data[victim][p])
        self.states[victim] = ["FREE"] * self.ppb
        self.data[victim] = [None] * self.ppb
        self.p2l[victim] = [None] * self.ppb
        self.erases[victim] += 1
        self.free_blocks.append(victim)
```

内部有效页搬移带来了额外物理闪存写入，工程上用写放大系数（write amplification factor，简称 WAF）度量：

$$
\text{WAF} = \frac{\text{实际写入闪存介质的物理总字节数（主机写入 + 垃圾回收搬移写入）}}{\text{主机下发的逻辑写入总字节数}} \ge 1.0
$$

设每块含 $P$ 个页，随机写稳态下回收一脏块平均抄移 $v$ 个有效页才净腾出 $P - v$ 个可用新页，故每承接 $P - v$ 页主机写入实际发生 $P$ 页闪存编程，满足 $\text{WAF} \approx \frac{P}{P - v}$。整块顺序覆写时旧页成批失效（$v = 0$），$\text{WAF} = 1.0$；半满随机写（$v = 0.5 P$）时 $\text{WAF} \approx 2.0$，折损一半写带宽与擦写寿命。垃圾回收闭环与写放大推导如下图所示。

![贪心垃圾回收挑选残存有效页最少的封闭脏块抄走有效数据后整块擦除，内部搬移写开销决定了稳态写放大系数与预留空间收益。](fig/ftl_gc_waf.svg){width=92%}

为压低回收时的有效页比例 $\frac{v}{P}$，硬件侧在用户可见标称容量外保留 7% 至 28% 隐藏预留空间（over-provisioning，简称 OP），拉大物理总页数与有效逻辑页上限的差值，赋予旧块更长沉淀窗口让后续覆写自然作废更多旧页；软件侧则在文件系统删除文件时主动下发 SATA TRIM 命令（或 NVMe Deallocate 解分配命令），通知 FTL 当场标死废弃页以免垃圾回收反复徒劳搬移死数据。写放大系数直接决定了固态硬盘的标称每日全盘写入次数（drive writes per day，简称 DWPD）与总写入字节寿命：压低写放大不仅释放前端可用写带宽，还能按反比规律等比例延长颗粒服役年限。在 32 页（8 块乘 4 页）FTL 模型上，先写 24 页再删 10 页并对剩余 14 个活跃页随机覆写 96 次：未发 TRIM 时 10 个已删死页始终霸占物理页，迫使后台垃圾回收累计搬移 95 页、写放大高达 1.7917；删文件当下调用 `trim_lba` 解绑后，等效预留空间即时扩大，相同负载下垃圾回收仅搬移 11 页、写放大骤降至 1.0917，内部磨损削减逾八成。此外，FTL 通过磨损均衡（wear leveling）防止局部物理块过早报废：动态磨损均衡优先将热写引向低擦除计数年轻块，静态磨损均衡则定期将长期盘踞年轻块的只读冷数据主动迁往高擦除老年块，令全盘所有闪存块的擦写寿命同步均匀消耗。

## 分区命名空间解耦与闪存误码纠错机制

当设备端黑盒页级 FTL 与主机端日志结构合并树（log-structured merge-tree，简称 LSM-tree，如 RocksDB，第 4.1 节）键值引擎或闪存友好日志结构文件系统（如 F2FS）叠加部署时，会诱发严峻的“日志叠日志”双重写放大困境（log-on-log write amplification）。上层引擎虽已在主机内存中将零散键值修改聚合并转化为纯顺序追加文件，在后台通过多级归并压缩（compaction）自行承担了一重应用层写放大 $\text{WAF}_{\text{app}}$；但当存活仅数分钟的预写日志流与存活数天至数周的多层冷归并表流并发穿过无语义 LBA 块接口落入黑盒 FTL 时，控制器仍会按到达时序把冷热各流混装进同一个跨通道物理擦除超块（superblock）。待短命日志迅速被删除失效，同超块内混住的长命冷表页便迫使设备端后台垃圾回收再度抄写搬移，使系统总写放大恶化为 $\text{WAF}_{\text{app}} \times \text{WAF}_{\text{dev}}$ 的乘积，既消耗数 GiB 板载 DRAM 页表，又因不可预测的设备后台垃圾回收阻塞前台读请求而引发毫秒级长尾延迟尖峰。

为此 NVMe 2.0 标准正式确立分区命名空间（Zoned Namespaces，简称 ZNS）接口[^342-bjorling-zns]。如下图所示，ZNS 将逻辑空间切分为严格对齐跨通道物理擦除超块的大容量分区（zone，如每区 1 GiB），硬件强制每个分区内仅允许沿单调递增写指针顺序追加写入、禁止分区内随机覆写，交由主机软件按数据生命周期分流写入并在整区过期后显式下发分区重置（zone reset）一次性整区擦除。这一软硬件解耦令设备端写放大严格收敛至 1.0、彻底根除设备后台垃圾回收尾延迟抖动，并因区内线性映射省去了数 GiB 板载 DRAM 页表。与之呼应的前沿探索还包括向内核暴露通道裸片几何的开放通道固态盘（Open-Channel SSD）、支持写请求附带冷热流标签的多流固态盘（Multi-Stream SSD），以及将表扫描过滤、解压缩与向量初筛下推至盘内多核控制器近数据执行的计算存储（Computational Storage，第 3.4.3 节）。

[^342-bjorling-zns]: 详见 Matias Bjørling 等人于 2021 年在 USENIX FAST 发表的论文《ZNS, Avoiding the Block Interface Tax for Flash-based SSDs》。

![分区命名空间接口导出对齐物理擦除超块的纯顺序追加分区，交由主机按生命周期分流重置以消除双重写放大与板载大页表开销。](fig/zns_zone_append.svg){width=92%}

在介质可靠性防线上，高密三维堆叠 TLC 与 QLC 闪存在服役期内面临三类物理误码源[^342-cai-flash-err]：一是 P/E 高压量子隧穿不断撞击薄隧穿氧化层晶格并累积电荷陷阱缺陷，使服役末期块的原始比特误码率较新块升高两至三个数量级；二是读干扰（read disturb），读取某页时同串数百条未选中字线反复承受约 6 V 通过高压 $V_{\text{pass}}$，累计读取数十万次后弱电场寄生隧穿使低态 $V_{\text{th}}$ 缓慢右移越界，需 FTL 跟踪块读计数并在越界前主动整块重搬刷新；三是保持期电荷泄漏（retention loss），长期断电静置（机房高温显著加剧电子热激发逃逸）使捕获层电子经缺陷漏失、高态 $V_{\text{th}}$ 向左坍塌漂移。针对晚期高达 $10^{-3}$ 至 $10^{-2}$ 的原始误码率，现代控制器以稀疏图低密度奇偶校验码（low-density parity-check code，简称 LDPC，第 9.1.8 节）取代早期硬判决博斯-查德胡里-霍昆格姆（BCH）代数纠错码，实施自适应分层译码：在绝大多数常态读取中，仅用经温度与磨损校准的默认参考电压单次采样输出二值硬比特，由硬件硬判决译码器在数微秒内快速纠清轻微翻转；唯有当严重老化页因相邻电压分布交叠导致单次硬判决校验失败时，才升级转入软判决深纠路径，围绕交叠电压谷底微调参考电压连续重采样 3 至 7 次，精细定位单元所处细分电压区间以换算每比特对数似然比（log-likelihood ratio，简称 LLR）连续概率置信度，再经软判决置信传播多轮迭代消息传递救回数据（辅以跨裸片奇偶校验条带兜底），兼顾常态微秒级低延迟与低于 $10^{-16}$ 不可恢复误码率的企业级可靠性。

[^342-cai-flash-err]: 详见 Yu Cai、Saugata Ghose、Erich F. Haratsch、Yixin Luo 与 Onur Mutlu 于 2017 年发表在《Proceedings of the IEEE》第 105 卷第 9 期的综述《Error Characterization, Mitigation, and Recovery in Flash-Memory-Based Solid-State Drives》。

从微秒级 NVMe 固态硬盘、十毫秒级充氦机械磁盘阵列到零静态功耗离线磁带库，现代存储栈依靠硬件多维并发、代数冗余编码与软硬件协同寻址，在严苛物理介质约束之上筑牢了持久数据底座。而在纳秒级字节寻址 DRAM 主存与数十微秒级块寻址闪存外存之间，仍横亘着三个数量级的延迟断层；如何引入新型非易失存储级内存、近存计算存储及新兴层次协同架构填平这一断层，正是下一小节（第 3.4.3 节）即将展开的核心议题。

## 参考来源

| 来源简称 | 文献、手册或公开课程出处 | 对应本节核心内容 |
| --- | --- | --- |
| Arpaci-Dusseau (CS 537) | Remzi H. Arpaci-Dusseau, Andrea C. Arpaci-Dusseau，《Operating Systems: Three Easy Pieces》，2018 年（威斯康星大学麦迪逊分校 CS 537 公开课程教材） | 机械硬盘几何三段延迟、磁道电梯调度、RAID 5 小写惩罚与页级 FTL 垃圾回收 |
| Patterson & Hennessy | David A. Patterson, John L. Hennessy，《Computer Organization and Design, RISC-V Edition》（第 2 版），Morgan Kaufmann，2020 年 | 存储层次结构、非易失闪存器件基础与磁盘阵列可靠性度量 |
| Patterson et al. (SIGMOD '88) | David A. Patterson, Garth Gibson, Randy H. Katz，《A Case for Redundant Arrays of Independent Disks (RAID)》，ACM SIGMOD，1988 年 | RAID 分级体系结构、条带化带宽聚合与奇偶校验在线容错推导 |
| Gupta et al. (ASPLOS '09) | Aayush Gupta, Youngjae Kim, Bhuvan Urgaonkar，《DFTL: A Flash Translation Layer Employing Demand-based Selective Caching of Page-level Address Mappings》，ACM ASPLOS，2009 年 | 固态硬盘页级映射表内存开销核算与按需缓存映射机制 |
| Cai et al. (Proc. IEEE '17) | Yu Cai, Saugata Ghose, Erich F. Haratsch, Yixin Luo, Onur Mutlu，《Error Characterization, Mitigation, and Recovery in Flash-Memory-Based Solid-State Drives》，Proceedings of the IEEE，2017 年（苏黎世联邦理工学院计算机体系结构闪存专题） | NAND 闪存擦写磨损、读干扰、电荷泄漏三大误码机理与 LDPC 软硬判决分层译码 |
| Bjørling et al. (FAST '21) | Matias Bjørling et al.，《ZNS: Avoiding the Block Interface Tax for Flash-based SSDs》，USENIX FAST，2021 年 | 传统块接口双重写放大困境与 NVMe 分区命名空间软硬件解耦架构 |
