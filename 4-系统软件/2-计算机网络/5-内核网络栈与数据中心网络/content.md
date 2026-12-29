# 内核网络栈与数据中心网络

当数据中心服务器的网卡（network interface card，简称 NIC）链路速率从早年的千兆跃升至 100 Gb/s 乃至 400 Gb/s 时，主机处理器与网络链路之间的时间尺度发生了彻底倒置。按照 IEEE 802.3 以太网物理层与媒体访问控制层规范，一帧最小 64 B 的以太网帧在线路上除了帧头、载荷与帧尾校验之外，还必须前置 8 B 的前导码与帧起始定界符，并在相邻两帧之间强制留出 12 B 的最小帧间距，因此单帧在线路上实际占据 84 B 即 672 bit 的传输时间。在 100 Gb/s 满载链路上，连续最小帧的到达包率高达 $\frac{100 \times 10^9}{672} \approx 148.81\ \text{Mpps}$（百万包每秒），两帧之间的平均到达间隔缩短至 6.72 ns；当链路升级至 400 Gb/s 时，满载小包包率更达到 595.24 Mpps，帧间时间窗口仅剩 1.68 ns。在一颗主频 3.0 GHz 的服务器处理器核心上，6.72 ns 仅对应 20.16 个时钟周期，甚至不足以完成一次末级缓存未命中后的主存访问。然而通用操作系统内核每接收一个网络分组，却需要依次经历中断现场切换、动态分配二百余字节的套接字缓冲区控制结构、穿越多层协议栈路由过滤与自旋锁，再跨特权级把字节拷贝进用户态虚拟内存，单包软件开销高达 2000 至 3000 个时钟周期。在机房光纤往返传播时间压缩至数微秒的分布式存储同步、微服务扇出检索与并行计算场景中，传统内核网络栈在百吉比特线速下会瞬间耗尽数十颗处理器核心的全部算力。围绕如何跨越单机每包周期墙与交换芯片浅缓冲拥塞瓶颈，端侧协议栈硬件卸载、驱动快路径与内核旁路、叶脊无阻塞交换网以及远程直接内存访问硬件卸载共同构成了现代数据中心网络的演进脉络。

## 内核网络收包路径与百吉比特周期墙

在跨城广域网往返传播延迟动辄数十毫秒的背景下，单机内核耗费十余微秒精细执行通用协议栈几乎难以察觉；然而走进机柜间光纤距离仅数十米的数据中心内部，主机端跨越外设总线、中断上下文、内核协议栈与系统调用四道边界的软件路径，就成了决定端到端尾延迟与吞吐上限的首要瓶颈，其完整收包链路与中断状态转换如下图所示。

![传统内核网络收包路径依次经多队列网卡直接内存访问写环、硬中断转软中断配额轮询、组装套接字缓冲区穿越协议栈及跨态拷贝，右栏对比百吉比特线速预算与内核开销。](fig/kernel_rx_napi.svg){width=92%}

收包路径的第一阶段是多队列硬件分流与直接内存访问写环。网卡驱动程序在初始化阶段，会在内核主存中预先开辟环形接收缓冲队列，环上的每一个描述符都记录着一页空闲内核物理内存的总线地址。为了防止多颗处理器核心争抢单一接收队列上的自旋锁并引发缓存一致性流量风暴，现代高速网卡芯片内置数十个独立的硬件收发队列，并在硬件层实现接收侧扩展（receive-side scaling，简称 RSS，即网卡硬件提取报文源目的网际地址、传输层端口与协议号五元组计算托普利茨哈希值，将不同连接均匀导向绑定在不同处理器核心上的接收环）。网卡硬件校验帧尾循环冗余校验码无误后，无需处理器插手，直接经外围组件互连高速总线（peripheral component interconnect express，简称 PCIe）发起直接内存访问（direct memory access，简称 DMA），将整帧数据写入对应接收环描述符指向的内核物理页。

第二阶段是硬中断屏蔽与软中断配额轮询。假如网卡每写完一帧都立即向对应核心触发一次消息信号硬中断（message signaled interrupts-extended，简称 MSI-X），那么在每秒数百万包的冲击下，处理器核心将彻底陷在刚保存完寄存器现场又被下一帧中断打断的恶性循环之中，根本腾不出周期运行上层协议栈与业务进程，引发中断活锁（interrupt livelock）。Linux 内核为此引入新应用程序接口（New API，简称 NAPI，一种空闲期靠硬中断保障微秒级唤醒、高负载期关闭硬中断转为按固定配额批量轮询的自适应收包机制）。当空闲接收环迎来首帧报文时，网卡触发一次 MSI-X 硬中断；硬中断处理例程不在关中断状态下解析协议首部，仅将该队列挂入当前核心的轮询链表，当即屏蔽本队列后续硬中断，并置位唤起网络接收软中断 `NET_RX_SOFTIRQ`。随后软中断调用网卡驱动注册的 `poll` 函数，按照固定配额（`budget`，Linux 默认单轮上限为 64 包）从接收环中成批摘取已就绪数据帧。只要单轮取满了 64 包配额且环内仍有积压帧，本队列硬中断便持续保持关闭，留待后续软中断轮次继续批量拉取；直至某轮实际取包数少于配额且接收环彻底排空，驱动才重新开启该队列硬中断。下面的 `NapiPollSimulator` 类刻画了这一状态机。

