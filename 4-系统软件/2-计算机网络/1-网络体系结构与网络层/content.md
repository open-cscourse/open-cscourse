# 网络体系结构与网络层

全球互联网连接着逾百亿台异构计算设备，从接入蜂窝基站的移动终端、挂载无线局域网的便携电脑，到数据中心机柜内通过 400 Gbps 光纤互连的服务器集群，底层物理信道横跨双绞铜缆、海底单模光纤与高误码率无线电磁波，上层运营主体则分散在逾七万家彼此独立的机构手中。海底光缆遭外力刮断、无线信道受多径衰落干扰、骨干路由器因升级重启等局部断连每秒都在发生，但跨域通信依然能在数十毫秒内自动绕行恢复，无需任何全局中央调度器介入。支撑这一超大规模容错互连的核心架构，是将网络协议栈在第三层收敛为单一的无连接、无状态、尽力而为的网际协议（Internet Protocol，简称 IP）细腰层[^421-cerf-kahn-1974]。核心路由器放弃为端到端会话维护连接状态，仅依据每个分组自带的目的逻辑地址独立查表转发，从而在底层异构物理介质与上层多样化分布式应用之间建立起彻底解耦的通用分组交换底座。

[^421-cerf-kahn-1974]: 温顿·瑟夫（Vinton G. Cerf）与罗伯特·卡恩（Robert E. Kahn）在 1974 年发表于《IEEE Transactions on Communications》的论文《A Protocol for Packet Network Intercommunication》中确立了跨异构分组网络的网际互连架构与端到端状态解耦原则。

## 分组统计复用与沙漏协议栈

为驾驭从底层光电波形到顶层分布式服务的巨大跨度，计算机网络通过协议分层将复杂通信拆解为职责正交的协议栈（protocol stack）。相比定义七层结构的开放系统互连（Open Systems Interconnection，简称 OSI）参考模型，实际主导全球互联网工程落地的是五层参考协议栈，自底向上依次为物理层、数据链路层、网络层、传输层与应用层。物理层负责在铜线、光纤或无线频段上收发原始比特流；数据链路层将连续比特流成帧并跨越单段直连链路送达相邻节点；网络层在全球子网拓扑中寻路，把数据报从源主机跨越任意多跳路由器送达目的主机；传输层在源宿主机进程间建立端到端逻辑通信信道；应用层则承载超文本传输协议（Hypertext Transfer Protocol，简称 HTTP）、域名系统（Domain Name System，简称 DNS）与远程过程调用（remote procedure call，简称 RPC）等具体业务语义。

应用数据发往物理线路时沿协议栈自顶向下执行首部封装（encapsulation）。应用层提交的应用报文（message）进入传输层后，附加记录源宿端口号与序号的传输层首部成为报文段（segment）；报文段进入网络层后，附加记录全局源宿逻辑地址与生存期的网络层首部成为数据报（datagram）；数据报进入数据链路层后，再附加相邻网卡硬件地址组成的帧头与差错校验帧尾成为帧（frame）推上物理介质。沿途二层交换机仅剥开帧头查阅相邻硬件地址即可完成局域网内交换，沿途三层路由器仅解封至网络层首部查阅目的逻辑地址并重新封装下一跳链路帧头，唯有最终目的主机才逐层向上执行解封装（decapsulation）以还原应用报文。

![五层参考协议栈自顶向下逐层添加控制首部的报文封装数据流与以网际协议为唯一互连细腰的沙漏解耦模型。](fig/hourglass_encap.svg){width=90%}

如上图所示，互联网协议体系呈现出上下宽阔、中间收束的“沙漏”（hourglass）形态，位于第三层的第四版网际协议（Internet Protocol version 4，简称 IPv4）与第六版网际协议（Internet Protocol version 6，简称 IPv6）构成了唯一互连细腰。底层无论新增无线局域网（Wireless Fidelity，简称 Wi-Fi）还是数据中心高速光互连，只需实现承载 IP 数据报的链路适配接口，便可立即服务上方全部既有应用；顶层无论运行传输控制协议（Transmission Control Protocol，简称 TCP）、用户数据报协议（User Datagram Protocol，简称 UDP）还是快速 UDP 互联网连接（Quick UDP Internet Connections，简称 QUIC），也无需感知底层走过何种线缆。IP 细腰严格践行端到端系统设计原则，网络核心只提供无连接“尽力而为”（best-effort）的单包投递。将连接状态剥离出核心路由器带来两项决定性收益，一是骨干交换芯片免除了数百万并发会话的状态维护开销，得以按太比特每秒级线速转发分组；二是当某条干线光纤中断时，后续分组可立即经替代路由绕行而无需重建沿途会话状态，丢包重传、乱序重组与发送速率控制则统一交由源宿终端主机的传输层承担。

支撑 IP 细腰高效共享物理带宽的底层范式是分组交换（packet switching）与统计多路复用（statistical multiplexing）。传统电话网采用电路交换（circuit switching），通话建立前沿途预留独占的时隙或频段；面对计算机系统典型的突发性（bursty）流量，例如加载网页或拉取远程数据时数毫秒突发传输、随后数秒计算或阅读期内完全静默，预留独享信道会使绝大部分物理带宽空转闲置。分组交换废除了沿途信道预留，发送端将长报文切分为固定上限长度的独立分组（packet），沿途路由器采用存储转发（store-and-forward）工作方式，先将整包完整接收进片上内存缓冲区，校验无误并查表选定出接口后，再排入输出链路队列按需共享整条物理链路的全额带宽。只要多路独立会话的突发流量峰值未在同一微秒精确重叠，统计多路复用就能用远低于各会话峰值带宽总和的干线链路承载海量并发终端。

