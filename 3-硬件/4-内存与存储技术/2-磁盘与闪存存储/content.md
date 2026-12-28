# 磁盘与闪存存储

在第 3.3 节的存储层次与第 3.4.1 节的动态随机存取存储器（dynamic random-access memory，简称 DRAM）主存体系中，单晶体管单电容单元虽将访存延迟压至数十纳秒，却受制于两道物理边界。第一道边界是易失性（volatility），一旦断电或停止周期性刷新，电容电荷便在数秒内耗尽，无法跨越开关机周期持久留存数据；第二道边界是单位比特成本与维持功耗，单台服务器的 DRAM 容量通常止步于数百吉字节（$\text{GiB}$）至数太字节（$\text{TiB}$），远不足以容纳海量企业数据库、视频库以及百太字节规模的大模型预训练语料与训练检查点（checkpoint，第 8.1.8 节）。因此，主存之下必须配备掉电不丢数据、单位成本低一至两个数量级的非易失外存（non-volatile secondary storage）。从统治机房半个多世纪的磁记录机械硬盘、面向超长期归档的磁带与光盘，到凭借量子隧穿电荷捕获重塑输入输出（input/output，简称 I/O）栈的 NAND 闪存固态硬盘，外存技术始终围绕同一核心系统命题演进，即如何在毫秒级机械摆臂或“按页读写、按块擦除、严禁原地覆写”的严苛介质约束下，协同硬件并行微结构、冗余容错编码与固件间接寻址层，向上层软件交付大容量、高带宽、低延迟且持久可靠的存储底座。

为便于初学者建立清晰坐标，本小节预先明确三项术语与度量约定。第一，内存页、闪存页与吞吐速率核算采用基于 $2^{10}$ 的二进制前缀（如 `4 KiB`、`64 MiB`、`200 MiB/s`），引述商用磁盘与磁带整盘标称容量时则沿用工业界 $10^3$ 十进制前缀（如 `20 TB`，满足 $1\ \text{TiB} \approx 1.0995\ \text{TB}$）。第二，文中“逻辑块地址”（logical block address，简称 LBA）特指设备向中央处理器（central processing unit，简称 CPU）主机操作系统暴露的线性虚拟块编号，“物理页地址”（physical page address，简称 PPA）则指固态硬盘内部闪存颗粒上的真实通道、裸片、闪存块与页坐标。第三，配套仓库 `code/storage_sim.py` 中的 Python 代码为剥离底层电气细节、精确演示磁盘延迟调度、阵列校验重构与闪存转换层垃圾回收的教学示意模型。本小节按四步脉络递进展开，整体逻辑结构如下图所示。

![本小节的逻辑结构导图。围绕毫秒级机械定位与非原地块擦除两类物理约束如何转化为高性能高可靠持久存储这一核心命题，依次剖析机械硬盘三段延迟与电梯调度、冗余阵列小写惩罚与纠删码网络存储、NAND 闪存多电平页块约束与三级并行架构，以及闪存转换层写放大、分区命名空间解耦与软判决纠错机制。](fig/roadmap.svg){width=94%}

全节第一部分将剖析机械硬盘的温彻斯特盘片几何与三段访问延迟模型，定量揭示顺序大流吞吐与随机 `4 KiB` 小块访问相差逾六百倍的物理根源，介绍单向循环电梯磁道调度算法，并阐述磁带与光盘在离线零静态功耗冷归档层的生态位。

第二部分将视野扩展至多盘冗余阵列与跨机存储网络，对比条带化、镜像与分布式奇偶校验阵列的读写代价，推导 RAID 5 单块小写触发四次物理盘 I/O 的“读改写”惩罚，介绍双校验 RAID 6 与广义里德-所罗门纠删码，并厘清直连存储、存储区域网络（含远程非易失内存规范 NVMe-oF）与网络附加存储的分层边界。

第三部分将深入半导体闪存底层，阐明浮栅与电荷陷阱晶体管的量子隧穿编程擦除机理，分析单单元比特数从单层（SLC）增至三层（TLC）与四层（QLC）时阈值电压窗口收窄的代价，确立“页读写、块擦除、禁原地覆写”核心铁律，并拆解现代 NVMe 固态硬盘的多通道、多裸片、多平面三级并行架构。

第四部分将聚焦控制器固件中的闪存转换层（FTL），结合模拟代码追踪页级映射、异地更新、贪心垃圾回收与写放大系数（WAF）的定量关系，阐明预留空间、磨损均衡与主机 `TRIM` 协同机理，探讨消除双重写放大的分区命名空间（ZNS）研究前沿，最后剖析擦写磨损、读干扰、电荷泄漏三大退化源与低密度奇偶校验码（LDPC）分层纠错机制。