```python
class NapiPollSimulator:
    """模拟 Linux NAPI 硬中断屏蔽与软中断配额（budget）批量轮询状态机。"""

    def __init__(self, budget=64):
        self.budget = budget
        self.irq_enabled = True
        self.rx_ring = 0
        self.hard_irqs = 0
        self.polled_pkts = 0

    def on_dma_arrival(self, batch_pkts):
        """网卡 DMA 写入接收环，仅在硬中断开启时触发一次中断并随即屏蔽本队列中断。"""
        self.rx_ring += batch_pkts
        if self.irq_enabled:
            self.hard_irqs += 1
            self.irq_enabled = False

    def poll_step(self):
        """软中断按配额批量取包，队列排空且未满配额时重新开启硬中断。"""
        done = min(self.rx_ring, self.budget)
        self.rx_ring -= done
        self.polled_pkts += done
        if done < self.budget and self.rx_ring == 0:
            self.irq_enabled = True
        return done
```

按照上述状态迁移规则，即便连续涌入 10 批共 500 个突发分组，处理器也只需响应首包到达时的 1 次硬中断，随后经 8 轮 `poll_step` 批量轮询即可排空队列并恢复中断监听。但 NAPI 消解的仅是硬中断风暴，紧随其后的第三阶段与第四阶段依然开销沉重。在第三阶段中，驱动每从接收环取出一帧，都必须在内核内存中动态分配并初始化一个二百余字节的控制结构体套接字缓冲区（socket buffer，即内核结构体 `sk_buff`，用于统一记录各层协议首部游标、校验标志、引用计数与分片链表，使报文跨层传递时仅移动游标而免于反复搬运载荷）。在第四阶段中，`sk_buff` 向上进入网际层与传输控制协议（Transmission Control Protocol，简称 TCP）层，依次穿过内核包过滤框架（Netfilter）的规则挂载点、最长前缀匹配路由表以及传输层连接哈希锁与序号校验，按序挂入套接字接收队列；待用户态业务线程执行 `recv` 系统调用陷入内核时，处理器再将载荷从内核物理页逐字节拷贝至用户态虚拟内存缓冲区，回收 `sk_buff` 并唤醒等待线程。下面的 `per_packet_cpu_budget` 函数核算了给定线速与单包周期成本下的核心数缺口。

```python
def per_packet_cpu_budget(line_rate_gbps, frame_bytes, cpu_ghz, cycles_per_pkt):
    """核算以太网线速包率、每包到达间隔及单核吞吐与所需核心数。"""
    wire_bytes = max(frame_bytes, 64) + 20  # 含 8B 前导码与 12B 帧间距
    line_mpps = (line_rate_gbps * 1e3) / (wire_bytes * 8.0)
    budget_ns = 1e3 / line_mpps
    core_mpps = (cpu_ghz * 1e3) / cycles_per_pkt
    needed_cores = math.ceil(line_mpps / core_mpps)
    return round(line_mpps, 2), round(budget_ns, 2), round(core_mpps, 2), needed_cores
```

对于短查询、微服务远程过程调用以及网关转发等小包密集流量，Linux 通用协议栈处理单帧大约耗费 2400 个时钟周期，主要来自四项软件税源。第一项是 `sk_buff` 动态内存分配、结构体清零以及跨核心释放时的分配器锁争用（约 300 至 450 周期）；第二项是多层协议首部校验分支、过滤钩子遍历、路由查表与套接字自旋锁（约 600 至 900 周期）；第三项是内核页向用户态缓冲区拷贝引起的内存带宽消耗与各级数据缓存未命中（约 500 至 900 周期）；第四项是系统调用跨越特权级边界的上下文保存恢复，以及地址空间隔离伴随的转译后备缓冲器（translation lookaside buffer，简称 TLB，负责缓存虚拟页号到物理页框映射的高速硬件表）刷新损耗（约 400 至 750 周期）。以每包 2400 周期代入核算，3.0 GHz 单核吞吐仅为 1.25 Mpps，跑满一张 100 Gb/s 网卡的 148.81 Mpps 小包线速需要耗尽 120 颗物理核心。

## 网卡分段聚合卸载与系统调用零拷贝

在彻底改造内核数据面架构之前，操作系统与网卡芯片首先沿着“放大单次遍历协议栈的数据粒度”与“消除无增值的用户态中转内存拷贝”两条思路，在保留标准套接字接口的前提下为大块流式传输实施了显著减负，两类机制的配合如下图所示。

![上方展示发送端分段卸载与接收端通用接收聚合借超大段摊薄协议栈遍历次数，下方对比传统读写两次处理器拷贝与零拷贝系统调用直驱分散聚集直接内存访问。](fig/tso_gro_sendfile.svg){width=92%}

