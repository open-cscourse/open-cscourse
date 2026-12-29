# Raft 与协调服务

在异步崩溃恢复模型下构建确定性复制状态机（replicated state machine，简称 RSM，让多台服务器按完全相同的顺序执行确定性指令序列以保持状态副本一致），多决议帕克索斯协议（Multi-Paxos，将单槽位共识推广至连续指令流的多副本协议）虽然奠定了多数派交集的理论根基，却在工程落地中埋下了深层隐患。由于经典协议允许多个提议者在任意日志槽位并发乱序发起决议，副本日志中经常残留未决的日志空洞；主节点更迭时，新主必须在对外服务前逐槽探测、跨机拼合与填补历史空洞，稍有疏漏便会在恢复路径中引入幽灵死锁与多副本状态分叉，加之原始协议对持久化边界、快照压缩与在线成员变更留有大量空白，导致工业代码与理论模型严重脱节。2014 年，Diego Ongaro 与 John Ousterhout 提出拉夫特共识算法（Raft consensus algorithm，以工程可理解性为首要设计目标的强主节点复制日志协议，下文简称 Raft）[^434-raft-2014]。Raft 确立了强主节点单向连续日志流原则，规定一切变更日志严格单向从唯一主节点按连续递增索引追加流向其余副本，从源头根除日志空洞，进而将多决议共识正交拆解为领导者选举（leader election，旧主失效时由存活多数派选出唯一新主）、日志复制（log replication，主节点顺序接纳指令并单向复制到其余副本）与安全性（safety，确保任意节点在相同索引处绝不应用不同指令）三条清晰子问题。

[^434-raft-2014]: Diego Ongaro 与 John Ousterhout 在《In Search of an Understandable Consensus Algorithm (Extended Version)》（USENIX ATC，2014 年）中提出 Raft 共识算法、强领导者分解、Figure 8 当前任期日志提交安全准则及联合共识成员变更协议。

## 强主节点分解、三态选举与日志匹配

在由 $2f + 1$ 台服务器组成的 Raft 集群中（容忍任意 $f$ 台节点同时故障），每台节点在任一时刻处于三种角色之一。常态下集群恰好有一台领导者（leader，唯一接纳客户端写入并驱动日志同步的主控节点），其余存活节点皆为被动的追随者（follower，不主动发起请求、仅响应领导者同步或候选人拉票的副本角色）。若追随者在超时窗口内未收到合法领导者心跳，便转为候选人（candidate，自增任期号并广播拉票竞选新主的过渡角色）；候选人收齐严格多数派（至少 $f + 1$ 张）选票即晋升为新领导者，并周期广播空载心跳维持权威。

![节点在追随者、候选人与领导者三态间按任期逻辑时钟转换，并通过 150 ms 至 300 ms 随机化选举超时错开拉票时刻以破除平票活锁。](fig/raft_state_election.svg){width=88%}

为在无全局物理时钟的网络中识别过期主节点，Raft 将时间切分为编号严格单调递增的任期（term，充当集群全局逻辑时钟的整数纪元编号）。每次选举揭幕时，候选人先将本地持久变量 `current_term` 加 1，把本任期唯一选票投给自己（记入持久变量 `voted_for`），再并发发出请求投票远程过程调用 `RequestVote`（远程过程调用，remote procedure call，简称 RPC，跨网络调用远端协议函数的通信机制）。因每台节点在单任期内按先来先得至多投出一票，而任意两个多数派必相交于至少一台公共节点，故同一任期至多诞生一位领导者。所有 `RequestVote` 与追加日志 `AppendEntries` 报文均携带发送方 `current_term`：接收方遇到小于本地任期的旧报文直接拒收；凡观测到严格更大的任期号，无论当前身为候选人或领导者，皆立刻更新 `current_term`、清空 `voted_for` 并退回追随者。在生产网络中，为防止被单向网络分区孤立在外的少数派节点因反复选举超时将自身任期号空转推高、待网络恢复后凭借虚高任期迫使健康领导者无谓退位，工程实现普遍增加预投票（pre-vote，候选人在正式递增任期号前先试探性询问多数派节点是否愿意投票且近期未收到有效心跳的防护阶段），仅在确认多数派确实失联领导者后才递增任期发起正式竞选。