统计复用的物理代价是分组每穿越一跳路由器都会承受四维延迟叠加，并在突发流量超出瞬时排空能力时面临排队积压乃至缓冲区满溢丢包。设分组长度为 $L$ 比特，单段物理链路长度为 $d$ 米、传输速率为 $R$ 比特每秒（bps），电磁波在介质中的传播速度为 $c$（光纤与双绞铜缆中约为 $2 \times 10^8\text{ m/s}$），单跳节点总延迟 $d_{\text{nodal}}$ 由四部分相加而成

$$
d_{\text{nodal}} = d_{\text{proc}} + d_{\text{queue}} + d_{\text{trans}} + d_{\text{prop}} = d_{\text{proc}} + d_{\text{queue}} + \frac{L}{R} + \frac{d}{c}
$$

处理延迟（processing delay）$d_{\text{proc}}$ 是提取首部、校验差错并查表选定出端口的耗时，专用转发芯片上约为百纳秒至微秒量级；传输延迟（transmission delay）$d_{\text{trans}} = \frac{L}{R}$ 是网卡物理层串行器把 $L$ 个比特按速率 $R$ 逐一推上信道的序列化时间，仅取决于包长与接口带宽而与距离无关；传播延迟（propagation delay）$d_{\text{prop}} = \frac{d}{c}$ 是光电信号在介质上飞行跨越地理距离 $d$ 的时间，仅受介质光速与空间跨度制约而与接口带宽无关。在机柜内长 30 米的 400 Gbps 光纤上发送 1500 字节分组时，传输延迟仅 30 纳秒，传播延迟为 150 纳秒，二者均在百纳秒级；而在跨越一万公里的 100 Gbps 跨洋海缆上发送同一分组时，传输延迟仅 120 纳秒，单向传播延迟却高达 50 毫秒，主导矛盾完全转向光速传播极限。

四个分量中唯一随网络负载剧烈波动的是排队延迟（queueing delay）$d_{\text{queue}}$。设每秒汇入输出队列的平均分组到达率为 $a$，涌入比特率与排空速率之比定义为流量强度（traffic intensity）$\rho = \frac{L a}{R}$。当 $\rho \ge 1$ 时，涌入速率长期不低于排空上限，队列将持续增长直至耗尽有限片上缓冲区，迫使后续抵达分组遭受尾部丢弃（tail drop）。即便在一秒平均流量强度远低于 1 的链路上，多台上游主机在同一毫秒内并发注入的微突发（microburst）仍会瞬时推高局部到达率；在 $\rho < 1$ 的泊松随机到达模型下，稳态平均排队延迟近似按 $\frac{\rho}{1 - \rho} \cdot \frac{L}{R}$ 双曲发散，如下图所示。

![分组交换单跳处理、排队、传输与传播四维延迟构成，以及流量强度逼近 1 时排队延迟的双曲发散规律。](fig/nodal_delay_queue.svg){width=90%}

当 $\rho \le 0.5$ 时平均排队不超过一次单包传输时间；一旦 $\rho$ 越过 0.8 逼近 1.0，分母 $1 - \rho$ 趋零会使平均排队延迟呈数量级急剧攀升。同时，将链路速率 $R$ 与端到端往返传播时间（round-trip time，简称 RTT）相乘可得带宽延迟积（bandwidth-delay product，简称 BDP），满足 $\text{BDP} = R \times \text{RTT}$，代表发送端从发出首比特直至收到远端首个确认比特为止，整条往返物理管道内部最多可同时容纳的在途飞行比特总量。下面的 `single_hop_delay_ms` 函数对单跳总延迟、流量强度与往返带宽延迟积给出了定量计算。

```python
def single_hop_delay_ms(pkt_bytes, rate_bps, dist_m, speed_mps, proc_ms, arrival_pps):
    """计算单跳传输与传播延迟、流量强度 rho 及往返带宽延迟积（字节）。"""
    pkt_bits = pkt_bytes * 8.0
    trans_ms = (pkt_bits / rate_bps) * 1000.0
    prop_ms = (dist_m / speed_mps) * 1000.0
    rho = (pkt_bits * arrival_pps) / rate_bps
    queue_ms = float("inf") if rho >= 1.0 else trans_ms * (rho / (1.0 - rho))
    total_ms = proc_ms + queue_ms + trans_ms + prop_ms
    bdp_bytes = (rate_bps * (2.0 * prop_ms / 1000.0)) / 8.0
    return round(total_ms, 4), round(rho, 4), int(round(bdp_bytes))
```

在跨越 1000 km 的 10 Gbps 光纤上发送 1500 字节分组时，传输延迟仅 1.2 微秒，单向传播延迟达 5 毫秒，往返 10 ms 管道的带宽延迟积为 12.5 MB（跨洋 100 Gbps、往返 100 ms 海缆则达 1.25 GB）。若发送端每发出一包就停下等待确认，信道利用率将不足万分之一，高层传输协议必须维持至少一个带宽延迟积规模的未确认在途滑动窗口，才能使长距离高速管道保持充盈。而在同一条 10 Gbps 链路上，当每秒到达分组数从 40 万包（$\rho = 0.48$）升至 82.5 万包（$\rho = 0.99$）时，单跳排队延迟会从 1.1 微秒跃升至 118.8 微秒，排队开销放大逾百倍。

