# Raft 与协调服务

在第 4.3.3 节中，我们看到确定性复制状态机如何把多副本容错归约为一条全序指令日志的共识定序，并剖析了单决议 Paxos 与视图戳复制的多数派交集原理。尽管 Paxos 奠定了异步崩溃恢复共识的理论基石，但在十余年工业实践中，将其落地为支持连续日志流、快照回收与在线扩缩容的 Multi-Paxos 系统却阻力重重。一方面，经典 Paxos 以独立槽位决议为原语，允许乱序并发投票而在日志中留下空洞，主节点更迭时的空洞修补与恢复状态机晦涩难懂；另一方面，原始协议对持久化边界、日志压缩与动态成员变更留有大量工程空白，致使生产代码与理论模型相去甚远。如何在保持与 Paxos 同等安全性与性能的前提下，把多决议共识拆解为逻辑正交且覆盖完整生命周期的工程模块，并在其上搭建统管集群元数据的分布式协调服务，正是本小节探讨的核心问题。

本小节预先明确三点讨论约定。第一，全节延续数据中心信任域下的崩溃恢复故障模型与部分同步网络假设，容忍少数派节点随时断电重启、报文乱序丢包及无界网络分区；第二，本小节涉及的候选日志新旧比较、Figure 8 提交安全铁律、快照安装、`ReadIndex` 线性一致强读、成员变更交集核验与分布式锁防护令牌，均在配套仓库 `code/raft_coord.py` 中提供纯标准库教学仿真实现，由 `code/test.py` 定量核验；第三，协调服务专职承载百兆至数吉字节级控制面元数据，跨分片分布式事务与海量数据面分片存储将在第 4.3.5 节与第 4.3.6 节展开。全节按四步脉络递进推进，整体逻辑结构如下图所示。

![本小节的逻辑结构导图。围绕如何将多决议共识改造为可理解的生产级状态机并构造防脑裂分布式协调控制面这一核心问题，依次展开 Raft 三态选举限制与本任期日志提交铁律、崩溃恢复持久化快照截断与线性一致高速只读、在线集群成员变更与内嵌幂等去重键值服务闭环，以及协调服务租约监听原语与分布式锁防护令牌机制。](fig/roadmap.svg){width=94%}

第一部分将介绍 Raft 的可理解性分解思想与强领导者原则，剖析追随者、候选人与领导者三态转换、单调任期逻辑时钟与随机化选举超时，阐明基于末尾日志字典序的选举限制如何保证领导者完备性，并结合 Figure 8 幽灵覆盖反例推演严禁仅凭副本数直接提交旧任期日志的安全铁律。

第二部分将界定崩溃恢复下每次回复前必先刷盘的三项持久状态，解析利用状态机检查点快照截断前缀日志并以快照安装追赶极慢副本的机制，揭示非对称网络分区下孤立旧主直读内存返回陈旧脏数据的根源，并对比 `ReadIndex` 轻量心跳确认与 `LeaseRead` 时钟租约读两套高速线性一致强读协议。

第三部分将分析零停机在线集群成员变更，证明直接从三节点非原子切换至五节点为何会分裂出互不相交的双多数派酿成脑裂，对比联合共识双多数派过渡与单节点增删的交集性质，并将第 4.3.1 节幂等去重表内嵌于复制状态机与快照内部，贯通容错线性一致键值服务闭环。

第四部分将剖析 Google Chubby、Apache ZooKeeper 与 etcd 等分布式协调服务的控制面定位，阐述会话租约临时键确定性清理与单调版本号推送监听（Watch）原语，重点拆解客户端垃圾回收长停顿引发的分布式锁互斥幻觉，并给出单调防护令牌（Fencing Token）配合下游存储验号拦截的根治闭环。

读完本节，读者应当能够解释 Raft 三模块分解与强领导者设计，推演选举限制与前驱匹配不变式，复述 Figure 8 反例与本任期日志间接提交铁律；能够说明崩溃恢复必先刷盘的三项状态及快照安装流程，对比 `ReadIndex` 与 `LeaseRead` 的开销和时钟假设；能够证明单节点增删的多数派交集性质，解释去重表必须内嵌于状态机的原因；能够运用租约与监听设计服务发现，并实现带单调防护令牌的分布式互斥机制（正文末尾附有简明参考解答，供学完对照自检）。

## Raft 选举与日志复制

2014 年，Diego Ongaro 与 John Ousterhout 提出 **Raft 共识算法**[^raft-ongaro]，将可理解性确立为首要工程目标。有别于允许任意节点乱序提议的单决议 Paxos，Raft 实施了两项结构简化。一是**显式问题分解**，将多决议共识拆分为**领导者选举**（Leader Election）、**日志复制**（Log Replication）与**安全性**（Safety）三个正交子问题；二是**强领导者原则**（Strong Leadership），规定所有复制日志严格单向从唯一领导者流向其余副本，按连续索引追加而绝不留空洞，且领导者永远只向自身日志追加新条目，绝不覆盖或删除自身既有记录。

