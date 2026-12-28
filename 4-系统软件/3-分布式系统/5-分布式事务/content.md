# 分布式事务

在第 4.3.2 至 4.3.4 节中，我们依次建立了单对象线性一致性契约以及基于 Paxos 与 Raft 的容错复制状态机，使单个数据分片即便遭遇少数派节点断电或网络丢包，依然能够对外提供宛如单份原子寄存器的强一致读写服务。然而真实业务极少止步于单键操作，当海量业务表因容量或吞吐超出单组服务器上限而被水平拆分为多组数据分片（Shards）后，一笔请求往往需要同时读取并修改散落在不同分片上的多个对象。以跨分片银行转账为例，假设付款账户 `A` 位于分片一的 Raft 组，收款账户 `B` 位于分片二的 Raft 组，转账指令包含“`A` 扣减 `100` 元”与“`B` 增加 `100` 元”两步更新。即便两个分片各自严格满足单键线性一致性，两项隐患仍会暴露。第一项隐患是**部分节点拒绝或崩溃**，若分片一已扣款落盘而分片二因账户冻结拒绝入账，资金便会凭空蒸发；第二项隐患是**并发交错观察**，若审计查询在分片一已扣款而分片二尚未入账的瞬间并发读取两处余额，就会观测到总资金少掉 `100` 元的破损中间态。如何在分片跨越机架乃至大洲且缺乏理想全局时钟的前提下，让多对象读写同时守住原子隔离契约与符合真实物理时间的先后顺序，正是本小节探讨的核心问题。

为确保分析脉络清晰，本小节预先明确三点表述约定。第一，**分布式事务**（Distributed Transactions）特指读写集合跨越多个独立存储分片或服务节点的事务，涵盖并发控制（隔离性）与跨节点原子提交（原子性与持久性）两条正交主线；第二，本地持久化采用 CPU 主机操作系统提供的强制落盘语义（`fsync`），高可用容错则与第 4.3.3、4.3.4 节的 Paxos 或 Raft 共识组衔接；第三，配套仓库 `code/dist_txn.py` 提供了纯 Python 标准库编写的教学示意实现，涵盖严格两阶段锁防死锁、多版本快照隔离写偏斜复现与拦截、带预写日志的两阶段提交崩溃恢复、TrueTime 提交等待校验及 Percolator 主锁提交与 Saga 补偿，全部结论可由 `code/test.py` 直接核验。全节按四步逻辑递进展开，整体脉络如下图所示。

![本小节的逻辑结构导图。围绕跨分片多对象并发读写与节点崩溃下如何兼顾原子隔离契约、实时先后顺序与高吞吐这一核心问题，依次剖析多对象可串行化与悲观乐观及多版本并发控制、两阶段提交全票协议与预写日志及共识分层架构、Google Spanner TrueTime 有界误差时钟与提交等待外部一致性，以及客户端主锁提交、确定性数据库、单边远程内存事务与微服务逆向补偿四大现代演进方向。](fig/roadmap.svg){width=94%}

第一部分将确立多对象事务的 ACID 契约与冲突可串行化判据，剖析强严格两阶段锁（SS2PL）结合等待图或时间戳抢占防死锁的机理，对比乐观并发控制（OCC）无锁校验的负载边界，并深入多版本并发控制（MVCC）与快照隔离（SI），揭示写偏斜（Write Skew）异常的成因与可串行化快照隔离（SSI）拦截之道。

第二部分将辨析多数派共识与两阶段提交（2PC）全票表决的本质差异，拆解协调者与参与者的报文交互及预写日志（WAL）刷盘点，阐明参与者投赞成票后踏入不确定等待态（In-Doubt）引发单点崩溃永久阻塞的缺陷，并给出将协调者与分片均建立在 Raft 或 Paxos 共识组之上的分层高可用架构。

第三部分将聚焦全球分布式数据库 Google Spanner，界定融合多对象可串行化与实时先后顺序的外部一致性目标，解释普通网络时间协议（NTP）时钟无法安全赋予无锁快照戳的原因，并推演 TrueTime 有界误差时钟配合提交等待（Commit Wait）封锁时钟不确定度、支撑跨洲无锁快照只读事务的原理。

第四部分将拓展至现代分布式事务前沿专题，介绍客户端驱动的 Percolator 主锁原子提交（启发了 TiDB 与 CockroachDB）、先借共识层敲定输入全序再免协调执行的确定性数据库 Calvin、依托单边远程直接内存访问（RDMA）的机架级微秒事务 FaRM，以及微服务 Saga 逆向补偿长事务模式。

读完本小节，读者应当能够解释单键线性一致性无法替代多对象事务的原因，区分 `SS2PL`、`OCC` 与 `MVCC` 快照隔离并消除写偏斜异常；能够辨析 `2PC` 与多数派共识的分野，指明关键 `WAL` 刷盘点、阻塞成因及 `Raft/Paxos + 2PC` 分层原理；能够用不等式链证明 Spanner `TrueTime` 与提交等待如何兑现外部一致性及跨洲无锁只读；能够对比 Percolator、Calvin、FaRM 与 Saga 的工程边界与取舍（正文末尾附有简明参考解答，供学完对照自检）。

