# 传输层与套接字编程

当两台相距数千公里的主机跨越十余个自治系统交换数据时，底下的互联网协议（Internet Protocol，简称 IP）分组网络随时可能发生局部反常。骨干路由器输出队列会在微秒级突发流量下满溢丢包，物理链路偶发比特差错，等价多路径路由会让后发出的分组抢先抵达，链路重传还会制造重复分组，深缓冲队列更会把报文扣留上百毫秒。核心路由器为维持每秒数亿分组的线速转发，绝不在网内保存端到端会话的重传副本或顺序账本。端系统只能凭借通信两端内核或用户态库里的有限状态机、定时器与环形缓冲区，在随时可能丢包、乱序、重复与积压阻塞的不可靠分组之上，构造出严格按序、不丢不重的可靠字节流，乃至互不阻塞的多路加密并发流。

从单机视角看，IP 层仅完成了“主机到主机”的尽力交付。一台通用服务器往往并发运行着网页服务、远程终端、数据库与监控代理等数十个用户进程，目的 IP 地址只能指引分组抵达网卡，内核仍须将载荷精准派发给目标进程，并在发送方向将多进程数据复用到同一网卡。围绕进程寻址、滑动窗口重传、连接状态机、双窗口速率控制以及流式分帧与多流演进，现代传输层协议与套接字接口建立起一套严密的工程契约。

## 端口五元组多路分用与监听双队列

操作系统内核中的传输层向上承接用户进程，向下共享网络层接口。发送方向上，内核收集各进程经套接字写入的数据块，封装携带源端口与目的端口的传输层首部后交由 IP 层发出，称为多路复用（multiplexing）；接收方向上，内核查验到达分组的协议号与端口字段，定位目标套接字接收队列并转交载荷，称为多路分用（demultiplexing）。端口号为 16 位无符号整数（0 至 65535），其中 0 至 1023 为周知端口，如超文本传输协议（Hypertext Transfer Protocol，简称 HTTP）用 80、加密网页用 443、域名系统（Domain Name System，简称 DNS）用 53，由服务端显式绑定；客户端外连时由内核从高段临时端口池（如 32768 至 60999）自动分配空闲源端口。

为兼顾极简低延迟交互与可靠字节流两类诉求，传输层演化出两套核心协议，其多路分用键与监听队列结构如下图所示。

![内核按二元组分用 UDP 数据报、按五元组哈希分流 TCP 会话，并在监听句柄下维护半连接与全连接双队列。](fig/demux_listen_queues.svg){width=92%}

用户数据报协议（User Datagram Protocol，简称 UDP）[^422-rfc768-9293]在 IP 首部之上仅添 8 B 定长首部（源端口、目的端口、总长度与校验和各占 2 B）。UDP 采用无连接设计，发包前无握手协商，每次写操作原样封装成独立数据报立即发出，完整保留应用消息边界，无重传等待与发送窗口束缚。内核对 UDP 按“目的 IP 地址，目的端口”二元组分用，发往同一目的地址与 53 端口的数据报均汇入同一套接字队列。这种零建连往返、无队头停顿的特质，契合单次往返 DNS 查询、实时音视频通话，以及在用户态构建加密多流传输的快速 UDP 互联网连接（Quick UDP Internet Connections，简称 QUIC）。

[^422-rfc768-9293]: 互联网传输层双协议基石由 Jon Postel 起草的 RFC 768（UDP，1980 年）与 RFC 793（TCP，1981 年，现由 Wesley Eddy 主编的 RFC 9293 整合修订）奠定。

面向连接的传输控制协议（Transmission Control Protocol，简称 TCP）则提供全双工、可靠按序交付的连续字节流。由于 Web 服务器仅监听单个 443 端口却要并发服务成千上万条会话，内核按完整五元组“协议号 TCP，源 IP 地址，源端口，目的 IP 地址，目的端口”建立哈希索引。只要不同会话的客户端源 IP 或临时源端口有一项不同，分用器即可将到达报文段精准投递至各自独立的已连接套接字缓冲区。

服务端接纳并发连接时，内核将监听与会话读写解耦，在监听句柄 `lfd` 下维护两级握手队列。服务端绑定端口并调用 `listen(lfd, backlog)` 进入 LISTEN 状态后，新到达的同步首包 SYN 若未命中已有五元组，便挂入半连接队列（SYN Queue）进入 SYN_RCVD 状态并回发同步确认。待客户端回送第三次握手确认且核验通过，内核才将该项升级为完整传输控制块，移入全连接就绪队列（Accept Queue，上限受 `backlog` 约束）进入 ESTABLISHED 状态。用户进程调用 `cfd = accept(lfd)` 从全连接队列头部摘取就绪连接，获得专属读写句柄 `cfd`，原监听句柄 `lfd` 继续留守迎客。

