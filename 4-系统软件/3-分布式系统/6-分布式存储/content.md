# 分布式存储

当大规模预训练语料库、模型检查点与在线交易键值对膨胀至数十拍字节（petabyte，简称 PB，即 $10^{15}$ 字节的容量量级）并跨越数千台存储节点时，单机文件系统的索引节点（index node，简称 inode，内核中记录文件权限、长度与磁盘块指针的元数据结构）与本地页缓存便触及了单机网卡、内存与磁盘带宽的物理上限。若直接采用朴素取模哈希 $\text{hash}(\text{key}) \bmod N$ 将数据切分到 $N$ 台机器，增删一台服务器就会引发近 $(N-1)/N$ 比例（千节点集群中高达 99.9%）的数据跨网大搬家；若让中心主节点同时转发读写字节流，控制面与数据面耦合又会使主节点沦为单点吞吐瓶颈。此外，客户端本地缓存易在并发读写时暴露陈旧脏块，常态化的硬件故障更要求系统在冗余成本、尾延迟与跨故障域容灾之间定量取舍。从早期局域网文件共享到仓库级大块追加文件系统、弹性分片键值引擎，再到云原生计算存储分离数据库，分布式存储的演进始终围绕拆解单点瓶颈、约束迁移开销与收敛跨网写放大展开。

## 无状态网络文件系统与共享块锁缓存一致性

分布式存储最早服务于局域网工作站对远端目录树的透明共享，代表系统是 1985 年 Russel Sandberg 等设计的太阳微系统网络文件系统（Network File System，简称 NFS）[^436-nfs-frangipani]。NFS 在客户端虚拟文件系统层拦截 `open`、`read`、`write` 系统调用，将其封装为远程过程调用（remote procedure call，简称 RPC，把跨网请求包装为类似本地函数调用的通信原语）发往文件服务器。

[^436-nfs-frangipani]: 无状态网络文件系统由 Russel Sandberg 等在《Design and Implementation of the Sun Network Filesystem》（USENIX Summer，1985 年）中提出；Petal 虚拟磁盘与 Frangipani 对称文件系统由 Edward K. Lee、Chandramohan A. Thekkath 等在《Petal: Distributed Virtual Disks》（ASPLOS，1996 年）与《Frangipani: A Scalable Distributed File System》（SOSP，1997 年）中确立。

经典 NFSv2 与 NFSv3 最核心的抉择是无状态服务端设计（stateless server）。单机内核须在内存维护打开文件表、读写游标与文件锁；若将此类会话状态置于远端服务器内存，服务端重启会丢失客户端游标，客户端崩溃又会遗留孤儿锁。NFS 服务端因此在内存中彻底放弃保存任何打开会话状态，要求每笔 RPC 自带完整上下文。其运转依托两项原语。第一项是固定长度的不透明文件句柄（file handle），由路径解析 `LOOKUP` 返回，内部编码卷号、目标 `inode` 号及单调代数（generation number，防止 `inode` 删除复用后旧句柄误读写新文件，代数失配时返回 `ESTALE`）。第二项是显式偏移幂等接口，如 `READ(fh, offset, count)` 与 `WRITE(fh, offset, data)` 均自带字节偏移，令常规读写天然幂等。遇丢包超时或服务端重启，客户端只需原样重发 RPC 直至收到响应。作为代价，服务端回复 `WRITE` 成功前必须将数据与元数据同步刷入稳定磁盘（NFSv3 引入异步写配关闭阶段的 `COMMIT` 汇总刷盘以缓解小写延迟），否则重启后已确认数据将悄然丢失。

为掩盖局域网毫秒级往返延迟，NFS 客户端在本地内存维护写回数据缓存与生存期 3 秒至 60 秒的属性缓存，这也打破了单机共享页缓存的即时可见性。两台客户端并发打开同一文件读写时，客户端 A 的新写入暂存于本地写回缓存，客户端 B 极易命中本地未过期的旧缓存块。NFS 转而提供折中的关闭至打开一致性（close-to-open consistency），其缓存可见性边界与共享块文件系统的演进对比如图所示。

