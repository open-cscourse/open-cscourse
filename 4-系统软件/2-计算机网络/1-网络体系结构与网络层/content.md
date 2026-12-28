# 网络体系结构与网络层

在第 4.1 节剖析操作系统如何将单台计算机硬件虚拟化之后，我们的视野从单机内部走向跨越机柜、城市乃至大洋的互联世界。无论是移动终端加载远端网页、微服务集群调度跨机请求，还是智算中心内数千台服务器协同交换数据，任何超越单机主板边界的任务都依赖计算机网络（computer network）完成跨空间通信。与第 3.5.4 节介绍的机箱内受控互连不同，互联网需要将分属数万个独立运营机构、跨越铜缆、光纤与无线电等异构介质的百亿级主机编织成逻辑统一的通信网。按照全书章节分工，本节聚焦网络协议分层体系、局域网交换与网际层编址路由原理；内核网络栈与远程直接内存访问（RDMA）将在第 4.2.5 节讲授，面向大模型训练的集合通信算法则放在第 8.1 节展开。

为消除多义词给初学者带来的混淆，本小节先行明确三项约定。文中提及“终端主机”（end host）时，指位于网络边缘、运行应用程序与完整协议栈的中央处理器（central processing unit，简称 CPU）服务器或终端设备；提及“二层交换机”（layer-2 switch）与“路由器”（router）时，分别指依据链路层硬件地址在局域网内转发帧的设备，以及依据网络层逻辑地址在不同子网之间选路转发数据报的设备；配套仓库 `code/network_layer.py` 中的 Python 代码为剥离网卡寄存器细节、用于精确演示延迟核算、转发表自学习、前缀树查找与选路决策的教学示意模型。本小节按“网络体系概述、链路与局域网、网际编址体系、转发与路由层”四步脉络递进展开，整体逻辑结构如下图所示。

![本小节的逻辑结构导图。围绕异构物理链路如何连接百亿主机与智算节点这一核心问题，依次探讨分组交换四维延迟与沙漏协议栈、以太网成帧自学习交换与地址解析、无类域间路由最长前缀匹配与地址转换，以及数据控制平面分离与域内外路由协议，向上支撑传输层与应用层生态。](fig/roadmap.svg){width=94%}

全节第一部分将剖析分组交换取代电路交换的统计复用根基，拆解单跳延迟的四个物理分量以及流量强度逼近饱和时排队延迟的非线性发散规律，给出带宽延迟积的物理意义，并阐明网际协议（IP）作为“沙漏细腰”如何践行第 1.1 节确立的端到端系统设计原则。

第二部分将深入链路层与局域网，阐明比特流成帧、循环冗余校验（CRC）以及从早期共享总线冲突检测到现代全双工交换以太网的演进，剖析二层交换机源硬件地址自学习、泛洪与超时老化机制及虚拟局域网（VLAN）广播隔离手段，并揭示地址解析协议（ARP）如何衔接网络层逻辑地址与链路层硬件地址。

第三部分将聚焦网际层编址体系，解析第四版网际协议（IPv4）报头防环与分片机制，梳理从分类编址向无类域间路由（CIDR）可变长前缀聚合的演进，演示最长前缀匹配（LPM）与前缀树高速查找，并剖析网络地址转换（NAT）缓解地址枯竭的跨层代价以及向第六版网际协议（IPv6）的演进逻辑。

第四部分将区分路由器微秒级硬件数据平面转发与毫秒至秒级控制平面路由计算，在自治系统内部对比距离向量无穷计数缺陷与开放最短路径优先（OSPF）链路状态算法及等价多路径（ECMP）五元组哈希分流，在自治系统之间剖析边界网关协议（BGP-4）依靠路径属性防环与商业策略优先于跳数长短的工程现实。

读完本小节，读者应当能够对比电路交换与统计复用分组交换，定量计算单跳四维延迟与带宽延迟积并解释 IP 细腰沙漏架构；能够阐述以太网帧校验、二层交换机源地址自学习闭环、VLAN 广播隔离以及 ARP 跨层地址解析流程；能够运用 CIDR 前缀聚合与二进制前缀树执行最长前缀匹配，说明 NAT 五元组转换机理、跨层折中及 IPv6 报头革新；能够区分数据平面转发与控制平面路由，并解释域内 OSPF、ECMP 负载均衡与域间 BGP 路径防环及商业策略选路的协同机制（正文末尾附有简明参考解答，供学完对照自检）。

