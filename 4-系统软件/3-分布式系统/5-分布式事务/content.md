# 分布式事务

在单机关系型数据库中，跨表银行转账只需依赖进程内锁表与同一份预写式日志（write-ahead logging，简称 WAL，即修改数据页前先把变更记录顺序追加到持久化日志的恢复机制）即可保证正确性。付款账户扣减 100 元与收款账户增加 100 元由同一存储引擎串行加排他锁，最终归结为操作系统单次强制刷盘调用 `fsync`，掉电重启后要么整笔重放生效，要么整笔回滚抹除。一旦业务表因容量或吞吐超出单机上限而被水平切分为散落于不同服务器的数据分片（shard），单机锁表与单盘原子日志便同时失效。即便第 4.3.2 至 4.3.4 节的 Paxos 与 Raft 共识组使单个分片宛如永不宕机的线性一致寄存器，跨分片转账仍会撞上两道系统难题。第一道难题是部分节点回滚或协调进程中途断电失联，若付款分片已扣款落盘，收款分片却因账户冻结约束触发回滚，或协调者在下发最终裁决前掉电，账本便会陷入资金凭空蒸发或长期持锁停摆的困境；第二道难题是并发交错观察，若审计查询在付款分片刚落盘而收款分片尚未入账的瞬间并发读取两处余额，就会观测到总资金少掉 100 元的破损中间态。在缺乏理想全局时钟的网络之上，跨节点多对象操作必须借助并发控制守卫隔离性，并依靠跨分片原子提交衔接共识复制组兑现原子性与持久性。

## 并发隔离契约与悲观及乐观并发控制

数据库用原子性、一致性、隔离性与持久性（atomicity, consistency, isolation, durability，简称 ACID，界定多对象事务在并发交错与软硬件故障下正确性底线的四项契约）刻画分布式事务（distributed transaction）语义[^435-gray-1992]。原子性要求跨分片的一组写入作为不可分割整体，要么全部生效，要么在任一环节受阻时全部回滚；一致性要求事务执行前后始终维持跨对象业务不变量（如转账前后总资金恒定，或排班表至少保留 1 名在岗医生）；隔离性要求并发交错执行的事务对外效果等价于按某种次序逐笔独立执行，绝不暴露未决中间态；持久性承诺事务一旦返回提交成功，即便随后节点崩溃重启结果也绝不丢失。在分片架构下，原子性与持久性由跨分片原子提交配合共识复制实现，隔离性则由并发控制（concurrency control）机制守卫。

衡量隔离强度的黄金准则是可串行化（serializability），即并发事务的实际交错调度在状态与返回值上完全等价于这批事务的某种全序串行排列。工程上普遍采用可高效在线判定的充分条件冲突可串行化（conflict serializability，通过约束不同事务对同一键读写冲突次序来保证等价于串行调度的准则）。两笔事务访问同一键且至少含一次写入时构成冲突对，细分为先写后读、先读后写与写写冲突三类。以事务为顶点、从先执行冲突操作者指向后执行者绘有向边即得冲突优先图（conflict serialization graph），该图保持有向无环即可充要保证冲突可串行化。围绕如何在线阻止冲突成环，存储引擎演化出悲观封锁与乐观校验两条路线，如下图所示。

![悲观强严格两阶段封锁持锁包络与单向时间戳抢占防死锁机制，以及乐观并发控制无锁读取、提交前读集校验与写入落盘三阶段流程对比图。](fig/ss2pl_vs_occ.svg){width=88%}

悲观并发控制在访问对象前先申请彼此兼容的共享读锁或严格互斥的排他写锁。基础两阶段封锁区分只加不放的生长阶段与只放不加的收缩阶段；若事务未提交便提前放锁，其他事务一旦读取未决修改，遇原事务回滚便会引发连带撤销的级联回滚。工业界普遍采用强严格两阶段封锁（strong strict two-phase locking，简称 SS2PL，要求事务持有所获全部读写锁直至整笔事务彻底完成提交或回滚后才一次性统一释放的封锁协议）。如上图左栏上方所示，SS2PL 彻底杜绝了脏读与级联回滚，且各事务的锁释放点天然决定了冲突优先图的拓扑序。