[^raft-ongaro]: Raft 算法与单节点成员变更证明由 Diego Ongaro 与 John Ousterhout 在《In Search of an Understandable Consensus Algorithm (Extended Version)》（USENIX ATC，2014 年）及 Diego Ongaro 博士论文《Consensus, Bridging Theory and Practice》（Stanford University，2014 年）中确立。

Raft 集群中的每台节点在任一时刻处于如下图所示的三种角色之一。常态下多数节点作为被动的**追随者**（Follower），仅响应领导者心跳或候选人拉票；若追随者在选举超时内未收妥有效心跳，便转为**候选人**（Candidate）发起选举；赢得严格多数派（$2f + 1$ 节点中至少 $f + 1$ 票）选票的候选人晋升为**领导者**（Leader），全面接管客户端写入定序并周期性发送心跳压制追随者超时。

![节点三态转换与候选日志选举限制以及 Figure 8 幽灵覆盖反例与本任期提交铁律图。左栏展示追随者、候选人与领导者依托单调任期逻辑时钟和随机选举超时的转换关系，以及通过比较末尾日志任期与长度字典序确保领导者完备性的选举限制；右栏展示 Raft 论文 Figure 8 五阶段演化轨迹，对比任期 4 违规直接按副本数提交旧任期日志遭任期 5 覆写的反例与追加本任期新日志连带间接安全提交的正解。](fig/raft_election_fig8.svg){width=94%}

协议将时间切分为严格单调递增的**任期**（Term），充当第 4.3.2 节所述的全局逻辑时钟。候选人每次拉票先将本地 `currentTerm` 加 `1`，而每台节点在单一任期内至多只能授出一张赞成票（存于持久变量 `votedFor`），结合多数派交集性质锁定**选举安全性**，保证同一任期最多诞生一位领导者。所有 `RequestVote`（请求投票）与 `AppendEntries`（追加日志或心跳）报文均携带发送方 `currentTerm`；接收方拒绝任何低于本地任期的旧报文，一旦观测到严格更高的任期号则立即更新本地任期并退回追随者。为避免多台节点同时超时平分选票（Split Vote）陷入活锁，Raft 引入**随机化选举超时**（Randomized Election Timeout），各节点在 `[150 ms, 300 ms]`（远大于局域网往返延迟 `0.5~2 ms`）内独立均匀采样超时阈值，令最早超时的候选人赶在他人超时前收拢多数派选票终结选举。

选出领导者后，日志复制依托 `AppendEntries` 维护**日志匹配不变式**（Log Matching Property）。该不变式断言，若两份日志在同一索引处的条目任期号相同，则不仅该条目的指令完全相同，该位置之前的**全部前缀历史条目**也逐条严格一致。归纳基由领导者在同任期同索引至多创建一条日志保证；归纳步由**前驱一致性检查**执行。领导者发送索引 $i$ 的新条目时必附带紧邻前驱坐标 `(prevLogIndex, prevLogTerm)`（即 $i - 1$ 处的索引与任期），追随者核验本地前驱不吻合即拒绝。领导者为各追随者维护试探游标 `nextIndex`，遭拒后回退游标（生产实现可按冲突任期整段跳跃回退）定位最后公共祖先，再从该点起用领导者日志覆盖追随者未提交的冲突后缀。

为免除选举后跨网拼合修补日志的复杂性，Raft 借助**选举限制**（Election Restriction）直接阻止日志落后的候选人当选，达成**领导者完备性**（Leader Completeness），即任期 $T$ 已提交的条目必然存在于所有更高任期领导者的日志中。拉票报文携带候选人末尾日志坐标 `(lastLogTerm, lastLogIndex)`，投票者按**任期优先、长度次之的字典序**同本地末尾日志比对，唯有候选人末尾任期更大，或任期相等且长度不短于本地时才授票。因已提交条目存满多数派 $Q_1$，新主获票多数派 $Q_2$ 与 $Q_1$ 必交于某存活节点 $S^*$，新主日志至少与 $S^*$ 一样新，故必含全部已提交记录。