![无状态 NFS 依托文件句柄与显式偏移简化崩溃恢复并提供关闭至打开一致性，Frangipani 则在 Petal 虚拟共享块池上借分布式租约锁回调与私有日志重放兑现跨机强缓存一致。](fig/nfs_frangipani_cache.svg){width=92%}

如上图左侧所示，客户端 A 调用 `close()` 时必须阻塞将全部脏块刷入服务端磁盘后才返回；随后客户端 B 调用 `open()` 时强制发 `GETATTR` 核验最新修改时间戳 `mtime`，若远端时间戳已推进则立即作废本地旧缓存。只要遵循“写者先关闭、读者后打开”，跨机可见性即获保障；但多机保持打开交叉读写时无强一致承诺，且单台 NFS 服务器受限于单机网卡与磁盘带宽。

为兼顾横向扩展带宽与单机级强缓存一致性，Edward Lee 与 Chandramohan Thekkath 等提出了 Petal 与 Frangipani 双层共享块架构（见上图右侧）。底层 Petal 将数十台服务器的物理磁盘池化为 $2^{64}$ 字节的稀疏虚拟块地址空间，靠共识保护的全局目录与跨机条带化多副本屏蔽单盘故障并支持在线扩容。上层 Frangipani 在每台可信应用服务器上运行对等的文件系统内核模块，共享读写同一块 Petal 虚拟盘，同时引入分布式租约读写锁服务协调跨机块缓存，并在 Petal 上为每台服务器划分专属的私有预写式日志（write-ahead logging，简称 WAL，原地修改磁盘元数据块前先把变更顺序追加落盘的崩溃恢复机制）。

常态共读时，多机可同持共享读锁并在本地内存缓存块。当节点 S1 需修改目录或分配块而申请排他写锁时，锁服务先向当前持锁节点 S2 发撤销或降级回调；S2 必须先把私有 WAL 与脏块刷回 Petal 并作废（或降级）本地缓存，随后才释放锁。若持写锁的 S2 在 WAL 落入 Petal 后、脏块刷完前掉电崩溃，锁服务须等待 S2 的锁租约（数十秒）彻底过期以排空在途滞留写包，再指派接管节点 S3 读取 S2 的私有日志段执行恢复。为防止旧日志回退后续已被其他节点合法更新过的数据块，Frangipani 为每个元数据块维护单调版本号，S3 仅在磁盘块当前版本号严格小于日志目标版本号时才执行幂等重放。这套架构在百台以内可信集群中简洁高效，但面对不可信客户端或数千台机器规模时，细粒度块锁争用与直写块池的安全边界促成了控制面与数据面彻底分离的新架构。

## 大块追加分布式文件系统与冷热分层容错编码

二十一世纪初，全网网页索引与海量日志清洗颠覆了传统存储假设。2003 年，Sanjay Ghemawat 等发表谷歌文件系统（Google File System，简称 GFS，开源对应实现为 Hadoop 分布式文件系统，Hadoop Distributed File System，简称 HDFS）[^436-gfs-paper]，归纳出仓库级集群的四项工程现实。第一，数千台商用机器的磁盘坏道、内存错位、掉电与交换机断联属于每日必发的常态，监控、校验与自动重复制必须内建于存储层；第二，百兆至数吉字节大文件占主导；第三，读取以大规模连续流式扫描为主；第四，写入绝大多数是文件尾部追加，极少随机覆写中间字节，且常有数百台生产者并发向同一文件追加记录。围绕这四点，GFS 确立了三项核心机制。

[^436-gfs-paper]: GFS 控制数据面分离、链式推流与原子记录追加由 Sanjay Ghemawat、Howard Gobioff 与 Shun-Tak Leung 在《The Google File System》（SOSP，2003 年）中确立；分片元数据后继系统 Colossus 参见 Andrew Fikes《Storage Architecture and Challenges》（Google Faculty Summit，2010 年）。

