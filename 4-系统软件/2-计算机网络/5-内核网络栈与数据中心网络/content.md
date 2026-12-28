# 内核网络栈与数据中心网络

在第 4.2.1 节至第 4.2.4 节中，我们沿着互联网沙漏协议栈贯通了网际选路、传输控制协议（TCP）可靠字节流、非阻塞多路复用服务器以及万维网应用层协议。在跨城广域网数十毫秒往返传播延迟的背景下，单机内核耗费数十微秒处理分组几乎难以察觉；然而走进连接数万台服务器的现代云计算与智能计算数据中心，链路速率已跃升至 `100 Gbps` 乃至 `400 Gbps`，机房光纤往返传播时间压缩至十余微秒，分布式存储与并行计算对网络尾延迟和处理器占用提出了严苛要求。当每秒数千万乃至上亿个分组涌向服务器时，通用操作系统内核协议栈为何会耗尽多核算力，软件层如何通过内核旁路与驱动早钩子快路径夺回线速，数据中心交换网如何化解东西向拥塞与扇入微突发丢包，硬件层又如何将传输层卸载至网卡实现微秒级远程直接内存访问，正是本小节探讨的核心问题。按照章节分工，面向大模型训练的集合通信算法放在第 8.1 节展开，本小节聚焦端侧网络栈演进、数据中心网络架构与远程直接内存访问（RDMA）底座。

为消除多义词对初学者的干扰，本小节先行明确三项约定。文中提及“CPU 主机”时，指运行操作系统与业务进程的服务器通用处理器及主存系统，以区别于板载专用硬件逻辑的“智能网卡”；提及“机顶交换机”时，指安装在机柜顶部、直接汇聚本机柜数十台服务器下行链路的边缘叶交换机；配套仓库 `code/dcn_rdma.py` 为剥离硬件寄存器细节的教学示意与定量仿真模型，用于复现中断转轮询状态机、线速周期核算、胖树与比例缩窗拥塞控制及远程内存密钥校验。全节按四步脉络递进展开，整体逻辑结构如下图所示。

![本小节的逻辑结构导图。围绕百吉比特线速与微秒级机房交互下如何突破内核协议栈与浅缓冲交换瓶颈实现零拷贝低延迟通信这一核心问题，依次探讨内核收包通路与周期墙、用户态内核旁路与可编程快路径、脊叶胖树拓扑与微突发拥塞治理，以及远程直接内存访问与无损融合以太网。](fig/roadmap.svg){width=94%}

第一部分将追踪以太网帧经直接内存访问（DMA）进入 Linux 内核直至唤醒用户进程的收包路径，剖析新应用程序接口（NAPI）在高负载下从硬中断切换为配额轮询以根除中断活锁的机理，说明多队列接收侧扩展（RSS）与分段聚合卸载的分工，并定量拆解 `100 Gbps` 线速小包耗尽多核 CPU 的四项周期开销。

第二部分将对比两条软件加速路线，剖析数据平面开发套件（DPDK）如何借用户态输入输出映射、大页内存、无锁环形队列与绑核轮询驱动达成单核千万级包每秒转发，并对比扩展伯克利分组过滤器与快速数据通路（eBPF / XDP）如何在分配套接字缓冲区之前的驱动最早钩子点运行安全字节码，兼顾线速过滤转发与内核协同。

第三部分将分析传统三层树形网络根部带宽超订为何难以承载海量东西向流量，阐明基于商用低端口交换机搭建无阻塞全对分带宽的克洛斯（Clos）胖树与脊叶拓扑及等价多路径（ECMP）大象流碰撞治理，并揭示多对一同步扇入引发浅缓冲超时崩溃（TCP Incast）的病灶以及数据中心 TCP（DCTCP）按显式拥塞通知比例平滑缩窗的机制。

第四部分将深入远程直接内存访问（RDMA）架构，阐明保护域、内存钉住注册、本地与远程访问密钥及队列对的零拷贝工作流，对比需远端 CPU 预投递描述符的双边语义与远端 CPU 全程零参与的单边语义，并解析融合以太网承载 RDMA（RoCEv2）如何利用基于优先级的流控（PFC）与数据中心量化拥塞通知（DCQCN）协同保障无损低延迟传输。