然而单靠选举限制尚不足以闭合安全性，还须恪守**本任期日志提交安全铁律**。领导者绝不能仅凭早先旧任期遗留条目的副本数过半就直接将其标记提交！前图右栏复现了著名的 **Figure 8 幽灵覆盖反例**（五节点 `S1..S5`，任期 `1` 全员已同步索引 `1`）。阶段 `(a)` 任期 `2`，主 `S1` 写 `(idx=2, T2, x=200)` 仅复制到 `S1, S2` 后崩溃；阶段 `(b)` 任期 `3`，`S5` 获 `S3..S5` 三票当选，本地写 `(idx=2, T3, x=999)` 未复制即断连；阶段 `(c)` 任期 `4`，`S1` 重启获 `S1..S4` 票重掌主位，将旧条目 `(idx=2, T2)` 复制给 `S3` 凑满 `{S1, S2, S3}` 多数派。若此时违规标记索引 `2` 已提交且 `S1` 随即崩溃进入分支 `(d)`，`S5` 在任期 `5` 凭末尾任期 `T3 > T2`（`S2, S3` 虽处任期 `4`，但末尾日志任期仍为 `2`）合法赢得 `{S2..S5}` 四票当选，把已提交的 `(idx=2, T2)` 覆写为 `(idx=2, T3, x=999)`！反之按分支 `(e)` 铁律，领导者仅按多数派直接提交 `entry.term == currentTerm` 的**本任期日志**。待 `S1` 在任期 `4` 追加 `(idx=3, T4)`（刚当选无写入时可发 `no-op` 空操作）并复制到 `{S1..S3}` 后，三机末尾任期升为 `4 > 3` 彻底封死 `S5` 当选，前置旧条目 `idx=2` 方才依托日志匹配性质**间接安全提交**。配套代码 `code/raft_coord.py` 实现了该判定与提交守卫。

```python
def is_candidate_log_up_to_date(cand_last_term, cand_last_idx, voter_last_term, voter_last_idx):
    """Raft 选举限制判定，候选人末尾日志按 (任期号, 索引号) 字典序不落后于投票者方可获票。"""
    if cand_last_term != voter_last_term:
        return cand_last_term > voter_last_term
    return cand_last_idx >= voter_last_idx
```

```python
    def advance_leader_commit(self, allow_unsafe_old_term=False):
        """推进主节点 commitIndex；标准 Raft 严禁仅凭副本数直接提交旧任期日志条目。"""
        quorum = len(self.peers) // 2 + 1
        for idx in range(self.last_log_index(), self.commit_index, -1):
            replicated = 1 + sum(
                1 for p in self.peers if p != self.node_id and self.match_index.get(p, 0) >= idx
            )
            term_ok = allow_unsafe_old_term or (self.term_at(idx) == self.current_term)
            if replicated >= quorum and term_ok:
                self.commit_index = idx
                self.apply_committed()
                break
```

如 `code/test.py` 首项测试核验，关闭 `term_ok` 守卫会使任期 `4` 提前确认的 `200` 在任期 `5` 被 `S5` 合法覆写为 `999`，而遵循本任期提交铁律则彻底封杀 `S5` 竞选，令全集群收敛于 `200`。

## Raft 持久化、快照与只读操作

在崩溃恢复模型下，节点断电重启后内存变量全部归零。为防止重启节点背弃停机前参与的多数派承诺，Raft 规定每台服务器在**每次发出请求或发回响应前**，必须调用 `fsync` 将三项状态刷入非易失存储，即当前最高任期 **`currentTerm`**、本任期授票对象 **`votedFor`** 以及日志序列 **`log[]`**，如下图所示。

![持久化状态与日志快照前缀截断以及孤立旧主陈旧读与高速线性一致强读图。左栏展示回复前必须先刷盘落定的三项持久状态、包含最后截断坐标与去重表的状态机检查点快照，以及极慢副本经快照安装追赶的流程；右栏展示非对称网络分区下直读孤立旧主本地内存导致时光倒流脏读的事故现场，并对比零写盘开销的 `ReadIndex` 轻量心跳确认与零网络往返的 `LeaseRead` 本地时钟租约读。](fig/raft_snapshot_readindex.svg){width=94%}

倘若 `currentTerm` 或 `votedFor` 未落盘，节点投完候选人 `A` 后重启失忆，会在同任期再投候选人 `B` 酿成同任期双主；倘若 `log[]` 未落盘便回传追加成功，一旦重启丢日志，已向外部确认的多数派条目便会跌破半数被新主抹除。相比之下，`commitIndex` 与 `lastApplied` 可驻留易失内存，重启后由快照基线配合新主心跳安全重建。生产引擎通过**批量组提交**与网络流水线化将多笔并发写入合并进单次 `fsync` 以摊薄刷盘开销。

为阻止日志无限膨胀耗尽磁盘并拖慢重启重放，节点定期在 `lastApplied` 处生成**检查点快照**（Snapshotting），将内存状态机镜像（含业务键值表与客户端去重表）连同快照末尾坐标 **`(lastIncludedIndex, lastIncludedTerm)`** 持久化落盘，随后物理裁除 `1..lastIncludedIndex` 前缀日志（保留末尾双坐标供后续首条活跃日志校验前驱）。当长时间离线的慢副本或新副本所需 `nextIndex <= lastIncludedIndex` 时，领导者改发 **`InstallSnapshot`** 远程调用流式传输快照；慢副本原子替换状态机、清理冲突旧前缀并推进 `lastApplied`，迅速追平集群。