## 计算机网络概述

从信息交换的底层范式看，连接海量终端的通信网曾面临电路交换（circuit switching）与分组交换（packet switching）两条路线。传统电话网采用电路交换，通话前必须沿途预留专属的频分或时分物理信道；通话期间即便双方沉默，独享带宽也无法借给他人。面对计算机极具突发性（bursty）的流量（例如加载网页时瞬间突发下载、随后数十秒阅读期零流量），预留独享信道会令绝大部分链路时间空转浪费，且短交互前繁琐的信令建链延迟也难以承受。

现代互联网全面转向分组交换与统计多路复用（statistical multiplexing）范式。发送端将长报文切分为带有控制首部的独立数据块，统称为分组（packet）；沿途交换节点无需预留独占信道，采用存储转发（store-and-forward）方式，先将整包接收进内存缓冲区，查转发表后再送入输出链路队列按需共享整条物理带宽。只要多路独立用户的突发峰值未在同一微秒重叠，统计复用就能用远低于各用户峰值之和的骨干带宽高效承载海量并发会话。

统计复用的物理代价是分组在每跳都会经历多维延迟乃至拥塞丢包。分析一个长 $L$ 比特的分组经一段长 $d$ 米、传输速率为 $R$ 比特每秒（$\text{bps}$）的链路发往下一跳的过程，单跳总延迟 $d_{\text{nodal}}$ 由四个分量线性叠加而成

$$
d_{\text{nodal}} = d_{\text{proc}} + d_{\text{queue}} + d_{\text{trans}} + d_{\text{prop}} = d_{\text{proc}} + d_{\text{queue}} + \frac{L}{R} + \frac{d}{c}
$$

第一项是处理延迟（processing delay）$d_{\text{proc}}$，指检查差错、解析首部并查表决定出端口的耗时，专用转发芯片上通常为百纳秒至微秒级。第二项是排队延迟（queueing delay）$d_{\text{queue}}$，指输出链路繁忙时在缓冲区等待前序分组发完的随机耗时。设每秒到达队列的平均分组数为 $a$，则汇入速率与排空速率之比定义为流量强度（traffic intensity）$\rho = \frac{L a}{R}$。当 $\rho > 1$ 时队列将无界增长直至填满有限缓冲区触发丢包（packet loss）；在 $\rho < 1$ 的泊松到达等典型流量下，平均排队延迟近似按 $\frac{\rho}{1 - \rho}$ 变化。$\rho \le 0.5$ 时排队极短，一旦 $\rho$ 逼近 $1$，分母 $1 - \rho$ 趋零会使排队延迟非线性暴涨数十倍，如下图所示。

![分组交换单跳四维延迟分解与互联网 IP 细腰沙漏协议栈对照图。左栏展示处理、排队、传输与传播四项延迟分量以及流量强度逼近 1 时排队延迟的非线性发散规律；右栏展示五层参考协议栈的逐层首部封装结构与以 IP 为全局互连窄腰的沙漏体系结构。](fig/packet_delay_hourglass.svg){width=94%}

第三项是传输延迟（transmission delay，即序列化时间）$d_{\text{trans}} = \frac{L}{R}$，指网卡将 $L$ 个比特按速率 $R$ 全部推上线路的时间，取决于包长与带宽而与距离无关。第四项是传播延迟（propagation delay）$d_{\text{prop}} = \frac{d}{c}$，指比特以电磁波速度 $c$（光纤与铜缆中约为 $2 \times 10^8\text{ m/s}$）跨越距离 $d$ 的物理飞行时间，取决于地理距离而与带宽无关。若类比高速收费站，传输延迟如同收费员按验票手速放行整支车队驶入匝道的时间，传播延迟则如同首辆卡车跑完两百公里高速抵达终点的时间。

