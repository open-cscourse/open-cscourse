# 对等系统与分布式操作系统

在第 4.3.3 节至第 4.3.8 节讨论的共识状态机、分片存储、批流处理与云平台中，系统均运行在受控机房内，依托高速全互联网络与主节点或在线多数派裁定全局顺序。一旦分布式系统跨出受控机房，或试图在系统软件层进一步抹平跨机编程边界，两类架构难题便随之显现。第一类来自无中心与弱连接的广域自治环境，在移动终端间歇性断网或百万台家庭主机高频动态上下线扰动（Churn）场景下，系统无法凑齐多数派或依赖中心目录，必须依靠局部随机配对收敛状态、以极小邻居表达成对数跳数路由，并激励自治节点主动贡献带宽。第二类来自跨机透明抽象的物理边界，应用程序能否像读写单机虚拟内存那样访问远端主机物理内存，内核能否将集群封装为单一系统映像，以及为何当代云底座最终转向进程级命名空间隔离配用户态集群编排，正是本小节探讨的核心系统问题。

本小节预先明确三点约定。第一，广域覆盖网中地位对称的自治主机称为“对等节点”（Peer），运行共享内存运行时或操作系统内核的计算机称为“CPU 主机”；第二，容量采用二进制精确单位（如 `4 KiB`、`256 KiB`），分布式哈希表标识符空间记作模 $2^m$ 整数环或 $m$ 位前缀树，并与第 4.3.2 节向量时钟及无冲突复制数据类型、第 4.3.6 节一致性哈希和 Merkle 树保持符号一致；第三，配套仓库 `code/p2p_dos.py` 提供反熵收敛、Bayou 冲突合并、Chord 指状表稳定化、Merkle 对账与 BitTorrent 畅通激励、惰性释放一致性孪生差异及 Plan 9 命名空间的教学示意实现，均可由 `code/test.py` 直接核验。全节按五步脉络递进展开，整体逻辑结构如下图所示。

![本小节的逻辑结构导图。承接第 4.1.9 节页保护、第 4.3.2 节最终一致与第 4.3.6 节一致性哈希，依次剖析弱连接反熵与 Bayou 乐观复制、结构化对等网与分布式哈希表、内容寻址与博弈激励分发及 CDN、克服页级伪共享的惰性释放一致性分布式共享内存，以及从内核级单一系统映像到 Plan 9 命名空间与容器编排的演进。](fig/roadmap.svg){width=94%}

第一部分将分析弱连接环境下的流行病传播与反熵协议，推导拉取与双向推拉在收敛尾部的二次平方加速效应，阐明 Bayou 双区写日志与应用级依赖检查合并过程，并界定 Merkle 树增量对账及两类无冲突复制数据类型的通道条件。

第二部分将对比非结构化洪泛覆盖网与结构化分布式哈希表，推导 Chord 如何用 $O(\log N)$ 指状表达成对数跳数查找并靠后台稳定化抵御节点扰动，再解析 Kademlia 对称异或度量、长寿节点优先 $k$ 桶与并行 $\alpha$ 查找机制。

第三部分将阐述密码学哈希内容寻址与有向无环 Merkle 图的自校验去重特性，拆解 BitTorrent 稀缺优先选块与一报还一报畅通激励博弈，并对比托管式内容分发网络的地理域名路由、任播接入与分层回源屏蔽架构。

第四部分将剖析页级软件分布式共享内存如何借内存管理单元页保护位拦截远程读写，揭示 `4 KiB` 页粒度引发的伪共享乒乓颠簸，推演惰性释放一致性孪生页与字节差异多写者合并流程，并衔接当代单边远程直接内存访问解聚内存池。

第五部分将对比网络操作系统与追求单一系统映像的分布式操作系统，审视 LOCUS、Amoeba 与 Sprite 抢占式进程迁移的残余依赖局限，剖析贝尔实验室 Plan 9 的 `9P` 文件协议与进程私有命名空间突破及其向现代容器与集群编排的演进。

读完本小节，读者应当能够推导反熵拉取尾部二次收敛原理，说明 Bayou 回滚重放与依赖检查合并机制并区分两类无冲突复制数据类型；能够手算 Chord 指状表跳点与稳定化步骤，解释 Kademlia 异或对称性与长寿优先 $k$ 桶的作用；能够阐明内容寻址自校验、BitTorrent 选块与畅通博弈及 CDN 回源屏蔽原理；能够分析页级伪共享成因并推演惰性释放一致性孪生差异合并；能够评述单一系统映像与进程迁移局限，说明 Plan 9 命名空间对操作系统容器的启发（正文末尾附有简明参考解答，供学完对照自检）。

## 弱连接复制与反熵

在跨地域无主集群与移动边缘网络中，节点频繁遭遇间歇断联与离线分区，无法依赖同步多数派维持一致。1987 年 Alan Demers 等借鉴传染病动力学提出流行病协议（Epidemic Protocols，亦称流言协议 Gossip Protocols）[^demers-bayou]，令各节点仅凭局部随机挑选同伴交换数据，在无中心协调下将更新扩散至全网。