第一项机制是单主节点内存元数据控制面与 64 MiB 超大块数据面彻底分离。集群设单逻辑主节点（Master）与成百上千台块服务器（ChunkServer）。文件按固定 64 MiB 大块（chunk，HDFS 常取 128 MiB）切分，每块拥有全局唯一 64 位句柄，默认跨机架存 3 份副本；块服务器将大块存为普通 Linux 文件，并按每 64 KiB 子块维护 32 位校验和以拦截静默坏块。64 MiB 大块带来三重定量收益。其一，客户端读写前仅向主节点发一次轻量 RPC 获取块句柄与副本位置并长期缓存，后续直连块服务器流式传输，海量数据流完全旁路主节点；其二，每块在主节点内存中仅占约 64 字节元数据，单机内存即可驻留数千万大块的命名空间与映射表；其三，主节点仅将命名空间变更写入持久化操作日志，不在磁盘上持久化块副本位置表，重启时靠轮询及块服务器周期性心跳动态汇报重建位置视图，免除了机器频繁变动下的主从状态同步负担。

![GFS 单逻辑主节点仅在内存维护命名空间与块映射，客户端直连块服务器沿最近网络拓扑链式推送 64 MiB 数据流，并由持 60 秒租约的主块统一排定并发追加偏移。](fig/gfs_control_data_pipeline.svg){width=92%}

第二项机制是如上图所示的最近网络拓扑链式数据流水推送与主块租约控制流解耦。客户端写三副本时若星型扇出连发三份，自身网卡出口带宽将折损至三分之一。GFS 让客户端只把数据流推给拓扑最近的副本 CS1，CS1 采用直通流水线（cut-through pipelining，不等整块收齐便在收到首批字节包后边收边向最近下一跳节点转发的传输机制）推给 CS2，再由 CS2 推给 CS3，充分利用每台机器的全双工带宽并减少跨机架流量。同时，主节点授予其中一台副本（如 CS2）60 秒主块租约（chunk lease）担任主块（Primary），其余为从块（Secondaries）。待数据沿链铺入各副本内存写缓冲后，客户端向主块发写触发指令；主块独自为并发更新排定全局序列化次序，本地按序落盘后再令从块按同一次序应用，收齐从块确认后才向客户端报成功。

第三项机制是放宽可移植操作系统接口（Portable Operating System Interface，简称 POSIX，规定单机目录与字节级随机读写语义的标准）的随机覆写契约，提供面向并发汇流的至少一次原子记录追加（Record Append）。随机偏移并发写若遇中途从块故障，不同副本易残留新旧交错脏字节。记录追加要求客户端只提交载荷而不指定偏移（单条上限为块容量四分之一即 16 MiB 以限制块尾碎片）。主块先检查当前 64 MiB 块剩余空间，不足则令全体副本零填充补齐块尾并通知客户端切往新块重试；空间充足则原子选定当前块尾偏移 `off`，令全部从块精确在同一偏移 `off` 落盘并返回 `off`。若某从块写失败，主块报错令客户端重试；重试时主块在更高偏移 `off'` 处再次令全体副本写入！旧偏移区间在失败副本上留有零填充空洞而在其余副本上存有初稿，新偏移 `off'` 则在三份副本上完整一致，达成至少一次原子追加。读取库只需凭帧头校验和跳过填充区并按记录唯一标识去重即可，下方 `record_append` 方法展示了该核心流程。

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

当存储迈向百亿小文件与艾字节（exabyte，简称 EB，即 $10^{18}$ 字节）规模时，单主节点内存容量与三副本 200% 的额外空间开销成为两大瓶颈。在元数据侧，Google 第二代系统 Colossus 将目录与块元数据分片托管在共识分布式表上以支持 1 MiB 小块，并沿用延迟垃圾回收机制，即删除文件时先在命名空间内将其重命名为带删除时间戳的隐藏文件，待保留窗口期满后再由后台扫描与块服务器心跳对账异步释放物理块空间。Sage Weil 等设计的 Ceph 则更进一步，提出可控可扩展去中心化副本放置算法（Controlled Replication Under Scalable Hashing，简称 CRUSH）[^436-ceph-crush]。CRUSH 将全集群存储设备组织为“数据中心、机架、主机、对象存储守护进程”四层带容量权重的树形拓扑图；客户端无需查询任何中心块目录表，仅需持有一份数千字节的拓扑图副本，将对象标识连同“任意两份副本不得落入同一机架”的故障域隔离规则输入确定性的伪随机选取函数，即可在微秒级时间内独立算出所有目标存储节点编号，且单盘权重增减仅触发与该盘容量成正比的最小数据迁移。

