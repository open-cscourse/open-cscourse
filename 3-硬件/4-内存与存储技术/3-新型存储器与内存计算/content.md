# 新型存储器与内存计算

在现代通用计算节点中，将 64 比特操作数从片外第五代双倍数据速率同步动态随机存取存储器（double data rate fifth-generation synchronous dynamic random-access memory，简称 DDR5 DRAM，按时钟双沿同步传输数据的第五代主存芯片）经主板通道搬入中央处理器（central processing unit，简称 CPU）寄存器，约消耗 6.4 至 12.8 纳焦（$\text{nJ}$）能量，整条 64 字节缓存行搬运更达 50 至 100 $\text{nJ}$；而在先进制程片上算术单元内执行一次 64 位浮点融合乘加仅耗能 1 至 2 皮焦（$\text{pJ}$），32 位整数加法低至 0.1 $\text{pJ}$。搬运操作数的能耗高出算术运算本身百倍以上，逾六成系统总功耗消磨在跨越片外引脚的数据往返途中，构成制约吞吐与能效的“内存墙”（memory wall，处理器算力增速长期快于主存带宽与延迟演进所造成的访存瓶颈）[^343-wulf-memwall]。与此同时，传统存储介质正逼近微缩极限。第 3.4.1 节的单晶体管单电容 DRAM 因微小电容漏电，每 32 至 64 毫秒必须全片刷新，十纳米级节点深宽比受阻且刷新功耗高企；第 3.4.2 节的与非型闪存（not-and flash memory，简称 NAND 闪存）虽具太字节级非易失容量，却受制于块擦除机理与数十微秒读延迟，无法挂载于内存总线响应字节级 `load` 与 `store` 指令。面对容量鸿沟与搬运能耗倒挂，现代体系结构一面引入字节可寻址新型非易失介质与高速池化互连重构容量层次，一面将计算下沉至存储阵列内部或近旁逻辑层以就地消解数据搬运。

[^343-wulf-memwall]: “内存墙”概念由 William A. Wulf 与 Sally A. McKee 于 1995 年在《Hitting the Memory Wall, Implications of the Obvious》中提出，揭示了片外主存带宽与延迟演进滞后对系统吞吐的刚性制约。

## 非易失存储单元阻态机理与异构混合主存

新型非易失存储器（non-volatile memory，简称 NVM，无需供电刷新即可长久保存数据且支持字节级随机寻址的固态存储介质）摆脱了易漏电的电荷束缚机制，改用原子晶格排列相态、铁磁电子自旋取向或氧化物导电通道通断等稳定物理阻态编码二进制位，将读延迟推进至数十至百余纳秒，三类代表单元的阻态机理如下图所示。

![相变、自旋磁阻与阻变存储单元分别依托硫系晶态切换、磁隧道结自旋翻转与导电细丝通断实现字节级非易失存储，高密度器件伴随读写不对称与有限写耐久约束。](fig/nvm_cells.svg){width=92%}

第一类高密度主存扩展器件是相变存储器（phase-change memory，简称 PCM，利用硫系化合物晶态与非晶态间巨大电阻差存数的非易失器件）[^343-lee-pcm]，介质多为锗锑碲合金（$\text{Ge}_2\text{Sb}_2\text{Te}_5$，简称 GST），靠底部加热电极注入焦耳热脉冲可逆切换相态。复位写 0（Reset）施加短促大电流将局部加热至 600 摄氏度熔点以上再骤冷淬火，冻结为高阻无序“非晶态”（amorphous state）；置位写 1（Set）施加百余纳秒中等电流在结晶温区退火，重排为低阻有序“晶态”（crystalline state）。两态电阻比跨越 $10^2$ 至 $10^4$ 倍，可通过部分结晶实现单单元多比特存储，曾大规模商用的三维交叉点存储器（3D XPoint，如 Intel Optane）即基于此类硫系相变介质。

[^343-lee-pcm]: 相变存储器作为可扩展主存架构的奠基研究详见 Benjamin C. Lee、Engin Ipek、Onur Mutlu 与 Doug Burger 于 2009 年在 ISCA 发表的《Architecting Phase Change Memory as a Scalable DRAM Alternative》。

第二类高速高耐久器件是磁阻随机存取存储器（magnetoresistive random-access memory，简称 MRAM，靠铁磁薄膜磁化方向调控隧穿电阻的磁性存储器）。核心磁隧道结（magnetic tunnel junction，简称 MTJ，一纳米氧化镁绝缘势垒层夹在固定磁化参考层与可翻转自由层之间的纳米结构）在两层磁化平行时呈低隧穿电阻，反平行时呈高阻。自旋转移矩磁阻存储器（spin-transfer torque MRAM，简称 STT-MRAM）令自旋极化电流穿过势垒层翻转自由层；自旋轨道矩磁阻存储器（spin-orbit torque MRAM，简称 SOT-MRAM）增设重金属底线构筑三端读写分离通路，免除势垒层大电流老化，实现数纳秒读写与逾 $10^{12}$ 次写耐久，适合替代高静态漏电的片上静态随机存取存储器（static random-access memory，简称 SRAM，六晶体管双稳态锁存高速易失缓存）。