## 多对象事务契约与并发控制机制

数据库系统用 **ACID 四项契约**界定多对象事务（Transaction）的正确性边界[^gray-acid]。**原子性**（Atomicity）要求跨分片的一组写入作为不可分割整体，要么全部生效，要么在任一环节受阻时彻底回滚；**一致性**（Consistency）要求事务执行前后始终维持业务跨对象不变量（如转账前后总资金恒定，或排班表至少保留一名在岗医生）；**隔离性**（Isolation）要求并发交错执行的事务对外效果等价于按某种次序逐笔独立执行，绝不暴露未决中间脏态；**持久性**（Durability）承诺事务一旦返回提交成功，即便随后掉电重启结果也绝不丢失。在分布式架构下，原子性与持久性由跨分片原子提交配合共识复制兑现，隔离性则由**并发控制**（Concurrency Control）机制守卫。

[^gray-acid]: 事务 ACID 体系、两阶段锁与两阶段提交恢复日志由 Jim Gray 与 Andreas Reuter 在《Transaction Processing, Concepts and Techniques》（1992 年）中系统奠定；乐观并发控制由 H. T. Kung 与 John T. Robinson（ACM TODS，1981 年）提出；快照隔离写偏斜异常由 Hal Berenson 等（ACM SIGMOD，1995 年）揭示，可串行化快照隔离（SSI）由 Michael J. Cahill 等（ACM SIGMOD，2008 年）确立。

衡量并发隔离强度的黄金准则是**可串行化**（Serializability），即并发事务的实际交错调度在结果上完全等价于这批事务的某种**串行全序排列**（若再叠加上第 4.3.2 节线性一致性的全局实时先后约束，即升级为**严格可串行化**或**外部一致性**）。工程上普遍采用可高效判定的充分条件**冲突可串行化**（Conflict Serializability）。不同事务访问同一键且至少含一次写入时构成冲突对，细分为**写读冲突**（WR）、**读写冲突**（RW）与**写写冲突**（WW）。以事务为顶点、从先执行冲突操作者指向后执行者绘有向边即得**冲突优先图**（Conflict Serialization Graph），该图**有向无环**即可充要保证冲突可串行化。围绕如何在线阻止冲突成环，演化出悲观加锁、乐观校验与多版本快照三条主流路线，如下图所示。

![悲观严格两阶段锁对比乐观并发控制三阶段流程，以及多版本并发控制快照隔离下的写偏斜异常与可串行化快照隔离拦截图。左栏展示强严格两阶段锁持锁至事务终点统一释放的包络，以及乐观并发控制无锁读取、提交前读集校验与落盘写入三阶段；右栏以医院双医生并发请假为例，展示快照隔离因写集不相交放过双向读写反依赖环而酿成零人在岗的写偏斜违例，并给出可串行化快照隔离与显式悲观加锁两条根治路径。](fig/concurrency_write_skew.svg){width=94%}

第一条路线是以**强严格两阶段锁**（Strict Two-Phase Locking，简称 SS2PL）为代表的**悲观并发控制**。数据项配备只读间兼容的**共享读锁**（`S` 锁）与排他互斥的**排他写锁**（`X` 锁）。基础两阶段锁区分只加不放的生长阶段与只放不加的收缩阶段；如前图左栏上半部所示，工业界通行的 **SS2PL** 进一步强制事务持有所获全部 `S` 锁与 `X` 锁**直至整笔事务彻底完成提交或回滚后才一次性统一释放**，既彻底杜绝读脏数据引发的级联回滚，又令锁释放点次序天然决定冲突图拓扑序。悲观持锁需应对跨分片循环等待造成的**分布式死锁**，除周期汇总**等待图**（Wait-For Graph）检测环路并牺牲年轻事务外，常采用免跨机汇总的**时间戳死锁预防**。赋予事务单调启动戳 `tx_ts`（值越小越年老）后，抢占式 **Wound-Wait** 令老事务直接击伤抢占年轻持锁者迫其回滚，年轻事务遇老事务则等待；非抢占式 **Wait-Die** 令老事务等待而年轻事务自行中止。两者均强制等待边严格遵循单一时间戳方向，从根源上消除环路，如 `code/dist_txn.py` 中的 `SS2PLLockManager` 所示。

```python
    def acquire_x(self, txid, tx_ts, key):
        """申请排他锁；老事务（时间戳更小）抢占年轻持锁者，年轻事务则等待。"""
        if key not in self.exclusive:
            self.exclusive[key] = (txid, tx_ts)
            return "GRANTED"
        holder_id, holder_ts = self.exclusive[key]
        if holder_id == txid:
            return "GRANTED"
        if tx_ts < holder_ts:
            # Wound-Wait 老事务击伤年轻事务并迫使其回滚放锁，等待边仅从年轻指向年老，必无环
            self.release_all(holder_id)
            self.aborted.add(holder_id)
            self.exclusive[key] = (txid, tx_ts)
            return "WOUNDED_HOLDER_AND_GRANTED"
        return "WAIT"
```

