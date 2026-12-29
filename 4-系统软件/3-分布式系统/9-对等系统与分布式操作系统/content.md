# 对等系统与分布式操作系统

当新版操作系统镜像或数十吉字节的开源大模型权重发布时，若全球一百万台主机同时向中心服务器拉取数据，传统客户端-服务器（client-server，简称 C/S，由固定中心节点响应全部终端请求的主从架构）模式会立刻触及源站出口带宽极限。设文件体积为 4 GiB，中心源站配备 100 Gb/s（即 12.5 GB/s）骨干网出口，即便链路满载且零重传损耗，向一百万台终端推送总计约 4 PiB 载荷也需连续传输逾 95 小时，单机分摊吞吐跌至 100 kb/s。主从架构中每个新增客户端都是纯消耗者，服务端出口容量 $C_s$ 被并发规模 $N$ 摊薄为 $C_s / N$。对等网络（peer-to-peer network，简称 P2P，自治主机地位对称、既消费服务又向同伴提供资源的去中心化网络）扭转了这一供需关系。只要令每台下载终端在获取首个分块后立即充当供血节点向同伴上传，即便单台家用主机上行贡献速率 $u$ 仅为 20 Mb/s，一百万台对等节点汇聚的总供给容量 $C_s + N u$ 也能达到 20 Tb/s，相当于源站出口的 200 倍，使整体分发耗时随规模呈对数级收敛。

![中心化客户端-服务器架构受限于源站固定出口带宽而随并发规模降速，对等网络令每个下载节点同步上传已有分块从而使全网总服务容量随参与节点数线性自扩展。](fig/p2p_scale.svg){width=88%}

一旦分布式系统走出受控机房的高速全互联网络与在线多数派仲裁环境，跨入百万台自治主机高频动态上下线扰动（churn，节点频繁加入与意外退出的拓扑剧烈变化现象）的广域开放网络，两类深层系统挑战便浮出水面。在广域协作侧，弱连接节点须在凑不齐多数派时靠局部随机配对收敛状态，在无中心目录时仅凭对数级邻居定位任意数据键，并在不可信环境中校验分块、激励上行供血及穿透内网网关。在集群内核侧，研究者曾试图借分布式共享内存与单一系统映像分布式操作系统透明抹平跨机边界；审视这些强透明抽象在延迟悬崖与局部故障前的碰壁过程，能清晰揭示系统软件转向进程私有命名空间配集群资源内核的演进逻辑。

## 弱连接流言反熵与乐观复制

在跨地域无主集群与移动边缘网络中，终端频繁遭遇间歇断网与数小时离线分区，无法依赖同步多数派仲裁。1987 年 Alan Demers 等借鉴传染病动力学提出流行病协议（epidemic protocol，亦称流言协议 gossip protocol，节点周期性随机挑选同伴交换数据以将更新扩散至全网的无中心机制）[^439-demers-bayou]，无需全局拓扑即可实现状态传播。

[^439-demers-bayou]: 流行病谣言传播与反熵推拉收敛模型由 Alan Demers 等在《Epidemic Algorithms for Replicated Database Maintenance》（ACM PODC，1987 年）中奠定；弱连接双区写日志与依赖合并由 Douglas B. Terry 等在《Managing Update Conflicts in Bayou, a Weakly Connected Replicated Storage System》（ACM SOSP，1995 年）中提出；CRDT 形式化边界参见 Marc Shapiro 等《Conflict-Free Replicated Data Types》（SSS，2011 年）。

流行病协议分为谣言传播（rumor mongering，仅对新近活跃更新做轻量随机广播的快速扩散层）与反熵（anti-entropy，后台周期随机配对并比对副本状态以消除残余差异的兜底层）。谣言传播中，刚获新数据的活跃节点随机向同伴推送，一旦发现对方已持有该更新，便按概率 $1/k$ 冷却停传。自适应冷却虽节省带宽，却会留下约 $e^{-k}$ 比例的未感染盲区（$k = 3$ 时约 5%），必须由后台周期反熵兜底以确保最终百分之百收敛。

