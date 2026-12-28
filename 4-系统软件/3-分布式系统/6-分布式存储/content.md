# 分布式存储

在第 4.1.10 节与第 4.1.12 节中，操作系统依托索引节点（inode）、页缓存与预写日志（Write-Ahead Logging，简称 WAL），在单块本地磁盘上建立起兼具目录层次与掉电崩溃一致性的单机文件系统。进入第 4.3.1 节至第 4.3.5 节后，我们掌握了远程过程调用（RPC）的幂等语义、从线性一致到最终一致的模型谱系、Paxos 与 Raft 共识状态机以及跨分片分布式事务。然而，要将协议原语落地为承载 PB 级文件、亿级主键或核心关系表的集群存储底座，系统设计者必须化解三重工程张力。第一是透明缓存与一致性开销的张力，客户端缓存可掩盖网络延迟，却易在并发读写时暴露陈旧脏块；第二是元数据扩展性与常态化硬件故障的张力，数千台服务器下中心化数据转发与细粒度锁会迅速饱和；第三是可用性、强一致性与跨网写放大的张力，不同业务对尾延迟、在线分片迁移及日志复制提出了迥异诉求。如何针对文件共享、大规模流式追加、高并发键值访问与云原生关系库定制存储架构，正是本小节探讨的核心问题。

本小节预先明确三点讨论约定。第一，运行客户端或存储守护进程的通用计算节点统称为“CPU 主机”，节点间通过可能丢包或分区的分组网络连接，本地持久化依赖操作系统强制落盘原语；第二，容量采用二进制精确单位（如 `4 KiB`、`64 MiB`），容错与第 3.4.2 节纠删码、第 4.3.2 节向量时钟及第 4.3.4 节 Raft 共识和租约机制前后衔接；第三，GFS 原子记录追加、一致性哈希虚拟节点、Dynamo 宽松法定人数与提示移交、单调配置纪元防脑裂分片迁移以及 AWS Aurora `4/6` 写多数派与按日志序列号页面物化，均在配套仓库 `code/dist_storage.py` 中提供纯标准库教学示意实现，可由 `code/test.py` 直接核验。全节按四步演进脉络展开，整体逻辑结构如下图所示。

![本小节的逻辑结构导图。承接第 4.1 节单机文件崩溃一致性与第 4.3.1 至 4.3.5 节分布式协议原语，依次剖析早期网络文件共享与基于租约锁的对称共享块存储、面向廉价集群与大文件顺序流的 GFS 控制数据面分离架构、基于一致性哈希的无主高可用键值存储与强一致分片键值服务，以及消除多重写放大的存算分离云原生数据库。](fig/roadmap.svg){width=94%}

第一部分将分析早期 Sun 网络文件系统（NFS）如何利用自包含文件句柄与显式偏移构造无状态幂等服务端，解释客户端写回缓存导致弱关闭—打开一致性的原因，并对比架设在 Petal 虚拟共享块池之上的对称文件系统 Frangipani，阐明各节点私有预写日志与分布式租约锁如何协同实现跨机缓存一致与崩溃恢复。

第二部分将剖析 Google 文件系统（GFS，开源对应为 Apache HDFS）针对商用硬件常态故障与百兆字节级流式追加负载提出的三项突破，包括单逻辑主节点内存元数据与 `64 MiB` 大块直连传输的控制数据面分离、最近网络拓扑链式流水推送与主块租约定序解耦、放宽随机覆写语义的至少一次原子记录追加，以及向分片元数据系统 Colossus 与纠删码的演进。

第三部分将推导一致性哈希环与虚拟节点如何将扩缩容数据迁移比例约束在 $O(1/N)$ 并均衡负载，剖析 Amazon Dynamo 依托无主对称协调、$R + W > N$ 可调法定人数、宽松法定人数提示移交、向量时钟与 Merkle 树反熵保障永远可写的机理，再对比由 Raft 配置主服务统管路由并以单调配置纪元封堵迁移脑裂的强一致分片键值服务。

第四部分将拆解传统主从单体数据库在云块存储上的五重网络与磁盘写放大痛点，阐明 AWS Aurora“日志即数据库”的存算分离范式，解析无状态计算层仅向跨三可用区六副本共享存储层下推重做日志并以 `4/6` 写多数派提交的容错性质，揭示存储节点后台按日志序列号异步物化数据页及支撑多只读副本毫秒级共享存储的原理。