第三类交叉点器件包括阻变随机存取存储器（resistive random-access memory，简称 ReRAM，靠氧化物内氧空位导电细丝贯通与熔断切换高低阻的两端器件）与铁电随机存取存储器（ferroelectric random-access memory，简称 FeRAM，靠铁电晶格剩余极化翻转存数的器件）。ReRAM 单元面积可缩至 $4F^2$（$F$ 为特征尺寸），契合高密模拟乘加阵列；氧化铪基铁电场效应晶体管（ferroelectric field-effect transistor，简称 FeFET，将铁电层嵌入栅介质调控阈值电压的三端器件）则兼具低写功耗与快速翻转。主流存储介质与三比特每单元（triple-level cell，简称 TLC，单浮栅划分八个电压区间存三比特的闪存形态）NAND 闪存的定量对比如下表所示。

| 存储介质类型 | 最小寻址与擦写粒度 | 典型读延迟量级 | 典型写延迟量级 | 单元写耐久次数上限 | 待机数据保持与静态功耗特征 |
|---|---|---|---|---|---|
| SRAM（6T 单元） | 字节级原地读写 | 0.5 至 5 ns | 0.5 至 5 ns | 逾 $10^{16}$ 次 | 易失，无需刷新但亚阈值静态漏电高 |
| DRAM（1T1C 单元） | 字节级原地读写 | 30 至 60 ns | 30 至 60 ns | 逾 $10^{15}$ 次 | 易失，每 32 至 64 ms 全片周期刷新 |
| STT / SOT-MRAM | 字节级原地覆写 | 3 至 25 ns | 3 至 35 ns | $10^{12}$ 至 $10^{15}$ 次 | 非易失，零刷新功耗，单元面积略大于 DRAM |
| PCM（硫系相变） | 字节级原地覆写 | 60 至 150 ns | 150 至 1000 ns | $10^7$ 至 $10^9$ 次 | 非易失，零刷新功耗，伴随长时阻值漂移 |
| ReRAM（氧化物阻变） | 字节级原地覆写 | 20 至 100 ns | 50 至 500 ns | $10^6$ 至 $10^{10}$ 次 | 非易失，零刷新功耗，契合高密度交叉阵列 |
| NAND 闪存（TLC） | 页读写、块擦除 | 30 至 80 us | 300 至 1500 us | $10^3$ 至 $10^4$ 次 | 非易失，零静态功耗，不支持总线字节寻址 |

PCM 与高密度 ReRAM 普遍存在两项物理约束。其一是读写不对称性（read-write asymmetry），退火或细丝重塑使写延迟达读延迟的数倍至十倍，高写电流也限制了并发写位数；其二是有限写耐久度（finite write endurance），$10^7$ 至 $10^9$ 次写脉冲后单元易永久失效。为此，内存控制器除实施代数地址移位磨损均衡（如 Start-Gap 轮转）外，还在写入通路上采用“读后差分比较”配“按需翻转写”（Flip-N-Write，增设一比特反转标志位确保单次物理翻转永不超过字宽一半的编码机制）[^343-cho-fnw]。控制器写前先读旧值比对，仅向变化位施写脉冲；若变化位超字宽一半，则整字取反存入并将 1 比特反转标志置 1，读出时由硬件透明还原，下面的函数 `diff_flip_n_write` 给出了该编码实现。

[^343-cho-fnw]: 按需翻转写编码详见 Sangyeun Cho 与 Hyunjin Lee 于 2009 年在 MICRO 发表的《Flip-N-Write, A Simple Deterministic Technique to Improve PRAM Write Performance, Energy and Endurance》。

```python
def diff_flip_n_write(old_word, new_word, old_inv=0, width_bits=64):
    """结合读后差分比较与 Flip-N-Write 编码，将单次 NVM 写入的物理翻转比特数压至宽度的一半以内。"""
    mask = (1 << width_bits) - 1
    actual_old_raw = (old_word ^ mask) if old_inv else old_word
    diff_direct = bin((actual_old_raw ^ new_word) & mask).count("1") + (old_inv ^ 0)
    inv_candidate = (~new_word) & mask
    diff_invert = bin((actual_old_raw ^ inv_candidate) & mask).count("1") + (old_inv ^ 1)
    if diff_invert < diff_direct:
        return inv_candidate, 1, diff_invert
    return new_word & mask, 0, diff_direct
```

对 64 位字而言，旧值全 0 改写为全 1 时，原数据位保持不动而仅翻转 1 个标志位，物理翻转从 64 次降至 1 次；任意 44 位变更也被压降至 21 次。单次物理写翻转被严格封顶在 32 位以内，使瞬时峰值写电流减半、同一电源预算下的并发写吞吐翻倍，并将热点单元的等效磨损寿命延长一倍以上。在实际非易失内存控制器中，这一细粒度编码还与粗粒度行级磨损均衡协同工作，控制器内部仅维护一个行偏移寄存器与一个空泡指针，每累积固定次数的行写入便将空泡行向前轮转一步，无需在芯片内维护庞大的地址重映射表，即可将恶意局部循环的数百万次集中覆写均匀摊平到整个存储体的数万条物理行上。