读完本小节，读者应当能够运用三段延迟公式核算机械硬盘随机每秒输入输出操作数（input/output operations per second，简称 IOPS）与顺序带宽的鸿沟，说明电梯调度与磁带归档原理；能够推导 RAID 5 小写四次物理 I/O 惩罚与异或重建过程，对比纠删码与多副本的空间和修复带宽权衡，区分 DAS、SAN 与 NAS；能够解释闪存多电平电压窗口收窄规律、页块不对称约束与固态硬盘三级并行结构；能够计算 FTL 垃圾回收写放大，阐述 `TRIM` 与 ZNS 降写放大的机理，并概括闪存三大物理误码源与 LDPC 软判决纠错流程（正文末尾附有简明参考解答，供学完对照自检）。

## 磁记录机械硬盘、磁道调度与冷归档介质

自 1956 年 IBM 研制首台商用磁盘 RAMAC 305 及 1973 年确立磁头悬浮于密封盘面纳米气垫之上的温彻斯特（Winchester）架构以来，机械硬盘（hard disk drive，简称 HDD）长期充当海量持久数据的主力载体[^ibm-hdd]。在现代 3.5 英寸充氦企业盘内部，主轴电机带动约 `10` 张双面涂覆铁磁薄膜的盘片（platter）以每分钟 `7200` 转（revolutions per minute，简称 RPM）恒速旋转，依托垂直磁记录（PMR）或热辅助磁记录（HAMR）工艺将单盘容量推升至 `20 TB` 至 `30 TB`。

[^ibm-hdd]: 温彻斯特密封悬浮磁头架构在 IBM 3340 项目中确立，配合巨磁阻与隧道磁阻读磁头演进，支撑磁盘面密度提升了逾七个数量级。

如后文配图左栏所示，单张盘面划分为数十万条同心圆磁道（track），每条磁道沿圆周切分为固定长度的扇区（sector，从传统 `512 B` 演进至现代高级格式化 `4 KiB` 物理扇区）；各盘面同半径磁道在空间围成柱面（cylinder），梳状磁头臂（actuator arm）由音圈电机牵引沿径向同步摆动，一次定位即可对齐同一柱面。由于外圈周长更大，现代磁盘采用分区位记录（zoned bit recording，简称 ZBR）在外圈排布更多扇区，恒定角速度下外圈线速度与持续传输带宽约为内圈的 $1.8$ 倍。

音圈摆臂与主轴旋转两重机械运动，决定了单次磁盘物理 I/O 耗时 $T_{\text{I/O}}$ 由三段串行延迟相加构成

$$
T_{\text{I/O}} = T_{\text{seek}} + T_{\text{rot}} + T_{\text{xfer}}, \qquad T_{\text{rot}} = \frac{1}{2} \times \frac{60\ \text{s}}{\text{RPM}} \times 1000 = \frac{30000}{\text{RPM}}\ \text{ms}
$$

其中寻道时间 $T_{\text{seek}}$ 是磁臂跨柱面移动并稳定在目标磁道上的耗时，`7200 RPM` 企业盘随机平均寻道约 `8.5 ms`；旋转等待 $T_{\text{rot}}$ 是盘片将目标起始扇区转至磁头正下方的期望半圈耗时，在 `7200 RPM`（单圈 `8.3333 ms`）下约为 `4.1667 ms`；扇区传输时间 $T_{\text{xfer}}$ 则是请求字节数除以磁道连续传输率（外圈约 `200 MiB/s`）。机械盘几何、三段延迟鸿沟与电梯调度轨迹如下图所示。

![温彻斯特盘片几何三段延迟鸿沟、C-SCAN 电梯磁道调度与温冷归档介质分层图。左栏展示旋转盘片同心磁道与音圈磁臂，定量对比随机 4 KiB 访问与顺序 64 MiB 传输逾六百倍的带宽落差；右栏展示单向循环扫描消除边缘饥饿的轨迹，以及企业级 HDD 与离线磁带光盘的功耗寿命分层。](fig/hdd_latency_cscan.svg){width=94%}

配套仓库 `code/storage_sim.py` 中的 `hdd_io_metrics` 定量核算了随机小块与顺序大流的性能反差。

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

在 `7200 RPM`、寻道 `8.5 ms`、连续传输 `200 MiB/s` 条件下，随机读取 `4 KiB` 时真正传输耗时仅 `0.0195 ms`，定位开销却占去 `12.6667 ms`（逾总耗时 `12.6862 ms` 的 $99.8\%$），导致随机吞吐仅 `78.83 IOPS`、有效带宽仅 `0.3079 MiB/s`。相比之下，顺序读取 `64 MiB` 分片只需开头定位一次，随后连续传输 `320.0 ms`，有效带宽达 `192.3848 MiB/s`，高出随机小块 `624.8` 倍！这也解释了为何文件系统连续盘区分配与数据库顺序追加预写日志（WAL，第 4.1 节）对机械盘性能至关重要。