将链路速率 $R$ 与端到端往返传播时间（round-trip time，简称 RTT）相乘，即得衡量长距离高速管道容量的带宽延迟积（bandwidth-delay product，简称 BDP），满足 $\text{BDP} = R \times \text{RTT}$，代表发送端收到首比特确认前整条往返管道最多可容纳的“在途飞行比特数”。配套仓库 `code/network_layer.py` 中的 `single_hop_delay_ms` 对上述指标进行了定量核算。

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

在 `10 Gbps` 光纤上发送 `1500` 字节分组跨越 `1000 km` 时，传输延迟仅 `1.2` 微秒，单向传播延迟达 `5` 毫秒，往返 `10 ms` 管道的带宽延迟积为 `12.5 MB`（跨洲 `100 Gbps`、`100 ms` 链路则达 `1.25 GB`）。第 4.2.2 节的传输层必须维持至少一个带宽延迟积的未确认在途窗口才能填满高速管道。

为驾驭从光电信号到全球应用的跨度，网络协议按分层原则组织为协议栈（protocol stack）。相比七层开放系统互连（OSI）模型，实际主导互联网落地的是传输控制协议与网际协议（TCP/IP）体系，教学常归纳为五层参考栈（自底向上为物理层、链路层、网络层、传输层与应用层）。发送端自顶向下执行封装（encapsulation），应用报文（message）经传输层添加端口与序号首部成为报文段（segment），经网络层添加全局逻辑地址首部成为数据报（datagram），再经链路层添加硬件地址首部与校验尾部成为帧（frame）送上物理介质；二层交换机与三层路由器分别只解封至帧头与数据报首部，目的主机再逐层向上执行解封装（decapsulation）还原应用报文。

如前图右栏所示，互联网协议栈呈“沙漏”（hourglass）形态，第三层网际协议（Internet Protocol，简称 IP）是承上启下的唯一窄腰[^cerf-kahn-1974]。沙漏下方兼容铜线以太网、光纤、Wi-Fi 与蜂窝网等异构介质，沙漏上方支撑 TCP、UDP、QUIC（第 4.2.2 节）及 HTTP、DNS 等丰富应用（第 4.2.4 节），新介质与新应用均围绕 IP 单点对接而免于两两适配。

[^cerf-kahn-1974]: 见温顿·瑟夫（Vinton G. Cerf）与罗伯特·卡恩（Robert E. Kahn）1974 年发表于《IEEE Transactions on Communications》的奠基论文《A Protocol for Packet Network Intercommunication》。

IP 窄腰严守第 1.1 节的端到端系统设计论点，只提供无连接“尽力而为”（best-effort）单包投递，不维护端到端会话状态。核心路由器的无状态极简化支撑了太比特级线速转发与故障瞬时绕行，而丢包重传、字节流保序、拥塞控制与加密验证则交由源宿主机传输层与应用层兜底。

## 链路层与局域网

网络层下方的链路层（data link layer）负责将数据报穿过**单段直连物理链路**送达相邻节点。链路层首先通过成帧（framing）划定包边界。以有线局域网与数据中心标配的以太网（Ethernet，IEEE 802.3）为例，帧前同步前导码之后的以太网 II 帧包含 6 字节目的地址、6 字节源地址、2 字节上层类型字段（EtherType，如 `0x0800` 为 IPv4、`0x86DD` 为 IPv6、`0x0806` 为 ARP）、46 至 1500 字节标准最大传输单元（Maximum Transmission Unit，简称 MTU）载荷，以及末尾 4 字节帧校验序列（Frame Check Sequence，简称 FCS）。

为检测链路电磁噪声引发的比特翻转，帧尾采用 32 位循环冗余校验（Cyclic Redundancy Check，简称 CRC-32）。发送网卡将帧比特串视作模 2 有限域（加减法即按位异或）多项式，除以标准约定的 33 位生成多项式后把 32 位余数填入 FCS；接收网卡用同一多项式做模 2 除法，余数非零即静默丢弃坏帧。有线以太网丢弃坏帧后不做链路层重传而交高层恢复，误码率较高的 Wi-Fi（IEEE 802.11）无线链路则会叠加链路层即时确认重传以加速常见路径。