为兼顾 DRAM 的高速耐久与 NVM 的大容量低成本，服务器常将两者组成异构混合主存（hybrid main memory），演化出下图所示的两种架构。

![异构混合主存分为硬件透明 DRAM 写回缓存模式，以及统一平面编址下由操作系统实施冷热页采样提升与降级的双层模式。](fig/hybrid_memory.svg){width=92%}

第一种是硬件透明缓存模式（如 Optane Memory Mode）。DRAM 对软件不可见，由内存控制器托管为片外写回缓存，并将标签嵌入 DRAM 纠错码（error-correcting code，简称 ECC，利用冗余校验位检测并纠正比特错误的编码域）扩展字节。该模式让应用零改动扩容并吸收高频写磨损，代价是损失全部 DRAM 可见容量，且未命中时须先读 DRAM 查标签再串行读 NVM，冷数据承受两级叠加延迟。第二种是统一平面编址与操作系统冷热页迁移模式。两层介质并列编入同一物理地址空间，暴露为不同距离的非统一内存访问（non-uniform memory access，简称 NUMA，访问不同内存节点具有不同延迟带宽的架构模型）节点。操作系统（第 4.1 节）通过采样访存热度与页表访问脏位，将热页与写密集页提升（promote）至快层 DRAM，将温冷只读页降级（demote）至慢层 NVM。该模式保留两层容量之和且直访无标签延迟，代价是跨层迁移 4 千字节（$\text{KiB}$）页时需承担整页拷贝、页表重映射及多核地址转换快表（translation lookaside buffer，简称 TLB，片上缓存虚拟页到物理页帧映射的高速查找表）刷新开销。

## 持久内存崩溃一致性与 CXL 内存池化解耦

平面编址 NVM 支持操作系统启用直接访问映射（direct access，简称 DAX，绕过内核页缓存将持久内存物理页直映入用户虚拟地址空间的机制）。进程调用 `mmap` 后无需经历传统块设备栈双重拷贝（对比第 3.4.2 节），直接用普通 `load` 与 `store` 指令以字节粒度原地修改持久数据结构，构成“持久内存”（persistent memory，简称 PM）编程模型。然而片上易失缓存会带来严峻的崩溃一致性风险，其保序协议与跨节点池化架构如下图所示。

![左栏对比易失处理器缓存乱序驱逐陷阱与显式写回配存储栅栏的持久化协议，右栏展示依托 CXL.mem 缓存行直访消除搁浅内存的跨节点共享池。](fig/pmem_cxl.svg){width=92%}

风险根源在于处理器各级缓存直至末级缓存（last-level cache，简称 LLC，多核共享的最后一级片上大容量 SRAM 缓存）仍是易失的，且硬件后台驱逐脏缓存行的顺序取决于地址集合冲突与替换热度，与程序 `store` 指令顺序无关。设记录含数据 `payload`（初值 100）与标志 `valid`（初值 0）且分属不同缓存行；程序先写 `payload = 999` 再写 `valid = 1`。若 `valid` 先被挤出末级缓存落盘，而 `payload = 999` 滞留易失缓存时突发断电，重启后持久内存中便呈现 `valid = 1` 却配旧值 100 的静默数据损坏。

为此，服务器主板划定了异步 DRAM 刷新（asynchronous DRAM refresh，简称 ADR，靠板载储能电容在断电瞬间将控制器写队列残余数据刷入非易失介质的硬件保护机制）持久化域，覆盖内存控制器写挂起队列（write pending queue，简称 WPQ）；把末级缓存一并纳入电池保护的扩展异步 DRAM 刷新（enhanced ADR，简称 eADR）因电池成本与体积高昂而较少普及。在标准 ADR 平台上，软件须配合显式刷回与栅栏指令保序。相比串行失效的 `clflush` 与异步失效的 `clflushopt`，缓存行写回指令 `clwb`（cache line write back）在异步写回脏行的同时保留片上干净副本以利后续读命中；存储顺序栅栏 `sfence`（store fence）则阻塞后续写操作，直至此前发起的 `clwb` 全部抵达 ADR 域。跨缓存行复杂更新还须结合预写日志（write-ahead logging，简称 WAL，原地修改前先持久化撤销或重做日志的事务机制）[^343-izraelevitz-pm]，下面的函数 `pm_wal_update_record` 给出了预写撤销日志（Undo WAL）实现。

[^343-izraelevitz-pm]: 持久内存实测性能与崩溃一致性编程规范详见 Joseph Izraelevitz 等人于 2019 年在 FAST 发表的《Basic Performance Measurements of the Intel Optane DC Persistent Memory Module》。