跨分片悲观持锁必须化解分布式死锁。当 $T_1$ 锁住分片甲的账户 A 并请求分片乙的账户 B，而 $T_2$ 锁住账户 B 并反向请求账户 A 时，全局便陷入循环等待。第一类解法是构建等待图（wait-for graph，以事务为节点、持锁等待关系为有向边的依赖图），周期汇总各分片等待边或设锁超时，检出环路后中止年轻事务。第二类免跨机汇总的解法是基于单调启动戳 `tx_ts`（值越小资历越老）的时间戳死锁预防。抢占式击伤等待（Wound-Wait）令老事务遇到年轻持锁者时直接击伤抢占迫其回滚放锁，年轻事务遇老事务则等待；非抢占式等待死亡（Wait-Die）令老事务等待而年轻事务自行中止。如上图左栏下方及 `SS2PLLockManager` 的 `acquire_x` 实现所示，Wound-Wait 强制存活等待边严格从年轻指向年老，从根源上消除环路，且回滚事务保留原 `tx_ts` 重试不会饥饿。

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

在读多写少的低争用场景下，每次访问维护锁表仍带来额外开销。乐观并发控制（optimistic concurrency control，简称 OCC，假定冲突罕见而先无锁读写私有区并在提交前集中核验读集是否失效的机制）采取先执行后校验路径[^435-kung-1981]。如前图右栏所示，读取阶段无锁读版本并将更新暂存私有工作区；校验阶段在提交前原子核验读集在此期间有无被并发已提交事务改写；写入阶段在校验通过时落盘写集，冲突则放弃工作区重试。OCC 在稀疏冲突下吞吐极高，但在秒杀库存等高争用热点键上会因大面积校验失败引发空耗算力的重试抖动。从定量吞吐账本审视，悲观 SS2PL 的瓶颈由单行持锁时长决定，若一次跨分片事务从获锁到提交放锁需经历 2 ms 的同城网络与日志往返，单个热点行每秒最多只能串行放行约 500 笔更新事务，其余线程只能在队列中休眠等待；而 OCC 虽然省去了加锁排队，一旦 32 个并发工作线程同时竞争同一库存行，每轮仅有 1 笔事务能通过校验，其余 31 笔事务白白耗尽处理器算力后被迫回滚重试，有效吞吐反而随并发度升高而急剧滑坡。

## 多版本快照隔离与写偏斜异常拦截

为彻底解除长耗时只读查询与在线高频写入之间的互斥阻塞，现代数据库（详见第 8.3.1 节）普遍采用多版本并发控制（multi-version concurrency control，简称 MVCC，为每个逻辑键维护按提交时间戳升序排列的不可变历史版本链以分离并发读写的存储机制）。写事务提交时不在原地覆盖旧值，而在版本链尾追加带 `commit_ts` 的新版本，后台垃圾回收器持续追踪全集群所有未结束活跃事务的最小启动时间戳作为安全回收水位，仅异步清理早于该水位的陈旧历史版本，既防止多版本链无限膨胀耗尽内存与磁盘空间，又确保耗时数十秒的后台对账扫描不会阻塞前台毫秒级点查写入。

MVCC 上最经典的隔离等级是快照隔离（snapshot isolation，简称 SI，令事务基于启动时刻历史快照无锁读取并靠先提交者胜出规则拦截同键并发写覆盖的隔离级别）[^435-berenson-1995]。事务凭启动戳 `start_ts` 顺版本链逆向读取满足 $\text{commit\_ts} \le \text{start\_ts}$ 的最新已提交版本，达成读不阻塞写、写亦不阻塞读；提交时执行先提交者胜出（First-Committer-Wins）检查，若写集 `write_set` 中任一键在 `start_ts` 之后已出现新版本，则中止后提交方以防止丢失更新。然而标准快照隔离仍未达到可串行化，它会放过跨键约束下的写偏斜（write skew，并发事务读取重叠快照后各自修改互不相交的目标键，绕过写写冲突检查并共同破坏业务不变量的并发异常），其触发与拦截过程如下图所示。