## 局域网自学习交换与子网边界隔离

将数据报可靠送过单段直连物理链路是数据链路层的职责。以有线局域网与数据中心标配的以太网（Ethernet，IEEE 802.3 标准）为例，在 8 字节时钟同步前导码与帧起始定界符之后，标准以太网 II 帧依次包含 6 字节目的硬件地址、6 字节源硬件地址、2 字节上层协议类型标识（如十六进制 0x0800 表示 IPv4、0x86DD 表示 IPv6、0x0806 表示地址解析报文）、46 至 1500 字节标准最大传输单元（maximum transmission unit，简称 MTU，即单帧可承载的最大上层数据报字节数）载荷，以及末尾 4 字节帧校验序列（frame check sequence，简称 FCS）。当上层提交的数据报或控制报文不足 46 字节时，发送网卡会自动补零填充至最小 64 字节帧长。帧尾采用 32 位循环冗余校验（cyclic redundancy check，简称 CRC-32），发送网卡将帧比特串视作系数取自模 2 有限域（加减法均等价于按位异或）的多项式，左移 32 位后除以标准 33 位生成多项式并将余数填入 FCS；接收网卡用同一生成多项式做模 2 除法，余数非零即断定途中发生比特翻转并当场静默丢弃。有线以太网误码率极低，丢弃坏帧后不在链路层维护重传状态而直接交高层恢复；误码率较高的无线 Wi-Fi（IEEE 802.11 标准）则叠加链路层逐帧即时确认与本地快速重传，避免每次无线衰落都耗费漫长的跨网端到端超时周期。

早期同轴总线以太网将所有主机置于同一共享冲突域，依赖载波侦听多路访问与冲突检测（carrier sense multiple access with collision detection，简称 CSMA/CD）协议边发边听，碰撞后按二进制指数退避随机等待重试。现代局域网早已淘汰共享冲突总线，全面演进为基于二层交换机（layer-2 switch）的星型点对点全双工（full-duplex）交换架构，收发通道在物理线对或光纤芯上彼此独立，主机与交换机可同时双向收发而绝无碰撞，单端口速率一路演进至数据中心常见的 100 Gbps、400 Gbps 与 800 Gbps。链路层使用烧录在网卡只读存储器中的 48 位媒体访问控制（media access control，简称 MAC）地址作为扁平硬件身份标识（如 aa:bb:cc:dd:ee:ff）。主机迁往任何机房其 MAC 地址均保持不变，因而无法按地域前缀做全球聚合，但在单个局域网（local area network，简称 LAN）内，二层交换机可凭借源地址自学习（self-learning）实现零手工配置的即插即用转发。

二层交换机的 MAC 转发表上电时完全为空。当一帧从入端口 $p_{\text{in}}$ 进入交换芯片，芯片先清理超过老化阈值（通常设为 300 秒）的陈旧表项，随即把该帧源 MAC 地址、入端口 $p_{\text{in}}$ 与到达时间戳写入转发表，使终端换口接入后发出的首帧就能即时刷新映射；接着查目的 MAC，若属全 1 广播地址 ff:ff:ff:ff:ff:ff 或表中未知单播地址，交换机便向同一广播域内除 $p_{\text{in}}$ 外的全部端口执行泛洪（flooding）；待目标主机回送应答帧后交换机习得其端口，后续双向帧均通过交叉开关单播直达（若查得目的端口等于 $p_{\text{in}}$ 则直接过滤）。为防止多台交换机间的冗余物理链路形成环路引发无限复制的广播风暴，传统二层网运行生成树协议（Spanning Tree Protocol，简称 STP）自动阻塞冗余端口以剪枝成树；为隔离庞大部门广播域以减少广播帧对所有主机中央处理器（central processing unit，简称 CPU）的中断干扰，IEEE 802.1Q 标准在源 MAC 字段后插入含 12 位虚网标识符（VLAN identifier，简称 VID）的 4 字节虚拟局域网（virtual local area network，简称 VLAN）标签。连接终端的接入端口在收发时透明剥离或打上所属 VID，连接交换机之间的干道端口（trunk）则保留标签透传多虚网流量，交换芯片按 VID 与 MAC 二元组查表并将泛洪严格封闭在同 VID 端口集合内。下面的 `LearningSwitch` 类实现了这一自学习交换状态机。

```python
class LearningSwitch:
    """支持源 MAC 自学习、未知目的泛洪、超时老化与 VLAN 隔离的二层交换机模型。"""

    def __init__(self, port_vlans, aging_sec=300):
        self.port_vlans = dict(port_vlans)
        self.aging_sec = aging_sec
        self.mac_table = {}

    def forward_frame(self, in_port, src_mac, dst_mac, now_sec):
        """清理过期表项后学习源 MAC，返回本次帧应送往的出端口列表。"""
        vid = self.port_vlans[in_port]
        expired = [k for k, (_, ts) in self.mac_table.items()
                   if now_sec - ts > self.aging_sec]
        for k in expired:
            del self.mac_table[k]
        self.mac_table[(vid, src_mac)] = (in_port, now_sec)
        if dst_mac != "ff:ff:ff:ff:ff:ff" and (vid, dst_mac) in self.mac_table:
            out_port, _ = self.mac_table[(vid, dst_mac)]
            return [] if out_port == in_port else [out_port]
        return sorted(p for p, v in self.port_vlans.items()
                      if v == vid and p != in_port)
```

