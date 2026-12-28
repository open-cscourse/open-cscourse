# 分布式存储

## 本节逻辑脉络与核心问题

<!-- 大纲 文件共享与大规模流式存储 -->

![](fig/roadmap.svg){width=72%}

将共识与一致性原语落地为海量持久化底座，须在透明缓存、常态故障、永远可写与跨网写放大间权衡。本节依次剖析文件共享、GFS、键值分片与云原生数据库。

## 无状态 NFS 与 Frangipani 对称共享块存储

![](fig/nfs_frangipani.svg){width=62%}

Sun NFS 靠带代数的文件句柄与显式偏移幂等 RPC 免除服务端会话状态，提供关闭至打开弱一致性；Frangipani 借分布式租约锁回调与私有日志重放在 Petal 虚拟块池上复现强一致。

## GFS 控制数据面分离与链式流水租约定序

![](fig/gfs_architecture.svg){width=62%}

GFS 单主节点仅在内存驻留命名空间并靠心跳获知块位置，客户端直连块服务器流式传输 `64 MiB` 大块；链式流水推送榨干全双工带宽，主块租约独立赋予全局更新顺序。

## GFS 主块租约至少一次原子记录追加实现

```python
    def record_append(self, rec_id, payload, drop_replica=None):
        """由主块分配统一追加偏移；从块部分失败时客户端重试将落入新偏移。"""
        frame = f"{rec_id}|{len(payload)}|".encode() + payload
        if len(frame) > self.chunk_cap // 4:
            raise ValueError("单条追加记录不得超过块容量的四分之一")
        cur_off = len(self.buffers[self.primary])
        if cur_off + len(frame) > self.chunk_cap:
            for buf in self.buffers.values():
                buf.extend(b"\x00" * (self.chunk_cap - cur_off))
            return "RETRY_NEXT_CHUNK", None
        for name, buf in self.buffers.items():
            buf.extend(b"\x00" * max(0, cur_off - len(buf)))
            buf.extend(b"\x00" * len(frame) if name == drop_replica else frame)
        return ("PARTIAL_ERR_RETRY" if drop_replica else "OK"), cur_off
```

块剩余空间不足时全体副本统一填充封口切往新块；部分从块失败触发重试落入更高偏移，达成至少一次原子追加并由读取端凭编号去重。

## 一致性哈希无主键值与强一致分片迁移

<!-- 大纲 一致性哈希与无主及分片键值 -->

![](fig/dynamo_sharded_kv.svg){width=62%}

虚拟节点哈希环均衡冷热并将单机扩缩容迁移压至 $O(1/N)$。Dynamo 用宽松法定人数、提示移交与向量时钟保永远可写；强一致分片服务靠 Raft 配置纪元护栏实现零脑裂在线迁移。

## 虚拟节点偏好列表与防脑裂原子分片迁移

::: {.并排 left=52%}
```python
    def preference_list(self, key, count):
        """从键哈希位置顺时针查找 count 个互不相同的物理存储节点。"""
        if not self.ring:
            return []
        idx = bisect.bisect_left(self.ring, (_hash32(key), ""))
        chosen = []
        for step in range(len(self.ring)):
            _, node = self.ring[(idx + step) % len(self.ring)]
            if node not in chosen:
                chosen.append(node)
                if len(chosen) == min(count, len(self.nodes)):
                    break
        return chosen
```

```python
def migrate_shard_atomic(src_group, dst_group, shard_id, new_epoch):
    """通过先冻结源组旧纪元、再幂等安装快照并切换新纪元防止双分片脑裂。"""
    src_group.active_epoch.pop(shard_id, None)
    snapshot = dict(src_group.data.get(shard_id, {}))
    if dst_group.installed_epoch.get(shard_id, -1) < new_epoch:
        dst_group.data[shard_id] = snapshot
        dst_group.installed_epoch[shard_id] = new_epoch
    dst_group.active_epoch[shard_id] = new_epoch
    src_group.data.pop(shard_id, None)
    return len(snapshot)
```
:::

偏好列表跳过同物理机的重复虚拟令牌以确保跨机容灾；分片迁移先在源组撤销旧纪元拒写再激活目标组新纪元，封死双分片并发接写。

## 传统主从五重写放大与 Aurora 日志即数据库

<!-- 大纲 存算分离与云原生数据库 -->

![](fig/aurora_log_database.svg){width=62%}

传统主从单体库叠加触发重做日志、脏页刷盘、双写缓冲、主备传输与云盘多副本五重流量；Aurora 无状态计算层仅跨网下推重做日志，省去整页刷盘与检查点风暴。

## Aurora 跨可用区多数派提交与按 LSN 页面物化

::: {.并排 left=50%}
```python
    def append_redo(self, page_id, slot, value):
        """计算层仅下推重做日志记录，满 4/6 存储节点落盘即推进持久化提交点。"""
        lsn = self.next_lsn
        self.next_lsn += 1
        acks = 0
        for n in self.nodes:
            if n in self.alive:
                self.redo_logs[n][lsn] = (page_id, slot, value)
                acks += 1
        if acks >= self.vw:
            self.committed_lsn = lsn
            return True, lsn, acks
        return False, lsn, acks
```

```python
    def read_page_at_lsn(self, page_id, target_lsn):
        """满足 3/6 读多数派时，在存储侧按序回放重做日志物化指定 LSN 的数据页。"""
        if len(self.alive) < self.vr or target_lsn > self.committed_lsn:
            return False, None
        union_log = {}
        for n in list(self.alive)[: self.vr]:
            union_log.update(self.redo_logs[n])
        page = {}
        for lsn in sorted(k for k in union_log if k <= target_lsn):
            p_id, slot, val = union_log[lsn]
            if p_id == page_id:
                page[slot] = val
        return True, page
```
:::

跨三可用区六副本取 `4/6` 写多数派可容忍整座可用区断联零中断提交，`3/6` 读多数派在存储侧按序物化指定 LSN 数据页并守住零丢数据。

## 分布式存储核心架构谱系与工程选型对照

| 存储架构范式 | 核心数据布局与协调机制 | 一致性与容错契约 | 典型系统与适用负载 |
|---|---|---|---|
| 无状态网络文件服务 | 文件句柄加显式偏移幂等 RPC | 关闭至打开弱一致性 | `Sun NFS`，局域网目录透明共享 |
| 共享块池加对称锁日志 | 虚拟块池配分布式租约锁与私有 WAL | 跨机强缓存一致性 | `Petal` 与 `Frangipani`，可信集群协作 |
| 控制数据分离追加文件 | `64 MiB` 大块、链式推流与主块租约 | 至少一次原子记录追加 | `GFS`、`HDFS`、`Colossus`，批流大文件 |
| 无主一致性哈希键值 | 虚拟节点环、宽松法定人数与提示移交 | 永远可写最终一致（AP） | `Dynamo`、`Cassandra`，高可用购物车会话 |
| 两层共识分片与存算分离 | 纪元防护 Raft 分片；仅下推 Redo 日志 | 线性一致；`4/6` 跨可用区容灾 | `Bigtable`、`TiKV`；`AWS Aurora` 云关系库 |

分布式存储底座就绪后，第 4.3.7 节将探讨如何把计算任务推向数据节点，展开大规模分布式批流计算。