在多路访问演进上，早期同轴总线以太网将所有主机置于同一冲突域，依赖载波侦听多路访问与冲突检测（CSMA/CD）边发边听并在碰撞后二进制指数退避重试。现代以太网已全面演进为基于二层交换机的星型点对点全双工（full-duplex）链路，收发通道物理隔离，彻底消除了帧碰撞，单链路速率一路跃升至智算中心的 `400 Gbps` 与 `800 Gbps`。

链路层用烧录在网卡中的 48 位媒体访问控制地址（Media Access Control address，简称 MAC 地址，如 `aa:bb:cc:dd:ee:ff`）作为扁平硬件身份标识。主机无论迁往何处其 MAC 地址不变，因而无法做全球层级聚合，但在单个局域网（Local Area Network，简称 LAN）内，二层交换机可凭它实现零配置即插即用转发，如下图所示。

![以太网帧结构、二层交换机源 MAC 自学习闭环与 ARP 跨层地址解析流程图。顶部展示含可选 802.1Q 虚拟局域网标签的以太网帧字段；左下方展示二层交换机通过记录入帧源 MAC、泛洪未知目的帧与超时老化实现自学习单播转发；右下方展示局域网内 ARP 广播请求与单播应答如何衔接三层 IP 地址与二层 MAC 地址。](fig/l2_switch_arp.svg){width=94%}

二层交换机的转发表初始为空，全靠转发途中顺带执行的**源 MAC 自学习**（self-learning）动态填充。当一帧从入端口 $p_{\text{in}}$ 抵达时，交换芯片先淘汰超过老化阈值（aging time，常为 `300` 秒）的陈旧项，并记录 `（源 MAC -> 端口 p_in，当前时间戳）`，使主机换口后能即时刷新映射；接着查目的 MAC，若属全 `1` 广播地址 `ff:ff:ff:ff:ff:ff` 或表中未知地址，则向本广播域内除 $p_{\text{in}}$ 外的所有端口泛洪（flooding）；待目标主机回送应答后交换机习得其端口，后续双向帧均精准单播直达（若查得目的端口等于 $p_{\text{in}}$ 则直接过滤）。

为防止冗余物理链路形成环路引发无限循环的广播风暴，传统二层网运行生成树协议（Spanning Tree Protocol，简称 STP）阻塞冗余端口以剪枝成树；为隔离庞大的部门广播域，IEEE `802.1Q` 标准引入虚拟局域网（Virtual Local Area Network，简称 VLAN），在干道帧头插入含 12 位标识符 `VID` 的 4 字节标签。交换机按 `（VID, MAC）` 查表并将泛洪严格限制在同 `VID` 端口内，跨 VLAN 通信必须经三层路由器转发。配套仓库 `code/network_layer.py` 中的 `LearningSwitch` 实现了这一闭环。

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

由于网络层仅持有下一跳的 IP 地址，发帧前需在局域网内通过地址解析协议（Address Resolution Protocol，简称 ARP，IPv6 中由基于 ICMPv6 的邻居发现协议 NDP 承担）动态解析对应的 48 位 MAC 地址。每台主机与路由器在内核中都维护一张带生存期（通常数分钟至二十分钟）的本地 ARP 缓存表；当源主机 `10.0.1.2`（网卡 `aa:11`）准备发往同网段主机 `10.0.1.1` 且本地缓存未命中时，内核先将待发数据报暂存于发送队列，构造一帧目的 MAC 为全 `1` 广播地址 `ff:ff:ff:ff:ff:ff` 的 ARP 查询帧交由二层交换机在本 VLAN 内泛洪。同网段其余主机核对目标 IP 不符后直接忽略；唯独持有 `10.0.1.1` 的接口识别出本机 IP，顺带将询问方 `（10.0.1.2 -> aa:11）` 记入自身缓存，再以标准二层**单播帧**向 `aa:11` 回告自身网卡地址 `dd:99`，源主机收到后更新缓存并补齐待发帧头立即发出。