面对并发积压的跨柱面请求，先来先服务（FCFS）会令磁臂剧烈往返空跑；最短寻道时间优先（SSTF）虽贪心就近服务，却易将磁头困在热点区并饿死盘面内外边缘磁道。借鉴电梯运行逻辑，扫描算法（SCAN）令磁头单向推进服务沿途请求、触边后再反向折回；单向循环扫描（circular SCAN，简称 C-SCAN）及融合旋转角感知的磁盘原生命令队列（NCQ）则进一步消除往返不均，规定磁头仅沿磁道号递增方向服务请求，触达最大磁道后快速无服务归零继续同向扫描，使各柱面获得公平响应上界。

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

在 `code/test.py` 中，磁头自 `50` 号磁道处理 `[180, 30, 115, 10, 150]`，FCFS 往返跨越 `610` 轨，而 `cscan_schedule` 按 `[115, 150, 180, 10, 30]` 单向循环服务，含触底归零行程在内仅跨 `378` 轨。在机械硬盘之下，大型数据中心还利用线性磁带开放协议（Linear Tape-Open，简称 LTO）磁带库与蓝光光盘库（optical disc）承载冷归档数据。LTO 磁带单盒原生容量达 `18` 至 `36 TB`、流式吞吐达 `400 MB/s`，蓝光光盘则具备一次写入多次读取（WORM）物理防篡改特性；尽管机械手装带卷绕随机定位长达数十秒，但它们在架静置时**静态功耗严格为零**、每 TB 介质成本极低、离线气隙可免疫在线勒索攻击且搁置寿命达 `30` 至 `50` 年，稳居温冷分层存储的塔基。

## 冗余磁盘阵列、纠删码与存储网络架构

在挂载数万块磁盘的集群中，单盘损坏属于每日必发的常态事件。1988 年帕特森（David Patterson）等人提出冗余独立磁盘阵列（Redundant Array of Independent Disks，简称 RAID）[^patterson-raid]，通过跨盘条带化聚合多盘并发带宽，同时依靠受控冗余在线容忍磁盘物理失效。

[^patterson-raid]: 见 David A. Patterson、Garth Gibson 与 Randy H. Katz 于 1988 年发表在 ACM SIGMOD 的奠基论文《A Case for Redundant Arrays of Independent Disks (RAID)》。

常见 RAID 级别体现了吞吐、空间与容错的经典权衡。**RAID 0** 将地址空间按固定条带单元交错铺在 $N$ 块盘上，空间利用率 $100\%$、读写带宽放大 $N$ 倍，但无任何冗余，任一盘损坏即全盘丢数据。**RAID 1** 采用全量双盘镜像（常与条带化组合为 **RAID 10**），主副盘可并发分担读取、写入则须双盘同步落盘，容许每对镜像损坏一盘，代价是空间利用率恒为 $50\%$。奇偶校验阵列则将同条带的 $N-1$ 个数据块按位异或生成 `1` 个校验块 $P = D_0 \oplus D_1 \oplus \cdots \oplus D_{N-2}$，空间利用率升至 $\frac{N-1}{N}$；任一单盘损坏时，将其余 $N-1$ 块幸存数据异或即可无损还原。**RAID 4** 把所有校验块集中放在专用校验盘上，导致并发更新争抢同一校验盘；如后文配图左栏所示，**RAID 5** 将各条带校验块 `P0, P1, P2` 轮转散列至全部成员盘，消除了单一校验盘写热点。

![RAID 5 分布式校验与小写四次 I/O 惩罚、里德-所罗门纠删码及存储网络分层图。左栏展示 4 盘 RAID 5 校验块轮转布局以及单块小写触发两次预读与两次回写的闭环；右栏展示 `(k+m)` 纠删码矩阵容错与 DAS、SAN（含 NVMe-oF）及 NAS 三类存储拓扑的软件栈边界。](fig/raid_ec_san.svg){width=94%}

尽管消除了校验盘瓶颈，RAID 5 在处理未凑满整行条带的随机小写时仍面临沉重的**小写惩罚**（small-write penalty）。当仅把旧块 $D_0$ 改为新块 $D'_0$ 时，控制器利用异或自反律执行增量“读改写”（read-modify-write）计算新校验 $P'_0 = P_0 \oplus D_0 \oplus D'_0$，必须先发起 **`2` 次物理读**取出 $D_0$ 与 $P_0$，算完后再发起 **`2` 次物理写**落盘 $D'_0$ 与 $P'_0$，即 **`1` 次逻辑小写膨胀为 `4` 次物理盘 I/O**！唯有凑齐整行发起满条带写（full-stripe write）或借带电容保护的阵列写缓存合并写入，才能省去两次预读。配套代码演示了该四步闭环与单盘异或重建。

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