在读多写少负载下，能否让领导者不作跨机通信、直接读取本地内存状态机回复只读查询？答案是**严禁直读**，否则必在非对称网络分区下违背第 4.3.2 节的线性一致性。如前图右栏上方所示，旧主 `S1`（任期 `2`，持 `x=1`）被分区孤立在少数派侧却尚未察觉失位，多数派 `{S2, S3}` 早已选出新主 `S2`（任期 `3`）并在物理时刻 $t_1$ 提交写入 `x=2`；若客户端在 $t_2 > t_1$ 直读孤立旧主 `S1` 内存，便会读回过期旧值 `x=1` 发生时光倒流。为免除读请求写日志刷盘的昂贵代价，工业界广泛采用两套高速线性一致强读协议[^etcd-kleppmann]。

[^etcd-kleppmann]: `ReadIndex` 与 `LeaseRead` 源自 Diego Ongaro 博士论文第 6.4 节并在 etcd 与 TiKV 中落地；关于分布式锁客户端停顿幻觉与单调防护令牌的分析参见 Martin Kleppmann《Designing Data-Intensive Applications》（O'Reilly，2017 年，第 8 章）。

第一套默认方案是 **`ReadIndex` 轻量心跳确认读**（零日志追加、零磁盘写入）。首先，领导者须确保本任期已提交过至少一条日志（刚当选时主动提交首条 `no-op` 空指令以锚定最新 `commitIndex`）；收到读请求时记录此刻水位 `read_idx = commitIndex`，接着广播一轮空心跳并收齐**多数派肯定响应**，在纯异步网络下铁证读请求到达瞬间自身仍握有合法主权，最后等待本地 `lastApplied >= read_idx` 读取内存返回（大批并发读可共享同一轮心跳）。第二套方案是 **`LeaseRead` 本地时钟租约读**（零磁盘写入、零网络往返）。设追随者最小选举超时为 $T_{\text{election}}$、主板晶振最大相对漂移率为 $\epsilon$，领导者在单调时钟 $t_{\text{start}}$ 发出心跳并获多数派确认后，在安全租约窗口
$$T_{\text{lease}} = \frac{T_{\text{election}}}{1 + \epsilon} - \Delta_{\text{margin}}$$
内确信多数派不会超时改选，遂直读本地内存。但 `LeaseRead` 强依赖有界物理时钟漂移假设，一旦遭遇虚拟机热迁移暂停或时钟跳变突破裕度便有脏读风险，故 etcd v3 默认采用无时钟假设的 `ReadIndex`。配套代码 `code/raft_coord.py` 对比了这两类读取行为。

```python
    def read_local_unsafe(self, key):
        """反例，主节点不经多数派确认直读本地内存，在非对称网络分区下会返回陈旧脏数据。"""
        if self.role != "Leader":
            return False, "NOT_LEADER"
        return True, self.kv_store.get(key)
```

```python
    def read_index_linearizable(self, leader_id, key):
        """ReadIndex 线性一致只读，零日志落盘开销，靠一轮轻量空心跳确认主节点此刻仍在位。"""
        ldr = self.nodes[leader_id]
        if ldr.role != "Leader" or ldr.term_at(ldr.commit_index) != ldr.current_term:
            return False, "LEADER_NOT_READY"
        read_idx = ldr.commit_index
        acks = 1
        for p in self.node_ids:
            if p == leader_id or not self.can_reach(leader_id, p):
                continue
            prev_idx = ldr.last_log_index()
            r_term, _ = self.nodes[p].handle_append_entries(
                ldr.current_term, leader_id, prev_idx, ldr.term_at(prev_idx), [], ldr.commit_index
            )
            if r_term > ldr.current_term:
                ldr.step_down(r_term)
                return False, "STEPPED_DOWN"
            acks += 1
        if acks < len(self.node_ids) // 2 + 1:
            return False, "QUORUM_UNCONFIRMED"
        ldr.apply_committed()
        if ldr.last_applied < read_idx:
            return False, "APPLY_LAGGING"
        return True, ldr.kv_store.get(key)
```

在 `code/test.py` 第三项测试中，分区孤立旧主 `S1` 的本地直读误返旧值 `"v1"`，而 `ReadIndex` 因心跳未满多数派以 `QUORUM_UNCONFIRMED` 拒答；新主 `S2` 执行 `ReadIndex` 则在不增加任何 `fsync` 写盘的前提下线性一致返回 `"v2"`。

## Raft 成员变更与容错键值服务