读完本小节，读者应当能够复述 Linux 内核收包链路与 NAPI 防活锁状态迁移，核算百吉比特线速下的每包 CPU 周期预算缺口；能够对比 DPDK 用户态轮询旁路与 eBPF / XDP 驱动快路径的机理及适用边界；能够计算胖树拓扑无阻塞主机规模与全对分带宽，解释大象流碰撞、TCP Incast 崩溃成因及 DCTCP 比例缩窗公式；能够阐述 RDMA 内存密钥保护与队列对机制，区分双边与单边语义，并说明 RoCEv2 中 PFC 暂停反压与 DCQCN 速率控制的协同逻辑（正文末尾附有简明参考解答，供学完对照自检）。

## Linux 内核网络数据通路与性能墙

当以太网信号顺光纤抵达服务器网卡（Network Interface Card，简称 NIC）时，载荷要进入第 4.2.2 节所述的用户态套接字缓冲区，需跨越硬件外设、中断上下文、内核协议栈与系统调用四道边界。衔接第 3.5.1 节中断机制与第 3.5.2 节直接内存访问（Direct Memory Access，简称 DMA）原理，Linux 标准收包历程可分为四个阶段，如下图所示。

![Linux 内核网络收包通路、NAPI 中断转轮询与 100G 线速 CPU 周期开销分解图。左栏自顶向下展示多队列网卡 RSS 哈希与 DMA 写环、MSI-X 硬中断转 NAPI 软中断配额轮询、动态分配组装 sk_buff 与通用接收聚合，以及穿过 IP/TCP 协议栈后经系统调用拷入用户态的四步历程；右栏展示 NAPI 状态切换以及 100G 线速 6.72 纳秒预算同内核每包数千周期开销之间的鸿沟。](fig/kernel_rx_napi.svg){width=94%}

第一阶段是**多队列哈希分流与 DMA 写环**。驱动初始化时在内核主存开辟环形接收缓冲队列（RX Ring Buffer），环中各描述符指向空闲物理页。现代高速网卡配备数十个硬件队列并支持**接收侧扩展**（Receive-Side Scaling，简称 RSS），网卡校验帧尾 CRC-32 无误后，硬件按五元组哈希将不同连接均匀导向绑定不同 CPU 核心的接收环，随即经 PCIe 总线发起 DMA 将帧直接写入对应内核物理页。

第二阶段是**硬中断屏蔽与 NAPI 软中断配额轮询**。若每收一帧都触发一次消息信号硬中断（MSI-X），百万包每秒洪峰会让 CPU 彻底陷在中断保存与恢复现场中而无暇运行协议栈与应用，引发第 3.5.1 节所述的**中断活锁**（interrupt livelock）。Linux 为此引入**新应用程序接口**（New API，简称 NAPI）融合中断与轮询。当空闲接收环迎来首帧时，网卡触发一次硬中断；硬中断处理例程不做拆包，仅立即**屏蔽本队列后续硬中断**并唤起网络接收软中断（`NET_RX_SOFTIRQ`）。软中断执行驱动 `poll` 函数，按固定配额（`budget`，默认单次最多取 `64` 包）从环中批量取帧。只要单轮取满配额且环内仍有积压，硬中断便持续保持关闭；直至某轮取包少于配额且接收环排空，驱动才重开硬中断，兼顾空闲低延迟与满载高吞吐。配套代码 `code/dcn_rdma.py` 中的 `NapiPollSimulator` 演示了该状态机。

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

第三阶段是**组装套接字缓冲区 `sk_buff` 与分段聚合卸载**。为免跨层反复复制载荷，内核为每包动态分配二百余字节的控制结构体**套接字缓冲区**（Socket Buffer，即 `sk_buff`），维护各层首部游标、引用计数与分片链表。由于标准以太网最大传输单元仅 `1500 B`，内核联合网卡提供双向卸载来摊薄单包遍历成本，发送端借**TCP 分段卸载**（TCP Segmentation Offload，简称 TSO）直接向网卡递交最高 `64 KiB` 超大段并由网卡硬件切帧补齐序号与校验和；接收端借**通用接收卸载**（Generic Receive Offload，简称 GRO）在 NAPI 层把同流连续帧先行合并为单个大 `sk_buff` 再送往高层。

第四阶段是**协议栈遍历与跨特权级拷贝唤醒**。`sk_buff` 依次穿过网际层包过滤钩子（Netfilter）与最长前缀路由表，再进入 TCP 层加锁校验序号并挂入套接字接收队列；待用户线程调用 `recv` 陷入内核时，CPU 将数据从内核物理页拷入用户态虚拟内存缓冲区，释放 `sk_buff` 并唤醒进程。

