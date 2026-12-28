# 复制与共识

在第 4.3.1 节剖析的独立部分失效与远程过程调用机制，以及第 4.3.2 节建立的逻辑时钟与线性一致性模型之上，分布式系统已具备跨节点可靠收发单笔请求并界定外部强一致读写顺序的标尺。然而在真实数据中心内，单台服务器的电源、固态硬盘、内存乃至机柜交换机随时可能损毁。若关键状态仅驻留于单机，一次断电便会导致服务中断甚至永久丢失已确认数据。消除单点故障（Single Point of Failure，简称 SPOF）并分摊高并发读流量的根本途径是在多台物理隔离的服务器上维护冗余副本，即**复制**（Replication）。一旦引入多副本，第 4.3.1 节揭示的异步网络超时二义性便演化为棘手的状态协同难题——当主备心跳超时中断时，存活节点无法单凭传输层判断对端究竟已彻底宕机，还是仅遭遇跨交换机网络分区且仍在接待客户端；盲目提拔新主必将酿成两个主节点同时改写同一数据的灾难。如何在掩蔽节点崩溃的同时严防状态分叉并对外兑现线性一致性，正是本小节探讨的核心问题。

本小节预先明确三点讨论约定。第一，全节立足于数据中心信任域下的崩溃恢复故障模型与部分同步网络假设，恶意伪造报文的拜占庭容错留待第 4.3.10 节讲授；第二，确定性状态机、主备分区脑裂对比、分摊查询链式复制、单决议 Paxos 与视图戳复制均在配套仓库 `code/replication_consensus.py` 中提供纯标准库教学仿真实现，由 `code/test.py` 定量核验；第三，本小节聚焦状态机复制范式、链式拓扑以及 Paxos 与视图戳复制的共识本质，Raft 的选举定时器、日志快照、动态成员变更与租约协调服务将在第 4.3.4 节专门展开。全节按四步脉络递进推进，整体逻辑结构如下图所示。

![本小节的逻辑结构导图。围绕异步分区与节点崩溃下如何掩蔽单机故障、杜绝双主脑裂并维持多副本强线性一致性这一核心问题，依次展开确定性复制状态机与主备脑裂根源、链式复制流水线与 CRAQ 分摊强读及跨故障域副本布局、FLP 不可能性与多数派交集下的单决议 Paxos 两阶段协议，以及视图戳复制单轮正常态提交与大规模分片共识存储架构。](fig/roadmap.svg){width=94%}

第一部分将建立确定性复制状态机公理，说明为何必须剥离本地物理时钟与随机源等非确定性输入，对比状态转移复制与操作日志复制的带宽边界，剖析主备同步复制与异步复制的数据丢失窗口，并揭示无共识仲裁的主备切换在网络分区下触发双主脑裂的根源。

第二部分将介绍头尾职责分离的链式复制流水线拓扑，阐明分摊查询链式复制（CRAQ）如何区分干净版本与并发在途脏版本以令全链副本分担线性一致强读，并分析机架、可用区与地域三级故障域反亲和副本布局对相关故障容灾与跨区延迟的权衡。

第三部分将界定分布式共识的一致性、有效性与终止性三项性质，阐释纯异步网络下的 FLP 不可能性定理及“安全绝对优先、部分同步恢复活性”工程准则，基于鸽巢原理证明 $2f + 1$ 副本多数派交集性质，并拆解单决议 Paxos 两阶段协议中沿用最高编号已接受值的安全铁律与双提议者活锁。

第四部分将跨越至连续日志流上的 Multi-Paxos 与视图戳复制（Viewstamped Replication），推演稳定主节点单轮网络往返的高效日志追加及视图切换最长日志恢复流程，最后阐明大规模存储系统规避单共识组瓶颈的控制面解耦与分片多共识组两大架构。

读完本小节，读者应当能够陈述确定性复制状态机的收敛条件及非确定性剥离方法，对比状态转移与操作复制、同步主备与异步主备，解释无仲裁主备切换触发双主脑裂的原因；能够推演链式复制与 CRAQ 干净及脏版本读取流程，设计规避顶置交换机相关故障的跨可用区副本布局；能够复述共识三性质与 FLP 定理启示，证明多数派交集定理，手算单决议 Paxos 沿用最高编号已接受值的过程并解释双提议者活锁；能够说明视图戳复制单轮提交与视图切换机理，并解释生产级存储采用控制面解耦或分片多共识组的理由（正文末尾附有简明参考解答，供学完对照自检）。