[^436-ceph-crush]: 去中心化故障域感知放置算法 CRUSH 与 Ceph 架构由 Sage A. Weil 等在《CRUSH: Controlled, Scalable, Decentralized Placement of Replicated Data》（SC，2006 年）与《Ceph: A Scalable, High-Performance Distributed File System》（OSDI，2006 年）中提出。

在容量成本侧，大规模集群对热数据用多副本、对冷数据转用里德所罗门纠删码（Reed-Solomon erasure coding，简称 RS 纠删码，借有限域多项式运算为 $k$ 个数据块生成 $m$ 个校验块以容忍任意 $m$ 块同时损毁的编码技术），其定量对比如下图所示。

![热数据采用跨机架三副本换取单跳低延迟读写，转冷归档后改用里德所罗门纠删码配合 CRUSH 拓扑隔离放置，在容忍三块同时损毁的前提下将额外容量开销从 200% 压降至 50%。](fig/replication_vs_erasure_coding.svg){width=92%}

如上图所示，热数据跨机架存三副本，单跳直读尾延迟极低，但总占 3.0 倍物理空间（额外开销 200%，容忍 2 块损毁）。语料快照或历史日志转冷后，后台将每 6 个原始数据块执行 RS(6, 3) 编码生成 3 个校验块，并借 CRUSH 拓扑规则打散至 9 个独立物理机架。任意 1 至 3 个机架损毁时，系统均可任取 6 个存活编码块解码还原；容灾能力提升至容忍 3 机架故障的同时，总空间倍率降至 $(6+3)/6 = 1.5$ 倍，额外冗余开销由 200% 骤降至 50%，省去一半总磁盘成本（代价是降级重构需跨 6 机架读取，故专用于冷数据与大块流）。

## 一致性哈希与强一致范围分片的在线迁移

大块文件系统解决了顺序流吞吐，而电子商务与在线服务（详见第 4.3.8 节）还面临每秒数千万次毫秒级点查 `get(key)` 与点写 `put(key, value)` 负载，首要前提是将海量主键平滑分片路由至存储集群。

朴素取模 $\text{hash}(\text{key}) \bmod N$ 强绑定节点总数 $N$，从 $N$ 扩容至 $N+1$ 台会迫使约 $N/(N+1)$ 的键迁移。1997 年 David Karger 等提出的一致性哈希（consistent hashing）[^436-dynamo-karger]将 $[0, 2^{32} - 1]$ 无符号整数空间首尾闭合为圆环，节点与主键按同一哈希投射上环，每个键沿顺时针归属遇到的第一台节点。新节点入环仅接管逆时针前驱到自身这一小段圆弧，将 $N$ 节点集群单机扩缩容迁移期望严格约束在理论下界 $1/N$。

[^436-dynamo-karger]: 一致性哈希环与虚拟节点理论由 David Karger 等在《Consistent Hashing and Random Trees》（STOC，1997 年）中提出；Amazon Dynamo 架构见 Giuseppe DeCandia、Werner Vogels 等《Dynamo: Amazon's Highly Available Key-Value Store》（SOSP，2007 年）；强一致范围分片代表见 Fay Chang 等《Bigtable: A Distributed Storage System for Structured Data》（OSDI，2006 年）。

为克服少量物理节点随机落点不均造成的冷热倾斜，工程实现引入虚拟节点（virtual nodes，简称 Vnodes），令每台物理机按硬件容量在环上分散注册上百个虚拟令牌（如 `N1#0` 至 `N1#127`）。虚拟节点既使各机负载标准差按 $O(1/\sqrt{V})$ 快速压平，又在单机故障或新机入网时把迁移流量均匀摊派给全网众多伙伴。生成某键的 $N$ 副本偏好列表（preference list）时，顺时针扫描必须自动跳过已入选物理节点的其余虚拟令牌以确保跨机容灾，如下方 `preference_list` 方法所示。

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