面对 `100 Gbps` 与 `400 Gbps` 线速小包，这套通用路径撞上了严峻的**每包 CPU 周期墙**。按 IEEE 802.3 规范，一帧最小 `64 B` 以太网帧在线路上还须附带 `8 B` 前导码与定界符及 `12 B` 最小帧间距，共占 `84 B`（`672 bit`）。因此 `100 Gbps` 满载小包速率高达 $\frac{100 \times 10^9}{672} \approx 148.81\ \text{Mpps}$（`400 Gbps` 达 `595.24 Mpps`），每包平均到达间隔仅 `6.72 ns`，在 `3.0 GHz` 核心上仅合 `20.16` 个时钟周期。配套代码 `code/dcn_rdma.py` 中的 `per_packet_cpu_budget` 定量核算了这一预算与核数需求。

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

面对难以被 GRO 合并的短查询与网关转发流量，Linux 通用栈每包需耗费 `2000` 至 `3000` 个周期，集中于四项软件开销。一是 `sk_buff` 动态分配、清零与跨核释放锁争用（约 `300` 至 `450` 周期）；二是多层协议栈分支、Netfilter 钩子与套接字自旋锁（约 `600` 至 `900` 周期）；三是内核向用户态拷贝触发的内存带宽消耗与数据缓存未命中（约 `500` 至 `900` 周期）；四是系统调用特权级切换与页表及转译后备缓冲器（Translation Lookaside Buffer，简称 TLB）刷新（约 `400` 至 `750` 周期）。按每包 `2400` 周期计，`3.0 GHz` 单核吞吐仅 `1.25 Mpps`，跑满 `100 Gbps` 小包线速需耗尽 `120` 颗物理核心。

## 内核旁路与可编程快路径

针对中断切换、`sk_buff` 分配与跨态拷贝三大税源，高性能软件网络分化出两条突围路线，一条是彻底绕开内核数据面、由用户态直接接管网卡的**内核旁路**（Kernel Bypass），以**数据平面开发套件**（Data Plane Development Kit，简称 DPDK）为代表；另一条是在内核网卡驱动最前端运行安全字节码的**扩展伯克利分组过滤器与快速数据通路**（Extended Berkeley Packet Filter / eXpress Data Path，简称 eBPF / XDP），如下图所示。

![传统内核网络栈、DPDK 用户态内核旁路与 eBPF/XDP 驱动早钩子快路径架构对比图。左列展示传统内核路径经中断、sk_buff 协议栈与系统调用拷贝过界的漫长开销；中列展示 DPDK 依托 VFIO 与 IOMMU 将网卡寄存器及大页内存直映用户态，以绑核忙等轮询实现零拷贝千万级包转发；右列展示 XDP 在分配 sk_buff 前运行经验证器审查的字节码，实现线速丢包负载均衡并与内核协议栈无缝协同。](fig/dpdk_vs_xdp.svg){width=94%}

DPDK 让内核仅在启动初始化时参与控制面配置，数据平面凭四项机制将单包开销压至 `150` 周期左右。第一是**用户态驱动与安全内存直映**，借 Linux **虚拟功能输入输出**（Virtual Function I/O，简称 VFIO，早期亦用 UIO）配合第 3.5.2 节的硬件**输入输出内存管理单元**（IOMMU）实施设备 DMA 隔离，将网卡 PCIe 基址寄存器直接映射进用户态地址空间，免除系统调用陷入。第二是**常驻大页内存与定长对象池**，启用 `2 MiB` 或 `1 GiB` **大页内存**（Hugepages）预先切分出定长缓冲池（`rte_mempool`），用极少页表项消除高速访存下的 TLB 未命中，并让网卡经 IOMMU 直接把帧 DMA 进用户态缓冲池，达成零拷贝与零 `sk_buff` 动态分配。第三是**独占绑核与轮询模式驱动**（Poll Mode Driver，简称 PMD），工作线程独占绑定隔离物理核并彻底关闭网卡中断，在死循环中借向量指令成批（如每次 `32` 包）轮询接收环，实现零硬软中断与零上下文切换。第四是**无锁环形队列**（`rte_ring`），多核流水线间经缓存行对齐（消除伪共享）的原子无锁环仅传递 `8 B` 缓冲区指针。在 `3.0 GHz` 核心上 DPDK 单核转发可达 `20 Mpps`（`8` 核即可满载 `100 Gbps` 小包），广泛支撑云虚拟交换机与电信网关；代价则是空闲期 PMD 空转仍占满绑核 `100%` 功耗，且脱离内核后若需可靠连接须自行维护用户态 TCP 栈。