[^demers-bayou]: 流行病谣言传播与反熵推拉收敛模型由 Alan Demers 等在《Epidemic Algorithms for Replicated Database Maintenance》（ACM PODC，1987 年）中奠定；弱连接乐观复制双区写日志与应用级合并由 Douglas B. Terry 等在《Managing Update Conflicts in Bayou, a Weakly Connected Replicated Storage System》（ACM SOSP，1995 年）中提出；CvRDT 与 CmRDT 形式化边界参见 Marc Shapiro 等《Conflict-Free Replicated Data Types》（SSS，2011 年）。

流行病协议分为谣言传播（Rumor Mongering）与反熵（Anti-Entropy）两层，与 Bayou 乐观复制的协同机理如下图所示。谣言传播用于新更新的快速轻量广播，刚获新数据的节点处于活跃态并随机向同伴推送；一旦发现对方早已持有该更新，便按概率 $1/k$ 停止传播。自适应冷却虽节省带宽，却会留下约 $e^{-k}$ 比例的孤立盲区（$k=3$ 时约 `4%`），因此必须由后台周期配对同步的反熵协议兜底以保证最终一致性活性。

![流行病传播与反熵推拉尾部收敛对比以及 Bayou 弱连接双区写日志机制图。左栏对比带冷却盲区的谣言传播与全覆盖周期反熵，揭示单纯推送在尾部的线性指数拖尾与拉取及双向推拉的二次平方坍缩优势；右栏展示 Bayou 已提交序号前缀与逻辑时钟暂定后缀双区写日志，以及离线并发预约经反熵回滚重放与依赖检查合并的收敛闭环。](fig/gossip_bayou.svg){width=94%}

设全网共 $N$ 台节点，第 $t$ 轮反熵开始时未感染节点占比为 $s_t$。在单纯推送（Push）模式下，$N(1 - s_t)$ 台已感染节点各自随机挑一目标外推，某未感染节点未被任何同伴命中的概率为 $(1 - 1/N)^{N(1-s_t)} \approx e^{-(1-s_t)}$，故 $s_{t+1}^{\text{push}} \approx s_t e^{-(1-s_t)}$。进入收尾期（$s_t \ll 1$）后，绝大多数推送白白撞上已感染同伴，退化为缓慢的线性指数衰减 $s_{t+1}^{\text{push}} \approx s_t / e$，清零长尾需 $O(\ln N)$ 轮。相比之下，拉取（Pull）模式令未感染节点主动随机询问同伴，仅当所挑同伴也未感染（概率 $s_t$）时才继续落空，故精确满足
$$s_{t+1}^{\text{pull}} = s_t^2$$
一旦 $s_t \le 1/2$，残余比例即按 $2^{-1} \to 2^{-2} \to 2^{-4} \to 2^{-16}$ 呈二次平方坍缩，尾部仅需 $O(\log \log N)$ 轮！工程中常取双向推拉（Push-Pull），单次握手兼具前期 $O(\log N)$ 指数起步与尾部 $O(\log \log N)$ 极速收尾。

面对移动设备离线数小时仍需持续读写的乐观复制（Optimistic Replication）场景，1995 年 Douglas Terry 等设计的 Bayou 系统将副本写日志划分为两区。前半段为已提交前缀（Committed Prefix），由指定的主提交副本（Primary-Commit Replica）按序赋予单调提交序列号 `CSN` 固化全局顺序；后半段为暂定后缀（Tentative Suffix），离线新写入按 `(逻辑时钟, 副本号)` 排在已提交项之后供本地即时读取。收到同伴反熵日志时，副本先回滚（Rollback）暂定状态，再按“先 `CSN`、后逻辑时间戳”确定性重放（Replay）。为避免盲目覆盖，每笔写操作自携依赖检查（Dependency Check）查询与合并过程（Merge Procedure），重放时若前置条件冲突，即刻运行合并过程生成退避更新。

此处选取 `256` 节点单源扩散与两台离线笔记本并发预约同一会议室作为示例。之所以选择这两个场景，是因为 `256` 节点足以拉开推送与推拉在长尾阶段的轮数差距，而离线同约同一时段恰好检验无多数派时的应用级冲突消解。如下列 `code/p2p_dos.py` 代码及 `code/test.py` 所示，第 `10` 轮时单纯推送仍残余 `12.1%` 未同步（全覆盖均值 `14.60` 轮），双向推拉已降至 $2.46 \times 10^{-23}$（均值 `7.55` 轮）；Alice 与 Bob 离线同约 `R101` 的 `14_00` 时段后，成对反熵即一致收敛为 Alice 占 `14_00`、Bob 退避至备选槽 `16_00`，随后经主副本固化 `CSN` 而零预约丢失。

```python
def anti_entropy_theory_trace(num_nodes, rounds, mode="push-pull"):
    """按均匀随机配对模型递推单源更新后各轮剩余未感染节点比例 s_t。"""
    s = 1.0 - 1.0 / num_nodes
    trace = [s]
    for _ in range(rounds):
        push_stay = (1.0 - 1.0 / num_nodes) ** (num_nodes * (1.0 - s))
        if mode == "push":
            s = s * push_stay
        elif mode == "pull":
            s = s * s
        elif mode == "push-pull":
            s = (s * s) * push_stay
        else:
            raise ValueError("未知反熵模式")
        trace.append(s)
    return trace
```