当单盘容量增至 `20 TB` 以上时，单盘故障后的全盘扫描重建耗时十余小时，极易在读取上百 TB 幸存扇区途中遭遇不可恢复读错误（unrecoverable read error，简称 URE）或第二块盘并发损坏而导致 RAID 5 重建崩溃。为此 **RAID 6** 引入伽罗瓦域第二校验块 $Q$ 以容忍任意双盘同时失效（小写升至 `6` 次物理 I/O）。在跨机架分布式存储（第 4.3.6 节与第 9.1.8 节）中，这一机制进一步推广为 $(k+m)$ **里德-所罗门纠删码**（Reed-Solomon erasure coding，简称 RS 码）[^reed-solomon-1960]，将对象切为 $k$ 个数据块并编码出 $m$ 个校验块分散存放，任意损毁不超过 $m$ 块皆可由任选 $k$ 块线性重构。例如 $(8+3)$ RS 码可容忍 `3` 节点同时失效，空间开销仅 $37.5\%$（总空间 $1.375$ 倍），远低于三副本 $200\%$ 的额外空间开销，折中代价则是编解码算力及修复单块时须跨网拉取 $k$ 个幸存块的修复带宽放大。

[^reed-solomon-1960]: 里德-所罗门码由 Irving S. Reed 与 Gustave Solomon 于 1960 年提出，是现代光存储与百 PB 级分布式存储系统的核心编码容错工具。

按文件系统所处边界与传输语义，外存连接拓扑分为上图右下栏所示三层。第一层是直连存储（Direct-Attached Storage，简称 DAS），硬盘经 SATA、SAS 或高速 PCIe 总线（第 3.5 节）直挂本机，延迟最低但容量锁死单机。第二层是存储区域网络（Storage Area Network，简称 SAN），经光纤通道（FC）、iSCSI 或现代基于 RDMA 高速网络的**远程非易失内存主机控制器接口规范**（NVMe over Fabrics，简称 NVMe-oF）向计算节点导出**远程裸块设备接口**，文件系统仍运行在主机侧，其中 NVMe-oF 将跨网块访问附加延迟压至 `10` 微秒级，实现了高性能存算解耦池化。第三层是网络附加存储（Network-Attached Storage，简称 NAS），文件系统运行在存储服务器端，经以太网导出 NFS 或 SMB 等**文件目录级协议**，便于多计算节点直接共享同一文件命名空间。

## NAND 闪存物理机理与固态硬盘并行架构

要将持久随机访存从毫秒推进至微秒量级，必须摒弃活动机械部件，转向纯半导体非易失存储。1987 年东芝舛冈富士雄团队发明 NAND 型闪存（NAND flash memory）[^masuoka-nand]，把多只存储晶体管串联在位线与源极线之间以消减金属接触孔面积。现代固态硬盘（solid-state drive，简称 SSD）的基本存储单元包括早期多晶硅**浮栅晶体管**（floating-gate transistor，简称 FG）与当今百层至两百余层三维堆叠闪存（3D NAND）主流采用的氮化硅**电荷陷阱晶体管**（charge-trap transistor，简称 CT）。两类器件均在控制栅与半导体沟道之间夹入被上下绝缘氧化层严密包围的电荷捕获层；断电后被绝缘势垒囚禁的电子仍可留存数年，由此实现非易失记忆。

[^masuoka-nand]: 见 Fujio Masuoka 等人于 1987 年在 IEEE IEDM 发表的奠基论文《New Ultra High Density EPROM and Flash EEPROM with NAND Structured Cell》。

向捕获层注入或抽离电子依靠量子**福勒-诺德海姆隧穿效应**（Fowler-Nordheim tunneling）。执行写入（专称**编程**，program）时，控制栅施加约 `16` 至 `20 V` 正高压脉冲将沟道电子拉穿薄隧穿氧化层注入捕获层，负电荷屏蔽栅极电场使导通**阈值电压** $V_{\text{th}}$ 抬高（代表已编程态，如单比特逻辑 `0`）。执行**擦除**（erase）时，控制栅接地、衬底阱施加约 `20 V` 反向高压把电子抽回衬底，使 $V_{\text{th}}$ 退回低电平（空白已擦除态，逻辑 `1`）。执行读取（read）时，目标字线施加参考读电压 $V_{\text{ref}}$、同串其余未选中字线施加无条件导通高压 $V_{\text{pass}}$，感测位线电流通断即可判读目标单元的 $V_{\text{th}}$ 区间。

