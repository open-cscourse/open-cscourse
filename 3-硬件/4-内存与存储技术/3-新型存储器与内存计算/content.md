# 新型存储器与内存计算

在第 3.4.1 节与第 3.4.2 节中，现代存储体系呈现出鲜明的二元割裂。动态随机存取存储器（DRAM）支持字节级寻址与数十纳秒访存，却因电容漏电需周期性刷新，十纳米级微缩受阻且待机刷新功耗高企；NAND 闪存虽提供太字节级非易失容量，却受制于块擦除机理与数十微秒读取延迟，无法直接挂载于内存总线响应加载与存储指令。与此同时，以处理器为中心的架构正遭遇严峻的“内存墙”（memory wall）[^wulf-memwall]。在大数据分析与大语言模型推理中，数据经狭窄片外引脚搬入处理器的能耗达每比特百余皮焦（$\text{pJ}$），高出片上浮点乘加两个数量级以上，逾六成系统能耗被单纯的数据搬运所消耗。如何依托新型非易失介质与高速互连弥合主存与外存的容量鸿沟，并将计算下沉至存储内部或近旁以打破片外带宽枷锁，正是本小节探讨的双重核心问题。

[^wulf-memwall]: “内存墙”概念由 William A. Wulf 与 Sally A. McKee 于 1995 年在《Hitting the Memory Wall, Implications of the Obvious》中提出，指出处理器算力增速持续快于主存带宽与延迟演进，终将使系统吞吐受制于片外访存。

本小节预先确立三点术语约定。第一，在广义的内存计算（processing in memory，简称 PIM）中严格区分两条路线，利用存储单元与阵列的模拟电路物理特性原位完成数据拷贝、逻辑或乘加运算的机制称为“存内计算”（processing-using-memory，简称 PUM，亦称用存计算），而在三维堆叠存储逻辑层或内存模块缓冲芯片上紧邻存储体集成数字处理核的架构称为“近存计算”（processing-near-memory，简称 PNM）[^mutlu-pim]；第二，区分器件层的“非易失存储器”（non-volatile memory，简称 NVM）与系统软件层的“持久内存”（persistent memory，简称 PM），即便介质断电不丢数据，只要中央处理器（CPU）主机片上高速缓存仍是易失的，软件就必须遵循显式刷回与顺序栅栏协议方可兑现崩溃一致性；第三，配套仓库 `code/nvm_pim_sim.py` 为剥离寄生噪声细节、定量刻画磨损抑制、崩溃恢复、子阵列电荷表决与近存卸载边界的教学示意模型。全节按四步脉络展开，逻辑结构如下图所示。

[^mutlu-pim]: 存内计算（PUM）与近存计算（PNM）的体系化分类详见 Onur Mutlu、Saugata Ghose、Juan Gómez-Luna 与 Rachata Ausavarungnirun 于 2022 年发表的综述《A Modern Primer on Processing in Memory》。

![本小节的逻辑结构导图。围绕如何利用字节可寻址新型介质与池化解聚突破容量鸿沟、并依托存内与近存计算消除片外数据搬运墙这一双重追问，依次剖析新型非易失存储器与混合内存、持久内存崩溃一致性与 CXL 内存池化、DRAM 子阵列批量位运算与模拟交叉阵列，以及近存计算系统支撑与卸载收益边界。](fig/roadmap.svg){width=94%}

第一部分将剖析相变、磁阻、阻变与铁电存储器依托电阻态或极化态保存数据的物理机制，分析读写不对称与有限写耐久约束及控制器磨损抑制编码，并对比 DRAM 与 NVM 异构混合内存中“硬件透明缓存”与“操作系统冷热页迁移分层”的容量与延迟权衡。

第二部分将揭示易失处理器缓存后台乱序驱逐给持久内存带来的崩溃损坏陷阱，阐明结合显式缓存行写回、存储顺序栅栏与预写撤销日志的原子持久化协议，并介绍依托高速一致性互连跨服务器解聚与池化远端内存的系统架构。

第三部分将聚焦原位存内计算（PUM），拆解跳过外部总线的 DRAM 同子阵列整行快速拷贝（RowClone）与三行同时激活电荷共享多数表决按位逻辑（Ambit），并分析阻变交叉开关阵列基于基尔霍夫定律的模拟矩阵向量乘机理及模数转换器面积功耗与电导漂移瓶颈。

第四部分将探讨数字近存计算（PNM），介绍三维堆叠内存逻辑层与内存模块近存核形态，剖析虚拟地址转换、缓存一致性及消除跨体地址交错打散三大架构支持，并结合算术强度与主机末级缓存容量定量刻画近存卸载在大模型解码、图遍历、列扫描过滤与嵌入查表中的收益边界。

