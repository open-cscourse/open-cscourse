# 传输层与套接字编程

在第 4.2.1 节介绍的网络层体系中，互联网协议（Internet Protocol，简称 IP）依靠无状态分组交换连接异构局域网，提供“主机到主机”（host-to-host）的尽最大努力交付（best-effort delivery）服务。然而一台通用计算机往往并发运行着网页浏览器、远程终端与数据库等数十个用户进程（第 4.1 节），仅凭目的 IP 地址只能将分组送达主机网卡，内核仍无法判定应将载荷交给哪个进程；同时，跨自治系统的路由器队列可能因突发流量满溢而丢包，物理链路偶发残余比特翻转，多路径路由还会导致分组乱序或重复。如何在不可靠的主机级网络层之上扩展出“进程到进程”（process-to-process）的多路复用通道，按需提供不丢不重不乱的可靠字节流，在保护接收端内存与中间路由器队列的前提下跑满链路带宽，并通过清晰的系统调用交付给应用开发者，正是本小节探讨的核心问题。

为避免术语混淆，本小节预先明确三点表述约定。第一，应用层离散交互单元称为“消息”（message），传输层封装首部后在面向连接通道中称为“报文段”（segment）、在无连接通道中称为“用户数据报”（user datagram），网络层封装单元称为“IP 分组”；第二，传输控制协议的序列号直接对应用字节流中的**每一个字节**编址，区别于按包计数的分组序号；第三，配套仓库 `code/transport_socket.py` 既含自包含协议仿真器，也含调用操作系统真实回环套接字的分帧验证程序。全节按四步脉络递进展开，整体逻辑结构如下图所示。

![本小节的逻辑结构导图。围绕如何将主机级无状态分组转发扩展为进程间可靠字节流并兼顾接收缓冲安全、共享链路公平与编程清晰这一核心问题，依次剖析多路复用与滑动窗口可靠传输、TCP 连接建立释放有限状态机、接收端流量控制与网络拥塞控制演进，以及 POSIX 套接字生命周期与字节流分帧实践。](fig/roadmap.svg){width=94%}

第一部分将阐述端口号多路复用与解复用机制，对比无连接用户数据报协议与面向连接传输控制协议的五元组定位规则，推演校验和、按字节序列号、累积与选择性确认以及自适应重传超时估算原理，并对比停止等待与流水线滑动窗口的信道利用率。

第二部分将剖析模 $2^{32}$ 循环序列号空间与随机初始序列号的安全价值，追踪三次握手在内核半连接队列与全连接队列间的流转及无状态防御机制，并拆解全双工四次挥手独立半关闭流程与主动关闭方驻留两倍最大报文段生存时间的双重保障。

第三部分将严格区分防接收端内核缓冲溢出的流量控制与防中间路由器队列崩溃的拥塞控制，说明接收窗口通告与零窗口探测闭环，剖析丢包反馈算法在深缓冲路由器下的缓冲区膨胀病灶，并阐明显式拥塞通知与基于带宽延迟积测量的模型驱动控制原理。

第四部分将梳理可移植操作系统接口（Portable Operating System Interface，简称 POSIX）套接字全生命周期与双文件描述符分工，从无消息边界字节流语义出发破除所谓“粘包缺陷”误解，给出定长长度前缀分帧与循环完整读写实现，并揭示小包攒批与延迟确认互锁引发尾延迟的机理及调优策略。

读完本小节，读者应当能够解释五元组解复用原理，推导平滑往返时间、重传超时阈值与重传消歧规则，区分回退 N 步与选择性重传；能够复述三次握手与四次挥手状态迁移，说明初始序列号随机化及主动关闭方等待两倍最大报文段生存时间的刚性理由；能够辨析流量控制与拥塞控制的正交职责，解释缓冲区膨胀成因及模型驱动算法锚定带宽延迟积的机制；能够编写严谨的长度前缀分帧收发代码，并诊断小包攒批与延迟确认互锁引起的尾延迟故障（正文末尾附有简明参考解答，供学完对照自检）。

## 传输层多路复用与可靠传输原理

操作系统内核中的传输层向上承接众多应用进程，向下共享 IP 网络接口。发送方向上，内核收集各进程经套接字写入的数据块，封装携带源与目的**端口号**（port number）的传输层首部后移交 IP 层发出，称为**多路复用**（multiplexing）；接收方向上，内核查验到达分组的传输层首部，将载荷精准派发至目标套接字接收队列，称为**多路解复用**（demultiplexing）。端口号为 `16` 位无符号整数（`0` 至 `65535`），其中 `0` 至 `1023` 为周知端口（如超文本传输协议用 `80`、安全外壳协议用 `22`、域名系统用 `53`），由服务端显式绑定监听；客户端发起通信时由内核从高段临时端口池（如 `32768` 至 `60999`）动态分配空闲源端口。