![多版本并发控制快照隔离在双医生并发请假场景下因写集不相交放过双向读写反依赖环导致写偏斜违例，以及可串行化快照隔离核验读集失效加以拦截的原理图。](fig/mvcc_write_skew_ssi.svg){width=90%}

设急诊排班底线要求至少 1 名医生在岗，初始 `ts = 10` 时 Alice 与 Bob 均在岗（共 2 人）。两人同时请假，并发事务 $T_1$ 与 $T_2$ 同取 `start_ts = 10`，均读到 2 人在岗满足请假前提，随即 $T_1$ 设 `Alice = 休假` 并以 `commit_ts = 15` 提交，$T_2$ 设 `Bob = 休假` 在时刻 18 提交。由于双方写集 `{Alice}` 与 `{Bob}` 互不相交，先提交者胜出规则判定无写写冲突而放行 $T_2$，最终 `ts = 18` 快照剩下 0 人在岗！其图论根源是 $T_1$ 读旧 `Bob` 被 $T_2$ 改写（$T_1 \xrightarrow{rw} T_2$）与 $T_2$ 读旧 `Alice` 被 $T_1$ 改写（$T_2 \xrightarrow{rw} T_1$）闭合成双向读写反依赖环。根治写偏斜有两条工程路径，第一条是升级为可串行化快照隔离（serializable snapshot isolation，简称 SSI，保留无锁快照读并在提交时检测读写反依赖成环风险以中止后提交方的可串行化协议）[^435-cahill-2008]，如下方 `MVCCStore` 的 `commit` 核验 `read_set` 并发失效所示；第二条是在业务查询时显式加 `SELECT ... FOR UPDATE` 将读取升级为排他写锁串行化。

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

## 两阶段提交协议与共识复制高可用分层

跨分片事务准备落盘时，必须厘清跨分片原子提交与第 4.3.3、4.3.4 节 Paxos 及 Raft 多数派共识的本质分野。共识复制组内各副本保存完全同构的同一份状态，只要多数派存活确认即可屏蔽少数派故障继续推进；而跨分片事务中的分片 P1（管账户 A）与分片 P2（管账户 B）分别掌管完全异构且互不可替的独立数据，必须实行全票赞成制，唯有全部参与分片一致投出赞成票方可全局提交，只要任一分片投反对票或超时失联，全局事务必须无条件回滚。实现这一契约的基石是两阶段提交（two-phase commit，简称 2PC，由协调者分准备投票与最终裁决两轮交互并配合两道持久化日志屏障实现跨节点原子生效的提交协议），其时序与阻塞窗口如下图所示。

![两阶段提交协议准备投票与全局提交落盘两道持久化屏障，以及协调者在参与者投赞成票后断电失联引发的不确定等待持锁阻塞窗口图。](fig/two_phase_commit_timeline.svg){width=88%}

在第一阶段（准备投票阶段），协调者向所有参与者并行发送准备请求。参与者核验本地锁与余额非负等约束，若失败可直接写 `ABORT` 放锁并回反对票；若决定投赞成票，参与者在发包前必须先履行第一道持久化屏障，即将含事务标识与新旧镜像的 `PREPARED` 记录强制刷入本地 WAL（执行 `fsync`）。一旦投出赞成票，参与者便放弃单方回滚权，踏入上图红色竖条标示的不确定等待态（in-doubt state），牢牢持有 SS2PL 锁以保证掉电重启后仍能按协调者后续指令履约。在第二阶段（最终裁决阶段），协调者唯有收齐全部赞成票才履行第二道持久化屏障，即将 `COMMIT` 记录强制刷入协调者自身 WAL（此刷盘完成瞬间即整笔分布式事务唯一的全局原子生效点），随后广播最终裁决供参与者落盘放锁。工业界普遍配合假定回滚（presumed abort，规定协调者决定回滚时无需同步刷盘即可下发回滚指令，且崩溃恢复查无提交记录时一律按回滚处理的日志优化协议）省去失败分支刷盘开销，如下方 `TwoPhaseParticipant` 与 `TwoPhaseCoordinator` 所示。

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

