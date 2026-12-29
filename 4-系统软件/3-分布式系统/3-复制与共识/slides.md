# 复制与共识

## 主从同步、半同步与异步复制的延迟和丢数据权衡
<!-- 大纲 复制拓扑与状态机收敛 -->

![](fig/primary_sync_modes.svg){width=64%}

异步复制在主节点本地落盘后即刻回包，写延迟最低但在主节点损毁时会丢失未传抵备节点的已确认尾部日志。半同步复制仅等待最快备节点凑齐多数派落盘即返回成功，在屏蔽单台慢备机抖动的同时实现 RPO 等于 0。

## 确定性状态机复制与网络分区无仲裁脑裂

![](fig/smr_determinism.svg){width=64%}

状态机复制要求主节点前置求值物理时钟与随机源并固化为日志参数，确保全体副本按同一全序重放后收敛至相同状态。网络分区切断心跳时，无多数派仲裁的超时升主会导致新旧两主在同一日志槽位写入冲突指令并引发双主脑裂。

## 链式复制流水线与 CRAQ 干净及脏版本分摊强读

![](fig/chain_craq_pipeline.svg){width=64%}

链式复制按首节点定序写、逐跳流水传递、尾节点落盘提交解耦单主网卡扇出瓶颈，故障节点由配置管理服务摘除修复。CRAQ 区分干净与脏多版本状态，令全链节点在无并发写冲突时直接本地返回强一致读结果。

## CRAQ 干净快路径与并发脏版本回查实现

::: {.并排 left=55%}
```python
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

- 快路径命中干净态时零跨机通信直接返回本地值，强一致读吞吐随副本数 $N$ 线性扩展。
- 慢路径命中并发在途脏版本时仅向尾节点查询短整数提交号，大对象载荷仍由当前节点本地输出。
- 尾节点提交确认沿链反向回传后，沿途节点将对应版本翻转为干净态并回收历史旧版本。
:::

区分干净态与在途脏态使链式拓扑在不牺牲线性一致性的前提下消除了单一尾节点的读热点。

## 无主复制读写法定人数交集与反熵修复

![](fig/quorum_leaderless_antientropy.svg){width=64%}

无主复制令客户端并发写满 $W$ 台副本、并发读满 $R$ 台副本，当满足 $W + R > N$ 时读写集合必按抽屉原理共享持有最新版本的交集节点。系统配合读修复与后台哈希摘要树反熵同步治愈陈旧副本，但因缺乏全局定序器而无法直接提供比较并交换原子事务。

## 异步网络 FLP 边界与 CAP 分区取舍准则
<!-- 大纲 异步共识边界与单决议 Paxos -->

![](fig/flp_cap_boundary.svg){width=64%}

FLP 不可能性定理证明纯异步网络即便最多只有 1 台节点崩溃，也不存在既绝对保证一致性又必然有限步终止的确定性共识协议。实用 CP 共识系统立足部分同步模型，在任意恶劣分区下无条件死守安全性，待网络延迟恢复有界后快速恢复活性。

## 单决议 Paxos 多数派交集见证与两阶段安全性

![](fig/paxos_two_phase_safety.svg){width=64%}

在 $N = 2f + 1$ 副本集群中，任意两个规模不少于 $f + 1$ 的多数派必重叠至少 1 台持久化历史见证节点。单决议 Paxos 依靠第一阶段承诺封阻低编号迟到提案，再由第二阶段 P2c 不变式沿用最高编号已接受值，将已选定决议跨轮次永久锁定。

## 单决议 Paxos 接受者门卫与 P2c 定值实现

::: {.并排 left=55%}
```python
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

- 第一阶段 `on_prepare(n)` 仅在 $n >$ `promised_n` 时刷新承诺门槛，封堵编号小于 $n$ 的迟到旧提案。
- 收齐过半数承诺后，只要存在非空历史记录，提议者必须按 P2c 铁律沿用 `accepted_n` 最大的提案值。
- 双提议者交替发出更高编号 `Prepare` 会触发零提交活锁，促使系统引入稳定领导者。
:::

按最大 `accepted_n` 筛选确保已达多数派的决议值在后续一切更高提案轮次中均胜过早期少数派孤立脏值。

## 视图戳复制单轮提交与大规模分片共识存储
<!-- 大纲 视图戳复制与大规模存储架构 -->

![](fig/vr_sharded_consensus.svg){width=64%}

视图戳复制与 Multi-Paxos 数学同构，在稳定视图内跳过准备阶段由主节点以 1 RTT 单轮广播完成多数派日志提交。大规模分布式存储通过控制面轻量共识与数据面解耦，或按键空间切分数千个独立 3 副本共识组突破单主吞吐瓶颈。

## 视图戳复制视图切换与权威日志选定实现

::: {.并排 left=55%}
```python
        do_vc_msgs = []
        for rid in quorum_ids:
            rep = self.replicas[rid]
            if rep.view >= new_view:
                raise RuntimeError("new_view must strictly exceed current view")
            rep.status = "VIEW_CHANGE"
            rep.view = new_view
            do_vc_msgs.append((rep.last_normal_view, list(rep.log), rep.commit_num))

        # 依据最高最后正常视图号与最长日志长度选出权威日志，截断少数派孤立未提交脏尾
        _, best_log, _ = max(do_vc_msgs, key=lambda item: (item[0], len(item[1])))
        best_commit = max(item[2] for item in do_vc_msgs)
```

- 备节点递增视图号进入切换状态，封堵旧视图主节点的任何滞留复制报文。
- 已提交操作必在旧视图无空洞落盘于多数派副本，新主收集的多数派日志必包含完整已提交前缀。
- 按 `(last_normal_view, len(log))` 词典序选出权威日志，无损保留已提交记录并截断孤立未提交尾部。
:::

视图戳复制以显式递增视图号与连续无空洞日志前缀，奠定了现代领导者驱动共识引擎的标准骨架。

## 多副本复制拓扑与分布式共识机制对照

| 复制或共识机制 | 定序与读写路径 | 核心权衡与防故障法则 |
|---|---|---|
| 主从与状态机复制 | 主剥离非确定源排定全序日志 | 半同步兼顾低延迟与零丢数，靠多数派防脑裂 |
| 链式复制与 CRAQ | 首定序写、尾落盘全局提交 | 干净版任意节点本地强读，脏版回查尾提交号 |
| 无主法定人数复制 | 写 $W$ 读 $R$（$W + R > N$） | 零选主停顿，靠读修复与反熵但缺严格全序 |
| 单决议 Paxos | 两阶段投票与 $2f + 1$ 多数派 | 遵循 P2c 沿用最高 `accepted_n` 值，防活锁 |
| 视图戳复制与分片组 | 稳态 1 RTT 提交、多组并行 | 切换取最高正常视图最长日志，多组线性扩展 |

建立状态机复制与多数派共识的安全基石后，第 4.3.4 节将深入拆解 Raft 选举、快照压缩、成员变更与分布式锁租约服务。