针对攻击者伪造海量源 IP 倾泻 SYN 填满半连接池的 SYN 洪泛攻击（SYN Flood），现代内核启用无状态 SYN Cookie 防御。半连接池满载时内核不再分配内存，转而把时间戳、双方协商的最大报文段长度（Maximum Segment Size，简称 MSS，单个 TCP 段可承载的最大应用字节数）档位，连同五元组私密密钥算出的消息认证码编码进服务端 32 位初始序列号发回；待真实客户端回送第三次握手确认，内核由确认号减一还原并核验摘要，通过后直接在全连接队列中创建连接。反之，倘若服务端用户进程因业务线程阻塞未能及时调用 `accept` 消费，导致全连接队列积满达到 `backlog` 上限，内核默认会静默丢弃客户端发来的第三次握手确认包，迫使客户端重传该确认以待服务端腾出队列空位，避免过早向客户端承诺服务端尚无力接管的连接。此外在反向代理向固定后端节点高频建连的场景中，由于源 IP、目的 IP 与目的端口三项均已固定，单机并发连接上限便直接受限于临时源端口池的几万个槽位，这也促使生产网关广泛转向单连接多路复用。

## 滑动窗口选择性确认与超时消歧

在不可靠 IP 信道上达成不损、不丢、不重、不乱的可靠数据传输（reliable data transfer，简称 RDT），依赖四项基础机制闭环。第一是校验和（checksum），发送方对 12 B 伪首部、传输层首部及载荷按 16 位字反码求和取反，接收方验算失败即静默丢弃损坏段；第二是按字节编址的序列号（sequence number），TCP 为字节流中每个字节编排递增偏移，首部序号填写本段首字节偏移，供接收方去重并按偏移重排乱序段；第三是确认报文（acknowledgment，简称 ACK），默认用累积确认回告已连续收齐字节的下一期望序号（收妥 0 至 999 后回告 1000）；第四是重传超时（Retransmission Timeout，简称 RTO）定时器，逾时未获确认即主动重发。

若每发一段都停等确认归来再发下一段（停止等待，Stop-and-Wait），高速链路绝大部分时间将空耗在往返传播上。设单段长 $L = 12000\ \text{bit}$（1500 B）、带宽 $C = 1\ \text{Gb/s}$、往返时间（Round-Trip Time，简称 RTT，报文发出到确认归来的耗时）为 $30\ \text{ms}$，网卡发送注入耗时仅 $L / C = 12\ \mu\text{s}$，信道利用率低至
$$U_{\text{SW}} = \frac{L / C}{\text{RTT} + L / C} = \frac{0.012\ \text{ms}}{30.012\ \text{ms}} \approx 0.04\%$$
千兆干线有效吞吐仅 400 kb/s。为此必须采用流水线滑动窗口（pipelined sliding window），允许未获确认前连续拍发最多 $W$ 字节在途数据；只要 $W$ 覆盖带宽与 RTT 乘积（上例为 3.75 MB），即可填满管道使利用率逼近 100%。

流水线并发下若中途丢包，回退 N 步（Go-Back-N，简称 GBN）在接收端不设乱序缓存，一旦偏移 1000 丢失便丢弃后续已达的 2000、3000 等分段，迫使发送端超时重发整窗数据。现代 TCP 结合接收端乱序缓存与选择性确认（Selective Acknowledgment，简称 SACK，借首部扩展通告已收妥的非连续字节区间）实现选择性重传（Selective Repeat，简称 SR），其窗口四区段与快速重传时序如下图所示。

![发送滑动窗口划分为四个连续字节区段，接收端借乱序缓存回告 SACK 引导发送端仅快速重传缺失分段。](fig/sliding_window_sack.svg){width=92%}

发送方利用游标 `snd_una`（最早未确认序号）与 `snd_nxt`（下一待首传序号）将字节空间切为四段。小于 `snd_una` 为已确认释放区；`snd_una` 至 `snd_nxt` 为在途区，可凭 SACK 细分为丢失空洞与乱序已达段；`snd_nxt` 至 `snd_una + W` 为窗内待发区；窗外字节暂禁发送。在正常无丢包流水线中，接收端通常每连续收妥两枚满载 MSS 分段才回送一枚累积确认，将反向纯控制报文开销削减一半；然而一旦检测到序号跳变出现乱序空洞，接收端必须立即关闭延迟等待，每收到一枚高于期望序号的分段就当场发回一枚重复确认以尽快唤醒发送端修复。如上图下半部所示，发送端连发 1000 至 4999 四段，首段 1000 丢失，后续三段抵达后高于期望序号 `rcv_nxt = 1000`，接收端将其暂存乱序缓存并连续回发确认号 1000 附带 `SACK = [2000, 5000)` 的重复确认。发送端集齐三次重复确认即刻触发快速重传，仅补发缺失的 1000 至 1999 字节；接收端拼齐后一并交付 4000 B 连续前缀并把累积确认推进至 5000。下面的 `selective_repeat_transfer` 完整刻画了这一机制。