互联网传输层由两套互补协议支撑。第一套是**用户数据报协议**（User Datagram Protocol，简称 UDP）[^rfc768-793]，在 IP 之上仅添 `8 B` 定长首部（源端口、目的端口、总长度与校验和各 `2 B`）。UDP 采用无连接设计，无需握手建连，保留每次写入的消息边界，无重传延迟与发送窗口束缚。内核按**二元组** `（目的 IP 地址，目的端口）` 解复用，凡发往同一目的地址与端口的数据报均汇入同一 UDP 套接字队列，契合单次往返查询的域名系统（Domain Name System，简称 DNS）、严苛要求毫秒级实时性的音视频通话，以及在用户态自主实现加密多路流传输的快速 UDP 互联网连接（Quick UDP Internet Connections，简称 QUIC，见第 4.2.4 节）。

[^rfc768-793]: 互联网传输层双协议基石由 Jon Postel 起草的 RFC 768（1980 年）与 RFC 793（1981 年，现由 RFC 9293 整合修订）奠定；自适应往返时间偏差估算与重传消歧由 Van Jacobson（SIGCOMM 1988）及 Phil Karn、Craig Partridge（SIGCOMM 1987）提出并标准化于 RFC 6298。

第二套是**传输控制协议**（Transmission Control Protocol，简称 TCP），提供面向连接、可靠按序交付的全双工字节流。TCP 在内核中按**五元组** `（协议号 TCP，源 IP 地址，源端口，目的 IP 地址，目的端口）` 唯一标识连接。凭借完整五元组键，Web 服务器即使仅监听单个端口 `443`，只要不同客户端的源 IP 或源端口有一项不同，内核哈希表即可将成千上万条并发会话准确解复用至各自独立的已连接套接字缓冲区。

在可能差错、丢包、乱序与重复的 IP 信道上达成可靠数据传输（reliable data transfer，简称 RDT），依赖四项机制闭环。第一是**差错检测校验和**（checksum），发送方对 `12 B` 伪首部、传输层首部及载荷按 `16` 位字做反码求和取反，接收方核验失败即静默丢弃损坏段；第二是**按字节编址的序列号**（sequence number），每个报文段首部携带本段首字节在字节流中的偏移序号，供接收方去重并重排乱序；第三是**确认报文**（acknowledgment，简称 ACK），默认采用累积确认回告“已连续收妥字节的下一期望序号”（如收齐 `0` 至 `999` 时回 `ACK = 1000`），并可借首部扩展启用**选择性确认**（Selective Acknowledgment，简称 SACK），额外通告最多 `3` 至 `4` 段已收到的非连续字节块区间；第四是**重传超时定时器**（Retransmission Timeout，简称 RTO），逾时未获确认即重发。

若每发一段都停下苦等 `ACK` 归来再发下一段（**停止等待**，Stop-and-Wait），信道绝大部分时间将空耗在往返传播上。设单段 $L = 12000\ \text{bit}$（`1500 B`）、带宽 $C = 1\ \text{Gb/s}$、往返传播延迟 $\text{RTT} = 30\ \text{ms}$，发送注入耗时仅 $L / C = 12\ \mu\text{s}$，信道利用率低至
$$U_{\text{SW}} = \frac{L / C}{\text{RTT} + L / C} = \frac{0.012\ \text{ms}}{30.012\ \text{ms}} \approx 0.04\%$$
千兆链路有效吞吐仅 `400 kb/s`。为此必须采用**流水线滑动窗口**（pipelined sliding window），允许在未获确认前连续拍发最多 $W$ 字节在途数据，如下图所示。

![流水线滑动窗口按字节序列号空间、SACK 选择性重传与 RFC 6298 自适应 RTO 估算机制图。左栏展示发送方滑动窗口内已确认、在途丢失、在途乱序已达与窗内待发四类区间，以及接收端缓冲乱序分段并回传 SACK 引导发送端仅精准补发缺失段的交互时序；右栏展示基于纯净样本指数加权移动平均的 SRTT 与 RTTVAR 计算闭环，以及应对重传确认时间歧义的 Karn 双规则。](fig/reliable_sliding_window.svg){width=94%}

流水线丢包恢复分为两类策略。**回退 N 步**（Go-Back-N，简称 GBN）接收端不缓存乱序段，一旦 `seq = 1000` 丢失，后续抵达的 `2000`、`3000` 均被丢弃，发送方超时后被迫重传整窗分段。现代 TCP 结合接收端乱序缓存与 SACK 实现**选择性重传**（Selective Repeat，简称 SR），如前图左栏所示，`seq = 1000` 丢包而 `2000`、`3000` 抵达时，接收端暂存后两段并回告 `ACK = 1000, SACK = [2000, 4000)`；发送端仅精准补发 `1000` 至 `1999` 字节，补齐后接收端将连续前缀一并交付并把累积确认推进至 `ACK = 4000`。

