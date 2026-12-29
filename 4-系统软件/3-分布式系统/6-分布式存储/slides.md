# 分布式存储

## 无状态 NFS 与 Frangipani 共享块锁
<!-- 大纲 文件存储与容错编码 -->

![](fig/nfs_frangipani_cache.svg){width=64%}

Sun NFS 靠带代数的文件句柄与显式偏移幂等请求免除服务端会话状态，提供关闭至打开一致性。Frangipani 在 Petal 虚拟块池上借分布式租约锁回调与私有预写日志按版本重放兑现跨机强缓存一致。

## GFS 控制数据面解耦与拓扑链式推流

![](fig/gfs_control_data_pipeline.svg){width=64%}

GFS 单主节点仅在内存驻留命名空间并靠心跳动态重建位置，客户端直连块服务器读写 64 MiB 大块而完全旁路主节点。写入沿最近网络拓扑做直通链式流水转发，持 60 秒租约的主块独立排定并发追加次序。

## GFS 主块租约与至少一次原子记录追加

::: {.并排 left=55%}
```python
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

- 单条记录上限为块容量四分之一（16 MiB），剩余空间不足时全体副本统一零填充封口并切换新块。
- 部分从块失败时客户端重试将落入更高偏移，兑现至少一次原子追加，由读取端按编号幂等去重。
:::

## 热数据三副本与冷数据纠删码及 CRUSH 寻址

![](fig/replication_vs_erasure_coding.svg){width=64%}

热数据采用跨机架三副本换取单跳低延迟读写，承担 200% 额外磁盘开销。转冷后改用 RS(6, 3) 里德所罗门纠删码配合 Ceph CRUSH 伪随机故障域计算打散至 9 个机架，容忍 3 块损毁并将额外开销压降至 50%。

## 一致性哈希虚拟节点与范围分片分裂
<!-- 大纲 键值分片与存储引擎 -->

![](fig/consistent_hash_vs_range_shard.svg){width=64%}

闭合一致性哈希环配百级虚拟节点熨平冷热倾斜，将单机扩缩容迁移比例从取模的 $(N-1)/N$ 压降至 $1/N$。需要区间扫描的强一致系统采用有序范围分片，由顶层 Raft 配置主服务与底层分片 Raft 组协同托管。

## 虚拟节点偏好列表与单调纪元防脑裂迁移

::: {.并排 left=55%}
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

- 哈希环生成多副本偏好列表时顺时针跳过同物理机的重复虚拟令牌，确保跨机容灾。
- 分片在线迁移先在源组撤销旧配置纪元拦截慢客户端迟到写，再幂等安装快照并激活目标组新纪元，彻底根除双组脑裂。
:::

## Dynamo 无主宽松法定人数与提示移交

![](fig/dynamo_sloppy_quorum.svg){width=64%}

Dynamo 常态下满足 $R + W > N$ 保证原主节点读写交集。分区导致原主存活不足 $W$ 台时，宽松法定人数顺延写往替补节点并记录提示移交标签，配合向量时钟并发版本合并、读修复与默克尔树反熵保障永远可写。

## 单机键值引擎双基石 B+ 树与 LSM-Tree

![](fig/btree_vs_lsm_engine.svg){width=64%}

B+ 树按 16 KiB 叶页原地存储，点查寻路短，但小键随机改需刷整页与双写缓冲。日志结构合并树（LSM-Tree）把随机写转化为内存表顺序刷写不可变 SSTable，并借内存布隆过滤器快速跳过不含目标键的文件。

## 云原生计算存储分离与日志即数据库
<!-- 大纲 存算分离与云原生存储 -->

![](fig/aurora_disaggregated_log.svg){width=64%}

传统主从单体库单次修改叠加触发重做日志、16 KiB 脏页、双写缓冲、Binlog 重做与云盘多副本五股流量。AWS Aurora 无状态计算层跨网仅下推带 LSN 的重做日志，冷快照则并发分段归档至平坦对象存储。

## Aurora 跨可用区多数派提交与按 LSN 物化

::: {.并排 left=55%}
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

- 跨三可用区六副本取 4/6 写多数派可在整座可用区断联时零中断提交，3/6 读多数派守住已提交数据零丢失。
- 存储节点后台按 LSN 异步物化页面，支撑多台只读副本零磁盘冗余毫秒级共享同一存储底座。
:::

## 分布式存储核心架构谱系与工程选型对照

| 存储架构范式 | 核心数据布局与协调机制 | 一致性与容错契约 | 典型系统 |
|---|---|---|---|
| 无状态文件与共享块锁 | 文件句柄幂等 RPC；虚拟块池配租约锁与私有 WAL | 关闭至打开一致；强缓存一致 | Sun NFS、Frangipani |
| 大块追加与纠删码分层 | 64 MiB 大块链式推流与主块租约；冷块 RS(6, 3) | 至少一次原子追加；50% 冗余开销 | GFS、HDFS、Ceph |
| 无主一致性哈希键值 | 虚拟节点环、宽松法定人数提示移交与 LSM-Tree | 永远可写最终一致（AP） | Dynamo、Cassandra |
| 两层共识范围分片键值 | 单调配置纪元护栏、分片独立 Raft 组与有序区间 | 线性一致与零脑裂在线迁移（CP） | Bigtable、TiKV |
| 云原生计算存储分离 | 仅下推 LSN 重做日志；平坦对象存储多段并发上传 | 跨三可用区 4/6 写多数派容灾 | AWS Aurora、S3 |

解耦控制面与数据面并将跨网随机写收敛为顺序日志流是分布式存储的核心准则。第 4.3.7 节将在此底座上展开大规模分布式批流计算。