```python
def selective_repeat_transfer(payload, mss, window_bytes, drop_first_seqs):
    """按字节编址的流水线滑动窗口与 SACK 选择性重传端到端仿真。"""
    total = len(payload)
    snd_una, snd_nxt = 0, 0
    acked_ranges = set()
    dropped_once = set()
    rcv_nxt = 0
    rcv_buf = {}
    delivered = bytearray()
    tx_segments = 0
    retrans_segments = 0

    while snd_una < total:
        batch = []
        for seq in range(snd_una, min(total, snd_una + window_bytes), mss):
            end = min(total, seq + mss)
            if (seq, end) in acked_ranges:
                continue
            if seq >= snd_nxt or seq < snd_nxt:
                is_retx = seq < snd_nxt
                batch.append((seq, payload[seq:end], is_retx))
                if not is_retx:
                    snd_nxt = end
        for seq, chunk, is_retx in batch:
            tx_segments += 1
            if is_retx:
                retrans_segments += 1
            if seq in drop_first_seqs and seq not in dropped_once:
                dropped_once.add(seq)
                continue
            if seq >= rcv_nxt and seq not in rcv_buf:
                rcv_buf[seq] = chunk
            while rcv_nxt in rcv_buf:
                seg = rcv_buf.pop(rcv_nxt)
                delivered.extend(seg)
                rcv_nxt += len(seg)
        sack_blocks = sorted((s, s + len(c)) for s, c in rcv_buf.items())
        snd_una = rcv_nxt
        for s, e in sack_blocks:
            acked_ranges.add((s, e))

    return {
        "delivered": bytes(delivered),
        "tx_segments": tx_segments,
        "retrans_segments": retrans_segments,
    }
```

将 192 B 载荷按 16 B 切为 12 段、窗口设为 64 B 并丢弃偏移 16、80、96 三段时，若仅靠传统累积确认，发送端面对停留在 16 的确认号无法知晓后续 32、48、64 是否安然抵达，要么每轮往返保守补发一段，要么盲目重发整窗造成带宽浪费。启用 SACK 后，上述函数依据接收端反馈的 `sack_blocks` 集合精确登记 `acked_ranges`，在窗口滑动全程总共仅拍发 15 枚分段，恰好只为丢失的 3 个空洞执行精准补发，对已收妥分段做到零冗余重传。

当整窗尾包丢失无法凑满三次重复确认时，仍须靠 RTO 定时器兜底。RTO 过短会诱发伪重传风暴，过长则令恢复迟钝。RFC 6298 采用自适应平滑估算与 Karn 消歧规则[^422-jacobson-karn]，如下图所示。

[^422-jacobson-karn]: 自适应往返偏差追踪由 Van Jacobson（ACM SIGCOMM，1988 年）提出，重传确认时间消歧由 Phil Karn 与 Craig Partridge（ACM SIGCOMM，1987 年）确立，现标准化于 RFC 6298。

![重传报文段的确认存在首传与重传归属歧义，RFC 6298 仅采信纯净样本更新均值偏差并配合超时翻倍退避。](fig/rto_karn_estimator.svg){width=92%}

内核对未经重传的纯净往返样本 $R$ 采用指数加权移动平均（exponentially weighted moving average，简称 EWMA，按固定权重融合新观测并指数衰减历史记忆的递推滤波）维护平滑往返时间（Smoothed Round-Trip Time，简称 SRTT）与往返时间平均偏差（Round-Trip Time Variation，简称 RTTVAR）。首笔样本取 $\text{SRTT} = R$、$\text{RTTVAR} = R / 2$；后续样本按 $\beta = 1/4$、$\alpha = 1/8$ 递推
$$\text{RTTVAR} \leftarrow (1 - \beta)\,\text{RTTVAR} + \beta\,|\text{SRTT} - R|, \qquad \text{SRTT} \leftarrow (1 - \alpha)\,\text{SRTT} + \alpha\,R$$
结合时钟粒度 $G$ 留出四倍波动裕度给出超时阈值
$$\text{RTO} = \text{SRTT} + \max(G,\, 4 \times \text{RTTVAR})$$