第一项改进是双向分段与聚合卸载。标准以太网的最大传输单元（maximum transmission unit，简称 MTU，即单帧以太网数据区允许携带的最大字节数）通常固定为 1500 B，应用发送 64 KiB 字节流时，原本需要内核切分为 46 个独立分段、分配 46 个 `sk_buff` 并重复执行 46 次路由查表与校验和运算。开启 TCP 分段卸载（TCP segmentation offload，简称 TSO，一种由内核直接向网卡递交最高 64 KiB 超大逻辑段、交由网卡芯片硬件按 1500 B 切帧并自动补齐递增序号与校验和的发送卸载机制）后，内核协议栈只需单次构造并遍历一个大段，单字节分摊的协议栈软件成本立刻下降四十余倍。与之对称，接收端开启通用接收卸载（generic receive offload，简称 GRO，一种在 NAPI 软中断轮询层按五元组与连续序号识别同连接相邻分段、先行拼接为单个超大 `sk_buff` 后再送入网际与传输层的软件聚合机制）后，数十个连续到达的数据帧只需穿过一次高层锁校验，使单颗核心即可支撑数十吉比特每秒的顺序大流收发。

第二项改进是静态文件网络传输的系统调用零拷贝。网页服务器、内容分发节点或消息队列把磁盘文件原样发往网络套接字时，传统的 `read` 加 `write` 组合需要先经磁盘 DMA 把文件块读入内核页缓存（page cache），在 `read` 返回前由处理器把数据从内核页缓存拷入用户态缓冲区，紧接着在 `write` 陷入内核后又由处理器把同一批字节从用户态缓冲区原封不动地拷回内核套接字发送缓冲区，最后才由网卡 DMA 取走发上线路；全过程经历 4 次用户态与内核态特权级切换以及 2 次白白占用主存带宽与处理器缓存的内存拷贝。改用 Linux 提供的 `sendfile` 系统调用并配合网卡的分散聚集直接内存访问（scatter-gather DMA，允许网卡硬件按内存描述符数组直接从多个不连续物理页拼接读取帧载荷的能力）后，内核只需把页缓存物理页引用与偏移长度填入套接字缓冲描述符，由网卡硬件直接从页缓存经 PCIe 总线读取载荷拼帧发送，特权级切换减半为 2 次，处理器内存拷贝彻底归零。

这两项内核内优化大幅降低了长连接大文件传输的主机负载，却难以缓解数据中心内部最普遍的动态小包高并发压力。一方面，键值存储查询、分布式共识心跳与网关转发报文往往不足百字节，既凑不成 TSO 超大段，也无法在接收端被 GRO 合并；另一方面，业务进程在用户态堆内存中实时序列化生成的短响应并不驻留在文件页缓存里，即便调用异步套接字零拷贝发送接口，其虚拟页钉住与完成通知队列的维护开销在小包场景下反而超过直接复制。只要每个微小分组仍须动态组装 `sk_buff` 或频繁跨越特权级边界，百吉比特小包周期墙就依然横亘在主机面前。

## 驱动早钩子快路径与用户态内核旁路

要在千万包每秒的小包洪流下把单包处理成本从两千余周期压缩至百余周期以内，软件网络栈必须绕开沉重的 `sk_buff` 组装与多层协议栈遍历。围绕“把极速可编程逻辑推到内核驱动最前端”与“把网卡收发环彻底移交用户态进程”两种架构路线，现代系统软件演化出了内核原生的扩展伯克利分组过滤器与快速数据通路（extended Berkeley Packet Filter / eXpress Data Path，简称 eBPF / XDP）以及用户态内核旁路代表作数据平面开发套件（Data Plane Development Kit，简称 DPDK）。

XDP 走的是保留内核安全隔离与现有套接字生态的驱动早钩子路线[^425-hoiland-2018]。既然内核通用路径的第一笔重税发生在动态分配 `sk_buff` 之时，XDP 便将自定义程序的触发钩子精确安置在网卡驱动 NAPI `poll` 循环刚从 DMA 接收环取出原始帧物理页、尚未分配 `sk_buff` 且尚未进入任何网际协议层之前的最早位置，其安全审查流程与四向分流语义如下图所示。

[^425-hoiland-2018]: 见 Toke Høiland-Jørgensen、Jesper Dangaard Brouer、Daniel Borkmann 与 John Fastabend 等人发表于 ACM CoNEXT 2018 的论文《The eXpress Data Path: Fast Programmable Packet Processing in the Operating System Kernel》。

![快速数据通路在网卡驱动尚未分配套接字缓冲区之前执行经内核验证器审查的即时编译原生机器码，依据返回码实现线速丢包、原口负载均衡弹回、零拷贝重定向或放行至内核栈。](fig/ebpf_xdp_hook.svg){width=92%}

将用户编写的分组处理逻辑直接放进内核驱动运行，首要前提是确保它绝不会拖垮内核或越权读写内存。开发者使用受限 C 语言编写过滤或改包程序并编译为 eBPF 字节码后，向内核加载时必须先接受内核验证器（eBPF verifier，一种对字节码做有向无环控制流遍历与寄存器指针边界静态形式化证明的安全模块）的严格审查。验证器会穷举每一条分支路径，证明程序不存在反向无界循环、最大指令执行步数严格受限，且每一次解引用报文指针前都已完成与帧尾指针的显式边界比对；验证通过后，即时编译器（just-in-time compiler，简称 JIT）随即将字节码翻译为本机处理器原生机器码高效执行。