重传超时阈值 `RTO` 过短会诱发伪重传风暴，过长则令丢包恢复迟钝。RFC 6298 采用 Jacobson/Karels 自适应估算，对单段往返样本 $R$ 同时维护指数加权移动平均（exponentially weighted moving average，简称 EWMA）的**平滑往返时间** `SRTT` 与**往返时间平均偏差** `RTTVAR`
$$\text{RTTVAR} \leftarrow (1 - \beta)\,\text{RTTVAR} + \beta\,|\text{SRTT} - R|, \qquad \text{SRTT} \leftarrow (1 - \alpha)\,\text{SRTT} + \alpha\,R$$
标准取 $\alpha = 1/8$、$\beta = 1/4$，配合时钟粒度 $G$ 给出带四倍波动裕度的超时阈值
$$\text{RTO} = \text{SRTT} + \max(G,\, 4 \times \text{RTTVAR})$$
若报文段在 $t_0$ 首传、$t_1$ 超时重传并在 $t_2$ 收到 `ACK`，由于序号相同，发送方无法区分该 `ACK` 对应 $t_0$ 首传（真实长延迟）抑或 $t_1$ 重传（表面短间隔）。**Karn 规则**以两条准则消除该时间歧义，一是凡经历重传的报文段，其确认一律禁止用于更新 `SRTT` 与 `RTTVAR`；二是每次连续超时将当前 `RTO` 指数退避翻倍。配套代码 `code/transport_socket.py` 完整实现了该估算器与 SACK 选择性重传。

```python
class RtoEstimator:
    """RFC 6298 自适应重传超时估算器（含 Jacobson/Karels 平滑与 Karn 消歧规则）。"""

    def __init__(self, clock_granularity=0.01, min_rto=0.20, max_rto=60.0):
        self.g = clock_granularity
        self.min_rto, self.max_rto = min_rto, max_rto
        self.srtt = None
        self.rttvar = None
        self.rto = 1.0

    def observe_rtt(self, sample_s, is_retrans=False):
        """采信未重传报文段的纯净往返时间样本并更新 SRTT、RTTVAR 与 RTO。"""
        if is_retrans:
            return self.rto
        if self.srtt is None:
            self.srtt = sample_s
            self.rttvar = sample_s / 2.0
        else:
            alpha, beta = 0.125, 0.25
            self.rttvar = (1.0 - beta) * self.rttvar + beta * abs(self.srtt - sample_s)
            self.srtt = (1.0 - alpha) * self.srtt + alpha * sample_s
        raw_rto = self.srtt + max(self.g, 4.0 * self.rttvar)
        self.rto = min(self.max_rto, max(self.min_rto, raw_rto))
        return self.rto

    def backoff_on_timeout(self):
        """Karn 规则指数退避，每次连续超时将当前 RTO 翻倍。"""
        self.rto = min(self.max_rto, self.rto * 2.0)
        return self.rto
```

如 `code/test.py` 核验，首笔纯净样本 `100 ms` 给出 `RTO = 300 ms`，次笔 `120 ms` 收敛至 `272.5 ms`；标记 `is_retrans=True` 的 `15 ms` 样本被 Karn 规则忽略，`SRTT` 免遭污染，超时退避则将 `RTO` 翻倍至 `545.0 ms`。在 `12` 段共 `192 B` 丢弃 `3` 段的测试中，`selective_repeat_transfer` 仅精准补发 `3` 段便无损还原数据。

## TCP 连接管理与有限状态机

TCP 首部序列号与确认号各占 `32` 位，构成 $0$ 至 $2^{32} - 1$（约 `4.29 GB`）的模 $2^{32}$ 循环序号空间。新连接建连时严禁固定从 `0` 起步，双方必须独立选取随机化的**初始序列号**（Initial Sequence Number，简称 ISN）。这源于两重安全需求，一是**隔离历史同五元组连接的迟到游荡报文段**（wandering duplicate segments），防止进程重启复用端口后将网内滞留的上一世旧包误认作新连接合法字节拼入缓冲；二是**抵御盲猜序列号伪造与复位攻击**，防止攻击者预测序号区间伪造源 IP 注入恶意载荷或发送复位标志 `RST` 掐断会话。现代内核均对五元组加秘密密钥做密码学哈希再叠加微秒单调时钟生成 ISN。

通信双方在内核传输控制块中维护严格状态机，建连**三次握手**（three-way handshake）与断连**四次挥手**（four-way teardown）如下图所示。

![TCP 三次握手双监听队列流转与全双工四次挥手状态机演化图。左栏展示客户端与监听服务端通过 SYN、SYN-ACK、ACK 三步报文同步双方随机初始序列号并完成从半连接池（或无状态 SYN Cookie）向全连接队列的晋升；右栏展示全双工独立半关闭的四步 FIN/ACK 挥手流程及主动关闭方在 TIME_WAIT 状态强制留守 2MSL 的两项刚性保障。](fig/tcp_handshake_fsm.svg){width=94%}