第二条路线是**乐观并发控制**（Optimistic Concurrency Control，简称 OCC）。如前图左栏下半部所示，OCC 分为三步，**读取阶段**无锁读版本并将修改暂存私有工作区；**校验阶段**在提交前原子核验读集 `ReadSet` 在此期间是否被并发已提交事务改写；**写入阶段**在校验通过时落盘写集，冲突则中止重试。OCC 在低冲突读多写少场景免除了锁表开销，但在秒杀库存等高争用热点键上会因大面积校验撞车引发浪费算力的**中止抖动**（Abort Thrashing）。

第三条路线是现代数据库（详见第 8.3.1 节）广泛采纳的**多版本并发控制**（Multi-Version Concurrency Control，简称 MVCC）与**快照隔离**（Snapshot Isolation，简称 SI）。MVCC 为每个键维护按提交时间戳升序的历史不可变版本链。事务凭启动戳 `start_ts` 无锁读取不超过 `start_ts` 的最新已提交版本，写事务则在链尾追加新版本，达成**“读不阻塞写、写亦不阻塞读”**；同时借**先提交者胜出**（First-Committer-Wins）在写集已被更新时中止后提交方，拦截同键丢失更新。

然而标准快照隔离**未达到可串行化**，它会漏过**写偏斜**（Write Skew）异常！如前图右栏所示，医院底线要求至少 `1` 名医生在岗，初始 `ts = 10` 时 `Alice` 与 `Bob` 均在岗（`2` 人）。两人同时请假，并发事务 $T_1$ 与 $T_2$ 均在 `start_ts = 10` 快照下读到 `2` 人在岗，随即 $T_1$ 改写 `Alice = 休假`（`commit_ts = 15`），$T_2$ 改写 `Bob = 休假`（`commit_ts = 18`）。因双方写集 `{Alice}` 与 `{Bob}` **互不相交**，先提交者胜出规则双双放行，最终变成 `0` 人在岗！其图论根源是 $T_1$ 读旧 `Bob` 被 $T_2$ 改写（$T_1 \xrightarrow{rw} T_2$）与 $T_2$ 读旧 `Alice` 被 $T_1$ 改写（$T_2 \xrightarrow{rw} T_1$）闭合成双向读写反依赖环。根治路径有二，一是升级为**可串行化快照隔离**（Serializable Snapshot Isolation，简称 SSI），追踪读集并发覆盖以检测 `rw` 反依赖环并中止后提交方（见下方 `MVCCStore.commit`）；二是在业务查询时显式加 `SELECT ... FOR UPDATE` 提升为排他写锁串行化。

```python
    def commit(self, txn, serializable=False):
        """serializable=False 为标准快照隔离；serializable=True 额外核验读集拦截写偏斜。"""
        # 先提交者胜出（First-Committer-Wins）拦截并发写写覆盖冲突
        if self._has_newer_version(txn["write_set"], txn["start_ts"]):
            return False, None
        # 可串行化护栏检测读集在快照后是否被并发改写（阻断读写反依赖环）
        if serializable and self._has_newer_version(txn["read_set"], txn["start_ts"]):
            return False, None
        self.clock += 5
        cts = self.clock
        for k, v in txn["write_set"].items():
            self.versions.setdefault(k, []).append((cts, v))
        return True, cts
```

## 跨分片原子提交与两阶段提交协议

当跨分片事务准备提交时，所有参与分片必须对最终结局（`Commit` 或 `Abort`）达成一致。此处务必厘清**多数派共识（第 4.3.3/4.3.4 节 Paxos/Raft）与原子提交协议的本质分野**。共识组内各副本保存**完全同构的同一份状态**，只要多数派存活同意即可屏蔽少数派故障继续推进；而跨分片事务中的分片 `P1`（管账户 `A`）与分片 `P2`（管账户 `B`）分别掌管**完全异构且互不可替的独立数据**，因此必须遵循**全票赞成制**——只有**全部参与分片均投赞成票 `Yes`** 方可全局提交，只要**任一分片投反对票 `No` 或超时失联**，全局事务必须无条件 `Abort`！实现该契约的基石是**两阶段提交协议**（Two-Phase Commit，简称 2PC），其时序、预写日志（Write-Ahead Logging，简称 WAL）刷盘点及分层容错架构如下图所示。

![两阶段提交协议消息时序、预写日志刷盘点与阻塞窗口，以及多数派共识对比全票提交及工业分层架构图。左栏展示准备投票与最终裁决两阶段交互、参与者投赞成票前刷盘预备日志、协调者刷盘全局提交点及不确定等待态持锁窗口；右栏对比多数派共识与全票两阶段提交，并展示将协调者与分片均建立在 Raft 或 Paxos 共识组之上以消除单机宕机阻塞的分层架构。](fig/two_phase_commit_paxos.svg){width=94%}