若既要千万包级早期处理线速，又要保留内核套接字生态与空闲休眠特性，**eBPF / XDP** 提供了内核原生快路径。开发者编写的受限 C 程序编译为 eBPF 字节码后，注入内核时须先经**内核验证器**（eBPF Verifier）做静态形式化审查，确认控制流无死循环、指令步数有界且每次指针访存均满足边界安全，再由**即时编译器**（Just-In-Time Compiler，简称 JIT）译为本机原生机器码。XDP 将执行点置于**网卡驱动 NAPI 刚从 DMA 接收环取出原始帧页、尚未分配 `sk_buff` 之前的最早时刻**，每包仅需约 `90` 周期（单核逾 `33 Mpps`），按返回码做四向分流，返回 `XDP_DROP` 原地丢弃恶意帧并即刻回收 DMA 页，可线速抵御分布式拒绝服务（DDoS）洪泛攻击；返回 `XDP_TX` 就地改写首部后从原网卡弹回，支撑云原生四层负载均衡；返回 `XDP_REDIRECT` 转交其他网卡或经 `AF_XDP` 零拷贝环送达用户态；返回 `XDP_PASS` 则将常规业务与运维流量无缝交还内核组装 `sk_buff` 并走完标准 TCP/IP 协议栈。

## 数据中心网络拓扑与微突发拥塞

分组离开主机网卡后汇入连接数千至数万台服务器的数据中心网络（Data Center Network，简称 DCN）。传统企业网以客户端访问内部服务器的**南北向流量**（North-South traffic）为主，采用接入、汇聚、核心三层树形拓扑；受顶层高端口核心路由器高昂造价制约，逐级上联存在 `4` 比 `1` 至 `20` 比 `1` 的严重**带宽超订**（Oversubscription）。然而现代云微服务扇出调用、分布式存储多副本同步（第 4.3 节）与并行计算状态交换，使机房内部服务器间的**东西向流量**（East-West traffic）占比超过 `75%`；树形超订根部会沦为跨机柜通信的严重拥塞瓶颈，且顶层单点故障影响面极大。

现代数据中心普遍基于查尔斯·克洛斯（Charles Clos）1953 年的多级交叉无阻塞交换思想，用大批量同规格的低端口商用交换芯片（Commodity Switch）搭建两层**脊叶**（Spine-Leaf）或三层**胖树**（Fat-Tree）拓扑，如下图所示。

![数据中心 Clos 脊叶胖树拓扑、ECMP 大象流碰撞与 TCP Incast 及 DCTCP 拥塞治理图。左栏对比传统园区三层根部超订树与 1 比 1 全对分无阻塞两层脊叶拓扑，并展示两条 100G 大象流因五元组哈希同落脊 S1 引发的局部拥塞；右栏展示多台工作节点同步扇入打爆叶交换机浅缓冲触发 Incast 超时崩溃，以及 DCTCP 在极浅队列阈值 K 标记 ECN 并按拥塞程度比例平滑缩窗的机理。](fig/clos_incast_dctcp.svg){width=94%}

在**两层脊叶拓扑**中，机柜内服务器接入机顶（Top-of-Rack，简称 ToR）叶交换机（Leaf），每台叶交换机上行与**每一台**脊交换机（Spine）全交叉互连。任意两台跨机柜主机通信恒定只经“源叶、某台脊、目的叶”两跳核心转发，延迟高度均匀；只要叶交换机上联总带宽与下行服务器总带宽保持 `1` 比 `1` 对等，全网即达成第 3.5.4 节定义的**无阻塞全对分带宽**（full bisection bandwidth）。当规模超出单跳端口上限时，可将脊叶单元（Pod）扩展为全用偶数 $k$ 端口同款商用交换机组成的**三层 $k$ 元胖树**（$k$-ary Fat-Tree）[^al-fares-fattree]，全网设 $k$ 个汇聚单元（各含 $\frac{k}{2}$ 台边缘叶交换机与 $\frac{k}{2}$ 台汇聚交换机）及顶层 $\frac{k^2}{4}$ 台核心交换机，每台叶交换机以 $\frac{k}{2}$ 个下行口接主机、$\frac{k}{2}$ 个上行口接本单元汇聚层。仅用 $\frac{5}{4}k^2$ 台统一的 $k$ 端口交换机，即可按 `1` 比 `1` 全对分带宽无阻塞互连 $\frac{k^3}{4}$ 台主机。如配套代码 `code/dcn_rdma.py` 中的 `fat_tree_capacity` 所算，采用 `64` 端口 `100 Gbps` 交换机（$k=64$）时，`5120` 台交换机即可无阻塞连接 `65536` 台主机，提供 `3276.8 Tbps` 全对分带宽。