```python
    def rebuild_state(self):
        """回滚暂定视图，先按提交序号重放已提交日志，再按逻辑时间戳序重放暂定日志。"""
        self.calendar.clear()
        self.committed_log.sort(key=lambda e: e[0])
        self.tentative_log.sort(key=lambda e: (e[1][0], e[1][1]))
        for _, entry in self.committed_log:
            self._apply_entry(entry)
        if self.is_primary and self.tentative_log:
            for entry in self.tentative_log:
                csn = self.next_csn
                self.next_csn += 1
                self.committed_log.append((csn, entry))
                self._apply_entry(entry)
            self.tentative_log.clear()
        else:
            for entry in self.tentative_log:
                self._apply_entry(entry)
```

针对百万键中仅有 $d \ll K$ 处变动的静态库对账，第 4.3.6 节的 Merkle 哈希树自根向下仅展开失配分支，将比对开销压至 $O(d \log_2 K)$。而在数据结构冲突消解层，第 4.3.2 节的无冲突复制数据类型（CRDT）分为两条对偶路线，基于状态的收敛型 CvRDT 传输状态（或增量 Delta 状态），依托满足交换、结合与幂等三律的并半格算子直接在可丢包重复的反熵通道上收敛；基于操作的可交换 CmRDT 仅广播非幂等的紧凑更新指令（如加 `5`），故要求底层消息通道必须保障精确一次去重与因果顺序交付。

## 对等网络与分布式哈希表

当广域网内数百万台高频上下线的对等节点分散托管海量数据时，如何在无中心目录的前提下快速定位目标键，推动对等覆盖网（P2P Overlay）从非结构化洪泛演进至结构化分布式哈希表。早期 Napster 依赖中心目录索引而存在单点脆弱性；纯去中心化的 Gnutella 改用非结构化覆盖网（Unstructured Overlay），新节点与随机在线邻居建连成任意图（后期虽引入高带宽超级节点 Super-Peers 做局部索引汇聚），虽支持灵活的模糊关键词检索，却只能靠限制生存跳数 `TTL` 的泛洪广播（Flooding）或随机游走寻路，既酿成 $O(N)$ 报文风暴，又无法保证定能搜到 `TTL` 半径外的稀有冷门项。

2001 年兴起的分布式哈希表（Distributed Hash Table，简称 DHT）[^chord-kademlia] 确立了结构化覆盖网范式。不同于第 4.3.6 节机房内每台机器缓存全网 $O(N)$ 路由表以单跳直达的一致性哈希，广域 DHT 令每台节点仅维护 $O(\log N)$ 个按几何跨度分布的邻居，在高频扰动下以 $O(\log N)$ 跳确定性定位任意扁平键。

[^chord-kademlia]: Chord 指状表路由与环稳定化由 Ion Stoica、Robert Morris、David Karger、M. Frans Kaashoek 与 Hari Balakrishnan 在《Chord, A Scalable Peer-to-peer Lookup Service for Internet Applications》（ACM SIGCOMM，2001 年）中提出；Kademlia 异或度量与长寿 $k$ 桶体系由 Petar Maymounkov 与 David Mazières 在《Kademlia, A Peer-to-peer Information System Based on the XOR Metric》（IPTPS，2002 年）中确立。

Ion Stoica 等提出的 Chord 将节点与键哈希至模 $2^m$ 顺时针圆环，键 $k$ 归属顺时针首台存活节点 $\text{successor}(k)$，如后图左栏所示。节点 $n$ 维护长度为 $m$ 的指状表（Finger Table），第 $i$ 槽（$0 \le i < m$）记录跨出 $2^i$ 步处的后继 $\text{finger}[i] = \text{successor}((n + 2^i) \bmod 2^m)$。查找不在 `(n, n.successor]` 内的键 $k$ 时，节点自顶向下挑出严格位于 `(n, k)` 内的最远指状表跳点转发；因跨度按 $2$ 的幂倍增，每跳至少折半剩余顺时针环距，均匀分布下平均路由转发跳数仅为 $\frac{1}{2} \log_2 N$。应对并发上下线时，Chord 将负责正确性的单步后继链（配 $O(\log N)$ 长度后继列表防连环掉线）与负责加速的指状表解耦，新节点查出自身后继即可挂载，后台周期运行 `stabilize()` 向后继核验其前驱并借 `notify()` 闭合双向环，再由 `fix_fingers()` 异步刷新跳板。

![Chord 指状表倍增跳路由与环稳定化对比 Kademlia 异或前缀树与长寿优先 k 桶架构图。左栏在模 64 环上展示节点 4 的指状表与查键 54 经 4 到 38 再到 48 返回后继 56 的两跳路径及稳定化闭环；右栏展示 Kademlia 对称异或度量、前缀树拆桶、队首保留老节点的抗冲刷 k 桶与迭代并行查找。](fig/chord_kademlia.svg){width=94%}