```python
def pm_wal_update_record(pm, new_payload, new_valid=1, crash_stage=None):
    """利用预写撤销日志（Undo WAL）配合 clwb 与 sfence 原子更新持久内存中的 (payload, valid) 记录。"""
    pm.store("undo_payload", pm.load("payload"))
    pm.store("undo_valid", pm.load("valid"))
    pm.clwb("undo_payload")
    pm.clwb("undo_valid")
    pm.sfence()
    pm.store("log_active", 1)
    pm.clwb("log_active")
    pm.sfence()
    if crash_stage == "after_log_commit":
        pm.simulate_power_crash()
        return
    pm.store("payload", new_payload)
    pm.clwb("payload")
    pm.sfence()
    if crash_stage == "mid_in_place_update":
        pm.simulate_power_crash(background_evicted=("valid",))
        return
    pm.store("valid", new_valid)
    pm.clwb("valid")
    pm.sfence()
    pm.store("log_active", 0)
    pm.clwb("log_active")
    pm.sfence()
```

前两道 `sfence` 确保旧值备份与 `log_active = 1` 严格先于原地修改落盘；即便在 `mid_in_place_update` 中途掉电且 `valid` 被乱序驱逐，重启后恢复函数 `pm_recover_record` 检测到 `log_active == 1` 即可将备份幂等写回原位，干净回滚至更新前的 100 与 0 一致态。工业级持久内存软件库（如 PMDK）在此原子原语之上进一步封装了崩溃安全的持久化内存分配器，旨在防范跨缓存行的“持久内存泄漏”，即新分配的数据块虽已落盘、指向它的根指针却在断电前丢失于易失缓存，致使该物理空间在重启后既无法被应用寻获也无法被分配器回收。通过把分配器自身的空闲链表位图变更与用户业务指针更新合并进同一个预写日志事务，系统得以在断电重启后微秒级恢复完整的堆空间拓扑。

在数据中心尺度，单机固定核存比造成了严重的“内存搁浅”（stranded memory，单机处理器核耗尽后剩余空闲内存无法跨机借出而被迫闲置的碎片现象），迫使云集群超配 25% 至 50% 冗余 DRAM；而基于远程直接内存访问（remote direct memory access，简称 RDMA，网卡绕过远端内核直接读写内存的网络技术）的软件解聚需触发缺页异常与微秒级网络栈。计算快速链接（Compute Express Link，简称 CXL，构建在高速外设互连总线物理层上的低延迟一致性互连标准，详见第 3.5 节）在高速外设互连总线（peripheral component interconnect express，简称 PCIe）上定义了 CXL.mem 协议，支持处理器以 64 字节缓存行 `load` 与 `store` 语义直访 CXL 交换机后的共享内存池[^343-li-pond]。本地 DDR5 读延迟约 80 至 100 纳秒，单跳 CXL 池化内存约 200 至 300 纳秒；操作系统将其暴露为零核 NUMA 节点并实施冷热页分层，令八成热访存命中本地 DDR5，可在节省逾两成集群内存容量的同时将性能损耗控制在 5% 以内。

[^343-li-pond]: 云平台基于 CXL 内存池消除搁浅内存与分层控延的系统设计详见 Huaicheng Li 等人于 2023 年在 ASPLOS 发表的《Pond, CXL-Based Memory Pooling Systems for Cloud Platforms》。

## 数据搬运能耗倒挂与 DRAM 存内位并行运算

即便容量得以池化扩展，只要运算仍须把数据搬入主机处理器，片外窄通道带宽与每比特百余皮焦的传输能耗就依然制约系统能效。以存储为中心重构算力位置的内存计算（processing in memory，简称 PIM，在存储内部或近旁执行运算以消除片外数据往返的架构范式）[^343-mutlu-pim]按物理层级分为下图所示的两条路线，即利用阵列电容电荷或电阻电流效应原位运算的“存内计算”（processing-using-memory，简称 PUM），以及在存储体旁逻辑层集成数字处理核的“近存计算”（processing-near-memory，简称 PNM）。

[^343-mutlu-pim]: 存内计算（PUM）与近存计算（PNM）的体系化分类与软硬件综述详见 Onur Mutlu、Saugata Ghose、Juan Gómez-Luna 与 Rachata Ausavarungnirun 于 2022 年发表的《A Modern Primer on Processing in Memory》。

![片外搬运 64 位操作数的能耗高出片上浮点乘加百倍以上，驱动计算下沉为子阵列内原位运算的存内计算与存储体旁集成数字核的近存计算两条路线。](fig/energy_pnm_pum.svg){width=92%}