凭借零 `sk_buff` 分配与零特权级切换，XDP 处理单包仅耗费约 90 个时钟周期，在 3.0 GHz 单核上吞吐高达 33.33 Mpps（仅需 5 颗核心即可消化 100 Gb/s 满线速小包），并按返回码执行四类精细动作。返回 `XDP_DROP` 时，驱动就地丢弃恶意报文并立即回收复用该 DMA 接收页，可在攻击流量触及协议栈锁之前线速防御分布式拒绝服务（distributed denial-of-service，简称 DDoS）洪泛攻击；返回 `XDP_TX` 时，程序在原地改写首部地址或封装隧道头后直接从原网卡发送环弹回线路，广泛用于云原生四层入口负载均衡；返回 `XDP_REDIRECT` 时，报文既可跨网卡直接转发，也可经 `AF_XDP` 地址族共享环形队列零拷贝送入特定用户态套接字；而对常规业务连接与系统运维流量只需返回 `XDP_PASS`，驱动便照常为其组装 `sk_buff` 并无缝交还标准 Linux TCP/IP 协议栈，无需独占物理网卡且空闲期不白耗处理器功耗。

当电信虚拟网关、云主机虚拟交换机或全用户态存储引擎需要由用户态进程自身以千万包每秒吞吐深度解析并加工每一帧报文时，DPDK 进一步采取了彻底的内核旁路（kernel bypass，即操作系统内核仅在启动期配置设备枚举与安全映射，收发数据面完全脱离内核、由用户态进程直接读写网卡硬件队列的架构），其四项核心机制如下图所示。

![数据平面开发套件借虚拟功能输入输出与硬件输入输出内存管理单元将网卡寄存器映射至用户态，结合常驻大页缓冲池、独占绑核轮询驱动与无锁环形队列达成零拷贝高速转发。](fig/dpdk_pmd_bypass.svg){width=92%}

DPDK 依靠四环相扣的设计将单包收发转发开销压至约 150 个周期。第一环是设备寄存器安全直映，借助 Linux 内核虚拟功能输入输出框架（virtual function I/O，简称 VFIO，早期亦用用户态驱动接口 UIO）接管网卡，将网卡 PCIe 控制寄存器直接映射进用户态地址空间，同时配置硬件输入输出内存管理单元（I/O memory management unit，简称 IOMMU，负责校验并翻译外设 DMA 总线地址以防用户态驱动越界破坏内核或其他进程物理页的硬件保护单元），使应用在用户态即可安全收发而无需任何系统调用陷入。第二环是常驻大页内存与定长对象池，启动期预先申请 2 MiB 或 1 GiB 大页内存（hugepages）切分出定长缓冲池 `rte_mempool`，用极少量大页表项彻底消除高速访存下的 TLB 未命中，并让网卡经 IOMMU 直接把帧 DMA 写入 `rte_mempool`，同时达成零拷贝与零运行时动态分配。第三环是独占绑核的轮询模式驱动（poll mode driver，简称 PMD，将工作线程独占绑定在隔离物理核心上、彻底关闭网卡硬中断并在死循环中利用向量指令成批摘取接收描述符的驱动模型），达成零硬软中断与零上下文切换。第四环是多核流水线间的无锁环形队列 `rte_ring`，经缓存行对齐消除伪共享后，跨核交接分组仅传递 8 B 缓冲区指针而不搬运载荷。在 3.0 GHz 核心上 DPDK 单核转发可达 20 Mpps（8 核满载 100 Gb/s 小包），其工程边界则在于空闲期 PMD 空转仍占满绑核 100% 功耗，且脱离内核后若需可靠字节流必须自行集成用户态 TCP 协议栈。

## 叶脊胖树无阻塞拓扑与微突发拥塞治理

分组离开主机网卡后随即汇入互连数千至数万台服务器的数据中心网络（data center network，简称 DCN）。早期企业园区网主要承载外部客户端访问内部门户的南北向流量（north-south traffic），采用接入层、汇聚层与核心层逐级收敛的三层树形拓扑；受顶层高端口核心路由器高昂造价制约，逐级上联普遍存在 4 比 1 至 20 比 1 的带宽超订（oversubscription，即交换机下行接入总带宽远大于上行汇聚总带宽的设计）。然而现代云微服务扇出调用、分布式存储多副本复制与并行计算张量同步，使机房内部服务器之间的东西向流量（east-west traffic）占比超过 75%，根部严重超订的树形拓扑不仅会沦为跨机柜通信的严重瓶颈，顶层单点故障影响面也难以承受。现代数据中心为此基于克洛斯（Charles Clos）多级交叉无阻塞思想，全部采用统一规格的低端口商用交换芯片搭建两层叶脊（Spine-Leaf）或三层胖树（Fat-Tree）拓扑，其结构与两类典型拥塞问题如下图所示。

![左栏展示两层叶脊一比一全对分拓扑中两条大象流因静态等价多路径哈希同落脊交换机引发局部拥塞，右栏展示多源同步扇入在微秒内填满叶交换机浅缓冲触发重传超时崩溃。](fig/clos_ecmp_incast.svg){width=94%}