当目的 IP（如公网 `93.184.216.34`）位于远端外部子网时，源主机将目的 IP 与本机子网掩码做按位与比对即可判定目标不在本局域网内。由于二层广播帧无法跨越三层路由器边界，源主机绝不会广播查询远端服务器的 MAC，转而用 ARP 解析本子网**默认网关路由器**（default gateway，如 `10.0.1.1`）内网接口的 MAC `dd:99`，把装有远端目的 IP 数据报的以太网帧先投递给网关。网关剥去入方向帧头，查询自身 IP 转发表选定下一跳运营商接口，再用下一段链路的源宿 MAC 重新封装发走。由此可见，数据报在跨越数十跳网络途中，外层链路帧的源宿 MAC 地址每经一跳路由器都彻底改写一次，而内层 IP 首部的源宿 IP 地址（在非 NAT 的纯净路由路径上）则从源端出发直至终点始终保持不变。

## IP 编址

跨越局域网边界把全球十万级子网连为一体，依托于网际协议编址与报头契约。第四版网际协议（IPv4）采用 20 字节固定首部，前 4 字节记录版本号、首部长度、区分服务与 16 位数据报总长（上限 `65535` 字节）。为防止路由瞬态环路令数据报无限兜圈，首部设置 8 位生存时间（Time to Live，简称 TTL）字段，每经一跳路由器减 `1`；一旦归零便当场丢弃并向源端回送网际控制报文协议（Internet Control Message Protocol，简称 ICMP）超时报文（`traceroute` 工具正借发送 TTL 逐轮递增的探测包采集沿途各跳地址）。其后的 8 位上层协议号指示载荷交予何种传输协议（如 `6` 为 TCP、`17` 为 UDP），16 位首部校验和则逐跳保护 IP 首部免受比特翻转破坏。针对沿途链路 MTU 差异，IPv4 虽支持路由器途中分片与目的端重组，但核心分片严重损耗转发吞吐；现代协议栈普遍启用路径最大传输单元发现（Path MTU Discovery，简称 PMTUD），置位“不分片”（DF）标志，借沿途超限路由器回送的 ICMP 差错主动在源端收敛发包尺寸。

IPv4 使用 32 位层次化整数地址（共约 $42.9$ 亿个，点分十进制如 `203.0.113.45`）。早期分类编址硬性划分为 `/8`（A 类）、`/16`（B 类）与 `/24`（C 类）三档固定粒度，造成中等规模机构地址严重闲置与骨干路由表膨胀。1993 年落地的无类域间路由（Classless Inter-Domain Routing，简称 CIDR）[^cidr-rfc]废除固定类别，支持在任意比特位切分前缀，记作 `a.b.c.d/k`（高 $k$ 位标识子网，低 $32-k$ 位标识主机接口）。CIDR 不仅实现按需子网分配，更支持层级**路由聚合**（route aggregation），例如区域运营商可将名下二百余个连续的 `203.0.x.0/24` 子网合并为单条 `203.0.0.0/16` 向上游骨干网通告，大幅压缩全球路由表规模。

[^cidr-rfc]: 见 Vince Fuller 与 Tony Li 撰写的互联网标准 RFC 4632《Classless Inter-domain Routing (CIDR), The Internet Address Assignment and Aggregation Plan》。

当原属运营商 A（聚合块 `203.0.0.0/16`）的子网 `203.0.113.0/24` 携号迁往运营商 B 并由运营商 B 单独通告明细前缀时，远端路由器转发表中便同时存在两条高位吻合表项。为确保发往 `203.0.113.45` 的流量准确导向运营商 B，IP 转发表严格执行**最长前缀匹配**（Longest Prefix Match，简称 LPM），即在所有匹配项中选取前缀长度 $k$ 最大的最具体表项（默认路由 `0.0.0.0/0` 充当长度 `0` 的兜底项），如下图所示。

![无类域间路由聚合、前缀树最长前缀匹配与网络地址端口转换机制图。左栏展示运营商路由聚合与例外明细子网共存时，前缀树如何沿比特下行命中匹配位数最长的表项；右栏展示 NAT 边界网关通过重写源 IP 与传输层端口号并维护双向映射表实现多台私网主机共享单公网地址。](fig/cidr_lpm_nat.svg){width=94%}