读完本小节，读者应当能够解释 NFS 无状态服务端简化恢复的机理与关闭—打开一致性边界，说明 Frangipani 如何靠租约锁回调与版本号日志重放维护共享块缓存一致；能够阐述 GFS 控制数据面分离、链式推送与主块租约解耦及至少一次记录追加的机制；能够定量说明一致性哈希虚拟节点的作用，对比 Dynamo 无主 AP 键值与强一致 CP 分片键值及防脑裂在线迁移；能够指出传统主从库写放大来源，并推演 Aurora `4/6` 写多数派与 `3/6` 读多数派在可用区级故障下的可用性与持久性保证（正文末尾附有简明参考解答，供学完对照自检）。

## 网络文件系统与共享块存储 Frangipani

分布式存储最早服务于工作站局域网透明文件共享，代表作是 1985 年 Russel Sandberg 等设计的 **Sun 网络文件系统**（Network File System，简称 NFS，以下聚焦奠定经典范式的 NFSv2/v3）[^nfs-frangipani]。NFS 在客户端虚拟文件系统层拦截 `open`、`read`、`write` 系统调用，将其转换为发往远端文件服务器的 RPC 请求。

[^nfs-frangipani]: Sun NFS 无状态架构由 Russel Sandberg 等在《Design and Implementation of the Sun Network Filesystem》（USENIX Summer，1985 年）中提出；Petal 分布式虚拟磁盘与 Frangipani 对称文件系统由 Edward K. Lee、Chandramohan A. Thekkath 等在《Petal, Distributed Virtual Disks》（ASPLOS，1996 年）与《Frangipani, A Scalable Distributed File System》（SOSP，1997 年）中确立。

经典 NFS 最核心的抉择是**无状态服务端设计**（Stateless Server）。单机内核须在内存维护打开文件表、读写游标与文件锁；若将此类会话状态置于远端服务器内存，服务端重启会丢失客户端游标，客户端崩溃又会遗留孤儿锁。NFS 服务端因此在内存中**不保存任何客户端打开状态或读写游标**，要求每笔 RPC 自带完整上下文。其依托两项原语运作，一是固定长度的不透明**文件句柄**（File Handle），由 `LOOKUP` 解析路径时返回，内部编码卷号、索引节点号 `inode` 及单调代数（Generation Number，防止 `inode` 删除复用后旧句柄误读写新文件，失配时返回 `ESTALE`）；二是**显式偏移幂等接口**，如 `READ(fh, offset, count)` 与 `WRITE(fh, offset, data)` 均自带字节偏移，使常规读写具备天然幂等性。遇服务端崩溃或丢包超时，客户端只需原样重试 RPC 直至服务端重启响应。作为代价，服务端必须在回复 `WRITE` 成功前将数据及元数据同步刷入稳定磁盘（NFSv3 引入异步写配 `COMMIT` 汇总刷盘以缓解小写瓶颈），否则重启后已确认写入将悄然丢失。

为掩盖局域网毫秒级往返延迟，NFS 客户端在本地内存中维护写回数据缓存与带生存期（常为 `3` 至 `60` 秒）的属性缓存，这也打破了单机共享页缓存的即时可见性。若两台客户端同时打开同一文件并发读写，客户端 A 的修改暂存于本地写回缓存，客户端 B 极大概率读到陈旧缓存块。NFS 转而提供折中的**关闭—打开一致性**（Close-to-Open Consistency），与后文 Frangipani 的架构对比如图所示。

![Sun NFS 无状态服务与关闭—打开一致性对比 Petal 虚拟块池上的 Frangipani 对称锁日志架构。左栏展示 NFS 服务端免维护打开文件表而靠自包含文件句柄与显式偏移幂等请求简化崩溃恢复，客户端在 `close()` 同步刷回全部脏块并在后续 `open()` 校验修改时间戳以提供关闭—打开弱一致性；右栏展示多台对称 Frangipani 服务器共享底层 Petal 虚拟块池，依托分布式租约读写锁回调协调本地块缓存刷盘失效，并在节点崩溃租约过期后由接管节点按版本号幂等重放其私有预写日志。](fig/nfs_frangipani.svg){width=94%}