单机部署的 2PC 属于阻塞型协议。若参与者 P1 投出赞成票进入不确定等待态后，协调者 C 突然断电且同伴 P2 亦因网络故障失联，P1 既不敢擅自提交（以防 P2 投了反对票），也不敢擅自回滚（以防 P2 已收到提交生效），只能长期霸占热点行排他锁无限阻塞（三阶段提交 3PC 假定同步有界延迟网络，在真实异步网络分区下会引发账本脑裂，工业界极少采用）。根治单点阻塞的标准工业解法是将 2PC 与共识复制组正交叠放，构建如下图所示的分层高可用架构。

![将两阶段提交协调者与各数据分片参与者的持久化日志均建立在 Raft 复制组之上，通过多数派复制与故障自动选主消除单点宕机阻塞的分层架构图。](fig/raft_layered_2pc.svg){width=88%}

在此架构下，协调者与每个数据分片均组建为 3 或 5 副本的 Raft（或 Paxos）复制组，把单机 WAL 刷盘升级为向所在共识组多数派复制日志。即便协调者主节点 C1 在投票后突然断电，组内存活副本 C2 与 C3 也会在数十至数百毫秒内自动选出新主，读取多数派日志中是否含 `COMMIT` 记录并接力下发最终裁决放锁，彻底消除单机故障引发的永久阻塞。在工程部署中，数据库通常直接令某一个参与分片的 Raft 主节点兼任本笔事务的协调者以省去额外网络跳数；当客户端事务的所有读写键恰好落在同一个分片内部时，引擎更可自动退化为一阶段快速提交路径，仅需一次分片内 Raft 多数派日志复制即可完成原子持久化，避免无谓的跨组投票开销。

## 有界误差物理时钟与全球外部一致性

当 Google 设计跨大洲全球分布式数据库 Spanner 时，在 `Paxos + 2PC + SS2PL` 之上确立了两项更高目标[^435-corbett-2012]。第一项是外部一致性（external consistency，亦称严格可串行化 strict serializability，融合多对象可串行化与线性一致性、要求全局等价串行顺序严格服从真实物理时间先后次序的一致性契约），即凡事务 $T_1$ 提交返回后才在真实时间启动的新事务 $T_2$，其全局提交时间戳必满足 $s_1 < s_2$。第二项是跨洲无锁一致性快照只读，允许海量跨国报表与多行只读查询零加锁、零二阶段协调，直接就近读取本地大洲从副本的 MVCC 快照且不阻塞写入。

普通机房采用的网络时间协议（network time protocol，简称 NTP，通过网络报文校准操作系统本地时钟的软件同步协议）因交换机排队不对称与晶振温漂，常存在数十毫秒未知偏斜。若美洲节点时钟偏快将先提交的 $T_1$ 标为 115，欧洲节点时钟偏慢将随后启动的 $T_2$ 标为 92，按时间戳 105 读取快照便会看见后发生的 $T_2$ 却漏掉先提交的 $T_1$，直接击穿外部一致性。Spanner 的核心洞见是借助硬件把时钟误差严格关进已知且极窄的显式上界 $\varepsilon$，再靠短暂的提交等待（commit wait，协调者选定全局提交戳后强制推迟放锁与返回直至最早可能真实时间严格越过该戳的定序机制）抵消偏斜。为此每座机房部署同时配备全球定位系统（global positioning system，简称 GPS，接收卫星信号消除累积漂移但受天线射频干扰的授时装置）接收机与铷原子钟（独立稳定振荡、短中期漂移极小且故障模式与 GPS 正交的原子计时基准）的时间主服务器；存储机器每 30 秒交叉校时并在间隔期按晶振最坏漂移率（约 200 μs/s）线性张开误差包络，暴露 TrueTime 接口。

调用 `TT.now()` 返回显式闭区间 $[t_{\text{earliest}},\, t_{\text{latest}}]$，半宽 $\varepsilon = (t_{\text{latest}} - t_{\text{earliest}}) / 2$ 通常仅 1 至 7 ms，硬件保证绝对物理真实时间 $t_{\text{abs}}$ 必落在区间内（$t_{\text{earliest}} \le t_{\text{abs}} \le t_{\text{latest}}$）；谓词 `TT.after(t)` 仅在 `TT.now().earliest > t` 时返回真。Spanner 读写事务严守两条规则，其时间轴证明与复制重叠如下图所示。