生产共识集群需要在线替换故障服务器或将三副本扩容为五副本。若停机修改静态配置文件再重启，不仅中断线上业务，人工漏改还会诱发永久配置分叉；而若由领导者直接广播新配置，令节点从三节点 $C_{\text{old}} = \{S_1, S_2, S_3\}$ 非原子切换至五节点 $C_{\text{new}} = \{S_1, S_2, S_3, S_4, S_5\}$，同样会酿成致命脑裂，如下图所示。

![在线集群成员变更脑裂与安全重配置以及端到端容错线性一致键值服务闭环图。左栏展示从三节点非原子直接切换至五节点时分裂出互不相交的新旧双多数派引发同任期双主脑裂，并对比联合共识双多数派过渡协议与单节点增删的鸽巢交集保证；右栏展示客户端携带唯一请求序号重连重定向、主节点共识复制日志与全体副本在确定性状态机及快照内部同步演进幂等去重表的键值服务闭环。](fig/raft_membership_kv.svg){width=94%}

因异步网络下各机收到配置日志存在时间差，过渡瞬间会出现新老视图并存，即 `S1, S2` 仍按 $C_{\text{old}}$ 凑够 `2/3` 旧多数派选出 `S1`，同时 `S3, S4, S5` 已按 $C_{\text{new}}$ 凑够 `3/5` 新多数派选出 `S3`。由于 `{S1, S2}` 与 `{S3, S4, S5}` **互不相交**，同一任期同时诞生两位合法领导者。安全在线成员变更必须在每一步锁死新老多数派非空交集，工业界采用两类协议。

第一类是支持任意多节点一次性变动的**联合共识**（Joint Consensus）。配置变更作为特殊日志写入 Raft，节点**一旦将配置日志追加进本地日志，无需等待提交便即刻按最新配置计票**。第一阶段，领导者追加过渡配置条目 $C_{\text{old,new}}$，在此期间一切选举获胜与日志提交均须**同时赢得 $C_{\text{old}}$ 多数派与 $C_{\text{new}}$ 多数派**；待 $C_{\text{old,new}}$ 达成双多数派提交后，任何未来领导者都必持该条目而无法再单凭 $C_{\text{old}}$ 立主。第二阶段，领导者再追加纯新配置条目 $C_{\text{new}}$，提交落定后旧节点即可安全下线。

第二类更为精简且被 etcd 与 TiKV 广泛采纳的方案是**单节点增删变更**（Single-Server Change）。只要限制**每次配置变更至多增加或移除 `1` 台投票节点**（$|C_{\text{new}} \triangle C_{\text{old}}| = 1$），任意旧多数派 $Q_{\text{old}}$ 与新多数派 $Q_{\text{new}}$ 天然满足
$$Q_{\text{old}} \cap Q_{\text{new}} \neq \emptyset$$
按奇偶分类即可验证，从奇数 $2k + 1$ 扩容 `1` 台至 $2k + 2$ 时，$|Q_{\text{old}}| \ge k + 1$ 且 $|Q_{\text{new}}| \ge k + 2$，总节点数为 $2k + 2$，规模之和 $2k + 3 > 2k + 2$，依鸽巢原理必有公共节点；从偶数 $2k$ 扩容 `1` 台至 $2k + 1$ 时，新老多数派均至少 $k + 1$ 台，规模之和 $2k + 2 > 2k + 1$ 亦必相交。多节点扩缩容只需串行提交若干次单步变更（如 `3 -> 4` 提交后再执行 `4 -> 5`）。为防止空盘新机在漫长的快照同步期内拉低投票可用性，生产引擎先让新机以无投票权的**学习者**（Learner）角色追平快照与增量日志，待差距缩至毫秒级后再执行单步变更授予投票权。

将第 4.3.1 节客户端重试协议与 Raft 结合，即可组装出前图右栏所示的**容错线性一致键值服务**。客户端缓存领导者地址，命中追随者时凭返回的 `leaderId` 提示重定向。尤为关键的是，客户端携带 `(client_id, seq)` 的**幂等去重表必须内嵌于确定性复制状态机与快照内部**。设客户端向旧主 `S1` 发送非幂等指令 `Append("cart", "Book;")`（`seq=1`），`S1` 已将其复制到多数派提交应用，却在发回响应前断电崩溃；客户端超时后转向新主 `S2` 重传 `(client_id, seq=1)`。唯有去重表 `dedup_table[client_id] -> (last_seq, last_result)` 随 `apply_committed` 在全体副本状态机同步更新并随检查点快照一并落盘，新主 `S2` 方能精准命中历史结果短路返回，杜绝二次追加破坏线性一致性。配套代码 `code/raft_coord.py` 实现了交集核验与内嵌去重状态机。