两阶段提交设一个**协调者**（Coordinator）与若干分片**参与者**（Participants），正常路径耗费两次网络往返。在阶段一**准备投票阶段**，协调者并行下发 `Prepare(txid)`。参与者核验本地锁与业务约束，若失败可直接写 `ABORT` 放锁并回 `Vote No`；若决定投 `Vote Yes`，参与者**在回包前必须先将含新旧镜像与锁状态的 `PREPARED` 记录强制刷盘（`WAL fsync`）**！一旦投出 `Yes`，参与者即放弃单方回滚权，踏入持锁不可悔票的**不确定等待态**（In-Doubt），承诺即便自身随即掉电重启也能按协调者后续指令完成提交或回滚。在阶段二**裁决阶段**，协调者唯有收齐全部 `Vote Yes` 才将 `COMMIT(txid)` **刷入协调者自身 WAL**（此刷盘完成瞬间即整笔分布式事务**唯一的全局原子生效点**），否则记录 `ABORT(txid)`；随后协调者广播最终裁决，各参与者落盘结局、释放全部 SS2PL 锁并回 `Ack`。在工程优化上，工业界普遍采用**假定回滚**（Presumed Abort）日志协议，即协调者在决定回滚时无需等待回滚日志同步刷盘即可直接下发 `Abort`，崩溃重启后凡在协调者 WAL 中查不到 `COMMIT` 记录的未决事务一律按回滚答复询问者，省去了失败路径上的协调者强制刷盘开销，详见 `code/dist_txn.py` 中的如下核心实现。

```python
    def prepare(self, txid, deltas):
        """阶段一校验锁与余额约束；投赞成票前必须先将 PREPARED 记录刷入 WAL。"""
        if any(a in self.locks and self.locks[a] != txid for a in deltas):
            self.wal.append(("ABORT", txid))
            return False
        patch = {a: self.balances.get(a, 0) + d for a, d in deltas.items()}
        if any(bal < 0 for bal in patch.values()):
            self.wal.append(("ABORT", txid))
            return False
        for acc in patch:
            self.locks[acc] = txid
        self.wal.append(("PREPARED", txid, patch))
        self.in_doubt[txid] = patch
        return True
```

```python
    def execute(self, txid, plan, crash_after_prepare=False):
        """plan 为 [(participant, deltas), ...]；全票 Yes 时先写协调者 COMMIT 日志再下发。"""
        votes = []
        for part, deltas in plan:
            votes.append(part.prepare(txid, deltas))
        if crash_after_prepare:
            return "COORDINATOR_CRASHED_IN_DOUBT"
        decision = all(votes)
        self.wal.append(("COMMIT" if decision else "ABORT", txid))
        for part, _ in plan:
            part.decide(txid, commit=decision)
        return "COMMITTED" if decision else "ABORTED"
```

单机版 2PC 的致命软肋在于它是**阻塞型协议**。如前图左栏底部所示，一旦参与者 `P1` 投出 `Yes` 进入不确定等待态后，协调者 `C` 突然宕机且唯一可能知晓结局的参与者 `P2` 也同时失联，`P1` 便陷入死局——既不敢擅自回滚（万一 `P2` 已收到 `Commit` 对外生效），亦不敢擅自提交（万一 `P2` 投的是 `No`），只能长期霸占热点行 SS2PL 排他锁无限期阻塞（三阶段提交 3PC 假定同步有界延迟网络，在真实异步网络分区下会引发脑裂不一致，工业界极少采用）。工业界根治单点阻塞的标准解法是前图右栏所示的 **`Raft/Paxos + 2PC` 正交分层架构**，将协调者与每个参与者分片自身都组建为 `3` 或 `5` 副本的 Raft/Paxos 共识组，把单机 `WAL` 刷盘升级为共识组多数派日志复制；任何主节点宕机时，组内毫秒级选出新主读取多数派日志接力完成 2PC 裁决放锁，彻底消除单机故障永久阻塞。

## Google Spanner 与 TrueTime 外部一致性

当 Google 设计跨大洲全球分布式数据库 **Spanner**[^corbett-spanner] 时，在 `Paxos + 2PC + SS2PL` 之上提出了两项终极工程目标。第一项是**外部一致性**（External Consistency，亦称**严格可串行化** Strict Serializability），统一了多对象可串行化与单对象线性一致性，强制全局串行顺序严格服从真实物理时间先后——**凡事务 $T_1$ 提交返回之后才在真实时间启动的新事务 $T_2$，系统赋予它们的全局提交时间戳必满足 $s_1 < s_2$**。第二项是**跨洲无锁一致性快照只读事务**，海量跨国只读查询与审计报表无需申请任何 SS2PL 锁或运行 2PC，仅凭时间戳 $s_{\text{read}}$ 即可就近读取本地大洲从副本的 MVCC 历史快照且不阻塞并发写入。

[^corbett-spanner]: 全球外部一致性数据库、TrueTime 有界误差时钟与提交等待机制由 James C. Corbett、Jeffrey Dean 等在《Spanner, Google's Globally-Distributed Database》（USENIX OSDI，2012 年）中提出。