反熵的同步方向决定了尾部收敛速度。设全网共 $N$ 台节点，第 $t$ 轮开始时未感染节点占比为 $s_t$。在单纯推送（push）模式下，$N(1 - s_t)$ 台已感染节点各自随机挑一台目标外推，某特定未感染节点未被任何同伴选中的概率为 $(1 - 1/N)^{N(1-s_t)} \approx e^{-(1-s_t)}$，故 $s_{t+1}^{\text{push}} \approx s_t e^{-(1-s_t)}$。进入收尾期（$s_t \ll 1$）后，绝大多数推送徒劳撞上已感染同伴，退化为线性指数衰减 $s_{t+1}^{\text{push}} \approx s_t / e$，清零长尾需 $O(\ln N)$ 轮。相比之下，拉取（pull）模式令未感染节点主动随机询问同伴，仅当所挑同伴也未感染（概率 $s_t$）时才落空，故精确满足：
$$s_{t+1}^{\text{pull}} = s_t^2$$
一旦 $s_t \le 1/2$，残余比例便按 $2^{-1} \to 2^{-2} \to 2^{-4} \to 2^{-16}$ 呈二次平方坍缩，收尾仅需 $O(\log \log N)$ 轮。工程实践普遍采用双向推拉（push-pull）握手，兼具前期指数起步与尾部平方坍缩优势。

![流言反熵在收尾期借拉取与双向推拉达成未感染比例的平方坍缩，Bayou 则以双区写日志配依赖检查合并过程消解离线并发写入冲突。](fig/gossip_bayou.svg){width=88%}

面对移动终端离线期间仍需读写的场景，1995 年 Douglas Terry 等在 Bayou 系统中创立了乐观复制（optimistic replication，允许副本断网时先行接受本地更新、事后异步交换日志并消解冲突的复制范式）。Bayou 将副本写日志划分为两段：前半段为已提交前缀（committed prefix），由主提交副本（primary-commit replica）按序赋予单调递增的提交序列号（commit sequence number，简称 CSN）固化全局顺序；后半段为暂定后缀（tentative suffix），离线新写入按逻辑时钟与副本号全序排在已提交项之后供本地即时读取。成对反熵时，副本先回滚暂定状态，再按“先提交序列号、后逻辑时间戳”确定性重放。每笔写操作自携依赖检查（dependency check，核验前置条件是否成立的查询）与合并过程（merge procedure，冲突时计算退避写入的应用逻辑），防止并发更新盲目覆盖。

在 256 节点单源扩散实验中，第 10 轮单纯推送仍残余 12.1% 节点未同步（全覆盖均值 14.60 轮），双向推拉残余率已降至 $2.46 \times 10^{-23}$（均值 7.55 轮）。当离线笔记本 Alice 与 Bob 并发预约会议室 R101 的 14:00 时段（备选分别为 15:00 与 16:00）时，两机成对反熵重放即确定性地令 Alice 占用 14:00、令依赖检查失配的 Bob 自动退避至 16:00，随后经主副本固化提交序列号而零预约丢失。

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

针对总键数 $K$ 中仅有 $d \ll K$ 处变动的静态库对账，第 4.3.6 节的默克尔哈希树（Merkle tree）自根向下仅展开哈希失配分支，将比对开销压至 $O(d \log_2 K)$（64 键改 1 键仅需 13 次哈希比对）。在数据结构冲突消解层，第 4.3.2 节的无冲突复制数据类型（conflict-free replicated data type，简称 CRDT）分为两脉：基于状态的收敛型无冲突复制数据类型（state-based convergent replicated data type，简称 CvRDT）依托满足交换、结合与幂等三律的并半格算子，可直接在丢包重复的反熵通道上收敛；基于操作的可交换无冲突复制数据类型（operation-based commutative replicated data type，简称 CmRDT）广播非幂等的紧凑指令，要求底层通道必须提供精确一次去重与因果顺序交付。

## 结构化分布式哈希表与异或路由

在数百万台自治主机间定位目标数据推动了对等覆盖网的演进。早期 Napster 依赖中心目录索引而存在单点脆弱性；纯去中心化的 Gnutella 改用非结构化覆盖网（unstructured overlay，节点随机建连而不按标识符约束拓扑的网络），虽支持模糊关键词搜索，却只能靠附加生存跳数（time to live，简称 TTL，限制最大转发跳数的计数器）的泛洪广播寻路，既激起 $O(N)$ 冗余报文风暴，又无法触达生存跳数半径外的稀有冷门资源。