若多台追随者采用相同固定超时并在同一时刻丢失旧主心跳，它们会同时升任候选人自投一票，引发平分选票（split vote，多名候选人瓜分选票致无人过半的竞选僵局）并陷入重复重选活锁。Raft 引入随机化选举超时（randomized election timeout，各节点在预设区间内独立均匀随机采样超时阈值以错开竞选起跑时刻的机制）破除活锁。选举稳定运行要求时间参数满足数量级不等式：单次网络往返时间远小于领导者心跳间隔，心跳间隔远小于随机选举超时下界，而选举超时又远小于单机平均无故障时间。在典型数据中心内，单次局域网往返约 0.5 ms 至 2 ms，领导者心跳间隔常设为 30 ms，允许偶发丢包两次仍不误触重选；各节点每轮在 150 ms 至 300 ms 内独立采样选举超时，如上图下半部分所示，采样到 165 ms 的节点 $S_1$ 比采样到 275 ms 的节点 $S_2$ 早 110 ms 拉票，足以赶在 $S_2$ 超时前收齐多数派选票当选并发出首轮心跳重置 $S_2$ 定时器，而服务器平均无故障时间长达数月，使选举开销占系统总运行时间的比例低于百万分之一。

![单调递增的任期号充当集群全局逻辑时钟，领导者借助紧邻前驱索引与任期核验归纳维护前缀逐条一致的日志匹配不变式。](fig/raft_term_log_match.svg){width=88%}

选出领导者后，客户端写指令由领导者按连续索引封装为含任期号、索引号与指令负载的条目，经 `AppendEntries` 复制至追随者。领导者恪守只追加不覆写原则，绝不篡改自身既有日志。针对主从切换在追随者尾部遗留的未提交分叉，Raft 依靠日志匹配性质（log matching property，断言两份日志若在某索引处任期号相同，则该处及前方全部前缀条目逐条严格一致的归纳不变式）完成对齐。归纳基由单任期单领导者在同索引至多创建一条日志保证；归纳步由紧邻前驱检查执行：领导者发送索引 $i$ 的新条目时必附带位置 $i - 1$ 的前驱双坐标，追随者核对本地前驱索引 `prev_idx` 处的任期不符即拒绝追加。

领导者在内存中为各追随者维护乐观试探游标 `next_index` 与已确认复制水位 `match_index`。如上图下半部分所示，领导者同步索引 5 与 6 的任期 3 条目时携带前驱索引 4 与前驱任期 2，追随者核验索引 4 任期吻合即确认前缀 1 至 4 完全一致，随即截断本地索引 5 处未提交的任期 1 冲突条目并覆写新条目。若前驱失配，朴素实现每次将 `next_index` 减 1 逐步回退，面对积压数千条冲突日志的慢节点会产生数千次网络往返；生产实现让追随者在拒收响应中一并带回冲突条目的任期号及该任期在本地的首条索引，令领导者单次往返即可整段跳过整个冲突任期，迅速定位最后公共祖先并一次性修复后缀。

## 选举限制与当前任期日志提交安全边界

单向日志覆盖安全运转的前提，是新当选领导者自身必须完整持有集群此前所有已提交（committed，已由领导者确认落盘至多数派节点、保证最终必被全体状态机执行的不可逆状态）的日志条目，即满足领导者完备性（leader completeness，若某条目在任期 $T$ 提交，则该条目必存在于所有任期大于 $T$ 的领导者日志中）。Raft 在投票环节设置选举限制（election restriction，投票者比对候选人与本地末尾日志新旧程度，拒绝向日志落后于自己的候选人授票的准入规则），免除了选主后反向拉取修补日志的复杂流程。