如上图左栏所示，客户端 A 调用 `close()` 时必须阻塞将全部脏块刷入服务端磁盘后方可返回；随后客户端 B 调用 `open()` 时强制发送 `GETATTR` 向服务端核验最新修改时间戳 `mtime`，若文件已变则作废本地旧缓存块。只要遵循“写者先关闭、读者后打开”，跨机可见性即获保障；但并发保持打开读写时无一致性承诺，且单机 NFS 服务器受限于单点网卡与磁盘吞吐。

为兼顾横向扩展存储带宽与单机级强缓存一致性，Edward Lee 与 Chandramohan Thekkath 等提出了 **Petal 加 Frangipani 双层共享块架构**（见上图右栏）。底层 **Petal** 将多台存储服务器的物理磁盘池化为 $2^{64}$ 字节的稀疏**虚拟块地址空间**，借共识保护的全局目录与链式去聚簇多副本条带化提供在线扩容与磁盘故障屏蔽。上层 **Frangipani** 让每台受信任的应用服务器运行完全**对称**的文件系统内核模块，共享读写同一块 Petal 虚拟盘，同时引入第 4.3.4 节**分布式租约读写锁服务**协调跨机块缓存，并在 Petal 上为每台服务器划分专属的**私有预写日志段**（仅记录元数据更新）。

常态运行时，多机共读可同时持有**共享读锁**并在本地内存缓存数据块。当服务器 `S1` 需修改文件或目录而申请**排他写锁**时，锁服务先向当前持锁者 `S2` 发送撤销或降级回调；`S2` 必须先把关联预写日志与脏块刷回 Petal 并作废（或降级）本地缓存，随后才释放锁。若持写锁的 `S2` 在日志落入 Petal 后、脏块刷完前崩溃，锁服务必须等待 `S2` 的锁**租约**（数十秒）彻底过期以排空在途滞后写包，再指派接管节点 `S3` 读取 `S2` 的私有日志段 `L2` 执行恢复。为避免旧日志回退覆盖后来已被其他节点合法更新过的数据块，Frangipani 为每个元数据块维护单调版本号，`S3` 仅在磁盘块当前版本号严格小于日志目标版本号时才重放写入。这套对称共享块方案在百台以内可信集群中极为简洁，但面对不可信客户端或数千台机器规模时，细粒度块锁争用与直写安全边界使其难以继续横向扩张。

## 大规模追加写文件存储与 GFS 架构

二十一世纪初，全网网页索引与海量日志批处理颠覆了传统存储假设。2003 年，Sanjay Ghemawat 等发表 **Google 文件系统**（Google File System，简称 GFS，开源对应系统为 Apache HDFS）[^gfs-paper]，归纳出仓库级集群的四项特征。第一，**硬件故障属于每日必发的常态**，数千台廉价商用机器时刻发生磁盘坏道、内存错位、机器掉电与交换机断联，持续监控、校验验错与自动重复制必须内建于存储层；第二，**百兆至数吉字节大文件占主导**，无须为数千字节小文件过度妥协；第三，**读取以大规模连续流式扫描为主**；第四，**写入几乎全是文件尾部追加**，极少随机覆写中间字节，且常有数百台生产者并发向同一文件追加记录。围绕这四点，GFS 实现了三项核心架构突破，前两项如下图所示。

[^gfs-paper]: GFS 架构与原子记录追加由 Sanjay Ghemawat、Howard Gobioff 与 Shun-Tak Leung 在《The Google File System》（SOSP，2003 年）中确立；分片元数据后继系统 Colossus 参见 Andrew Fikes《Storage Architecture and Challenges》（Google Faculty Summit，2010 年）。

![GFS 控制面与 64 MiB 数据面彻底分离架构以及最近拓扑链式数据推送与主块租约原子追加流程。左栏展示单逻辑主节点 Master 将目录命名空间与块映射紧凑驻留内存、重启靠块服务器心跳重建位置，客户端缓存元数据后直连 ChunkServer 传输海量数据流而完全旁路 Master；右栏展示客户端沿最近网络拓扑链式流水推送数据块（实线）以榨干全双工带宽，同时由持 60 秒租约的主块 Primary 独立为并发记录追加赋予全局序列化偏移（虚线）。](fig/gfs_architecture.svg){width=94%}