为在百万级全球路由表中达成微秒级查找，路由器采用**前缀树**（Trie）组织转发表。二进制前缀树自根按目的 IP 从第 31 位到第 0 位逐比特分支，查找时最多下行 32 步并记录沿途最后一次命中的有效下一跳（高速交换芯片进一步采用一次检查 4 至 8 比特的多比特步长前缀树，或凭三态内容可寻址存储器 TCAM 单周期并行匹配）。配套仓库 `code/network_layer.py` 中的 `PrefixTrieRouter` 演示了前缀树插入与最长前缀匹配。对照配套测试 `code/test.py` 追踪查表轨迹可以直观体会其效率，当树中同时装入默认路由 `0.0.0.0/0`、聚合路由 `203.0.0.0/16`、迁移网段 `203.0.113.0/24` 以及细分机房网段 `203.0.113.128/25` 四条规则后，查找 `203.0.42.9` 时下行至第 16 层记录 `isp_a_agg`，第 17 位分支为空即刻终止并返回 `/16` 聚合出口；查找 `203.0.113.200`（末字节最高位为 `1`）时则一路穿过第 16 层与第 24 层抵达第 25 层叶节点，精准覆盖外层宽泛前缀并锁定 `/25` 机房专线出口。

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

为缓解 32 位 IPv4 地址枯竭，RFC 1918 划出 `10.0.0.0/8`、`172.16.0.0/12` 与 `192.168.0.0/16` 三块私网地址供家庭、企业与云内网重复复用，并由边界网关执行网络地址转换（Network Address Translation，简称 NAT，实为同时转换端口的 NAPT）。如前图右栏及下方 `NatGateway` 代码所示，内网主机外发连接时，NAT 网关将 `（源私网 IP, 源端口）` 改写为 `（网关公网 IP, 独立映射端口）`，重算 IP 与传输层校验和并登记双向转换表；公网回包抵达映射端口时，网关查表反向还原送回对应内网主机。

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

NAT 虽大幅延缓了 IPv4 耗尽，却付出了网络层越界篡改传输层端口、网关有状态单点脆弱以及阻断外网主动入站直连（迫使点对点应用依赖打洞与中继）的跨层代价。治本演进方案第六版网际协议（IPv6）将地址扩至 128 位（$3.4 \times 10^{38}$ 个），并将报头精简为 **40 字节定长首部**，彻底移除途中路由器分片与逐跳重算的 IP 层首部校验和，既恢复了端到端全局直达寻址，又显著提升了硬件转发效率。

## 转发与路由

现代路由器在架构上严格分离**数据平面**（data plane）与**控制平面**（control plane）。**转发**（forwarding）是单台路由器本地的数据平面动作，由专用交换芯片按硬件转发表（Forwarding Information Base，简称 FIB）在微秒内将入包搬至出端口；**路由**（routing）则是全网协同的控制平面过程，由主控 CPU（或集中式控制器）运行路由协议在毫秒至秒级收敛全网路径并向下刷写 FIB。全球互联网由逾七万个独立机构运营的**自治系统**（Autonomous System，简称 AS）拼接而成，路由体系随之划分为追求低延迟高吞吐的**域内路由**与受商业策略主导的**域间路由**两级，如下图所示。

![路由器控制与数据平面分离、域内 OSPF 等价多路径与域间 BGP 策略选路图。左栏展示毫秒级控制平面计算转发表并下发至微秒级数据平面芯片，以及脊叶网络依托 ECMP 五元组哈希分担流量；右栏展示域间 BGP-4 利用 AS_PATH 剔除环路，并按商业本地偏好优先选取免费对等路径而非跳数更少的付费转接路径。](fig/routing_ospf_bgp.svg){width=94%}

