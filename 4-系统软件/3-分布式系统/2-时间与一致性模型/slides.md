# 时间与一致性模型

## 本节逻辑脉络与核心问题

<!-- 大纲 逻辑时钟与有序组播 -->

![](fig/roadmap.svg){width=74%}

异步网络缺乏全局精确时钟，物理偏斜随时颠倒因果。本节依次剖析逻辑时钟与因果组播、强一致性与 CAP 权衡、会话保证与半格 CRDT 收敛。

## 物理时钟偏斜倒置与向量时钟因果组播

![](fig/logical_vector_clocks.svg){width=64%}

标量时钟仅具单向因果蕴含；向量时钟充要刻画因果先后与并发冲突，支撑因果组播挂起缓冲拦截乱序回帖，HLC 则兼顾墙上时间贴合与因果单调。

## 向量时钟偏序判定与因果组播交付缓冲实现

::: {.并排 left=48%}
```python
def vc_happened_before(va, vb):
    """充要因果偏序判定 V(a) < V(b) <=> a -> b。"""
    return vc_leq(va, vb) and any(x < y for x, y in zip(va, vb))


def vc_concurrent(va, vb):
    """判定两个事件互无因果依赖而处于并发状态 V(a) || V(b)。"""
    return not vc_leq(va, vb) and not vc_leq(vb, va)
```

```python
    def _can_deliver(self, sender, msg_vc):
        """核验发送者维恰为下一序号，且其余前置因果依赖维均已在本地交付。"""
        if msg_vc[sender] != self.vc[sender] + 1:
            return False
        return all(
            msg_vc[k] <= self.vc[k]
            for k in range(self.num_nodes)
            if k != sender
        )
```
:::

发送者维连续保证无丢包跳号，非发送者维不超过本地已交付进度保证全部前置因果消息均已先行呈现。

## 线性一致性对比顺序一致性与 CAP 权衡

<!-- 大纲 强一致性模型与 CAP 权衡 -->

![](fig/strong_consistency_cap.svg){width=65%}

线性一致要求调用至返回实时区间内存在瞬时生效点以兑现新鲜度；顺序一致省去跨机实时钟仅保单进程序。分区时面临 CP 与 AP 分岔，常态面临延迟权衡。

## 线性一致性与顺序一致性历史检验器实现

::: {.并排 left=44%}
```python
    def must_precede(j, i):
        if require_realtime:
            return ops[j][4] < ops[i][3]
        return ops[j][0] == ops[i][0] and ops[j][4] < ops[i][3]
```

```python
        for i in range(n):
            if mask & (1 << i):
                continue
            # 若存在尚未安放的前置必先操作 j，则操作 i 当前不可作为下一生效点
            if any(not (mask & (1 << j)) and must_precede(j, i) for j in range(n)):
                continue
            _, kind, val, _, _ = ops[i]
            if kind == "R" and val == cur_val:
                if search(mask | (1 << i), cur_val):
                    return True
            elif kind == "W":
                if search(mask | (1 << i), val):
                    return True
```
:::

二者在单寄存器上的唯一数学分界在于是否强制保留跨进程全局实时先后约束 `ops[j][4] < ops[i][3]`。

## 广域因果一致性与客户端四项会话保证

<!-- 大纲 弱一致性与无冲突复制数据类型 -->

![](fig/causal_session_guarantees.svg){width=65%}

因果一致性锁死因果依赖顺序而允许并发独立写入异序生效；客户端携带读写版本向量令牌即可在切换滞后副本时兑现读己所写与单调读写保证。

## 最终一致性并发消解与并半格 CRDT 收敛

![](fig/eventual_crdt_convergence.svg){width=65%}

按物理时间戳最后写入胜出会静默丢弃并发更新；满足交换律、结合律与幂等律的并半格 CRDT 无需中心共识即可在乱序重复同步下确定性自动收敛。

## 并半格正负计数器与观察移除集合实现

::: {.并排 left=46%}
```python
    def value(self):
        return sum(self.p) - sum(self.n)

    def clone(self):
        cp = PNCounter(self.node_id, len(self.p))
        cp.p, cp.n = list(self.p), list(self.n)
        return cp

    def merge(self, other):
        """逐维取最大值构成最小上界，天然满足交换律、结合律与幂等律。"""
        self.p = [max(a, b) for a, b in zip(self.p, other.p)]
        self.n = [max(a, b) for a, b in zip(self.n, other.n)]
        return self
```

```python
    def add(self, elem):
        """为每次新增绑定全局唯一标签 (node_id, seq)，区别于历史已删除实例。"""
        self.seq += 1
        tag = (self.node_id, self.seq)
        self.adds.setdefault(elem, set()).add(tag)
        return tag

    def remove(self, elem):
        """仅将当前本地已观察到的存活标签打入墓碑集，绝不误杀未知并发新标签。"""
        observed = self.adds.get(elem, set()) - self.tombstones
        self.tombstones.update(observed)
```
:::

PN-Counter 靠分槽逐维取最大值消除重复累加，OR-Set 靠唯一实例标签精准墓碑兼顾防删后复活与并发新增优先。

## 多副本一致性模型光谱与工程选型对照

| 一致性模型 | 顺序与新鲜度契约 | 分区与常态延迟特征 | 典型系统与适用场景 |
|---|---|---|---|
| 线性一致性 | 全局全序且守实时区间新鲜度 | `CP`，常态需跨副本多数派往返 | `etcd`、`Spanner`，选主锁与扣款 |
| 顺序一致性 | 全局统一全序，保单进程程序序 | 写走多数派，本地异步读低延迟 | 多核存储序、`ZooKeeper` 异步读 |
| 因果与会话保证 | 因果链全局同序，并发写可异序 | `AP`，本地副本就近低延迟响应 | `COPS`、MongoDB 会话，评论与权限 |
| 最终一致与 CRDT | 停写终将收敛，半格无锁合并 | `AP`，弱连接零协调极低延迟 | `Dynamo`、`Riak`、Redis 多活购物车 |

要在节点崩溃恢复下真正实现容错的线性一致状态机，第 4.3.3 与 4.3.4 节将深入剖析 Paxos 与 Raft 共识协议。