第一项突破是**控制面与数据面彻底分离配 `64 MiB` 超大块**（见上图左栏）。集群设**单逻辑主节点**（Master）与成百上千台**块服务器**（ChunkServer）。文件按固定 **`64 MiB` 大块**（Chunk，HDFS 常取 `128 MiB`）切分，每块拥有全局唯一 `64` 位句柄，默认跨机架存 `3` 份副本；块服务器直接将块存为普通 Linux 文件，并按每 `64 KiB` 子块附加 `32` 位校验和拦截静默磁盘损坏。`64 MiB` 粒度带来三重收益。其一，客户端仅在访问某块前向 Master 发一次轻量 RPC 获取块句柄与副本位置并长期缓存，随后直连块服务器流式读写，**海量数据流完全旁路 Master**；其二，每块在 Master 内存仅占约 **`64` 字节**元数据，令单机内存即可驻留全集群命名空间与文件至块映射；其三，Master 仅将命名空间与块分配写入持久化操作日志（Operation Log），**不在磁盘持久化块副本位置表**，启动时轮询并靠块服务器周期性 **`HeartBeat` 心跳**动态汇报重建位置，免除了硬件频繁变动下的主从持久状态同步负担。

第二项突破是**拓扑链式数据流水推送与主块租约控制流解耦**（见上图右栏）。客户端写多副本时若星型扇出连发三份，自身出口带宽将缩水至三分之一。GFS 让客户端只把数据推给网络拓扑最近的第一台副本，该副本不等收完整个块即以**直通流水线**（Cut-Through Pipelining）边收边转发给距离它最近的下一跳副本，榨干每台机器的全双工链路带宽。与此同时，Master 授予其中一台副本 **`60` 秒块租约**（Chunk Lease）担任**主块**（Primary），其余为**从块**（Secondaries）。待数据沿链铺满各副本内存写缓冲后，客户端向主块发写控制指令；主块独自为并发更新排定严格的**序列化执行次序**，本地按序落盘并令所有从块按同一次序应用，收齐从块确认后才向客户端报成功。

第三项突破是**放宽 POSIX 随机覆写语义，围绕至少一次原子记录追加（Record Append）与上层协同设计**。传统随机偏移并发写若遇中途从块失败，不同副本易残留新旧交错字节（一致但未定义）。针对多机并发汇流刚需，GFS 提供**不指定偏移**的 `Record Append`（单条上限为块容量四分之一即 `16 MiB` 以限制尾部碎片）。主块先检查当前 `64 MiB` 块剩余空间，不足则令所有副本用填充字节补齐块尾并通知客户端切往下一新块；空间充足则原子选定当前块尾偏移 `off`，命令全部从块**精确在同一偏移 `off` 处**落盘并将 `off` 返回客户端。若某从块写入失败，主块报错令客户端重试；重试时主块在更高偏移 `off'` 处再次令全体副本写入该记录！旧偏移区间在失败副本上留有填充空洞而在其余副本上留有记录，新偏移 `off'` 则在所有副本上完整一致，达成**至少一次原子追加**。上层读取库只需凭记录头校验和与唯一编号跳过填充区并幂等去重即可，如 `code/dist_storage.py` 中的 `GFSChunkGroup.record_append` 所示。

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

当文件规模迈向百亿级且存储总量达 EB 级时，单机 Master 内存与三副本 `200%` 额外空间开销触及天花板。Google 第二代系统 **Colossus** 一方面将目录与块元数据分片托管在基于共识的 Bigtable/Spanner 分布式表上以消除单主瓶颈并支持 `1 MiB` 级小块，另一方面对转冷数据采用第 3.4.2 节 **Reed-Solomon 纠删码**（如 `RS(6, 3)` 以 `6` 数据块加 `3` 校验块容忍任意 `3` 块损毁），将额外物理空间开销从 `200%` 压降至 **`50%`**。

## 一致性哈希与无主及分片键值服务

GFS 解决了大文件顺序流吞吐，而电子商务与互联网在线服务（详见第 4.3.8 节）还面临海量用户会话与购物车的毫秒级点查点写负载。此类负载仅需按主键执行 `get(key)` 与 `put(key, value)`，却严苛追求低长尾延迟（如 `P99.9`）与分区故障下的持续可用性。围绕第 4.3.2 节 CAP 权衡中的无主高可用（AP）与跨节点线性一致（CP）两条路线，工业界演化出两类代表性分布式键值架构，如下图所示。

