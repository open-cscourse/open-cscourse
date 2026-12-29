# 分布式事务

## 跨分片并发冲突与悲观乐观并发控制
<!-- 大纲 并发控制与多版本隔离 -->

![](fig/ss2pl_vs_occ.svg){width=64%}

单分片线性一致无法阻止跨节点转账暴露未入账中间态或部分节点失败。强严格两阶段封锁持锁至事务终点并借时间戳抢占根除死锁环，乐观并发控制则靠提交前读集校验换取低争用免锁吞吐。

## 多版本快照读无锁隔离与写偏斜异常

![](fig/mvcc_write_skew_ssi.svg){width=64%}

多版本并发控制令读事务按 `start_ts` 访问不可变历史版本链，实现读写互不阻塞并靠先提交者胜出拦截同键写覆盖。当并发事务读取重叠快照而修改互不相交的目标键时会形成双向读写反依赖环，须借可串行化快照隔离核验读集失效加以拦截。

## 时间戳抢占防死锁与可串行化快照护栏实现

::: {.并排 left=55%}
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
:::

抢占式时间戳策略保证所有等待边沿时间戳单向排列而绝不成环。可串行化护栏在保留无锁快照读的同时检查 `read_set` 并发覆盖，精准斩断写偏斜。

## 两阶段提交双落盘屏障与不确定等待阻塞
<!-- 大纲 原子提交与外部一致性 -->

![](fig/two_phase_commit_timeline.svg){width=64%}

异构数据分片互不可替代，跨分片原子提交必须遵循全票赞成制，任一分片否决或失联即全局回滚。参与者投赞成票前必须先将 `PREPARED` 刷盘并进入持锁不可悔票的不确定等待态，协调者收齐赞成票刷盘 `COMMIT` 构成唯一全局生效点。

## 基于 Raft 复制组的两阶段提交高可用分层

![](fig/raft_layered_2pc.svg){width=64%}

单机两阶段提交中协调者一旦在投票后断电失联，存活参与者不敢单方裁决而长期占锁阻塞。将协调者与各数据分片均建立在 Raft 复制组之上，用多数派日志复制替代单盘刷盘，即可通过毫秒级自动选主消除单点宕机阻塞。

## 两阶段提交预备刷盘与全局裁决实现

::: {.并排 left=55%}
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
:::

参与者在 `in_doubt` 窗口内持续持有账户排他锁以履行重启后仍可提交或回滚的承诺。假定回滚优化允许协调者在失败分支免除同步刷盘并统一按回滚清理未决状态。

## Spanner TrueTime 误差区间与提交等待证明

![](fig/spanner_truetime_wait.svg){width=64%}

Spanner 借助 GPS 与铷原子钟将节点物理时钟误差限定在显式闭区间内，协调者取不小于区间右端点的提交戳并等待区间左端点越过该戳才放锁返回。将约两倍误差半径的提交等待与跨机房 Paxos 日志复制并行重叠，即可严格保证实时先后序 $s_1 < s_2$。

## TrueTime 提交等待与副本安全水位只读实现

::: {.并排 left=55%}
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

```python
def can_serve_lockfree_readonly(s_read, paxos_safe_ts, indoubt_prepare_timestamps):
    """核验本地副本安全时间水位 t_safe 是否已追平无锁只读快照戳 s_read。"""
    tm_safe_ts = min(indoubt_prepare_timestamps) - 1 if indoubt_prepare_timestamps else float("inf")
    t_safe = min(paxos_safe_ts, tm_safe_ts)
    return t_safe >= s_read
```
:::

提交等待确保事务对外可见瞬间的真实时间早已超过其提交戳 $s$。跨洲只读事务只需等待本地从副本安全时间水位追平读取戳，即可零加锁返回外部一致历史快照。

## Percolator 主锁原子锚点与残留锁读者自愈
<!-- 大纲 去中心化提交与柔性事务 -->

![](fig/percolator_primary_lock.svg){width=64%}

Percolator 由客户端在阶段一锁住全部待写键并在所有从锁内记录主锁定位指针，阶段二仅凭单行原子写翻转主锁即达成全局生效。即便客户端中途崩溃，后续读者顺指针回查主锁行状态即可确定性地代为前滚或清理回滚。

## 跨微服务 Saga 正向步骤链与逆向幂等补偿

![](fig/saga_compensation_chain.svg){width=64%}

机房内部可通过 Calvin 前置共识定序省去运行期投票，或借 FaRM 单边 RDMA 直写非易失内存达微秒级延迟。跨异构微服务长流程则采用 Saga 将大事务拆为即时提交的正向子事务链与逆序补偿链，放弃中间态隔离性换取免跨库长锁可用性。

## 主锁单行翻转与 Saga 逆向补偿核心实现

::: {.并排 left=55%}
```python
    def commit_primary(self, start_ts, commit_ts, primary):
        """阶段二单行原子摘除主锁并写入 Write 记录，构成整笔事务唯一生效点。"""
        if self.locks.get(primary) != (start_ts, primary):
            return False
        del self.locks[primary]
        self.writes.setdefault(primary, []).append((commit_ts, start_ts))
        return True
```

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
:::

主锁单行原子提交将跨节点生效点收敛到底层存储单行事务上。生产环境落地 Saga 必须配套资源冻结预留语义锁、全局唯一流水号幂等去重以及空补偿防悬挂保护。

## 分布式事务核心架构谱系与工程选型对照

| 事务架构范式 | 并发与提交核心机制 | 一致性隔离等级 | 代表系统与工程适用边界 |
| --- | --- | --- | --- |
| 共识组加两阶段提交 | SS2PL 配跨 Raft 或 Paxos 组运行 2PC | 冲突可串行化 | 经典分片关系库，消除协调者单点崩溃阻塞 |
| 有界时钟加提交等待 | TrueTime 区间选戳配约 $2\varepsilon$ 提交等待 | 全球外部一致性 | Spanner，跨大洲强一致账本与海量无锁只读 |
| 客户端主锁去中心提交 | MVCC 配主锁单行翻转与 TSO 或 HLC | 快照或可串行化 | Percolator、TiDB、CockroachDB 通用云底座 |
| 前置共识定序确定执行 | 前置批次定序，省去运行期 2PC 往返 | 严格可串行化 | Calvin，预知读写键集的高争用热点短事务 |
| 单边远程内存与补偿链 | RDMA 直写 NVRAM 或逆序幂等冲正 | 可串行化或最终一致 | FaRM 机架微秒事务；Saga 跨异构微服务长流程 |

共识复制组、多版本版本链与持久化日志如何组织为高吞吐底层块存储、分布式文件系统与键值引擎，将在下一节分布式存储中深入展开。