此处选取 `6` 位空间（模 `64`）上的 `7` 节点 Chord 环 `{4, 14, 21, 32, 38, 48, 56}` 以及 `10` 位空间上的 `64` 节点动态入网环作为示例。之所以选择这一小一大两组环参数，是因为 `6` 位小环便于手算核验指状表与跨半环跳点，而 `64` 节点环能定量验证稳定化后的平均跳数与对数理论值的吻合度。小环上节点 `4` 的指状表为 `[14, 14, 14, 14, 21, 38]`，查键 `54` 时先经 `finger[5]` 跨半环跳至 `38`，再跳至 `48`，由 `48` 确认 `54` 落在 `(48, 56]` 内直接返回后继 `56`（共 `2` 跳路由转发）。如下列 `code/p2p_dos.py` 代码所示，`code/test.py` 在 `64` 节点动态入网稳定化后测得环链百分之百闭合，全环查询平均转发跳数为 `2.86` 跳（最大 `5` 跳），紧贴 $\frac{1}{2} \log_2 64 = 3.0$。

```python
    def closest_preceding_node(self, key, directory):
        """自最高跨度向下检索指状表，返回严格落在 (self, key) 内的最远存活跳点。"""
        for i in range(self.m_bits - 1, -1, -1):
            f_id = self.finger[i]
            if f_id in directory and in_strict_open(f_id, self.node_id, key):
                return directory[f_id]
        return directory[self.successor]

    def find_successor(self, key, directory):
        """沿指状表倍增缩距转发查询，定位键 key 的顺时针后继节点并统计路由转发跳数。"""
        curr = self
        hops = 0
        limit = len(directory) + 2
        while not in_half_open_right(key, curr.node_id, curr.successor):
            nxt = curr.closest_preceding_node(key, directory)
            if nxt.node_id == curr.node_id or hops > limit:
                break
            curr = nxt
            hops += 1
        return curr.successor, hops
```

```python
    def stabilize(self, directory):
        """后台周期核验后继的前驱指针，发现新插入节点时修正后继并发出反向通知。"""
        succ = directory[self.successor]
        x = succ.predecessor
        if x is not None and x in directory and in_strict_open(
            x, self.node_id, self.successor
        ):
            self.successor = x
            succ = directory[self.successor]
        self.finger[0] = self.successor
        succ.notify(self.node_id)
```

在 BitTorrent 主线 DHT、IPFS 与第 4.3.10 节以太坊节点发现层中广泛落地的 Kademlia（见前图右栏）进一步将 `160` 位标识符距离定义为按位异或 $d(x, y) = x \oplus y$。异或度量满足非负同一性、三角不等式（由按位恒等式 $x \oplus z = (x \oplus y) \oplus (y \oplus z) \le (x \oplus y) + (y \oplus z)$ 直接导出）、单向性（给定起点与非零距离至多对应唯一目标点）以及 Chord 单向环所欠缺的严格对称性 $d(x, y) = d(y, x)$，使节点能从任意入站业务报文中零额外探测开销地顺带刷新发送方路由。Kademlia 按异或最高位将二进制前缀树拆为最多 `160` 个容量上限为 $k$（常取 `20`）的 $k$ 桶（$k$-bucket），桶内按最近活跃时间排序，队首存放最早认识的老节点。桶满遇到新节点时先 `PING` 队首老节点，老节点存活则直接拒收新客；这顺应了 P2P 节点剩余在线时长服从重尾帕累托分布（已在线越久继续存活率越高）的规律，兼顾降抖动与抗女巫节点冲刷，配合每轮并发询问 $\alpha = 3$ 个最近节点的迭代并行查找规避了单点死节点超时。

## 对等存储与内容分发

定位数据归属后，大规模分发还须解决源站失联、恶意块投毒与带宽激励难题。传统基于位置的寻址绑定特定服务器路径，源站宕机即失效且无法从邻近对等方安全拉取。以 Git、星际文件系统（IPFS）和 BitTorrent 校验层为代表的内容寻址存储（Content-Addressed Storage，简称 CAS）[^bittorrent-ipfs] 对不可变数据块求取密码学哈希作为唯一内容标识符 `CID`，自底向上组织为有向无环 Merkle 图（Merkle DAG，见后图左栏）。凭借根 `CID`，客户端可从任意不可信节点多源拉块并逐块哈希自校验防篡改，跨版本相同子块自动共享物理存储去重，并通过在 Kademlia DHT 发布 `CID` 提供者记录实现位置与内容彻底解耦。

[^bittorrent-ipfs]: BitTorrent 稀缺优先与一报还一报博弈机制由 Bram Cohen 在《Incentives Build Robustness in BitTorrent》（P2PEcon，2003 年）中提出；内容寻址文件系统参见 Juan Benet《IPFS, Content Addressed, Versioned, P2P File System》（2014 年）；商业边缘分发架构参见 Erik Nygren 等《The Akamai Network》（ACM SIGOPS OSR，2010 年）。

![内容寻址 Merkle DAG、BitTorrent 博弈激励与托管式分层 CDN 架构图。左栏展示基于密码学哈希的内容标识自校验去重图，以及 BitTorrent 稀缺优先选块与一报还一报畅通激励闭环；右栏展示托管式 CDN 借地理域名解析与 BGP 任播就近接入城域边缘，并通过并发请求合并与二级回源护盾保护源站的体系。](fig/cas_bittorrent.svg){width=94%}