若分段在 $t_0$ 首传、$t_1$ 超时重传并在 $t_2$ 收到同序号 ACK，发送端无法分辨该 ACK 归属 $t_0$ 首传（真实长往返）抑或 $t_1$ 重传（表面短间隔）。Karn 规则以两条准则消除歧义，一是凡经历重传的分段，其确认样本一律禁止更新 SRTT 与 RTTVAR；二是每次连续超时直接将当前 RTO 翻倍指数退避，直至新分段一次成功获确认再恢复常规估算。`RtoEstimator` 类实现了该闭环。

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

首笔纯净样本 100 ms 给出 $\text{RTO} = 300\ \text{ms}$，次笔 120 ms 因均值微升至 $102.5\ \text{ms}$、偏差收敛至 $42.5\ \text{ms}$ 而使 RTO 收紧到 $272.5\ \text{ms}$；随后标记 `is_retrans=True` 的 15 ms 重传回执被 Karn 规则拒之门外，保护 SRTT 免遭虚假短延迟污染，连续超时退避则将 RTO 翻倍推升至 $545.0\ \text{ms}$（最高封顶于 60 s 以免长久挂死）。现代操作系统内核还在 TCP 首部普遍启用时间戳扩展选项，发送方在每枚报文段写入当前单调时钟值，接收方在确认段中原样回显该时钟值，使发送端即便面对重传段也能直接用当前时刻减去回显戳记算出无歧义的真实往返耗时，与 Karn 指数退避共同筑牢超时估算防线。

## 三次握手防重连与四次挥手状态机

TCP 首部序列号与确认号各宽 32 位，构成 $0$ 至 $2^{32} - 1$（约 4.29 GB）的模 $2^{32}$ 环形空间。新连接严禁固定从 0 起步，双方必须各自生成随机化的初始序列号（Initial Sequence Number，简称 ISN）。随机化 ISN 一方面防止复用相同五元组时，上一代旧连接滞留网内的游荡重复分段恰好落入新连接窗口酿成静默数据污染（现代内核用五元组加私密种子哈希叠加每 $4\ \mu\text{s}$ 递增时钟使两代序号远远错开）；另一方面抵御攻击者盲猜序号注入伪造载荷或伪造复位标志 RST 掐断会话。

双方通过三次握手同步随机 ISN 并拦截历史迟到连接，在会话结束时经四次挥手有序释放资源，状态迁移如下图所示。

![三次握手借客户端序列号核验拦截历史迟到连接，四次挥手支持半关闭续传并由主动方驻留 2MSL 兜底。](fig/handshake_teardown_fsm.svg){width=92%}

观察上图左侧可知两次握手为何不可行。若客户端早先发出的 `SYN(seq = old)` 在网内长期滞留，超时失效后才迟到抵达服务端，两次握手会让服务端回出确认后单方面建立浪费资源的僵尸连接甚至误收滞留旧数据。三次握手下，服务端收到旧 SYN 回发 `SYN+ACK(ack = old + 1)` 把最终核验权交回客户端；客户端发现 `old + 1` 不匹配当前序号，当即回发 RST 令服务端撤除半连接。唯有正常发起新连接时，第一步客户端发 `SYN(seq = x)`（占 1 个虚拟序号）入 SYN_SENT；第二步服务端回 `SYN+ACK(seq = y, ack = x + 1)` 入 SYN_RCVD；第三步客户端验明 `ack == x + 1` 入 ESTABLISHED 并回 `ACK(seq = x + 1, ack = y + 1)`（可捎带首笔请求），服务端验明 `ack == y + 1` 亦入 ESTABLISHED，双向通路与双方 ISN 全部核验闭环。

上图右侧展示了全双工四次挥手。因双向字节流彼此独立，两个方向须各自发结束标志 FIN（占 1 个序号）并获确认。第一步，主动关闭方发 `FIN(seq = u)` 入 FIN_WAIT_1。第二步，被动关闭方回 `ACK(ack = u + 1)` 入 CLOSE_WAIT 并向本端读队列投递结束符，主动方收妥确认入 FIN_WAIT_2。此时连接处于单向封口的半关闭（half-close）期，被动方在 CLOSE_WAIT 仍可持续向 FIN_WAIT_2 发送剩余响应数据。第三步，被动方写完数据调用关闭，发出反向 `FIN(seq = w, ack = u + 1)` 入 LAST_ACK。第四步，主动方回末次 `ACK(ack = w + 1)`，被动方收妥即刻销毁控制块归于 CLOSED；主动方则必须迁入 TIME_WAIT 强制驻留两倍最大报文段生存时间（Maximum Segment Lifetime，简称 MSL，分组在网内最长存活时间，Linux 固定 $2\,\text{MSL} = 60\ \text{s}$）后方可归于 CLOSED。