`RequestVote` 报文携带候选人末尾日志任期与索引长度，投票者按任期优先、索引长度次之的字典序同本地末尾日志比较：唯有候选人末尾任期更大，或任期相同且总长度不短于本地日志时才授出赞成票。由多数派交集性质可知，任期 $T$ 已提交条目存满多数派 $Q_1$，更高任期新主获票多数派 $Q_2$ 必与 $Q_1$ 交于某公共节点 $S^*$；因 $S^*$ 投赞成票证明新主日志在字典序上不落后于 $S^*$，只要历史提交准则不破坏任期单调性，新主就必含全部已提交记录。

```python
def is_candidate_log_up_to_date(cand_last_term, cand_last_idx, voter_last_term, voter_last_idx):
    """Raft 选举限制判定，候选人末尾日志按 (任期号, 索引号) 字典序不落后于投票者方可获票。"""
    if cand_last_term != voter_last_term:
        return cand_last_term > voter_last_term
    return cand_last_idx >= voter_last_idx
```

然而选举限制仅核对末尾最后一条日志的任期。若新领导者把旧任期遗留条目补齐到多数派后，仅凭副本数过半就直接标记提交，高任期短日志仍可击穿防线。下图右侧展示了 Raft 论文 Figure 8 的五节点（$S_1$ 至 $S_5$）五阶段演化对比。

![选举限制按末尾日志任期与长度字典序拒投落后候选人，配合仅直接提交当前任期日志的准则防止已确认旧条目遭高任期节点覆写。](fig/raft_safety_fig8.svg){width=88%}

五台节点在任期 1 已同步基线索引 1。进入阶段 (a) 任期 2，$S_1$ 当选并在索引 2 写入任期 2 的赋值 200，仅复制到 $S_2$ 后崩溃。进入阶段 (b) 任期 3，与 $S_2$ 断连的 $S_5$ 凭 $\{S_3, S_4, S_5\}$ 三票合法当选，在本地索引 2 写下任期 3 的赋值 999，尚未复制便崩溃。进入阶段 (c) 任期 4，$S_1$ 重启升至任期 4，凭末尾任期 2 获 $\{S_1, S_2, S_3, S_4\}$ 选票重掌主权，并将任期 2 的旧条目复制给 $S_3$，凑满 $\{S_1, S_2, S_3\}$ 多数派。

假如此刻违规将索引 2 的旧条目直接标记提交且 $S_1$ 随即崩溃，系统便滑入灾难分支 (d)：$S_5$ 在任期 5 拉票时，$S_2$ 与 $S_3$ 内存任期虽为 4，末尾日志任期却仍停在 2，而 $S_5$ 末尾日志任期为 3；因 $3 > 2$，$S_5$ 合法赢得 $\{S_2, S_3, S_4, S_5\}$ 四票当选，将已确认的索引 2 强行覆写为数值 999。反之按分支 (e) 的当前任期日志提交安全准则，领导者仅按多数派直接提交条目任期等于 `current_term` 的当前任期日志；待 $S_1$ 在任期 4 追加索引 3 的任期 4 新条目并复制至 $\{S_1, S_2, S_3\}$ 后，三机末尾任期升为 $4 > 3$，彻底阻断 $S_5$ 当选可能，前置索引 2 的旧条目随之依托日志匹配性质间接完成安全提交。正因如此，工业级 Raft 实现规定新领导者当选上任的第一件事便是立即向日志追加一条不改动业务数据的当前任期空操作 `noop` 条目并复制到多数派，哪怕外部暂时没有写请求涌入，也能第一时间收敛历史悬空日志并锚定全局最新提交水位。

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

在 `advance_leader_commit` 中，`term_ok` 守卫严格校验候选提交位点任期是否等于 `self.current_term`：放开守卫时任期 4 确认的 200 会在任期 5 被 $S_5$ 覆写为 999，开启守卫后 $S_5$ 在任期 5 竞选落败，全集群状态一致收敛为 200。

## 持久化刷盘、快照截断与线性一致只读