在 4 台物理节点承载 4000 个主键的实测中，单令牌每机负责键数的变异系数高达 0.648，启用 128 个虚拟节点后降至 0.034；在线扩容第 5 台节点时仅迁移 20.1% 的主键（紧贴 $1/5$），而朴素取模映射的迁移比例高达 80.0%。

![一致性哈希环借百级虚拟节点熨平冷热倾斜并将单机扩缩容迁移比例约束在 1/N，有序范围分片则依托 Raft 配置主服务推进单调配置纪元实现零脑裂在线分裂迁移。](fig/consistent_hash_vs_range_shard.svg){width=92%}

一致性哈希打散了键序，无法支持按字典序的区间扫描。如上图右侧所示，Google Bigtable、Spanner、TiKV 与 CockroachDB 等强一致结构化系统转而采用有序范围分片（range sharding）与两层共识架构。系统按主键字典序切分为连续不重叠的区间分片（常设 64 MiB 至 256 MiB），超标或过热分片可就地一分为二并在线迁出。顶层由 3 或 5 节点构成的 Raft 配置主服务维护单调递增的配置纪元 `epoch` 与区间路由表；底层每个分片独立组建 3 副本 Raft 组兑现单分片线性一致，跨分片事务则衔接第 4.3.5 节两阶段提交。为防止数万台客户端频繁访问顶层配置服务形成热点，Bigtable 与 TiKV 还将路由信息组织为“共识根指针、元数据分片、业务数据分片”三级寻址层次；单张元数据分片即可索引上百万个业务分片的物理位置，客户端在本地内存缓存该映射后路由命中率通常超过 99.9%，令顶层配置主服务彻底脱离日常读写关键路径。

客户端缓存路由表直连分片主节点时，若配置主服务将分片从源 Raft 组 G1（旧纪元 $e$）在线迁往目标组 G2（新纪元 $e + 1$），持旧缓存的慢客户端继续写向 G1 而新客户端已写向 G2 就会酿成双分片脑裂。安全迁移依靠单调配置纪元三步状态机（见下方 `migrate_shard_atomic` 函数）。第一步 G1 提交冻结指令撤销旧纪元资格，此后一切 `req_epoch <= e` 的迟到写均被拒绝并返回 `ERR_STALE_EPOCH`；第二步 G2 拉取静默快照并以 `installed_epoch` 幂等守卫安装至本地状态机；第三步 G2 激活新纪元 $e + 1$ 接管读写并通知 G1 回收旧空间，确保任意时刻全网至多一组可写。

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

## 无主高可用键值存储与单机存储引擎双基石

强一致 Raft 分片在跨机房网络分区时会在少数派一侧停写以保线性一致（CP 取舍）；而电商购物车与会话状态宁可事后合并并发版本也绝不拒写丢单。2007 年 Amazon Dynamo（其理念亦影响了 Apache Cassandra）为此确立了“永远可写（always-writable）”的无主对称高可用键值范式（AP 路线）。

在虚拟节点哈希环上，Dynamo 取消主从角色，所有节点对等借流言协议（gossip）同步成员，偏好列表前 $N$ 台节点均可协调读写。常态下系统运行可调法定人数，设副本数 $N$、写落盘确认数 $W$ 与读响应数 $R$ 满足 $R + W > N$（在线交易常取均衡配置 $N = 3, W = 2, R = 2$；读多写少的配置分发可取 $W = 3, R = 1$ 以实现单节点本地极速读取），抽屉原理保证读写集合在 $N$ 台原主节点内至少重叠 $R + W - N \ge 1$ 台。当网络分区导致前 $N$ 台原主存活不足 $W$ 台时，Dynamo 启用宽松法定人数（sloppy quorum）与提示移交（hinted handoff），其绕行与回传机制如下图所示。