读完本小节，读者应当能够阐明主流新型非易失存储器的阻态机理、读写不对称特征及两类混合内存架构的优劣；能够解释持久内存的易失缓存崩溃一致性陷阱并运用 `clwb`、`sfence` 与预写日志保障原子更新，说明 CXL 内存池化如何消除内存搁浅；能够推导 DRAM 整行拷贝与三行电荷多数表决门的物理机理，分析模拟交叉阵列的外围转换与精度瓶颈；能够阐述近存计算的三大架构支持并定量判定给定负载的卸载收益（正文末尾附有简明参考解答，供学完对照自检）。

## 新型非易失存储器物理机理与混合内存架构

传统 DRAM 与闪存受困于电荷漏电或高压隧穿擦写，难以兼顾百纳秒读写与断电保持。新型非易失存储器（NVM）改用原子晶态、电子自旋或晶格极化表征二进制位，在支持字节级寻址与非易失保持的同时将读延迟推进至数十至百余纳秒，代表器件机理与混合内存架构如下图所示。

![新型非易失存储单元物理机制对比与异构混合内存架构图。左栏对比相变存储器晶态与非晶态热致阻变、磁阻存储器磁隧道结自旋平行与反平行阻变、以及阻变与铁电存储器的物理开关机理与读写不对称特征；右栏对比将 DRAM 作为硬件透明片外缓存与将其纳入统一物理地址空间实施操作系统冷热页分层的两种混合内存架构。](fig/nvm_hybrid.svg){width=94%}

第一类高密度器件是相变存储器（phase-change memory，简称 PCM）[^lee-pcm]，介质为锗锑碲合金（$\text{Ge}_2\text{Sb}_2\text{Te}_5$，简称 GST）等硫系化合物，靠焦耳热脉冲可逆切换固体相态。写 `0`（`Reset`）施加短促大电流将材料加热至 `600 °C` 熔点以上再骤冷淬火，冻结为高阻无序“非晶态”（amorphous state）；写 `1`（`Set`）施加百余纳秒中等电流在结晶温度区间退火，重排为低阻有序“晶态”（crystalline state）。两态电阻跨越 $10^2$ 至 $10^4$ 倍，可通过部分结晶支持单单元多比特存储，曾大规模商用的三维交叉点（3D XPoint，如 Intel Optane）即基于此类相变介质。

[^lee-pcm]: 相变存储器作为可扩展主存架构的奠基研究，见 Benjamin C. Lee、Engin Ipek、Onur Mutlu 与 Doug Burger 于 2009 年在 ISCA 发表的《Architecting Phase Change Memory as a Scalable DRAM Alternative》。

第二类高速高耐久器件是磁阻随机存取存储器（magnetoresistive random-access memory，简称 MRAM）。其核心磁隧道结（magnetic tunnel junction，简称 MTJ）由氧化镁绝缘势垒层夹在固定磁化的参考层与可翻转的自由层之间构成，两层磁化平行时隧穿电阻低，反平行时电阻高。自旋转移矩磁阻存储器（spin-transfer torque MRAM，简称 STT-MRAM）靠穿过势垒层的自旋极化电流翻转自由层；自旋轨道矩磁阻存储器（spin-orbit torque MRAM，简称 SOT-MRAM）引入三端重金属底线分离读写通路，免除势垒层高压老化，将写延迟压入数纳秒且耐久逾 $10^{12}$ 次，适合替代高漏电大容量片上 SRAM 缓存。

第三类交叉结构器件涵盖阻变随机存取存储器（resistive random-access memory，简称 ReRAM）与铁电随机存取存储器（ferroelectric random-access memory，简称 FeRAM）。ReRAM 在过渡金属氧化物内靠电场聚拢贯通（`Set` 低阻）或熔断（`Reset` 高阻）氧空位导电细丝（conductive filament），单元面积可达 $4F^2$ 并契合模拟交叉阵列；FeRAM 及氧化铪基铁电场效应晶体管（FeFET）利用铁电剩余极化翻转调控阈值电压，兼具低写能耗与高速切换。主流存储器关键指标对比如下表所示。