```python
def has_disjoint_quorums(c_old, c_new):
    """检验从旧配置 c_old 非原子直接切换至新配置 c_new 时，是否存在互不相交的新旧多数派。"""
    old_set, new_set = set(c_old), set(c_new)
    q_old_size = len(old_set) // 2 + 1
    q_new_size = len(new_set) // 2 + 1
    for q_old in itertools.combinations(old_set, q_old_size):
        s_old = set(q_old)
        for q_new in itertools.combinations(new_set, q_new_size):
            if s_old.isdisjoint(q_new):
                return True
    return False
```

```python
    def apply_committed(self):
        """按严格相同日志顺序驱动确定性键值状态机，并将幂等去重表内嵌于状态机同事务演进。"""
        while self.last_applied < self.commit_index:
            self.last_applied += 1
            cmd = self.entry_at(self.last_applied)["cmd"]
            op = cmd[0]
            if op == "noop":
                continue
            _, client_id, seq, key, val = cmd
            prev = self.dedup_table.get(client_id)
            if prev is not None and seq <= prev[0]:
                continue
            if op == "put":
                self.kv_store[key] = val
            elif op == "append":
                self.kv_store[key] = self.kv_store.get(key, "") + val
            res = self.kv_store.get(key, "")
            self.dedup_table[client_id] = (seq, res)
```

在 `code/test.py` 第四与第五项测试中，`has_disjoint_quorums` 证实 `3 -> 5` 直接切换存在不相交双多数派，而 `3 -> 4 -> 5` 单步切换始终相交；旧主提交后宕机且新主完成快照截断后，重传请求仍被内嵌去重表精准拦截。

## 租约与协调服务

既然 Raft 可提供强一致键值读写，为何工业界没有把 PB 级业务宽表与海量文件直接塞进单个 Raft 集群，反而专门演化出 **Google Chubby**、**Apache ZooKeeper** 与 **etcd**[^chubby-zk] 这类体量精悍的**分布式协调服务**（Coordination Service）？

[^chubby-zk]: 分布式锁服务先驱参见 Mike Burrows《The Chubby Lock Service for Loosely-Coupled Distributed Systems》（OSDI，2006 年）；层次名空间协调服务参见 Patrick Hunt 等人《ZooKeeper, Wait-free Coordination for Internet-scale Systems》（USENIX ATC，2010 年）；etcd 基于 Raft 设计多版本键值、租约与监听模型，充当 Kubernetes 核心控制面存储。

根源在于**单共识组的写吞吐瓶颈**。单一共识组内所有写请求均须经由唯一领导者定序并等待多数派磁盘 `fsync`，持续写吞吐受限于单机网卡与刷盘带宽（每秒数万次量级），增加追随者只会加重扇出开销而无法扩展写容量。因此在第 4.3.6 节与第 4.3.8 节的大规模存储与容器集群中，海量读写由水平分片的数据面（Data Plane）承载，而协调服务则主动将库容量限制在数吉字节以内常驻内存，专职充当整个分布式系统的**控制面心脏**（Control-Plane Heart），接管全局配置中心、命名与服务发现、主控选主以及分布式互斥锁等防脑裂核心元数据，如下图所示。

![协调服务控制面定位与核心原语以及分布式锁 GC 停顿幻觉与单调防护令牌图。左栏展示协调服务专管小容量高关键控制面元数据、依托主节点共识撤销日志确定性清理的租约临时键，以及基于全局单调递增版本号流式推送的变更监听机制；右栏展示客户端拿锁后遭遇长垃圾回收停顿导致租约超时易主、苏醒后迟到旧报文静默覆写新数据的互斥幻觉事故，以及由协调服务颁发单调防护令牌并由下游存储服务端验号拦截过期写入的完整闭环。](fig/coord_lease_fencing.svg){width=94%}

协调服务依靠三项高阶原语消除轮询风暴与死节点残留。第一项是**存活期租约与临时键**（TTL Lease and Ephemeral Nodes）。服务实例注册自身网络地址时，将键值绑定在有界会话租约（如 `TTL = 10 s`）上并周期性发送 `KeepAlive` 心跳续期；一旦实例断电崩溃中断续期，租约到期后其名下全部临时键自动销毁。为严守复制状态机确定性，**各副本绝不能各自按本地物理时钟私自删除到期键**，必须统一由当前领导者检测超时并向 Raft 追加一条**租约撤销日志**（`LeaseRevoke`），经多数派提交后全体副本在同一日志位点原子删键。

第二项是**全局单调版本号与变更监听**（Monotonic Revision and Watch）。状态机每次修改均分配全库严格单调递增的 `64` 位整数版本号（ZooKeeper 的 `zxid` 或 etcd 的 `Revision`）。客户端首次读取配置或服务目录后，按当前版本号发起长连接流式订阅 `Watch(prefix, start_rev)`；每当键值更新或租约过期删键，协调服务立即向订阅方推送携带新版本号的 `PUT` 或 `DELETE` 事件，断线重连时凭最后消费版本号续订即可无损补齐增量变更，彻底取代高频轮询。

