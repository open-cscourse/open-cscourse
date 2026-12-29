# 时间与一致性模型

## 石英晶振漂移与网络校时对称误差界
<!-- 大纲 物理偏斜与逻辑时钟 -->

![](fig/ntp_clock_skew.svg){width=64%}

石英晶振受温差影响每天走偏数毫秒，网络时间协议因往返排队不对称始终残留半程延迟误差。直接按跨机本地墙钟排序必然颠倒发帖与回帖的真实因果次序。

## 兰伯特先行发生偏序与标量逻辑时钟

![](fig/lamport_happened_before.svg){width=64%}

先行发生关系由程序序、收发因果与传递性定义偏序，标量时钟保证 $a \to b \implies L(a) < L(b)$。因逆命题不成立，单维整数无法反推因果或识别并发写入。

## 向量时钟并发判别与因果组播挂起缓冲

![](fig/vector_clock_causal_broadcast.svg){width=64%}

向量时钟按节点设独立分量，达成 $V(a) < V(b) \iff a \to b$ 并精准识别并发冲突。因果组播将前置依赖未齐备的回帖暂存 `hold_back`，待原帖交付后解锁。

## 向量时钟偏序判定与因果组播缓冲实现

::: {.并排 left=55%}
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

```python
def vc_happened_before(va, vb):
    """充要因果偏序判定 V(a) < V(b) <=> a -> b。"""
    return vc_leq(va, vb) and any(x < y for x, y in zip(va, vb))


def vc_concurrent(va, vb):
    """判定两个事件互无因果依赖而处于并发状态 V(a) || V(b)。"""
    return not vc_leq(va, vb) and not vc_leq(vb, va)
```
:::

发送者维连续递增保证同源报文不丢不乱，其余维不超过本地进度保证前置因果消息均已呈现。纯局部向量校验无需跨机阻塞握手即可守住全局因果交付序。

## 混合逻辑时钟与 TrueTime 不确定窗口

![](fig/hlc_truetime_window.svg){width=64%}

混合逻辑时钟以 64 位二元组吸收慢钟偏斜，同时支撑按墙上时刻读取历史快照。Spanner 靠 GPS 与原子钟控误差为 $\epsilon$，提交前等待 $2\epsilon$ 兑现外部实时顺序。

## 强线性一致性对比顺序与因果一致性边界
<!-- 大纲 强一致性与分区权衡 -->

![](fig/linearizability_vs_sequential.svg){width=64%}

线性一致性要求调用至返回实时区间内存在瞬时生效点，保证写返回后新读必见新值。顺序一致性省去跨机实时标尺仅保单进程序，分区与跨洋延迟迫使系统做出取舍。

## 线性一致性与顺序一致性历史检验实现

::: {.并排 left=55%}
```python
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

```python
    def must_precede(j, i):
        if require_realtime:
            return ops[j][4] < ops[i][3]
        return ops[j][0] == ops[i][0] and ops[j][4] < ops[i][3]
```
:::

两级强一致性的分界在于 `must_precede` 是否对跨进程操作施加 `ops[j][4] < ops[i][3]` 实时约束。若观察者以相反次序读到并发写，则连顺序一致性也一并违背。

## 广域因果一致性与客户端四项会话保证
<!-- 大纲 会话保证与半格收敛 -->

![](fig/session_guarantees_vv.svg){width=64%}

因果一致性强制全网同序回放因果链而允许并发写异序生效，构成分区高可用最强一致性上界。客户端携带 `write_vv` 与 `read_vv` 校验进度门槛以兑现四项会话保证。

## 最后写入胜出缺陷与并半格 CRDT 汇合

![](fig/crdt_semilattice_merge.svg){width=64%}

按物理时间戳最后写入胜出会因时钟偏斜静默覆盖并丢弃并发写入的商品。并半格无冲突复制数据类型满足交换律、结合律与幂等律，在乱序重复同步下自动无损收敛。

## 并半格正负计数器与观察移除集合实现

::: {.并排 left=55%}
```python
    def remove(self, elem):
        """仅将当前本地已观察到的存活标签打入墓碑集，绝不误杀未知并发新标签。"""
        observed = self.adds.get(elem, set()) - self.tombstones
        self.tombstones.update(observed)

    def elements(self):
        return {
            elem
            for elem, tags in self.adds.items()
            if len(tags - self.tombstones) > 0
        }
```

```python
    def merge(self, other):
        """逐维取最大值构成最小上界，天然满足交换律、结合律与幂等律。"""
        self.p = [max(a, b) for a, b in zip(self.p, other.p)]
        self.n = [max(a, b) for a, b in zip(self.n, other.n)]
        return self
```
:::

`PNCounter` 按节点隔离单调正负槽位并逐维取 `max`，免除重复广播引发的双倍累加。`ORSet` 为新增实例绑定唯一标签且仅墓碑化已见标签，防删后复活并保并发新增。

## 多副本一致性模型光谱与工程选型对照

| 一致性模型 | 全局顺序与实时新鲜度契约 | 分区取舍与常态延迟特征 | 代表系统与适用业务场景 |
|---|---|---|---|
| 线性一致性 | 全局全序且守调用至返回新鲜度 | CP 路线，常态需跨副本多数派往返 | etcd、Spanner，选主锁与资金扣款 |
| 顺序一致性 | 全局统一全序，保单进程程序序 | 写走多数派排序，本地异步读低延迟 | 多核存储模型、ZooKeeper 本地异步读 |
| 因果与会话保证 | 因果链全局同序，并发写可异序 | AP 路线，本地机房毫秒级低延迟响应 | COPS、MongoDB 会话，跨洲评论与权限 |
| 最终一致与 CRDT | 停写终将收敛，并半格无锁汇合 | AP 路线，弱连接与离线零协调极低延迟 | Dynamo、Riak、Redis 多活购物车 |

一致性的数学规范划定了合法状态演进边界。在节点崩溃与分区切分的故障现实中构建容错线性一致状态机，有赖于后续第 4.3.3 与 4.3.4 节剖析的 Paxos 与 Raft 共识协议。