[^al-fares-fattree]: 见 Mohammad Al-Fares、Alexander Loukissas 与 Amin Vahdat 发表在 ACM SIGCOMM 2008 上的奠基论文《A Scalable, Commodity Data Center Network Architecture》。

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

在多路径负载分担上，脊叶网默认借第 4.2.1 节的**等价多路径**（ECMP）按五元组静态哈希选路。机房内海量几千字节的短查询**老鼠流**（mice flows）凭大数定律可均匀铺满各脊链路；但占总字节量八成以上的少数满线速长寿**大象流**（elephant flows）却极易因无状态静态哈希发生**哈希碰撞**。如前图左栏与下方 `compare_ecmp_and_adaptive` 所示，两条 `100 Gbps` 大象流若碰巧同余落到脊 `S1`，单条 `100 Gbps` 上联口便承受 `200 Gbps` 需求而令两流吞吐双双腰斩，旁侧空闲脊链路却零负载闲置。工程上为此引入三类改进，一是趁同流微突发空闲间隙（大于路径传播延迟差以免乱序）重选轻载路径的 **Flowlet 切分**；二是配合网卡硬件乱序重排缓冲逐包轮转分发的**包喷洒**（Packet Spraying）；三是交换芯片按本地出端口实时队列深度动态导流的**自适应路由**（Adaptive Routing）。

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

边缘机顶交换机还面临更具破坏力的 **TCP 扇入吞吐崩溃**（**TCP Incast**）。高速商用交换芯片为支撑数十个百吉比特端口纳秒级存取，只能采用片上共享静态随机存取存储器（SRAM），整芯片**浅缓冲区**（shallow buffer）总量仅 `32` 至 `128 MiB`。在搜索检索、缓存批量拉取或存储条带读取等**多对一扇入同步读取**场景中，聚合节点同时向数十台工作节点发并发子请求，并须等**最慢一台**回齐分片方能推进。数十台节点几乎在同一微秒把响应冲向聚合节点所在的同一个叶交换机下行口，瞬时微突发在数十微秒内灌满浅缓冲引发批量丢包；部分连接因整窗丢失凑不够重复确认，被迫跌入长达数毫秒至百毫秒级的最小重传超时（$\text{RTO}_{\min}$）空等，拖累整次同步请求吞吐暴跌九成以上。

传统 TCP（如 Reno 或 CUBIC）仅凭丢包或单比特通知充当滞后的二值信号，一旦感知拥塞无论轻重一律将窗口粗暴减半（$\text{cwnd} \leftarrow \text{cwnd}/2$），陷入浅队列排空掉速与深队列毫秒级高延迟的两难。穆罕默德·阿里扎德（Mohammad Alizadeh）等人为此提出**数据中心 TCP**（Data Center TCP，简称 **DCTCP**）[^dctcp-alizadeh]，利用网际首部**显式拥塞通知**（Explicit Congestion Notification，简称 **ECN**）提炼出多比特拥塞程度。

[^dctcp-alizadeh]: 见 Mohammad Alizadeh、Albert Greenberg、David A. Maltz、Jitendra Padhye 等人发表在 ACM SIGCOMM 2010 上的论文《Data Center TCP (DCTCP)》，现已标准化为 RFC 8257。

DCTCP 令交换机在出端口设置极浅队列阈值 $K$（仅几十个包，对应数微秒排队），入队时瞬时队列一旦超 $K$ 便把 IP 首部 ECN 标为“经历拥塞”（`CE`）并由接收端回告；发送端统计每轮窗口内 `CE` 分组占比 $F = \frac{N_{\text{CE}}}{N_{\text{total}}}$，以权重 $g$（常取 $\frac{1}{16}$）平滑更新拥塞程度因子 $\alpha \in [0, 1]$，并在 $F > 0$ 时按比例精细缩窗

$$
\alpha \leftarrow (1 - g)\,\alpha + g\,F, \qquad \text{cwnd} \leftarrow \text{cwnd} \times \left(1 - \frac{\alpha}{2}\right)
$$

轻微越过阈值 $K$（$\alpha$ 极小）时仅微幅调窗几个百分点以免排空掉速；多流扇入剧烈冲高（$F \to 1, \alpha \to 1$）时则退化为减半强力退避。在配套代码 `code/dcn_rdma.py` 的 `16` 流浅缓冲（容量 `120` 包、$K = 30$ 包）扇入仿真中，传统丢包腰斩累计丢包 `190` 个，而下方的 `dctcp_update_window` 全程保持 `0` 丢包与 `100%` 满链路吞吐，留足空闲共享缓冲吸收微突发。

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