![Google Spanner TrueTime 有界误差时钟区间、提交等待与跨机房 Paxos 日志复制并行重叠以及严格外部一致性不等式链的时间轴证明图。](fig/spanner_truetime_wait.svg){width=90%}

第一条起始选戳规则要求各参与者主节点在复制 `PREPARED` 前先赋单调预备戳 $s_{\text{prep}, i}$，协调者在时刻 $t_a$ 收齐赞成票后选取全局提交时间戳：
$$s \ge \max\Big(\text{TT.now().latest},\; \max_{i} s_{\text{prep}, i}\Big)$$
第二条提交等待规则要求协调者选定 $s$ 后推迟释放 SS2PL 锁与对外返回，直至某时刻 $t_b$ 满足 `TT.after(s)`（即 $\text{TT.now().earliest} > s$）方可放锁可见。顺着上图真实时间轴可一步证得外部一致性。设 $T_1$ 在真实时刻 $t_{\text{commit}}(T_1) = t_{\text{abs}}(t_b)$ 结束等待返回，依放行条件必有 $s_1 < t_{\text{earliest}}(t_b) \le t_{\text{commit}}(T_1)$；对任意在 $T_1$ 返回后才启动的 $T_2$ 有 $t_{\text{commit}}(T_1) < t_{\text{start}}(T_2)$；当 $T_2$ 协调者在 $t_c \ge t_{\text{start}}(T_2)$ 选戳 $s_2 \ge t_{\text{latest}}(t_c)$ 时，即便该机房时钟偏慢至极限，右端点仍必覆盖真实时间 $t_{\text{abs}}(t_c) \le t_{\text{latest}}(t_c)$。串联不等式即得：
$$s_1 < t_{\text{commit}}(T_1) < t_{\text{start}}(T_2) \le t_{\text{abs}}(t_c) \le s_2 \implies s_1 < s_2$$
因选戳取上界 $+\varepsilon$、放行等下界 $-\varepsilon$，提交等待平均耗时约 $2\varepsilon$。协调者选定 $s_1$ 后立即并发启动跨机房 Paxos 提交日志复制，将数毫秒的 $2\varepsilon$ 等待与广域网共识往返并行重叠，几乎不增加额外广域延迟。这一不等式同时揭示了物理时钟精度对分布式数据库吞吐的直接杠杆效应，当机房基础设施通过改进原子钟守时与精密时间协议将不确定度半径 $\varepsilon$ 从 5 ms 压窄至 1 ms 时，热点行在同城复制下的 $2\varepsilon$ 持锁等待时间便从 10 ms 缩短至 2 ms，单行冲突串行写入吞吐上限随之提升至原来的 5 倍，如下方 `spanner_commit_with_wait` 所示。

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

在此基础上，跨洲无锁只读事务直接取 $s_{\text{read}} = \text{TT.now().latest}$ 并就近访问本地从副本。每个副本维护安全时间水位 $t_{\text{safe}} = \min(t_{\text{safe}}^{\text{Paxos}},\, t_{\text{safe}}^{\text{TM}})$，其中 $t_{\text{safe}}^{\text{Paxos}}$ 为副本已连续应用的最高 Paxos 日志时间戳，$t_{\text{safe}}^{\text{TM}}$ 在本地无未决 2PC 事务时为 $+\infty$，否则取全部未决事务最小预备戳减一（$\min_i s_{\text{prep}, i} - 1$）。只要 $t_{\text{safe}} \ge s_{\text{read}}$，从副本即可当场无锁返回外部一致的 MVCC 快照。

## 去中心化主锁、确定性定序与微服务柔性补偿

绝大多数通用云集群缺少专用原子钟与 GPS 硬件。围绕如何在商用服务器、高速机架网络及异构微服务中突破传统两阶段提交的阻塞与持锁瓶颈，现代分布式事务演化出四类代表架构。