普通 NTP 时钟因双程网络排队不对称常存在数十毫秒未知偏斜，若美洲分片时钟偏快为先提交的 $T_1$ 赋时间戳 `110`，而欧洲分片时钟偏慢为随后启动的 $T_2$ 赋时间戳 `93`，按 `102` 读取快照便会荒谬地看见后发生的 $T_2$ 却漏掉先提交的 $T_1$，直接击穿外部一致性。Spanner 的核心洞见在于，只要利用硬件把物理时钟误差严格关进**已知且极窄的显式上界 $\varepsilon$**，就能靠短暂的**提交等待**（Commit Wait）消除时钟偏斜危害。为此每座机房部署同时配备 **GPS 接收机**（无累积漂移但受天线与射频干扰）与**铷原子钟**（独立振荡仅具极小有界漂移，故障模式正交）的时间主服务器；业务机器每 `30` 秒交叉校时并在间隔期按晶振最坏漂移率（如 `200 μs/s`）保守放大误差包络，向上层暴露 **TrueTime API**，其机理与证明如下图所示。

![Google Spanner TrueTime 误差区间接口与提交等待外部一致性几何证明，以及读写复制重叠优化与跨洲无锁一致性快照只读机制图。左栏展示双源冗余提供的有界误差区间，并在真实时间轴上推演按区间右端点选戳、等区间左端点越过提交戳才放锁返回的提交等待不等式链；右栏展示提交等待与跨机房 Paxos 复制并行重叠技巧，以及依托副本安全时间水位实现跨洲零加锁快照只读的路径。](fig/spanner_truetime_commit_wait.svg){width=94%}

调用 `TT.now()` 直接返回显式闭区间 $[t_{\text{earliest}},\, t_{\text{latest}}]$，不确定度半宽 $\varepsilon = (t_{\text{latest}} - t_{\text{earliest}}) / 2$ 通常仅 `1` 至 `7 ms`，硬件契约保证调用瞬间的**绝对物理真实时间** $t_{\text{abs}}$ 必落在区间内部（$t_{\text{earliest}} \le t_{\text{abs}} \le t_{\text{latest}}$）；谓词 `TT.after(t)` 仅在 $t_{\text{earliest}} > t$ 时返回真。在此之上，Spanner 读写事务严守两条定序铁律。第一条是**起始选戳规则**（Start），跨分片 2PC 中各参与者主副本在刷写 `PREPARED` 前先赋单调递增预备戳 $s_{\text{prep}, i}$，协调者收齐赞成票后选取全局提交时间戳
$$s \ge \max\Big(\text{TT.now().latest},\; \max_{i} s_{\text{prep}, i}\Big)$$
第二条是**提交等待规则**（Commit Wait），协调者选定 $s$ 后，**强制推迟释放 SS2PL 锁与对外返回，直至 `TT.after(s)` 为真（即等到某时刻 $t_b$ 满足 $\text{TT.now().earliest} > s$）方可放锁可见**！

由前图左栏下半部时间轴可一步证得外部一致性。设 $T_1$ 在真实时刻 $t_{\text{commit}}(T_1) = t_{\text{abs}}(t_b)$ 结束提交等待返回，依放行条件必有 $s_1 < t_{\text{earliest}}(t_b) \le t_{\text{commit}}(T_1)$。对任意在 $T_1$ 返回后才启动的事务 $T_2$，有 $t_{\text{commit}}(T_1) < t_{\text{start}}(T_2)$；当 $T_2$ 协调者在 $t_c \ge t_{\text{start}}(T_2)$ 按起始规则选戳 $s_2 \ge t_{\text{latest}}(t_c)$ 时，即便该机房时钟在误差界内偏慢至极限，右端点仍必覆盖真实时间 $t_{\text{abs}}(t_c) \le t_{\text{latest}}(t_c)$。串联两段不等式即得
$$s_1 < t_{\text{commit}}(T_1) < t_{\text{start}}(T_2) \le t_{\text{abs}}(t_c) \le s_2 \implies s_1 < s_2$$
因选戳时 $s_1 \approx t_{\text{abs}}(t_a) + \varepsilon$、放行时 $t_{\text{abs}}(t_b) - \varepsilon > s_1$，提交等待平均耗时约 **$2\varepsilon$**。如前图右栏所示，协调者选定 $s_1$ 后立即并发启动跨机房 Paxos 提交日志复制，将数毫秒的 `2ε` 等待与广域网共识往返**并行重叠掩蔽**，几乎不增加额外广域延迟；升级原子钟与机房校时网压窄 $\varepsilon$ 更可直接缩短热点持锁窗口。配套代码 `code/dist_txn.py` 验证了极端反向偏斜下的单调定序。

```python
def spanner_commit_with_wait(clock, max_prepare_ts=0):
    """按 Spanner Start 与 Commit-Wait 两条规则分配外部一致性提交时间戳。"""
    # Start 规则要求全局提交戳 s 不小于协调者当前 TT.now().latest 与各分片预备戳
    _, latest = clock.now()
    s = max(latest, max_prepare_ts + 1)
    waited_ms = 0
    # Commit-Wait 规则强制推迟锁释放与对外可见，直至 TT.now().earliest > s
    while not clock.after(s):
        clock.advance(1)
        waited_ms += 1
    return s, clock.abs_time, waited_ms
```