在不新增算术晶体管的标准 DRAM 子阵列内，存内计算首先发掘出整页快速克隆机制 RowClone[^343-seshadri-rowclone]。操作系统（第 4.1 节）执行写时复制页克隆或新页清零时，传统路径经 64 位外部总线逐行搬运 4 $\text{KiB}$ 耗时逾 1040 纳秒并污染片上缓存。而单个 DRAM 子阵列行宽恰为 4 $\text{KiB}$（32768 位），整行直连专属差分灵敏放大器（sense amplifier，将位线毫伏压差正反馈放大锁存至满幅 $V_{\text{DD}}$ 或 0 伏的双稳态电路）。当源行 $R_{\text{src}}$ 与目标行 $R_{\text{dst}}$ 同处一个子阵列时，RowClone 快速并行模式第一步激活 $R_{\text{src}}$，经行有效时间 $t_{\text{RAS}}$ 后 32768 位被放大器锁存在满幅电平；第二步跳过预充电，关断源字线后立即拉高目标行 $R_{\text{dst}}$ 字线。因放大器锁存驱动力远强于仅 25 飞法（$\text{fF}$）的单元电容，锁存电平瞬间原位覆写 $R_{\text{dst}}$ 全部 32768 位（预留一行常驻全 0 行即可同样完成整页清零）。同子阵列 RowClone 将 4 $\text{KiB}$ 拷贝延迟压至约 90 纳秒，提速逾 11 倍，能耗降低逾 74 倍。若源行与目标行位于同一芯片的不同存储体，控制器亦可启用流水线串行模式，借助芯片内部连接各存储体的共享全局数据总线以字节流方式在存储体之间直传数据，虽不及同子阵列并行覆写迅捷，但仍彻底省去了片外引脚翻转开销，取得约 2 倍拷贝提速与逾 3 倍节能，这也驱动操作系统物理页分配器感知子阵列边界，优先把写时复制的目标页分配在源页所属的同一子阵列内。

[^343-seshadri-rowclone]: DRAM 同子阵列免预充整行拷贝与清零架构详见 Vivek Seshadri 等人于 2013 年在 MICRO 发表的《RowClone, Fast and Energy-Efficient In-DRAM Bulk Data Copy and Initialization》。

若在同一子阵列内同步开启三条字线实施三行同时激活（triple-row activation，简称 TRA），Ambit 架构[^343-seshadri-ambit]即可利用电容电荷共享导出三万余位并行的完备布尔逻辑，其电路机理如下图所示。

[^343-seshadri-ambit]: 基于三行激活电荷共享与双触点反相行的商用 DRAM 位并行逻辑架构详见 Vivek Seshadri 等人于 2017 年在 MICRO 发表的《Ambit, In-Memory Accelerator for Bulk Bitwise Operations Using Commodity DRAM Technology》。

![DRAM 子阵列通过灵敏放大器免预充覆写完成整页快速克隆，并借三行同时激活位线电荷共享与双触点反相行导出三万余位并行的完备布尔逻辑。](fig/dram_ambit.svg){width=92%}

设同一位线上三行单元 $A$、$B$、$C$ 电容均为 $C_s$，位线寄生电容 $C_{\text{BL}}$ 预充至 $\frac{1}{2} V_{\text{DD}}$，三格中存逻辑 1（$V_{\text{DD}}$）的个数为 $k \in \{0, 1, 2, 3\}$。三字线同步导通共享电荷后，由电荷守恒 $(3 C_s + C_{\text{BL}}) V_{\text{final}} = k C_s V_{\text{DD}} + C_{\text{BL}} \frac{V_{\text{DD}}}{2}$，稳态位线相对 $\frac{1}{2} V_{\text{DD}}$ 的电压偏移为

$$
\Delta V_{\text{TRA}} = V_{\text{final}} - \frac{V_{\text{DD}}}{2} = \frac{(2k - 3)\,C_s}{3C_s + C_{\text{BL}}} \cdot \frac{V_{\text{DD}}}{2}
$$

当 $k \ge 2$ 时 $\Delta V_{\text{TRA}} > 0$，灵敏放大器放大输出 1；当 $k \le 1$ 时 $\Delta V_{\text{TRA}} < 0$，放大输出 0。一次三行激活即在 32768 根位线上并行算出三输入布尔多数表决函数 $\text{MAJ}(A, B, C) = A B + B C + C A$。把控制行 $C$ 置全 0 得整行按位与 $\text{AND}(A, B) = \text{MAJ}(A, B, 0)$，置全 1 得按位或 $\text{OR}(A, B) = \text{MAJ}(A, B, 1)$。为避免回写破坏源数据，Ambit 仅在子阵列边缘设数行专用计算行（芯片面积开销不足 1%），算前用 RowClone 拷入操作数；并在底部设一行双触点单元（dual-contact cell，简称 DCC，用双晶体管连接灵敏放大器反相互补位线的特殊行）单步完成整行按位非（NOT）。配合纵向“位切片”（bit-sliced，将同一整数各比特分存同位线连续多行）布局（如 SIMDRAM），数十次激活即可并行完成 32768 对整数加减或谓词过滤，核心压差与多数决方法如下所示。

```python
    @staticmethod
    def tra_delta_v_ratio(num_ones, cs_ff=25.0, cbl_ff=200.0):
        """计算三行同时激活（TRA）电荷共享后位线相对 Vdd/2 的归一化压差偏移比例。"""
        if num_ones not in (0, 1, 2, 3):
            raise ValueError("num_ones must be in {0, 1, 2, 3}")
        return round(((2 * num_ones - 3) * cs_ff) / (3.0 * cs_ff + cbl_ff), 4)

    def ambit_maj3(self, val_a, val_b, val_c):
        """三行电荷共享原生实现全行并行多数表决门 MAJ(A, B, C) = AB + BC + CA。"""
        self.subarray_activations += 1
        self.saved_bus_bytes += (self.row_bits // 8) * 4
        return ((val_a & val_b) | (val_b & val_c) | (val_c & val_a)) & self.mask
```