在崩溃恢复故障模型下，服务器掉电重启后动态随机存取内存（DRAM）中的状态全部归零。为防止重启节点违背停机前参与过的多数派承诺，Raft 规定服务器在每次发出 RPC 请求或发回响应前，凡改动当前任期 `current_term`、本任期选票 `voted_for` 或日志序列 `log`，必须先调用同步刷盘调用（file synchronize，对应操作系统 `fsync` 接口，强制将页缓存修改落入非易失存储介质）。

![节点在回复前先将任期、选票与日志同步刷盘，并利用检查点快照裁除已应用前缀及向落后慢副本流式安装状态镜像。](fig/raft_persist_snapshot.svg){width=88%}

若 `current_term` 或 `voted_for` 未刷盘，节点投完赞成票重启后会在同任期二次授票酿成双主；若 `log` 未刷盘便确认追加，重启丢日志会使已提交条目跌破半数遭新主抹除。相比之下，全局提交水位 `commit_index` 与状态机应用水位 `last_applied` 可驻留易失内存，重启后由本地快照基线配合领导者心跳安全重建。定量核算单机输入输出开销可见，即便在现代非易失存储器标准固态盘（NVMe SSD）上，单次落盘耗时仍需 50 $\mu$s 至 200 $\mu$s，若每条日志串行等待独立刷盘，单共识组写吞吐上限将被限制在每秒 5000 至 20000 次以内。生产存储引擎通过批量组提交（batch group commit，将同一刷盘周期内并发涌入的数十至数百笔日志追加打包进一次连续顺序写与单次落盘的吞吐优化手段）以及允许领导者不等前一批确认即连续发送后续批次的网络流水线化，可将单共识组持续写吞吐提升至每秒十万次以上。

为防止日志无限增长耗尽磁盘并拖慢重启重放，各节点定期在 `last_applied` 处生成检查点快照（checkpoint snapshotting，将某一已应用位点的完整内存状态机序列化落盘并物理裁除历史前缀日志的压缩机制）。如上图右侧所示，节点将内存键值表 `kv_store`、客户端幂等去重表 `dedup_table` 及快照末尾锚点 `last_included_index` 与 `last_included_term` 一并持久化（生产引擎多结合底层键值树的多版本不可变切片或操作系统写时复制机制在后台线程异步写盘，避免阻塞前台状态机执行），随后物理截断前缀日志，仅保留末尾双坐标供后续首条活跃日志校验前驱。

```python
    def take_snapshot(self):
        """在当前 lastApplied 处生成检查点快照，截断已应用前缀日志以释放空间并加速重启。"""
        if self.last_applied <= self.last_included_index:
            return
        snap_idx = self.last_applied
        snap_term = self.term_at(snap_idx)
        keep_offset = snap_idx - self.last_included_index
        self.log = self.log[keep_offset:]
        self.last_included_index = snap_idx
        self.last_included_term = snap_term
        self.persist(with_snapshot=True)
```

当离线许久的慢副本或新扩容节点所需 `next_index` 小于或等于领导者 `last_included_index` 时，对应历史日志已被领导者截断，领导者便改发安装快照调用 `InstallSnapshot` 分块传输快照镜像；慢副本原子替换状态机与去重表、清理冲突旧日志并将 `last_applied` 直接推进至快照水位。

在读多写少负载下，若把只读查询也写入 Raft 日志走多数派落盘，虽能满足线性一致性（linearizability，要求每次操作在调用与返回间某原子时刻全局生效、且后续读取必能观测到物理时间上最新已完成写入的强一致语义），磁盘磨损与尾延迟却难以承受；但若让领导者不做跨机确认直读本地内存，又会在网络分区下返回陈旧脏数据。

![网络分区下孤立旧主直读内存会返回陈旧脏数据，而读索引协议通过一轮多数派空心跳确认主权实现零写盘线性一致只读。](fig/raft_stale_readindex.svg){width=88%}