扁平 MAC 表与未知帧泛洪无法扩展至全球百亿节点，互联网依靠三层路由器（router）构筑子网广播隔离边界，跨子网与跨虚网通信一律上升至第三层选路。由于网络层下发数据报时仅知晓目标或下一跳 IP 地址，主机网卡在封装帧头前，需在直连局域网内借助地址解析协议（Address Resolution Protocol，简称 ARP；在 IPv6 中演进为基于控制报文的邻居发现协议，Neighbor Discovery Protocol，简称 NDP）动态解析对应的 48 位 MAC 地址。如下图所示，若子网 A（10.0.1.0/24）内的主机 A1（10.0.1.2，MAC 为 aa:11）与同子网主机 A2（10.0.1.3，MAC 为 bb:22）通信，按位与子网掩码比对确认同网段后直接用 ARP 解析 A2 的 MAC 即可经交换机直达；而当主机 A1 发往外部子网 B（203.0.113.0/24）的远端服务器 203.0.113.45 时，掩码比对判定目标在网外，因二层广播帧无法穿透路由器边界，主机 A1 转而用 ARP 解析本子网默认网关路由器（10.0.1.1）内网接口的硬件地址。

![二层交换机源地址自学习泛洪与三层路由器隔离广播域、借地址解析协议逐跳改写帧硬件地址的跨网转发流程。](fig/switch_router_arp.svg){width=90%}

当本地 ARP 缓存未命中网关表项时，主机 A1 暂存待发数据报，发出目的 MAC 为全 1 广播地址 ff:ff:ff:ff:ff:ff 的 ARP 请求帧在子网 A 内泛洪；同网主机 A2 核对目标 IP 不符直接忽略，默认网关识别出自身接口 IP 后顺带缓存询问方映射，并以二层单播帧向 aa:11 回告网关接口 MAC 地址 dd:99。主机 A1 收妥后补齐外层帧头（源 aa:11、目的 dd:99）将数据报送交网关；网关剥除入方向帧头，按目的 IP 203.0.113.45 查三层转发表选定右侧出接口，再用右侧出接口自身 MAC 与目标主机 MAC（ee:88）重新封装帧头发出。纵观跨网全程，内层 IP 首部的源宿逻辑地址（非地址转换路径）从起点到终点保持不变，外层链路帧的源宿 MAC 地址则每跨越一跳路由器彻底改写一次。

## 无类别域间路由与最长前缀匹配

跨越全球十余万个子网准确寻路依托于 IP 首部契约与层次编址。IPv4 采用 20 字节固定基础首部（附加罕见可选字段时最长 60 字节），开篇 4 字节记录版本号 4、首部长度、服务区分码点与 16 位数据报总字节长（单包上限 65535 字节）。为防止分布式路由收敛过渡期的瞬态环路令分组无限循环，首部设有 8 位生存时间（time to live，简称 TTL）字段，每经一跳路由器硬件转发必须将 TTL 减 1，一旦归零便当场丢弃并向源主机发回网际控制报文协议（Internet Control Message Protocol，简称 ICMP）超时差错报文；网络诊断命令 `traceroute` 正是连续发送初始 TTL 从 1、2、3 逐轮递增的探测包，凭借沿途各跳路由器在 TTL 归零时发回的 ICMP 报文源地址绘出完整跨网路径。其后 8 位协议号指明终点应将载荷移交哪个传输协议（6 代表 TCP，17 代表 UDP），16 位首部校验和因 TTL 每跳改变而须逐跳增量重算。面对沿途链路 MTU 差异，现代主机普遍启用路径最大传输单元发现（path MTU discovery，简称 PMTUD），置位“禁止分片”标志，借沿途超限路由器回送的携带窄链路 MTU 上限的 ICMP 差错报文在源端主动收敛包长，从而规避骨干路由器途中分片与重组的高昂开销。

IPv4 采用 32 位无符号整数地址（约 42.95 亿个，点分十进制如 203.0.113.45）。早期分类编址硬性固定为 /8（A 类）、/16（B 类）与 /24（C 类）三档粒度，中等规模企业申请 /16 会闲置数万地址，改申请多个独立 /24 又会令全球主干路由表成倍膨胀。1993 年落地的无类别域间路由（Classless Inter-Domain Routing，简称 CIDR）[^421-cidr-rfc]废除固定分类，支持在 32 位地址任意比特边界切分网络前缀与主机后缀，记作 a.b.c.d/k（对应高 $k$ 位全 1、低 $32-k$ 位全 0 的 32 位子网掩码，只要目的地址与掩码按位与等于前缀值即宣告匹配）。CIDR 赋予了网络按拓扑层级执行路由聚合（route aggregation）的能力，如下图所示，区域运营商 A 可将名下连续的 256 个 203.0.x.0/24 子网合并为单条聚合前缀 203.0.0.0/16 向上游主干网通告，将主干路由表条目压缩两个数量级。