| 存储介质类型 | 最小寻址与擦写粒度 | 典型读延迟量级 | 典型写延迟量级 | 单元写耐久次数上限 | 待机数据保持与静态功耗特征 |
|---|---|---|---|---|---|
| SRAM（6T 单元） | 字节级原地读写 | `0.5` 至 `5 ns` | `0.5` 至 `5 ns` | 逾 $10^{16}$ 次 | 易失，无需刷新但亚阈值静态漏电高 |
| DRAM（1T1C 单元） | 字节级原地读写 | `30` 至 `60 ns` | `30` 至 `60 ns` | 逾 $10^{15}$ 次 | 易失，每 `32` 至 `64 ms` 全片周期刷新 |
| STT / SOT-MRAM | 字节级原地覆写 | `3` 至 `25 ns` | `3` 至 `35 ns` | $10^{12}$ 至 $10^{15}$ 次 | 非易失，零刷新功耗，单元面积略大于 DRAM |
| PCM（硫系相变） | 字节级原地覆写 | `60` 至 `150 ns` | `150` 至 `1000 ns` | $10^7$ 至 $10^9$ 次 | 非易失，零刷新功耗，伴随长时阻值漂移 |
| ReRAM（氧化物阻变） | 字节级原地覆写 | `20` 至 `100 ns` | `50` 至 `500 ns` | $10^6$ 至 $10^{10}$ 次 | 非易失，零刷新功耗，适合高密度交叉阵列 |
| NAND 闪存（TLC） | 页读写、块擦除 | `30` 至 `80 us` | `300` 至 `1500 us` | $10^3$ 至 $10^4$ 次 | 非易失，零静态功耗，不支持总线字节寻址 |

以 PCM 与高密度 ReRAM 为代表的大容量 NVM 普遍存在两项短板。一是读写不对称性（read-write asymmetry），写延迟达读延迟的数倍至十倍，且高写电流限制了并发写位数；二是有限写耐久度（finite write endurance），$10^7$ 至 $10^9$ 次写脉冲后易永久失效。为此，内存控制器除实施代数移位磨损均衡（如 Start-Gap）外，常采用“读后差分写”叠加“按需翻转写”（Flip-N-Write）编码[^cho-fnw]。写入前控制器先读旧值比较，仅向变化位施写脉冲；若翻转位超字宽一半，则整字取反存入并将 `1` 比特反转标志置 `1`（读出时透明还原），如下列 `code/nvm_pim_sim.py` 代码所示。

[^cho-fnw]: 按需翻转写编码详见 Sangyeun Cho 与 Hyunjin Lee 于 2009 年在 MICRO 发表的《Flip-N-Write, A Simple Deterministic Technique to Improve PRAM Write Performance, Energy and Endurance》。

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

如 `code/test.py` 验证，将 `64` 位全 `0` 改写为全 `1` 时物理翻转从 `64` 次骤降至 `1` 次（仅写标志位）；任意 `44` 位变更也被压降至 `21` 次，把单次物理翻转严格封顶在 `32` 位以内，使写电流减半、等效寿命倍增。

为兼顾速度与容量，服务器常将少量高速 DRAM 与大容量 NVM 组成如前图右栏所示的异构混合内存（hybrid memory），分为两种模式。第一种是硬件透明缓存模式（如 Optane Memory Mode），DRAM 对软件不可见，由控制器管理作大容量片外写回缓存（常把标签存入 DRAM 纠错扩展域）。其优势是操作系统与应用零改动透明扩容并吸收高频写磨损，代价是牺牲了全部 DRAM 可见容量，且缓存缺失时必须先读 DRAM 查标签再串行读 NVM，冷数据承受双重叠加延迟。第二种是统一平面编址与操作系统冷热页分层模式，DRAM 与 NVM 同处单一物理地址空间并暴露为不同距离的非统一内存访问（NUMA）节点。操作系统（第 4.1 节）依托性能计数器采样与页表访问脏位监控冷热，将热页与写密集页提升（promote）至快层 DRAM，将温冷只读页降级（demote）至慢层 NVM。该模式保留了两层容量之和且无标签串联延迟，代价是需承担整页迁移拷贝、页表重映射与多核地址转换快表击落（TLB shootdown）开销。

## 持久内存崩溃一致性与 CXL 内存池化解聚

平面编址的非易失存储器支持直接访问映射（direct access，简称 DAX），允许进程通过 `mmap` 绕过内核页缓存与块设备栈（第 3.4.2 节），直接用普通 `load` 与 `store` 指令以字节粒度原地更新持久数据结构，构成“持久内存”（PM）编程模型。然而这也引入了易失处理器缓存导致的崩溃一致性陷阱，其机理与跨节点池化解聚架构如下图所示。

![持久内存易失缓存崩溃一致性协议与基于 CXL.mem 的跨节点内存池化解聚架构图。左栏展示易失 CPU 多级缓存后台乱序驱逐如何导致断电后元数据悬空损坏，以及显式 `clwb` 刷回配合 `sfence` 存储栅栏将预写日志有序推入 ADR 掉电保护持久化域的恢复协议；右栏展示多台主机经 CXL 交换机以缓存行粒度共享远端内存池以消除单机内存搁浅。](fig/pmem_cxl.svg){width=94%}