主动关闭方驻留 TIME_WAIT 满 $2\,\text{MSL}$ 承担两项刚性使命。第一是兜底末次 ACK 丢失，若第四步 ACK 途中丢失，LAST_ACK 态的被动方会超时重传 FIN；主动方保留状态即可补发 ACK 助对端正常关闭，若提前回 CLOSED 则会回发异常 RST 令对端误报错。第二是令本次连接所有迟到游荡分段在网内彻底消亡，去程残余段与回程响应最多各活 $1\,\text{MSL}$，冻结五元组满 $2\,\text{MSL}$ 可确保下代新连接绝无旧幽灵字节干扰。在 10 Gb/s 乃至 100 Gb/s 高速链路上，32 位 4.29 GB 序列号空间在数秒内便会回绕一圈，远短于 60 s 的 $2\,\text{MSL}$ 周期，内核为此借助首部单调递增时间戳实施防序列号回绕保护（Protection Against Wrapped Sequences，简称 PAWS），直接丢弃时间戳早于近期报文的同序号旧包。工程排障时还需严格区分 TIME_WAIT 与 CLOSE_WAIT 积压的成因。机器上出现成千上万条 TIME_WAIT 属于高频主动断连后的正常协议保护，可通过复用长连接池、令客户端担当主动关闭方以及在服务端开启 `SO_REUSEADDR` 支持快速重启绑定来化解；反之，一旦监控发现服务端淤积大量长期不散的 CLOSE_WAIT 连接，则几乎总是应用层代码缺陷所致，即本端 `recv` 读到空串获知对端关闭后，业务代码遗漏了调用 `close` 关闭句柄，导致内核迟迟发不出第三步反向 FIN，最终耗尽进程文件描述符配额。

## 接收通告流控与拥塞控制演进

滑动窗口发送上限受两处正交物理瓶颈制约。流量控制（flow control）匹配单对收发主机的消费速率，防快发送端冲爆慢接收端的内核套接字缓冲；拥塞控制（congestion control）匹配海量并发流与共享骨干链路的转发容量，防多主机同时倾泻数据挤垮中间路由器队列。任何时刻，发送端在途未确认字节量受本地拥塞窗口（congestion window，简称 cwnd）与对端通告接收窗口（receive window，简称 rwnd）较小值约束
$$\text{FlightSize} = \text{snd\_nxt} - \text{snd\_una} \le \min(\text{cwnd},\, \text{rwnd})$$
双窗口协作与两代拥塞控制算法在深缓冲链路上的轨迹对比如下图所示。

![发送在途量受接收通告窗口与拥塞窗口共同约束，BBR 追踪带宽延迟积消除了丢包锯齿诱发的深队列膨胀。](fig/flow_aimd_bbr.svg){width=92%}

接收端流控账目透明。设内核接收缓冲总容量为 $R_{\text{buf}}$、待应用 `recv` 读走的积压量为 $B_{\text{unread}}$，接收端每次随 ACK 在首部 16 位窗口字段回告剩余空闲 $\text{rwnd} = R_{\text{buf}} - B_{\text{unread}}$（配握手协商的窗口缩放因子左移最高 14 位可达 1 GiB）。当接收进程卡顿令 $\text{rwnd} = 0$ 时发送端暂停常规发包。为防稍后接收端读空缓冲发出的纯开窗 ACK 途中丢失造成双方永久互等死锁，发送端获知零窗口后即启动持续定时器（Persist Timer），周期性发送 1 B 零窗口探测段迫使对端重报最新窗口；接收端则等空闲凑满 1 个 MSS 或半座缓冲才正式开窗，规避每包仅运几字节的糊涂窗口综合征。

公网路由器不直接签发剩余队列账单，经典丢包反馈算法 TCP Reno 与 CUBIC[^422-cc-bbr] 借慢启动阈值 ssthresh 按四阶段伸缩 cwnd。

[^422-cc-bbr]: 慢启动与快速恢复规范见 RFC 5681；CUBIC 由 Sangtae Ha、Injong Rhee 与 Lisong Xu（ACM SIGOPS OSR，2008 年）提出；缓冲区膨胀分析见 Jim Gettys 与 Kathleen Nichols（CACM，2012 年）；BBR 由 Neal Cardwell、Yuchung Cheng、C. Stephen Gunn、Soheil Hassas Yeganeh 与 Van Jacobson（ACM Queue，2016 年）发表。