![Dynamo 在原主节点分区失联时借宽松法定人数顺延写往替补节点并记录提示移交标签，配合向量时钟并发版本保留、读修复与默克尔哈希树反熵优先保障永远可写。](fig/dynamo_sloppy_quorum.svg){width=92%}

如上图及下方 `put` 方法所示，当前 3 台原主节点中 B 与 C 失联时，协调者沿环顺时针继续向后挑选第 $N$ 位之后的健康替补节点 D，连同存活原主 A 凑满 $W = 2$ 票即返回成功。替补节点 D 在暂存区附带提示标签（如 `hint -> B`），待原主 B 恢复在线后异步回传副本并清理暂存。

```python
    def put(self, key, val, writer_id, context_vc=None, sloppy=True):
        """向偏好列表写满 W 份；原主不可达且开启宽松法定人数时顺延并记录提示。"""
        vc = dict(context_vc or {})
        vc[writer_id] = vc.get(writer_id, 0) + 1
        candidates = self.ring.preference_list(key, len(self.store))
        homes, fallbacks = candidates[: self.n], candidates[self.n :]
        acks, missing_homes = [], []
        for node in homes:
            if node in self.alive:
                self._apply_local(node, key, vc, val)
                acks.append(node)
            else:
                missing_homes.append(node)
        if sloppy and len(acks) < self.w:
            for fb in fallbacks:
                if fb in self.alive and missing_homes:
                    target = missing_homes.pop(0)
                    self.hints[fb].append((target, key, dict(vc), val))
                    acks.append(fb)
                    if len(acks) >= self.w:
                        break
        return (len(acks) >= self.w), vc, acks
```

宽松法定人数在分区并发写时会产生分叉版本，Dynamo 借三层机制收敛最终一致性。第一层采用第 4.3.2 节向量时钟追踪因果偏序，自动覆盖旧祖先并将互不支配的并发兄弟版本在下次 `get` 时一并交还应用层按业务语义合并（如购物车商品集合求并集）；第二层在 `get` 收集多副本响应时异步触发读修复（read repair）回填落后副本；第三层在后台运行默克尔哈希树（Merkle hash tree，叶节点存子区间键哈希、父节点存子节点组合哈希的校验树）反熵同步，两副本自树根向下比对摘要，仅沿失配分支下钻传输极少数差异冷键。

无论无主键值还是共识分片系统，每个分片最终都要落到单机本地磁盘引擎上读写。现代存储节点主要依托 B+ 树与日志结构合并树（log-structured merge-tree，简称 LSM-Tree）[^436-lsm-tree]两类单机引擎基石，其 I/O 路径对比如图所示。

[^436-lsm-tree]: 日志结构合并树由 Patrick O'Neil 等在《The Log-Structured Merge-Tree (LSM-Tree)》（Acta Informatica，1996 年）中提出，是 Bigtable、RocksDB、Cassandra 与 TiKV 等分布式存储节点的默认单机引擎。

![B+ 树原地更新 16 KiB 数据叶页具备单次寻路点查优势但随机写放大显著，日志结构合并树则将随机更新转化为顺序刷写不可变 SSTable 并借布隆过滤器加速点查判空。](fig/btree_vs_lsm_engine.svg){width=92%}

如上图左侧所示，B+ 树按 16 KiB 数据页原地组织有序键，点查仅需沿索引页遍历 3 至 4 层，但随机改几十字节小键也必须刷写整张 16 KiB 脏叶页与防撕裂双写缓冲，随机写放大显著。如上图右侧所示，Bigtable、Cassandra 与 TiKV 均采用 LSM-Tree，一切随机写入与墓碑删除在顺序追加 WAL 后仅插入内存有序表（MemTable）即返回；内存表满额后冻结并一次性按纯顺序流刷盘，生成不可变的有序字符串表（sorted string table，简称 SSTable）。由于刚从内存表刷入第 L0 层的多个 SSTable 之间键区间彼此重叠，后台分层归并（leveled compaction）线程会持续将 L0 文件与第 L1 层做多路归并排序，使 L1 及更深的 L2、L3 各层内部均切分为键区间互不重叠的定长文件且层间总容量按 10 倍递增，在合并过程中顺带物理回收被覆盖的旧版本与墓碑记录，将总空间放大率严格约束在 1.1 倍左右。为避免点查逐层读盘，每张 SSTable 在内存中配备紧凑的布隆过滤器（Bloom filter，用约每键 10 比特的位数组与多组哈希函数在常数时间内快速判定某键必定不在文件中的概率型索引），配合非重叠层的二分索引，在内存阶段即可跳过 99% 不含目标键的文件，兼顾高随机写吞吐与低点查延迟。