2001 年兴起的分布式哈希表（distributed hash table，简称 DHT，按确定性数学映射切分扁平键空间并靠局部几何邻居实现高效路由的结构化覆盖网）[^439-chord-kademlia] 破解了这一难题。不同于机房内缓存全网 $O(N)$ 路由表实现单跳直达的一致性哈希，广域分布式哈希表令每台节点仅维护 $O(\log N)$ 个指数跨度邻居，在持续节点扰动下以 $O(\log N)$ 跳确定性定位任意键。

[^439-chord-kademlia]: Chord 指状表与环稳定化由 Ion Stoica 等在《Chord: A Scalable Peer-to-peer Lookup Service for Internet Applications》（ACM SIGCOMM，2001 年）中提出；Kademlia 异或度量与长寿路由桶由 Petar Maymounkov 与 David Mazières 在《Kademlia: A Peer-to-peer Information System Based on the XOR Metric》（IPTPS，2002 年）中确立。

Chord 将节点与键统一哈希至模 $2^m$ 顺时针整数圆环，键 $k$ 归属顺时针首台存活节点 $\text{successor}(k)$。节点 $n$ 维护长度为 $m$ 的指状路由表（finger table），第 $i$ 槽（$0 \le i < m$）记录跨出 $2^i$ 步处的后继 $\text{finger}[i] = \text{successor}((n + 2^i) \bmod 2^m)$。查找未落在紧邻区间 $(n, n.\text{successor}]$ 内的键 $k$ 时，节点自最高跨度向下挑出严格位于顺时针开区间 $(n, k)$ 内的最远存活跳点转发。因跨度按 2 的幂倍增，每跳至少折半剩余环距，期望转发跳数仅为 $\frac{1}{2} \log_2 N$。

![非结构化覆盖网依赖限跳泛洪广播易引发报文风暴与远端盲区，结构化 Chord 环利用倍增跨度指状路由表将寻址收敛至对数跳数。](fig/flooding_vs_chord.svg){width=88%}

为抵御并发上下线扰动，Chord 将保障正确性的单步后继链（配 $O(\log N)$ 后继列表防相邻连环掉线）与负责加速的指状表解耦：新节点查出自身后继即可入环，后台周期运行 `stabilize()` 核验后继的前驱指针并借 `notify()` 闭合双向环链，再由 `fix_fingers()` 异步刷新倍增跳板。在模 64 环的 7 节点集合 4、14、21、32、38、48、56 上，节点 4 的指状表依次指向 14、14、14、14、21、38，查键 54 时跨半环跳至 38 再跳至 48，由 48 直接返回后继 56（仅 2 跳）；在 10 位空间 64 节点动态入网稳定化实验中，环链百分之百闭合，全环查询平均 2.86 跳（最大 5 跳），紧贴理论值 $\frac{1}{2} \log_2 64 = 3.0$。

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

在 BitTorrent 主线网络、星际文件系统与以太坊节点发现层广泛部署的 Kademlia 将 160 位标识符距离定义为按位异或（exclusive OR，简称 XOR）整数值 $d(x, y) = x \oplus y$。异或度量兼具四项关键几何性质：其一是非负同一性，仅当 $x = y$ 时距离为零；其二是三角不等式，由按位恒等式 $x \oplus z = (x \oplus y) \oplus (y \oplus z) \le (x \oplus y) + (y \oplus z)$ 直接保证，使沿短距离多跳逼近不会绕远；其三是单向唯一性，从任意起点 $x$ 出发给定非零距离 $\Delta$，全空间仅存在唯一目标点 $y = x \oplus \Delta$，从而保证不同查询路径在接近同一目标键时必然汇聚到同一批候选节点上，便于沿途做热点缓存；其四是 Chord 顺时针单向环距所欠缺的严格对称性 $d(x, y) = d(y, x)$。在单向环上，节点 A 顺时针紧邻节点 B 意味着节点 B 必须绕环近一整圈才能抵达节点 A，入站请求的发送方对接收方的指状表几乎毫无价值；而在对称异或空间中，任何发来查询或响应报文的远端节点与本机距离完全对等，接收方无需额外发送心跳探测包即可从正常业务报文中顺带刷新对应区间的路由状态。