慢启动（Slow Start）阶段 cwnd 从小初值（现代 Linux 默认 10 个 MSS）起步，每收一枚新数据 ACK 加 1 个 MSS，每轮 RTT 翻倍指数攀升。当 $\text{cwnd} \ge \text{ssthresh}$ 转入拥塞避免（Congestion Avoidance），每轮完整 RTT 仅线性加 1 个 MSS。遇丢包时区分轻重信号，收到连续三次重复确认表明管道仍畅通、仅个别段脱落，立即执行快速重传与快速恢复，将 ssthresh 与 cwnd 乘性折半（$\text{ssthresh} \leftarrow \text{cwnd} / 2$）直接衔接线性爬坡，形成加性增乘性减（Additive-Increase Multiplicative-Decrease，简称 AIMD）公平锯齿；唯当重度拥塞触发 RTO 超时，才将 ssthresh 折半并把 cwnd 打回 1 个 MSS 重新慢启动。针对跨洲高速长肥管道下线性爬坡过慢，Linux 默认 CUBIC 改用距上次丢包时间 $t$ 的三次函数 $W(t) = C(t - K)^3 + W_{\max}$，折半后迅速逼近历史峰值 $W_{\max}$，在峰值附近放平斜率稳健试探后再加速上探。

然而以溢出丢包作为唯一减速信号，在现代深缓冲路由器上会诱发严重的缓冲区膨胀（Bufferbloat）。设瓶颈带宽为 $\text{BtlBw}$、空队列物理传播往返为 $\text{RTprop}$，其乘积为带宽延迟积（Bandwidth-Delay Product，简称 BDP），即 $\text{BDP} = \text{BtlBw} \times \text{RTprop}$。在途量恰等于 1 个 BDP 时瓶颈网卡已 100% 满载且排队为零；超 1 个 BDP 的在途字节无法提升分毫吞吐，全数淤积在深队列中化作数百毫秒排队延迟，而 AIMD 必须把数十倍 BDP 的深队列彻底灌满溢出才肯折半。

现代传输层沿两条路径根治缓冲膨胀。一是显式拥塞通知（Explicit Congestion Notification，简称 ECN），路由器在浅队列警戒位直接于 IP 首部打标并由接收端回传，引导发送端零丢包提前缩窗。二是发送端模型驱动的瓶颈带宽与往返传播时间算法（Bottleneck Bandwidth and Round-trip propagation time，简称 BBR），分别用时间窗独立追踪近期最大交付速率 $\widehat{\text{BtlBw}}$ 与最小往返 $\widehat{\text{RTprop}}$，借步调器按 `[1.25, 0.75, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0]` 八拍增益循环（上探带宽、排空微队列、六拍定速巡航），将在途量精准锚定在 $\widehat{\text{BDP}} = \widehat{\text{BtlBw}} \times \widehat{\text{RTprop}}$ 附近。下面代码展示了 BBR 的探测锚定逻辑。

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

在瓶颈每轮 10 包、传播往返 40 ms（BDP 为 10 包）、深队列 30 包的链路上，Reno 稳态吞吐虽达 10.0 包每轮，却因反复将队列灌满到 40 包溢出才折半，令稳态平均往返恶化至 121.40 ms；BBR 保持 9.80 包每轮高吞吐的同时将平均往返压制在 40.80 ms，排队延迟消减近九成九。若人为把接收端通告窗口 `rwnd_pkts` 收紧至 4 包（小于路径 BDP 10 包），两类算法的实际吞吐均被严格限制在每轮 4.0 包以内。为了避免默认过小的固定接收缓冲区卡住跨洲高带宽连接，现代内核普遍启用接收缓冲区自动调优机制，依据实时测得的连接交付速率与 RTT 动态将 $R_{\text{buf}}$ 从数十千字节平滑扩容至数兆字节，让 `rwnd` 自动追随路径 BDP 演进；而当底层路由切换导致真实传播延迟增大、长达 10 s 未刷出更低往返样本时，BBR 还会短暂进入最小往返探测态，主动将目标在途量压低至 4 包持续 200 ms 以排空沿途队列，重新校准纯净的 $\widehat{\text{RTprop}}$ 基线。

## 套接字缓冲区边界、流式分帧与多流复用

操作系统将协议栈封装于内核，向进程暴露可移植操作系统接口（Portable Operating System Interface，简称 POSIX）套接字系统调用[^422-stevens-unp]。每个套接字在进程内表示为整数文件描述符（file descriptor，简称 fd），其内核收发缓冲边界与字节流分帧机制如下图所示。