隐患根源在于处理器多级 SRAM 高速缓存仍是易失的，且**硬件后台驱逐脏缓存行的顺序取决于地址集合冲突与替换热度，与程序指令写入顺序完全无关**。设程序先后执行 `payload = 999` 与 `valid = 1` 且两者分属不同缓存行；若 `valid = 1` 率先被挤出末级缓存落入持久内存，而 `payload = 999` 仍滞留易失缓存时突发断电，重启后恢复程序便会读到 `valid = 1` 却指向旧值 `100` 的静默数据损坏。

为此，服务器主板划定了异步 DRAM 刷新（asynchronous DRAM refresh，简称 ADR）掉电保护持久化域，由板载保持电容确保断电瞬间将内存控制器写挂起队列（WPQ）内的残余数据全部刷入非易失介质（扩展至末级缓存的 eADR 因后备电池成本高昂而较少普及）。软件须借助两类指令按序将数据推入 ADR 域。第一类是显式缓存行刷回指令，相比串行失效的 `clflush` 与异步失效的 `clflushopt`，专用缓存行写回指令 `clwb`（cache line write back）在异步写回脏行的同时保留缓存干净副本以利后续读取命中；第二类是存储顺序栅栏 `sfence`（store fence），强制等待此前发起的所有 `clwb` 均抵达 ADR 域后才放行后续写入。跨越多缓存行的复杂更新还须叠加事务日志[^izraelevitz-pm]，`code/nvm_pim_sim.py` 展示了基于预写撤销日志（Undo WAL）的崩溃原子更新实现。

[^izraelevitz-pm]: 持久内存实测与崩溃一致性编程研究详见 Joseph Izraelevitz 等人于 2019 年在 FAST 发表的《Basic Performance Measurements of the Intel Optane DC Persistent Memory Module》。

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

如 `code/test.py` 验证，前两道 `sfence` 确保旧值备份与 `log_active = 1` 严格先于原地修改持久化；即使在 `mid_in_place_update` 阶段断电且 `valid` 被乱序驱逐，重启后 `pm_recover_record` 见 `log_active == 1` 即把备份幂等抄回原位，干净恢复至更新前的 `(100, 0)` 一致态。

在数据中心尺度，紧耦合服务器的固定核存比造成了严重的“内存搁浅”（stranded memory），算力满载节点上闲置的 DRAM 无法借给邻近缺内存节点，迫使云集群超配 `25%` 至 `50%` 冗余内存；而基于远程直接内存访问（RDMA）的软件解聚需经历缺页异常与网络栈，延迟达数微秒。Compute Express Link（简称 CXL，互连分层详见第 3.5 节）在 PCIe 物理层上定义了 `CXL.mem` 协议，支持处理器以 `64 B` 缓存行 `load/store` 语义直接访问 CXL 交换机后的共享内存池模块[^li-pond]。如前图右栏所示，编排器可将介质无关的内存池容量按需弹性挂载给多台主机以消除内存搁浅。本地 DDR5 读延迟约 `80` 至 `100 ns`，单跳 CXL 交换池化内存约 `200` 至 `300 ns`；操作系统将其暴露为零核 NUMA 节点并实施冷热页分层，让约八成热访存命中本地 DDR5，可在节省逾两成集群内存成本的同时将性能损耗压在 `5%` 以内。

[^li-pond]: 云平台基于 CXL 内存池消除内存搁浅与分层控延的系统设计详见 Huaicheng Li 等人于 2023 年在 ASPLOS 发表的《Pond, CXL-Based Memory Pooling Systems for Cloud Platforms》。

## 存内计算原理、DRAM 批量位运算与模拟交叉阵列

即便容量得以池化扩展，只要一切运算皆须把数据搬入处理器执行，片外通道带宽与引脚功耗就仍是瓶颈。在先进工艺下，片上 `32` 位整数加法仅耗能约 `0.1 pJ`，浮点乘加约 `1` 至 `2 pJ`，而经 DDR5 通道搬运 `64 B` 缓存行却消耗 `50` 至 `100 nJ`（每比特 `100` 至 `200 pJ`），路途能耗达运算本身的数百倍。**存内计算**（PUM）直接利用存储阵列的电容电荷重分配或电阻电流叠加物理效应，在子阵列内部对数万比特实施原位并行运算，两类代表机理如下图所示。

