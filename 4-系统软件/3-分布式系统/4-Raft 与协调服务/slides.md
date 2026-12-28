# Raft 与协调服务

## 本节逻辑脉络与核心问题

<!-- 大纲 Raft 共识与状态机工程 -->

![](fig/roadmap.svg){width=72%}

Raft 将多决议共识拆解为选举、复制与安全性模块。本节依次剖析提交铁律、持久化快照与强读、平滑扩缩容及协调服务防护令牌。

## 领导者选举限制与旧任期日志提交铁律

![](fig/raft_election_fig8.svg){width=66%}

随机超时化解平票活锁，末尾日志字典序限制确保新主必含全部已提交记录；旧任期日志严禁按副本数直提，须借本任期新日志间接提交。

## 选举日志新旧比较与本任期安全提交实现

::: {.并排 left=47%}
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
:::

Figure 8 仿真证实关闭 `term_ok` 守卫会导致已确认条目被高任期节点覆写，本任期提交铁律彻底消除分叉。

## 崩溃恢复持久化、日志快照与线性一致只读

<!-- 大纲 持久化快照与集群演进 -->

![](fig/raft_snapshot_readindex.svg){width=66%}

回复前必先刷盘任期、选票与日志三元组；检查点快照截断前缀并以快照安装追平慢机；`ReadIndex` 靠轻量空心跳实现零写盘线性一致强读。

## 前缀快照截断与 ReadIndex 心跳确认实现

::: {.并排 left=46%}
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
        if acks < len(self.node_ids) // 2 + 1:
            return False, "QUORUM_UNCONFIRMED"
```
:::

测试中孤立旧主被 `QUORUM_UNCONFIRMED` 精准拦截脏读，多数派侧新主在不增加 `fsync` 计数下返回最新值。

## 在线集群成员变更与容错线性一致键值服务

![](fig/raft_membership_kv.svg){width=67%}

非原子直接切换会分裂出不相交双多数派；联合共识或单步单节点增删锁死多数派交集，状态机与快照内嵌去重表防止跨主重传重复执行。

## 租约监听原语与分布式锁防护令牌机制

<!-- 大纲 租约与分布式协调服务 -->

![](fig/coord_lease_fencing.svg){width=66%}

协调服务以租约撤销日志清理死节点并以单调版本流推送 `Watch` 事件；客户端长 `GC` 停顿会使租约锁失效，须靠单调防护令牌守卫下游存储。

## 成员多数派交集核验与防护令牌存储守卫

::: {.并排 left=48%}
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

单步增删维持零不相交多数派隐患；`write_fenced` 凭 `max_token_seen` 水位成功拦截停顿苏醒后的过期僵尸写请求。

## Raft 共识与协调服务核心机制对照

| 核心维度 | 关键状态与协议机制 | 故障隐患与工程防线 |
|---|---|---|
| 选举与提交铁律 | 三态角色、随机超时、末尾日志字典序 | 禁按副本数直提旧任期日志，须借本任期新日志间接提交 |
| 持久化与快照 | `currentTerm`、`votedFor`、`log[]`、快照坐标 | 回复前先 `fsync` 落盘，极慢副本经 `InstallSnapshot` 追赶 |
| 高速线性一致读 | 当选首条 `no-op`、`ReadIndex`、`LeaseRead` | 孤立旧主直读内存必致脏读，优先采用无时钟假设的空心跳确认 |
| 平滑扩缩与键值 | 联合共识、单步单节点增删、内嵌幂等去重表 | 去重表随状态机演进并入快照，抵御旧主回包前崩溃重传 |
| 协调与防护令牌 | 租约撤销日志、单调 `Revision`、`Watch` 流 | 长 `GC` 停顿击穿纯租约锁，须由下游存储核验单调 `Fencing Token` |

单共识组状态机与协调控制面就绪后，跨多独立分片的原子读写与隔离控制将在第 4.3.5 节分布式事务中深入展开。