在自治系统内部，路由算法分为距离向量（Distance-Vector）与链路状态（Link-State）两类。距离向量（如早期 RIP 协议）依据理查德·贝尔曼（Richard Bellman）与莱斯特·福特（Lester Ford）提出的动态规划方程 $D_x(y) = \min_v \{ c(x, v) + D_v(y) \}$，各节点无需掌握全局拓扑，仅与直连邻居异步交换距离估值；但在链路开销突增或物理断开时，极易因“好消息传得快、坏消息传得慢”陷入交替累加的**无穷计数**（count-to-infinity）环路。举例而言，设链路 $X-Z$ 与 $X-Y$ 开销各为 $1$、$Y$ 经 $X$ 以总距离 $2$ 抵达 $Z$；一旦 $X-Z$ 突然断开，不知情的 $Y$ 仍向 $X$ 通告旧距离 $2$，诱使 $X$ 误以为可借道 $Y$ 到达 $Z$ 并把自身距离更新为 $3$ 回告给 $Y$，往复攀升直至达到协议无穷大阈值方才中止。毒性逆转（poisoned reverse，即 $Y$ 若借道 $X$ 去往 $Z$ 则对 $X$ 通告无穷大）虽能阻断双节点直接互骗，却依然无法消除三节点及以上的环状陈旧路径回流。相比之下，**开放最短路径优先**（Open Shortest Path First，简称 OSPF）等链路状态协议令每台路由器探测直连链路开销并构造链路状态通告（Link-State Advertisement，简称 LSA）向本自治系统可靠洪泛（大型骨干网可进一步划分为区域 `Area 0` 与分支区域分级汇总），所有节点拼出完全一致的全网带权有向图后，各自独立运行艾兹赫尔·迪杰斯特拉（Edsger Dijkstra）算法在 $O(|E| \log |V|)$ 时间内生成无环最短路径树，收敛迅速且彻底免除无穷计数顽疾。

在数据中心脊叶（Spine-Leaf）对称拓扑中，源宿之间常有多条等开销最短路径。路由器启用**等价多路径**（Equal-Cost Multi-Path，简称 ECMP）负载均衡，对分组五元组 `（源 IP, 目的 IP, 协议号, 源端口, 目的端口）` 计算一致性哈希值选取下一跳，既让并发多流跑满所有脊链路聚合带宽，又确保同一 TCP 连接的分组固定走同一路径以免乱序重传。配套仓库 `code/network_layer.py` 给出了收集 ECMP 下一跳的 Dijkstra 算法与五元组哈希实现。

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

跨出单一机构进入全球域间互联网后，各运营商既不愿公开内部拓扑，也不能忽视带宽结算成本。域间互联采用第四版**边界网关协议**（Border Gateway Protocol version 4，简称 BGP-4）[^bgp-rfc]，依托 TCP `179` 端口在自治系统间（eBGP）与域内（iBGP）传递可达前缀。BGP-4 采用**路径向量**（Path-Vector）机制，每条通告携带穿越过的完整自治系统序列 `AS_PATH`；任何路由器收到 `AS_PATH` 已含本网 AS 号的通告即刻丢弃，从根本上杜绝域间环路。

[^bgp-rfc]: 见 Yakov Rekhter、Tony Li 与 Susan Hares 编撰的互联网标准 RFC 4271《A Border Gateway Protocol 4 (BGP-4)》。

自治系统间主要存在客户向上游运营商付费的**转接**（Transit）与平级网络免费互换自有客户流量的**对等互联**（Peering）两类商业关系，这使 BGP **策略选路优先级高于单纯跳数最短**。导出策略遵循“山谷自由”（valley-free）准则，从上游或对等方学到的路由绝不免费转告给另一家上游或对等方；导入选路则优先比较本地商业偏好 `LOCAL_PREF`（客户链路高于免费对等如 `150`，免费对等高于付费上游如 `100`），仅在商业偏好平局时才比较更短的 `AS_PATH` 跳数，如下所示。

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

从以太网成帧校验、二层自学习交换与 ARP 解析，直到 CIDR 前缀树查找、OSPF 多路径分流与 BGP 商业策略选路，链路层与网络层携手打通了全球主机间的尽力而为分组直达管道，为第 4.2.2 节传输层在此之上营造端到端可靠字节流连接奠定了底座。

## 本节核心问题参考解答

关于统计复用分组交换、单跳四维延迟与 IP 细腰沙漏架构。电路交换预留独享信道，面对突发计算机流量会造成空闲带宽浪费；分组交换按需切分报文并存储转发，凭统计多路复用显著提升链路利用率。单跳延迟由处理延迟 $d_{\text{proc}}$、排队延迟 $d_{\text{queue}}$、传输延迟 $L/R$ 与传播延迟 $d/c$ 叠加而成；当流量强度 $\rho = La/R \to 1$ 时排队延迟非线性发散并引发丢包，带宽延迟积 $\text{BDP} = R \times \text{RTT}$ 则决定填满往返管道所需的在途窗口量。IP 沙漏窄腰践行端到端原则，以无连接尽力而为转发向下兼容异构物理介质，向上将重传保序交由主机端点传输层兜底。