![存内计算（PUM）两类核心物理机理对比图。左栏上半部展示 DRAM 同子阵列内经灵敏放大器直接覆写目标行的 RowClone 整行快速并行拷贝，下半部展示三行同时激活（TRA）经位线电荷共享原生实现多数表决门与按位与或非的 Ambit 架构；右栏展示基于阻变或相变交叉开关阵列依靠欧姆定律与基尔霍夫电流定律单步完成模拟矩阵向量乘的原理及外围转换器瓶颈。](fig/pum_dram_crossbar.svg){width=94%}

第一类商用兼容度极高的机制是 DRAM 子阵列内整行拷贝与清零技术 **RowClone**[^seshadri-rowclone]。操作系统（第 4.1 节）执行进程创建写时复制（copy-on-write）或新分配物理页安全清零时，传统方式需经 `64` 位外部总线逐一读写 `64` 个缓存行，耗时逾 `1000 ns` 并污染片上缓存。而单个 DRAM 子阵列行宽恰为 `4 KiB`（`32768` 位），整行直连专属差分灵敏放大器（第 3.4.1 节）。当源行 $R_{\text{src}}$ 与目标行 $R_{\text{dst}}$ 位于**同一子阵列**时，RowClone 快速并行模式分两步原位克隆，第一步激活 $R_{\text{src}}$，经 `tRAS` 后整行 `32768` 位被灵敏放大器锁存在满幅 $V_{\text{DD}}$ 或 `0 V`；第二步**跳过预充电**，关断源字线后立即拉高同子阵列目标行 $R_{\text{dst}}$ 字线。因放大器双稳态锁存驱动力远强于仅 `25 fF` 的目标单元电容，锁存电平瞬间覆写 $R_{\text{dst}}$ 全部电容！若子阵列预留一行常驻全 `0` 行，整页清零同样只需一次同子阵列拷贝。同子阵列 RowClone 将 `4 KiB` 页拷贝延迟从逾 `1040 ns` 压至约 `90 ns`（提速逾 `11` 倍），能耗降低逾 `74` 倍（跨存储体串行搬运提速约 `2` 倍，故操作系统页分配器宜感知子阵列做同子阵列分配）。

[^seshadri-rowclone]: DRAM 子阵列内整行拷贝与清零架构详见 Vivek Seshadri 等人于 2013 年在 MICRO 发表的《RowClone, Fast and Energy-Efficient In-DRAM Bulk Data Copy and Initialization》。

若在同一子阵列内**同时开启三条字线**（Triple-Row Activation，简称 TRA），**Ambit** 架构[^seshadri-ambit]可进一步导出通用按位批量逻辑。设三行单元 $A$、$B$、$C$ 电容均为 $C_s$，位线寄生电容 $C_{\text{BL}}$ 预充至 $\frac{1}{2} V_{\text{DD}}$，三格中存有逻辑 `1`（$V_{\text{DD}}$）的个数为 $k \in \{0, 1, 2, 3\}$。三字线同步导通电荷共享后，由电荷守恒 $(3 C_s + C_{\text{BL}}) V_{\text{final}} = k C_s V_{\text{DD}} + C_{\text{BL}} \frac{V_{\text{DD}}}{2}$，位线相对 $\frac{1}{2} V_{\text{DD}}$ 的电压偏移为

$$
\Delta V_{\text{TRA}} = V_{\text{final}} - \frac{V_{\text{DD}}}{2} = \frac{(2k - 3)\,C_s}{3C_s + C_{\text{BL}}} \cdot \frac{V_{\text{DD}}}{2}
$$

当 $k \ge 2$ 时 $\Delta V_{\text{TRA}} > 0$，灵敏放大器将其放大为 `1`；当 $k \le 1$ 时 $\Delta V_{\text{TRA}} < 0$，放大为 `0`。故一次三行激活在全部 `32768` 根位线上并行算出三输入布尔**多数表决函数** $\text{MAJ}(A, B, C) = A B + B C + C A$。将控制行 $C$ 固定为全 `0` 即得整行按位与 $\text{AND}(A, B) = \text{MAJ}(A, B, 0)$，固定为全 `1` 即得按位或 $\text{OR}(A, B) = \text{MAJ}(A, B, 1)$。因三行回写会覆写参与行，Ambit 在子阵列边缘仅设数行专用计算行组（面积开销不足 `1%`），算前先用 RowClone 拷入操作数；同时在底部增设一行双触点单元（Dual-Contact Cell，简称 DCC）引出灵敏放大器互补位线 $\overline{\text{BL}}$ 实现整行按位取反 `NOT`。结合纵向“位切片”（bit-sliced）布局（如 SIMDRAM），数十次激活即可并行完成 `32768` 对整数加减或谓词过滤，如下列 `code/nvm_pim_sim.py` 代码所示。