DPDK 与 DCTCP 虽分别消除了内核切换税与交换机深队列，但若仍由主机通用 CPU 用软件逐包运行可靠传输层状态机，在单机多卡 `400 Gbps` 乃至 `800 Gbps` 规模下依旧消耗可观算力并受软件调度抖动困扰。**远程直接内存访问**（Remote Direct Memory Access，简称 **RDMA**）迈出了更彻底的一步，它不仅旁路操作系统内核，更将**整套可靠传输层协议（分段、保序、校验、滑动窗口与重传）固化卸载至专用智能网卡硬件**（RDMA-enabled NIC，简称 **RNIC**），使应用获权后直接读写远端主机虚拟内存，端到端延迟压至 `1` 至 `2` 微秒级且数据搬运期间 CPU 接近零开销，如下图所示。

![RDMA 内存注册与队列对架构、单双边语义对比及 RoCEv2 PFC 加 DCQCN 无损协同图。左栏展示用户态内存经钉住注册获取本地与远程密钥、通过队列对门铃直驱智能网卡硬件传输层，并对比需远端 CPU 预投递描述符的双边通信与远端 CPU 全程零参与的单边直接读写；右栏展示 RoCEv2 的 UDP 4791 端口封装，以及交换机浅水位 ECN 触发 CNP 主动降速配合高水位 PFC 暂停帧兜底防丢包的双防线机制。](fig/rdma_qp_rocev2.svg){width=94%}

为在旁路内核的同时严守虚拟内存隔离（第 4.1 节），RDMA 采用“控制面内核注册授权、数据面网卡硬件核验直通”架构。第一，通信前应用经控制面调用将用户态缓冲区注册为归属特定**保护域**（Protection Domain，简称 PD）的**内存区域**（Memory Region，简称 MR）。内核驱动将该虚拟区间的物理页在主存中**钉住锁定**（Pinning）以防换出或迁移，把虚拟到物理 DMA 地址映射刷入 RNIC 片上内存转换表（MTT），并签发供本机校验的**本地密钥** `lkey` 与按需授予远端对等方的**远程密钥** `rkey`。第二，数据面通信依托映射在用户态的环形**队列对**（Queue Pair，简称 **QP**，含**发送队列 SQ** 与**接收队列 RQ**）及关联的**完成队列**（Completion Queue，简称 **CQ**）。应用发请求无需系统调用，直接向 SQ 或 RQ 填入描述操作码、虚拟地址、长度与密钥的**工作队列元素**（WQE）并写一次网卡**门铃寄存器**（Doorbell）；RNIC 经 DMA 取走 WQE 并在硬件完成可靠收发后，向 CQ 写回**完成队列元素**（CQE）供应用轮询。

队列对之上支持两类截然不同的通信语义。**双边操作**（`Send` / `Recv`）要求**远端 CPU 事先在远端 RQ 中预投递 `Recv WQE`** 指定落盘缓冲（若 RQ 为空则硬件回送未就绪否定确认 `RNR NAK`），数据收妥后产生接收 CQE 通知远端 CPU，适合传递远程过程调用控制消息或交换 `（远端虚拟基址 VA, rkey）` 元数据。**单边操作**（`RDMA Write`、`RDMA Read` 及远端原子操作 `RDMA Atomic`）则凭事先获知的 `（远端 VA, rkey）`，由源端直接在 SQ 投递读写请求；请求抵达远端 RNIC 后，远端网卡硬件独自查表核验 `rkey` 与地址上下界，直接经 PCIe DMA 读写远端主存并回传硬件确认，**远端操作系统与业务 CPU 全程零参与、零中断、甚至零感知**。配套代码 `code/dcn_rdma.py` 中的 `RdmaTargetNode` 对比了双边与单边语义及硬件越界拦截。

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

RDMA 早年依托链路层内置信用流控（第 3.5.4 节）原生不丢包的专有 **InfiniBand**（简称 IB）网络；为复用通用以太网 IP 脊叶交换生态，工业界广泛部署第二版**基于融合以太网的 RDMA**（RoCEv2），将 IB 传输首部（BTH）与载荷封装在标准 **IP 加 UDP**（固定目的端口 `4791`，源端口填入流哈希熵供交换机 ECMP 分流）分组中跨子网转发。然而主流 RNIC 为节省片上面积普遍固化极简的硬件**回退 N 步**（Go-Back-N，第 4.2.2 节）按序接收状态机，一旦以太网浅缓冲微突发丢掉单包，后续高速在途抵达的整窗分组均会被当作乱序包丢弃并引发整窗回退重传（新一代智能网卡虽逐步引入选择性重传与乱序放置，营造零拥塞丢包的无损以太网仍是大规模 RoCEv2 高吞吐基石）。为此 RoCEv2 采用“链路层 **PFC** 兜底防丢包”与“端到端 **DCQCN** 浅水位主动降速”双防线协同。