为提升存储密度，工程师在有限总电压摆幅（约 `4` 至 `6 V`）内精细划分出 $2^b$ 个离散阈值电压态，令单单元存放 $b$ 个比特。单层单元（single-level cell，简称 SLC）存 `1` 比特（`2` 态），电压裕度宽，页读约 `25` 微秒（$\mu\text{s}$），耐受约 `50000` 至 `100000` 次编程擦除周期（program/erase cycle，简称 P/E 周期）；多层单元（multi-level cell，简称 MLC）存 `2` 比特（`4` 态），寿命约数千至一万次 P/E；当今主力**三层单元**（triple-level cell，简称 TLC）存 `3` 比特（**`8` 态**），页读升至 `40` 至 `70` 微秒、页编程约 `400` 至 `800` 微秒，寿命降至约 `1000` 至 `3000` 次 P/E；高密**四层单元**（quad-level cell，简称 QLC）存 `4` 比特（**`16` 态**），相邻状态保护窗缩至两三百毫伏，编程须用数十步微幅增量步进脉冲（ISPP）边写边验，读取须多次切换参考电压比较，编程耗时逾毫秒且寿命降至数百至千余次 P/E（商用 TLC/QLC 盘常划出部分区块模拟高速 SLC 缓存吸收突发写）。多电平窗口、页块粒度与固态硬盘并行架构如下图所示。

![NAND 闪存多电平阈值电压窗与页块约束及 NVMe 固态硬盘三级并行架构图。左栏对比 SLC 与 TLC 阈值电压窗口密度寿命权衡，标出按页读写、按整块擦除且禁止原地覆写的物理铁律；右栏展示前端 NVMe 多队列控制器、板载 DRAM 缓存与后端多通道、多裸片、多平面三级交错并发拓扑。](fig/nand_ssd_arch.svg){width=94%}

阵列电路决定了闪存核心的**读写擦粒度不对称与禁止原地覆写铁律**。如上图左下栏所示，同一水平字线控制的一排单元组成**闪存页**（page），页是读与编程的最小物理粒度，数据区通常为 `4` 至 `16 KiB`，尾部附带对主机隐藏的数百字节**带外区**（out-of-band，简称 OOB，存放纠错码与反向逻辑页号）。共享同一衬底 P 阱的 `128` 至 `512` 个页组成数兆字节的**闪存块**（block）。因擦除高压直接加在整块共享衬底阱上，**擦除必须以整个闪存块为最小原子粒度**（耗时 `2` 至 `5 ms`）；且已注入电荷的编程页无法靠单向补注电子精确退回低阈值态，故**擦除回全 `1` 态前严禁原地覆盖写**（no in-place overwrite），一切数据修改必须**异地更新**（out-of-place update）写入另一空闲页并作废旧页。

尽管单次 TLC 页读取需数十微秒、页编程需数百微秒，现代企业级 PCIe 5.0 固态硬盘依然能够交付 `14 GiB/s` 顺序吞吐与逾两百万随机读 IOPS，核心秘诀在于上图右栏所示的**深队列无锁前端与三级硬件并发后端**。在主机接口前端，专为半导体非易失存储定制的**非易失内存主机控制器接口规范**（Non-Volatile Memory Express，简称 NVMe）彻底取代了早期面向旋转磁盘的单队列高锁争用 AHCI/SATA 协议，直接通过 PCIe 高速串行链路（第 3.5 节）允许每颗 CPU 核心绑定各自独立的提交队列与完成队列（最高支持六万余对队列、每队列六万余深度的内存映射门铃并发触发，消除了多核共享单个 I/O 锁的软件扩展瓶颈）。在盘体中枢，一颗集成多颗嵌入式核心的 **SSD 控制器芯片**统筹队列直接内存访问（DMA）仲裁、闪存转换层固件执行、硬件 AES 透明数据加密以及纠错编解码流水线，并外挂数吉字节高速**板载 DRAM** 用于常驻高频地址映射表与聚合并发写缓冲（部分低成本消费级无 DRAM 固态盘则借用主机内存缓冲机制 Host Memory Buffer，简称 HMB，经 PCIe 按需访问一小块主机内存缓存热映射项；企业级固态盘还在电路板上焊有一排大容量钽电容或超级电容组成**掉电保护电路** power-loss protection，简称 PLP，确保机房意外断电瞬间依靠电容残余电能将板载 DRAM 中的脏写缓冲与映射表完整持久化刷入闪存，杜绝元数据撕裂损坏）。在盘体后端，控制器引出 `8` 至 `16` 条拥有独立数据总线的**闪存通道**（channel），每条通道并联挂载多颗闪存封装**裸片**（die）以流水交错方式重叠漫长的内部阵列感测与高压编程脉冲，每颗裸片内部又进一步切分为 `2` 至 `4` 个配备独立页寄存器的**平面**（plane）同步执行跨平面并发页读写与块擦除，依靠“通道、裸片、平面”数百路物理空间并行彻底掩盖了单颗闪存单元数十至数百微秒的个体访问延迟。

