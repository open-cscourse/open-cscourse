# Raft 与协调服务

## 强主节点分解、三态转换与随机化超时
<!-- 大纲 Raft 选举、复制与安全准则 -->

![](fig/raft_state_election.svg){width=64%}

日志严格单向从唯一领导者连续追加流向追随者，从源头消除日志空洞。各节点在 150 ms 至 300 ms 独立采样随机超时，错峰拉票破除平票活锁。

## 单调任期逻辑时钟与日志匹配前缀不变式

![](fig/raft_term_log_match.svg){width=64%}

单调递增任期号充当全局逻辑时钟，节点见更高任期立即退回追随者。`AppendEntries` 核验紧邻前驱双坐标，失配时回退 `next_index` 单向覆盖冲突后缀。

## 末尾日志选举限制与当前任期日志提交准则

![](fig/raft_safety_fig8.svg){width=64%}

投票者按末尾日志任期与长度字典序拒投落后候选人，保证新主持有全部已提交记录。旧任期日志严禁按副本数直提，须借当前任期新日志过半连带提交。

## 选举字典序判定与当前任期提交守卫实现

::: {.并排 left=55%}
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

```python
def is_candidate_log_up_to_date(cand_last_term, cand_last_idx, voter_last_term, voter_last_idx):
    """Raft 选举限制判定，候选人末尾日志按 (任期号, 索引号) 字典序不落后于投票者方可获票。"""
    if cand_last_term != voter_last_term:
        return cand_last_term > voter_last_term
    return cand_last_idx >= voter_last_idx
```
:::

关闭 `term_ok` 会使任期 4 提前确认的条目在任期 5 遭覆写。开启守卫并提交当前任期新条目后，高任期落后节点竞选被直接驳回。

## 崩溃恢复三元组刷盘与检查点快照安装
<!-- 大纲 持久化快照、强读与平滑扩缩 -->

![](fig/raft_persist_snapshot.svg){width=64%}

每次回包前须调用 `fsync` 持久化 `current_term`、`voted_for` 与 `log` 三元组。定期生成含去重表的检查点快照裁除前缀，慢副本经 `InstallSnapshot` 追平。

## 隔离分区旧主脏读风险与零写盘线性一致强读

![](fig/raft_stale_readindex.svg){width=64%}

网络分区下孤立旧主直读本地内存会返回已被多数派新主更新的过期脏数据。`ReadIndex` 靠一轮轻量空心跳确认主权仍在位，实现零写盘线性一致强读。

## 前缀快照截断与 ReadIndex 空心跳确认实现

::: {.并排 left=55%}
```python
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
```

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
:::

孤立旧主因空心跳未满半数被准确拒答，新主在零新增 `fsync` 下返回最新值。快照截断后保留末尾双坐标供后续活跃日志继续核验前驱。

## 在线成员变更防脑裂与状态机内嵌幂等去重

![](fig/raft_membership_kv.svg){width=64%}

多节点非原子直切会分裂出不相交双多数派，须靠联合共识或单步增删 1 台节点维持交集。去重表 `dedup_table` 内嵌于状态机与快照，阻断跨主重传重复执行。

## 分布式协调服务原语与栅栏令牌防停顿误写
<!-- 大纲 分布式协调服务与栅栏令牌 -->

![](fig/coord_lease_fencing.svg){width=64%}

协调服务由领导者提交租约撤销日志清理失联临时节点，并按单调 `revision` 流式推送变更监听事件。授锁时颁发单调栅栏令牌，由下游存储验号拦截停顿进程迟到误写。

## 多数派交集核验与下游存储栅栏令牌守卫

::: {.并排 left=55%}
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
:::

枚举核验确认 $3 \to 4 \to 5$ 单步变更全程保持新旧多数派交集。`write_fenced` 依托 `max_token_seen` 水位拒绝一切低于最高序号的过期写入。

## Raft 共识内核与协调控制面工程防线对照

| 协议维度 | 关键状态与原语 | 故障隐患 | 工程防线 |
|---|---|---|---|
| 选举与提交 | 随机超时、末尾字典序 | 平票活锁与旧日志遭覆写 | 拒投落后节点，仅直提当前任期日志 |
| 持久与快照 | `current_term`、`voted_for`、`log` | 重启双投与长日志拖慢恢复 | 回包前 `fsync` 刷盘，快照截断与安装 |
| 线性一致读 | 首条 `noop`、`ReadIndex` | 分区孤立旧主直读脏数据 | 一轮多数派空心跳零写盘确认主权 |
| 扩缩与键值 | 联合共识、单步增删、`dedup_table` | 直切双主脑裂与重传二次执行 | 单步仅变 1 节点，去重表内嵌状态机 |
| 协调与互斥 | 租约撤销日志、`revision`、变更监听 | 长垃圾回收停顿击穿纯租约锁 | 主节点写日志删键，存储端验栅栏令牌 |

单共识组状态机与控制面协调闭环确立后，跨多独立分片的原子读写将在分布式事务中继续展开。