取典型电容 $C_s = 25\ \text{fF}$、$C_{\text{BL}} = 200\ \text{fF}$，$k$ 取 0、1、2、3 时归一化压差依次为 $-0.2727$、$-0.0909$、$+0.0909$、$+0.2727$，临界态约 9.1% 的半电源摆幅稳居放大器可靠感测范围内，并可由 AND、OR、NOT 精确组合出整行按位异或（XOR）。

## 阻变交叉阵列基尔霍夫模拟乘加与精度边界

针对神经网络推理（第 7.1 节）中的稠密矩阵向量乘，存内计算演化出基于 ReRAM 或 PCM 阻变交叉开关阵列（resistive crossbar）的原位模拟乘累加路线[^343-shafiee-isaac]，其电路拓扑与转换开销边界如下图所示。

[^343-shafiee-isaac]: 阻变交叉阵列模拟存内加速器及外围 ADC / DAC 开销拆解详见 Ali Shafiee 等人于 2016 年在 ISCA 发表的《ISAAC, A Convolutional Neural Network Accelerator with In-Situ Analog Arithmetic in Crossbars》。

![阻变交叉阵列依靠欧姆定律与基尔霍夫电流定律单步汇流完成模拟矩阵向量乘，其宏面积功耗与有效计算精度主要受外围模数转换器与器件非理想效应制约。](fig/reram_crossbar.svg){width=92%}

由于物理电导非负，有符号权重被拆为相邻两列的正负差分电导对 $(G_{i,j}^{+} - G_{i,j}^{-})$ 编程固化入交叉点。推理时外围数模转换器（digital-to-analog converter，简称 DAC，将数字码转为模拟电压的电路）将输入向量驱动为字线电压 $V_i$。依欧姆定律交叉点产生支路电流 $V_i G_{i,j}$，依基尔霍夫电流定律（Kirchhoff's current law，简称 KCL，汇流导线上所有注入支路电流之和等于流出总电流的定律）同列电流自然汇流相减为

$$
I_j = I_j^{+} - I_j^{-} = \sum_{i=1}^{M} V_i \cdot \left(G_{i,j}^{+} - G_{i,j}^{-}\right)
$$

再由列底模数转换器（analog-to-digital converter，简称 ADC，将连续模拟电流采样量化为离散数字码的电路）量化输出，单步 $O(1)$ 时间原位完成矩阵向量乘，下面的函数 `analog_crossbar_mvm` 刻画了汇流与量化过程。

```python
def analog_crossbar_mvm(v_in, g_pos, g_neg, adc_bits=8, i_max=32.0):
    """基于欧姆定律与基尔霍夫电流定律模拟差分阻变交叉阵列的矩阵向量乘及有限位宽 ADC 量化输出。"""
    cols = len(g_pos[0])
    levels = (1 << (adc_bits - 1)) - 1
    step = i_max / levels
    out = []
    for j in range(cols):
        i_col = sum(v_in[i] * (g_pos[i][j] - g_neg[i][j]) for i in range(len(v_in)))
        clipped = max(-i_max, min(i_max, i_col))
        q_code = round(clipped / step)
        out.append(round(q_code * step, 4))
    return out
```

模拟交叉阵列面临两道工程边界。第一道是混合信号转换器壁垒，在 ISAAC 等架构中 8 位高采样率 ADC 与 DAC 占据计算宏总面积与总功耗的 60% 至 85%，迫使 16 至 128 根位线分时复用单个列底 ADC，并将高开销多电平 DAC 拆解为每次输入 1 比特电压脉冲、在数字域多次移位累加的比特串行机制；若为缩减转换器面积而强行将 ADC 量化位宽降至 3 比特，满量程 16.0 下精确值为 1.0 与 7.0 的两列输出会因量化步长过粗直接劣化为 0.0 与 5.3333，引发深层网络逐层累积误差失控。第二道是纳米金属导线的寄生电阻压降（IR drop）、单元间编程电导随机涨落、PCM 非晶态电导随时间的幂律漂移以及工作温度波动带来的约翰逊热噪声，这些模拟非理想效应共同将单个交叉阵列免重校准的有效精度限制在 4 至 8 比特，使其主要适用于边缘端低功耗语音视觉感知与低比特容错量化推理，难以替代要求严格符合 IEEE 754 浮点舍入可复现性的科学计算与大模型训练。

## 近存计算通道聚合架构、系统协同与收益边界

为保留标准数字浮点与整数精度并突破片外窄引脚瓶颈，近存计算（PNM）在数据跨出芯片封装前紧邻存储体（bank）部署轻量数字核或单指令多数据流（single instruction, multiple data，简称 SIMD，单条指令对多路数据通道并行执行相同算术的向量结构）单元，就地获取比外部通道高 4 至 16 倍的存储体级聚合内部带宽，并将每比特访存能耗压至片外搬运的五分之一以下，两类商用形态与卸载边界如下图所示。