[^seshadri-ambit]: 基于三行激活电荷共享与双触点反相单元的 DRAM 按位逻辑架构详见 Vivek Seshadri 等人于 2017 年在 MICRO 发表的《Ambit, In-Memory Accelerator for Bulk Bitwise Operations Using Commodity DRAM Technology》。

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

在 `code/test.py` 中（$C_s = 25\ \text{fF}, C_{\text{BL}} = 200\ \text{fF}$），$k$ 取 `0, 1, 2, 3` 时归一化压差为 `-0.2727`、`-0.0909`、`+0.0909`、`+0.2727`，处于灵敏放大器可靠感测范围内，并由 `AND`、`OR`、`NOT` 精确复现了整行按位异或（`XOR`）。

第二类面向神经网络推理（第 7.1 节）的原位路线是基于 ReRAM 或 PCM **阻变交叉开关阵列**（resistive crossbar）的模拟矩阵向量乘[^shafiee-isaac]。如前图右栏所示，有符号权重拆为相邻正负差分电导对 $(G_{i,j}^{+} - G_{i,j}^{-})$ 编程入交叉点，外围数模转换器（DAC）将输入向量转为字线电压 $V_i$。依**欧姆定律**支路电流为 $V_i G_{i,j}$，依**基尔霍夫电流定律**（KCL）同列电流自然汇流为

$$
I_j = I_j^{+} - I_j^{-} = \sum_{i=1}^{M} V_i \cdot \left(G_{i,j}^{+} - G_{i,j}^{-}\right)
$$

再由列底模数转换器（ADC）量化输出，单步 $O(1)$ 时间即可原位完成矩阵向量乘，`code/nvm_pim_sim.py` 中的 `analog_crossbar_mvm` 模拟了这一过程。

[^shafiee-isaac]: 阻变交叉阵列模拟存内加速器及 ADC/DAC 开销拆解详见 Ali Shafiee 等人于 2016 年在 ISCA 发表的《ISAAC, A Convolutional Neural Network Accelerator with In-Situ Analog Arithmetic in Crossbars》。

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

模拟交叉阵列面临两道工程壁垒。一是混合信号转换器开销，高精度 `8` 位 ADC 与 DAC 常吞噬宏面积与功耗的 `60%` 至 `85%`，迫使多列分时复用 ADC 并采用比特脉冲移位累加（如 `code/test.py` 所示，强砍至 `3` 位 ADC 会使精确值 `(1.0, 7.0)` 劣化为 `[0.0, 5.3333]`）；二是导线寄生电阻压降（`IR drop`）、PCM 电导时间漂移与热噪声将有效精度限制在 `4` 至 `8` 比特，故主要适用于低比特容错推理，难以替代高精度浮点科学计算。

## 近存计算系统架构、软硬协同支持与收益边界

为保留标准数字算术精度并突破片外引脚瓶颈，**近存计算**（PNM）在数据跨出封装引脚之前的芯片内部或模块缓冲层紧邻存储体（bank）部署轻量数字核或单指令多数据流（SIMD）单元，就地吃满比片外通道高 `4` 至 `16` 倍的存储体级聚合内部带宽，并将访存能耗降至片外搬运的五分之一以下，其架构支撑与卸载收益边界如下图所示。

![近存计算（PNM）系统架构支撑与访存受限负载卸载收益边界图。左栏对比主机受限于片外窄通道与近存核在三维堆栈或内存条内部直享高聚合存储体带宽的结构差异，并归纳虚拟地址转换、缓存一致性与数据分块对齐三大系统挑战；右栏依据工作集规模与算术强度划分近存黄金加速区、主机张量算力占优区与主机片上缓存驻留占优区。](fig/pnm_arch_apps.svg){width=94%}

依集成形态（详见第 3.6.6 节三维集成），商用近存硬件分两条路线。一是**二维模块与颗粒内集成**，例如商用 UPMEM PIM[^gomez-upmem] 在 DDR4 颗粒内每个 `64 MiB` 存储体旁集成一颗 `32` 位多线程近存处理器（DPU，配 `64 KiB` 静态暂存器），单台服务器可汇聚 `2560` 核与逾 `2 TB/s` 内部聚合带宽；三星 AxDIMM 与 CXL 近存卡则在缓冲芯片内集成可编程归约引擎聚合多内存列带宽。二是**三维堆叠内存集成**，继混合内存立方体（HMC）在 TSV 堆栈底部叠封逻辑层后，量产的三星 **HBM-PIM**[^lee-hbmpim] 与 SK 海力士 **GDDR6-AiM** 在每层裸片的存储体对旁植入 `16` 通道 `FP16` 乘累加单元，在完全兼容标准显存接口的同时将有效带宽放大 `2` 至 `4` 倍、访存能耗削减逾五成。