如上图上半部分所示，旧领导者 $S_1$（任期 2，持旧路由值“v1”）被网络隔断孤立在少数派侧却未知失位，多数派 $\{S_2, S_3\}$ 早已选出新主 $S_2$（任期 3）并在时刻 $t_1$ 提交新路由值“v2”；客户端在 $t_2 > t_1$ 直读孤立旧主 $S_1$ 内存便会读回过期旧值“v1”。为实现零日志落盘的线性一致只读，工业界采用两类高速强读协议[^434-ongaro-phd]。

[^434-ongaro-phd]: Diego Ongaro 在博士论文《Consensus: Bridging Theory and Practice》（Stanford University，2014 年，第 4 章至第 6.4 节）中给出了单节点成员变更证明、快照安装协议及 `ReadIndex` 与 `LeaseRead` 线性一致只读方案。

第一类默认方案是读索引协议（read index，对应 `ReadIndex`，主节点记录当前提交水位并借一轮多数派空心跳确认自身仍在位的零写盘强读协议）：领导者确认本任期已提交过至少一条日志（刚上任先提交首条 `noop` 锚定最新水位）后，记下此刻的提交索引作为读取水位 `read_idx`，随后广播一轮几十字节的空心跳并收齐多数派肯定响应以在纯异步网络下严格证实主权未失，最后等本地状态机追平读取水位后直读内存返回。同一毫秒内并发抵达的数百笔只读查询可合并复用同一轮约 0.5 ms 的局域网空心跳，既完全免除磁盘写入，又可进一步把已确认的 `read_idx` 下发给追随者以水平分摊只读负载。第二类是时钟租约只读协议（lease read，对应 `LeaseRead`，依托有界物理时钟漂移假设在多数派心跳后的安全时间窗内省去网络往返直读内存的协议）：设最小选举超时为 $T_{\text{election}}$、晶振最大相对漂移率为 $\epsilon$，领导者收齐多数派心跳确认后在安全窗口
$$T_{\text{lease}} = \frac{T_{\text{election}}}{1 + \epsilon} - \Delta_{\text{margin}}$$
内确信多数派不会超时改选，直接读内存返回。因虚拟机热迁移暂停或时钟跳变可能击穿漂移裕度 $\Delta_{\text{margin}}$，etcd 与 TiKV 默认启用无时钟假设的 `ReadIndex`。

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

在分区隔离旧主 $S_1$ 的验证场景中，$S_1$ 本地直读误返旧值“v1”，而 `read_index_linearizable` 因心跳未过半以 `QUORUM_UNCONFIRMED` 拦截脏读；多数派侧新主 $S_2$ 则在零新增落盘次数下线性一致返回“v2”。

## 在线集群成员变更与内嵌去重键值服务

生产集群需在线替换故障节点或从 3 副本扩容至 5 副本。若停机改静态配置易中断业务，而若由领导者直接广播新配置从 $C_{\text{old}} = \{S_1, S_2, S_3\}$ 非原子切换至 $C_{\text{new}} = \{S_1, S_2, S_3, S_4, S_5\}$，异步报文到达时间差会使部分节点按 $C_{\text{old}}$ 凑齐 $\{S_1, S_2\}$（3 选 2）选出 $S_1$，同时另一批节点按 $C_{\text{new}}$ 凑齐 $\{S_3, S_4, S_5\}$（5 选 3）在同任期选出 $S_3$；两个多数派互不相交，直接酿成双主脑裂。

![联合共识双多数派过渡与单节点增删消除了非原子扩缩容的双主脑裂，状态机与快照内嵌幂等去重表阻断了跨主重传重复执行。](fig/raft_membership_kv.svg){width=88%}

安全在线重配置将成员配置作为特殊日志写入 Raft，节点一旦将配置条目追加进本地日志便即刻按新配置计票，并采用两类协议消除不相交多数派。第一类是支持单次多节点变动的联合共识（joint consensus，插入同时要求新旧两套配置各自过半同意的过渡配置 $C_{\text{old,new}}$ 的两阶段重配置协议）：首阶段追加并提交 $C_{\text{old,new}}$，期间选举与提交均须同时赢得 $C_{\text{old}}$ 多数派与 $C_{\text{new}}$ 多数派；待 $C_{\text{old,new}}$ 提交后再追加提交纯新配置 $C_{\text{new}}$。