在左栏三次握手中，服务端进入 `LISTEN` 态并维护**半连接队列**（SYN Queue）与**全连接队列**（Accept Queue）。第一步，客户端发出同步段 `SYN(seq = x)`（消耗 `1` 个虚拟序号，协商最大报文段长度 `MSS`、窗口缩放与 SACK 选项），迁入 `SYN_SENT`。第二步，服务端将半连接项挂入半连接队列，选取独立随机初始序号 $y$ 回发 `SYN-ACK(seq = y, ack = x + 1)`，转入 `SYN_RCVD`。第三步，客户端核验 `ack == x + 1` 后迁入 `ESTABLISHED` 并回送 `ACK(seq = x + 1, ack = y + 1)`（可顺带捎带首笔应用数据）；服务端核验 `ack == y + 1` 后将条目从半连接队列晋升入全连接队列并转入 `ESTABLISHED`，等待 `accept` 摘取。若削去第三步改为两次握手，服务端既无法确认客户端接收通路完好，又会在收到客户端早先超时重传的历史迟到 `SYN` 时单方面建立浪费资源的死连接。

针对第二步半连接分配，攻击者常伪造海量源 IP 倾泻 `SYN` 塞满半连接队列拒收正常用户，即 **SYN 洪泛攻击**（SYN Flood）。现代内核启用无状态 **SYN Cookie** 防御，半连接池满载时不再分配内存，转而把时间戳、`MSS` 档位及五元组密钥消息认证码编码进服务端初始序号 $y$ 发出；待真实客户端回送第三步 `ACK` 时，由 `ack - 1` 还原核验摘要，通过后直接创建全连接入队。

因 TCP 全双工两个方向彼此独立，每个方向关闭均须单独发 `FIN`（消耗 `1` 个序号）并获确认，展开前图右栏所示的**四次挥手**。第一步，**主动关闭方**发 `FIN(seq = u)` 迁入 `FIN_WAIT_1`。第二步，**被动关闭方**回 `ACK(ack = u + 1)` 入 `CLOSE_WAIT`（向本端 `recv` 交付文件结束符），主动方获确认入 `FIN_WAIT_2`。此时连接处于单向封口的**半关闭**（half-close）期，被动方仍可在 `CLOSE_WAIT` 持续向 `FIN_WAIT_2` 发送剩余响应数据。第三步，被动方发完数据调用关闭，发出反向 `FIN(seq = w, ack = u + 1)` 入 `LAST_ACK`。第四步，主动方回送末次 `ACK(ack = w + 1)` 令被动方即刻销毁控制块归于 `CLOSED`；而主动关闭方必须迁入 `TIME_WAIT` 强制留守**两倍最大报文段生存时间**（$2\,\text{MSL}$，Maximum Segment Lifetime，Linux 固定为 `60` 秒）后方可释放五元组。

主动关闭方驻留 `TIME_WAIT` 满 $2\,\text{MSL}$ 承担两项刚性协议使命。第一是**可靠兜底末次 `ACK`**，若第四步 `ACK` 途中丢失，`LAST_ACK` 态的被动方会超时重传 `FIN`；主动方保留 `TIME_WAIT` 状态即可重发 `ACK` 助对端正常关闭（若提前销毁回 `CLOSED`，收到重传 `FIN` 会回发 `RST` 令对端误报异常）。第二是**令本连接所有迟到游荡报文段在网内自然消亡**，去程残留分段与回程残留确认最长各存活 $1\,\text{MSL}$，熬满 $2\,\text{MSL}$ 后网内绝无旧连接幽灵字节，保障后续复用五元组的新连接绝对安全。高并发短连接服务通常约定由客户端充当主动关闭方以减轻服务端 `TIME_WAIT` 积压，并在服务端设置 `SO_REUSEADDR` 支持进程快速重启绑定端口。

## 接收端流量控制与网络拥塞控制

滑动窗口允许连续注入未确认字节，但窗口上限受两处截然不同的物理瓶颈制约。**流量控制**（flow control）与**拥塞控制**（congestion control）职责完全正交，如下图所示。流量控制负责**单对收发进程的速率匹配**，防止快发送主机撑爆慢接收主机的内核套接字缓冲区；拥塞控制负责**多条并发流与共享网络路径的容量匹配**，防止海量主机同时倾泻数据打爆中间路由器队列。任何时刻，发送方允许在途未确认字节量（`snd_nxt - snd_una`）同时受接收端通告的**接收窗口** `rwnd`（receive window）与本地估算的**拥塞窗口** `cwnd`（congestion window）约束
$$\text{FlightSize} = \text{snd\_nxt} - \text{snd\_una} \le \min(\text{cwnd},\, \text{rwnd})$$

![拥塞窗口与接收窗口的双重物理约束以及丢包反馈锯齿对比 BBR 带宽延迟积锚定图。左栏展示发送端在途字节量同时受中间路由器瓶颈容量（拥塞控制维护 cwnd）与接收端内核环形缓冲区空闲空间（流量控制首部通告 rwnd）约束的正交闭环；右栏对比深队列路由器下丢包反馈型 Reno 持续填满缓冲诱发高排队延迟锯齿，以及 BBR 独立测量最大带宽与最小传播往返将步调在途量锚定在 BDP 附近的低延迟工作点。](fig/flow_congestion_control.svg){width=94%}