第一道兜底防线是 IEEE `802.1Qbb` **基于优先级的流量控制**（Priority-based Flow Control，简称 **PFC**），将链路划分为 `8` 个独立优先级队列，仅对承载 RoCEv2 的无损优先级启用逐跳反压。当下游入端口接收缓冲水位触及暂停阈值 $X_{\text{off}}$ 时，硬件立即向直连上游发 `PAUSE` 帧冻结该优先级发包（其余有损 TCP 优先级照常通行），排空回落至恢复阈值 $X_{\text{on}}$ 后再解除暂停以守住零丢包底线。但常态依赖逐跳 PFC 反压潜藏三大系统风险，一是**队头阻塞与拥塞树扩散**，暂停向上游逐跳回溯，连累途经同一上游入端口去往其他健康节点的无辜受害流；二是路由瞬态微环路引发多台交换机循环互等的 **PFC 死锁**；三是故障网卡连发暂停帧锁死交换网的**暂停风暴**（须靠交换机硬件看门狗超时熔断）。

为此 RoCEv2 引入朱一博（Yibo Zhu）等人提出的**数据中心量化拥塞通知**（Data Center Quantized Congestion Notification，简称 **DCQCN**）[^dcqcn-zhu]充当常态控速主力，赶在队列涨至 $X_{\text{off}}$ **之前**压低源端发包速率。

[^dcqcn-zhu]: 见 Yibo Zhu、Haggai Eran、Daniel Firestone、Chuanxiong Guo 等人发表在 ACM SIGCOMM 2015 上的论文《Congestion Control for Large-Scale RDMA Deployments》。

DCQCN 由交换机、接收端网卡（NP）与源端网卡（RP）纯硬件闭环运行。交换机出端口在远低于 $X_{\text{off}}$ 的浅阈值标 ECN `CE`；接收端网卡检出 `CE` 后自动在时间窗内合并回发高优先级**拥塞通知分组**（Congestion Notification Packet，简称 **CNP**）；源端网卡初始将拥塞因子 $\alpha$ 置 `1` 以抑制满线速起跑突发，收到 CNP 时保存恢复目标 $R_t \leftarrow R_c$、调高 $\alpha$ 并按 $R_c (1 - \alpha / 2)$ 乘法降速，连续无 CNP 周期则衰减 $\alpha$ 并经快速恢复与加性增平滑探回线速。在配套代码 `code/dcn_rdma.py` 的三源突发写入仿真中，单靠 PFC 会触发 `13` 次暂停，而下方的 `DcqcnRateController` 全程 `0` 次触发 PFC 暂停并稳守零丢包。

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

纵览全节，从内核 NAPI 协议栈到 DPDK 与 XDP 快路径，再从 Clos 脊叶胖树 DCTCP 浅队列治理到硬件卸载的 RDMA 与 RoCEv2 无损协同，数据中心网络完成了从毫秒级尽力转发向微秒级零拷贝直达的跨越。这套高吞吐低延迟的数据中心网络与 RDMA 单双边通道，向上既支撑第 4.3 节分布式存储与共识系统的低延迟状态复制，也是第 8.1 节大模型分布式训练集合通信与第 8.2 节跨机分布式推理高速传输键值缓存及激活张量的核心通信底座。

## 本节核心问题参考解答

关于 Linux 内核收包链路、NAPI 防活锁机制与百吉比特每包周期墙。网卡校验帧后按 RSS 五元组哈希选定队列并经 DMA 写入内核接收环；首包触发 MSI-X 硬中断后立即屏蔽本队列硬中断，交由 NAPI 软中断按固定配额（`budget = 64`）批量轮询拉包，排空队列后才重开硬中断以根除高负载中断活锁，随后结合 GRO 组装 `sk_buff` 遍历 IP/TCP 栈并在系统调用时拷入用户态。`100 Gbps` 满载 `64 B` 小包（含线路开销 `84 B`）达 `148.81 Mpps`，每包仅 `6.72 ns`（`3 GHz` 核约 `20` 周期），而内核通用路径在 `sk_buff` 分配、协议栈锁过滤、跨态拷贝缓存缺失及系统调用 TLB 刷新上每包耗费两千余周期，单核仅约 `1.25 Mpps`，导致多核 CPU 被耗尽。