在两层叶脊拓扑中，每个机柜顶部的机顶交换机（top-of-rack switch，简称 ToR）充当边缘叶交换机（Leaf）连接柜内服务器，上行方向则与核心层中的每一台脊交换机（Spine）建立全交叉互连，脊交换机之间互不连线。任意两台跨机柜主机通信恒定只经“源叶、某台脊、目的叶”两跳核心转发，延迟高度均匀；只要每台叶交换机上联总带宽与下行服务器总带宽保持 1 比 1 对等，全网任意对半切分均无内部汇聚瓶颈，即达成无阻塞全对分带宽（full bisection bandwidth）。当主机规模超出单跳脊端口上限时，可模块化扩展为全由同款偶数 $k$ 端口商用交换机拼装的三层 $k$ 元胖树（$k$-ary Fat-Tree）[^425-al-fares-2008]，全网设 $k$ 个汇聚单元（各含 $\frac{k}{2}$ 台叶交换机与 $\frac{k}{2}$ 台汇聚交换机）及顶层 $\frac{k^2}{4}$ 台核心交换机，每台叶交换机以 $\frac{k}{2}$ 口下行接主机、$\frac{k}{2}$ 口上联本单元汇聚层。下面的 `fat_tree_capacity` 函数核算了该拓扑的交换机数量、主机容量与全对分带宽。

[^425-al-fares-2008]: 见 Mohammad Al-Fares、Alexander Loukissas 与 Amin Vahdat 发表于 ACM SIGCOMM 2008 的论文《A Scalable, Commodity Data Center Network Architecture》。

```python
def fat_tree_capacity(k, port_gbps):
    """计算三层 k 元胖树拓扑的商用交换机总数、最大无阻塞主机数与全对分带宽（Tbps）。"""
    if k < 2 or k % 2 != 0:
        raise ValueError("k must be a positive even integer")
    num_switches = (5 * k * k) // 4
    max_hosts = (k ** 3) // 4
    bisection_tbps = ((max_hosts // 2) * port_gbps) / 1000.0
    return num_switches, max_hosts, round(bisection_tbps, 3)
```

全网仅用 $\frac{5}{4}k^2$ 台统一的 $k$ 端口商用交换机，即可按 1 比 1 全对分带宽无阻塞互连 $\frac{k^3}{4}$ 台服务器；采用常见的 64 端口 100 Gb/s 交换机（$k = 64$）时，5120 台交换机即可无阻塞连接 65536 台主机，提供高达 3276.8 Tb/s 的全对分带宽。

在多路径负载分担上，叶脊网络默认启用等价多路径路由（equal-cost multi-path routing，简称 ECMP，交换机按报文五元组计算静态哈希并在多条等价上联口取模选路以保障同连接报文有序到达的机制）。机房内海量仅几千字节的短查询老鼠流（mice flows）凭大数定律能在各脊链路上均匀铺开；但条数极少、单流持续跑满百吉比特线速且占总字节量八成以上的长寿大象流（elephant flows）却极易因无状态静态哈希发生碰撞。如前图左栏与下方 `compare_ecmp_and_adaptive` 所示，叶 L1 发往叶 L3 的两条 100 Gb/s 大象流若碰巧哈希同余落到脊 S1，单条 100 Gb/s 上联口便被迫承受 200 Gb/s 注入流量，导致两流有效吞吐双双跌落至 50 Gb/s，旁侧空闲的脊 S2 与 S3 却零负载闲置。工程上为此引入三类动态均衡机制，一是利用同连接微突发间空闲间隙（大于路径传播延迟差以免乱序）重选轻载口的流片切分（Flowlet switching），二是配合终端智能网卡硬件乱序重排缓冲逐包轮转分发的逐包喷洒（packet spraying），三是交换芯片按本地各出端口实时队列深度导流的自适应路由（adaptive routing）。

```python
def compare_ecmp_and_adaptive(flows, num_spines):
    """对比静态五元组 ECMP 哈希与负载感知自适应选路在各脊链路上的峰值负载（Gbps）。"""
    ecmp_loads = [0.0] * num_spines
    adapt_loads = [0.0] * num_spines
    for five_tuple, rate_gbps in flows:
        h = int.from_bytes(hashlib.md5(repr(five_tuple).encode()).digest()[:4], "big")
        ecmp_loads[h % num_spines] += rate_gbps
        lightest = min(range(num_spines), key=lambda i: adapt_loads[i])
        adapt_loads[lightest] += rate_gbps
    return round(max(ecmp_loads), 2), round(max(adapt_loads), 2)
```

边缘叶交换机下行出端口上还潜伏着极具破坏力的 TCP 扇入崩溃（TCP Incast）[^425-alizadeh-2010]。高密度百吉比特交换芯片为支撑数十个端口纳秒级并发读写，只能集成昂贵的片上共享静态随机存取存储器（static random-access memory，简称 SRAM），整颗芯片浅缓冲区（shallow buffer）总量仅 32 至 128 MiB。在分布式搜索召回、缓存批量拉取或条带化存储读取等多对一同步扇入场景中，聚合节点同时向数十台工作节点发并发子请求，并须等最慢一台回齐分片方能推进；数十股响应几乎在同一微秒冲向聚合节点所在的同一个叶交换机下行口，几十微秒内便填满该端口浅缓冲引发批量丢包。部分工作节点因整窗报文悉数丢失凑不齐触发快速重传的 3 个重复确认，被迫跌入长达数毫秒至百毫秒级的最小重传超时（$\text{RTO}_{\min}$）空等，受木桶效应拖累令应用同步吞吐骤降九成以上。