接收端流量控制依托 TCP 首部 `16` 位窗口字段实现。设内核接收缓冲区总容量为 $R_{\text{buf}}$、已收妥待应用 `recv` 取走的积压量为 $B_{\text{unread}}$，接收端每次随 `ACK` 回告剩余空间 $\text{rwnd} = R_{\text{buf}} - B_{\text{unread}}$（配合握手期协商的窗口缩放选项 `Window Scale` 最高左移 `14` 位扩展至 `1 GiB`）。当接收进程停滞令 $\text{rwnd} = 0$ 时，发送端暂停常规发送。为防止稍后接收端读空缓冲发出的纯窗口更新 `ACK` 在途中丢失引发双方永久互等死锁，发送端获知零窗口后必须启动**持续定时器**（Persist Timer），周期性发送 `1` 字节**零窗口探测段**（Zero-Window Probe）迫使接收端重报最新窗口；同时接收端须等腾出至少 `1 MSS` 或半个缓冲才通告非零新窗口，规避每包仅运数个字节的**糊涂窗口综合征**（Silly Window Syndrome）。

由于公网中间路由器不直接签发剩余队列账单，发送端须靠观测信号动态伸缩 `cwnd`。经典丢包反馈算法 **TCP Reno**（及高带宽改进版 **CUBIC**）[^cc-bbr] 维护慢启动阈值 `ssthresh`，按四阶段驱动 `cwnd` 演化。

[^cc-bbr]: 慢启动、拥塞避免与快速重传由 Van Jacobson 确立（RFC 5681）；Linux 默认算法 CUBIC 由 Sangtae Ha、Injong Rhee、Lisong Xu 提出（ACM SIGOPS OSR，2008 年）；针对深队列缓冲区膨胀（Jim Gettys 与 Kathleen Nichols，CACM 2012）的模型驱动算法 BBR 由 Neal Cardwell、Yuchung Cheng、C. Stephen Gunn、Soheil Hassas Yeganeh 与 Van Jacobson 在《BBR, Congestion-Based Congestion Control》（ACM Queue，2016 年）中提出。

第一阶段**慢启动**（Slow Start），新连接从较小初值（经典 `1` 至 `2 MSS`，现代 Linux 默认 `10 MSS`）起步，每收到确认新数据的 `ACK` 便给 `cwnd` 加 `1 MSS`，等价于**每轮 `RTT` 翻倍呈指数增长**以快速探明带宽量级。第二阶段**拥塞避免**（Congestion Avoidance），当 `cwnd >= ssthresh` 时改为每轮完整 `RTT` 仅线性递增 `1 MSS`。第三阶段区分轻重两类丢包信号。若连续收到**三次重复确认**（`3 Duplicate ACKs`），表明管道仍在持续送达后续分段、仅个别分段脱落，发送端当即执行**快速重传**（Fast Retransmit）与**快速恢复**（Fast Recovery），将 `ssthresh` 与 `cwnd` 乘性折半（$\text{ssthresh} \leftarrow \text{cwnd} / 2$）直接恢复线性爬坡，形成前图右栏红线所示的**加性增乘性减**（Additive-Increase Multiplicative-Decrease，简称 AIMD）公平锯齿；唯当重度拥塞触发 `RTO` 超时时，才将 `ssthresh` 折半并把 `cwnd` 打回 `1 MSS` 重新慢启动。第四阶段针对跨洲高速长肥管道下 Reno 线性爬坡过慢的瓶颈，Linux 默认 **CUBIC** 改用距上次丢包时间 $t$ 的三次函数 $W(t) = C(t - K)^3 + W_{\max}$，折半后快速逼近历史峰值 $W_{\max}$，在峰值平台附近放平斜率稳健试探后再加速上探。

然而纯丢包反馈范式在现代硬件上面临严重的**缓冲区膨胀**（Bufferbloat）。设瓶颈带宽为 $\text{BtlBw}$、无排队物理传播往返为 $\text{RTprop}$，其乘积为**带宽延迟积**（Bandwidth-Delay Product，简称 $\text{BDP} = \text{BtlBw} \times \text{RTprop}$）。当在途数据量恰好等于 `1 BDP` 时，瓶颈链路已 `100%` 满载且路由器队列为空（Kleinrock 最优工作点）；继续注入超 `1 BDP` 的字节无法提升分毫吞吐，全数淤积在深缓冲队列中化作排队延迟。商用路由器常配数十倍 `BDP` 的大内存缓冲，以丢包为唯一减速信号的 AIMD 必须把整座深队列彻底灌满溢出才折半，令往返延迟恶化至数百毫秒。