[^421-cidr-rfc]: 文斯·富勒（Vince Fuller）与托尼·李（Tony Li）编撰的互联网标准 RFC 4632《Classless Inter-domain Routing (CIDR): The Internet Address Assignment and Aggregation Plan》定义了可变长前缀聚合与最长前缀匹配规则。

![无类别域间路由前缀聚合与例外迁移子网并存时，沿前缀树下行执行最长前缀匹配的高速查表机制。](fig/cidr_trie_lpm.svg){width=90%}

当原本隶属运营商 A 聚合块内的高校子网 203.0.113.0/24 携号改签至运营商 B，并由运营商 B 向主干网单独通告 /24 明细路由时，远端路由器的转发表中便同时存在两条高位完全吻合的重叠表项。为确保发往 203.0.113.45 的分组准确导向新服务商 B，IP 转发表严格执行最长前缀匹配（longest prefix match，简称 LPM）准则，规定目的地址同时命中多条前缀时，一律选取前缀长度 $k$ 最大的最具体表项作为出接口（前缀长度为 0 的默认路由 0.0.0.0/0 则充当未命中流量的保底出口）。

全球主干路由表当前已逾一百万条前缀，线性扫描比对掩码根本无法满足 400 Gbps 端口每几十纳秒转发一包的线速要求，路由器转而采用前缀树（prefix trie）组织内存转发表。基础二进制前缀树自代表 0.0.0.0/0 的根节点起，按目的 IP 从第 31 位到第 0 位逐比特分支，查找耗时与百万级总路由数完全脱钩，严格有界于至多 32 次内存访存，沿途持续记录最近一次命中的有效出口，遍历结束时保留的记录即为最长匹配结果。高速转发芯片在此基础上采用每次并行检视 4 比特（16 叉）或 8 比特（256 叉）的多步长前缀树（对非步长整数倍的前缀通过受控前缀展开对齐到步长边界），以少量指针空间换取将访存深度压缩至 4 到 8 级静态随机存取存储器流水线；或者直接部署三态内容可寻址存储器（ternary content-addressable memory，简称 TCAM），利用每个硬件存储单元支持 0、1 与掩码不关心态 X 的并行比对电路，在单时钟周期内直接输出最长匹配项。下面的 `PrefixTrieRouter` 类展示了前缀树插入与最长前缀匹配查找的核心算法。

```python
class PrefixTrieRouter:
    """基于二进制前缀树（Binary Trie）实现无类域间路由最长前缀匹配（LPM）。"""

    def __init__(self):
        self.root = [None, None, None, 0]

    def insert(self, cidr, next_hop):
        """插入形如 '203.0.113.0/24' 的 CIDR 前缀及其下一跳接口。"""
        ip_part, plen_str = cidr.split("/")
        ip_int, plen = ipv4_to_int(ip_part), int(plen_str)
        node = self.root
        for shift in range(31, 31 - plen, -1):
            bit = (ip_int >> shift) & 1
            if node[bit] is None:
                node[bit] = [None, None, None, 0]
            node = node[bit]
        node[2], node[3] = next_hop, plen

    def lookup(self, dst_ip):
        """按比特下行遍历前缀树，返回匹配位数最长的 (下一跳, 前缀长度)。"""
        ip_int = ipv4_to_int(dst_ip)
        node = self.root
        best = (node[2], node[3]) if node[2] is not None else (None, -1)
        for shift in range(31, -1, -1):
            bit = (ip_int >> shift) & 1
            node = node[bit]
            if node is None:
                break
            if node[2] is not None:
                best = (node[2], node[3])
        return best
```

向该前缀树依次装入默认路由 0.0.0.0/0、运营商 A 聚合块 203.0.0.0/16、迁移网段 203.0.113.0/24 以及校内细分机房网段 203.0.113.128/25 四条规则后，查找 203.0.42.9 在第 16 层记录运营商 A 并在第 17 位空分支即刻返回；查找 203.0.113.45（末字节最高位为 0）穿过第 16 层继续下行至第 24 层覆盖为运营商 B；查找 203.0.113.200（末字节最高位为 1）则一路深入第 25 层叶节点，精准锁定 /25 机房专线出口。

## 网络地址转换与第六版网际协议演进

随着移动互联网与云计算终端快速扩张，32 位 IPv4 公网地址仍在 2010 年代初分配殆尽。为支撑数十亿存量与新增设备接入，RFC 1918 标准划出 10.0.0.0/8、172.16.0.0/12 与 192.168.0.0/16 三块不在公网路由的私有地址空间供家庭、企业与云虚拟私有网重复复用，并在互联网出口部署网络地址转换（network address translation，简称 NAT，工程实际运行同时改写传输层端口的网络地址端口转换，network address port translation，简称 NAPT）边界网关。当私网主机 192.168.1.10 从源端口 51234 向公网服务器发起 TCP 连接时，NAT 网关分配一个空闲公网映射端口 40001，将 IP 首部源地址改写为网关公网地址 198.51.100.7、传输层源端口改写为 40001，同时因 TCP 与 UDP 校验和覆盖包含源宿 IP 地址的 12 字节伪首部而一并重算 IP 与传输层两级校验和，并将双向映射记入内存会话表。即便另一台内网主机 192.168.1.11 同一时刻也碰巧选用源端口 51234 外发，网关也会分配互不冲突的公网端口 40002 加以消歧，并在公网回包抵达映射端口时查表反向还原送回对应内网主机。下面的 `NatGateway` 类实现了这一双向五元组转换与入站隔离逻辑。