在此基础上，**跨洲无锁只读事务**直接取 `s_read = TT.now().latest` 并就近访问本地从副本。每个副本维护单调递增的**安全时间水位** $t_{\text{safe}} = \min(t_{\text{safe}}^{\text{Paxos}},\, t_{\text{safe}}^{\text{TM}})$，其中 $t_{\text{safe}}^{\text{Paxos}}$ 为副本已连续应用的最高 Paxos 日志时间戳，$t_{\text{safe}}^{\text{TM}}$ 在本地无 `In-Doubt` 未决 2PC 事务时为 $+\infty$，否则取全部未决事务最小预备戳减一（$\min_i s_{\text{prep}, i} - 1$，确保不会再有提交戳 $\le t_{\text{safe}}$ 的新写入落定）。只要 $t_{\text{safe}} \ge s_{\text{read}}$，从副本即可当场按 MVCC 无锁返回外部一致历史快照。

## 分布式事务演进与现代研究专题

绝大多数企业与开源云环境缺少遍布全球机房的专用原子钟与 GPS 硬件。围绕如何在通用商用集群、高速机架网络及松耦合异构微服务中突破传统两阶段提交的延迟与锁争用瓶颈，现代分布式事务演化出四类重要范式，如下图所示。

![现代分布式事务四大演进范式对比图。左上展示 Percolator 客户端驱动主锁原子翻转及崩溃自愈提交；右上展示 Calvin 先由共识层敲定全局输入序列再确定性免协调执行的架构；左下展示 FaRM 利用单边远程直接内存访问与非易失内存实现数十微秒机架级乐观事务的路径；右下展示微服务正向本地子事务链与逆序幂等补偿组成的 Saga 长事务模式。](fig/modern_dist_txn_paradigms.svg){width=94%}

第一类是 **Google Percolator**[^modern-txns] 开创并启发 **TiDB** 与 **CockroachDB** 的**客户端驱动去中心化主锁两阶段提交**。它在底层单行原子表上为每键设立 `data`、`lock` 与 `write` 三列，事务在启动与提交阶段需获取全局单调时间戳 `start_ts` 与 `commit_ts`。在这一授时环节，开源生态衍生出两条代表路线，其一是 **TiDB** 沿袭 Percolator 采用中心化**时间戳授时器**（Timestamp Oracle，简称 TSO，由 Placement Driver 主节点批量向 Raft 预申请内存递增号段，单机每秒可发放数千万严格线性一致时间戳，同城延迟极低但跨大洲部署会多出广域授时往返）；其二是 **CockroachDB** 在无原子钟的通用云主机上改用第 4.3.2 节介绍的**混合逻辑时钟**（HLC）本地去中心化赋戳，当读事务偶遇提交戳落在 `[read_ts, read_ts + max_offset]` 时钟偏斜不确定窗口内的新版本时，主动抬高 `read_ts` 执行轻量**读重启**（Read Restart）以在无专用硬件下逼近外部一致性。阶段一 `Prewrite` 由客户端锁定所有待写键，任选一键作**主锁**（Primary Lock），其余**从锁**（Secondary Locks）均写入指向主锁键名的指针；阶段二 `Commit` 客户端仅向主锁所在行发起**单行原子写**，摘除主锁并记入 `write` 列 `commit_ts -> start_ts`。主锁单行翻转瞬间即构成全局唯一原子生效点！即便无状态客户端中途崩溃，任何后续读者遇到残留从锁时只需顺指针回查主锁行——若主锁已提交则代为将从锁**前滚**（Roll-Forward）为可见记录，若主锁未提交则抹除主锁完成回滚清理，绝无永久阻塞，见 `code/dist_txn.py` 中的 `PercolatorStore`。

[^modern-txns]: 主锁去中心化提交由 Daniel Peng 与 Frank Dabek 在《Large-scale Incremental Processing Using Distributed Transactions and Notifications》（USENIX OSDI，2010 年）中提出；确定性数据库参见 Alexander Thomson 等《Calvin》（ACM SIGMOD，2012 年）；单边 RDMA 事务参见 Aleksandar Dragojević 等《FaRM》（ACM SOSP，2015 年）；补偿长事务由 Hector Garcia-Molina 与 Kenneth Salem 在《Sagas》（ACM SIGMOD，1987 年）中提出。

```python
    def commit_primary(self, start_ts, commit_ts, primary):
        """阶段二单行原子摘除主锁并写入 Write 记录，构成整笔事务唯一生效点。"""
        if self.locks.get(primary) != (start_ts, primary):
            return False
        del self.locks[primary]
        self.writes.setdefault(primary, []).append((commit_ts, start_ts))
        return True

    def _resolve_stale_lock(self, key):
        """读者遇到崩溃残留从锁时，回查主锁行状态以确定性推进提交或清理回滚。"""
        lock_ts, primary = self.locks[key]
        pri_commits = [cts for cts, sts in self.writes.get(primary, []) if sts == lock_ts]
        if pri_commits:
            # 主锁已原子提交，代为将从锁前滚（Roll-Forward）转为可见 Write 记录
            del self.locks[key]
            self.writes.setdefault(key, []).append((pri_commits[0], lock_ts))
        else:
            # 主锁未提交，代为摘除主锁与当前残留从锁以完成回滚清理
            self.locks.pop(primary, None)
            self.locks.pop(key, None)
```