现代传输层沿两条路径根治缓冲膨胀。一是网络辅助的**显式拥塞通知**（Explicit Congestion Notification，简称 ECN），路由器在队列越过浅水位时于 IP 首部标记“遭遇拥塞”并由接收端回传，令发送端零丢包提前降窗（数据中心演化为 DCTCP，见第 4.2.5 节）。二是纯发送端模型驱动算法 **BBR**（Bottleneck Bandwidth and Round-trip propagation time），独立用滑动窗口分别追踪近期最大交付速率 $\widehat{\text{BtlBw}}$ 与最小传播往返 $\widehat{\text{RTprop}}$，借助内核步调器（pacing）按 `1.25` 上探、`0.75` 排空、`1.0` 巡航的八拍增益循环，将在途量精准锚定在 $\widehat{\text{BDP}} = \widehat{\text{BtlBw}} \times \widehat{\text{RTprop}}$ 附近。配套代码 `code/transport_socket.py` 中的 `simulate_aimd_vs_bbr` 在瓶颈带宽 `10` 包每轮、传播往返 `40 ms`（`BDP = 10` 包）、深队列容量 `30` 包的链路上对比了二者稳态指标。

```python
    # 2. 模型驱动 BBR 仿真（追踪最大交付带宽与最小传播 RTT，将步调在途量锚定在 BDP）
    est_bw, est_rt = 1.0, 1e9
    gains = [1.25, 0.75, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0]
    bbr_deliv, bbr_rtts = [], []
    for r in range(rounds):
        if r < 4:
            target = min(rwnd_pkts, int(2 ** (r + 1)))
        else:
            bdp = est_bw * (est_rt / rt_prop_ms)
            target = min(rwnd_pkts, max(1, round(gains[r % 8] * bdp)))
        inflight = min(target, btl_bw_pkts + q_cap_pkts)
        delivered = min(inflight, btl_bw_pkts)
        q_occ = max(0, inflight - btl_bw_pkts)
        rtt_now = rt_prop_ms + q_occ * ms_per_q_pkt
        est_bw = max(est_bw, float(delivered))
        est_rt = min(est_rt, rtt_now)
        bbr_deliv.append(delivered)
        bbr_rtts.append(rtt_now)
```

如 `code/test.py` 第三项测试所示，Reno 虽拿满 `10.0` 包每轮吞吐，却因灌满深队列把稳态平均往返推高至 `121.40 ms`；BBR 则在维持 `9.80` 包每轮高吞吐的同时将平均往返压在 `40.80 ms`。当收紧接收端 `rwnd_pkts = 4` 时，两类算法吞吐均被严格限制在 `4.0` 包每轮以内，印证了双窗口取小的约束关系。

## 套接字编程契约与流式分帧实践

操作系统将协议栈状态机与缓冲区封装在内核空间，向进程暴露统一的 **POSIX 套接字**（Socket）系统调用[^stevens-unp]。承接第 4.1 节虚拟文件系统抽象，每个套接字在进程内表现为一个整数**文件描述符**（file descriptor，简称 `fd`），其生命周期与分帧契约如下图所示。

[^stevens-unp]: 伯克利套接字（BSD Socket，1983 年）确立了跨平台网络编程标准；关于套接字契约、半关闭、流式分帧与 Nagle 延迟确认交互的详尽工程分析参见 W. Richard Stevens 等《UNIX Network Programming, Volume 1》（第 3 版）与 John Nagle（RFC 896，1984 年）。

![POSIX 套接字生命周期与双句柄分工、无边界字节流拆包合并及定长前缀分帧协议图。左栏展示服务端监听句柄与已连接句柄的职责分离、客户端主动建连及 shutdown 半关闭同 close 引用计数递减的区别；右栏展示应用层连续两次 send 在内核字节流中被任意合并切分的现象、4 字节大端长度前缀分帧结合循环完整读取的解法，以及 Nagle 攒小包同延迟确认互锁引发尾延迟的调优策略。](fig/socket_stream_framing.svg){width=94%}

围绕左栏系统调用序列，有四项工程契约必须严守。第一是**监听描述符与已连接描述符的职责分离**。服务端经 `socket`、`bind` 后调用 `listen(lfd, backlog)`（`backlog` 限定全连接就绪队列上限），此后监听句柄 `lfd` 专职迎客；每当客户端 `connect` 完成三次握手，服务端调用 `cfd = accept(lfd)` 从全连接队列摘出并返回一个**专属于该客户端五元组的新已连接句柄 `cfd`**，后续业务读写全在各自独立的 `cfd` 上执行。第二是 **`send` 返回值的真实语义**，`send(cfd, buf, 1000, 0)` 返回 `1000` 仅代表字节已拷入本机内核发送缓冲区（空间不足时可能仅拷入部分字节并返回短计数），丝毫不代表对端已收妥。第三是 **`close` 与 `shutdown` 的区别**，多进程共享句柄时 `close(cfd)` 仅递减内核引用计数，归零前不发 `FIN`；而 `shutdown(cfd, SHUT_WR)` 无视引用计数直接排空发送缓冲并发出 `FIN` 执行优雅半关闭，同时保留本端读通路继续 `recv` 直至读到空字节串 `b""`（文件结束符）。