关于 DPDK 用户态内核旁路与 eBPF / XDP 驱动快路径的对比。DPDK 借 VFIO 与 IOMMU 将网卡寄存器及常驻大页对象池直映用户态，靠独占绑核 PMD 忙等批量轮询与无锁环传指针消除中断、`sk_buff` 分配、切换与拷贝，达成单核 `20 Mpps` 转发，代价是空闲满核功耗及脱离内核 TCP 生态。eBPF / XDP 将经内核验证器静态证明安全并由 JIT 编译的机器码挂在驱动分配 `sk_buff` 之前的最早钩子点，凭 `XDP_DROP` 与 `XDP_TX` 实现单核三千万包级抗 DDoS 丢包和四层负载均衡，并借 `XDP_PASS` 与内核协议栈无缝协同。

关于 Clos 胖树无阻塞拓扑、大象流碰撞以及 TCP Incast 与 DCTCP 机制。传统三层树根部带宽超订难以承载占比超七成的机房东西向流量；两层脊叶与三层 $k$ 元胖树用 $\frac{5}{4}k^2$ 台统一 $k$ 端口商用交换机即可按 `1` 比 `1` 无阻塞全对分带宽互连 $\frac{k^3}{4}$ 台主机，并借 Flowlet 切分、包喷洒或自适应路由化解静态 ECMP 大象流碰撞。多对一同步扇入（Incast）会瞬时灌满交换芯片浅共享缓冲，引发整窗丢包与毫秒级重传超时崩溃；DCTCP 在极浅队列阈值 $K$ 标记 ECN `CE`，按每轮标记占比平滑更新 $\alpha$ 并按 $\text{cwnd}(1 - \alpha/2)$ 比例微调窗口，兼顾满吞吐与微秒级浅队列。

关于 RDMA 内存密钥与队列对架构、单双边语义及 RoCEv2 无损协同。RDMA 旁路内核并将可靠传输层卸载至智能网卡 RNIC；控制面注册内存区域（MR）钉住物理页、刷入网卡页表并签发保护域下的 `lkey` 与 `rkey`，数据面直接向用户态队列对（SQ/RQ）写 WQE 敲门铃并轮询完成队列（CQ）收 CQE。双边 `Send/Recv` 需远端 CPU 预投递接收描述符并收 CQE 感知控制消息；单边 `RDMA Write/Read/Atomic` 由远端网卡硬件核验 `rkey` 与边界后经 DMA 直写直读远端主存，远端 CPU 全程零参与。RoCEv2 用 UDP `4791` 端口承载 RDMA，针对硬件按序重传对丢包的敏感性，以浅水位 ECN 触发 CNP 驱动源端网卡执行 DCQCN 调速为主力稳住浅队列，以高水位 $X_{\text{off}}$ 触发 `802.1Qbb` PFC 暂停帧为最后兜底守住零丢包，规避拥塞树扩散、环路死锁与暂停风暴。

## 参考来源

- Mohammad Al-Fares, Alexander Loukissas, Amin Vahdat，《A Scalable, Commodity Data Center Network Architecture》，发表于 ACM SIGCOMM 2008（基于商用交换机搭建三层 $k$ 元胖树无阻塞数据中心网络拓扑的奠基论文）。
- Mohammad Alizadeh, Albert Greenberg, David A. Maltz, Jitendra Padhye 等，《Data Center TCP (DCTCP)》，发表于 ACM SIGCOMM 2010 及互联网标准 RFC 8257（TCP Incast 浅缓冲微突发剖析与基于 ECN 标记占比平滑缩窗机制的核心来源）。
- Yibo Zhu, Haggai Eran, Daniel Firestone, Chuanxiong Guo 等，《Congestion Control for Large-Scale RDMA Deployments》，发表于 ACM SIGCOMM 2015（大规模 RoCEv2 部署中 PFC 风险分析与 DCQCN 三方硬件拥塞控制协议奠基论文）。
- Toke Høiland-Jørgensen, Jesper Dangaard Brouer, Daniel Borkmann, John Fastabend 等，《The eXpress Data Path, Fast Programmable Packet Processing in the Operating System Kernel》，发表于 ACM CoNEXT 2018（Linux 内核 eBPF / XDP 驱动早钩子快路径架构与性能评估来源）。
- Linux Kernel Documentation *NAPI and Scaling in the Linux Networking Stack (RSS, RPS, GRO)*、DPDK Project *Programmer's Guide* 以及 InfiniBand Trade Association *InfiniBand Architecture Specification (RoCEv2 Annex A17)*（内核收包软中断、VFIO 大页轮询驱动与 RDMA 队列对及内存注册规范来源）。