```python
class NatGateway:
    """维护私网地址端口与公网映射端口双向转换表的 NAT 边界网关模型。"""

    def __init__(self, pub_ip, start_port=40001):
        self.pub_ip = pub_ip
        self.next_port = start_port
        self.out_map = {}
        self.in_map = {}

    def translate_outbound(self, proto, priv_ip, priv_port):
        """将内网发出的 (协议, 私网 IP, 私网端口) 映射为 (公网 IP, 公网端口)。"""
        key = (proto, priv_ip, priv_port)
        if key not in self.out_map:
            mport = self.next_port
            self.next_port += 1
            self.out_map[key] = mport
            self.in_map[(proto, mport)] = (priv_ip, priv_port)
        return self.pub_ip, self.out_map[key]

    def translate_inbound(self, proto, dst_ip, mapped_port):
        """将公网回包的 (公网 IP, 映射端口) 还原为内网主机 (私网 IP, 私网端口)。"""
        if dst_ip != self.pub_ip:
            return None
        return self.in_map.get((proto, mapped_port))
```

NAT 虽延缓了 IPv4 枯竭并顺带拦截了表中无记录的未授权外部扫描，却打破了沙漏架构的分层独立与核心无状态原则。网关越界篡改第四层端口号，在网络中间引入了一旦重启丢表便令万千长连接断连的有状态单点，在运营商级多层 NAT 下还面临单公网 IP 仅 65535 个端口的并发连接配额瓶颈，更阻断了外网向内网主机发起的主动入站连接，迫使点对点协同应用依赖公网辅助探测与中继转发，如下图所示。

![边界网关五元组地址端口双向映射消歧机制，以及从第四版变长分片首部向第六版 40 字节定长首部的流化演进。](fig/nat_ipv6_header.svg){width=90%}

治本方案第六版网际协议（IPv6）将地址扩充四倍至 128 位（总量达 $3.4 \times 10^{38}$ 个），使每一台终端、容器与传感器重新获得无需地址转换的端到端全局直达地址，并将报头重构为面向超高速硬件流水线的 40 字节定长基础首部（8 字节控制头加各 16 字节的源宿地址）。IPv6 果断裁撤了三项历史包袱，一是彻底废除途中路由器分片字段，规定仅由源主机按路径 MTU 预先切分，途中超限直接丢包并回送 ICMPv6“分组过大”通知；二是彻底移除逐跳重算的 IP 层首部校验和，借底层以太网 CRC-32 与强制开启的上层传输层校验和保障完整性，使路由器递减跳数限制（Hop Limit）后无需重算校验即可零延迟发出；三是将罕见选项移入按固定偏移串联的链式扩展首部交由终点主机检视，令核心交换芯片得以用固定寄存器偏移实现单周期流化首部解析。在长达数十年的平滑演进期内，全球网络通过终端与路由器同时运行两套协议栈的双栈并行（dual-stack）以及将 IPv6 数据报封装进 IPv4 载荷穿越旧骨干网的隧道技术（tunneling），在不中断存量服务的前提下稳步推进代际迁移。

## 路由器微体系结构与域内外路由协议

现代高端路由器在架构上严格分离数据平面（data plane）与控制平面（control plane）。数据平面由接口线卡上的专用交换芯片按片上硬件转发表（forwarding information base，简称 FIB）在数十纳秒至微秒内完成本地分组转发；控制平面由主控 CPU（或集中式软件定义网络控制器）运行路由协议在毫秒至秒级收敛全网拓扑路径，并将下一跳映射向下刷写进数据平面硬件 FIB。

在具备 $N$ 个高速端口的路由器数据平面内部，输入线卡与输出线卡通过无阻塞交叉开关（crossbar switch）矩阵互连，同一时间槽内每个输入端口至多发出一包、每个输出端口至多接收一包。早期路由器在每个输入端口仅配置单一先进先出（first-in first-out，简称 FIFO）队列，由此招致严重的队头阻塞（head-of-line blocking，简称 HOL blocking）性能悬崖。如下图所示，当入端口 1 与入端口 2 的队头分组在同一时间槽争抢发往出端口 1 且入端口 1 仲裁落败时，排在入端口 1 队头后方、原本去往当前空闲出端口 2 的第二个分组也被前方受阻队头挡在单队列内无法发出；排队论严格证明，在大端口数独立均匀随机流量下，单 FIFO 队头阻塞会将交叉开关极限吞吐率压制在 $2 - \sqrt{2} \approx 58.6\%$。

![单先进先出队列引发交叉开关队头阻塞的机理，以及输入端虚拟输出队列配合输出端赤字轮询调度的微体系结构。](fig/voq_crossbar_drr.svg){width=90%}