第四项核心契约关乎**无消息边界字节流与所谓“TCP 粘包”迷思**。如前图右栏上半部所示，发送端连续执行 `send(MsgA_300B)` 与 `send(MsgB_500B)` 后，接收端一次 `recv(1024)` 完全可能读出 `440 B`（`MsgA` 连带 `MsgB` 前 `140 B`），或将单次大写入拆成多段零星抵达。这一现象完全源自 **TCP 无结构连续字节流（unstructured byte stream）的固有规范定义**，与协议栈缺陷无关，内核完全有权按路径 `MSS`、可用窗口与网卡卸载硬件任意合并或切分连续字节。要在字节流上承载离散应用消息（如 HTTP/2 帧或第 4.3.1 节远程过程调用报文），应用层必须显式定义**分帧格式（Framing）**。最通用的方案为**定长长度前缀分帧**（Length-Prefixed Framing），每帧以 `4 B` 网络大端序无符号整数指明载荷字节数 $N$，后接 $N$ 字节载荷；接收端通过 `recv_exact` 先循环读满 `4 B` 解析出 $N$，再循环读满 $N$ 字节还原整帧，如 `code/transport_socket.py` 所示。

```python
def recv_exact(sock, num_bytes):
    """在无消息边界的 TCP 字节流上循环读取，直至凑齐精确的 num_bytes 字节或遇对端关闭。"""
    buf = bytearray()
    while len(buf) < num_bytes:
        chunk = sock.recv(num_bytes - len(buf))
        if not chunk:
            raise EOFError(f"peer closed early after {len(buf)}/{num_bytes} bytes")
        buf.extend(chunk)
    return bytes(buf)


def send_frame(sock, payload_bytes):
    """将 4 字节大端长度前缀与有效载荷在用户态合并为单次写入，规避 Nagle 拆写互锁。"""
    header = struct.pack("!I", len(payload_bytes))
    sock.sendall(header + payload_bytes)


def recv_frame(sock):
    """先精确读取 4 字节大端长度头，再按解析出的长度精确读取完整应用层帧载荷。"""
    (length,) = struct.unpack("!I", recv_exact(sock, 4))
    return recv_exact(sock, length)
```

`send_frame` 特意在用户态将 `4 B` 头与载荷拼成单次写入（大块数据可用 `writev` 聚集提交），并配合开启 `TCP_NODELAY`，精准规避了 **Nagle 算法与延迟确认（Delayed ACK）叠加的尾延迟陷阱**。Nagle 算法规定“连接上仍有在途未确认数据时，后续不足 `1 MSS` 的小写入一律暂存缓冲等前序 `ACK` 到达再合并发出”；接收端延迟确认在无反向数据可捎带时，会推迟最多 `40 ms` 或等第二个数据包到达才回 `ACK`。若客户端分两次 `send` 先写 `4 B` 帧头再写 `80 B` 短帧体（写、写、读模式），首段 `4 B` 发出后服务端延迟确认苦等第二段才肯回 `ACK`，而客户端 Nagle 算法因首段未确认死死扣住第二段 `80 B` 不发，形成双向互等假死锁，令每笔请求白白硬扛 `40 ms` 超时尾延迟！因此低延迟交互服务（RPC、数据库、大模型流式推理）均须在用户态合包并设置 `TCP_NODELAY` 禁用 Nagle。

`code/test.py` 中的 `run_loopback_framing_demo` 在真实本地回环接口 `127.0.0.1` 上先跨帧粘连写入 `29 B`、再按每次 `3 B` 极度碎片化拆包发送，服务端经 `recv_frame` 百分之百无损还原全部消息，且在对端异常半途断开时准确抛出 `EOFError`。不过单线程阻塞式 `accept` 与 `recv_exact` 同一时刻仅能服务一条连接；面对十万级并发驻留且绝大多数时刻处于等待远端字节静默期的长连接，如何借助输入输出多路复用（如 `epoll`）与异步事件循环在单核上高效调度海量套接字，将在第 4.2.3 节深入剖析。

## 本节核心问题参考解答

关于五元组解复用、自适应重传超时估算与选择性重传机制。传输层借 `16` 位端口号将主机级通信延伸至进程级；无连接 UDP 按 `（目的 IP，目的端口）` 二元组解复用并保留消息边界，面向连接 TCP 按 `（协议，源 IP，源端口，目的 IP，目的端口）` 五元组在单监听端口下区分海量并发连接。可靠传输依赖校验和、按字节编址序列号、累积与 SACK 选择性确认及自适应 `RTO`。RFC 6298 用指数加权移动平均追踪均值 `SRTT` 与偏差 `RTTVAR` 并取 $\text{RTO} = \text{SRTT} + \max(G, 4\,\text{RTTVAR})$；Karn 规则禁止采信存在首传与重传时间歧义的重传确认样本，并在连续超时时将 `RTO` 指数退避翻倍。相比低利用率的停止等待及丢包重传整窗的回退 N 步，结合乱序缓存与 SACK 的选择性重传仅精准补发缺失字节段。