第二类是以 **Calvin** 为代表的**确定性数据库**（Deterministic Databases）。传统 `SS2PL + 2PC` 热点吞吐受限的根源在于事务抱着锁苦等跨网投票以应对远端死锁或磁盘错误等运行期不确定性。Calvin 在执行前增设轻量前置**定序层**（Sequencer），借 Paxos/Raft 先行敲定全局唯一的**事务输入批次全序**并固化随机与时间参数；随后各分片严格按同一序号全序授予本地锁并确定性执行。因所有分片状态机确定且输入同序，业务约束成败各分片必得出一致结论，**彻底省去了运行期 2PC 投票往返与预备日志刷盘**，把持锁时间压缩至纯内存微秒级！其工程边界是定序前须预知完整读写键集合，读依赖键需先跑一轮无锁“侦察读”（Reconnaissance Read）。

第三类是衔接第 4.2.5 节高速网络的**机架级单边 RDMA 分布式事务**（如微软 **FaRM**）。FaRM 利用百吉比特无损网络与带锂电池掉电保护的**非易失内存**（NVRAM），在乐观读取后用单边 `RDMA` 锁写集、再用单边 `RDMA READ` 跨越网卡直接无锁校验远端内存读集版本号（远端 CPU 零内核中断），最后用单边 `RDMA WRITE` 将提交日志直写多副本 NVRAM 即刻返回，在单机架实现数十微秒延迟与每秒数百万跨机事务吞吐。

第四类是面向跨异构微服务与第三方外部接口（无法开放底层 2PC 锁且耗时数秒）的 **Saga 逆向补偿长事务**。Saga 将长流程拆解为正向本地子事务链 $T_1, T_2, \dots, T_n$ 及语义对冲的**逆向补偿事务** $C_1, C_2, \dots, C_{n-1}$。每步 $T_i$ 在本地库执行完立即提交放锁；若第 $k$ 步（如外部风控拒付）失败，编排器按严格逆序触发 $C_{k-1} \to \dots \to C_1$ 解冻资金并归还库存（见下方 `run_saga`）。**Saga 为换取免长锁高可用彻底放弃了 ACID 隔离性（`I`）**，中间态对并发请求公开可见，故工程落地必须配套“冻结预留”等业务语义锁、防网络重传与乱序悬挂的流水号**严格幂等去重**，并确保补偿动作最终必能成功。

```python
def run_saga(steps):
    """执行跨异构服务 Saga 子事务链；任一步失败时按逆序触发幂等补偿动作。"""
    completed = []
    for idx, (forward_fn, compensate_fn) in enumerate(steps):
        if not forward_fn():
            for comp in reversed(completed):
                comp()
            return False, idx
        completed.append(compensate_fn)
    return True, len(steps)
```

下表汇总了五类分布式事务架构的工程权衡。第 4.3.6 节“分布式存储”将进一步剖析底层分布式文件系统、分片键值存储与云原生数据库如何将共识与事务机制落地于大规模持久化底座之上。

| 分布式事务架构与代表系统 | 并发控制与原子提交机制 | 一致性隔离等级与跨网开销 | 核心优势与工程适用边界 |
|---|---|---|---|
| 共识组加两阶段提交（经典分片库） | `SS2PL` 配跨 `Raft/Paxos` 组运行 `2PC` | 冲突可串行化；需跨分片两轮投票与共识复制 | 通用交互式 SQL 兼容好，共识分层消除了协调者单点崩溃永久阻塞 |
| 有界误差时钟加提交等待（`Spanner`） | `SS2PL + 2PC + Paxos`，配 `TrueTime` 与 `2ε` 提交等待 | 严格外部一致性；跨洲快照只读零加锁不阻塞写 | 跨洲强一致账本与海量只读并存标杆，依赖机房 GPS 与原子钟硬件 |
| 客户端主锁去中心提交（`Percolator`、`TiDB`） | `MVCC`（`SI/SSI`）配主锁单行原子翻转与 `TSO/HLC` | 快照隔离或可串行化；免中心协调者，读者可自愈推进 | 通用商用云硬件易部署，广泛用于现代开源云原生 NewSQL 数据库 |
| 先共识定序后确定性执行（`Calvin`） | 前置共识层敲定输入全序，各分片按同序确定性执行 | 严格可串行化；彻底省去运行期 `2PC` 往返与预备落盘 | 热点高争用短事务吞吐极高，但要求预知读写键集（或前置侦察读） |
| 机架单边远程内存与微服务补偿（`FaRM` / `Saga`） | `FaRM` 用单边 `RDMA + NVRAM`；`Saga` 用正向链配逆序补偿 | `FaRM` 可串行化（数十微秒）；`Saga` 弃隔离性换最终语义原子 | `FaRM` 面向无损机架网极速负载；`Saga` 面向跨异构微服务长流程 |

## 本节核心问题参考解答