## 云原生计算存储分离与日志即数据库架构

关系型数据库（单机引擎详见第 8.3.1 节）迁入百吉比特网络云环境时，同样经历了从存算耦合到计算存储彻底分离的变革。传统云上主从单体库让主库与备库各跑一套完整 SQL 与 B+ 树引擎并分别挂载远程云块盘，一笔几十字节的余额更新会叠加出五重写放大（见下图左侧）。依次是主库刷重做日志（Redo）、主库传二进制变更日志（Binlog）给备库、后台检查点跨网刷整张 16 KiB 脏数据页、为防 16 KiB 页在底层 4 KiB 块原子写中途掉电产生半页撕裂（torn page）而前置翻倍写入的双写缓冲区（double-write buffer），以及备库重做 SQL 再把日志、双写缓冲与脏页在自身多副本云盘上全量重写一遍，导致网络带宽提早饱和、检查点抖动剧烈且故障切换漫长。

![传统主从单体库单次更新叠加触发五股跨网与落盘流量，Aurora 无状态计算层仅向跨三可用区六副本共享存储层下推重做日志并以 4/6 写多数派提交，快照则并发分段归档至对象存储。](fig/aurora_disaggregated_log.svg){width=92%}

云原生架构沿冷热两层解耦了上述瓶颈。冷数据、归档快照与大模型检查点托管于云原生对象存储（object storage，如 Amazon S3）。传统层次目录文件系统在执行跨目录重命名 `rename` 时必须锁定整棵子树并修改成千上万条路径元数据，而对象存储彻底摒弃深层目录树锁，采用“存储桶加全局对象键”的平坦命名空间，使对象元数据可按字典序或哈希无限水平分片扩展；上传数吉字节大对象时，客户端将其拆分为数十个独立分段执行多段并发上传（multipart upload），直写后台纠删码池并在末尾通过一次轻量清单提交完成原子可见，让成百上千台无状态计算容器无需挂载本地盘即可按需并发吞吐数据。在线事务关系库则在 2017 年由 Alexandre Verbitski 等在 Amazon Aurora（同类理念亦见于 PolarDB、AlloyDB 与 Neon）[^436-aurora-paper]中确立了“日志即数据库（the log is the database）”范式（见上图右侧）。由于任意数据页状态完全由初始快照加有序重做日志唯一决定，Aurora 上层无状态计算主节点仅保留 SQL 执行器、事务锁与内存缓冲池，跨网发往存储层的唯一写入载荷就是携带单调日志序列号（log sequence number，简称 LSN，按重做记录生成顺序严格递增的序号）的紧凑重做日志差量，彻底消除了跨网刷 16 KiB 脏页、双写缓冲、检查点风暴与备库重复建库。

[^436-aurora-paper]: 云原生“日志即数据库”存算分离与跨三可用区 4/6 法定人数架构由 Alexandre Verbitski、Anurag Gupta 等在《Amazon Aurora: Design Considerations for High Throughput Cloud-Native Relational Databases》（ACM SIGMOD，2017 年）中确立。

底层共享存储将每 10 GiB 数据段跨 3 个独立可用区（availability zone，简称 AZ，同一地域内供电、制冷与核心网络相互物理隔离的独立机房群）各放 2 份，组成 $V = 6$ 副本单元，设定写法定人数 $V_W = 4$、读法定人数 $V_R = 3$（$4 + 3 = 7 > 6$）。整座可用区断电断网（离线 2 节点）时，剩余 4 节点仍满足 $V_W = 4$，前台事务写入零中断持续提交；若遭遇整座可用区断联再叠加额外 1 台节点损坏（共损毁 3 节点），写入安全暂停，但剩余 3 节点满足 $V_R = 3$ 且必与此前任意 4 节点已提交写集至少交于 1 台，严格守住已提交数据零丢失，如下方 `append_redo` 方法所示。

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