第二类更为简练且被主流引擎广泛采纳的是单节点成员变更（single-server membership change，限制每次配置变更至多增加或移除 1 台投票节点以天然保持新旧多数派交集的增量协议）。只要 $|C_{\text{new}} \triangle C_{\text{old}}| = 1$，任意旧多数派 $Q_{\text{old}}$ 与新多数派 $Q_{\text{new}}$ 必然满足
$$Q_{\text{old}} \cap Q_{\text{new}} \neq \emptyset$$
按奇偶分类核验：奇数 $2k + 1$ 增 1 台至 $2k + 2$ 时，$|Q_{\text{old}}| \ge k + 1$ 且 $|Q_{\text{new}}| \ge k + 2$，元素数之和 $2k + 3 > 2k + 2$，依鸽巢原理必有公共节点；偶数 $2k$ 增 1 台至 $2k + 1$ 时，新旧多数派均至少 $k + 1$ 台，元素数之和 $2k + 2 > 2k + 1$ 亦必相交。从 3 节点扩容至 5 节点只需串行提交 $3 \to 4$ 与 $4 \to 5$ 两步单节点变更。此外，若把刚上线的一台空盘新节点直接加为第 4 台投票节点，多数派门槛会立刻从 2 台升至 3 台，而通过万兆网卡传输一份 4 GiB 状态快照往往耗时数秒，期间原有 3 台老节点只要再坏 1 台就会导致整个集群写停摆；因此生产系统总是先把新节点添加为无投票权学习者（non-voting learner，仅单向接收快照与增量日志追赶进度而不计入投票分母的预备角色），待其日志差距缩至毫秒级后再执行单步变更正式赋予投票权。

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

在此之上构建容错线性一致键值服务时，客户端为每笔写操作赋予唯一客户端标识与单调序号并在超时后重定向新主重传。设客户端向旧主 $S_1$ 发送非幂等字符串追加指令（序号为 1），$S_1$ 已复制到多数派提交应用，却在发回响应前断电崩溃；客户端转向新主 $S_2$ 重传同一请求。若去重缓存仅存于旧主私有内存，新主 $S_2$ 便会重复追加产生双份拼接的错误结果。因此，幂等去重表 `dedup_table` 必须内嵌于确定性复制状态机内部，随 `apply_committed` 在全体副本同步演进，并随检查点快照一并持久化落盘（生产客户端通常在下一笔请求头部附带已收妥的最大序号水位，供状态机安全回收陈旧存根以限制去重表内存体积），确保跨主切换与快照压缩后重传请求均能精准命中历史结果短路返回。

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

## 分布式协调服务、会话租约与栅栏令牌

单一 Raft 共识组内一切写入均须经唯一领导者定序并等待多数派磁盘落盘，持续写吞吐受限于单机网卡与存储带宽，增加追随者只会放大复制扇出而无法水平扩展写容量。因而工业界没有把拍字节（PB）级业务海量数据塞进单共识组，而是在水平分片数据面之上专门演化出 Google Chubby、Apache ZooKeeper 与 Kubernetes 核心存储 etcd 等分布式协调服务（distributed coordination service，依托共识内核托管全局配置、命名服务发现、主控选主与互斥锁等数吉字节以内高关键控制面元数据的基础设施）[^434-chubby-zk]。

[^434-chubby-zk]: 分布式锁与协调服务代表性工作参见 Mike Burrows《The Chubby Lock Service for Loosely-Coupled Distributed Systems》（OSDI，2006 年）与 Patrick Hunt 等人《ZooKeeper: Wait-free Coordination for Internet-scale Systems》（USENIX ATC，2010 年）。

![分布式协调服务依托共识日志清理过期租约临时节点并推送版本监听流，配合单调递增栅栏令牌在下游存储端拦截过期进程误写。](fig/coord_lease_fencing.svg){width=88%}