![三维堆叠 HBM 基底晶圆与二维 DIMM 模块近存核在跨出片外窄通道前聚合四至十六倍存储体内部带宽，显著加速超末级缓存的低算术强度访存受限负载。](fig/pnm_hbm_dimm.svg){width=92%}

结合三维封装（第 3.6.6 节），第一类形态是三维堆叠近存架构。高带宽存储器（high bandwidth memory，简称 HBM，垂直叠封多层 DRAM 裸片的高速显存体系）利用硅通孔（through-silicon via，简称 TSV，穿透硅晶圆垂直导通叠层裸片的微纳互连工艺）在存储层下方叠封基底逻辑晶圆。继早期混合内存立方体（hybrid memory cube，简称 HMC）后，三星量产的 HBM-PIM[^343-lee-hbmpim] 与 SK 海力士 GDDR6-AiM 在存储体对旁嵌入 16 通道半精度浮点数（16-bit floating-point，简称 FP16，1 位符号、5 位指数与 10 位尾数的紧凑浮点格式）乘累加单元，在兼容标准显存接口的同时将有效带宽放大 2 至 4 倍、访存能耗削减逾五成。第二类形态是二维双列直插式内存模块（dual in-line memory module，简称 DIMM，服务器标准内存条）近存架构。商用 UPMEM PIM[^343-gomez-upmem] 在 DDR4 颗粒每个 64 $\text{MiB}$ 存储体旁集成一颗 32 位多线程近存处理器（DPU，配 64 $\text{KiB}$ 暂存器），单台服务器可汇聚 2560 核与逾 2 $\text{TB/s}$ 聚合读带宽；三星 AxDIMM 与 CXL 近存卡则在模块缓冲芯片内聚合多内存列带宽就地过滤归约。

[^343-lee-hbmpim]: 三星商用三维堆叠近存芯片 HBM-PIM 微架构与软件栈详见 Sukhan Lee 等人于 2021 年在 ISCA 发表的《Hardware Architecture and Software Stack for PIM Based on Commercial DRAM Technology》。

[^343-gomez-upmem]: 商用通用颗粒内近存架构 UPMEM PIM 的微架构实测研究详见 Juan Gómez-Luna 等人于 2021 年在 ISPASS 发表的《Benchmarking a New Paradigm, An Experimental Analysis of a Real Processing-in-Memory Architecture》。

因近存核位于主机 CPU 与图形处理器（graphics processing unit，简称 GPU）片上缓存之外，软硬件须协同解决三项系统难题。其一是跨空间虚拟地址转换，规则张量多用大页连续物理段基址偏移直映，不规则链表与图指针追踪则需在逻辑层配备轻量近存 TLB 并与主机输入输出内存管理单元（input-output memory management unit，简称 IOMMU，为外设加速器提供虚实地址转换与权限隔离的硬件单元）共享页表。其二是缓存一致性，细粒度跨总线嗅探会重新占满外部通道，商用系统多划定不可缓存区或在启动前批量刷回主机脏行，CXL 近存可借 CXL.cache 按需同步，乐观延迟一致性（如 LazyPIM）则用布隆过滤器记录近存读写签名并在核函数提交时一次性验冲突，消除逾九成一致性流量。其三是消除跨存储体细粒度交错打散，标准控制器的 64 字节跨体交错会把连续数组切碎分散到十余个存储体，运行时或重映射硬件必须改按每个近存核私有存储体粒度整块对齐存放数据切片，仅在末尾回传少量归约值。

受芯片面积与散热功率制约，近存核主频仅数百兆赫且缺乏大缓存与重型张量单元。结合第 5.2.3 节屋顶线（Roofline）模型，函数 `evaluate_pnm_offload` 定量核算了近存卸载加速比与能效比。

```python
def evaluate_pnm_offload(
    data_bytes, ops_per_byte, llc_hit_rate=0.05, host_bw_gbs=100.0, pnm_bw_gbs=800.0,
    host_gflops=4000.0, pnm_gflops=512.0, flush_dirty_ratio=0.05, reduce_ratio=0.01,
):
    """基于缓存命中率、算术强度与一致性通信开销，核算近存计算相对主机执行的加速比与能效比。"""
    total_ops = data_bytes * ops_per_byte
    host_offchip_bytes = data_bytes * (1.0 - llc_hit_rate)
    t_host = max(host_offchip_bytes / (host_bw_gbs * 1e9), total_ops / (host_gflops * 1e9))
    e_host = host_offchip_bytes * 8 * 120e-12 + total_ops * 2.0e-12
    pnm_offchip_bytes = data_bytes * (flush_dirty_ratio + reduce_ratio)
    t_pnm = pnm_offchip_bytes / (host_bw_gbs * 1e9) + max(data_bytes / (pnm_bw_gbs * 1e9), total_ops / (pnm_gflops * 1e9))
    e_pnm = pnm_offchip_bytes * 8 * 120e-12 + data_bytes * 8 * 18e-12 + total_ops * 1.5e-12
    return round(t_host / t_pnm, 2), round(e_host / e_pnm, 2)
```