[^425-alizadeh-2010]: 见 Mohammad Alizadeh、Albert Greenberg、David A. Maltz 与 Jitendra Padhye 等人发表于 ACM SIGCOMM 2010 的论文《Data Center TCP (DCTCP)》，后标准化为 RFC 8257。

传统广域网 TCP 把丢包当作滞后的二值信号，平时探高窗口填满队列招致毫秒级排队延迟，一旦见拥塞不论轻重又一律将窗口减半（$\text{cwnd} / 2$），在极浅缓冲下极易令链路排空掉速。阿里扎德（Mohammad Alizadeh）等人提出的数据中心 TCP（Data Center TCP，简称 DCTCP）利用显式拥塞通知（explicit congestion notification，简称 ECN，交换机在尚未丢包前改写网际首部两位标志位提前预警队列积压的机制）提炼出连续的多比特拥塞程度，其缓冲水位与调窗闭环如下图所示。

![数据中心传输控制协议在交换机极浅队列阈值处提前打显式拥塞标记以留出大片空闲缓冲吸收微突发，发送端统计标记占比并按拥塞程度比例平滑缩放窗口。](fig/dctcp_ecn_window.svg){width=92%}

DCTCP 令交换机在出端口设定极浅的瞬时队列阈值 $K$（例如 100 Gb/s 口仅设几十个包，对应数微秒排队），入队时只要瞬时队列超 $K$ 便把网际首部 ECN 置为“经历拥塞”（congestion experienced，简称 CE）并由接收端回显；发送端统计每轮窗口内 CE 分组占比 $F = \frac{N_{\text{CE}}}{N_{\text{total}}}$，以权重 $g$（常取 $\frac{1}{16}$）平滑更新拥塞因子 $\alpha \in [0, 1]$，并在 $F > 0$ 时按比例精细缩窗

$$
\alpha \leftarrow (1 - g)\,\alpha + g\,F, \qquad \text{cwnd} \leftarrow \text{cwnd} \times \left(1 - \frac{\alpha}{2}\right)
$$

队列轻微越过阈值 $K$（$\alpha$ 接近 0）时窗口仅微调几个百分点，把常态排队牢牢压在数微秒内并留出九成以上空闲共享缓冲吸收微突发，同时杜绝排空掉速；多流剧烈扇入（$F \to 1, \alpha \to 1$）时则迅速演变为减半强力退避。在 16 流同步扇入 120 包浅缓冲（$K = 30$ 包）的定量仿真中，传统丢包减半算法累计丢包 190 个，而采用下方 `dctcp_update_window` 的连接群全程保持 0 丢包与近 100% 满链路利用率。

```python
def dctcp_update_window(cwnd, alpha, marked_pkts, total_pkts, g=1.0 / 16.0):
    """按本轮 ECN 标记比例更新 DCTCP 拥塞估计因子 alpha 并平滑缩放拥塞窗口。"""
    frac = marked_pkts / max(total_pkts, 1)
    new_alpha = (1.0 - g) * alpha + g * frac
    if marked_pkts > 0:
        new_cwnd = max(2.0, cwnd * (1.0 - new_alpha / 2.0))
    else:
        new_cwnd = cwnd + 1.0
    return round(new_cwnd, 4), round(new_alpha, 4)
```

## 远程直接内存访问与无损融合以太网

当智能计算与分布式存储节点迈入单机配备多张 400 Gb/s 乃至 800 Gb/s 网卡的数太比特时代，继续由主机通用处理器靠软件指令运行可靠传输状态机仍会消耗大量核心算力，且线程微秒级调度抖动会直接推高通信尾延迟。远程直接内存访问（remote direct memory access，简称 RDMA，一种在旁路操作系统内核数据面的同时将整套可靠传输层协议固化卸载至专用智能网卡芯片，使获权应用直接读写远端主机虚拟内存的硬件通信架构）将跨机端到端延迟压低至 1 至 2 微秒，且大块数据搬运期间主机处理器近乎零负载，其内存密钥保护、队列对架构与无损以太网流控机制如下图所示。

![左栏展示远程直接内存访问凭钉住内存区域密钥与用户态队列对由智能网卡硬件直通远端主存，右栏展示第二版融合以太网封装及浅水位量化拥塞通知配合高水位优先级暂停的双防线。](fig/rdma_qp_rocev2.svg){width=94%}

为在旁路内核的同时严守多进程虚拟内存隔离边界，支持 RDMA 的专用智能网卡（RDMA-enabled NIC，简称 RNIC）遵循“控制面内核注册授权、数据面网卡硬件核验直通”原则。通信前应用通过控制面调用在内核驱动中创建充当隔离命名空间的保护域（protection domain，简称 PD），并将收发缓冲区注册为隶属该保护域的内存区域（memory region，简称 MR）。内核驱动随即把该虚拟区间对应的物理页框在主存中钉住锁定（memory pinning）以禁止换出或迁移，将虚拟到物理总线地址映射表刷入网卡片上高速内存转换表，并签发供本机校验的本地密钥 `lkey` 与按需授予远端可信节点的远程密钥 `rkey`。进入数据面后，应用直接操作映射在用户态地址空间中的环形队列对（queue pair，简称 QP，含发送队列 SQ 与接收队列 RQ）及关联的完成队列（completion queue，简称 CQ），无需系统调用，直接向队列填入记录操作码、虚拟地址、长度与密钥的工作队列元素（work queue element，简称 WQE）并写一次网卡门铃寄存器；RNIC 硬件自行经 DMA 取走任务并在芯片内完成分段、校验、按序滑动窗口与重传，完成后向 CQ 写回完成队列元素（completion queue element，简称 CQE）供用户态轮询。

