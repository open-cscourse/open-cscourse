# 分布式事务

## 本节逻辑脉络与核心问题

<!-- 大纲 事务契约与并发控制 -->

![](fig/roadmap.svg){width=72%}

单键线性一致无法防止跨分片转账出现部分生效或中间态暴露。本节依次剖析并发控制与写偏斜、两阶段提交与共识分层、Spanner 外部一致及现代演进范式。

## 悲观乐观并发控制与多版本快照写偏斜

![](fig/concurrency_write_skew.svg){width=61%}

强严格两阶段锁持锁至事务终点以保可串行化；多版本快照隔离令读写互不阻塞，但写集不相交的并发更新会酿成写偏斜，须借 SSI 或悲观排他锁拦截。

## 严格两阶段锁防死锁与可串行化快照护栏实现

::: {.并排 left=50%}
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

Wound-Wait 令等待边严格按时间戳单向排列以根除死锁环，可串行化护栏靠核验读集并发失效率先斩断写偏斜。

## 两阶段提交预写日志刷盘与共识分层架构

<!-- 大纲 两阶段提交与 Spanner -->

![](fig/two_phase_commit_paxos.svg){width=61%}

异构分片原子提交要求全票赞成；参与者回赞成票前须刷盘预备日志并踏入不确定态。将协调者与分片均组建为 Raft 共识组可彻底消除单机宕机阻塞。

## 两阶段提交预备刷盘与全局裁决实现

::: {.并排 left=52%}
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

参与者落盘 `PREPARED` 承诺断电后仍能履约，协调者收齐赞成票落盘 `COMMIT` 构成整笔事务唯一全局生效点。

## Google Spanner 有界误差时钟与提交等待

![](fig/spanner_truetime_commit_wait.svg){width=61%}

TrueTime 凭 GPS 与原子钟暴露有界区间，协调者取不小于右端点的提交戳并等待左端点越过该戳才放锁返回，同时支撑跨洲零加锁一致性快照只读。

## TrueTime 区间契约与提交等待外部一致性实现

::: {.并排 left=46%}
```python
    def now(self):
        """返回保证覆盖真实时刻 abs_time 的误差区间 [earliest, latest]。"""
        local = self.abs_time + self.skew
        return (local - self.eps, local + self.eps)

    def after(self, ts):
        """仅当当前可能的最早真实时刻已严格大于 ts 时才返回 True。"""
        return self.now()[0] > ts
```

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
:::

把约两倍误差半径的提交等待与跨机房 Paxos 日志复制并行重叠，即可在不牺牲广域延迟下严格保证实时序 $s_1 < s_2$。

## 现代分布式事务演进四大架构范式

<!-- 大纲 现代分布式事务演进 -->

![](fig/modern_dist_txn_paradigms.svg){width=61%}

Percolator 靠主锁翻转实现去中心化自愈提交；Calvin 先共识定序免除运行期投票；FaRM 借单边 RDMA 达微秒级延迟；Saga 弃隔离性换微服务免长锁可用。

## 分布式事务核心架构谱系与工程选型对照

| 事务架构范式 | 并发与原子提交核心机制 | 一致性隔离等级 | 典型系统与适用边界 |
|---|---|---|---|
| 共识组加两阶段提交 | `SS2PL` 配跨 `Raft/Paxos` 组 `2PC` | 冲突可串行化 | 分片关系库，消除协调者单点阻塞 |
| 有界时钟加提交等待 | `TrueTime` 区间配 `2ε` 提交等待 | 严格外部一致性 | `Spanner`，跨洲强一致与海量无锁只读 |
| 客户端主锁去中心提交 | `MVCC` 配主锁原子翻转与 `TSO/HLC` | 快照或可串行化 | `Percolator`、`TiDB`、`CockroachDB` |
| 先共识定序后确定执行 | 前置批次定序，免运行期 `2PC` 往返 | 严格可串行化 | `Calvin`，预知读写集的热点高争用短事务 |
| 单边远程内存与补偿链 | `RDMA` 直写 `NVRAM` 或逆序幂等补偿 | 可串行化或最终原子 | `FaRM` 机架极速事务；`Saga` 异构微服务 |

分布式事务与共识协议如何落地于大规模持久化底座，第 4.3.6 节将深入剖析分布式文件系统与云原生数据库存储。