关于单键线性一致性局限及 `SS2PL`、`OCC` 与 `MVCC` 快照隔离写偏斜机理。单键线性一致仅保单寄存器实时序，跨分片转账改 `A` 与 `B` 时无法阻止一成一败的部分生效或并发读到扣款未入账的破损中间态。`SS2PL` 持全部读写锁至提交或回滚终点统一释放以保冲突可串行化，借等待图或 `Wound-Wait` 单向抢占消死锁；`OCC` 无锁写私有区并在提交前验读集，低冲突高效但热点争用易中止抖动。`MVCC` 快照隔离令读写互不阻塞并靠先提交者胜出防同键覆盖，但当并发事务读交叠集而写不相交键（如双医生同见两人在岗并各自改休假）时会形成双向 `rw` 反依赖环酿成写偏斜，须靠 `SSI` 检测读集并发失效或 `SELECT FOR UPDATE` 加排他锁拦截。

关于两阶段提交对比多数派共识、关键 `WAL` 刷盘点、阻塞缺陷与共识分层。共识管同构全量副本，多数派存活即可推进；`2PC` 协调掌管异构数据的多个分片，须全票 `Yes` 方可提交，一票 `No` 或失联即全局回滚。参与者回 `Yes` 前须先刷盘 `PREPARED` 日志并踏入持锁不可悔票的 `In-Doubt` 态；协调者收齐 `Yes` 后刷盘 `COMMIT` 构成全局唯一原子生效点。单机 `2PC` 中若参与者投 `Yes` 后协调者宕机且知情同伴失联，存活参与者不敢擅自提交或回滚而持锁永久阻塞。将协调者与分片均组建为 `Raft/Paxos` 共识组，把本地 `WAL` 升级为多数派复制，借自动选主即可彻底消除单机宕机阻塞。

关于 Spanner TrueTime 与提交等待如何保障外部一致性及跨洲无锁快照只读。普通 `NTP` 时钟偏斜未知，跨分片赋戳会导致后发事务获更小版本号。Spanner 借 `GPS` 与铷原子钟双源冗余返回覆盖真实时刻 $t_{\text{abs}}$ 的区间 `[earliest, latest]`（半宽 $\varepsilon \approx 1 \sim 7\text{ ms}$）。协调者选 $s_1 \ge \text{TT.now().latest}$，并按提交等待规则推迟放锁返回直至 `TT.after(s_1)`（即 `earliest > s_1`，耗时约 $2\varepsilon$ 且与 `Paxos` 复制并行重叠），严格导出 $s_1 < t_{\text{commit}}(T_1) < t_{\text{start}}(T_2) \le s_2$。跨洲只读事务取 $s_{\text{read}} = \text{TT.now().latest}$，就近访问安全水位 $t_{\text{safe}} = \min(t_{\text{safe}}^{\text{Paxos}}, t_{\text{safe}}^{\text{TM}}) \ge s_{\text{read}}$ 的从副本无锁读 `MVCC` 快照。

关于 Percolator、Calvin、FaRM 与 Saga 的核心取舍。`Percolator` 在从锁记主锁指针，靠单行原子翻转主锁实现去中心化提交，客户端崩溃后读者回查主锁即可自愈前滚或回滚。`Calvin` 先借共识层敲定全局输入批次全序再各分片确定性同序执行，免除运行期 `2PC` 往返但须预知读写键集。`FaRM` 用单边 `RDMA READ` 验读集、单边写 `NVRAM` 记日志，绕过远端内核达数十微秒延迟。`Saga` 将跨异构服务长流程拆为即时提交的正向子事务链与逆序幂等补偿链，牺牲中间态隔离性（需语义锁与幂等去重防护）换取免长锁高可用。

## 参考来源

- Jim Gray, Andreas Reuter，《Transaction Processing, Concepts and Techniques》，Morgan Kaufmann 出版，1992 年（事务 ACID 契约、强严格两阶段锁、预写日志与两阶段提交奠基著作）；H. T. Kung, John T. Robinson，《On Optimistic Methods for Concurrency Control》，发表于《ACM TODS》，1981 年。
- Hal Berenson 等，《A Critique of ANSI SQL Isolation Levels》，发表于《ACM SIGMOD》，1995 年（快照隔离与写偏斜异常）；Michael J. Cahill, Uwe Röhm, Alan D. Fekete，《Serializable Isolation for Snapshot Databases》，发表于《ACM SIGMOD》，2008 年（可串行化快照隔离 SSI）。
- James C. Corbett, Jeffrey Dean, Michael Epstein 等，《Spanner, Google's Globally-Distributed Database》，发表于《USENIX OSDI》，2012 年（`Paxos + 2PC + SS2PL` 分层、TrueTime 有界误差时钟与提交等待外部一致性）。
- Daniel Peng, Frank Dabek，《Large-scale Incremental Processing Using Distributed Transactions and Notifications》，发表于《USENIX OSDI》，2010 年（Percolator 主锁提交）；Rebecca Taft 等，《CockroachDB, The Resilient Geo-Distributed SQL Database》，发表于《ACM SIGMOD》，2020 年。
- Alexander Thomson 等，《Calvin, Fast Distributed Transactions for Partitioned Database Systems》，发表于《ACM SIGMOD》，2012 年；Aleksandar Dragojević 等，《No Compromises, Distributed Transactions with Consistency, Availability, and Performance》，发表于《ACM SOSP》，2015 年（FaRM）；Hector Garcia-Molina, Kenneth Salem，《Sagas》，发表于《ACM SIGMOD》，1987 年；MIT 6.5840《Distributed Systems》课程讲义。