第一类是由 Google Percolator 开创并启发 TiDB 与 CockroachDB 的客户端驱动主锁去中心化提交[^435-peng-2010]。它在单行原子键值表上为每键设立存值的 `data` 列、存锁元数据的 `lock` 列与存提交映射（`commit_ts -> start_ts`）的 `write` 列。在授时环节，TiDB 采用中心化时间戳授时器（timestamp oracle，简称 TSO，由调度主节点向 Raft 批量预申请递增号段并在内存中每秒派发数千万严格单调时间戳的组件），同城延迟极低但跨洲部署多出广域授时往返；CockroachDB 则改用第 4.3.2 节的混合逻辑时钟（hybrid logical clock，简称 HLC，结合 NTP 物理时钟与因果逻辑计数器的软时钟机制）本地去中心化赋戳，当读事务遇到落在最大时钟偏斜窗口 $[\text{read\_ts},\, \text{read\_ts} + \text{max\_offset}]$ 内的新版本时主动抬高读戳执行轻量读重启（read restart）。

![Percolator 客户端驱动两阶段提交中从锁记录主锁定位指针、单行原子翻转主锁达成全局生效以及客户端崩溃后新读者回查主锁实现自愈前滚或回滚的机制图。](fig/percolator_primary_lock.svg){width=90%}

如上图所示，阶段一 `Prewrite` 由客户端锁定全部待写键，任选一键作主锁（如 `k1`），其余从锁（如 `k2`）均写入指向主锁键名的指针 `primary = k1`；阶段二客户端仅向主锁行发起单行原子写，摘除主锁并记入 `write` 列，主锁翻转瞬间即构成全局唯一原子生效点，从锁随后异步清理。即便客户端中途崩溃，任何后续读者遇到 `k2` 上的残留从锁只需回查主锁行 `k1`，若主锁已提交则代为将从锁前滚（roll-forward）为可见记录，若未提交则抹锁回滚，彻底消除了客户端崩溃阻塞，如下方 `PercolatorStore` 所示。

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

第二类是以 Calvin 为代表的确定性数据库[^435-thomson-2012]。它在执行前增设前置定序层（sequencer），借 Paxos 或 Raft 先行敲定全局事务输入批次全序并固化随机与时间参数，随后各分片严格按同一序号全序加本地锁并确定性执行。由于输入同序且状态机确定，业务约束成败各分片必得出一致结论，彻底省去了运行期 2PC 跨网投票与 `PREPARED` 刷盘，将热点持锁窗口压缩至纯内存微秒级；其工程边界是定序前须预知完整读写键集（读依赖键需前置无锁侦察读）。

第三类是衔接第 4.2.5 节高速网络的远程直接内存访问（remote direct memory access，简称 RDMA，允许网卡绕过远端内核与处理器中断直接读写授权内存的网络技术）分布式事务系统 FaRM[^435-dragojevic-2015]。FaRM 依托百吉比特无损机架网络与带电池保护的非易失随机访问内存（non-volatile random-access memory，简称 NVRAM，兼具内存微秒级读写速度与掉电不丢数据特性的持久化介质），在乐观读后锁写集、用单边 `RDMA READ` 零中断校验远端读集版本号，再用单边 `RDMA WRITE` 将提交日志直写多副本 NVRAM，在单机架实现数十微秒延迟与百万级跨机事务吞吐。

第四类面向跨异构微服务与耗时数秒的外部第三方接口（无法开放底层数据库 2PC 排他锁），采用 Saga 柔性补偿长事务模式[^435-garcia-1987]，其流程如下图所示。

![跨异构微服务 Saga 柔性长事务由各服务立即本地提交放锁的正向子事务链，以及在后续环节受阻时按严格逆序触发的幂等逆向补偿冲正链构成的执行原理图。](fig/saga_compensation_chain.svg){width=90%}

Saga 将长流程拆为正向本地子事务链 $T_1, T_2, \dots, T_n$ 及语义对冲的逆向补偿事务 $C_1, C_2, \dots, C_{n-1}$。每步 $T_i$ 在本地库执行完立即提交放锁；若第 $k$ 步（如外部风控拒付 $T_3$）失败，持久化编排器按严格逆序驱动 $C_{k-1} \to \dots \to C_1$ 解冻资金并归还库存（见下方 `run_saga`）。Saga 为换取免跨库长锁可用性主动放弃了 ACID 隔离性，中间态对外公开可见，故生产落地必须配套三道业务防护。第一道是设计显式“冻结预留”等业务语义锁（如先预留资源、再确认扣减或取消释放的二阶段业务接口），禁止正向步骤直接执行不可逆的资金划拨；第二道是每个子事务与补偿接口在本地同库维护一张以全局唯一事务流水号为主键的幂等去重状态表，使编排器在网络丢包超时下无限重试仍只产生单次扣减或单次退还效果；第三道是防范补偿请求因网络乱序比延迟在途的正向请求更早抵达，服务端执行空补偿后须立即在状态表中写入作废墓碑，拒绝随后迟到的悬挂正向请求篡改账本。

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