![Dynamo 虚拟节点一致性哈希环与宽松法定人数对比强一致分片键值服务与防脑裂在线迁移。左栏展示一致性哈希环借虚拟节点均衡冷热并将节点扩缩容迁移比例压至 $O(1/N)$，在原主节点故障时顺延写往替补节点记录提示移交，配合向量时钟、读修复与 Merkle 树反熵优先保障永远可写（AP）；右栏展示 Raft 配置主服务维护单调配置纪元路由表，在线迁移分片时先在源 Raft 组冻结旧纪元写入、再向目标组幂等安装快照并切换新纪元，彻底根除双分片脑裂以兑现线性一致（CP）。](fig/dynamo_sharded_kv.svg){width=94%}

两类键值系统的共同前提是将海量主键均匀路由至存储节点。朴素取模 $\text{hash}(\text{key}) \bmod N$ 与当前节点总数 $N$ 强绑定，增删单节点会导致约 $(N-1)/N$ 比例的键全部改换门庭。1997 年 David Karger 等提出的**一致性哈希**（Consistent Hashing）[^dynamo-karger]将 $[0, 2^{32} - 1]$ 整数空间首尾闭合为圆环，节点与主键按同一哈希函数投射上环，每个键沿**顺时针**归属遇到的第一个节点。增删一台节点仅影响其逆时针前驱到自身这一小段圆弧，在 $N$ 节点集群中仅触发约 **$1/N$** 比例的数据迁移，达到理论下界。

[^dynamo-karger]: 一致性哈希理论由 David Karger 等在《Consistent Hashing and Random Trees》（STOC，1997 年）中提出；Amazon Dynamo 架构由 Giuseppe DeCandia、Werner Vogels 等在《Dynamo, Amazon's Highly Available Key-Value Store》（SOSP，2007 年）中发表；强一致范围分片代表见 Fay Chang 等《Bigtable, A Distributed Storage System for Structured Data》（OSDI，2006 年）。

为克服少量物理节点在环上随机落点不均造成的冷热倾斜，工程实现引入**虚拟节点**（Virtual Nodes，简称 Vnodes），令每台物理节点按硬件容量在环上分散注册上百个虚拟令牌（如 `X#0..X#127`）。虚拟节点既把各机器负载标准差按 $O(1/\sqrt{V})$ 迅速压平，又在单机故障或新机入网时将迁移流量均匀摊派给全网众多伙伴。生成某键的 $N$ 副本**偏好列表**（Preference List）时，顺时针扫描必须自动跳过已入选物理节点的其余虚拟令牌，以确保 $N$ 份副本落入互不相同的物理服务器（见 `code/dist_storage.py` 中的 `ConsistentHashRing`）。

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

在 `code/test.py` 针对 `4` 节点、`4000` 键的实测中，单令牌（`vnodes=1`）负载变异系数达 `0.648`，启用 `128` 虚拟节点后降至 **`0.034`**；扩容第 `5` 节点时仅迁移 **`20.1%`** 的键（紧贴 $1/5$），而取模映射迁移比例高达 **`80.0%`**。

在虚拟节点哈希环之上，2007 年 **Amazon Dynamo** 树立了**无主对称 AP 键值存储**典范。针对电商购物车宁可事后合并绝不拒写丢单的诉求，Dynamo 确立“**永远可写**（Always-Writable）”原则，所有节点对称采用流言协议（Gossip）同步成员，偏好列表前 $N$ 节点均可担任读写协调者。常态下 Dynamo 运行**可调法定人数**，设副本数 $N$、写确认数 $W$ 与读响应数 $R$ 满足 **$R + W > N$**（典型取 $N=3, W=2, R=2$），令任意写集与读集在 $N$ 台原主节点中至少重叠 $R + W - N \ge 1$ 台。当网络分区导致前 $N$ 台原主节点存活不足 $W$ 台时，为避免阻塞拒写，Dynamo 启用**宽松法定人数**（Sloppy Quorum）与**提示移交**（Hinted Handoff），沿环继续顺时针挑选第 $N$ 位之后的健康**替补节点**凑满 $W$ 票即返回成功，替补节点在元数据中记录原主**提示标签**（如 `hint -> B`），待原主恢复后异步回传并清理暂存，代码如下所示。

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