![Kademlia 按异或距离前缀树切分路由桶并在桶满时优先保留长寿老节点，结合多路并发迭代询问规避死节点超时。](fig/kademlia_xor.svg){width=88%}

Kademlia 将 160 位标识符视为满二叉树叶节点，两节点共享的高位前缀越长，异或最高有效位越低、几何距离越近。每个节点以自身为视点将全树由远及近拆为最多 160 个容量上限为 $k$（工程常取 20）的 $k$ 桶：涵盖半个地址空间的异或远邻子树合并放入单个桶内，越靠近本机的近邻子树则拆分得越精细，确保节点对周围紧邻区域拥有最完整的拓扑视野。桶内节点按最近通信活跃时序排列，队首保留最早认识的老节点，队尾存放新近活跃节点。桶满遇到新节点报文时，系统绝不按照传统缓存那样淘汰老条目，而是先向队首老节点发送探活报文，只要老节点在线响应便将其移至队尾并直接拒收新客。这一策略深刻契合了广域对等网测量揭示的重尾帕累托存活分布：一台家庭主机已连续在线的时长越久，它在未来一小时继续存活的条件概率就远高于刚上线的新节点。优先保留长寿老节点既大幅压低了路由表抖动，又阻止了攻击者短期内伪造海量女巫新身份冲刷篡改诚实节点的路由桶。在此基础上，查找过程采用发起方主导的迭代并发渐近查询：每轮从本地已知最近候选中挑出 $\alpha = 3$ 个节点并发发送查询报文，只要任一存活节点率先返回异或更近的邻居列表便可立即推进下一轮询问，彻底规避了递归转发链路上单台死节点离线造成的数秒钟超时阻塞。

## 内容寻址分发、博弈激励与内网穿透

查出持有资源的节点后，广域内容分发还须克服恶意脏块投毒、自私节点只下不传以及家庭内网网关阻断入站连接三道障碍。传统位置寻址绑定特定服务器路径，源站宕机即失效且无法校验第三方镜像。以 Git、星际文件系统（InterPlanetary File System，简称 IPFS）与 BitTorrent 校验层为代表的内容寻址存储（content-addressed storage，简称 CAS，直接以数据块密码学哈希摘要作为唯一检索键的存储体系）[^439-bittorrent-ipfs] 对不可变数据块求哈希生成内容标识符（content identifier，简称 CID），逐层向上组织为有向无环默克尔图（Merkle directed acyclic graph，简称 Merkle DAG）。客户端凭可信根标识符即可从任意陌生节点多源拉块并原地哈希自校验防投毒，跨版本相同子块自动共享物理存储去重，并在分布式哈希表发布提供者记录实现内容与位置解耦。

[^439-bittorrent-ipfs]: BitTorrent 稀缺优先与互惠博弈由 Bram Cohen 在《Incentives Build Robustness in BitTorrent》（P2PEcon，2003 年）中提出；内容寻址文件系统参见 Juan Benet《IPFS》（2014 年）；内网穿透参见 RFC 5389（STUN）、RFC 5766（TURN）与 RFC 8445（ICE）；边缘分发参见 Erik Nygren 等《The Akamai Network》（ACM SIGOPS OSR，2010 年）。

在万级下载者组成的 BitTorrent 机群中，文件被切为 256 KiB 至 4 MiB 分片。选块状态机分三阶段推进：空手新节点先用随机首块策略速获首个可交易筹码；稳态期切换为最稀缺优先（rarest-first），优先请求相连邻居中副本数最少的分片，防止初始做种者离线导致末块饿死；仅剩最后数块时进入收尾模式向全邻居并发请求，首块到达即发取消报文消除慢尾。为遏制只下不传的搭便车行为（free-riding），节点默认阻塞上传，每 10 秒按相连同伴向本机贡献的实测下载速率降序挑选前 4 名设为常规畅通实施一报还一报（tit-for-tat）互惠供血；每 30 秒额外随机轮换 1 个乐观畅通槽位，既发掘潜在高速伙伴又扶持新入网节点获取首块。下列实现中，`select_rarest_piece` 在多邻居位图中精准挑出单副本孤本分片 4，`tit_for_tat_unchoke` 畅通前 4 名积极贡献者与新手节点并屏蔽零上传搭便车节点。