各存储节点前台仅顺序追加重做日志落盘即回确认，后台则通过对等流言反熵补齐丢包造成的 LSN 缺口，并将重做日志异步归并物化（materialize）为多版本完整数据页及连续对象存储备份。计算节点缓冲池未命中时无须发起 3/6 读投票（3/6 读多数派仅在崩溃恢复裁定日志尾边界时执行一次），直接携带目标水位 `read_lsn` 向已追平该水位的健康存储节点单跳拉取对应数据页即可。同时，多达 15 台无状态只读计算副本可零磁盘冗余共享同一六副本存储池，仅收主节点直推的重做流刷新内存热缓存，将只读复制延迟压至 10 至 20 毫秒，并使主节点崩溃恢复从数十分钟缩短至数秒。至此，横跨文件、键值与关系库的分布式持久化底座已铺设完备，第 4.3.7 节将在此之上展开把计算算子推向数据分片的大规模分布式批流计算。

## 参考来源

| 来源类型 | 课程、论文或技术文献 | 核心对应内容 |
|---|---|---|
| 大学课程 | 麻省理工学院 6.5840（原 6.824）《Distributed Systems》（2024 年春）第 3、11、14、18 讲 | GFS 大规模文件存储、Frangipani 共享块文件系统、强一致分片键值迁移、Dynamo 与 AWS Aurora |
| 学术论文 | Russel Sandberg 等，《Design and Implementation of the Sun Network Filesystem》，USENIX Summer 1985 | 无状态文件服务端、带代数文件句柄、幂等偏移读写与关闭至打开缓存一致性 |
| 学术论文 | Chandramohan A. Thekkath、Timothy Mann 与 Edward K. Lee，《Frangipani: A Scalable Distributed File System》，SOSP 1997（及 ASPLOS 1996《Petal: Distributed Virtual Disks》） | 池化虚拟共享块空间、分布式租约读写锁回调与私有预写日志按版本号幂等恢复 |
| 学术论文 | Sanjay Ghemawat、Howard Gobioff 与 Shun-Tak Leung，《The Google File System》，SOSP 2003 | 控制面与 64 MiB 数据面分离、拓扑链式直通流水推送、主块租约定序与至少一次原子记录追加 |
| 学术论文 | Sage A. Weil 等，《CRUSH: Controlled, Scalable, Decentralized Placement of Replicated Data》，SC 2006（及 OSDI 2006《Ceph》） | 免中心目录表的伪随机层次拓扑副本寻址、机架故障域隔离与冷热纠删码放置 |
| 学术论文 | David Karger 等，《Consistent Hashing and Random Trees》，STOC 1997 | 闭合一致性哈希环 $O(1/N)$ 最小扩缩容数据迁移界与虚拟节点统计负载均衡 |
| 学术论文 | Giuseppe DeCandia、Werner Vogels 等，《Dynamo: Amazon's Highly Available Key-Value Store》，SOSP 2007 | 无主对称协调、可调法定人数、宽松法定人数提示移交、向量时钟与默克尔哈希树反熵 |
| 学术论文 | Fay Chang 等，《Bigtable: A Distributed Storage System for Structured Data》，OSDI 2006（及 Patrick O'Neil 等 Acta Informatica 1996《The Log-Structured Merge-Tree》） | 有序范围分片动态分裂迁移、两层共识路由定位以及 LSM-Tree 顺序刷写 SSTable 加布隆过滤器 |
| 学术论文 | Alexandre Verbitski、Anurag Gupta 等，《Amazon Aurora: Design Considerations for High Throughput Cloud-Native Relational Databases》，ACM SIGMOD 2017 | 日志即数据库计算存储分离、跨三可用区 4/6 写多数派容灾与存储侧按 LSN 异步物化数据页 |
