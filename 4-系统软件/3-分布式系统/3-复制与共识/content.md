# 复制与共识

在真实数据中心机房内，单台服务器的开关电源、固态硬盘、内存条与机柜交换机随时可能发生物理损毁。按商用存储介质 2% 至 4% 的年化故障率推算，一个拥有上千台机器的集群每周都会经历硬件掉线。若关键业务状态仅驻留于单台服务器，一次断电或磁盘坏道便会令整个服务停摆，甚至永久丢失已向客户端确认成功的交易记录。消除单点故障（single point of failure，简称 SPOF，一旦失效便导致整体服务中断的唯一组件）并分摊高并发读流量的基本途径，是在多台物理隔离的服务器上维护同一份数据的冗余拷贝，这一机制称为复制（replication）。

然而，一旦把状态复制到多台机器，第 4.3.1 节揭示的异步网络超时二义性便立刻演化为尖锐的状态协同矛盾。主服务器与备用服务器依靠周期性心跳探测彼此存活性，当核心交换机链路故障引发阻断节点通信的网络分区（network partition）时，两台机器本身均完好运行且各自对一部分客户端可达，却同时观测到对端心跳超时。只要备用服务器误判旧主已崩溃并自行接管写入，新旧两台主节点便会在同一时刻各自接受客户端更新，酿成双方并发改写同一份状态却彼此不知情的脑裂（split-brain）事故。Eric Brewer 提出并由 Seth Gilbert 与 Nancy Lynch 形式化证明的 CAP 定理（consistency, availability, partition tolerance theorem）刻画了这一物理边界[^433-cap-pacelc]，指出在必然可能发生网络分区的分布式存储中，系统无法对所有节点同时兑现第 4.3.2 节定义的线性一致性与百分百读写可用性；Daniel Abadi 归纳的 PACELC 权衡模型（partition-availability-consistency else latency-consistency model）进一步阐明，即便在无分区的正常运行时段，多副本系统依然必须在低读写延迟与强一致性之间作出定量取舍。沿着从主从复制出发、逐步化解延迟抖动、网卡带宽与分区脑裂的演进脉络，分布式系统建立起复制拓扑与共识协议的完整工程体系。

[^433-cap-pacelc]: CAP 猜想由 Eric A. Brewer 在 2000 年 ACM PODC 特邀报告中提出，形式化证明见 Seth Gilbert 与 Nancy Lynch《Brewer's Conjecture and the Feasibility of Consistent, Available, Partition-Tolerant Web Services》（ACM SIGACT News，2002 年）；PACELC 模型见 Daniel J. Abadi《Consistency Tradeoffs in Modern Distributed Database System Design》（IEEE Computer，2012 年）。

## 主从复制与状态机复制

多副本存储最直观的起点是主从复制（primary-backup replication，又称主备复制），集群指定唯一主节点（primary）接待全部写请求并排定更新顺序，其余备节点（backup）按主节点确定的次序应用变更。客户端发起更新后，主节点先将变更顺序写入本地磁盘的预写式日志（write-ahead log，简称 WAL，修改内存表状态前先行顺序落盘的持久化恢复日志），再通过网络发往备节点。主节点向客户端确认成功的时机直接决定了灾难切换时的恢复点目标（recovery point objective，简称 RPO，故障发生时系统最多可能丢失的已确认历史数据量）与客户端感知的往返时延（round-trip time，简称 RTT，报文往返一次的传输与处理耗时），三种确认模式的权衡如下图所示。

![主从异步复制、半同步多数派复制与全同步复制在客户端写延迟、慢节点容忍度及主崩溃丢数据窗口之间的权衡对比。](fig/primary_sync_modes.svg){width=90%}

我们可以算一笔具体的延迟与数据安全账。在配备企业级 NVMe 固态硬盘与 25 Gb/s 以太网的同城园区内，单次本地 WAL 刷盘耗时约 0.15 ms，同机房跨机架 RTT 约 0.2 ms，同城跨园区机房 RTT 约 1.2 ms。采用异步复制（asynchronous replication）时，主节点写完本地 WAL 即在 0.15 ms 内向客户端回包确认，后台线程异步批量推送日志给备节点，远端网络抖动绝不拖慢主节点；但若主节点在每秒 500 MB 的写入洪峰下突发主板供电烧毁，哪怕备节点仅落后 200 ms，高达 100 MB 已向客户端确认成功的交易记录也会永久蒸发，造成 RPO 大于 0 的严重数据丢失并违背线性一致性。全同步复制（synchronous replication）强制主节点集齐全部备节点的落盘确认后才回包，虽能保证 RPO 等于 0，却令每次写入尾延迟受制于最慢的那台备节点；更致命的是，只要任意一台备节点发生内核崩溃或磁盘卡顿，主节点写流程就会被无限阻塞，直至外部控制面介入摘除故障机。生产级高可靠存储因此普遍采用半同步复制（semi-synchronous replication），在 1 主 2 备的 3 副本组内，主节点只需等待最快的 1 台备节点完成 WAL 落盘（连同自身凑满 2 副本多数派）即确认成功。如此一来，客户端写延迟稳定在约 1.5 ms，既能自动屏蔽单台慢备机的尾延迟毛刺或死机故障，又严格保证主节点损毁时至少有 1 台存活备节点完整持有全部已确认更新。