![BitTorrent 通过密码学哈希校验保障多源分片完整性，结合最稀缺优先选块与一报还一报畅通博弈维持机群自供血均衡。](fig/bittorrent_game.svg){width=88%}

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

在链路建立层，绝大多数家庭与移动终端位于网络地址转换（network address translation，简称 NAT，将私有内网端点动态重写为运营商公网地址与端口并默认丢弃未知外部入站报文的网关机制）之后。由于两侧网关的状态防火墙只放行内网主机主动外发会话所对应的响应包，两台内网对等主机若直接向对方发起连接请求都会在对方网关边界处碰壁。工程上依靠交互式连接建立框架（Interactive Connectivity Establishment，简称 ICE，统筹收集本地网卡地址、公网反射地址与中继地址并按延迟优先级并发探活以选出最优通路的协商标准），协同会话穿透实用工具（Session Traversal Utilities for NAT，简称 STUN，部署于公网、将客户端探测包经网关改写后的公网源地址与端口原样回告给内网终端的轻量反射服务）与中继穿透工具（Traversal Using Relays around NAT，简称 TURN，在直连打洞失败时由公网服务器双向代转有效载荷的保底中继协议）完成端到端建连。

打洞能否建立零中转直连，取决于两侧网关的端口分配行为。对于常见的圆锥型映射网关，同一个内网套接字无论发往哪台外部主机，网关都为其复用同一个固定的公网映射端口：两侧节点先向公网 STUN 服务探明各自的公网映射端点，经信令通道借 ICE 互换候选列表后，在同一时刻主动向对方的公网映射端点连续发送用户数据报协议（UDP）打洞包。节点 A 发出的首个探测包即便在抵达网关 B 时因对方状态表尚未就绪而被丢弃，也已经在本地网关 A 的连接追踪表里登记了“允许对端公网端点回包入境”的放行针孔；紧接着节点 B 发往网关 A 公网端口的探测包便被网关 A 当作合法响应包顺利放行入境，反向路径同理打通，一条绕开任何中心服务器的端到端高速直连通道由此确立。反之，若两侧均处在企业防火墙或蜂窝移动网常见的对称型映射网关之下，同一内网套接字每访问一个新的外部目标地址和端口，网关都会随机分配一个全新的公网源端口，致使节点向 STUN 服务器测得的公网端口号在发往对等同伴时不再成立；此时端口预测失效，ICE 连通性检查便自动平滑回退至 TURN 公网中继转发以兜底保障可达性。对于要求百毫秒内首包响应的商业网页加速与直播点播，家庭节点上行带宽抖动、冷门时段缺种与对称网关中继开销使其难以独立兑现严苛的服务等级协议，工业界遂结合托管式内容分发网络（content delivery network，简称 CDN），前端借地理域名系统（geographic Domain Name System，简称 GeoDNS）客户端子网调度或边界网关协议任播（Border Gateway Protocol anycast，简称 BGP Anycast）将请求就近引流至缓存命中率逾 90% 的城域边缘节点，突发热点未命中时通过边缘并发请求合并仅向上游发出单笔回源，再经区域二级回源护盾汇聚过滤，与客户端对等分发形成优势互补。

![内网对等节点借助 STUN 探测与 ICE 协同并发发包穿透圆锥型网关状态表建立直连，并在双侧对称映射场景下回退至 TURN 中继转发。](fig/nat_traversal.svg){width=88%}

## 分布式共享内存与惰性释放一致性

转向高速互联机房内部，分布式共享内存（distributed shared memory，简称 DSM，在无物理共享主存的多台独立主机上借虚拟内存陷阱模拟统一全局地址空间的运行时抽象）[^439-ivy-treadmarks] 曾试图让多线程共享内存程序无需改写即可跨机运行。1986 年 Kai Li 与 Paul Hudak 设计的 IVY 利用处理器内存管理单元（memory management unit，简称 MMU）页保护位，在 4 KiB 虚拟页上运行“单写者、多读者”写失效协议：读本地失效页触发缺页拉取整页并置双方为只读；写只读页触发写保护陷入，跨网作废其余全部只读副本后方升为排他读写。