协调服务提供三项核心原语消除轮询风暴与死节点残留。第一项是存活时间租约（time-to-live lease，简称 TTL 租约，规定客户端须在有效期内周期发心跳续期否则绑定资源自动失效的会话契约）与临时节点（ephemeral node，生命周期与会话租约绑定并在租约到期时自动销毁的动态键值）。服务实例上线时将自身地址注册为绑定 10 s 租约的临时键并周期续期，崩溃断联后临时键自动清理。为严守复制状态机确定性，各副本严禁各自读取本地物理时钟私自删键，必须统一由当前领导者检测超时并向 Raft 追加显式的租约撤销日志，经多数派提交后全体副本在同一日志索引处原子删键。

第二项是全局单调版本号与变更监听（watch，客户端按单调递增版本号建立长连接订阅键前缀，在键值更新或删除时接收服务端流式事件推送的通知原语）。协调服务为每次状态变更分配严格单调递增的 64 位整数修订号 `revision`（ZooKeeper 中为 `zxid`），客户端首次读取路由表后凭当前版本号调用 `watch_since` 持续接收增量写入与删除事件，断线重连时携最后消费版本号续订即可无损补齐变更。

第三项是主控选主与分布式互斥锁。多台备选进程利用原子比较并交换（compare-and-swap，简称 CAS，仅当目标键不存在或版本吻合时才原子更新的条件写原语）争抢创建绑定租约的锁键。若让 $N$ 台落选客户端全部直接监听同一把根锁键，每次持锁者释锁都会瞬间同时唤醒 $N - 1$ 台等待者涌入争抢，经历 $N$ 轮锁交接累计产生 $O(N^2)$ 级报文冲击的惊群效应；生产协调方案让每位竞争者按序创建带单调递增序号的临时排队节点，每台客户端仅监听队列中排在自己正前方的那一个前驱节点，从而将每次释锁的唤醒通知严格收敛至 $O(1)$。然而 Martin Kleppmann 指出，即便协调服务绝对线性一致，单纯依赖租约锁仍无法保护下游共享存储免遭暂停进程并发覆写[^434-kleppmann-ddia]。

[^434-kleppmann-ddia]: 关于进程长停顿击穿纯租约锁的反例与单调栅栏令牌（Fencing Token）防护闭环，参见 Martin Kleppmann《Designing Data-Intensive Applications》（O'Reilly，2017 年，第 8 章）。

考察前图右上方的停顿事故：客户端 1 成功获取 10 s 租约锁，却在向下游存储发写报文前突发长达 15 s 的全局暂停式垃圾回收（stop-the-world garbage collection，简称 STW GC，语言运行时回收堆内存时冻结进程内全部业务与续期心跳线程的停顿现象）；第 10 s 时协调服务判定租约超时合法释锁，客户端 2 取得新锁并率先向存储服务器写入最新数据“V2”；第 15 s 时客户端 1 从停顿中苏醒，内存上下文仍自认持锁，遂发出迟到的旧写报文“V1”，直接静默覆写掉客户端 2 刚落盘的“V2”。

根治这一异步停顿隐患的标准闭环是引入栅栏令牌（fencing token，协调服务每次授锁时一并颁发的严格单调递增整数凭证，供下游存储服务端校验并拦截过期锁持有者的迟到写请求）。协调服务直接以锁键创建时的单调版本号 `revision` 作为 `fencing_token`（如客户端 1 获令牌 33，后续客户端 2 获令牌 34）；下游存储为每份受保护资源记录已见最高水位 `max_token_seen`。当客户端 2 携带令牌 34 与新值“V2”先写入后，存储水位升至 34；稍后苏醒的客户端 1 携带旧令牌 33 与旧值“V1”抵达时，存储服务端核验发现 $33 < 34$ 当即拒绝写入，令互斥正确性彻底摆脱对进程停顿与网络延迟上界的依赖。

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

下表汇总了从底层复制日志到顶层协调控制面的核心状态边界与工程防护准则。