确定确认时机后，第二个工程矛盾集中在跨网传输的数据形态与副本收敛机制上。状态转移复制（state transfer）由主节点直接发送修改后的内存脏页或物理磁盘块（如块设备镜像 DRBD 或虚拟机监视器级容错[^433-smr-ft]），优点是备节点无需解析上层逻辑即可包容任意非确定性二进制指令，缺点是网络带宽消耗极大，一句将十万行账户批量结息的紧凑语句可能迫使主节点跨网卡搬运数百兆字节脏页。操作复制（operation transfer）仅传输引发变更的紧凑指令日志字节流，由各副本在本地独立运算状态变更，能将跨机传输带宽压缩两到三个数量级，成为现代分布式数据库与协调组件的主流路线。

[^433-smr-ft]: 状态机复制综述由 Fred B. Schneider 在《Implementing Fault-Tolerant Services Using the State Machine Approach: A Tutorial》（ACM Computing Surveys，1990 年）中确立；虚拟机指令流容错见 Thomas C. Bressoud 与 Fred B. Schneider《Hypervisor-based Fault Tolerance》（SOSP，1995 年）。

要令独立运算指令的多个副本始终保持逐比特一致，必须遵循状态机复制（state machine replication，简称 SMR）理论，将每个副本构造为纯确定性的复制状态机（replicated state machine，简称 RSM），使其状态转移函数 $\delta(S, c) \to (S', o)$ 完全由当前状态 $S$ 与输入指令 $c$ 唯一决定。状态机复制公理指出，只要全体副本从完全相同的初始状态 $S_0$ 出发，严格按同一全序顺序逐条重放已提交命令日志序列 $\langle c_1, c_2, \dots, c_k \rangle$，则无论各副本底层经历何种报文到达快慢差异，执行完第 $k$ 条指令后必收敛至同一状态 $S_k$ 并产出相同输出。工程上兑现该公理的核心纪律是从状态机执行路径彻底剥离一切本地非确定性输入，包括直接读取本地墙上时钟（如 `gettimeofday()`）、读取硬件随机熵池（如 `/dev/urandom`）、依赖抢占式多线程锁竞争获胜次序或遍历带随机种子的哈希表。哪怕主备物理时钟仅偏差 1 毫秒，一条在状态机内实时读取时钟判定优惠券是否过期的指令也会导致主节点扣款成功而备节点判定失效。定序主节点必须在生成日志前先行求值所有非确定因子，将物理时间戳与随机种子固化为日志条目的显式字面参数，全体副本按序确定性重放，如下图所示。

![状态机复制由主节点前置剥离物理时钟与随机源以保证多副本全序重放收敛，对比网络分区下无仲裁切换引发的双主脑裂分叉。](fig/smr_determinism.svg){width=90%}

即便严格落实了确定性重放与同步确认，朴素主从架构在执行故障切换（failover，主节点失效后提拔备节点接管读写服务的流程）时仍隐藏着致命的脑裂漏洞。如上图下半部分所示，当交换机故障切断主备心跳而两侧节点均存活时，右侧备节点因超时二义性无法区分旧主真断电与中间链路中断。若备节点单凭心跳超时便自行升格为新主，左侧客户端 A 向旧主写入日志槽位 9 的 `x=100` 获得确认，右侧客户端 B 同时向新主写入同一槽位 9 的 `x=200` 同样获得确认，两侧状态机日志在同一位置彻底分叉，事后网络愈合时无论保留哪一侧都会静默抹除另一侧已确认更新。封堵无仲裁脑裂的根本手段是引入法定人数（quorum，完成选主或提交操作所须集齐的最小副本票数集合）保护，规定在总数为 $N$ 的集群中任何分区必须集齐严格过半数的 $\lfloor N / 2 \rfloor + 1$ 票方可升主或提交写入。以下实现对比了确定性状态机重放收敛及无仲裁切换与多数派法定人数的分区表现。

```python
class DeterministicKVStore:
    """确定性复制状态机示例，时间戳由主节点写入日志参数而非各副本读取本地墙上时钟。"""

    def __init__(self):
        self.data = {}

    def apply_entry(self, op, key, val, det_ts):
        """按已提交日志顺序确定性推进状态，杜绝本地时钟与随机源导致副本状态分叉。"""
        if op == "put":
            self.data[key] = (val, det_ts)
        elif op == "append":
            prev_val, _ = self.data.get(key, ("", 0))
            self.data[key] = (prev_val + val, det_ts)
        else:
            raise ValueError(f"unsupported op {op}")
        return self.data[key]


def simulate_split_brain_vs_quorum(total_nodes, side_a_nodes, side_b_nodes):
    """对比网络分区下无仲裁主备切换的双主脑裂与多数派法定人数（Quorum）防脑裂保护。"""
    majority = total_nodes // 2 + 1
    # 无共识仲裁时，两侧主节点各自独立接受写入，导致同一主键产生分叉值
    unquorumed_writes = {"side_a": "val_from_old_primary", "side_b": "val_from_new_primary"}
    # 多数派仲裁下，只有节点数 >= majority 的分区允许提交写入
    quorum_writes = {}
    if side_a_nodes >= majority:
        quorum_writes["side_a"] = "val_from_side_a"
    if side_b_nodes >= majority:
        quorum_writes["side_b"] = "val_from_side_b"
    return {
        "majority_needed": majority,
        "unquorumed_diverged": len(unquorumed_writes) > 1,
        "quorum_active_sides": len(quorum_writes),
        "quorum_commits": quorum_writes,
    }
```

两台独立状态机按序重放携带显式时间戳 1001、1002、1005 的三条日志后，严格收敛至 `("init+deposit50-fee2", 1005)`。在 3 节点集群裂变为 1 对 2 分区时，多数派保护要求至少 2 票，仅放行 2 节点分区继续提交写入，孤立旧主自动停写；而在 5 节点集群遭遇极端对称的 2 对 2 对 1 三向网络断裂时，所有分区均凑不足 3 票法定门槛，两侧活跃分区数为 0，系统宁可暂停接受新写也绝不发生双主脑裂。

## 链式复制与无主法定人数复制

在星型主从拓扑下，单一主节点的网卡出口既要向全部 $N - 1$ 台备机扇出写载荷，又要独自承接线性一致强读。假设每台服务器配备 10 Gb/s 全双工网卡且部署 5 副本（1 主 4 备），主节点每接纳 1 Gb/s 客户端写流量就必须从网卡出口吐出 4 Gb/s 复制流量，导致整个集群的有效写吞吐上限被限制在 2.5 Gb/s，其余 4 台备机的网卡出口却完全闲置。2004 年，Robbert van Renesse 与 Fred B. Schneider 提出链式复制（chain replication，将副本连成有向单链表以点对点流水线传递更新的复制拓扑）[^433-chain-craq]，把 $N$ 台副本排成 $\text{Head} \to \text{Mid}_1 \to \dots \to \text{Tail}$。全部写请求发往首节点（head）定序落盘，沿链逐跳点对点转发至尾节点（tail）；更新抵达尾节点落盘瞬间即宣告全局已提交并由尾节点回复客户端。全部强一致读请求直连尾节点处理，因未抵尾节点的更新均未生效，尾节点单机状态精确等于最新已提交状态，零跨机协调即可兑现线性一致性，同时把 $N - 1$ 倍星型扇出改造为每台节点均衡的 10 Gb/s 进、10 Gb/s 出满带宽流水线。

[^433-chain-craq]: 链式复制见 Robbert van Renesse 与 Fred B. Schneider《Chain Replication for Supporting High Throughput and Availability》（OSDI，2004 年）；CRAQ 见 Jeff Terrace 与 Michael J. Freedman《Object Storage on CRAQ: High-Throughput Chain Replication for Read-Mostly Workloads》（USENIX ATC，2009 年）。

链式复制的故障摘除修复依赖一个底层运行共识协议的外部高可用配置管理服务。由于链上每个节点的已接收更新集合都严格包含其下游后继节点的集合，首节点崩溃时配置服务直接提拔次节点接任新首；尾节点崩溃时直接提拔其前驱接任新尾（该前驱已持有旧尾的全部已提交状态）；中间节点崩溃时通知其前驱与后继直连，由前驱将后继缺失的少量在途更新补齐即可无缝恢复流水线。为进一步突破经典链式复制全部强读集中在单一尾节点的局限，Jeff Terrace 与 Michael J. Freedman 于 2009 年提出分摊查询链式复制（chain replication with apportioned queries，简称 CRAQ），通过多版本干净（clean）与脏（dirty）标记令全链任意副本均可分担线性一致强读，如下图所示。

![链式复制首节点定序写与尾节点提交流水线，以及 CRAQ 区分干净版本本地快路径与并发脏版本回查尾节点的强一致读机制。](fig/chain_craq_pipeline.svg){width=90%}

在 CRAQ 中，新写正向途经前驱节点时追加新版本并暂标为脏态（同时保留上一干净版本）；抵达尾节点落盘提交时直标为干净态并沿链反向逐跳回传确认报文，沿途节点收到反向确认后将其翻转为干净态并裁剪更早旧版本。客户端可向链上任意节点发起强读。若本地最新版为干净态（快路径），证明全链此刻无针对该键的并发未决写入，节点直接本地返回，读多写少工作负载下强读吞吐随副本数 $N$ 近似线性增长；仅当撞上并发写窗口见到脏态（慢路径）时，节点才向尾节点发一笔几字节的轻量查询获取当前已提交版本号 $v_{\text{commit}}$，再从本地多版本列表中取出对应版本返回，既严守线性一致性又免去了尾节点传输大体积对象载荷的开销。以下为 CRAQ 正向写与强一致读的核心实现。

```python
    def write_propagate_to_tail(self, key, val):
        """写请求从头节点沿链条流水传递至尾节点，前驱节点暂标为 Dirty，尾节点落盘即标为 Clean。"""
        ver = self.next_ver.get(key, 0) + 1
        self.next_ver[key] = ver
        for idx in range(self.num_nodes - 1):
            self.nodes[idx].setdefault(key, []).append((ver, val, False))
        # 尾节点收到即全局提交，直接记录为 Clean 并裁剪本键旧版本
        self.nodes[-1][key] = [(ver, val, True)]
        return ver

    def read_linearizable(self, node_idx, key):
        """任意节点服务强一致读，最新版本为 Clean 直接本地返回，为 Dirty 则向尾节点查询提交号。"""
        versions = self.nodes[node_idx].get(key, [])
        if not versions:
            return None, "empty"
        latest_ver, latest_val, is_clean = versions[-1]
        if is_clean:
            return (latest_ver, latest_val), "local_clean"
        # 命中并发在途脏版本，回查尾节点最新已提交版本号以严守线性一致性
        self.tail_queries += 1
        tail_committed_ver, tail_val, _ = self.nodes[-1][key][-1]
        for ver, val, _ in reversed(versions):
            if ver == tail_committed_ver:
                return (ver, val), "tail_version_query"
        return (tail_committed_ver, tail_val), "tail_version_query"
```

在 3 节点 CRAQ 链测试中，版本 1 完成反向确认后，3 台节点的读取全部命中 `"local_clean"` 快路径且尾查询次数为 0；当并发新写版本 2 已在尾节点提交但反向确认尚未抵达中间节点 1 时，读取节点 1 会精确检出脏态并触发 1 次 `"tail_version_query"` 返回已提交的 `(2, "beta")`。

逻辑副本落位到物理数据中心时，若把 3 个副本放进同一机柜，单台顶置交换机（top-of-rack switch，简称 ToR，汇聚单机柜内全部服务器的接入交换机）死机或整柜配电跳闸便会引发相关故障（correlated failure，多个冗余组件因共享底层供电或网络设施而同时掉线的现象）。生产调度器严格按三级故障域实施反亲和放置，第一级同机房跨机架隔离（RTT 约 50 至 200 微秒）防单交换机损毁；第二级同城跨可用区（availability zone，简称 AZ，同城相距数十公里且变电站与双路由光缆彼此独立的机房园区）将 3 副本分置三处，跨区 RTT 仅 0.5 至 2 ms，单个园区断电火灾仍剩 3 分之 2 多数派在线，兼得毫秒级低写延迟与园区级容灾；第三级跨地域多中心布局横跨上千公里抵御区域级灾害，代价是每次同步确认须承担 30 至 80 ms 的广域网光速传播延迟。

在固定领导者或首节点定序路线之外，Amazon Dynamo 与 Apache Cassandra 等高可用存储采用无主复制（leaderless replication，允许客户端直接向任意多个副本并发发起读写并依靠版本号归并冲突的复制架构）[^433-dynamo]。设分片共 $N$ 个跨可用区副本，客户端并发向全部副本发写请求，集齐至少 $W$ 个确认即算写成功；读取时并发访问至少 $R$ 个副本并选取携带最高版本号的数据返回，如下图所示。

[^433-dynamo]: 无主法定人数复制、读修复与默克尔树反熵机制见 Giuseppe DeCandia 等人《Dynamo: Amazon's Highly Available Key-Value Store》（SOSP，2007 年）。

![无主复制跨三可用区满足读写法定人数交集 $W + R > N$ 的抽屉原理保证，配合读修复与后台哈希树反熵同步消除副本陈旧数据。](fig/quorum_leaderless_antientropy.svg){width=90%}

当参数配置满足严格法定人数不等式 $W + R > N$（如 $N = 3, W = 2, R = 2$，或偏重快读的 $W = 3, R = 1$）时，依抽屉原理（pigeonhole principle，又称鸽巢原理，大小之和超过全集容量 $N$ 的两个子集必至少共享一个公共元素），写集合与读集合必重叠至少 $W + R - N \ge 1$ 个交集副本（图中 R2）。即便 R3 因瞬时网络抖动漏写暂留旧值 `v=1`，读取 R2 与 R3 时也必从交集副本 R2 读到最新值 `(v=2, "beta")`。系统运行两套互补机制治愈陈旧副本，一是读修复（read repair），客户端读出新旧版本差异时顺带向落后副本 R3 异步回写新值；二是后台反熵（anti-entropy，副本间周期性交叉比对按键区间构建的默克尔哈希摘要树以定位并补齐冷数据缺失更新的同步过程）。需要警醒的是，$W + R > N$ 无主复制彻底免除了选主停顿（部分 AP 系统还在分区期启用宽松法定人数与提示移交暂存写入），但它不等同于线性一致性。并发写入尚在传输途中（仅落盘 R1 未抵 R2）时，先后两次读取可能分别命中 `{R1, R2}` 与 `{R2, R3}` 而出现新旧值回退；且两个客户端并发更新同一键时缺乏全局唯一定序器支持比较并交换原子事务。要安全实现自动选主、链式配置管理与严格全序原子日志，必须跨越到分布式共识协议。

## 异步共识边界与单决议 Paxos

主从自动选主、链式成员裁定与多副本日志逐槽定序，在理论上全部等价于分布式共识（distributed consensus，一组可能崩溃的节点通过消息传递就单一提议值达成不可撤销一致决议的协同过程）。在崩溃故障模型下，合法共识协议须满足三项核心性质。第一是一致性（agreement），所有未崩溃节点绝不批准两个互不相同的值；第二是有效性（validity），被批准的值必源自某节点的真实提议，排除固定输出常量的平凡伪解；第三是终止性（termination），所有未崩溃节点终将在有限步内获知决议。前两项统称安全性（safety，断言系统永远不会发生错误分叉的不变量），第三项属于活性（liveness，断言系统终能向前推进产出响应的进展保证）。

1985 年，Michael J. Fischer、Nancy A. Lynch 与 Michael S. Paterson 严格证明了 FLP 不可能性定理（Fischer-Lynch-Paterson impossibility theorem）[^433-flp-paxos]，指出在报文传输延迟无上界的纯异步网络中，哪怕底层信道绝不丢包且全集群最多只有 1 台节点可能发生静默崩溃停止故障，也不存在任何能在所有合法调度路径上既绝对保证一致性又必然有限步终止的确定性共识协议。物理根源在于纯异步网络无法区分已崩溃节点与报文在交换机队列中极端慢速排队的存活节点，对手调度总能暂挂关键节点的决定性报文，诱使其余节点超时转向另一分支后再释放挂起报文予以抵消，令集群在尚未锁定决议流向的二价态（bivalent configuration，后续不同消息到达次序仍可引导集群一致决定值 0 或一致决定值 1 的临界全局状态）之间无限拉锯。结合 CAP 与 PACELC 权衡，现代共识系统确立了如下图所示的工程准则。

[^433-flp-paxos]: FLP 不可能性定理见 Michael J. Fischer、Nancy A. Lynch 与 Michael S. Paterson《Impossibility of Distributed Consensus with One Faulty Process》（JACM，1985 年）；部分同步共识见 Cynthia Dwork 等人《Consensus in the Presence of Partial Synchrony》（JACM，1988 年）；Paxos 协议见 Leslie Lamport《The Part-Time Parliament》（ACM TOCS，1998 年）与《Paxos Made Simple》（ACM SIGACT News，2001 年）。

![纯异步网络 FLP 二价态不可能性边界、CAP 与 PACELC 强一致对可用性延迟的取舍，以及部分同步网络“无条件死守安全性、稳定期恢复活性”准则。](fig/flp_cap_boundary.svg){width=90%}

实用 CP 共识系统立足于 Cynthia Dwork 等人提出的部分同步网络模型（partial synchrony，假设网络绝大多数时段处于报文延迟有上界的稳定期，仅在偶发故障期经历无上界异步延迟与分区），严格恪守“无条件死守安全性、在部分同步稳定期恢复活性”准则。协议的安全性证明完全不依赖任何物理时钟或超时边界，无论数据中心遭遇多么恶劣的多重网络分区、丢包、重复投递、乱序到达或断电重启，绝不允许产生双主脑裂或状态分叉；待底层网络恢复有界延迟窗口后，系统借助随机退避超时或稳定领导者在几十毫秒内迅速恢复提交活性。

无时钟假设下死守安全性的算术基石是多数派法定人数交集原理。为容忍最多 $f$ 台服务器崩溃，集群部署奇数 $N = 2f + 1$ 台副本（例如 $f = 1$ 部署 3 副本，$f = 2$ 部署 5 副本；偶数 $2f$ 台副本同样需要 $f + 1$ 票过半数，仅能容忍 $f - 1$ 台崩溃，多花硬件成本却无容错增益且拉高写确认门槛），规定任何批准动作必须集齐至少 $Q = f + 1$ 票。死机 $f$ 台后剩余 $(2f + 1) - f = f + 1$ 台健康副本恰好仍能凑齐多数派推进服务；同时任意两个多数派子集 $Q_1, Q_2$ 按抽屉原理必满足
$$|Q_1 \cap Q_2| = |Q_1| + |Q_2| - |Q_1 \cup Q_2| \ge (f + 1) + (f + 1) - (2f + 1) = 1$$
即任意两个多数派之间必定重叠至少 1 台持久化历史见证节点。

Leslie Lamport 提出的单决议 Paxos（single-decree Paxos，又称 Synod 协议，用于在单个槽位上安全选定唯一决议值的经典两阶段共识算法）由代表客户端发起提案的提议者（proposer）、持久化承诺与投票的接受者（acceptor）以及读取最终决议的学习者（learner）三类角色构成，单台服务器通常兼任三职。每轮提案携带全局唯一且全序递增的提案编号 $n$（常将本地轮次号与节点编号拼接为 $n = \text{round} \times M + \text{node\_id}$，$M$ 大于节点总数）。每台接受者必须在固态硬盘等非易失存储上持久化三个变量，即最高承诺号 `promised_n`、已接受最高提案号 `accepted_n` 与对应已接受提案值 `accepted_v`，崩溃重启后必须原样加载再参与表决，按两阶段推进，如下图所示。

![单决议 Paxos 在 5 副本多数派交集见证节点上的准备承诺阶段、P2c 沿用最高编号已接受值不变式与接受锁定阶段。](fig/paxos_two_phase_safety.svg){width=90%}

第一阶段（准备与承诺）中，提议者挑选高于已知一切编号的新提案号 $n$ 广播 `Prepare(n)`。接受者若见 $n \le \text{promised\_n}$ 则直接拒绝；若见 $n > \text{promised\_n}$，立即持久化刷盘 $\text{promised\_n} \leftarrow n$，承诺今后绝不再接受任何编号严格小于 $n$ 的迟到旧提案，并回传 `Promise(n, accepted_n, accepted_v)` 汇报本地已接受过的最高提案记录。第二阶段（接受与批准）中，提议者集齐至少 $f + 1$ 份 `Promise` 后，严格遵循 P2c 安全不变式确定本轮提案值 $v$，只要这批多数派回包中含有任何非空已接受记录（`accepted_n >= 0`），提议者就绝不可提交自身候选新值，必须无条件从中挑出 `accepted_n` 数值最大的那条记录并沿用其 `accepted_v` 作为本轮提案值 $v$；唯当多数派回包全部为空历史时，提议者才可填入自身业务新值。随后提议者广播 `Accept(n, v)`，接受者核验门卫条件 $n \ge \text{promised\_n}$ 通过后持久化落盘 $(\text{accepted\_n}, \text{accepted\_v}) \leftarrow (n, v)$ 并回复 `Accepted`。一旦 `(n, v)` 被至少 $f + 1$ 台接受者落盘接受，值 $v$ 即告全局正式被选定（chosen）。

用强数学归纳法可严密印证 P2c 沿用最高 `accepted_n` 规则如何抵御残余脏值干扰。设 $(n_0, v_0)$ 已被多数派 $Q_1$ 全部落盘选定，考察任意进入第二阶段的更高编号提案 $n > n_0$，并强归纳假设开区间 $(n_0, n)$ 内所有曾进入第二阶段的提案值皆等于 $v_0$。提案 $n$ 在第一阶段收齐承诺的多数派 $Q_2$ 与 $Q_1$ 必有交集见证节点 `A2`，且 $Q_1$ 成员回复 $n > n_0$ 的 `Prepare(n)` 时已将 `promised_n` 抬至 $n$ 从而封堵了小于 $n$ 的在途慢报文篡改历史，因此 $Q_2$ 全体回包中的最大已接受编号 $n_{\max}$ 必满足 $n_0 \le n_{\max} < n$。考察一组具体的 5 节点时序，假设早期提案 10 仅在单台节点 0 写入 `"uncommitted_v"` 便断网夭折（未达多数派），随后提案 14 在多数派 `{1, 2, 3}` 空历史上成功选定 `"chosen_v"`；当后续提议者以编号 22 访问多数派 `{0, 2, 4}` 时，会同时收到节点 0 汇报的 `(10, "uncommitted_v")` 与交集见证节点 2 汇报的 `(14, "chosen_v")`。由于 $10 < 14 = n_{\max}$，按最大 `accepted_n` 筛选会精准淘汰未提交孤立旧值并沿用 `"chosen_v"`（若 $n_0 < n_{\max} < n$，依归纳假设编号 $n_{\max}$ 提案的值亦为 $v_0$），已选定决议跨一切后续轮次被永久锁定。以下为接受者门卫与 P2c 定值实现。

```python
class PaxosAcceptor:
    """单决议 Paxos（Synod）接受者，持久化维护最高承诺号与最高已接受提案。"""

    def __init__(self, node_id):
        self.node_id = node_id
        self.promised_n = -1
        self.accepted_n = -1
        self.accepted_v = None

    def on_prepare(self, n):
        """第一阶段 Prepare，若提案号严格大于已承诺号则刷新承诺并回传已接受最高提案。"""
        if n > self.promised_n:
            self.promised_n = n
            return True, self.accepted_n, self.accepted_v
        return False, self.promised_n, None

    def on_accept(self, n, v):
        """第二阶段 Accept，仅当提案号不低于当前最高承诺号时持久化接受该提案。"""
        if n >= self.promised_n:
            self.promised_n = n
            self.accepted_n = n
            self.accepted_v = v
            return True
        return False


def paxos_prepare_phase(acceptors, target_ids, n):
    """执行 Paxos 第一阶段并根据 P2c 安全不变式选定第二阶段必须沿用的提案值。"""
    promises = []
    for idx in target_ids:
        ok, acc_n, acc_v = acceptors[idx].on_prepare(n)
        if ok:
            promises.append((acc_n, acc_v))
    if len(promises) <= len(acceptors) // 2:
        return False, None, False
    # 关键安全铁律，若多数派回包中存在已接受值，必须沿用 accepted_n 最大的那个值
    highest_acc_n, adopted_v = max(promises, key=lambda item: item[0])
    if highest_acc_n >= 0:
        return True, adopted_v, True
    return True, None, False
```

单决议 Paxos 直接逐槽用于高吞吐状态机日志会撞上两道工程障碍。第一是双提议者活锁（dueling proposers livelock），正是 FLP 二价态拉锯在具体协议上的体现，提议者 P1 完成 `Prepare(11)` 尚未发出 `Accept(11)` 时被 P2 的 `Prepare(12)` 抢先刷新 `promised_n` 至 12，导致 `Accept(11)` 全军覆没，P1 随即重试 `Prepare(21)` 又废掉 P2 的 `Accept(12)`，双方交替抬高门槛却零指令提交；第二是通信成本，逐条指令跑满两阶段需消耗 2 RTT 与两次同步刷盘。通过随机化退避选出唯一稳定领导者来批量摊销第一阶段开销，成为实用共识系统的必由之路。

## 视图戳复制与大规模共识存储

为消除双提议者活锁并将稳态日志复制压缩至 1 RTT，工业界发展出数学同构的多决议 Paxos（Multi-Paxos，稳定领导者当选时一次性用全局 `Prepare` 预取后续无限日志槽位承诺从而稳态单轮提交的共识协议）与视图戳复制（Viewstamped Replication，简称 VR，Brian M. Oki 与 Barbara Liskov 于 1988 年独立提出、2012 年发表精炼版的状态机复制共识协议）[^433-vr-storage]。VR 直接在状态机层维护单调递增的视图号 `view`（$v = 0, 1, 2, \dots$，映射确定当前主节点 $p = v \bmod N$）与严格连续无空洞的操作序号 `op_num`，其清晰的阶段划分直接启发了第 4.3.4 节的 Raft 协议，整体机制与大规模存储扩展架构如下图所示。

[^433-vr-storage]: 视图戳复制见 Brian M. Oki 与 Barbara H. Liskov《Viewstamped Replication》（ACM PODC，1988 年）及 Barbara Liskov 与 James Cowling《Viewstamped Replication Revisited》（MIT CSAIL，2012 年）；生产共识存储见 Mike Burrows《The Chubby Lock Service》（OSDI，2006 年）与 James C. Corbett 等人《Spanner: Google's Globally-Distributed Database》（OSDI，2012 年）。

![视图戳复制在稳定视图下的 1 RTT 单轮提交与主崩溃视图切换权威日志选定，以及大规模分布式存储突破单共识组吞吐瓶颈的两类架构。](fig/vr_sharded_consensus.svg){width=90%}

在 VR 正常模式（`status == "NORMAL"`）下，稳定主节点完全免除准备阶段，为客户端写请求分配紧接末尾的连续 `op_num` 追加进本地日志，并单轮广播 `PrepareOp(v, cmd, op_num, commit_num)`（对应 Multi-Paxos 第二阶段的 `Accept` 报文）。备节点核验当前视图一致且本地前 `op_num - 1` 条日志连续无空洞后，追加落盘并回传 `PrepareOk`；主节点集齐 $f$ 台备机确认（连同自身满 $f + 1$ 多数派）即将 `commit_num` 推进至 `op_num`，执行状态机并回复客户端，全程仅需 1 RTT，备节点则借下一笔复制报文或周期性心跳捎带的 `commit_num` 跟进执行状态机。

当主节点断电或遭遇网络隔离触发备节点超时后，集群转入视图切换模式（`status == "VIEW_CHANGE"`）。备节点将本地视图升至 $v + 1$ 以封堵旧视图任何滞留报文，向新主 $p' = (v + 1) \bmod N$ 发送携带 `(last_normal_view, log, commit_num)` 的 `DoViewChange`。考察 3 副本集群 `{0, 1, 2}` 的切换过程，假设视图 0 的主节点 0 先后将 `"set k=10"` 与 `"set k=20"` 复制至多数派提交，随后在尝试写第 3 条 `"set k=999_isolated"` 时突发网络隔离仅写进节点 0 本地日志。此时存活多数派 `{1, 2}` 触发视图切换进入视图 1（新主为节点 1），因旧视图一切已提交操作必在多数派无空洞落盘，新主收齐 `{1, 2}` 的日志后按词典序挑选 `(last_normal_view, len(log))` 最大的日志广播接管，既无损保全已提交的前 2 条指令，又在旧主恢复归队时干净截断其未提交的 `"set k=999_isolated"` 孤立脏尾，随即在视图 1 继续以 1 RTT 单轮提交新指令 `"set k=30"`。以下为 VR 稳态单轮复制与视图切换实现。

```python
    def replicate_normal_op(self, view, cmd, reachable_ids):
        """正常模式下主节点免除第一阶段，单轮广播 PrepareOp 收齐多数派即推进 commit_num。"""
        p_id = self.primary_id(view)
        primary = self.replicas[p_id]
        if p_id not in reachable_ids or primary.view != view or primary.status != "NORMAL":
            return {"committed": False, "op_num": len(primary.log), "rtts": 0}

        primary.log.append((view, cmd))
        op_num = len(primary.log)
        acks = 1  # 主节点自身计 1 票
        for rid in reachable_ids:
            if rid == p_id:
                continue
            rep = self.replicas[rid]
            if rep.view == view and rep.status == "NORMAL" and len(rep.log) == op_num - 1:
                rep.log.append((view, cmd))
                rep.commit_num = max(rep.commit_num, primary.commit_num)
                acks += 1

        if acks >= self.majority:
            primary.commit_num = op_num
            for rid in reachable_ids:
                if rid != p_id and self.replicas[rid].view == view:
                    self.replicas[rid].commit_num = op_num
            return {"committed": True, "op_num": op_num, "rtts": 1}
        return {"committed": False, "op_num": op_num, "rtts": 1}

    def run_view_change(self, new_view, quorum_ids):
        """主节点故障后执行视图切换，从多数派日志中选取最新正常视图的最长日志接管服务。"""
        if len(quorum_ids) < self.majority:
            raise RuntimeError("view change requires at least a majority quorum")
        new_p = self.primary_id(new_view)
        if new_p not in quorum_ids:
            raise RuntimeError("new view primary must be reachable in quorum_ids")

        do_vc_msgs = []
        for rid in quorum_ids:
            rep = self.replicas[rid]
            if rep.view >= new_view:
                raise RuntimeError("new_view must strictly exceed current view")
            rep.status = "VIEW_CHANGE"
            rep.view = new_view
            do_vc_msgs.append((rep.last_normal_view, list(rep.log), rep.commit_num))

        # 依据最高最后正常视图号与最长日志长度选出权威日志，截断少数派孤立未提交脏尾
        _, best_log, _ = max(do_vc_msgs, key=lambda item: (item[0], len(item[1])))
        best_commit = max(item[2] for item in do_vc_msgs)

        for rid in quorum_ids:
            rep = self.replicas[rid]
            rep.log = list(best_log)
            rep.commit_num = best_commit
            rep.last_normal_view = new_view
            rep.status = "NORMAL"
        return {"new_primary": new_p, "log_len": len(best_log), "commit_num": best_commit}
```

当存储规模迈向百 TiB 乃至百 PB 级时，单一 3 副本或 5 副本共识组会立刻撞上单机物理瓶颈。组内全部写流量必须经唯一主节点的单块网卡接收、扇出并落盘，且每台成员都保存全量镜像；往同一共识组增加第 7 台、第 9 台机器不仅零容量增益，反而抬高多数派确认延迟，大块文件载荷写入共识 WAL 更会造成沉重的双写磁盘放大。现代生产存储因此分化出前图右栏的两大横向扩展架构。第一类是控制面与数据面解耦（如 GFS、HDFS 与云原生块存储），部署 3 至 5 节点轻量共识协调服务（Chubby、ZooKeeper、etcd）仅存命名空间元数据、链式拓扑配置与授予主控节点的互斥租约（lease，带严格物理时钟有效期的排他领导权凭证，租约期内无需逐笔投票即可安全提供强一致主读），而 64 MiB 级大块数据绕开共识日志直走高带宽链式或纠删码数据管道。第二类是分片多共识组并行（Multi-Raft 或 Multi-Paxos Groups，如 Google Spanner、TiKV 与 CockroachDB），例如将 100 TiB 全局键值空间按键区间自动切分为约 40 万个 256 MiB 的细粒度数据分片，每个分片独立组建跨可用区 3 副本共识组，并将 40 万个分片主节点均匀打散在数百台物理服务器上并行处理读写，兼得单分片秒级自动容灾与全集群吞吐容量的线性横向扩展。奠定了状态机复制与多数派共识的数学安全基石后，第 4.3.4 节将深入单个工业级共识引擎内部，完整拆解 Raft 选举定时器、日志快速回退、持久化状态快照、不停机动态成员变更与分布式协调锁服务的工程实现。

## 参考来源

| 来源类型 | 文献或课程名称 | 核心技术贡献与对应内容 |
|---|---|---|
| 学术论文 | Fred B. Schneider, *Implementing Fault-Tolerant Services Using the State Machine Approach: A Tutorial*, ACM Computing Surveys 22(4), 1990 | 确立确定性状态机复制（SMR）收敛公理与本地非确定性输入剥离准则 |
| 学术论文 | Seth Gilbert, Nancy Lynch, *Brewer's Conjecture and the Feasibility of Consistent, Available, Partition-Tolerant Web Services*, ACM SIGACT News 33(2), 2002; Daniel J. Abadi, *Consistency Tradeoffs in Modern Distributed Database System Design*, IEEE Computer 45(2), 2012 | 给出异步与部分同步网络下 CAP 定理的形式化证明及正常态延迟与一致性权衡的 PACELC 模型 |
| 学术论文 | Robbert van Renesse, Fred B. Schneider, *Chain Replication for Supporting High Throughput and Availability*, OSDI, 2004; Jeff Terrace, Michael J. Freedman, *Object Storage on CRAQ*, USENIX ATC, 2009 | 提出首写尾读链式复制流水线、故障节点摘除修复与 CRAQ 干净及脏多版本分摊线性一致读 |
| 学术论文 | Giuseppe DeCandia et al., *Dynamo: Amazon's Highly Available Key-Value Store*, SOSP, 2007 | 系统阐述无主复制 $W + R > N$ 读写法定人数交集、读修复与默克尔哈希树后台反熵同步 |
| 学术论文 | Michael J. Fischer, Nancy A. Lynch, Michael S. Paterson, *Impossibility of Distributed Consensus with One Faulty Process*, JACM 32(2), 1985; Leslie Lamport, *The Part-Time Parliament*, ACM TOCS 16(2), 1998 & *Paxos Made Simple*, ACM SIGACT News 32(4), 2001 | 证明纯异步网络单崩溃节点下确定性共识的 FLP 不可能性边界，建立多数派交集与 Paxos P2c 安全不变式 |
| 学术论文 | Brian M. Oki, Barbara H. Liskov, *Viewstamped Replication*, ACM PODC, 1988; Barbara Liskov, James Cowling, *Viewstamped Replication Revisited*, MIT-CSAIL-TR-2012-021, 2012 | 提出基于单调视图号与连续无空洞操作日志的 1 RTT 稳态复制及最高正常视图最长日志切换机制 |
| 教材与公开课 | Martin Kleppmann, *Designing Data-Intensive Applications*, O'Reilly, 2017; MIT 6.5840 (原 6.824) *Distributed Systems* (Lectures 4, 9, 17) | 梳理主从复制、无主法定人数复制、共识安全性边界以及 Spanner 分片多共识组存储工程实践 |