## 复制状态机与主备复制

将多台服务器组织成对外表现如单一高可靠机器的理论框架是**状态机复制**（State Machine Replication，简称 SMR），其载体称为**复制状态机**（Replicated State Machine，简称 RSM）[^smr-ft]。确定性状态机由状态集、输入指令集、输出集及纯确定转移函数 $\delta(S, c) \to (S', o)$ 构成。状态机复制公理指出，只要全体副本从完全相同的初始状态 $S_0$ 出发，严格按完全相同的顺序逐条执行同一已提交输入指令日志序列 $\langle c_1, c_2, \dots, c_k \rangle$，则无论各副本底层经历何种网络延迟差异，执行完第 $k$ 条指令后必然演进至逐比特一致的状态 $S_k$ 并产出相同输出。

[^smr-ft]: 状态机复制形式化理论综述由 Fred B. Schneider 在《Implementing Fault-Tolerant Services Using the State Machine Approach, A Tutorial》（ACM Computing Surveys，1990 年）中确立；主备虚拟机容错参见 Thomas C. Bressoud 与 Fred B. Schneider《Hypervisor-based Fault Tolerance》（SOSP，1995 年）。

在工程代码中兑现该公理，必须彻底剥离状态机执行路径上的一切**本地非确定性来源**（Non-determinism），包括直接读取本地墙上时钟（如 `gettimeofday()`）、读取本地硬件随机源（如 `/dev/urandom`）、依赖内核抢占式多线程并发调度次序或依赖虚拟内存指针哈希顺序。一旦此类操作混入状态机，相同指令日志也会因毫秒级时钟偏差或线程交错而令主备状态分叉。标准解法是由定序主节点在生成日志条目之前先行求值所有非确定因子，将时间戳与随机种子作为显式字面参数写入日志条目（如把 `expire_now(k)` 固化为 `set_expire_at(k, ts=1735392000)`），全体副本按日志顺序单线程或按确定性依赖图重放。

围绕跨网传输“变更后的状态块”还是“引发变更的指令”，复制分为两条路线。**状态转移复制**（State Transfer）由主节点直接推送修改后的完整快照、脏内存页或物理磁盘块（如 VMware Fault Tolerance 虚拟机监视器容错或块镜像 DRBD），优点是能包容任意非确定性二进制指令，代价是网络带宽消耗极大，一句修改十万行的命令需跨网搬运数百兆字节脏页。**操作复制**（Operation Transfer，即**复制日志** Replicated Log）仅传输紧凑的确定性操作指令字节流，由各副本独立运算状态转移，将跨机带宽压缩数个数量级，成为现代分布式协调与数据库内核的主流选择，代价正是必须恪守执行确定性。

在拓扑结构上，最基础的形态是如下图所示的**主备复制**（Primary-Backup Replication）。集群指定唯一**主节点**（Primary）接待写请求并排定日志顺序，其余**备节点**（Backup）被动接收并按序重放日志。

![确定性复制状态机公理与主备复制模式以及网络分区下无仲裁切换引发双主脑裂机制图。左栏展示主节点将物理时钟与随机源剥离固化为显式日志参数，使主备确定性状态机从同一初态演进至严格相同的状态，并对比操作日志复制与状态转移复制、同步复制与异步复制的工程权衡；右栏展示跨区心跳中断但两侧均存活时，备节点单凭超时自行升主导致新旧两主在同一日志槽位落盘冲突指令并对外双双确认成功的双主脑裂事故。](fig/rsm_split_brain.svg){width=94%}

按主节点向客户端回包确认的时机，主备复制分为两类。**同步复制**（Synchronous Replication）要求主节点写完本地预写式日志（WAL）后，必须等待备节点同样落盘确认才向客户端回包，保证**零已确认数据丢失**（恢复点目标 `RPO = 0`）；但写尾延迟受最慢备节点拖累，且朴素全同步下任一备节点宕机都会阻塞主节点写入，直至外部控制面摘除故障备机。**异步复制**（Asynchronous Replication）在主节点本地落盘后即刻回包客户端，后台异步推送日志给备节点，写延迟极低且不受远端抖动阻塞；然而一旦主节点突发不可恢复的磁盘损毁，已向客户端确认却尚未传抵备节点的尾部日志窗口便永久丢失，违背线性一致性。

主备复制最严峻的隐患在于无共识仲裁的**故障切换**（Failover）。如前图右栏所示，设 `Primary 1` 与 `Backup` 仅凭心跳互探存活性，当交换机链路故障引发阻断主备通信的**网络分区**（Network Partition）而两机各自存活并对部分客户端可达时，受第 4.3.1 节超时二义性制约，`Backup` 无法区分“`Primary 1` 已断电宕机”与“中间链路中断但旧主仍在线”。若 `Backup` 单凭心跳超时自行升主为 `Primary 2`，集群即刻陷入**双主脑裂**（Split-Brain）——客户端 A 向旧主写入第 `9` 号槽位 `x = 100` 获确认，客户端 B 向新主写入同一第 `9` 号槽位 `x = 200` 亦获确认，日志彻底分叉且事后无论保留哪一侧都会抹除已确认更新。配套代码 `code/replication_consensus.py` 仿真了确定性状态机收敛及无仲裁脑裂对比多数派保护。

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

如 `code/test.py` 验证，两副本重放带显式时间戳日志后严格收敛至 `("init+deposit50-fee2", 1005)`；`3` 节点集群裂变为 `1` 对 `2` 分区时，无仲裁切换触发双侧分叉，而要求至少 `2` 票的多数派保护则仅放行多数派一侧写入。

## 链式复制与副本布局

在星型主备同步拓扑中，单一主节点既要向全部 $N - 1$ 台备机扇出广播写载荷，又要独自承接强一致读请求，主节点网卡出口带宽极易成为瓶颈。2004 年，Robbert van Renesse 与 Fred B. Schneider 提出**链式复制**（Chain Replication）[^chain-craq]，将 $N$ 个副本排列为有向流水线 $\text{Head} \to \text{Mid}_1 \to \dots \to \text{Tail}$。所有写请求进入**头节点**（Head）定序落盘，沿链逐跳**流水线传递**（Pipelining）至**尾节点**（Tail）；更新在尾节点落盘应用的瞬间即宣告**全局已提交**（Committed）并由尾节点回复客户端。与此同时，**所有读请求直接发往尾节点**——因只有抵达尾节点的更新才算生效，尾节点单机状态天然精确等于最新已提交状态，零跨机协调即可单点兑现**线性一致性**，同时将主备星型扇出改造为均衡的点对点中继流水线。节点崩溃时，由底层运行共识协议的外部**高可用配置管理服务**摘除故障节点，头死则次节点接任，尾死则前驱节点接任，中间节点死则前驱直连后继并补齐在途更新。

[^chain-craq]: 链式复制由 Robbert van Renesse 与 Fred B. Schneider 在《Chain Replication for Supporting High Throughput and Availability》（OSDI，2004 年）中提出；CRAQ 由 Jeff Terrace 与 Michael J. Freedman 在《Object Storage on CRAQ, High-Throughput Chain Replication for Read-Mostly Workloads》（USENIX ATC，2009 年）中发表。

经典链式复制的短板在于全部强读压在单一尾节点上，读吞吐无法随副本数 $N$ 扩展。为此，Jeff Terrace 与 Michael J. Freedman 于 2009 年提出**分摊查询链式复制**（Chain Replication with Apportioned Queries，简称 **CRAQ**），令全链所有节点均可分担线性一致强读，机制如下图所示。

![链式复制流水线与 CRAQ 分摊线性一致读以及跨故障域反亲和副本布局权衡图。左栏展示写请求沿头节点、中间节点至尾节点正向流水传递且尾节点反向回传提交确认 ACK，CRAQ 借此区分可直接任意节点本地返回的干净版本快路径与并发写期间需回查尾节点最新已提交版本号的脏版本慢路径；右栏对比同机架集中放置遭遇顶置交换机断电引发相关故障团灭的反例，以及同城三可用区与跨地域三中心反亲和放置的容灾与延迟权衡。](fig/chain_craq_placement.svg){width=94%}

CRAQ 在各节点上为每个键维护多版本记录，区分**干净态**（Clean）与**脏态**（Dirty）。新写正向流经前驱节点时追加新版本并暂标为**脏态**（同时保留上一干净版本）；更新抵达尾节点落盘提交时直接记为**干净态**，并沿链反向逐跳发回确认 `ACK`；前驱节点收到 `ACK` 后将该版本翻转为**干净态**并裁剪更早旧版本。客户端可向**链上任意节点**发起强一致读。若目标键在本地的最新版本为**干净态**（快路径），说明全链无并发在途写，节点直接本地返回该值，读多写少场景下强读吞吐随 $N$ 线性扩展；仅当本地最新版本处于并发写途中的**脏态**（慢路径）时，该节点才向尾节点发一笔极短的**版本查询**（Version Query）获取当前已提交版本号 $v_{\text{commit}}$，再从本地返回对应版本数据，既严守线性一致性又大幅减轻尾节点带宽负担。配套代码 `code/replication_consensus.py` 实现了完整 CRAQ 读写路径。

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

在 `code/test.py` 测试中，`v1` 反向确认后 `3` 台节点均以零回查快路径本地返回；并发写入 `v2` 尚未完成反向确认时，读中间节点自动触发 `1` 次版本查询并精确返回已提交的 `(2, "beta")`。

逻辑多副本最终必须映射至物理机房位置。若将 `3` 个副本放进同一机柜，单台**顶置交换机**（Top-of-Rack Switch，简称 ToR）死机或整柜配电跳闸便会引发**相关故障**（Correlated Failure）令全组副本同时离线。生产调度器按三级物理**故障域**执行**反亲和副本放置**（Anti-affinity Placement）。第一级**跨机架反亲和**将同组副本隔离在不同机架交换机下（往返 `50~200` 微秒）；第二级**同城跨可用区反亲和**（Availability Zone，简称 AZ）将三副本部署在同城相距数十公里、供电制冷光缆彼此独立的三个园区机房（往返仅 `0.5~2 ms`），单机房火灾断电仍剩 `2/3` 多数派在线，兼得低写延迟与园区级容灾；第三级**跨地域多中心布局**（Region）横跨上千公里抵御区域级灾难，但每次同步提交均需承担 `30~80 ms` 的广域网光速往返延迟。

## 共识与 Paxos

无论是主备切换中“安全裁定唯一新主”、链式复制中“权威维护头尾成员”，还是多副本直接就每一日志槽位的指令达成一致，底层均归结为**分布式共识**（Distributed Consensus）。一组节点各自提议候选值，合法的共识协议须满足三项性质。一是**一致性**（Agreement，属安全性 Safety），所有非故障节点绝不批准两个不同的值；二是**有效性**（Validity，属安全性），被批准的值必源自某节点的真实提议，排除硬编码常量的平凡伪解；三是**终止性**（Termination，属活性 Liveness），所有非故障节点终将在有限步内获知决议。

在无延迟上界的纯异步网络中能否同时兑现上述三性质？1985 年，Michael J. Fischer、Nancy A. Lynch 与 Michael S. Paterson 证明了 **FLP 不可能性定理**（FLP Impossibility Theorem）[^flp-paxos]——**在纯异步网络模型中，即便消息不丢失且全网至多只有 1 个节点可能发生崩溃停止故障，也不存在任何能在所有合法执行路径上既绝对保证一致性又必然有限步终止的确定性共识协议**。物理根源在于纯异步网络无法区分“已崩溃节点”与“报文极端慢速排队的存活节点”，对手调度总能延迟关键报文令系统在偏向两类结果的**二价态**（Bivalent Configuration）间无限拉锯。为此，实用共识系统统一立足**部分同步网络模型**（Partial Synchrony），确立**无条件死守安全性、在部分同步稳定期恢复活性**的黄金准则——无论网络遭遇多恶劣的多重分区、丢包、乱序或重启，绝不违背安全性产生脑裂分叉；一旦网络恢复有界延迟稳定窗口，依靠随机化超时或稳定领导者在毫秒级恢复活性。

[^flp-paxos]: FLP 不可能性定理由 Michael J. Fischer、Nancy A. Lynch 与 Michael S. Paterson 在《Impossibility of Distributed Consensus with One Faulty Process》（JACM，1985 年）中证明；部分同步共识参见 Cynthia Dwork、Nancy A. Lynch 与 Larry Stockmeyer《Consensus in the Presence of Partial Synchrony》（JACM，1988 年）；Paxos 协议由 Leslie Lamport 在《The Part-Time Parliament》（ACM TOCS，1998 年）及《Paxos Made Simple》（ACM SIGACT News，2001 年）中提出。

封堵分区脑裂的算术基石是**多数派法定人数交集原理**（Majority Quorum Intersection）。为容忍至多 $f$ 台节点崩溃，集群部署 $N = 2f + 1$ 台副本，要求任何选主或批准动作必须集齐至少 $Q = f + 1$ 台副本组成的**多数派法定人数**（Quorum）。一方面，死机 $f$ 台后仍剩 $(2f + 1) - f = f + 1$ 台存活节点维持服务（偶数 $2f$ 副本同样需 $f + 1$ 票，仅容忍 $f - 1$ 台崩溃，白耗资源无额外容错增益）；另一方面，依**鸽巢原理**（Pigeonhole Principle），任意两个大小不少于 $f + 1$ 的多数派子集 $Q_1, Q_2$ 必满足
$$|Q_1 \cap Q_2| = |Q_1| + |Q_2| - |Q_1 \cup Q_2| \ge (f + 1) + (f + 1) - (2f + 1) = 1$$
即**任意两个多数派必共享至少一个公共节点**（推广到读写法定人数则为 $R + W > N$）。如下图所示，网络任意分区至多只有一侧能凑足多数派，而跨轮次多数派交集中的公共节点（图中 `A2`）充当持久化历史见证人。

![FLP 边界与多数派法定人数交集以及单决议 Paxos 两阶段与 P2c 安全铁律图。左栏展示纯异步 FLP 限制下严守安全性并在部分同步期保活性的工程铁律，以及 5 副本集群中批准历史提案的多数派 Q1 与新轮次多数派 Q2 依鸽巢原理必共享至少一个公共见证节点 A2；右栏展示单决议 Paxos 的 Prepare/Promise 与 Accept/Accepted 两阶段消息流、提议者无条件沿用最高 accepted_n 已接受值的 P2c 安全不变式，以及双提议者交替抢占活锁。](fig/paxos_quorum_synod.svg){width=94%}

Leslie Lamport 提出的**单决议 Paxos**（Single-Decree Paxos，又称 **Synod**）协议在单槽位上安全批准唯一决议值。协议包含发起提案的**提议者**（Proposer）、持久化投票的**接受者**（Acceptor）与读取结果的**学习者**（Learner）三类角色（工程中单台服务器常兼任三职）。每个提案携带全局唯一且全序递增的**提案编号** $n$（常按 $n = \text{round} \times M + \text{node\_id}$ 拼接，其中 $M$ 大于节点总数）。每台接受者在稳定存储上持久化三个变量，即最高承诺号 `promised_n`、已接受最高提案号 `accepted_n` 及已接受提案值 `accepted_v`，按两阶段交互推进。

**第一阶段（准备与承诺，Phase 1）**中，提议者选新编号 $n$ 向接受者广播 `Prepare(n)`。接受者若见 $n \le \text{promised\_n}$ 则直接拒绝；若 $n > \text{promised\_n}$，立即持久化更新 $\text{promised\_n} \leftarrow n$（承诺绝不再接受编号 $< n$ 的迟到旧提案），并回传 `Promise(n, accepted_n, accepted_v)` 汇报本地已接受过的最高编号提案。

**第二阶段（接受与批准，Phase 2）**中，提议者收齐多数派（$\ge f + 1$）`Promise` 后，严格按 **Paxos P2c 安全不变式**确定提案值 $v$——**只要这批多数派 `Promise` 中含有任何非空的已接受记录，提议者绝不能自行提新值，必须无条件沿用其中 `accepted_n` 最大的那条记录对应的 `accepted_v`**；唯当多数派全部为空历史时，提议者才可启用自身业务候选值！随后广播 `Accept(n, v)`；接受者核验 $n \ge \text{promised\_n}$ 通过后，持久化落盘 $(\text{accepted\_n}, \text{accepted\_v}) \leftarrow (n, v)$ 并回复 `Accepted`。一旦某提案 `(n, v)` 被多数派落盘接受，值 $v$ 即告全局**已选定**（Chosen）。

我们可以用强归纳法验证该定值规则为何无懈可击。设 $(n_0, v_0)$ 已被多数派 $Q_1$ 选定，分析此后任意更高编号 $n > n_0$ 的提案，并归纳假设区间 $(n_0, n)$ 内所有进入第二阶段的提案值皆为 $v_0$。编号 $n$ 的第一阶段多数派 $Q_2$ 与 $Q_1$ 必有交集节点 $A_{\text{witness}}$，且 $Q_1$ 成员回复 $n > n_0$ 的 `Prepare` 时已封死 $\le n_0$ 旧包，故 $Q_2$ 汇报的最大已接受号 $n_{\max}$ 必满足 $n_0 \le n_{\max} < n$。若 $n_{\max} = n_0$，即便 $Q_2$ 中另有节点汇报过更早未凑齐多数派的残余旧值 $(n_{\text{old}}, v_{\text{old}})$，因 $n_{\text{old}} < n_0$，按最大编号挑出的必为 $v_0$；若 $n_0 < n_{\max} < n$，依归纳假设其值亦为 $v_0$。故已选定值跨一切后续轮次被永久锁定。配套代码 `code/replication_consensus.py` 实现了完整表决逻辑。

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

如 `code/test.py` 验证，当多数派回包同时出现孤立残余旧记录 `(10, "uncommitted_v")` 与已批准记录 `(14, "chosen_v")` 时，提议者按最高编号 `14` 准确锁定 `"chosen_v"`。然而若两名提议者并发竞争，交替发出 `Prepare(11)`、`Prepare(12)`、`Prepare(21)` 互相抬高承诺门槛废除对方的 `Accept` 报文，系统便陷入零提交的**双提议者活锁**（Dueling Proposers，见 `code/test.py` 第五项测试），加之逐条跑满两阶段耗费 `2 RTT`，直接催生了选出稳定主节点跳过第一阶段的连续日志共识协议。

## 视图戳复制与共识存储

将单决议扩展至连续复制状态机日志，形成了数学同构的 **Multi-Paxos** 与**视图戳复制**（Viewstamped Replication，简称 **VR**，由 Brian M. Oki 与 Barbara Liskov 于 1988 年独立提出，2012 年发表精炼版 VR Revisited）[^vr-storage]。Multi-Paxos 令稳定领导者用一次全局 `Prepare` 批量拿齐后续全部无限日志槽位的承诺，此后稳态每条指令直接发单轮 `Accept`（仅 `1 RTT`）即可提交。VR 则直接在状态机复制层引入单调递增的**视图号**（`view` $v = 0, 1, 2, \dots$，确定当前主节点 $p = v \bmod N$）与连续无空洞的**操作号**（`op-number`），直接启发了第 4.3.4 节的 Raft 协议，架构如下图所示。

[^vr-storage]: 视图戳复制见 Brian M. Oki 与 Barbara Liskov《Viewstamped Replication》（ACM PODC，1988 年）及 Barbara Liskov 与 James Cowling《Viewstamped Replication Revisited》（MIT CSAIL，2012 年）；生产共识存储见 Mike Burrows《The Chubby Lock Service》（OSDI，2006 年）与 James C. Corbett 等人《Spanner, Google's Globally-Distributed Database》（OSDI，2012 年）。

![视图戳复制单轮提交与视图切换以及大规模存储系统的共识落地分层架构图。左栏展示视图戳复制在稳定视图下跳过准备阶段仅用 1 RTT 单轮广播 PrepareOp 完成多数派提交，以及主节点失联时通过递增视图号收集多数派 DoViewChange 日志并选取最高正常视图最长日志无损接管的机制；右栏剖析单一共识组受限于单主网卡磁盘难以横向扩展的瓶颈，对比控制面轻量共识与高带宽数据面解耦、分片多共识组（Multi-Raft / Paxos Groups）并行扩展两大生产落地范式。](fig/vr_consensus_storage.svg){width=94%}

在 VR 的**正常处理模式**下，主节点为客户端请求分配下一个连续 `op-number` 追加进本地日志，免除探测阶段直接单轮广播 `PrepareOp(v, cmd, op_num, commit_num)`（注意 VR 术语中的 `PrepareOp` / `PrepareOk` 对应 Multi-Paxos 第二阶段的 `Accept` / `Accepted`）。备节点按序无空洞追加日志后回传 `PrepareOk`；主节点收齐 $f$ 台备节点确认（连同自身满 $f + 1$ 多数派）即推进 `commit-number` 执行状态机并回复客户端，仅耗时 `1 RTT`，随后借下一笔报文或心跳捎带 `commit-number` 驱动备节点推进状态机。当主节点失联触发超时，集群进入**视图切换模式**（View Change），备节点将视图号升至 $v + 1$ 封存旧视图，向新主 $p' = (v + 1) \bmod N$ 发送 `DoViewChange(v+1, log, last_normal_view, commit_num)`。依多数派交集原理，新主收齐 $\ge f + 1$ 份日志后，按词典序**选取 `(last_normal_view, len(log))` 最大的日志**作为权威日志广播 `StartView`，必然无损保全旧视图一切已提交指令并干净截断少数派孤立脏尾。配套代码 `code/replication_consensus.py` 完整实现了该流程。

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
```

最后落脚于现实大规模存储架构——**为何生产级系统从不把几十 TB 的全站用户文件大块塞进单一 `3` 副本或 `5` 副本共识组？** 原因在于单一共识组内所有写流量必须经唯一主节点的网卡与磁盘串行落盘且全员保存全量副本，总容量与总吞吐受限于单机物理上限，且大块二进制载荷流经共识 WAL 日志会造成沉重双写放大。工业界由此形成前图右栏的两大落地范式。一是**控制面与数据面解耦**（如第 4.3.6 节 GFS 与分布式块存储），用 `3~5` 节点轻量共识服务（Chubby、ZooKeeper、etcd）仅存目录元数据、拓扑配置与互斥主节点**租约**（Lease），令海量 `64 MiB` 数据块绕开共识日志直走高带宽链式或流式数据管道；二是**分片多共识组并行**（Multi-Raft / Multi-Paxos Groups，如第 4.3.5 节 Spanner 与第 4.3.6 节 TiKV、CockroachDB），将全量键值空间切分为成千上万个 `64~256 MiB` 数据分片，**每个分片独立组建 3 副本共识组**并将数千主节点均匀散布在数百台主机上并行读写，兼得单分片自动容灾与全集群吞吐容量的线性横向扩展。下一小节第 4.3.4 节《Raft 与协调服务》将深入单个共识引擎内部，拆解 Raft 选举、持久化快照、成员变更与分布式锁租约的完整工程实现。

## 本节核心问题参考解答

关于确定性复制状态机收敛条件、状态转移对比操作复制以及主备无仲裁切换触发双主脑裂的原因。状态机复制要求全体副本从相同初态按严格相同顺序执行确定性指令日志以收敛至同一状态，故须将物理时钟、随机源与多线程竞争剥离，由主节点预先求值固化为显式日志参数。状态转移直传脏内存页或磁盘块，包容非确定指令但极耗带宽；操作复制仅传紧凑指令，省带宽但严守确定性。同步主备等备机落盘确认再回包，零确认数据丢失但受慢备拖累；异步主备主落盘即回包，主损毁会丢未传尾部日志。网络分区阻断心跳而两机均存活时，因超时二义性备机无法区分旧主死机与链路断连，无多数派仲裁便单凭超时升主会导致新旧两主在同一日志槽写入冲突历史，引发双主脑裂。

关于链式复制、CRAQ 分摊强读流程以及跨故障域反亲和副本布局。链式复制令写请求从头节点逐跳流水传至尾节点落盘提交，读请求直连尾节点单点兑现线性一致性，但尾节点成为读热点。CRAQ 引入干净与脏多版本标记，正向写途经前驱暂标脏态，尾节点提交后反向发 `ACK` 转为干净态并回收旧版；任意节点均可服务强读，遇干净版直接本地零回查返回（读吞吐随 $N$ 线性扩展），遇并发在途脏版向尾节点发轻量版本查询获取最新已提交版本号返回。为防同柜顶置交换机或配电断电引发相关故障导致多副本团灭，生产系统按跨机架、同城跨可用区（`0.5~2 ms` 往返，兼顾低延迟与防机房灾难）及跨地域（`30~80 ms` 广域网往返）实施反亲和放置。

关于共识三性质、FLP 定理启示、多数派交集证明以及单决议 Paxos P2c 铁律与双提议者活锁。共识须满足一致性（绝不批准两异值）、有效性（批准值必源自真实提议）与终止性（存活节点终获决议）。FLP 定理证明纯异步网络容 `1` 节点崩溃不存在既绝对安全又必然终止的确定性共识协议，故工程系统在任意恶劣分区下死守安全性，并在部分同步稳定期保活性。$N = 2f + 1$ 副本取多数派 $Q \ge f + 1$，容忍 $f$ 台崩溃且由鸽巢原理保证 $|Q_1 \cap Q_2| \ge (f+1) + (f+1) - (2f+1) = 1$，必有公共见证节点。Paxos 阶段一 `Prepare(n)` 刷新 `promised_n` 封杀 $< n$ 旧包并带回已接受记录；阶段二若多数派 `Promise` 含已接受记录，提议者须依 P2c 不变式无条件沿用 `accepted_n` 最大的那个值广播 `Accept(n, v)`，将已选定值跨轮次永久锁定。两提议者交替发更高 `Prepare` 互废对方 `Accept` 会导致双提议者活锁，促使选出稳定主节点。

关于视图戳复制单轮正常态与视图切换机理以及大规模存储系统的共识落地架构。视图戳复制与 Multi-Paxos 同构，正常态下视图 $v$ 主节点跳过探测阶段，分配连续 `op-number` 单轮广播 `PrepareOp`，仅 `1 RTT` 集齐多数派即推进 `commit-number` 提交；主节点失联时备节点升视图号至 $v + 1$ 封存旧视图并发 `DoViewChange`，新主收齐 $\ge f + 1$ 份日志后选取最高最后正常视图的最长日志广播接管，保全全部已提交条目并截断孤立脏尾。因单一共识组写流量串行经单主网卡磁盘无法横向扩展且大块日志双写放大严重，生产存储或采用控制面与数据面解耦（轻量共识管元数据与主租约，大块走高带宽数据管道），或采用分片多共识组并行（切成数万细粒度分片各建 `3` 副本共识组散布全集群）。

## 参考来源

- Fred B. Schneider，《Implementing Fault-Tolerant Services Using the State Machine Approach, A Tutorial》，发表于《ACM Computing Surveys》第 22 卷第 4 期，1990 年（状态机复制公理与确定性执行经典综述）。
- Robbert van Renesse, Fred B. Schneider，《Chain Replication for Supporting High Throughput and Availability》，发表于《OSDI》，2004 年；Jeff Terrace, Michael J. Freedman，《Object Storage on CRAQ, High-Throughput Chain Replication for Read-Mostly Workloads》，发表于《USENIX ATC》，2009 年。
- Michael J. Fischer, Nancy A. Lynch, Michael S. Paterson，《Impossibility of Distributed Consensus with One Faulty Process》，发表于《Journal of the ACM》第 32 卷第 2 期，1985 年；Leslie Lamport，《The Part-Time Parliament》（ACM TOCS，1998 年）与《Paxos Made Simple》（ACM SIGACT News，2001 年）。
- Brian M. Oki, Barbara H. Liskov，《Viewstamped Replication, A New Primary Copy Method to Support Highly-Available Distributed Systems》，发表于《ACM PODC》，1988 年；Barbara Liskov, James Cowling，《Viewstamped Replication Revisited》，MIT CSAIL 技术报告 MIT-CSAIL-TR-2012-021，2012 年。
- Martin Kleppmann，《Designing Data-Intensive Applications》（中译本《数据密集型应用系统设计》），O'Reilly Media 出版，2017 年（第 5 章数据复制、第 9 章一致性与共识）；MIT 6.5840（原 6.824）公开课程《Distributed Systems》（Lecture 4 Primary-Backup Replication, Lecture 9 CRAQ, Lecture 17 Spanner Multi-Paxos Groups）。