| 核心协议层次 | 关键状态与协议原语 | 潜在故障隐患 | 生产级工程防护准则 |
|---|---|---|---|
| 三态选举与日志匹配 | `current_term`、随机超时、前驱双坐标 | 固定超时引发平票活锁，主从切换残留分叉后缀 | 150 ms 至 300 ms 随机超时错峰拉票，前驱失配回退 `next_index` 单向覆盖 |
| 完备性与日志提交 | 末尾日志字典序比较、`commit_index` | 仅按副本数直提旧任期日志会在后续改选中被高任期短日志覆写 | 拒投落后候选人，仅按多数派直接提交当前任期日志并连带间接提交旧日志 |
| 持久化与前缀快照 | `voted_for`、`log`、快照锚点双坐标 | 重启失忆酿成双投或丢承诺，长日志耗尽磁盘拖慢恢复 | 每次回包前 `fsync` 落盘三元组，定期生成快照并以 `InstallSnapshot` 追平慢机 |
| 高速线性一致只读 | 上任首条 `noop`、`read_idx`、空心跳或租约 | 非对称网络分区下孤立旧主直读本地内存返回陈旧脏数据 | 默认采用 `ReadIndex` 经一轮多数派空心跳确认主权后零写盘读内存 |
| 在线扩缩与幂等键值 | 联合共识、单步增删、内嵌 `dedup_table` | 多节点直切分裂出不相交双多数派，旧主回包前宕机致重传二次执行 | 每次仅增删 1 台投票节点（新机先作学习者追平），去重表内嵌状态机与快照 |
| 协调服务与互斥锁 | TTL 租约撤销日志、单调 `revision`、变更监听 | 客户端获锁后遭遇长垃圾回收停顿，苏醒后迟到旧写报文覆写新数据 | 主节点提交撤销日志确定性清理过期键，授锁发单调 `fencing_token` 由存储端验号 |

至此，单共识组内部从强领导者日志复制、崩溃恢复快照截断、零写盘线性一致强读到防脑裂协调控制面的机制闭环已完整建立。当业务数据规模突破单共识组吞吐上限并水平切分至成百上千个各自运行独立 Raft 组的存储分片之后，横跨多个分片的转账或扣减操作便超出了单一复制状态机的原子边界，接下来第 4.3.5 节将深入剖析跨分片分布式事务、两阶段提交协议与全球级数据库 Spanner 的并发隔离机制。

## 参考来源

| 来源类型 | 文献或课程名称 | 核心对应内容 |
|---|---|---|
| 学术论文 | Diego Ongaro, John Ousterhout, *In Search of an Understandable Consensus Algorithm (Extended Version)*, USENIX ATC, 2014 | Raft 三模块问题分解、强主节点单向日志流、Figure 8 提交安全准则与联合共识 |
| 博士论文 | Diego Ongaro, *Consensus: Bridging Theory and Practice*, Stanford University, 2014 | 单节点成员变更多数派交集证明、快照流式安装及 `ReadIndex` / `LeaseRead` 线性一致只读 |
| 学术论文 | Mike Burrows, *The Chubby Lock Service for Loosely-Coupled Distributed Systems*, OSDI, 2006 | Google 粗粒度分布式锁服务、控制面会话租约与防护序号工程实践 |
| 学术论文 | Patrick Hunt, Mahadev Konar, Flavio P. Junqueira, Benjamin Reed, *ZooKeeper: Wait-free Coordination for Internet-scale Systems*, USENIX ATC, 2010 | 临时节点、顺序节点防惊群效应、全局事务版本号与变更监听原语 |
| 经典教材 | Martin Kleppmann, *Designing Data-Intensive Applications*, O'Reilly, 2017 (Chapters 8 & 9) | 异步网络与客户端垃圾回收长停顿下的租约锁幻觉及单调栅栏令牌端到端防护 |
| 公开课程 | MIT 6.5840 (formerly 6.824), *Distributed Systems*, Labs 3 & 4 | 基于 Raft 共识内核构建带持久化快照与内嵌幂等去重表的容错线性一致键值服务 |