在万级下载者组成的 BitTorrent 机群（Swarm）中，文件切为 `256 KiB` 至 `4 MiB` 分片（Piece）。为避免初始做种者离线导致缺失块饿死，选块策略按三阶段推进，新入网空手节点用随机首块（Random-First）尽快拼成首个可交易分片，稳态期切换为稀缺优先（Rarest-First）优先拉取邻居中副本数最少的分片以最大化全群多样性，仅剩最后数块时进入收尾模式（Endgame）向全邻居广播请求并在首包到达后发 `CANCEL` 消除慢尾。为遏制只下不传的搭便车行为（Free-Riding），节点默认阻塞上传，每 `10` 秒按相连同伴向本机贡献的实测下载速率降序挑选前 `4` 名设为常规畅通（Unchoke）实施一报还一报（Tit-for-Tat）互惠上传；同时每 `30` 秒随机轮换 `1` 个乐观畅通（Optimistic Unchoke）槽位，既发掘潜在更快伙伴又扶持新入网节点获取首块。

此处选取 `64` 键单点变更的 Merkle 树对账以及 `6` 个邻居分片位图与上传速率集合作为示例。之所以选择该参数组合，是因为 `6` 层完全二叉哈希树能直观对比对数增量比对与全表扫描的开销，而含零上传者与新手的速率样本能完整覆盖 `4 + 1` 畅通规则。如下列 `code/p2p_dos.py` 代码及 `code/test.py` 所示，`64` 键改 `1` 键仅比对 `13` 次哈希（$1 + 2\log_2 64$）即捕获差异叶 `19`；`select_rarest_piece` 选中唯一单副本分片 `4`；`tit_for_tat_unchoke` 畅通前 `4` 名协作同伴与新手 `P_newcomer`，精准屏蔽零上传节点 `P_freerider`。

```python
def select_rarest_piece(local_have, peer_bitfields):
    """在本地缺失且邻居持有的分片集合中挑选全群副本数最少的稀缺分片。"""
    counts = {}
    for bf in peer_bitfields:
        for p in bf:
            if p not in local_have:
                counts[p] = counts.get(p, 0) + 1
    if not counts:
        return None
    return min(counts.items(), key=lambda item: (item[1], item[0]))[0]


def tit_for_tat_unchoke(upload_rates_from_peers, regular_slots=4, optimistic_peer=None):
    """按对端向本机贡献的下载速率降序畅通前 k 名互惠节点，并附带 1 个乐观畅通槽位。"""
    ranked = sorted(
        [(peer, rate) for peer, rate in upload_rates_from_peers.items() if rate > 0],
        key=lambda x: (-x[1], x[0]),
    )
    unchoked = [peer for peer, _ in ranked[:regular_slots]]
    if optimistic_peer is not None and optimistic_peer not in unchoked:
        unchoked.append(optimistic_peer)
    return unchoked
```

面对要求百毫秒首包服务等级协议的商业网页与低延迟点播，住宅对等节点的上行限速与冷门时段缺种使其难以胜任，主流流量由托管式内容分发网络（CDN，见前图右栏）承载。CDN 借助地理域名系统（GeoDNS）扩展客户端子网（ECS）调度或边界网关协议任播（BGP Anycast），将用户引流至最近的城域边缘接入点（Edge PoPs，命中率常超 `90%`）；突发热点未命中时边缘节点执行并发请求合并（Request Coalescing）仅发单笔回源，再经区域二级回源护盾（L2 Origin Shield）汇聚过滤，保护第 4.3.8 节中心源站免遭流量洪峰冲击。

## 分布式共享内存

与显式收发报文的远程调用不同，分布式共享内存（Distributed Shared Memory，简称 DSM）试图在物理内存隔离的多台 CPU 主机上模拟统一虚拟地址空间[^ivy-treadmarks]。1986 年 Kai Li 与 Paul Hudak 设计的 IVY 开创了页级软件 DSM，直接利用处理器内存管理单元（MMU）页访问权限位（第 4.1.9 节）在 `4 KiB` 虚拟页上运行“单写者多读者”写失效协议。读本地 `Invalid` 页触发缺页异常拉取整页并置双方为 `Read-Only`；写 `Read-Only` 页触发写保护陷入，跨网作废其余全部只读副本后方升为排他 `Read-Write`。

[^ivy-treadmarks]: 页级软件共享内存开创系统 IVY 由 Kai Li 与 Paul Hudak 在《Memory Coherence in Shared Virtual Memory Systems》（ACM TOCS，1989 年，初版 SOSP 1986 年）中提出；惰性释放一致性由 Pete Keleher、Alan L. Cox 与 Willy Zwaenepoel 在《Lazy Release Consistency for Software Distributed Shared Memory》（ISCA，1992 年）中奠定，多写者系统 TreadMarks 由 Cristiana Amza 等（OSDI，1996 年）实现；单边 RDMA 远程内存参见 Aleksandar Dragojević 等《FaRM》（USENIX NSDI，2014 年）。

IVY 虽严守顺序一致性，却因粒度从第 3.3.3 节硬件缓存行 `64 B` 放大 `64` 倍至 `4 KiB` 页而深陷伪共享（False Sharing）泥潭，如后图左栏所示。当节点 `0` 与节点 `1` 并发更新落入同一 `4 KiB` 页内互不相交的数组切片（如 `0..3` 与 `8..11`）时，整张 `4 KiB` 页面在微秒或毫秒级网络上来回作废抢夺，形成剧烈的跨网乒乓颠簸。