第三项是**主控选主与分布式互斥锁**，同时伴随着极具欺骗性的 **GC 停顿互斥幻觉**。多台备选节点利用原子比较并交换（CAS，如断言锁键尚不存在时创建并绑定租约）竞争同一锁键，落选者监听前序节点释放事件以避免惊群效应。然而 Martin Kleppmann 深刻指出，**即便协调服务本身绝对线性一致，仅凭租约锁依然无法保护下游共享存储免遭并发覆写**！

回放前图右栏上方的事故时间线。首先，`Client 1` 成功获取 `10 s` 租约锁，但在向存储服务器发出写报文前突发长达 `15 s` 的全局垃圾回收停顿（Stop-The-World GC，或虚拟机冻结、缺页阻塞），进程所有线程与续期心跳全部挂起；接着在 `10 s` 时，协调服务判定租约超时合法释锁，`Client 2` 取得新锁并率先向存储服务器写入新数据 `V2` 落盘；最后在 `15 s` 时，`Client 1` 从停顿中苏醒，内存状态仍深信自己持锁，遂发出迟到的旧写报文 `V1`，直接静默覆写掉 `Client 2` 的新数据 `V2`！

根治该停顿幻觉的标准工程闭环是引入**单调防护令牌**（Fencing Token）。协调服务每次授出互斥锁时，一并返回一枚**严格单调递增的整数令牌**（如锁键创建时的 `ModRevision` 或 `zxid`，令 `Client 1` 获 `token = 33`，后续 `Client 2` 获 `token = 34`）。客户端发往下游存储服务器的每笔写请求均须携带所持 `fencing_token`，而存储服务器为每份受保护资源记录已见最高令牌 `max_token_seen`。当 `Client 2` 携 `34` 率先写入后，存储将水位升至 `34`；稍后苏醒的 `Client 1` 携旧令牌 `33 < 34` 抵达时，存储服务器当即识别并拦截该过期僵尸写入，使互斥安全彻底摆脱对进程停顿与网络延迟上界的依赖。配套代码 `code/raft_coord.py` 给出了完整实现。

```python
    def acquire_lock(self, lock_key, owner, lease_id):
        """基于键不存在原子创建获取互斥锁，返回单调递增的 ModRevision 作为防护令牌（Fencing Token）。"""
        if lock_key in self.kv:
            return False, None
        fencing_token = self.put(lock_key, owner, lease_id=lease_id)
        return True, fencing_token


class FencedStorageServer:
    """校验单调防护令牌（Fencing Token）的下游存储服务，拦截长 GC 停顿苏醒后的过期僵尸写入。"""

    def __init__(self):
        self.data = {}
        self.max_token_seen = {}

    def write_unfenced(self, resource, value):
        self.data[resource] = value
        return True

    def write_fenced(self, resource, value, fencing_token):
        highest = self.max_token_seen.get(resource, 0)
        if fencing_token < highest:
            return False
        self.max_token_seen[resource] = fencing_token
        self.data[resource] = value
        return True
```

如 `code/test.py` 第六项测试所示，租约超时确定性触发 `DELETE` 监听推送；`Client 1` 停顿苏醒后的迟到写入将无防护存储污染为 `"V1_stale_zombie"`，却被校验单调令牌的 `FencedStorageServer` 精准拒绝，完好守护了 `"V2_from_client2"`。

| 核心协议维度 | 关键持久与运行时状态 | 故障隐患与工程安全准则 |
|---|---|---|
| 领导者选举与完备性 | 三态角色、单调 `Term`、随机超时 | 按 `(lastLogTerm, lastLogIndex)` 字典序授票，拒投日志落后候选人 |
| 日志复制与提交铁律 | 前驱双坐标、`nextIndex`、`commitIndex` | 禁仅凭副本数直提旧任期日志，须借本任期新日志过半间接连带提交 |
| 持久化与前缀快照 | `currentTerm`、`votedFor`、`log[]`、快照坐标 | 回复前必先 `fsync` 三元组，极慢副本经 `InstallSnapshot` 原子替换追赶 |
| 线性一致高速只读 | 当选首条 `no-op`、`read_idx`、空心跳或租约 | 孤立旧主直读内存必酿脏读，优先采用零写盘且无时钟假设的 `ReadIndex` |
| 在线成员变更与键值 | 联合共识 $C_{\text{old,new}}$、单步增删、内嵌去重表 | 禁多节点非原子直接切换，去重表内嵌状态机与快照防跨主重传重复执行 |
| 租约协调与防护令牌 | 租约撤销日志、单调 `Revision`、`Watch` 流 | 客户端长 `GC` 停顿会使租约锁失效，须由下游存储校验单调 `Fencing Token` |