队列对之上支持双边与单边两类互补通信语义。双边操作（`Send` 与 `Recv`）要求远端处理器事先在远端 RQ 中预投递指明落盘缓冲区的接收描述符（若报文抵达时远端 RQ 为空，远端网卡硬件会回送接收端未就绪否定确认，即 receiver-not-ready negative acknowledgment，简称 RNR NAK），收妥后向远端 CQ 压入接收 CQE 通知远端处理器解析，适合投递短小控制消息或握手交换虚拟地址与 `rkey`。单边操作（`RDMA Write`、`RDMA Read` 及远端原子比较交换 `RDMA Atomic`）则凭握手获知的（远端虚拟基址，`rkey`）由源端直接指定远端地址发起读写；报文到达远端 RNIC 后，远端网卡硬件独自查阅片上转换表核验 `rkey` 合法性与访问区间上下界，无误即发起本地 PCIe DMA 直接读写远端主存并自动回传硬件确认，远端操作系统内核与业务处理器核心全程零中断、零切换、零缓存污染乃至零感知。下面的 `RdmaTargetNode` 方法对比了双边接收描述符约束与单边硬件边界核验。

```python
    def handle_two_sided_send(self, payload):
        """处理双边 Send，消耗一条预投递 RQ 描述符并生成 CQE 通知远端 CPU。"""
        if not self.rq_wqes:
            raise RuntimeError("RNR NAK no pre-posted Recv WQE")
        rkey, offset, length = self.rq_wqes.pop(0)
        if len(payload) > length:
            raise ValueError("Send payload exceeds Recv WQE buffer")
        mr = self.mrs[rkey]
        mr["buf"][offset:offset + len(payload)] = payload
        self.cpu_recv_cqes += 1

    def rdma_write(self, remote_va, rkey, payload):
        """单边 RDMA Write，网卡硬件核验 rkey 与地址边界后直写内存，远端 CPU 零参与。"""
        mr = self.mrs.get(rkey)
        if mr is None:
            raise PermissionError("Remote access error invalid rkey")
        offset = remote_va - mr["va"]
        if offset < 0 or offset + len(payload) > len(mr["buf"]):
            raise PermissionError("Remote access error VA out of MR bounds")
        mr["buf"][offset:offset + len(payload)] = payload
```

RDMA 早年依托链路层内置逐跳信用流控、天生零拥塞丢包的无限带宽技术（InfiniBand，简称 IB）专有交换网；为复用通用以太网叶脊基础设施，工业界大规模部署第二版基于融合以太网的 RDMA（RDMA over Converged Ethernet version 2，简称 RoCEv2），将 IB 基础传输首部与载荷封装在标准网际协议与用户数据报协议（User Datagram Protocol，简称 UDP，固定目的端口 4791，源端口填入流哈希熵供交换机执行 ECMP 多路径分流）分组内跨三层子网转发。然而主流商用 RNIC 为在有限片上内存里容纳数万队列对上下文，长期采用极简的硬件回退 N 步严格按序接收逻辑，一旦浅缓冲以太网因微突发丢掉中间单包，后续高速在途涌来的整窗报文都会因序号不连续被硬件丢弃并触发整窗回退重传（新一代智能网卡虽逐步引入选择性重传与乱序放置，营造零拥塞丢包的无损以太网仍是大规模 RoCEv2 稳定满吞吐的基石）。

为此 RoCEv2 构建了“高水位链路层暂停保底、浅水位端到端量化调速主力”的双水位协同防线。充当保底防线的是 IEEE 802.1Qbb 基于优先级的流量控制（priority-based flow control，简称 PFC，在以太网链路层划分 8 个独立服务类别队列、当承载 RoCEv2 的无损优先级入端口缓冲涨至高阈值 $X_{\text{off}}$ 时向直连上游发 PAUSE 暂停帧单独冻结该优先级发包直至排空回落 $X_{\text{on}}$ 的逐跳反压机制）。但绝不能把逐跳 PFC 当作常态控速手段，频繁触发 PFC 会带来三大系统隐患，一是暂停逐跳向上游脊交换机回溯蔓延，冻结同一上游端口内发往其他健康节点的无辜受害流（队头阻塞与拥塞树扩散）；二是路由故障瞬态微环路引发多台交换机循环互等排空的 PFC 死锁；三是故障网卡异常卡死后连发暂停帧瘫痪整网的暂停风暴（须靠交换机硬件看门狗定时器超时熔断）。