![页级软件 DSM 伪共享颠簸对比惰性释放一致性孪生差异合并及分布式操作系统演进图。左栏对比单写者整页乒乓与 TreadMarks 首写建孪生页、释放提字节差异、缺页按因果序合并的多写者机制；右栏对比网络操作系统与早期内核级单一系统映像局限，展示 Plan 9 统一 9P 文件协议与进程私有命名空间及其向现代容器与云编排的演进。](fig/dsm_ssi_plan9.svg){width=94%}

破解伪共享依靠一致性松绑与多写者协议双管齐下。Munin 系统率先引入释放一致性（Release Consistency，简称 RC），允许普通读写在临界区内本地缓冲，仅在同步释放点刷新全局可见性，但急切释放（Eager RC）在 `release()` 时向全网广播仍会产生大量无关失效报文。1992 年 Pete Keleher 等进一步提出惰性释放一致性（Lazy Release Consistency，简称 LRC），在 `release()` 释放锁时不发任何网络包，仅推迟到下一持锁者执行 `acquire()` 接过锁所有权时，才沿先行发生因果链单点附带轻量写通告（Write Notices，仅指明被改页面与向量时间区间）将受影响页标为失效。在此之上，Cristiana Amza 等在 TreadMarks 系统中引入孪生页与差异合并（Twin-and-Diff）多写者协议。各节点首次写共享页时在本地拷贝一份干净孪生页 `Twin` 并放开本地写保护，后续同步点前的所有写入均在本地零通信全速执行；释放同步时将脏页与 `Twin` 异或提取出实际改动偏移的紧凑差异记录 `Diff` 并销毁 `Twin`；下游节点缺页时按向量时钟因果序依次拉取并叠加多方 `Diff`，无损融合同页并发修改。

此处选取两台节点在同一张 `16` 字共享页的无交集偏移区间（`0..3` 与 `8..11`）各执行 `50` 次循环更新作为示例。之所以选择同页分离偏移循环写负载，是因为它精准复现了单写者整页乒乓，同时能检验孪生差异机制零循环内通信与无损合并的全过程。如下列 `code/p2p_dos.py` 代码及 `code/test.py` 所示，单写者顺序一致协议触发了 `100` 次整页跨网迁移，而 `LRCNode` 在 `50` 步循环内零网络通信，仅靠两次锁交接合并差异即同时保全两侧切片结果。受制于透明缺页掩盖的 $10^4$ 倍网络延迟悬崖与单机崩溃连带失效，传统以太网透明页级 DSM 未成主流，但其思想在当代第 4.2.5 节微秒级单边远程直接内存访问（RDMA）与 CXL 互连时代重获新生，演进为显式区分本地与远程指针亲和性的分区全局地址空间（PGAS，如 NVSHMEM）以及云机房单边直访解聚内存池（Disaggregated Memory，如 FaRM、LegoOS）。

```python
    def write_word(self, offset, value):
        """首次写共享页时拷贝干净孪生页解除写保护，后续同区间写入零网络开销原地执行。"""
        if not self.valid:
            self.fault_and_apply_diffs()
        if self.twin is None:
            self.twin = list(self.page)
        self.page[offset] = value

    def _flush_local_diff(self):
        """对比当前脏页与孪生页生成紧凑差异字典，销毁孪生页并推进本节点向量区间。"""
        if self.twin is None:
            return None
        diff = {
            i: cur for i, (old, cur) in enumerate(zip(self.twin, self.page)) if old != cur
        }
        self.twin = None
        if not diff:
            return None
        self.vc[self.node_id] += 1
        record = (self.node_id, tuple(self.vc), diff)
        self.diff_store.append(record)
        return record
```

## 分布式操作系统

将跨机透明思想推至内核层，系统软件分为暴露独立主机边界（如显式 `ssh`/`scp`）的网络操作系统（NOS）与力图把整座集群伪装为单台虚拟分时大型机、围绕访问、位置、迁移、复制、并发与故障六维透明目标呈现单一系统映像（Single-System Image，简称 SSI）的分布式操作系统（DOS，见前图右栏）[^plan9-dos]。二十世纪八十年代涌现出三套内核级 SSI 先驱，LOCUS 在内核内建位置透明复制文件树；Amoeba 结合第 4.1.14 节微内核与 `256` 位密码学访问权牌（Capability）统管共享处理器池；Sprite 支持抢占式透明进程迁移（Process Migration），在空闲邻居工作站主人归来时冻结客居进程并将脏页、描述符与信号上下文迁回主节点（Home Node），但也暴露出致命的残余依赖（Residual Dependencies），即迁走进程的进程号、信号与终端调用仍须跨网回调主节点，主节点一旦死机便连带崩溃，且内核新增子系统状态令迁移序列化极度脆弱。