[^439-ivy-treadmarks]: 页级软件共享内存系统 IVY 由 Kai Li 与 Paul Hudak 在《Memory Coherence in Shared Virtual Memory Systems》（ACM TOCS，1989 年）中提出；惰性释放一致性由 Pete Keleher 等在《Lazy Release Consistency for Software Distributed Shared Memory》（ISCA，1992 年）中奠定，孪生页差异合并系统 TreadMarks 由 Cristiana Amza 等（USENIX OSDI，1996 年）实现；单边 RDMA 远程内存参见《FaRM》（USENIX NSDI，2014 年）。

IVY 虽严守顺序一致性，却因一致性粒度从 64 B 硬件缓存行放大 64 倍至 4 KiB 虚拟页而深陷伪共享（false sharing，不同节点并发读写逻辑无交集但同处一页的变量导致整页跨网反复作废抢夺的颠簸现象）。当节点 0 与节点 1 循环更新同一 4 KiB 页内互不相交的偏移区间 0..3 与 8..11 时，单写者协议在 50 轮交替更新中会触发 100 次整页跨网乒乓传输。

化解页级伪共享依靠释放一致性（release consistency，简称 RC，把普通内存读写与同步锁操作区分开来、仅要求共享修改在锁释放并被下一持锁者获取后对外可见的弱内存模型）的演进与同页多写者合并。早期急切释放协议在解锁瞬间向全网所有缓存该页的节点广播失效或更新，仍会打扰当前无需访问该数据的旁观主机。1992 年 Pete Keleher 等提出惰性释放一致性（lazy release consistency，简称 LRC），规定线程执行 `release()` 释放锁时不发送任何网络报文，把每个节点的执行历史按同步操作切分为连续的逻辑时间区间，仅推迟到下一持锁者执行 `acquire_from()` 接过锁所有权时，才沿先行发生因果链单点捎带该持锁者尚未见过的轻量写通告（仅记录被改页面编号与向量时钟标签），将本地对应虚拟页标记为失效。1996 年 Cristiana Amza 等在 TreadMarks 系统中进一步引入孪生页与字节差异合并（twin-and-diff）多写者协议，允许两台或多台主机在同一时段并发写入同一张 4 KiB 虚拟页：各节点首次写共享干净页触发写保护异常时，运行时先在本地内存分配并复制一份一模一样的原始干净副本称为孪生页（twin），随即解除本地页表写保护，使得后续直至同步释放点之前的全部循环写入均按单机主存原生速度原地完成且零网络交互；到达同步点时，运行时将当前脏页与孪生页逐字比对，仅把真正发生改动的偏移与新值提取为紧凑的字节差异记录（diff）封存进本地日志，随即释放孪生页空间；当下游节点获取锁收到写通告并在随后读取该页触发缺页时，才按向量时钟记录的偏序因果关系按需拉取各方差异记录依次叠加重放。凭借下列 `LRCNode` 实现，前述 50 轮同页分离切片循环期间的跨网整页迁移从 100 次彻底清零，仅靠两次锁交接传递紧凑差异字典即无损融合了两侧的计算切片。受制于普通指针解引用背后隐藏的万倍网络延迟悬崖（本地主存百纳秒对比以太网缺页毫秒级延迟）以及单台持有脏差异节点崩溃引发的全程序连带失效，传统以太网透明页级共享内存未能取代消息传递成为通用集群主流；然而其核心机制在当代第 4.2.5 节微秒级单边远程直接内存访问（remote direct memory access，简称 RDMA）与计算快速链路（Compute Express Link，简称 CXL）时代重获新生，一方面演进为在编程语言与接口层显式暴露本地与远端内存亲和性的分区全局地址空间（partitioned global address space，简称 PGAS，典型代表如支撑多卡大模型张量通信的 NVSHMEM），另一方面催生了云机房把计算节点与大容量内存池解耦池化的解聚内存架构（如 FaRM 与 LegoOS）。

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

## 从单一系统映像到命名空间与集群内核