至此，本节贯通了单共识组内部的 Raft 协议闭环与控制面协调服务。当业务数据跨越单共识组容量上限、需要在多个独立分片之间原子执行跨机读写时，又该如何保障原子提交与并发隔离？第 4.3.5 节将深入展开分布式事务、两阶段提交与全球级数据库 Spanner。

## 本节核心问题参考解答

1. **Raft 如何保证新当选领导者必含全部已提交日志，又为何严禁仅按副本数直接提交旧任期日志？**
   Raft 通过强领导者单向连续追加消除日志空洞，并在投票时施加选举限制，要求候选人末尾日志按 `(lastLogTerm, lastLogIndex)` 字典序不落后于投票者才授票；由多数派交集性质可知新主必含此前全部已提交记录。对于旧任期遗留条目，即便当前领导者将其补齐复制到多数派（如 Figure 8 任期 `4` 中三节点持任期 `2` 条目），只要尚未覆盖更高任期新日志，另一台持任期 `3` 末尾日志的节点仍可在任期 `5` 凭 `3 > 2` 赢得多数派选票将其覆写；故领导者只能按多数派直接提交本任期日志，连带间接提交前置旧条目。

2. **崩溃恢复下哪些状态必须先刷盘再回复？`ReadIndex` 与 `LeaseRead` 如何兼顾高速只读与线性一致性？**
   每次发包或回包前必须将 `currentTerm`、`votedFor`（防重启后同任期一任两投）与 `log[]`（防重启丢失已参与多数派承诺的条目）`fsync` 落盘，而 `commitIndex` 与 `lastApplied` 可驻内存重建。为防止被分区孤立的旧主直读本地陈旧内存破坏线性一致性，`ReadIndex` 在确认本任期已提交条目（如首条 `no-op`）后记下 `commitIndex`，广播一轮空心跳获多数派确认仍在位，等状态机追平水位后读内存，零写盘且无物理时钟假设；`LeaseRead` 利用多数派心跳后的最小选举超时扣减漂移裕度省去网络往返，但畏惧时钟跳变与虚拟机长暂停。

3. **直接从 `3` 节点切换至 `5` 节点为何会脑裂？单节点增删与状态机内嵌去重表各自解决了什么问题？**
   异步网络下各机收到新配置存在时间差，直接切换会在过渡瞬间允许两台旧节点按 `2/3` 选出一主、同时另三台节点按 `3/5` 选出另一主，两个多数派互不相交导致双主脑裂。每次仅增删 `1` 台投票节点的单步变更由鸽巢原理保证任意新老多数派必有交集（联合共识则靠过渡期同时要求新老双多数派达成安全）。将 `(client_id, seq)` 去重表内嵌于复制状态机并随快照持久化，可确保旧主提交后回包前崩溃、客户端向新主重传时，新主命中已复制的去重记录而不重复执行非幂等操作。

4. **协调服务为何专管小容量元数据？分布式锁为何必须配合单调防护令牌（Fencing Token）才真正安全？**
   协调服务受单共识组领导者带宽与多数派刷盘制约，写吞吐无法随副本数水平扩展，故专注托管配置、服务发现、租约与选主等高关键控制面元数据。客户端获租约锁后若遭遇超过租约 `TTL` 的垃圾回收停顿，协调服务会过期释锁并授给新客户端；原客户端苏醒后发出的迟到写报文会覆写新数据。由协调服务授锁时颁发严格单调递增的 `fencing_token`（如 `ModRevision`），并由下游存储服务器拒绝一切令牌小于已见最高水位的过期写入，方能实现异步环境下的真实互斥。

## 参考来源

- Diego Ongaro, John Ousterhout, *In Search of an Understandable Consensus Algorithm (Extended Version)*（USENIX ATC，2014 年，Raft 共识、Figure 8 提交铁律与联合共识奠基论文）
- Diego Ongaro, *Consensus, Bridging Theory and Practice*（Stanford University 博士论文，2014 年，单节点成员变更证明、快照压缩及 `ReadIndex` / `LeaseRead` 只读优化）
- Mike Burrows, *The Chubby Lock Service for Loosely-Coupled Distributed Systems*（OSDI，2006 年，Google 粗粒度分布式锁、会话租约与防护序号工程论文）
- Patrick Hunt, Mahadev Konar, Flavio P. Junqueira, Benjamin Reed, *ZooKeeper, Wait-free Coordination for Internet-scale Systems*（USENIX ATC，2010 年，临时节点、顺序节点防惊群与 `Watch` 监听原语）
- Martin Kleppmann, *Designing Data-Intensive Applications*（O'Reilly，2017 年，第 8 章与第 9 章，进程停顿幻觉与分布式锁单调防护令牌分析）
- MIT 6.5840（原 6.824）, *Distributed Systems*（公开课程讲义与实验 Labs 3 & 4，Fault-Tolerant Key/Value Service atop Raft Consensus and Dynamic Sharding）