下表从并发控制、提交开销、一致性等级与适用边界四个维度汇总了五类分布式事务架构的工程权衡。

| 分布式事务架构范式与代表系统 | 并发控制与跨节点提交机制 | 一致性隔离等级与关键路径开销 | 工程优势与适用场景边界 |
| --- | --- | --- | --- |
| 共识复制组加两阶段提交（经典分片库） | SS2PL 持锁，跨 Raft 或 Paxos 复制组运行全票 2PC | 冲突可串行化；需两轮跨分片交互与多数派日志复制 | 兼容交互式自由 SQL 会话，共识分层彻底消除协调者单点崩溃永久阻塞 |
| 有界误差时钟加提交等待（Spanner） | SS2PL 配 Paxos 与 2PC，叠加 TrueTime 与约 $2\varepsilon$ 提交等待 | 全球外部一致性；等待与广域 Paxos 重叠，跨洲快照只读零加锁 | 跨大洲强一致账本与海量一致性只读并存标杆，依赖机房 GPS 与原子钟硬件 |
| 客户端主锁去中心化提交（Percolator、TiDB） | MVCC（SI 或 SSI）配主锁单行翻转，采用 TSO 或 HLC 读重启 | 快照隔离或可串行化；免独立协调者，崩溃残留锁可由读者回查自愈 | 完全运行于通用商用云主机，广泛用作现代开源云原生分布式数据库事务底座 |
| 前置共识定序加确定性执行（Calvin） | 执行前借共识层敲定输入全序，各分片按同序确定性加锁执行 | 严格可串行化；省去运行期 2PC 往返与预备刷盘，持锁降至微秒级 | 高争用热点短事务吞吐突出，但要求执行前预知完整读写键集（或前置侦察读） |
| 机架单边远程内存与微服务补偿（FaRM、Saga） | FaRM 借单边 RDMA 直写 NVRAM；Saga 靠正向链配逆序幂等补偿 | FaRM 达可串行化（数十微秒）；Saga 弃隔离性换最终语义一致 | FaRM 面向机房无损高速网络极速负载；Saga 面向跨异构微服务与外部接口长流程 |

从单分片线性一致的 Raft 复制组，到跨异构分片的两阶段提交、有界误差物理时钟支撑的全球外部一致性，再到主锁自愈与微服务逆向补偿，分布式系统得以在节点故障与异步网络之上构筑严谨的多对象状态更新语义。这些共识日志、多版本版本链与预写日志在生产集群中如何落地为可扩展的块存储、分布式文件系统与分片键值引擎，将在下一小节“分布式存储”中深入剖析。

## 参考来源

