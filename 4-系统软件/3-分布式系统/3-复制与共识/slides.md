# 复制与共识

## 本节逻辑脉络与核心问题

<!-- 大纲 复制状态机与链式拓扑 -->

![](fig/roadmap.svg){width=73%}

多副本复制是掩蔽单机硬件失效与分摊读负载的必由之路。本节依次剖析状态机复制与脑裂、链式复制与 CRAQ、Paxos 共识以及视图戳复制与存储架构。

## 确定性复制状态机与无仲裁主备脑裂

![](fig/rsm_split_brain.svg){width=67%}

状态机复制须将物理时钟与随机数剥离固化为日志参数以确保确定性收敛；网络分区下无仲裁主备切换会因超时二义性陷入双主脑裂。

## 链式复制流水线、CRAQ 分摊强读与副本布局

![](fig/chain_craq_placement.svg){width=67%}

链式复制按头写尾读解耦网卡带宽，CRAQ 借干净与脏版本区分令全链节点分担强读；生产部署须跨机架与可用区反亲和放置规避相关故障。

## CRAQ 干净快路径与并发脏版本回查实现

::: {.并排 left=48%}
```python
    def write_propagate_to_tail(self, key, val):
        """写请求从头节点沿链条流水传递至尾节点，前驱节点暂标为 Dirty，尾节点落盘即标为 Clean。"""
        ver = self.next_ver.get(key, 0) + 1
        self.next_ver[key] = ver
        for idx in range(self.num_nodes - 1):
            self.nodes[idx].setdefault(key, []).append((ver, val, False))
        # 尾节点收到即全局提交，直接记录为 Clean 并裁剪本键旧版本
        self.nodes[-1][key] = [(ver, val, True)]
        return ver
```

```python
    def read_linearizable(self, node_idx, key):
        """任意节点服务强一致读，最新版本为 Clean 直接本地返回，为 Dirty 则向尾节点查询提交号。"""
        versions = self.nodes[node_idx].get(key, [])
        if not versions:
            return None, "empty"
        latest_ver, latest_val, is_clean = versions[-1]
        if is_clean:
            return (latest_ver, latest_val), "local_clean"
        # 命中并发在途脏版本，回查尾节点最新已提交版本号以严守线性一致性
        self.tail_queries += 1
        tail_committed_ver, tail_val, _ = self.nodes[-1][key][-1]
        for ver, val, _ in reversed(versions):
            if ver == tail_committed_ver:
                return (ver, val), "tail_version_query"
        return (tail_committed_ver, tail_val), "tail_version_query"
```
:::

干净版本在任意节点本地零回查直接返回，并发写期间命中脏版本仅向尾节点查询已提交版本号，严守线性一致性。

## FLP 边界、多数派交集与单决议 Paxos

<!-- 大纲 分布式共识与 Paxos -->

![](fig/paxos_quorum_synod.svg){width=66%}

受 FLP 定理制约，实用系统在任意分区下严守安全性并在部分同步期保活性；`2f+1` 多数派非空交集配合 Paxos P2c 不变式永久锁定已选定值。

## 单决议 Paxos 接受者门卫与 P2c 定值实现

::: {.并排 left=47%}
```python
    def on_prepare(self, n):
        """第一阶段 Prepare，若提案号严格大于已承诺号则刷新承诺并回传已接受最高提案。"""
        if n > self.promised_n:
            self.promised_n = n
            return True, self.accepted_n, self.accepted_v
        return False, self.promised_n, None

    def on_accept(self, n, v):
        """第二阶段 Accept，仅当提案号不低于当前最高承诺号时持久化接受该提案。"""
        if n >= self.promised_n:
            self.promised_n = n
            self.accepted_n = n
            self.accepted_v = v
            return True
        return False
```

```python
def paxos_prepare_phase(acceptors, target_ids, n):
    """执行 Paxos 第一阶段并根据 P2c 安全不变式选定第二阶段必须沿用的提案值。"""
    promises = []
    for idx in target_ids:
        ok, acc_n, acc_v = acceptors[idx].on_prepare(n)
        if ok:
            promises.append((acc_n, acc_v))
    if len(promises) <= len(acceptors) // 2:
        return False, None, False
    # 关键安全铁律，若多数派回包中存在已接受值，必须沿用 accepted_n 最大的那个值
    highest_acc_n, adopted_v = max(promises, key=lambda item: item[0])
    if highest_acc_n >= 0:
        return True, adopted_v, True
    return True, None, False
```
:::

即便多数派回包同时携带未提交残余旧值与已批准值，挑选最高 `accepted_n` 记录也能精准延续已批准决议。

## 视图戳复制单轮提交与大规模共识存储架构

<!-- 大纲 视图戳复制与共识存储 -->

![](fig/vr_consensus_storage.svg){width=67%}

视图戳复制与 Multi-Paxos 同构，稳态由主节点单轮 `1 RTT` 追加日志；生产级大容量存储采用控制面解耦或分片多共识组突破单组瓶颈。

## 视图戳复制视图切换与权威日志选定实现

::: {.并排 left=49%}
```python
        do_vc_msgs = []
        for rid in quorum_ids:
            rep = self.replicas[rid]
            if rep.view >= new_view:
                raise RuntimeError("new_view must strictly exceed current view")
            rep.status = "VIEW_CHANGE"
            rep.view = new_view
            do_vc_msgs.append((rep.last_normal_view, list(rep.log), rep.commit_num))
```

```python
        # 依据最高最后正常视图号与最长日志长度选出权威日志，截断少数派孤立未提交脏尾
        _, best_log, _ = max(do_vc_msgs, key=lambda item: (item[0], len(item[1])))
        best_commit = max(item[2] for item in do_vc_msgs)

        for rid in quorum_ids:
            rep = self.replicas[rid]
            rep.log = list(best_log)
            rep.commit_num = best_commit
            rep.last_normal_view = new_view
            rep.status = "NORMAL"
```
:::

新主收齐多数派 `DoViewChange` 后选取最高最后正常视图的最长日志，无损保留全部已提交指令并截断孤立脏尾。

## 复制拓扑与分布式共识协议防线对照

| 核心机制与协议 | 关键状态与定序拓扑 | 故障隐患与工程应对法则 |
|---|---|---|
| 状态机与主备复制 | 确定性操作日志、主单点定序同步或异步 | 剥离本地时钟随机源，严禁无多数派仲裁自行升主 |
| 链式复制与 CRAQ | 头写尾提交流水线、干净与脏多版本标记 | 脏读回查尾节点提交号，跨机架可用区反亲和放置 |
| 法定人数与 Paxos | `2f+1` 多数派交集、`promised_n`、P2c 铁律 | 必沿用最高 `accepted_n` 已接受值，选主防双提议活锁 |
| 视图戳复制（VR） | 视图号 `view`、连续 `op-number`、单轮广播 | 正常态 `1 RTT` 提交，切换取最高正常视图最长日志 |
| 大规模共识存储 | 控制面数据面解耦、分片多共识组并行 | 轻量协调管元数据租约，细粒度分片组线性扩展吞吐 |

共识复制的核心数学原理就绪后，工业界广泛落地的 Raft 选举、快照与分布式协调锁服务将在第 4.3.4 节深入展开。