## 闪存转换层、系统研究前沿与闪存可靠性

为让期望“任意 LBA 原地覆写”的传统文件系统（第 4.1 节）无缝运行在禁止原地覆写的闪存之上，SSD 控制器固件内嵌了关键的动态间接寻址层，即**闪存转换层**（Flash Translation Layer，简称 FTL），统筹地址映射、垃圾回收与磨损均衡。

在**地址映射**上，粗粒度纯块级映射虽省内存，但单页小写迫使同块数百页整块搬移；现代 SSD 主体采用**页级映射**（page-level mapping），用逻辑至物理页映射表（`L2P` 表）把任意 `LBA` 指向任意物理块页。覆写某 `LBA` 时，FTL 直接在当前活跃空闲页顺序追加新数据、改写 `L2P[LBA]` 指针并将旧物理页标为**失效**（invalid）。页级映射的主要代价是表体积大，按 `4 KiB` 页计，`4 TiB` 盘含 $2^{30}$ 页、每项 `4 B` 即占 **`4 GiB` 板载 DRAM**（约 `1000` 比 `1` 配比）。为此混合映射与按需页级映射（DFTL）[^gupta-dftl]将全表存于闪存，仅在片上小内存中像 TLB 一样缓存热点映射项。FTL 垃圾回收写放大、ZNS 分区接口与 LDPC 纠错如下图所示。

[^gupta-dftl]: 见 Aayush Gupta、Youngjae Kim 与 Bhuvan Urgaonkar 于 2009 年在 ACM ASPLOS 发表的论文《DFTL, A Flash Translation Layer Employing Demand-based Selective Caching of Page-level Address Mappings》。

![页级 FTL 异地更新与垃圾回收写放大、ZNS 分区接口解耦及闪存退化 LDPC 纠错图。左栏追踪覆写产生失效页、贪心挑选最少有效页脏块搬移擦除引发写放大，以及主机 TRIM 免除死页搬移的闭环；右栏对比传统块接口双重写放大与 NVMe ZNS 分区顺序追加写，并展示三大物理误码源与 LDPC 软硬判决分层译码。](fig/ftl_zns_reliability.svg){width=94%}

异地更新不断消耗空闲块并在旧块内留下新旧混杂的**有效页**（valid）与**失效页**。当空闲块跌破阈值时，FTL 启动**垃圾回收**（garbage collection，简称 GC），贪心策略（greedy policy）优先挑选**残存有效页最少**的已写满脏块（victim block），将其残存的 $v$ 个有效页读出并抄写至周转空闲块，更新 `L2P` 表后对原脏块执行整块擦除。内部有效页搬移带来了额外物理闪存写入，用**写放大系数**（write amplification factor，简称 WAF）度量

$$
\text{WAF} = \frac{\text{写入闪存介质的物理总字节数（主机写入 + GC 搬移写入）}}{\text{主机下发的逻辑写入总字节数}} \ge 1.0
$$

整块顺序覆写时旧页全失效（$v = 0$），$\text{WAF} = 1.0$；随机小写稳态下，回收含 $P$ 页的脏块若平均搬移 $v$ 页才净腾出 $P - v$ 个可用页，则 $\text{WAF} \approx \frac{P}{P - v}$（如 $v = 0.5 P$ 时 $\text{WAF} = 2.0$，折损一半写带宽与寿命）。为压低 $\text{WAF}$，硬件侧预留 $7\%$ 至 $28\%$ 隐藏**预留空间**（over-provisioning，简称 OP）供失效页充分沉淀；软件侧则在文件系统删文件时下发 SATA **`TRIM`**（或 NVMe **`Deallocate`**）命令，通知 FTL 当场标死废弃物理页，避免 GC 反复冤枉搬移已删文件的死数据。配套代码 `SimpleFTL` 演示了该闭环。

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

在 `code/test.py` 的 `32` 页（`8` 块乘 `4` 页）模拟实验中，先写 `24` 页再删 `10` 页并对活跃 `14` 页随机覆写 `96` 次，未发 `TRIM` 时死页被徒劳搬移 `95` 页、`WAF` 高达 `1.7917`，删文件时调用 `trim_lba` 则使搬移骤降至 `11` 页、`WAF` 降至 **`1.0917`**。此外，FTL 借助**磨损均衡**（wear leveling）防止局部块过早报废，动态磨损均衡优先把热写导向低擦除计数年轻块，静态磨损均衡则定期把长期盘踞年轻块的静态冷数据迁往高擦除老年块，使全盘擦写寿命均匀消耗。