[^422-stevens-unp]: 跨平台套接字接口源于 4.2BSD（1983 年）；缓冲区契约、半关闭、流式分帧与 Nagle 调优详析参见 W. Richard Stevens 等《UNIX Network Programming, Volume 1》（第 3 版，2003 年）与 John Nagle（RFC 896，1984 年）。

![套接字读写系统调用以内核收发缓冲区为阻塞边界，应用层借 4 字节大端长度前缀与循环读取还原无边界流。](fig/socket_buffer_framing.svg){width=92%}

围绕上图左侧的用户态与内核边界，须严守三项契约。第一，`send(cfd, buf, 4096, 0)` 返回 4096 仅代表字节已拷入本机内核发送缓冲 `SO_SNDBUF`，绝不代表对端已收妥；发送缓冲满时阻塞套接字挂起睡眠，非阻塞套接字仅拷入部分字节返回短计数或直接回 `EAGAIN`。第二，`recv(cfd, buf, 4096, 0)` 在内核接收缓冲 `SO_RCVBUF` 有任意就绪字节时立即拷回并返回实际字节数，缓冲为空时阻塞挂起或回 `EAGAIN`；仅当收妥对端 FIN 且读尽前序字节才返回空串 `b""` 表示文件结束符（End of File，简称 EOF）。关闭时 `close(cfd)` 仅递减句柄引用计数，归零前不发 FIN；而 `shutdown(cfd, SHUT_WR)` 无视引用计数直接排空发送缓冲发出 FIN 进入半关闭，保留本端读通路收完剩余响应。

第三项核心契约源于 TCP 无消息边界连续字节流（unstructured byte stream）规范。发送端先后写入 300 B 消息 A 与 500 B 消息 B，内核完全有权按 MSS、可用窗口与网卡卸载硬件任意合并或切分，令单次 `recv` 读出跨消息的 440 B 或拆成多段零星返回；所谓“TCP 粘包”实为无边界字节流的固有语义。要在流上承载远程过程调用（Remote Procedure Call，简称 RPC）等离散报文，应用层必须显式设计分帧（framing）规程。常见分帧思路有三类，定长记录法强求每条报文填充至固定字节数，在变长负载下严重浪费带宽；特殊分隔符法（如文本协议用回车换行切分首部）则要求逐字节扫描载荷并对正文中巧合出现的分隔字节做转义编码，解析开销随负载增大线性攀升；工业界二进制协议最推崇的则是定长长度前缀分帧，每帧固定冠以 4 B 网络大端无符号整数标明载荷长度 $N$，后随 $N$ 字节原始二进制载荷。接收端无需扫描转义，先循环读满 4 B 解出 $N$ 即可一次性分配目标内存，再循环读满精确的 $N$ 字节还原整帧，若半途遇 `b""` 立即抛出截断异常防止半包流入业务层，如下列代码所示。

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

`send_frame` 特意在用户态合并头与载荷做单次写入（大对象可用 `writev` 聚集提交），配合 `TCP_NODELAY` 规避了 Nagle 算法与延迟确认（Delayed ACK）叠加的尾延迟陷阱。Nagle 规定仍有在途未确认数据时，后续不足 1 个 MSS 的小写入暂扣发送缓冲等前序 ACK 归来再发；延迟确认则在无反向数据可捎带时推迟最多 40 ms 或等第二段到达才回 ACK。若分两次 `send` 先写 4 B 头再写 80 B 短体，首段发出后服务端延迟确认苦等第二段不回 ACK，客户端 Nagle 因首段未确认死扣第二段不发，形成双向互等僵局，每笔请求白白硬扛 40 ms 超时尾延迟。因此低延迟服务均须合包提交并开启 `TCP_NODELAY` 禁用 Nagle。凭借这套“4 B 大端长度头加循环精确读取”的对称状态机，哪怕发送端在极端网络条件下先把前几条短帧连同下一帧的前半截长度头粘连成 29 B 一次性涌入，紧接着又把后续包含零长度空帧与任意二进制字节（如含 `0x00` 或换行符的张量块）的流按每次 3 B 极度碎片化拆散投递，接收端 `recv_frame` 依然能够逐帧精确剥离还原，不受底层分组切分形态的丝毫干扰。

即便完成流式分帧，当单条 TCP 连接并发承载数十条应用逻辑流（如 HTTP/2）时，内核字节流仍受制于跨流队头阻塞与串行握手延迟，推动传输层向基于 UDP 的用户态 QUIC（HTTP/3 传输底座）[^422-quic-rfc9000]演进，如下图所示。