关于以太网校验、二层交换机自学习闭环、VLAN 隔离与 ARP 跨层解析。以太网将数据报封装为带 48 位 MAC 地址与 32 位 CRC 校验尾的帧，现代点对点全双工交换链路彻底消除了总线碰撞。二层交换机收到入帧时记录“源 MAC 到入端口与时间戳”，对已知目的单播、对未知目的与广播帧泛洪，并凭超时老化适应主机换口；IEEE `802.1Q` 借 12 位 VLAN 标签在单台交换机上隔离多个广播域。ARP 通过二层广播查询与单播应答缓存“下一跳 IP 到 MAC”映射；跨子网通信时源主机用 ARP 解析默认网关 MAC，沿途路由器逐跳重写帧源宿 MAC，而源宿 IP（非 NAT 场景）保持端到端不变。

关于 CIDR 最长前缀匹配、前缀树查找、NAT 转换折中与 IPv6 革新。IPv4 报头借每跳递减的 TTL 阻断死循环，并用路径 MTU 发现规避核心分片。CIDR 以可变长前缀 `a.b.c.d/k` 实现层级路由聚合以压缩骨干路由表；当聚合前缀与迁移子网明细前缀共存时，路由器按最长前缀匹配（LPM）沿前缀树（或硬件 TCAM）锁定匹配位数最多的下一跳。NAT 通过双向转换表重写源私网 IP 与传输层端口号实现多机共享公网 IP，代价是跨层改写端口并阻碍外网主动直连；IPv6 以 128 位地址与移除途中分片及 IP 首部校验和的 40 字节定长首部恢复了端到端直达并加速了硬件转发。

关于数据控制平面分离、域内 OSPF 与 ECMP 以及域间 BGP 策略选路。数据平面靠专用芯片按硬件 FIB 执行微秒级转发，控制平面靠主控 CPU 运行路由协议在毫秒至秒级收敛路径并下发 FIB。域内距离向量易在断链时陷入无穷计数环路，而链路状态协议（OSPF）借洪泛 LSA 与本地 Dijkstra 算法快速生成无环最短路径树，配合 ECMP 五元组哈希兼顾同流保序与多路径满带宽分担。域间 BGP-4 凭路径向量 `AS_PATH` 当场剔除含本网编号的环路通告，并遵循山谷自由导出准则与 `LOCAL_PREF` 导入权重，令商业转接与免费对等策略优先于单纯的 AS 跳数长短。

## 参考来源

- James F. Kurose, Keith W. Ross，《Computer Networking, A Top-Down Approach》（第 8 版，中译本《计算机网络，自顶向下方法》），Pearson 出版，2021 年（分组交换四维延迟、二层自学习交换、CIDR、NAT 与 OSPF 及 BGP 核心体系来源）。
- Larry L. Peterson, Bruce S. Davie，《Computer Networks, A Systems Approach》（第 6 版开源教材），Morgan Kaufmann 出版，2021 年（沙漏协议栈、系统视角下的交换与路由分层设计来源）。
- Stanford CS144 *Introduction to Computer Networking*（Nick McKeown 与 Keith Winstein 主讲）以及 UC Berkeley CS168 *Introduction to the Internet, Architecture and Protocols*（Scott Shenker 与 Sylvia Ratnasamy 主讲）公开课程讲义（前缀树最长前缀匹配、ECMP 哈希与 BGP 商业山谷自由选路来源）。
- Vinton G. Cerf, Robert E. Kahn，《A Protocol for Packet Network Intercommunication》，发表于《IEEE Transactions on Communications》第 22 卷第 5 期，1974 年（互联网跨异构网络分组互连奠基论文）。
- Vince Fuller, Tony Li，《Classless Inter-domain Routing (CIDR), The Internet Address Assignment and Aggregation Plan》（RFC 4632，2006 年）；以及 Yakov Rekhter, Tony Li, Susan Hares，《A Border Gateway Protocol 4 (BGP-4)》（RFC 4271，2006 年）。