在不将内部交换矩阵时钟加速 $N$ 倍的前提下彻底消除队头阻塞的标准工程方案，是在每个输入端口按目标输出口编号设立 $N$ 条逻辑独立的虚拟输出队列（virtual output queue，简称 VOQ）[^421-mckeown-islip]。分组入卡查完 FIB 后立即按目标出端口分流进入对应 VOQ 子队列；入端口 1 去往出端口 1 的子队列等待时，其去往出端口 2 的另一条 VOQ 子队列队头畅通无阻，经“请求、授权、接受”三阶段去同步轮询二分图匹配仲裁器（如工业界经典的 iSLIP 算法，仅在请求被最终接受时才推进轮询指针以消除多端口争抢同步）配对后，可在同一时间槽并行穿过交叉开关，将交换矩阵极限吞吐率重新推升至接近 100%。而在多流汇聚发生拥塞的输出端口，若仅设单一共享 FIFO，持续高速发包的大包 UDP 流会占满缓冲槽位并饿死延迟敏感的短小 TCP 控制包。输出线卡为此常部署赤字轮询（deficit round robin，简称 DRR）调度器，为每条活跃流队列维护字节赤字计数器，每轮扫过非空队列时累加固定字节配额（例如 1500 字节）；发 500 字节短包的流可在单轮连发 3 包耗尽配额，发 1200 字节长包的流发走 1 包后可将剩余 300 字节赤字滚入下一轮累加至 1800 字节再连发两包（队列排空时赤字归零），从而以 $O(1)$ 单包开销在变长分组间达成严格的按字节公平带宽共享。

[^421-mckeown-islip]: 尼克·麦基翁（Nick McKeown）在 1999 年发表于《IEEE/ACM Transactions on Networking》的论文《The iSLIP Scheduling Algorithm for Input-Queued Switches》中证明了虚拟输出队列配合去同步轮询匹配可在硬件单周期约束下逼近 100% 交叉开关吞吐率。

在控制平面上，全球互联网由电信运营商、云厂商、科研网与企业各自独立管辖的逾七万个自治系统（autonomous system，简称 AS，各持唯一编号 ASN）互联拼接而成，路由体系随之划分为追求低延迟高利用率的域内路由与受商业结算主导的域间路由两级。自治系统内部主要有距离向量（distance-vector）与链路状态（link-state）两类算法。距离向量（如早期 RIP 协议）依据贝尔曼-福特（Bellman-Ford）方程 $D_x(y) = \min_v \{ c(x, v) + D_v(y) \}$ 仅与直连邻居异步交换距离估值，却在链路断开时面临“坏消息传得慢”的无穷计数（count-to-infinity）缺陷。设 $X$ 以开销 1 直连 $Z$、$Y$ 以开销 1 借道 $X$ 以总距离 2 到达 $Z$；一旦链路 $X\text{-}Z$ 突然中断，不知情的 $Y$ 仍向 $X$ 通告旧距离 2，诱使 $X$ 误以为可借道 $Y$ 抵达 $Z$ 并把自身距离更新为 3 回告给 $Y$，二者交替递增直至协议无穷大跳数上限；毒性逆转（poisoned reverse）虽能阻断双节点直接循环误导，却依然无法消除三节点及以上的环状陈旧路径回流。现代域内骨干与园区网普遍采用开放最短路径优先（Open Shortest Path First，简称 OSPF）链路状态协议，每台路由器主动探测直连链路开销并组装成带序号的链路状态通告（link-state advertisement，简称 LSA）向本自治系统（超大型网可围绕主干区域 Area 0 分区汇总以控制洪泛范围）可靠洪泛，所有节点拼出完全一致的全网带权有向图后，各自独立运行迪杰斯特拉（Edsger Dijkstra）算法在 $O(|E| \log |V|)$ 时间内生成无环最短路径树。

在现代云计算与人工智能集群普遍采用的脊叶（Spine-Leaf）两层对称拓扑中，跨机架叶交换机之间常存在经由多台核心脊交换机的多条等开销最短路径。路由器开启等价多路径（equal-cost multi-path，简称 ECMP）负载均衡，提取分组首部的流标识五元组（源 IP、目的 IP、传输层协议号、源端口、目的端口）输入硬件一致性哈希函数对候选下一跳取模选路，既确保同一条 TCP 连接的全部报文固定走同一条脊链路以避免乱序触发误重传，又借海量并发流的哈希离散性将总负载均匀分摊到全部脊链路上。下面的 `dijkstra_ecmp_next_hops` 与 `ecmp_pick_next_hop` 函数实现了等价多路径最短路提取与五元组哈希分流。

```python
def dijkstra_ecmp_next_hops(graph, src):
    """运行 Dijkstra 最短路算法，计算源节点到各目标的等价多路径下一跳集合。"""
    dist = {node: float("inf") for node in graph}
    first_hops = {node: set() for node in graph}
    dist[src] = 0
    pq = [(0, src)]
    while pq:
        d, u = heapq.heappop(pq)
        if d > dist[u]:
            continue
        for v, cost in graph[u].items():
            nd = d + cost
            hops = {v} if u == src else set(first_hops[u])
            if nd < dist[v]:
                dist[v] = nd
                first_hops[v] = hops
                heapq.heappush(pq, (nd, v))
            elif nd == dist[v]:
                first_hops[v].update(hops)
    return dist, {k: sorted(v) for k, v in first_hops.items()}


def ecmp_pick_next_hop(next_hops, flow_5tuple):
    """按五元组一致性哈希选取 ECMP 下一跳，保证同流保序且多流均衡分担。"""
    digest = hashlib.md5(repr(flow_5tuple).encode("utf-8")).digest()
    idx = int.from_bytes(digest[:4], "big") % len(next_hops)
    return next_hops[idx]
```