宽松法定人数放宽了严格读写交集，分区并发写会演化出分叉版本。Dynamo 借三层机制收敛最终一致性。一是用第 4.3.2 节**向量时钟**追踪版本偏序，因果后继自动覆盖旧祖先，互不支配的**并发兄弟版本**则并存保留并在下次 `get` 时一并交还应用层按业务语义合并（如购物车商品集合求并集）；二是在 `get` 收集多副本响应时异步触发**读修复**（Read Repair）回填落后副本；三是后台基于哈希区间的 **Merkle 哈希树反熵**，两副本自树根向下比对子区间哈希，仅传输哈希失配叶节点上的差异冷键。

相比之下，金融账本、库存扣减及需要字典序区间扫描的结构化业务无法容忍并发分叉版本，由此催生了以 **Google Bigtable**、**Spanner**、**TiKV** 与 **CockroachDB** 为代表的**强一致分片键值服务**（CP 路线，见前图右栏）。系统采用**两层共识架构**，顶层由 `3` 或 `5` 节点构成的 **Raft/Paxos 配置主服务**（Configuration Master）维护单调递增的**配置纪元** `epoch` 与按字典序切分的**范围分片**（Range Shards，亦可用哈希分片）路由表；底层每个分片独立组建一套 Raft/Multi-Paxos 副本组，单分片读写满足严格线性一致，跨分片事务衔接第 4.3.5 节两阶段提交，客户端缓存路由表直连分片主节点。

当热点或超大分片原地分裂并由配置主服务从源 Raft 组 `G1`（旧纪元 `e`）在线迁移至目标组 `G2`（新纪元 `e + 1`）时，若持旧路由缓存的慢客户端仍写向 `G1` 而新客户端已写向 `G2`，便会酿成致命的**双分片脑裂**。安全迁移依托**单调配置纪元三步状态机**（见 `code/dist_storage.py`）。第一步 `G1` 提交冻结指令撤销旧纪元服务资格，此后一切携带 `req_epoch <= e` 的迟到写请求均被拒绝并返回 `ERR_STALE_EPOCH`；第二步 `G2` 拉取静默快照并以 `installed_epoch` 幂等守卫安装至自身 Raft 日志；第三步 `G2` 激活新纪元 `e + 1` 接管服务并通知 `G1` 回收空间，确保任意时刻至多一组可写。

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

## 数据库复制与存算分离云原生数据库

关系型数据库（单机存储引擎详见第 8.3.1 节）迁入云环境时同样经历了深刻的存算解耦变革。传统云上高可用方案普遍沿用**主从单体复制架构**，主库与备库各跑一套完整 SQL 与存储引擎并分别挂载远程云块盘。在该架构下，一笔仅改动几十字节的更新会叠加触发**五重网络与磁盘写放大**（见下图左栏），依次是主库刷重做日志（Redo Log）、主库写二进制变更日志（Binlog）传往备库、后台检查点刷整张 `16 KiB` 脏数据页、为防 `4 KiB` 原子写中断引发**半页撕裂**（Torn Page）而前置翻倍写入的**双写缓冲区**（Double-Write Buffer），以及备库收妥 Binlog 后重做 SQL 再把整套日志、双写缓冲与脏页在自身多副本云块盘上全量重写一遍，导致网络带宽饱和、刷盘延迟剧烈抖动且主备故障切换漫长。

![传统云上主从单体数据库五重写放大对比 AWS Aurora 日志即数据库存算分离架构。左栏展示传统主备单体库中单次逻辑更新叠加触发重做日志、16 KiB 脏数据页刷盘、防撕裂双写缓冲、主备 Binlog 传输重做及底层云块存储多副本镜像五股跨网流量；右栏展示 Aurora 无状态计算主节点仅向跨三可用区六副本共享存储层下推轻量重做日志（满 4/6 落盘即提交），由存储节点后台反熵补齐缺口并按目标 LSN 异步物化数据页，同时支撑多台只读计算副本零冗余毫秒级共享同一底座。](fig/aurora_log_database.svg){width=94%}