[^gomez-upmem]: 商用通用近存硬件 UPMEM PIM 的微架构实测分析详见 Juan Gómez-Luna 等人于 2021 年在 ISPASS 发表的《Benchmarking a New Paradigm, An Experimental Analysis of a Real Processing-in-Memory Architecture》。

[^lee-hbmpim]: 三星商用三维堆叠近存芯片 HBM-PIM 架构与软件栈详见 Sukhan Lee 等人于 2021 年在 ISCA 发表的《Hardware Architecture and Software Stack for PIM Based on Commercial DRAM Technology》。

由于近存核位于主机缓存层次之外，软硬件必须协同解决三项核心架构难题。第一是**跨地址空间虚拟地址转换**，指针链表与图结构存储虚拟地址（第 3.3 节与第 4.1 节），逐跳回主机查页表开销过大；规则张量常采用大页连续物理段与基址偏移映射，不规则指针追踪则需在三维逻辑层配备轻量近存侧 TLB 与硬件页表遍历器并共享主机 IOMMU 页表。第二是**主机与近存侧缓存一致性**，细粒度跨总线嗅探会重新塞满外部通道；商用系统多划定不可缓存区或在启动核函数前批量刷回失效主机脏行，CXL 近存依托 `CXL.cache` 协议按需同步，前沿乐观延迟一致性（如 LazyPIM）则用布隆过滤器记录近存读写签名并在核函数提交时一次性批量验冲突，消除了逾九成一致性流量。第三是**消除跨存储体地址交错打散**，第 3.4.1 节的 `64 B` 缓存行跨体交错会把同一数组切碎洒向多个存储体，迫使单存储体近存核借道主机拼凑数据；运行时库或硬件重映射引擎必须改按近存核私有存储体粒度整块对齐存放数据切片，仅在末尾汇总少量局部归约值。

受内存芯片散热与面积制约，近存核主频仅数百兆赫且缺乏大缓存与重型张量单元。结合第 5.2.3 节屋顶线（Roofline）模型视角，`code/nvm_pim_sim.py` 中的 `evaluate_pnm_offload` 核算了卸载加速比与能效比。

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

如 `code/test.py` 验证，两类负载明确**不宜卸载**，一是大批量稠密矩阵乘（`ops_per_byte = 64.0` 时加速比仅 `0.13x`），受限于近存孱弱峰值算力；二是驻留主机末级缓存的热数据（`16 MiB`、`95%` 命中率时仅 `0.20x`），主机片上 SRAM 更快。反之，当工作集击穿末级缓存（`1 GiB`、`2%` 命中率）、算术强度极低（`ops_per_byte = 1.0`）且归约轻量时，近存计算收获 `3.84` 倍提速与 `4.64` 倍能效增益，典型优势场景涵盖四大领域。一是大语言模型自回归解码（第 8.2 节），小批逐词元生成需流式读取海量权重与键值缓存做矩阵向量乘（GEMV，算术强度仅 `1` 至 `2 FLOP/Byte`），HBM-PIM 可提速两至三倍；二是大规模稀疏图遍历，就近细粒度访存规避缓存失配；三是内存数据库（OLAP）列扫描谓词过滤，仅回传紧凑命中位图或聚合标量；四是推荐系统稀疏嵌入表查表求和，以及高通量基因组短读长比对中的位向量种子预过滤（详见第 9.2.4 节）。

## 本节核心问题参考解答

关于新型非易失存储器物理机理、读写不对称及混合内存权衡。PCM 靠焦耳热脉冲切换低阻晶态与骤冷高阻非晶态，MRAM 靠磁隧道结平行与反平行磁化改变隧穿电阻，ReRAM 靠氧化物导电细丝导通与熔断切换阻态。高密度字节编址 NVM 读延迟接近 DRAM，但写慢、写功耗高且写耐久有限（$10^7$ 至 $10^9$ 次），需借读后差分比较、按需取反的 Flip-N-Write 编码及磨损均衡抑制翻转。混合内存中，DRAM 硬件透明缓存模式对软件零改动且吸收写磨损，但损失 DRAM 可见容量并在未命中时叠加查标签与读 NVM 双重延迟；平面编址加操作系统冷热页分层保留两层总容量且无标签延迟，代价是整页迁移、页表重映射与 TLB 击落开销。