跨出单一机构进入全球域间互联网后，统治各自治系统协同寻路的标准是第四版边界网关协议（Border Gateway Protocol version 4，简称 BGP-4）[^421-bgp-rfc]。相邻自治系统的边界路由器通过建立在 TCP 179 端口上的外部会话（eBGP）通告可达 CIDR 前缀并追加本网编号，再通过域内会话（iBGP）分发给本网内部路由器，结合域内 OSPF 到边界出口的最短路联合生成最终 FIB 表项。BGP-4 采用路径向量（path-vector）机制，每条通告携带穿越过的完整自治系统编号序列 `AS_PATH`；任何路由器收到 `AS_PATH` 已包含本网编号的通告即刻静默丢弃，从根本上杜绝域间选路环路。自治系统之间主要缔结下游客户按带宽向上游运营商付费的转接（transit）契约，以及平级网络拉通直连光纤免费互换彼此自有客户流量的对等互联（peering）契约，由此决定商业经济策略优先级高于单纯物理跳数，如下图所示。

[^421-bgp-rfc]: 雅科夫·雷克特（Yakov Rekhter）、托尼·李（Tony Li）与苏珊·哈雷斯（Susan Hares）编撰的互联网标准 RFC 4271《A Border Gateway Protocol 4 (BGP-4)》规范了自治系统间路径向量防环属性与多级策略选路决策流水线。

![域内开放最短路径优先配合等价多路径哈希分流，以及域间边界网关协议路径防环与商业本地偏好优先选路。](fig/ospf_bgp_routing.svg){width=90%}

在路由导出方向上，网络严守“山谷自由”（valley-free）过滤准则，从一家付费上游或免费对等伙伴学来的外部路由绝不转告给另一家付费上游或免费对等伙伴，防止本网免费替外部双方搬运过境流量；在路由导入选路方向上，网关先剔除含本网编号的环路通告，再优先按本地商业偏好属性 `LOCAL_PREF` 降序择优（付费客户链路高于免费对等如 150，免费对等高于付费上游如 100），仅在商业偏好平局时才比较更短的 `AS_PATH` 跳数。因此源网 AS 100 会选定 `LOCAL_PREF` 为 150 的 3 跳免费对等路径而放弃 2 跳付费转接路径，下面的 `select_bgp_route` 函数刻画了这一选路准则。

```python
def select_bgp_route(local_as, candidates):
    """过滤含本 AS 号的环路通告，先按 LOCAL_PREF 降序、再按 AS_PATH 长度升序选路。"""
    loop_free = [r for r in candidates if local_as not in r["as_path"]]
    if not loop_free:
        return None
    return min(
        loop_free,
        key=lambda r: (-r["local_pref"], len(r["as_path"]), r["next_hop"]),
    )
```

从以太网 CRC-32 成帧检错、二层交换机源地址自学习与 ARP 局域网解析，到路由器内部虚拟输出队列消除交叉开关队头阻塞、前缀树微秒级最长前缀匹配，再到域内 OSPF 等价多路径哈希分流与域间 BGP 路径向量商业策略互联，链路层与网络层携手将横跨全球的异构物理信道编织成无状态、能自愈绕行的尽力而为分组管道。由于沿途核心节点不维护连接状态，分组在突发拥塞下仍可能因输出队列满溢而被丢弃，也可能在多路径切换时乱序抵达；如何在这一不可靠的分组底座之上，仅凭源宿终端主机边缘的协同状态机构建按序无差错的可靠字节流并动态探测网络拥塞容量，正是下一小节传输层协议的核心使命。

## 参考来源

| 来源类型 | 文献、课程或标准名称 | 核心对应内容 |
| --- | --- | --- |
| 经典教材 | James F. Kurose, Keith W. Ross, *Computer Networking: A Top-Down Approach* (8th ed., Pearson, 2021) | 分组交换单跳四维延迟、二层自学习交换、CIDR、NAT 与 OSPF/BGP 路由体系 |
| 系统教材 | Larry L. Peterson, Bruce S. Davie, *Computer Networks: A Systems Approach* (6th ed., Morgan Kaufmann, 2021) | 五层协议封装、IP 沙漏细腰端到端解耦架构与交换路由系统分层设计 |
| 公开课程 | Stanford CS144 *Introduction to Computer Networking* (Nick McKeown, Keith Winstein); UC Berkeley CS168 *Introduction to the Internet: Architecture and Protocols* (Scott Shenker, Sylvia Ratnasamy) | 多步长前缀树最长前缀匹配、交换矩阵虚拟输出队列、ECMP 五元组哈希与 BGP 山谷自由商业策略 |
| 奠基论文 | Vinton G. Cerf, Robert E. Kahn, "A Protocol for Packet Network Intercommunication," *IEEE Transactions on Communications*, 22(5), 1974; Nick McKeown, "The iSLIP Scheduling Algorithm for Input-Queued Switches," *IEEE/ACM Transactions on Networking*, 7(2), 1999 | 跨异构分组网际互连架构；输入排队交叉开关消除队头阻塞与迭代轮询匹配 |
| 互联网标准 | Vince Fuller, Tony Li, RFC 4632 *Classless Inter-domain Routing (CIDR)* (2006); Yakov Rekhter, Tony Li, Susan Hares, RFC 4271 *A Border Gateway Protocol 4 (BGP-4)* (2006) | 可变长前缀聚合与最长前缀匹配规范；域间 BGP-4 路径向量防环与策略选路决策规范 |