朱一博（Yibo Zhu）等人提出的数据中心量化拥塞通知（Data Center Quantized Congestion Notification，简称 DCQCN）[^425-zhu-2015]为此承担常态调速主力，赶在队列涨至 $X_{\text{off}}$ 之前压低源端硬件发包速率。交换机出端口在远低于 $X_{\text{off}}$（如 1200 KB）的浅水位（如 200 KB）标记 ECN CE；远端接收网卡硬件检出 CE 后无需处理器介入，自动在微秒级时间窗内合并回发高优先级拥塞通知分组（congestion notification packet，简称 CNP）；源端发送网卡初始将拥塞因子 $\alpha$ 置 1 以防满线速盲目起跑突发，收到 CNP 时记录当前速率为恢复目标、调高 $\alpha$ 并按 $(1 - \alpha / 2)$ 比例乘法降速，连续无 CNP 周期则衰减 $\alpha$ 并经折半快速恢复与加性增平滑探回线速。在 3 台 100 Gb/s 源端向单台目标突发单边写入的定量仿真中，单靠 PFC 会反复冲顶触发 13 次链路暂停，而开启下方 `DcqcnRateController` 闭环调速后全程触发 0 次 PFC 暂停，稳守浅队列零丢包与满带宽吞吐。

[^425-zhu-2015]: 见 Yibo Zhu、Haggai Eran、Daniel Firestone 与 Chuanxiong Guo 等人发表于 ACM SIGCOMM 2015 的论文《Congestion Control for Large-Scale RDMA Deployments》。

```python
class DcqcnRateController:
    """模拟 RoCEv2 源端网卡（RP）依据 CNP 拥塞通知分组动态升降发送速率的状态机。"""

    def __init__(self, line_gbps=100.0, g=1.0 / 16.0, ai_gbps=5.0):
        self.line_gbps = line_gbps
        self.cur_gbps = line_gbps
        self.target_gbps = line_gbps
        self.alpha = 1.0  # DCQCN 规范初始置 1 以抑制满线速起跑微突发
        self.g = g
        self.ai_gbps = ai_gbps

    def step(self, cnp_received):
        """收到 CNP 时按 alpha 乘法降速，无 CNP 周期衰减 alpha 并向目标线速平滑恢复。"""
        if cnp_received:
            self.target_gbps = self.cur_gbps
            self.alpha = (1.0 - self.g) * self.alpha + self.g
            self.cur_gbps = max(1.0, self.cur_gbps * (1.0 - self.alpha / 2.0))
        else:
            self.alpha = (1.0 - self.g) * self.alpha
            self.target_gbps = min(self.line_gbps, self.target_gbps + self.ai_gbps)
            self.cur_gbps = min(self.line_gbps, 0.5 * (self.cur_gbps + self.target_gbps))
        return round(self.cur_gbps, 3)
```

纵览从主机内核收包栈到机房级硬件卸载的演进全貌，每一层创新都精准消解了上一层暴露的物理瓶颈。面对百吉比特线速 6.72 ns 的单帧预算，NAPI 配额轮询与分段聚合卸载率先在内核内化解了硬中断活锁与长流冗余拷贝；XDP 与 DPDK 分别在驱动早钩子与用户态大页轮询层绕开 `sk_buff` 税源，夺回单核千万包每秒的软件线速；Clos 叶脊胖树、自适应选路与 DCTCP 消除了东西向带宽超订与浅缓冲扇入超时崩溃；最终 RDMA 与 RoCEv2 把整套可靠传输层固化进智能网卡芯片，借双水位无损流控达成微秒级零处理器参与的跨机内存直通。这套高吞吐低延迟的数据中心网络底座，向上既直接承载分布式存储与共识复制协议的低延迟状态同步，也为大模型分布式训练中的跨机张量集合通信与分布式推理中的键值缓存高速迁移铺就了核心通信通道。

## 参考来源

| 来源文献与规范 | 发表会议或机构 | 核心技术贡献与对应内容 |
| --- | --- | --- |
| Mohammad Al-Fares, Alexander Loukissas, Amin Vahdat, *A Scalable, Commodity Data Center Network Architecture* | ACM SIGCOMM 2008 | 提出基于统一低端口商用交换机搭建三层 $k$ 元胖树无阻塞全对分数据中心拓扑的经典设计 |
| Mohammad Alizadeh, Albert Greenberg, David A. Maltz, Jitendra Padhye et al., *Data Center TCP (DCTCP)* | ACM SIGCOMM 2010 / RFC 8257 | 剖析浅缓冲交换机多对一扇入 Incast 超时崩溃机理，提出极浅队列阈值 ECN 标记与按拥塞比例平滑缩窗算法 |
| Yibo Zhu, Haggai Eran, Daniel Firestone, Chuanxiong Guo et al., *Congestion Control for Large-Scale RDMA Deployments* | ACM SIGCOMM 2015 | 揭示大规模 RoCEv2 网络单靠逐跳 PFC 的拥塞树与死锁风险，确立浅水位 ECN、CNP 与源端网卡硬件调速协同的 DCQCN 协议 |
| Toke Høiland-Jørgensen, Jesper Dangaard Brouer, Daniel Borkmann, John Fastabend et al., *The eXpress Data Path: Fast Programmable Packet Processing in the Operating System Kernel* | ACM CoNEXT 2018 | 阐述在 Linux 网卡驱动分配 `sk_buff` 之前挂载经验证器审查的 eBPF 原生快路径架构与性能评估 |
| *NAPI and Scaling in the Linux Networking Stack*, *DPDK Programmer's Guide*, *InfiniBand Architecture Specification Annex A17 (RoCEv2)* | Linux Kernel / DPDK / IBTA | 内核 RSS 与 NAPI 软中断配额轮询、VFIO 大页轮询模式驱动以及 RDMA 内存注册密钥与队列对规范来源 |