在系统研究前沿，传统黑盒 FTL 与上层键值引擎（如基于日志结构合并树 LSM-tree 的 RocksDB）或日志结构文件系统（如 F2FS）叠加时，会诱发严峻的**“日志叠日志”双重写放大困境**（log-on-log write amplification）。上层软件原本已在主机端把随机修改转换为顺序追加写并在后台做归并压缩，但当多条存活周期截然不同的应用追加流并发穿过狭窄的传统 LBA 块接口落入黑盒 FTL 时，缺乏上层语义的 FTL 会把短命预写日志与长命底层归并表混杂装填进同一个物理擦除块，待短命数据迅速失效后又迫使设备端后台 GC 再度搬移同块长命数据，叠加出第二重写放大、毫秒级 GC 停顿尾延迟尖峰以及数 GiB 昂贵的板载 DRAM 消耗。为此 NVMe 2.0 标准正式确立了**分区命名空间**（Zoned Namespaces，简称 ZNS）接口[^bjorling-zns]，将整盘逻辑空间划分为若干与跨通道物理擦除超块（superblock）严格对齐的大容量**分区**（zone，如每区 `1 GiB`），硬件强制规定每个分区内**仅允许沿写指针单向顺序追加写入**，禁止分区内随机覆写，且完全交由主机软件按数据淘汰生命周期分组写入并显式下发分区重置（zone reset）命令一次性整区擦除回收。这一软硬件职责重构不仅使设备端写放大严格收敛至理论下界 $1.0$、彻底根除了设备被动 GC 引发的尾延迟抖动，还因为分区内逻辑页与物理页呈线性顺序偏移对应，仅需维护极小的粗粒度分区映射表即可省去传统固态盘上数 GiB 的板载 DRAM！与之呼应的系统探索还包括将物理通道与裸片并行几何直接交由操作系统内核主机端软件定义 FTL 调度的开放通道固态盘（Open-Channel SSD）、允许应用为写入请求附加冷热流标识符的多流固态盘（Multi-Stream SSD），以及将表扫描过滤、解压缩与向量初筛算子直接下推至 SSD 多核控制器内近数据执行以节省 PCIe 互连带宽的**计算存储**（Computational Storage，第 3.4.3 节）。

[^bjorling-zns]: 见 Matias Bjørling 等人于 2021 年在 USENIX FAST 发表的《ZNS, Avoiding the Block Interface Tax for Flash-based SSDs》。

在**闪存可靠性**维度，高密 TLC/QLC 面临三大物理误码源。一是 **P/E 擦写氧化层损伤**，高压隧穿累积晶格缺陷陷阱使晚期原始误码率陡增；二是**读干扰**（read disturb），同块未选中字线经数十万次 $V_{\text{pass}}$ 导通弱电场寄生隧穿导致阈值电压 $V_{\text{th}}$ 缓慢右移，需 FTL 监控读计数及时整块重搬刷新；三是**保持期电荷泄漏**（retention loss），长期断电静置（高温加剧热逃逸）令捕获电子流失、高态 $V_{\text{th}}$ 左移。针对交叠误码，现代控制器以**低密度奇偶校验码**（low-density parity-check code，简称 LDPC，第 9.1.8 节）取代传统硬判决 BCH 码[^cai-flash-err]，先用默认参考电压单次快读执行数微秒**硬判决译码**；仅当硬判决失败时才转入**软判决深纠**，在电压谷底附近微调参考电压重读数次，提取每个比特的对数似然比（LLR）概率置信度经迭代消息传递恢复劣化页，兼顾常态低延迟与企业级数据寿命。

[^cai-flash-err]: 详见 Yu Cai、Saugata Ghose、Erich F. Haratsch、Yixin Luo 与 Onur Mutlu 于 2017 年发表在《Proceedings of the IEEE》的权威综述《Error Characterization, Mitigation, and Recovery in Flash-Memory-Based Solid-State Drives》。

## 本节核心问题参考解答

关于机械盘三段延迟模型、随机与顺序性能鸿沟及电梯调度与冷归档原理。单次机械盘延迟为寻道 $T_{\text{seek}}$、半圈旋转等待 $T_{\text{rot}} = \frac{30000}{\text{RPM}}\ \text{ms}$ 与扇区传输 $T_{\text{xfer}}$ 之和。在 `7200 RPM`、寻道 `8.5 ms`、连续传输 `200 MiB/s` 下，随机 `4 KiB` 每次定位耗 `12.67 ms`，吞吐仅约 `79 IOPS`（`0.31 MiB/s`）；顺序 `64 MiB` 将单次定位摊薄于 `320 ms` 传输，带宽逾 `192 MiB/s`（相差逾六百倍）。C-SCAN 单向递增扫描并触边快速归零，兼顾短寻道与边缘磁道公平性；磁带与光盘定位虽需数十秒，但凭离线零静态功耗、低成本与数十年寿命承载冷归档。