定量核算清晰界定了两类不宜卸载的负载，一类是高算术强度通用矩阵乘（general matrix multiplication，简称 GEMM），`ops_per_byte` 取 64.0 时受近存峰值算力所限加速比仅 0.13 倍；另一类是常驻主机末级缓存的 16 $\text{MiB}$ 热数据（95% 命中率时仅 0.20 倍）。反之，当 1 吉字节（$\text{GiB}$）流式工作集超出末级缓存（2% 命中率）、算术强度低至 `ops_per_byte` 为 1.0 且归约紧凑时，近存计算收获 3.84 倍提速与 4.64 倍能效增益。这一高收益区覆盖四类核心场景，包括大语言模型自回归解码（第 8.2 节）逐词元流式读取数十吉字节权重与键值缓存的通用矩阵向量乘（general matrix-vector multiplication，简称 GEMV，算术强度仅每字节 1 至 2 次浮点运算，采用 HBM-PIM 就地投影乘加可提速两至三倍）、大规模稀疏图遍历中的细粒度随机邻居累加（规避了主机搬运整条 64 字节缓存行却只消费其中数个字节的通道浪费）、联机分析处理（online analytical processing，简称 OLAP）列式内存数据库的全表谓词扫描位图过滤，以及推荐系统百吉字节稀疏嵌入表多热向量查表求和与高通量基因组短读长比对中的位向量种子预过滤（第 9.2.4 节，在存储内部提前筛除逾九成无效候选片段）。

从相变与自旋阻态调控、持久内存栅栏保序与 CXL 跨机池化，到 DRAM 三行电荷多数决、阻变交叉阵列模拟汇流以及三维堆叠近存加速，现代存储子系统已从被动存取字节的静态仓库演进为融合分层解耦与原位计算的主动算力底座。支撑 CXL 内存池百纳秒级一致性编址的高速串行互连协议，以及赋予 HBM-PIM 太字节每秒级内部带宽的微米级三维芯片叠封工艺，将在后续第 3.5 节互连与总线及第 3.6 节芯片封装与三维集成中继续深入展开。

## 参考来源

| 来源文献或公开课程 | 发表载体与年份 | 对应本节核心技术内容 |
|---|---|---|
| Onur Mutlu, Saugata Ghose, Juan Gómez-Luna, Rachata Ausavarungnirun, *A Modern Primer on Processing in Memory* | *Foundations and Trends in Electronic Design Automation*, 2022 | 内存墙搬运能耗账本、存内计算（PUM）与近存计算（PNM）分类框架及系统协同挑战 |
| Onur Mutlu, *ETH Zürich Computer Architecture*（苏黎世联邦理工学院计算机体系结构公开课） | ETH Zürich 课程讲义与公开视频 | 相变非易失主存架构、持久内存一致性、RowClone、Ambit 与近存卸载屋顶线分析 |
| William A. Wulf, Sally A. McKee, *Hitting the Memory Wall, Implications of the Obvious* | *ACM SIGARCH Computer Architecture News*, 1995 | 处理器与主存速度剪刀差及“内存墙”经典理论起源 |
| Benjamin C. Lee, Engin Ipek, Onur Mutlu, Doug Burger, *Architecting Phase Change Memory as a Scalable DRAM Alternative* | *ISCA*, 2009 | 相变存储器（PCM）晶态阻变物理特性、读写不对称与主存架构设计 |
| Sangyeun Cho, Hyunjin Lee, *Flip-N-Write, A Simple Deterministic Technique to Improve PRAM Write Performance, Energy and Endurance* | *MICRO*, 2009 | 读后差分比较与按需取反的 Flip-N-Write 写电流及磨损抑制编码 |
| Joseph Izraelevitz et al., *Basic Performance Measurements of the Intel Optane DC Persistent Memory Module* | *FAST*, 2019 | 字节寻址持久内存实测特征、ADR 掉电保护域及 `clwb` 配 `sfence` 崩溃一致性协议 |
| Huaicheng Li et al., *Pond, CXL-Based Memory Pooling Systems for Cloud Platforms* | *ASPLOS*, 2023 | 基于 CXL.mem 的云数据中心跨节点内存池化、消除搁浅内存与零核 NUMA 分层 |
| Vivek Seshadri et al., *RowClone* (*MICRO* 2013) 与 *Ambit* (*MICRO* 2017) | *MICRO*, 2013 / 2017 | DRAM 同子阵列免预充整页拷贝、三行同时激活（TRA）电荷共享多数决与双触点取反 |
| Ali Shafiee et al., *ISAAC, A Convolutional Neural Network Accelerator with In-Situ Analog Arithmetic in Crossbars* | *ISCA*, 2016 | ReRAM 阻变交叉阵列欧姆与基尔霍夫模拟矩阵向量乘及外围 ADC / DAC 面积功耗边界 |
| Juan Gómez-Luna et al., *Benchmarking a New Paradigm* (*ISPASS* 2021) 与 Sukhan Lee et al., *HBM-PIM* (*ISCA* 2021) | *ISPASS* 2021 / *ISCA* 2021 | 二维 DIMM 颗粒内近存 DPU（UPMEM）与三维堆叠 HBM-PIM 量产架构及卸载收益边界 |