[^plan9-dos]: 内核级透明系统参见 Gerald Popek 等《LOCUS》（ACM SOSP，1981 年）、John K. Ousterhout 等《The Sprite Network Operating System》（IEEE Computer，1988 年）与 Andrew S. Tanenbaum 等《Amoeba》（CACM，1990 年）；`9P` 协议与进程私有命名空间由 Rob Pike、Dave Presotto、Ken Thompson 等在《Plan 9 from Bell Labs》（Computing Systems，1995 年）中奠定；跨网透明性反思参见 Jim Waldo 等《A Note on Distributed Computing》（1994 年）。

贝尔实验室 Ken Thompson 与 Rob Pike 等设计的 Plan 9（1990 至 1995 年）摒弃了臃肿的跨机全局内核表，仅用两项正交极简原语把“万物皆文件”推向分布式极致。其一是全系统统一的 `9P` 文件协议，将磁盘、首创的合成进程目录 `/proc`、图形画布直至传输控制协议网络栈（读写 `/net/tcp/clone` 即建连而无需 `socket` 调用）一律导出为标准文件树；其二是进程级私有命名空间（Per-Process Namespaces），进程经 `rfork(RFNAMEG)` 写时克隆父命名空间后，无需特权即可用 `mount` 与 `bind`（支持替换或 `BEFORE`/`AFTER` 联合目录）将远端计算节点或外网网关的 `/proc`、`/net` 嫁接进自身私有视图。

此处选取父子进程通过命名空间克隆将远端 `9P` 网关协议栈与工具目录挂载至私有视图作为示例。之所以选择网络栈与工具目录双重绑定，是因为它直观展示了进程粒度重组跨机资源且零污染父进程环境的机制，如下列 `code/p2p_dos.py` 代码所示。

```python
    def bind(self, mount_point, provider_dict, mode="REPLACE"):
        """将本地或远端 9P 服务导出的合成文件树绑定到当前进程命名空间挂载点。"""
        cur = self.mounts.get(mount_point, [])
        if mode == "REPLACE" or not cur:
            self.mounts[mount_point] = [provider_dict]
        elif mode == "BEFORE":
            self.mounts[mount_point] = [provider_dict] + cur
        elif mode == "AFTER":
            self.mounts[mount_point] = cur + [provider_dict]
        else:
            raise ValueError("不支持的绑定模式")

    def rfork_nameg(self):
        """模拟 rfork(RFNAMEG) 写时复制克隆父进程命名空间，后续绑定互不干扰。"""
        return Plan9Namespace(self.mounts)
```

内核级单体 SSI 最终让位于第 4.3.8 节用户态集群编排（Borg、Kubernetes），源于三条工程铁律，一是 Jim Waldo 指出的局部丢包与独立死机物理差异不可靠内核透明抹平，二是活跃裸进程热迁移远不如无状态容器异地重启稳健，三是万台节点必须保持独立单机内核作故障隔离舱壁。与此同时，Plan 9 首创的 `/proc` 合成目录、启发 `clone()` 的 `rfork` 原语与进程私有挂载命名空间被直接合入 Linux 内核演化为 `CLONE_NEWNS`、`CLONE_NEWNET` 等命名空间隔离族（`9P` 协议本身亦持续服役于 `virtio-9p` 与跨系统目录直通），铸就了第 4.1.13 节现代操作系统容器的内核基石。下表汇总了五类架构的演进坐标；当开放对等网络混入蓄意伪造报文的恶意节点时，如何达成无中心信任根共识，将在第 4.3.10 节“拜占庭容错与区块链”深入展开。

| 架构领域与代表系统 | 核心定位或同步机制 | 一致性、复杂度或透明性契约 | 工程痛点化解与现代演进归宿 |
|---|---|---|---|
| 弱连接反熵与 `Bayou` | 双向推拉流言配双区写日志与依赖合并 | 尾部 $O(\log \log N)$ 二次收敛；最终一致 | 免多数派在线门槛；演化为 `Merkle` 对账与 `CRDT` |
| 结构化 DHT（`Chord`、`Kademlia`） | 倍增指状表稳定化；对称异或与长寿 $k$ 桶 | $O(\log N)$ 邻居达成 $O(\log N)$ 跳确定性定位 | 克服泛洪风暴与女巫冲刷；支撑 `IPFS` 与区块链发现 |
| 内容寻址与对等/边缘分发 | `Merkle DAG` 自校验；稀缺优先与 `4+1` 畅通 | 端到端防篡改去重；互惠均衡抗搭便车 | 自扩展机群带宽；商业低延迟配 `CDN` 任播与回源护盾 |
| 软件共享内存（`IVY`、`TreadMarks`） | 缺页拦截；惰性释放一致性配孪生页与差异 | 同步点释放一致性；支持同页多写者并发 | 根除 `4 KiB` 伪共享乒乓；演进为 `PGAS` 与 `RDMA` 解聚内存 |
| 分布式内核与 `Plan 9` | `Sprite` 进程迁移；`9P` 协议与 `rfork` 私有空间 | 进程粒度按需拼装跨机文件、网络与计算视图 | 规避单体 SSI 局部故障陷阱；孕育 `Linux` 容器配云编排 |

## 本节核心问题参考解答