将跨机透明构想推至内核层，系统软件分化为显式暴露独立主机边界的网络操作系统（network operating system，简称 NOS）与力图把整座机群伪装成单台分时大型机、在访问、位置、迁移、复制、并发与故障六维呈现单一系统映像（single-system image，简称 SSI）的分布式操作系统（distributed operating system，简称 DOS）[^439-plan9-dos]。二十世纪八十年代涌现出三套先驱系统：LOCUS 内建位置透明复制文件树；Amoeba 以微内核配 256 位密码学权牌统管处理器池；Sprite 实现了抢占式透明进程迁移（process migration），能在空闲邻居工作站主人归来时将客居进程脏页与上下文冻结迁回主节点。然而透明进程迁移暴露出致命的残余依赖（residual dependencies）：外迁进程的进程号路由、信号投递与终端读写仍须跨网回调原主节点，主节点一旦宕机客居进程便连带崩溃，且内核每新增子系统状态都令迁移序列化极度脆弱，印证了 Jim Waldo 关于网络延迟悬崖与独立局部故障不可靠内核透明抹平的论断。

[^439-plan9-dos]: 单系统映像与进程迁移参见 Gerald Popek 等《LOCUS》（ACM SOSP，1981 年）、John K. Ousterhout 等《Sprite》（IEEE Computer，1988 年）与 Andrew S. Tanenbaum 等《Amoeba》（CACM，1990 年）；9P 与私有命名空间参见 Rob Pike、Ken Thompson 等《Plan 9 from Bell Labs》（Computing Systems，1995 年）；集群资源内核参见《Borg》（EuroSys，2015 年）与《Ray》（USENIX OSDI，2018 年）。

![跨机强透明共享内存与进程迁移受困于延迟悬崖及残余依赖，系统架构经 Plan 9 进程私有命名空间演进为容器隔离配集群资源内核。](fig/ssi_cluster_evolution.svg){width=88%}

贝尔实验室 Ken Thompson 与 Rob Pike 等设计的 Plan 9（1990 至 1995 年）摒弃跨机全局内核表，仅用两项正交极简原语重组分布式资源：其一是统一的 9P 文件协议，将磁盘、首创的合成进程目录 `/proc`、图形画布直至传输控制协议网络栈（读写 `/net/tcp/clone` 即建连而免除 `socket()` 调用）一律导出为标准文件树；其二是进程级私有命名空间（per-process namespace），进程经 `rfork(RFNAMEG)` 写时复制克隆父命名空间后，无需特权即可用 `bind` 与 `mount` 将远端计算节点或网关的 `/proc`、`/net`、`/bin` 按需嫁接进自身私有视图且零污染父进程环境，如下列代码所示。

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

当代云原生与人工智能基础设施通过单机内核与用户态编排的分层解耦，将这四十年的探索沉淀为稳健的生产架构。在单机操作系统层，每台物理服务器各自运行独立的 Linux 内核以充当严密的硬件与内核态故障隔离舱壁，同时直接继承了 Plan 9 首创的 `/proc` 合成目录、启发 Linux `clone()` 系统调用的 `rfork` 资源共享位图以及进程级私有挂载空间，演化出 `CLONE_NEWNS`、`CLONE_NEWNET` 等容器命名空间隔离族（9P 协议本身亦作为宿主机与虚拟机共享目录的高效通道长期服役于现代虚拟化平台），铸就了第 4.1.13 节操作系统容器的内核根基。在集群全局调度层，工程界彻底放弃了把活跃裸进程的内核态上下文跨机热迁移的脆弱路线，改以不可变容器镜像配外置持久化存储实现故障后的秒级异地拉起，并由运行在用户态的集群资源内核接管曾经属于单体分布式内核的全局调度职责：Google Borg 与第 4.3.8 节 Kubernetes 充当面向在线微服务与批处理作业的数据中心资源内核，统一裁决万台服务器上的处理器核、内存配额与服务发现；而在大模型分布式预训练、强化学习采样与多模态推理流水线中，以 Ray 为代表的新一代分布式计算内核则进一步在集群之上提供毫秒级动态任务图调度与跨节点零拷贝共享内存对象存储，通过显式异步远程任务与有状态执行器实现了兼顾高吞吐与局部故障隔离的集群编程模型。下表汇总了五类架构的技术坐标；当开放对等网络混入蓄意伪造签名、合谋污染路由表与发送矛盾报文的恶意节点时，如何在无中心信任根的前提下达成全网一致的状态机账本，将在第 4.3.10 节“拜占庭容错与区块链”深入展开。