2017 年，Alexandre Verbitski 等在 **Amazon Aurora**（同类理念亦见于阿里云 PolarDB、Google AlloyDB 与 Neon）[^aurora-paper]中提出“**日志即数据库**（The Log is the Database）”存算分离范式。由于任意数据页的状态完全由作用于该页的有序重做日志序列唯一决定，Aurora 沿重做日志边界将系统纵向解耦（见上图右栏）。上层**无状态计算主节点**仅保留 SQL 执行器、事务锁管理与内存缓冲池，**跨网发往存储层的唯一写入载荷就是携带单调日志序列号（LSN）的紧凑重做日志记录**，彻底消除了跨网写 `16 KiB` 脏页、防撕裂双写缓冲、检查点刷盘风暴与备库重复建库。

[^aurora-paper]: 云原生“日志即数据库”存算分离与跨三可用区 `4/6` 法定人数架构由 Alexandre Verbitski、Anurag Gupta 等在《Amazon Aurora, Design Considerations for High Throughput Cloud-Native Relational Databases》（ACM SIGMOD，2017 年）中确立。

底层共享存储把每 `10 GiB` 数据段跨 **`3` 个独立可用区**（AZ）各放 `2` 份，组成 **$V = 6$ 副本集群**，设定**写法定人数 $V_W = 4$**、**读法定人数 $V_R = 3$**（$4 + 3 = 7 > 6$）。该参数精准契合云机房故障分布，当**整座可用区断电断网**（损毁 `2` 节点）时，剩余 `4` 节点仍满足 $V_W = 4$，**写入零中断持续提交**；当遭遇整座可用区加额外 `1` 台节点的 **`AZ + 1`（`3` 节点）叠加损毁**时，写入安全暂停，但剩余 `3` 节点满足 $V_R = 3$ 且必与此前任意 `4` 节点已提交写集至少交于 `1` 台，**守住已提交数据零丢失**。

各存储节点在前台仅顺序追加重做日志落盘即回确认，后台则持续运行对等流言反熵补齐丢包造成的 LSN 缺口，并将重做日志增量异步归并**物化**（Materialize）为完整数据页。计算节点缓冲池未命中时，直接携带期望水位 `read_lsn` 向已追平该水位的健康存储节点按需拉取对应版本数据页（仅崩溃恢复定界时才发起 `3/6` 读多数派），如下列教学示意代码所示（配套 `read_page_at_lsn` 见 `code/dist_storage.py`）。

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

这套共享日志底座同时带来两项飞跃。一是多达 `15` 台**只读计算副本**零磁盘冗余共享同一六副本存储池，仅接收主计算节点直推的轻量重做流刷新本地内存热缓存页，主从复制延迟压至 **`10` 至 `20` 毫秒**；二是重做日志回放已由存储层在后台持续分摊物化，计算主节点崩溃重启仅需数秒裁定日志尾边界即可恢复营业。至此，从文件、键值到关系库的分布式存储底座铺设完毕，第 4.3.7 节将在此基础上展开大规模分布式批流计算。

## 本节核心问题参考解答

对应开篇学习目标中的四组核心问题，下面给出简明参考解答，供学完本小节后对照自检。

关于 NFS 无状态设计与 Frangipani 共享块锁日志恢复，Sun NFS 服务端不在内存保存打开文件表或游标，凭内嵌卷号、索引节点号与代数的文件句柄配合显式偏移使常规读写天然幂等，客户端遇超时直接重试即可，服务端则须落盘后才回确认；客户端写回缓存与属性缓存使 NFS 仅提供写者先 `close()` 刷盘、读者再 `open()` 验时间戳的关闭—打开弱一致性。Frangipani 在 Petal 容错虚拟块池之上对称部署文件系统模块，靠分布式租约读写锁回调迫使旧写锁持有者先刷回私有预写日志与脏块并作废缓存后再移交锁；持锁节点崩溃时，待锁租约过期后由接管节点读取其私有日志，仅对磁盘块版本号低于日志目标版本号的元数据块幂等重放，复现单机级强缓存一致。