关于 RAID 5 小写惩罚、纠删码权衡及 DAS、SAN 与 NAS 边界。RAID 5 将异或校验块轮转分布于各盘并凭幸存块异或恢复单盘故障；单块小写 $D_0 \to D'_0$ 按 $P'_0 = P_0 \oplus D_0 \oplus D'_0$ 须先 `2` 读（旧数据与旧校验）再 `2` 写（新数据与新校验），放大为 `4` 次物理 I/O。为防大容量盘重建遭遇不可恢复读错误，RAID 6 用双校验容双盘失效，分布式系统推广为 $(k+m)$ 里德-所罗门纠删码，如 $(8+3)$ 以 $37.5\%$ 冗余容 `3` 节点失效（远省于三副本 $200\%$ 开销），代价是编解码计算与单块修复须跨网读 $k$ 块。DAS 经本地总线直挂；SAN（含十微秒级 RDMA NVMe-oF）跨网导出远程裸块而文件系统在主机侧；NAS 在存储端运行文件系统并导出 NFS/SMB 文件协议。

关于闪存多电平电压窗、读写擦不对称与固态硬盘三级并行架构。浮栅与电荷陷阱单元靠高压量子隧穿注入电子编程（抬高 $V_{\text{th}}$）或抽离电子擦除（降低 $V_{\text{th}}$）。从 SLC（`2` 态）到 TLC（`8` 态）与 QLC（`16` 态），有限电压窗内保护裕度急剧收窄，读写变慢且 P/E 寿命从数万次降至数百至数千次。物理上读写按页（`4` 至 `16 KiB`）、擦除因共享衬底阱必须按整块（数百页、数毫秒）且擦除前严禁原地覆写。现代 NVMe SSD 靠多核无锁深队列控制器、带掉电保护的板载 DRAM 与“通道、裸片、平面”三级数百路硬件并发掩盖单元延迟。

关于 FTL 垃圾回收写放大、`TRIM` 与 ZNS 解耦及闪存退化与 LDPC 纠错。FTL 用页级映射把覆写转为异地追加并标死旧页；GC 挑有效页最少的脏块抄走残存有效页后整块擦除，内部搬移导致写放大 $\text{WAF} > 1$。预留空间（OP）与删文件时下发 `TRIM` 可提前标死废页免除无效搬移，动静态磨损均衡摊平全盘擦写。NVMe ZNS 导出对齐擦除块的纯顺序追加分区由主机按生命周期分流重置，消除了双重写放大与大页表 DRAM。针对 P/E 氧化层损伤、同块读干扰（$V_{\text{th}}$ 右移）与静置电荷泄漏（$V_{\text{th}}$ 左移），LDPC 纠错常态单次采样硬判决快读，失败时微调电压多次采样提取软置信度迭代恢复。

## 参考来源

- Remzi H. Arpaci-Dusseau, Andrea C. Arpaci-Dusseau，《Operating Systems, Three Easy Pieces》，Arpaci-Dusseau Books 出版，2018 年（对应威斯康星大学麦迪逊分校公开课程 CS 537，持久存储篇关于机械硬盘几何调度、RAID 级别小写惩罚与闪存固态硬盘 FTL 垃圾回收的经典教材来源）。
- David A. Patterson, John L. Hennessy，《Computer Organization and Design, RISC-V Edition》（第 2 版，中译本《计算机组成与设计》），Morgan Kaufmann 出版，2020 年（存储层次、闪存技术与磁盘阵列容错基础来源）。
- David A. Patterson, Garth Gibson, Randy H. Katz，《A Case for Redundant Arrays of Independent Disks (RAID)》，发表于《ACM SIGMOD International Conference on Management of Data》，1988 年（RAID 体系结构与奇偶校验容错奠基论文）。
- Aayush Gupta, Youngjae Kim, Bhuvan Urgaonkar，《DFTL, A Flash Translation Layer Employing Demand-based Selective Caching of Page-level Address Mappings》，发表于《ACM ASPLOS》，2009 年（按需页级映射闪存转换层经典论文）。
- Yu Cai, Saugata Ghose, Erich F. Haratsch, Yixin Luo, Onur Mutlu，《Error Characterization, Mitigation, and Recovery in Flash-Memory-Based Solid-State Drives》，发表于《Proceedings of the IEEE》第 105 卷第 9 期，2017 年（对应苏黎世联邦理工学院公开课程计算机体系结构闪存专题，闪存物理退化与 LDPC 软硬判决纠错核心综述）。
- Matias Bjørling, Abutalib Aghayev, Hans Holmberg, Aravind Ramesh, Damien Le Moal, Gregory R. Ganger, George Amvrosiadis，《ZNS, Avoiding the Block Interface Tax for Flash-based SSDs》，发表于《USENIX Conference on File and Storage Technologies (FAST)》，2021 年（分区命名空间消除双重写放大与设备 DRAM 开销的代表论文）。