| 架构领域与代表系统 | 核心定位或同步机制 | 复杂度、一致性或隔离契约 | 工程瓶颈化解与当代演进归宿 |
|---|---|---|---|
| 弱连接反熵与 Bayou | 双向推拉流言配双区写日志与依赖合并 | 尾部 $O(\log \log N)$ 二次收敛与最终一致 | 免多数派在线门槛，演化为默克尔对账与 CRDT |
| 结构化路由（Chord、Kademlia） | 倍增指状表后台稳定化与对称异或长寿桶 | $O(\log N)$ 邻居达成 $O(\log N)$ 跳确定性寻址 | 消除泛洪风暴与女巫冲刷，支撑 IPFS 与区块链发现 |
| 内容寻址与对等分发穿透 | 默克尔有向图校验、稀缺优先、互惠畅通与 ICE | 端到端防投毒去重，重复博弈抑制搭便车 | 节点自供血扩展容量，辅以 TURN 中继与分层 CDN |
| 软件共享内存（IVY、TreadMarks） | 缺页拦截配惰性释放一致性与孪生页字节差异 | 同步点释放一致性，支持同页多写者并发 | 根除 4 KiB 伪共享乒乓，演化为 PGAS 与 RDMA 内存池 |
| 分布式内核、Plan 9 与集群内核 | Sprite 进程迁移，9P 文件树与进程私有空间 | 进程粒度拼装跨机视图，单机内核隔离舱壁 | 告别残余依赖，分化为 Linux 容器空间配 Borg 与 Ray |

## 参考来源

| 来源类别 | 文献、标准或系统 | 核心技术贡献与对应小节机制 |
|---|---|---|
| 经典论文 | Alan Demers 等，《Epidemic Algorithms for Replicated Database Maintenance》，ACM PODC 1987 | 奠定流行病谣言传播冷却残余界以及反熵拉取与双向推拉尾部二次平方收敛模型 |
| 经典论文 | Douglas B. Terry 等，《Managing Update Conflicts in Bayou, a Weakly Connected Replicated Storage System》，ACM SOSP 1995 | 提出弱连接乐观复制双区写日志、回滚重放及依赖检查合并过程 |
| 经典论文 | Ion Stoica、Robert Morris、David Karger、M. Frans Kaashoek 与 Hari Balakrishnan，《Chord: A Scalable Peer-to-peer Lookup Service for Internet Applications》，ACM SIGCOMM 2001 | 提出倍增指状路由表 $O(\log N)$ 跳查找以及后继环链解耦的后台稳定化协议 |
| 经典论文 | Petar Maymounkov 与 David Mazières，《Kademlia: A Peer-to-peer Information System Based on the XOR Metric》，IPTPS 2002 | 确立对称异或距离度量、长寿节点优先 $k$ 桶与 $\alpha$ 路迭代并发查找 |
| 论文与标准 | Bram Cohen，《Incentives Build Robustness in BitTorrent》，P2PEcon 2003；Juan Benet，《IPFS》，2014；IETF RFC 5389 / 5766 / 8445 | 提出最稀缺优先选块、一报还一报畅通激励博弈、内容寻址有向图及 STUN / TURN / ICE 打洞体系 |
| 经典论文 | Kai Li 与 Paul Hudak，《Memory Coherence in Shared Virtual Memory Systems》，ACM TOCS 1989；Pete Keleher 等，ISCA 1992；Cristiana Amza 等，《TreadMarks》，USENIX OSDI 1996 | 开创页级软件分布式共享内存，提出惰性释放一致性与孪生页字节差异合并协议 |
| 经典论文 | Rob Pike、Dave Presotto、Ken Thompson 等，《Plan 9 from Bell Labs》，Computing Systems 1995；John K. Ousterhout 等，《Sprite》，1988；Abhishek Verma 等，《Borg》，EuroSys 2015；Philipp Moritz 等，《Ray》，OSDI 2018 | 揭示透明进程迁移残余依赖，创立 9P 文件协议与进程私有命名空间，衔接容器与集群资源内核 |