关于 GFS 的三项系统突破与至少一次记录追加，GFS 一是将单主节点内存命名空间控制面与 `64 MiB` 大块直连流式数据面彻底分离，靠块服务器心跳动态重建位置列表以消除 Master 带宽瓶颈；二是将沿最近网络拓扑直通转发的链式数据流水与持 `60` 秒租约的主块（Primary）序列化定序控制流解耦；三是提供不指定偏移的 `Record Append`，由主块检查 `64 MiB` 边界（不足则填充封口切新块）并指派统一偏移，若某从块失败则客户端重试由主块在更高偏移再次写入，借此达成至少一次原子追加，由上层读取库凭校验和与唯一编号跳过填充区并去重。后继系统 Colossus 进一步分片托管元数据并对冷块采用 Reed-Solomon 纠删码降本。

关于一致性哈希虚拟节点及 Dynamo 与强一致分片键值的取舍，一致性哈希把节点与键投射到闭合环顺时针路由，将 $N$ 节点集群单机扩缩容迁移比例压至 $O(1/N)$；虚拟节点令每台物理机分散注册上百令牌（偏好列表跳过同机令牌）以熨平冷热倾斜并分散故障恢复流量。Dynamo 走无主 AP 路线，常态用 $R + W > N$ 保证读写交集，故障时借宽松法定人数写往环上后续替补节点并记录提示移交，配合向量时钟保留并发兄弟版本及读修复与 Merkle 树反熵保障永远可写。强一致分片键值服务走 CP 路线，由 Raft 配置主服务维护单调配置纪元 `epoch` 与分片路由，每个分片独立运行 Raft；在线迁移时先在源组冻结旧纪元拒写，再向目标组幂等安装快照并切换新纪元，彻底根除双分片脑裂。

关于传统主从库写放大与 Aurora 存算分离容错，传统云上主从单体库单次更新会叠加重做日志、`16 KiB` 脏页检查点刷盘、防半页撕裂双写缓冲、Binlog 传输与备库全量重写及云块盘多副本五重流量。Aurora 践行“日志即数据库”，无状态计算主节点仅跨网下推带 LSN 的重做日志，省去整页刷盘与双写缓冲；底层跨 `3` 可用区设 `6` 副本，取写多数派 `4/6` 与读多数派 `3/6`（$4 + 3 > 6$），整座可用区（`2` 节点）断联仍可无中断写提交，`AZ + 1`（`3` 节点）损毁暂停写入时剩余 `3` 节点必与已提交 `4` 节点写集相交而保全零丢数据，存储层后台反熵补洞并按目标 LSN 异步物化页面，同时支撑多只读副本毫秒级零冗余共享底层存储。

## 参考来源

- 麻省理工学院 6.5840（原 6.824）《Distributed Systems》（2024 年春）第 3、11、14、18 讲，GFS 大规模文件存储、Frangipani 共享块文件系统、分片键值迁移、Dynamo 与 AWS Aurora
- Russel Sandberg 等，Design and Implementation of the Sun Network Filesystem，《USENIX Summer 1985》，无状态服务端与文件句柄缓存一致性
- Chandramohan A. Thekkath、Timothy Mann 与 Edward K. Lee，Frangipani, A Scalable Distributed File System，《SOSP 1997》（及 Edward K. Lee 等《Petal, Distributed Virtual Disks》，《ASPLOS 1996》），虚拟块池、分布式租约锁与私有日志恢复
- Sanjay Ghemawat、Howard Gobioff 与 Shun-Tak Leung，The Google File System，《SOSP 2003》，控制数据面分离、链式流水推送、主块租约与至少一次原子记录追加
- David Karger 等，Consistent Hashing and Random Trees，《STOC 1997》，一致性哈希环最小迁移界与虚拟节点负载均衡
- Giuseppe DeCandia、Werner Vogels 等，Dynamo, Amazon's Highly Available Key-Value Store，《SOSP 2007》，无主法定人数、宽松法定人数提示移交、向量时钟与 Merkle 树反熵
- Fay Chang 等，Bigtable, A Distributed Storage System for Structured Data，《OSDI 2006》，有序范围分片、共识元数据定位与动态分裂合并
- Alexandre Verbitski、Anurag Gupta 等，Amazon Aurora, Design Considerations for High Throughput Cloud-Native Relational Databases，《ACM SIGMOD 2017》，日志即数据库存算分离、跨三可用区 `4/6` 多数派与存储侧按 LSN 页面物化