| 来源类型 | 文献、著作或课程名称 | 核心技术贡献与对应内容 |
| --- | --- | --- |
| 奠基专著 | Jim Gray, Andreas Reuter, *Transaction Processing: Concepts and Techniques*, Morgan Kaufmann, 1992 | 系统确立事务 ACID 四项契约、冲突可串行化、强严格两阶段封锁（SS2PL）、预写式日志与两阶段提交（2PC）崩溃恢复体系 |
| 经典论文 | H. T. Kung, John T. Robinson, *On Optimistic Methods for Concurrency Control*, ACM TODS, 1981 | 提出乐观并发控制（OCC）的读取、读集校验与写入三阶段无锁并发执行模型 |
| 经典论文 | Hal Berenson et al., *A Critique of ANSI SQL Isolation Levels*, ACM SIGMOD, 1995; Michael J. Cahill et al., *Serializable Isolation for Snapshot Databases*, ACM SIGMOD, 2008 | 揭示多版本快照隔离（SI）下的写偏斜（Write Skew）并发异常，并确立追踪读写反依赖环的可串行化快照隔离（SSI）机制 |
| 系统论文 | James C. Corbett, Jeffrey Dean et al., *Spanner: Google's Globally-Distributed Database*, USENIX OSDI, 2012 | 提出 `Paxos + 2PC + SS2PL` 分层架构、GPS 与铷原子钟构建的 TrueTime 有界误差时钟接口、提交等待外部一致性与跨洲无锁快照只读 |
| 系统论文 | Daniel Peng, Frank Dabek, *Large-scale Incremental Processing Using Distributed Transactions and Notifications*, USENIX OSDI, 2010; Rebecca Taft et al., *CockroachDB: The Resilient Geo-Distributed SQL Database*, ACM SIGMOD, 2020 | 提出 Percolator 客户端驱动主锁单行原子翻转与崩溃自愈两阶段提交，以及通用云环境下基于混合逻辑时钟（HLC）与读重启的去中心化分布式事务实现 |
| 系统论文与课程 | Alexander Thomson et al., *Calvin*, ACM SIGMOD, 2012; Aleksandar Dragojević et al., *FaRM*, ACM SOSP, 2015; Hector Garcia-Molina, Kenneth Salem, *Sagas*, ACM SIGMOD, 1987; MIT 6.5840 *Distributed Systems* | 分别确立前置共识定序确定性数据库、机架级单边 RDMA 与 NVRAM 微秒级事务、跨服务逆向补偿 Saga 长事务模式及分布式事务经典课程体系 |

[^435-gray-1992]: 事务 ACID 体系、强严格两阶段封锁、假定回滚与两阶段提交恢复日志详见 Jim Gray 与 Andreas Reuter 著《Transaction Processing: Concepts and Techniques》（Morgan Kaufmann，1992 年）。
[^435-kung-1981]: 乐观并发控制三阶段校验机制由 H. T. Kung 与 John T. Robinson 在《On Optimistic Methods for Concurrency Control》（ACM TODS，1981 年）中提出。
[^435-berenson-1995]: 多版本快照隔离的形式化定义与写偏斜异常分析详见 Hal Berenson 等《A Critique of ANSI SQL Isolation Levels》（ACM SIGMOD，1995 年）。
[^435-cahill-2008]: 在不牺牲无锁快照读前提下检测读写反依赖环的可串行化快照隔离（SSI）由 Michael J. Cahill、Uwe Röhm 与 Alan D. Fekete 在《Serializable Isolation for Snapshot Databases》（ACM SIGMOD，2008 年）中确立。
[^435-corbett-2012]: 全球外部一致性数据库、TrueTime 有界误差时钟、提交等待不等式证明及副本安全时间无锁只读机制详见 James C. Corbett、Jeffrey Dean 等《Spanner: Google's Globally-Distributed Database》（USENIX OSDI，2012 年）。
[^435-peng-2010]: 客户端驱动的主锁原子提交与残留从锁读者自愈机制由 Daniel Peng 与 Frank Dabek 在《Large-scale Incremental Processing Using Distributed Transactions and Notifications》（USENIX OSDI，2010 年）中提出；HLC 读重启演进参见 Rebecca Taft 等《CockroachDB: The Resilient Geo-Distributed SQL Database》（ACM SIGMOD，2020 年）。
[^435-thomson-2012]: 先借共识层敲定全局事务输入全序再免 2PC 确定性执行的架构由 Alexander Thomson 等在《Calvin: Fast Distributed Transactions for Partitioned Database Systems》（ACM SIGMOD，2012 年）中提出。
[^435-dragojevic-2015]: 基于单边 RDMA 读取校验与电池保护 NVRAM 直写日志的微秒级分布式事务详见 Aleksandar Dragojević 等《No Compromises: Distributed Transactions with Consistency, Availability, and Performance》（ACM SOSP，2015 年）。
[^435-garcia-1987]: 将长周期事务拆解为即时提交正向子事务链与逆向语义补偿链的 Saga 模式由 Hector Garcia-Molina 与 Kenneth Salem 在《Sagas》（ACM SIGMOD，1987 年）中提出。