关于持久内存易失缓存崩溃一致性陷阱、保序原语与 CXL 内存池化。处理器多级 SRAM 缓存是易失的，且后台脏行驱逐顺序与程序写入顺序无关，断电易造成新标志指向未刷回旧数据的静默损坏。软件须用 `clwb` 将脏行异步写回电容兜底的控制器 ADR 掉电保护域并保留缓存干净副本，在依赖点插入 `sfence` 顺序栅栏，配合预写日志实现多字段原子更新。CXL 依托 `CXL.mem` 令主机以 `64 B` 缓存行语义跨交换机共享内存池，消除单机核存绑定造成的搁浅内存，并借零核 NUMA 冷热页分层掩蔽 `200` 至 `300 ns` 远端延迟。

关于 DRAM 存内批量运算机理与模拟阻变交叉阵列瓶颈。RowClone 在同子阵列内先激活源行锁存进差分灵敏放大器，再跳过预充电直接开启目标行字线，凭放大器强驱动原位覆写 `32768` 位，将 `4 KiB` 页拷贝或清零提速逾 `11` 倍、节能逾 `70` 倍。Ambit 同步开启三条字线（TRA），凭电荷共享在至少两格为 `1` 时产正压差、至多一格为 `1` 时产负压差，单步算出整行多数表决门 $\text{MAJ}(A,B,C)$，控制行置 `0` 或 `1` 得按位与或，并借双触点单元引出互补位线取反。模拟交叉阵列凭欧姆定律与基尔霍夫电流定律单步汇流完成矩阵向量乘，但高分辨率 ADC 与 DAC 占据宏六至八成面积功耗，且导线压降与电导漂移将有效精度限制在 `4` 至 `8` 比特。

关于近存计算系统架构支持与负载卸载收益边界。近存计算在三维堆栈逻辑层或内存条芯片内紧邻存储体集成轻量数字核，吃满 `4` 至 `16` 倍内部存储体聚合带宽。系统需依托大页段映射或近存轻量 TLB 共享 IOMMU 页表完成虚拟地址转换，通过批量刷回、CXL 一致性或读写签名乐观延迟校验维护缓存一致性，并打破跨体 `64 B` 交错改按近存核私有存储体分块对齐数据。高算术强度稠密矩阵乘与驻留主机缓存的小工作集卸载反而变慢；仅当工作集击穿主机末级缓存、算术强度深处访存受限区且跨体归约轻量时（如大模型解码 GEMV、图遍历、数据库列过滤、推荐嵌入查表与基因组序列预过滤）才能获得显著提速与节能。

## 参考来源

- Onur Mutlu, Saugata Ghose, Juan Gómez-Luna, Rachata Ausavarungnirun，《A Modern Primer on Processing in Memory》，发表于《Foundations and Trends in Electronic Design Automation》，2022 年（系统梳理内存墙根源、存内计算 PUM 与近存计算 PNM 硬件机制及系统挑战的权威综述）。
- Onur Mutlu，苏黎世联邦理工学院公开课程《ETH Zürich Computer Architecture》新型非易失内存与内存计算系列讲次（PCM 主存、持久内存、RowClone、Ambit 与近存架构核心教学材料）。
- Benjamin C. Lee, Engin Ipek, Onur Mutlu, Doug Burger，《Architecting Phase Change Memory as a Scalable DRAM Alternative》，发表于《ISCA》，2009 年；Sangyeun Cho, Hyunjin Lee，《Flip-N-Write, A Simple Deterministic Technique to Improve PRAM Write Performance, Energy and Endurance》，发表于《MICRO》，2009 年。
- Joseph Izraelevitz 等，《Basic Performance Measurements of the Intel Optane DC Persistent Memory Module》，发表于《FAST》，2019 年；Huaicheng Li 等，《Pond, CXL-Based Memory Pooling Systems for Cloud Platforms》，发表于《ASPLOS》，2023 年。
- Vivek Seshadri 等，《RowClone, Fast and Energy-Efficient In-DRAM Bulk Data Copy and Initialization》，发表于《MICRO》，2013 年；Vivek Seshadri 等，《Ambit, In-Memory Accelerator for Bulk Bitwise Operations Using Commodity DRAM Technology》，发表于《MICRO》，2017 年；Ali Shafiee 等，《ISAAC, A Convolutional Neural Network Accelerator with In-Situ Analog Arithmetic in Crossbars》，发表于《ISCA》，2016 年。
- Juan Gómez-Luna 等，《Benchmarking a New Paradigm, An Experimental Analysis of a Real Processing-in-Memory Architecture》，发表于《ISPASS》，2021 年；Sukhan Lee 等，《Hardware Architecture and Software Stack for PIM Based on Commercial DRAM Technology》，发表于《ISCA》，2021 年。