关于反熵推拉尾部收敛、Bayou 冲突合并及两类 CRDT 通道边界。收尾阶段 $s_t \ll 1$ 时，单纯推送大概率撞上已感染同伴而呈 $s_{t+1} \approx s_t / e$ 线性指数拖尾（需 $O(\ln N)$ 轮）；拉取与双向推拉让未感染者主动向高概率已感染源索取，达成 $s_{t+1} = s_t^2$ 二次平方坍缩，仅需 $O(\log \log N)$ 轮。Bayou 区分主节点赋 `CSN` 的已提交前缀与按逻辑时钟排序的暂定后缀，反熵时回滚并确定性重放，遇依赖检查失配即调用合并过程退避。CvRDT 靠交换、结合与幂等并半格算子容忍丢包重复反熵通道；CmRDT 广播非幂等紧凑操作，必须依赖精确一次去重且因果保序的可靠通道。

关于 Chord 指状表稳定化及 Kademlia 异或与长寿 $k$ 桶优势。Chord 用 $\text{finger}[i] = \text{successor}((n+2^i) \bmod 2^m)$ 每次跳往 `(n, k)` 内最远跳点折半环距，以 $O(\log N)$ 邻居达成期望 $\frac{1}{2}\log_2 N$ 跳查找，并借后台 `stabilize()` 与 `notify()` 异步修复后继环链。Kademlia 用对称异或距离 $d(x, y) = x \oplus y$ 从任意入站请求顺带学习路由；$k$ 桶满时优先探活保留队首长寿老节点，契合帕累托在线时长分布以抗扰动与女巫冲刷，配合 $\alpha$ 路并行查找消除死节点超时。

关于内容寻址、BitTorrent 博弈激励与 CDN 回源屏蔽。内容寻址以块密码学哈希 `CID` 组织 Merkle DAG，实现不可信多源拉取自校验、跨版本去重与位置解耦。BitTorrent 用随机首块速获筹码、稀缺优先防止初种离线末块饿死、收尾模式消解慢尾；每 `10` 秒畅通回传速率前 `4` 名惩罚搭便车者，每 `30` 秒轮换 `1` 乐观畅通槽发掘快邻并助新手起步。商业 CDN 靠 GeoDNS/ECS 与 BGP 任播就近接入城域边缘，借未命中并发请求合并与二级回源护盾保护源站。

关于页级 DSM 伪共享成因与惰性释放一致性孪生差异合并。页级软件 DSM 将一致性粒度从 `64 B` 缓存行放大至 `4 KiB` 虚拟页，同页无交集并发写会引发整页跨网乒乓颠簸。TreadMarks LRC 仅在下一持锁者 `acquire` 时单点传写通告，并让并发写者首写拷贝干净孪生页 `Twin` 原地零通信修改，释放同步时与 `Twin` 异或提取紧凑字节差异 `Diff`，缺页时按向量因果序叠加多方 `Diff` 无损合并，当代演化为 PGAS 与单边 RDMA 解聚内存池。

关于单一系统映像与进程迁移局限以及 Plan 9 对容器的启发。内核级强透明 SSI 掩盖了网络局部故障与延迟悬崖，Sprite 抢占式进程迁移则受困于主节点残余依赖与内核状态耦合。Plan 9 改用统一 `9P` 文件协议导出 `/proc` 与 `/net` 等一切资源，配合 `rfork(RFNAMEG)` 与 `bind/mount` 构造进程级私有命名空间。现代云计算保持单机独立 Linux 内核作故障舱壁并交由 Kubernetes 用户态编排，而在单机内核层直接继承 Plan 9 私有命名空间铸就了现代容器技术。

## 参考来源

- Alan Demers 等，Epidemic Algorithms for Replicated Database Maintenance，《ACM PODC 1987》，流行病谣言传播冷却残余界与反熵推拉二次尾部收敛
- Douglas B. Terry 等，Managing Update Conflicts in Bayou, a Weakly Connected Replicated Storage System，《ACM SOSP 1995》，弱连接双区写日志与依赖检查合并过程
- Ion Stoica、Robert Morris、David Karger、M. Frans Kaashoek 与 Hari Balakrishnan，Chord, A Scalable Peer-to-peer Lookup Service for Internet Applications，《ACM SIGCOMM 2001》，指状表倍增跳路由与后台环稳定化
- Petar Maymounkov 与 David Mazières，Kademlia, A Peer-to-peer Information System Based on the XOR Metric，《IPTPS 2002》，对称异或度量、长寿优先 $k$ 桶与迭代并行查找
- Bram Cohen，Incentives Build Robustness in BitTorrent，《P2PEcon 2003》（及 Juan Benet《IPFS》，2014 年），内容寻址有向图、稀缺优先选块与一报还一报畅通博弈
- Kai Li 与 Paul Hudak，Memory Coherence in Shared Virtual Memory Systems，《ACM TOCS 1989》（及 Pete Keleher 等《ISCA 1992》；Cristiana Amza 等《TreadMarks》，《OSDI 1996》），页级缺页伪共享、惰性释放一致性与孪生页差异合并
- Rob Pike、Dave Presotto、Ken Thompson 等，Plan 9 from Bell Labs，《Computing Systems 1995》（及 John K. Ousterhout 等《Sprite》，1988 年；Jim Waldo 等《A Note on Distributed Computing》，1994 年），进程迁移残余依赖、`9P` 文件协议与进程私有命名空间