关于初始序列号随机化、三次握手防御以及 `TIME_WAIT` 等待 $2\,\text{MSL}$ 的双重理由。随机化初始序列号（ISN）既防止同五元组旧连接残留的游荡报文段落入新连接窗口污染数据，又防范盲猜序列号伪造注入或 `RST` 攻击。三次握手双向核验双方 ISN、窗口与 `MSS`；无状态 `SYN Cookie` 将连接参数与密钥消息认证码编码进服务端初始序号，待收到真实第三次 `ACK` 验证通过后再分配全连接，化解 `SYN Flood` 半连接耗尽攻击。四次挥手支持全双工独立半关闭；主动关闭方在 `TIME_WAIT` 留守 $2\,\text{MSL}$，一是兜底末次 `ACK` 丢失以重发确认响应对端重传 `FIN`（免发异常 `RST`），二是令本次连接在网内残留的所有游荡报文段在 $2\,\text{MSL}$ 内彻底自然消亡。

关于流量控制与拥塞控制分工、缓冲区膨胀成因及 BBR 原理。流量控制借首部通告 `rwnd`（配 `1 B` 零窗口持续探测防死锁）保护慢接收端内核缓冲免遭溢出；拥塞控制借 `cwnd` 保护多流共享的中间路由器队列，实际在途上限为 $\min(\text{cwnd}, \text{rwnd})$。经典 Reno/CUBIC 经慢启动、拥塞避免与三次重复 `ACK` 快速恢复（AIMD 锯齿）靠丢包感知拥塞；在深队列路由器上必须灌满整座队列溢出才减速，多余在途包无法提升早在 `1 BDP` 封顶的吞吐却化作数百毫秒排队延迟（缓冲区膨胀）。除 ECN 提前打标外，BBR 独立追踪最大交付带宽 $\widehat{\text{BtlBw}}$ 与最小传播往返 $\widehat{\text{RTprop}}$，步调控制在途量锚定在 $\text{BDP} = \widehat{\text{BtlBw}} \times \widehat{\text{RTprop}}$ 附近，兼得满带宽与低延迟。

关于套接字双句柄分工、长度前缀分帧以及 Nagle 叠加延迟确认的尾延迟调优。`listen` 监听句柄专职迎客，`accept` 为每条连接返回独立已连接读写句柄；`send` 返回仅代表拷入本机内核缓冲，`shutdown(SHUT_WR)` 可无视引用计数直接发 `FIN` 半关闭。TCP 为无消息边界连续字节流，任意合并拆分属正常规范语义，应用层须靠“`4 B` 大端长度头 + 变长载荷”配合循环 `recv_exact` 完整还原消息。分两次小 `send` 的“写、写、读”模式会令对端延迟确认与本端 Nagle 攒包双向互等触发 `40 ms` 尾延迟，须通过用户态合包/`writev` 单次提交并设置 `TCP_NODELAY` 根除。

## 参考来源

- James F. Kurose, Keith W. Ross，《Computer Networking, A Top-Down Approach》（第 8 版，中译本《计算机网络，自顶向下方法》），Pearson 出版，2021 年（第 3 章传输层多路复用、可靠数据传输、流水线滑动窗口、TCP 连接与拥塞控制经典教材）。
- Larry L. Peterson, Bruce S. Davie，《Computer Networks, A Systems Approach》（第 6 版），Morgan Kaufmann 出版，2021 年（端到端协议系统视角、自适应重传定时器、流量控制与拥塞避免机制剖析）。
- W. Richard Stevens, Bill Fenner, Andrew M. Rudoff，《UNIX Network Programming, Volume 1, The Sockets Networking API》（第 3 版，中译本《UNIX 网络编程，卷 1，套接字联网 API》），Addison-Wesley 出版，2003 年（POSIX 套接字生命周期、`TIME_WAIT` 工程意义、字节流分帧、半关闭与 `TCP_NODELAY` 权威参考）。
- IETF 核心传输标准文档，Wesley Eddy 编《Transmission Control Protocol（TCP）》（RFC 9293，修订自 Jon Postel RFC 793）；Vern Paxson 等《Computing TCP's Retransmission Timer》（RFC 6298）；Mark Allman 等《TCP Congestion Control》（RFC 5681）。
- Van Jacobson，《Congestion Avoidance and Control》，发表于《ACM SIGCOMM》，1988 年；Neal Cardwell, Yuchung Cheng, C. Stephen Gunn, Soheil Hassas Yeganeh, Van Jacobson，《BBR, Congestion-Based Congestion Control》，发表于《ACM Queue》第 14 卷第 5 期，2016 年。