[^422-quic-rfc9000]: QUIC 源于 Google 线上实践（Adam Langley 等，ACM SIGCOMM，2017 年），现标准化为 IETF RFC 9000 与 RFC 9001（2021 年）。

![单条 TCP 连接因任意分段丢失引发跨流队头阻塞，用户态 QUIC 在 UDP 之上实现独立多流交付与低往返加密建连。](fig/tcp_hol_vs_quic.svg){width=92%}

在单条 TCP 字节流中，内核不感知上层逻辑流边界，流 1 的分段一旦丢失卡住全局 `rcv_nxt`，即便流 2 与流 3 的分段早已完好抵达接收缓冲，也必须排队苦等流 1 重传补齐空洞，造成一条流丢包拖累全连接停摆的队头阻塞；此外 TCP 三次握手（1 RTT）与安全传输层协议（Transport Layer Security，简称 TLS）密钥协商（1 至 2 RTT）串行叠加，需 2 至 3 个 RTT 才发得出首笔业务数据，且深嵌操作系统内核与运营商中间件的 TCP 首部极难快速升级新特性。QUIC 借道无连接 UDP 数据报，在用户态运行库中为每条逻辑流维护独立偏移序号、接收缓冲与单流加连接双级流量控制，同时采用每次重传严格单调递增的全新数据包编号，从协议层彻底消除了前文所述的 Karn 重传确认时间歧义；当流 1 的数据包丢失时，仅流 1 自身暂停等待重传，同一时刻已达的流 2 与流 3 分段立即按各自流内顺序直接交付应用处理。与此同时，QUIC 将传输参数协商与 TLS 1.3 密钥交换深度融合，首次访问陌生服务器仅需 1-RTT 即可同包完成可靠建连与首部载荷全加密，复用缓存会话票据更可实现 0-RTT 建连（首枚握手包即捎带加密业务请求，服务端需对 0-RTT 请求保证幂等以防重放），并凭借与网络地址解耦的连接标识符取代传统五元组绑定，让移动终端从无线局域网切换至蜂窝网络导致源 IP 与端口剧变时，无需任何重握手即可无缝保持既有加密流续传。

纵观单连接内部机制，阻塞式 `accept` 与 `recv_exact` 虽直观清晰，但单线程一旦在某条空闲连接的 `recv` 上挂起，便无法响应其他连接；若为十万条绝大部分时间处于静默等待的长连接各派生一个内核线程，栈内存与上下文切换开销将直接压垮主机。如何在少量工作线程上借非阻塞套接字与事件通知同时高效调度十万级并发连接，正是下一小节输入输出多路复用与异步编程模型的核心议题。

## 参考来源

| 文献与标准 | 核心内容与对应机制 |
|---|---|
| James F. Kurose, Keith W. Ross，《Computer Networking, A Top-Down Approach》（第 8 版），Pearson，2021 年 | 第 3 章传输层多路分用、可靠数据传输、回退 N 步与选择性重传、TCP 连接与拥塞控制体系 |
| Larry L. Peterson, Bruce S. Davie，《Computer Networks, A Systems Approach》（第 6 版），Morgan Kaufmann，2021 年 | 端到端滑动窗口设计、自适应重传定时器估算、接收通告流控与拥塞避免系统级剖析 |
| W. Richard Stevens, Bill Fenner, Andrew M. Rudoff，《UNIX Network Programming, Volume 1》（第 3 版），Addison-Wesley，2003 年 | POSIX 套接字生命周期、双监听队列、TIME_WAIT 工程意义、半关闭、字节流分帧与 `TCP_NODELAY` 调优 |
| Jon Postel（RFC 768，1980 年）；Wesley Eddy 编（RFC 9293，2022 年）；Vern Paxson 等（RFC 6298，2011 年）；Mark Allman 等（RFC 5681，2009 年） | IETF 互联网传输核心标准，涵盖 UDP 数据报、TCP 统一规范、RTO 平滑估算与 Karn 消歧、慢启动与快速恢复 |
| Van Jacobson，《Congestion Avoidance and Control》，ACM SIGCOMM，1988 年；Neal Cardwell 等，《BBR, Congestion-Based Congestion Control》，ACM Queue，2016 年 | 经典丢包反馈拥塞控制奠基论文，以及针对深缓冲队列膨胀的模型驱动带宽延迟积探测算法 BBR |
| Jana Iyengar, Martin Thomson 编，《QUIC, A UDP-Based Multiplexed and Secure Transport》（RFC 9000），IETF，2021 年 | 基于 UDP 的用户态多流独立交付、单调包号无歧义确认、连接迁移与 1-RTT/0-RTT 融合加密握手标准 |
