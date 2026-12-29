# 输入输出基础与外设

一颗主频 2 GHz 的中央处理器（central processing unit，简称 CPU）每 0.5 纳秒推进一个时钟节拍，片外动态随机存取存储器（dynamic random-access memory，简称 DRAM）也在数十纳秒的确定性窗口内响应访存事务。一旦越过处理器与主存构成的同步数字边界，外部物理世界的时间尺度立刻拉开三至六个乃至九个数量级的速度鸿沟。人类手指敲击机械键盘时，两次按键间隔长达百毫秒，金属簧片闭合弹跳持续 5 至 20 毫秒，平均数据速率不足每秒百字节；异步串口每隔近百微秒才移入一帧字节；声卡数模转换器要求每隔二十余微秒严格等时供入一组音频样点，毫秒级断流便会诱发刺耳爆音；万兆网卡与非易失性内存主机控制器接口规范（Non-Volatile Memory Express，简称 NVMe）固态盘每秒涌入数百万次事件，吞吐速率高达数十吉字节每秒。面对快慢悬殊的外部设备（peripheral device），处理器既不能遗漏异步到达的外设事件，也不能将吉赫兹指令周期耗费在空转等待上，输入输出（input/output，简称 I/O）子系统的软硬件协同架构由此展开。

在系统级芯片（system on chip，简称 SoC）与通用计算机主板中，外设既涵盖外部接入的键盘、显示器与扬声器，也涵盖硅片内部集成的通用引脚、异步串口与硬件定时器。处理器直接执行指令读写设备寄存器完成控制配置与数据交接的交互方式称为程序控制输入输出（programmed I/O，简称 PIO）。从设备寄存器的编址与强序通路出发，经由轮询与中断的定量开销反转及平台级中断仲裁，再深入嵌入式通用外设与音视频交互设备的实时缓冲状态机，可以完整呈现同步计算核心驾驭异构外设的硬件机理。

## 设备控制器寄存器语义与内存映射强序通路

处理器无法按访问 DRAM 的固定节拍直接驱动物理外设，根源在于外部介质横跨机械触点、液晶像素矩阵、声学换能器与高速光电链路，驱动电压与定时协议差异悬殊。代表性外设的物理信号特征、持续吞吐量级与实时约束如下表所示。

| 典型外设类别 | 物理信号特征 | 持续吞吐速率量级 | 时间约束与交互特征 |
|---|---|---|---|
| 机械键盘与光电鼠标 | 簧片触点通断与位移采样 | 10 B/s 至 1 kB/s | 稀疏随机到达，人类交互感知延迟上限约 10 至 20 ms |
| 通用异步串口 | 双线基带高低电平码元 | 1 kB/s 至 500 kB/s | 无随路时钟，新字节移入前逾期未取即发生覆盖丢失 |
| 数字音频接口 | 定频声压电压离散采样序列 | 100 kB/s 至 2 MB/s | 严格等时流传输，毫秒级缓冲区欠载即产生断音爆音 |
| 光栅显示控制器 | 二维像素矩阵按帧周期送显 | 500 MB/s 至 10 GB/s | 硬实时光栅扫描，帧更新与扫描失步即引发画面撕裂 |
| 高速网卡与 NVMe 闪存 | 多通道千兆差分高速串行帧 | 10 GB/s 至 64 GB/s | 每秒数百万次并发完成事件，中断上下文切换成瓶颈 |

为屏蔽模拟电平转换与介质时序差异，计算机在互连总线与物理外设之间设置设备控制器（device controller）。设备控制器对下管理串并转换、信号调制与介质状态机，对上向处理器公开一组字宽规整（8 至 64 位）的编程寄存器窗口，其物理连接与速率解耦结构如下图所示。

![处理器主存域通过控制、状态与带硬件副作用的数据缓冲寄存器同异构外设控制器物理互连并实现九个数量级速率解耦。](fig/controller_regs.svg){width=88%}

设备控制器向软件公开的接口收敛为三类核心寄存器。第一类是控制寄存器（control register），供处理器写入工作模式参数与触发命令，例如设定波特率分频值、配置引脚方向、开关中断掩码或向启动位写 1 触发发送。第二类是状态寄存器（status register），供处理器读取硬件运行态势，包括接收数据就绪位、发送器忙标志及校验错误位。为防止处理器与硬件并发修改同一状态字引发竞态，控制器普遍采用写一清零（write-one-to-clear，简称 W1C）电路设计。软件读出状态字并服务完某个事件后，仅向该标志位写 1 即可单独将其复位，向其余位写 0 不会触动同一周期内硬件新置位的并发标志，规避了传统“读出、改位、整字写回”误清新生状态的风险。

第三类是数据缓冲寄存器（data buffer register），充当交接有效载荷的收发窗口。普通静态随机存取存储器（static random-access memory，简称 SRAM）具备幂等记忆语义，写入某值后反复读取十次仍返回同一数值；外设数据寄存器则普遍带有强烈的硬件副作用（hardware side effect）。读取一次串口接收数据寄存器会自动驱动硬件从接收队列头部弹出一字节，并在队列排空时清除接收就绪位；向同一物理地址执行写操作则会将待发字节推入另一条独立的发送移位队列。多读一次或少写一次都会直接破坏外设协议流，这也是调试器在观测外设窗口时绝不能像扫描普通内存那样盲目批量读取数据寄存器地址的根本原因。

围绕处理器指令如何寻址设备寄存器，体系结构演化出两类编址范式，其地址译码路径与强序防护通路如下图所示。

![独立端口编址与内存映射编址的地址译码差异，以及保障设备寄存器精确读写语义的编译器、硬件栅栏与不可缓存页属性三重强序通路。](fig/pmio_mmio_order.svg){width=88%}

第一类是独立端口编址（port-mapped I/O，简称 PMIO），代表为传统 x86 架构。x86 在物理主存空间之外单独设立 64 KiB（`0x0000` 至 `0xFFFF`）专属端口空间，常规 `MOV` 指令无法触达，必须执行专用 `IN` 与 `OUT` 指令才能选通传统键盘或早期串口。PMIO 虽不占用早期窄位宽处理器的主存地址，但 64 KiB 上限无法容纳现代图形处理器（graphics processing unit，简称 GPU）数吉字节的显存窗口，且不支持常规基址变址寻址，C 语言驱动须借助内联汇编封装调用。

第二类是内存映射输入输出（memory-mapped I/O，简称 MMIO）。在物理地址充裕的 64 位架构中，RISC-V 与 ARM 完全取消专用 I/O 指令，现代 x86 上的高速外设组件互连（Peripheral Component Interconnect Express，简称 PCIe）外设也全面采用 MMIO。芯片在统一物理地址空间（physical address space）内划出专属区间指派给各外设控制器，例如某 RISC-V SoC 将 `0x8000_0000` 起映射给片外 DRAM，将 `0x1000_0000` 映射给串口，将 `0x0C00_0000` 映射给中断控制器。处理器复用标准加载指令 `lw` 与存储指令 `sw` 即可经片上地址译码器直达目标寄存器，驱动程序亦可直接通过 C 结构体指针操作硬件。

复用普通访存指令访问带硬件副作用的 MMIO 寄存器时，软硬件必须协同构筑三道强序防线。第一道位于编译器层，即 C 语言指针的 `volatile` 类型限定符。对普通指针编写状态轮询循环时，开启 `-O2` 优化的编译器见循环内无写入语句，会将状态值一次性读入通用寄存器反复比较旧值而陷入死循环，也会将连续两次控制脉冲写操作合并删除。声明 `volatile` 可明确告知编译器每次读写均具外部副作用，强制按源码次序、次数与位宽逐笔生成真实访存指令。

第二道位于处理器微结构层，即显式硬件内存栅栏（memory fence）指令。`volatile` 仅约束编译期静态指令顺序，管不到运行期超标量乱序核的写缓冲器（store buffer）重排。当驱动先向可缓存主存写入待发载荷、紧接着写控制寄存器启动设备（工程上称敲响设备门铃，doorbell）时，在弱内存序的 RISC-V 或 ARM 核心上，控制寄存器写事务可能越过尚在写缓冲器排队的主存写先行抵达外设，导致设备读到主存旧数据。驱动必须在主存准备与门铃写入之间插入硬件栅栏指令（如 RISC-V 的 `fence iorw, iorw`），排空前序写缓冲器以保障数据落定先于门铃触发的因果次序。

第三道位于虚拟内存页表与物理内存属性层，即不可缓存且强序的设备内存页属性（如 RISC-V 的 `Svpbmt` 扩展 I/O 属性与 ARM 的 `Device-nGnRnE` 属性）。操作系统必须将 MMIO 区间标记为旁路各级高速缓存、禁止推测预取、禁止写合并的设备内存。若误配为普通写回可缓存内存，轮询状态寄存器将命中片上 SRAM 缓存旧值，硬件预取器还可能超前读取数据寄存器误弹接收字节，写回缓存更会吞并连续控制脉冲。与此同时，由于外设物理基址直接暴露硬件控制权，操作系统仅在内核态页表中映射 MMIO 区间（或仅将经过安全隔离的门铃页映射给特定受信任的用户态驱动进程），防止普通用户程序越权读写硬件寄存器危害系统稳定。

## 轮询与中断开销反转及平台级中断仲裁

建立可靠的寄存器访问通路后，处理器还须解决何时读写外设的时间同步矛盾，工程上由此分化出忙等轮询（polling）与异步中断（interrupt）两种基础机制。轮询又称忙等（busy-waiting），由处理器在循环中主动反复读取状态寄存器直至就绪位置位。轮询无需切换特权级或压栈保存寄存器，单次检查与取数仅需数十周期；但在外设未就绪期间会让处理器空转消耗整核算力。

异步中断将通知主动权交给设备控制器。处理器下发命令后照常执行计算任务，待外设完成收发后主动拉高中断请求线（interrupt request，简称 IRQ）。处理器在指令提交边界采样到外部中断且确认使能打开（如 RISC-V 控制状态寄存器 `mstatus.MIE` 与 `mie.MEIE` 均为 1）时，硬件原子完成四步现场保护，即将断点地址存入 `mepc`、将异步中断原因写入 `mcause`、清零全局中断使能防止同级递归重入，并将程序计数器跳往 `mtvec` 指向的中断服务程序（interrupt service routine，简称 ISR）；待 ISR 保存通用寄存器、取走外设数据并清零设备中断源后，执行 `mret` 返回原断点。在电气层，电平触发（level-triggered）在未处理完前维持有效电平，支持多设备开漏共享且不易漏事件，但要求 ISR 必须在开中断前彻底清除设备状态以防重复陷入引发中断风暴；边沿触发（edge-triggered）锁存电平跳变沿，对撤除信号滞后不敏感，但在高噪或共享线场景下存在重叠跳变沿漏检风险。

单次中断进出 ISR 涉及数十个寄存器压栈出栈、流水线冲刷以及冷热工作集切换带来的缓存未命中，完整开销常达上千周期。下面的 `eval_io_overhead` 函数定量核算了中断模式的处理器周期占比、轮询模式的有效处理占比及中断过载塌陷的临界事件速率。

```python
def eval_io_overhead(event_rate_hz, cpu_freq_hz=2_000_000_000, poll_cycles=30, isr_cycles=1200, fifo_watermark=1):
    """核算中断模式 CPU 占比、轮询有效处理占比与触发中断活锁的临界事件速率。"""
    if cpu_freq_hz <= 0 or fifo_watermark < 1 or isr_cycles <= 0 or poll_cycles <= 0:
        raise ValueError("invalid timing or watermark parameters")
    irq_rate = event_rate_hz / fifo_watermark
    irq_cpu_share = (irq_rate * isr_cycles) / cpu_freq_hz
    poll_active_share = (event_rate_hz * poll_cycles) / cpu_freq_hz
    livelock_rate_hz = (cpu_freq_hz / isr_cycles) * fifo_watermark
    return round(irq_cpu_share, 6), round(poll_active_share, 6), round(livelock_rate_hz, 1)
```

设处理器主频为 2 GHz，单次中断总开销 `isr_cycles` 为 1200 周期，轮询单次处理开销 `poll_cycles` 为 30 周期，随外设事件率升高立即呈现出清晰的开销反转规律，如下图所示。

![单核处理器周期占用率随外设事件速率攀升的演变曲线，对比逐事件中断在高频网络包下的活锁塌陷与自适应混合轮询及队列水位批处理开销。](fig/pio_irq_livelock.svg){width=88%}

在低频端，100 Hz 键盘事件每秒仅消耗 120,000 周期，占单核 0.006% 算力，而独占忙等轮询会空耗 100% 周期。在中速端，115200 bps（每秒 11520 帧）的串口逐字节中断耗费 0.6912% 算力；若在控制器内增设先进先出队列（first-in first-out，简称 FIFO）硬件缓冲并将触发水位线 `fifo_watermark` 设为 14 字节，攒满 14 字节才发一次中断批量读空，开销便骤降 14 倍至 0.0494%。在高频端，当高速网卡或 NVMe 固态盘每秒涌入 250 万次事件时，逐事件中断需求达单核算力的 150%；一旦事件率越过临界值 1.67 MHz，处理器 100% 周期均耗在进出 ISR 现场切换上而无法推进任何上层业务，有效吞吐归零，陷入中断活锁（interrupt livelock）[^351-mogul-1997]。同等 250 万次每秒负载改用主动轮询仅需 3.75% 的有效指令周期。

现代系统为此发展出两类工程方案。第一类是 Linux 网络子系统的新型应用编程接口（New API，简称 NAPI，低速靠中断唤醒、高速自动关闭网卡中断并切入定额批量轮询的自适应混合收包机制），首包中断到达后关中断按配额连续轮询收包，既把上千周期的中断进入开销均摊到数十个数据包上，又借助配额上限防止单个繁忙网卡长期独占核心饿死其他用户线程，待流量退潮排空队列后再重开中断回归低功耗休眠。第二类是数据平面开发套件（Data Plane Development Kit，简称 DPDK，用户态绑核全速轮询网卡框架）与存储性能开发套件（Storage Performance Development Kit，简称 SPDK，用户态无锁全轮询 NVMe 驱动框架），以专属物理核心永久关中断纯轮询换取微秒级尾部延迟与千万级每秒事件吞吐。

在挂载数十个外设的多核 SoC 中，汇聚外设请求并裁决投递目标的硬件枢纽是中断控制器，主流标准包括 RISC-V 平台级中断控制器（Platform-Level Interrupt Controller，简称 PLIC）[^351-riscv-plic-2023]、x86 高级可编程中断控制器（Advanced Programmable Interrupt Controller，简称 APIC）与 ARM 通用中断控制器（Generic Interrupt Controller，简称 GIC）。RISC-V PLIC 的仲裁与认领闭环如下图所示。

![平台级中断控制器经网关锁存、使能矩阵与优先级阈值过滤向目标核心投递请求，并由原子认领与完成写回构成防重入闭环及向门铃内存写演进。](fig/plic_arbitration.svg){width=88%}

RISC-V PLIC 将外设中断源按正整数 `1..N` 编号（0 保留表示无中断），通过四步 MMIO 闭环工作。第一，各源信号经入口网关（gateway）锁存至待决位图（Interrupt Pending，简称 IP），且网关在未收到完成通知前保持关闭以阻断同源重入。第二，每个源配有独立优先级（0 为禁用，值越大越优先），每个核心特权级中断上下文（Context）配有独立使能位图（Interrupt Enable，简称 IE）。第三，组合逻辑在同属 IP 为 1 且 IE 为 1 的候选源中选出最高优先级（同级并列严格由源编号更小者胜出），仅在严格大于该上下文 `Threshold` 阈值寄存器时拉高目标核心外部中断线。第四，核心读 `Claim` 寄存器原子取走获胜源号并自动清零 IP 位防止多核重领，服务完毕后再将该源号写回 `Complete` 寄存器重开网关。下面的 `RiscvPlic` 类实现了这一仲裁状态机。

```python
class RiscvPlic:
    """符合 RISC-V PLIC 规范的平台级中断控制器教学状态机（支持优先级、使能、阈值与原子认领）。"""

    def __init__(self, num_sources=8, num_contexts=2):
        self.priority = [0] * (num_sources + 1)
        self.pending = set()
        self.claimed = set()
        self.enable = [set() for _ in range(num_contexts)]
        self.threshold = [0] * num_contexts

    def raise_irq(self, src):
        """外设触发中断请求，网关仅在该源未处于已认领处理态时置位待决标志。"""
        if src > 0 and src not in self.claimed:
            self.pending.add(src)

    def best_pending(self, ctx):
        """按优先级严格大于阈值且同级源号最小优先的规则选出目标上下文的最高待决中断源。"""
        best_src, best_prio = 0, self.threshold[ctx]
        for src in sorted(self.pending & self.enable[ctx]):
            prio = self.priority[src]
            if prio > 0 and prio > best_prio:
                best_src, best_prio = src, prio
        return best_src

    def claim(self, ctx):
        """原子认领最高优先级待决中断，清除待决位并关闭对应网关直至收到完成通知。"""
        src = self.best_pending(ctx)
        if src != 0:
            self.pending.remove(src)
            self.claimed.add(src)
        return src

    def complete(self, ctx, src):
        """处理器写回完成寄存器，重新打开对应中断源网关以放行后续新请求。"""
        if src in self.enable[ctx]:
            self.claimed.discard(src)
```

面向多队列高速 PCIe 外设向数十核并发投递上千路独立中断的需求，现代互连演进至消息信号中断（Message Signaled Interrupts，简称 MSI 与扩展版 MSI-X）。MSI 免除了物理中断铜线，由外设直接沿数据总线向中断控制器的门铃物理地址发起一笔携带 32 位向量号的标准内存写事务（posted write），既消除了引脚数量上限与共享线逐个查询状态寄存器的损耗，又允许操作系统将网卡的不同收发队列分别绑定至运行对应业务线程的处理器核心以保持本地缓存亲和性，更借总线写事务保序规则天然确保中断抵达核心时外设前序写入主存的数据载荷必定全局可见。

[^351-mogul-1997]: Jeffrey C. Mogul 与 K. K. Ramakrishnan 于 1997 年在《ACM Transactions on Computer Systems》发表《Eliminating Receive Livelock in an Interrupt-Driven Kernel》，揭示了高包率下的中断活锁机理并奠定了中断唤醒转定额轮询的现代驱动架构。
[^351-riscv-plic-2023]: RISC-V International 发布《RISC-V Platform-Level Interrupt Controller Specification》，定义了网关锁存、待决使能矩阵、同级最小源号优先、`Threshold` 阈值过滤与 `Claim`/`Complete` 原子闭环标准。

## 嵌入式通用引脚、异步串口与硬件定时器

下沉至微控制器与 SoC 内部，几乎每颗芯片都标配通用输入输出引脚、通用异步收发器与硬件定时器三类基石外设。最贴近封装焊盘的数字接口是通用输入输出引脚（general-purpose input/output，简称 GPIO），其驱动消抖电路与异步串口过采样时序如下图所示。

![通用输入输出引脚的推挽开漏输出与施密特迟滞消抖结构，以及通用异步收发器借十六倍过采样时钟在无随路时钟下锁定码元中心的判决时序。](fig/gpio_uart_oversample.svg){width=88%}

在 GPIO 输出侧，方向寄存器控制互补金属氧化物半导体（complementary metal-oxide-semiconductor，简称 CMOS）输出三态门的通断，提供推挽（push-pull）与开漏（open-drain）两种形态。推挽启用上下互补晶体管主动拉高至供电电压 $V_{\text{DD}}$ 或拉低至 0 V，驱动电流强且边沿陡峭；开漏关断上管仅保留下管拉低或高阻断开，配合外部公共上拉电阻支持多设备并联于同一导线实现免短路的硬件“线与”（wired-AND）仲裁，构成集成电路间总线（Inter-Integrated Circuit，简称 $\text{I}^2\text{C}$）等共享总线的电气基础。为避免多线程与 ISR 并发执行“读改写”产生引脚覆盖竞态，现代控制器增设独立置位 `OUT_SET` 与清零 `OUT_CLR` 寄存器，写 1 仅原子翻转目标位。在输入侧，片内可编程上拉（pull-up）与下拉（pull-down）电阻在外部开关断开时锚定默认电平，消除高阻悬空（floating）引脚拾取电磁杂波引起的随机翻转。针对机械簧片闭合弹开瞬间持续 5 至 20 毫秒的触点弹跳（contact bounce），模拟前端先借双阈值迟滞施密特触发器（Schmitt trigger）滤除微幅毛刺，数字后端再配合定时连续采样（如每 5 毫秒采样、连续三次一致才确认迁移）彻底滤除抖动，前端引脚复用器（Pin Mux）则按配置寄存器在 GPIO、串口与定时器通道间切换焊盘路由。

第二类常驻外设是承担控制台日志打印与模组互联的通用异步收发器（universal asynchronous receiver/transmitter，简称 UART）。UART 仅用发送线 `TX` 与接收线 `RX` 实现全双工通信，不设随路时钟导线，收发双方须预先约定一致的每秒码元速率即波特率（baud rate，如 9600 或 115200 bps）。如前图右栏所示，线路空闲维持高电平 1；发单字节时先拉低一拍发出起始位（start bit，0），随后按最低有效位先行（least significant bit first，简称 LSB-first）次序移出 5 至 8 位数据位 `D0..D7`，可选附加 1 位奇偶校验位（parity bit，偶校验凑偶数个 1，奇校验凑奇数个 1），最后拉高 1 至 2 拍发出停止位（stop bit，1）以留出下一帧起始下降沿边界。通用 8N1 配置每传 8 比特有效载荷共耗 10 码元周期，有效带宽效率为 80%。

缺乏随路时钟时，接收器依靠 16 倍过采样（16x oversampling）状态机恢复采样相位。内部采样时钟以标称波特率 16 倍运行，捕获下降沿后先数 8 拍走到起始位正中复核低电平以剔除窄毛刺，锁定相位后每隔 16 拍在各数据位与停止位的眼图中央稳健采样。只要收发双方相对时钟频偏总和小于约 4%，累积 10 位漂移仍不足半个码元（8 拍），停止位采样点未读到高电平 1 时则置位帧格式错误（framing error）。下面的 `encode_uart_frame` 与 `decode_uart_frame` 函数实现了异步帧编解码与检错逻辑。

```python
def encode_uart_frame(byte_val, parity="even", stop_bits=1):
    """将 8 位字节编码为起始位 0、低位先行数据位、可选奇偶校验位与停止位 1 的异步串行比特序列。"""
    if not (0 <= byte_val <= 255) or stop_bits not in (1, 2):
        raise ValueError("invalid byte_val or stop_bits")
    data_bits = [(byte_val >> i) & 1 for i in range(8)]
    ones = sum(data_bits)
    frame = [0] + data_bits
    if parity == "even":
        frame.append(ones % 2)
    elif parity == "odd":
        frame.append((ones + 1) % 2)
    elif parity != "none":
        raise ValueError(f"unknown parity mode {parity}")
    return frame + [1] * stop_bits


def decode_uart_frame(bits, parity="even", stop_bits=1):
    """校验并解码单帧 UART 比特序列，检出帧格式错误与奇偶校验错误。"""
    expected_len = 1 + 8 + (0 if parity == "none" else 1) + stop_bits
    if len(bits) != expected_len or bits[0] != 0 or any(b != 1 for b in bits[-stop_bits:]):
        return "FRAMING_ERROR", None
    data_bits = bits[1:9]
    ones = sum(data_bits)
    if parity == "even" and bits[9] != (ones % 2):
        return "PARITY_ERROR", None
    if parity == "odd" and bits[9] != ((ones + 1) % 2):
        return "PARITY_ERROR", None
    val = sum(bit << i for i, bit in enumerate(data_bits))
    return "OK", val
```

为防止高波特率下处理器响应稍迟引发移位覆盖（overrun error）并降低中断频率，工业级串口（如 `16550A` 与 `PL011`）内置 16 至 64 字节收发硬件 FIFO，并增设接收字符超时中断（RX timeout interrupt）。当终端仅发来两三字节短命令未达 14 字节水位线时，只要队列非空且线路静默超 4 个字符周期，硬件即补发超时中断唤醒处理器取走尾部残留字节，兼顾批量高吞吐与交互低延迟。

第三类基石外设是提供系统时间标尺与等效功率调制的硬件定时器（hardware timer），其计数通路与脉宽调制波形如下图所示。

![硬件定时器对总线时钟预分频计数生成系统周期节拍、利用比较寄存器输出可调占空比脉宽调制方波以及独立看门狗超时触发全芯片硬复位的结构。](fig/timer_pwm_wdt.svg){width=88%}

片上高频总线时钟先经预分频器（prescaler，简称 `PSC`）整数降频，驱动计数器寄存器 `CNT` 匀速递增，每触达自动重装载寄存器（auto-reload register，简称 `ARR`）上限即自动归零并发出周期溢出中断，为操作系统提供毫秒级调度节拍（system tick）。例如将 100 MHz 总线时钟按 100 分频获得 1 MHz 微秒脉冲，再令 `ARR` 取 1000，即可精准输出每毫秒一次的系统时间片基准。增设捕获比较寄存器（capture/compare register，简称 `CCR`）后，硬件在 `CNT < CCR` 期间输出高电平、`CNT >= CCR` 期间输出低电平，纯数字合成周期由 `ARR` 决定、高电平占空比（duty cycle）精确等于 $\text{CCR} / \text{ARR}$ 的脉宽调制（pulse-width modulation，简称 PWM）方波。借助人眼视觉暂留或直流电机绕组电感与转子惯性的天然低通滤波效应，改写 `CCR` 即可在开关晶体管接近零线性热耗的状态下平滑调节屏幕背光亮度、风扇转速与舵机转角。同源的看门狗定时器（watchdog timer，简称 WDT）由片内完全隔离的独立低频振荡器驱动倒计时，正常运行的系统软件须定期写入特定解锁序列将其刷新归满；一旦内核死锁或强电磁干扰令指令流跑飞而逾期未刷新，倒计时归零瞬间直拉全芯片硬复位引脚强制重启自愈，构成工业与车载控制器的最后一道硬件安全底线。

## 人机交互外设帧缓冲同步与音频乒乓缓冲

依托通用引脚、串行接口与中断缓冲机制，个人计算机构建起面向打字、视觉与听觉的三大日常交互数据通路。在文本输入端，百键键盘采用例如 8 行乘 16 列的交叉导电矩阵，仅用 24 根引脚覆盖 128 个键位交点（高阶键盘在键旁串联单向二极管阻断三键同按迂回回路以消除鬼键）。键盘微控制器逐行扫描消抖后上报标识物理键位动作的扫描码（scan code），按下发通码（Make Code），松开发断码（Break Code），供操作系统结合 `Shift`、`Ctrl` 按住状态与多语种布局表合成最终字符或快捷键事件。主机经通用串行总线人机接口设备类（Universal Serial Bus Human Interface Device，简称 USB HID）收妥键值后，ISR 仅将其推入内核环形队列便即刻返回。

在视觉输出端，图形画面绘制在主存或显存内的二维像素数组即帧缓冲（framebuffer）中。主流真彩色按每像素 32 位（bits per pixel，简称 32 bpp，占 4 字节）对齐存储。相邻两行首地址跨度称为行步长（stride）；为契合 64 字节缓存行与 DRAM 突发边界，水平字节数无法整除 64 时（如 1366 乘 768 单行有效 5464 字节）须在行末补 40 字节对齐至 5504 字节，像素 $(x, y)$ 按 $y \times \text{Stride} + 4x$ 寻址。显示控制器按像素时钟逐行扫描，经高清多媒体接口（High-Definition Multimedia Interface，简称 HDMI）或显示端口（DisplayPort）送往面板；每行末附带水平消隐期，整帧最底行扫完后附带不发光的垂直消隐期（占帧周期 3% 至 8%），期间触发垂直同步信号（vertical synchronization，简称 VSync）。下面的 `calc_framebuffer_bandwidth` 与 `simulate_scanout_frame` 函数核算了扫描带宽并对比了单双缓冲送显行为。

```python
def calc_framebuffer_bandwidth(width, height, bpp=32, refresh_hz=60, stride_align=64):
    """核算按缓存行对齐的行步长字节数、单帧容量与每秒持续有效扫描内存带宽（MB/s）。"""
    bytes_per_pixel = bpp // 8
    raw_row = width * bytes_per_pixel
    stride_bytes = ((raw_row + stride_align - 1) // stride_align) * stride_align
    frame_bytes = stride_bytes * height
    bw_mb_s = (frame_bytes * refresh_hz) / 1_000_000
    return stride_bytes, frame_bytes, round(bw_mb_s, 2)


def simulate_scanout_frame(num_lines, swap_scanline, double_buffered=False):
    """模拟单帧光栅逐行扫描期间新画面在中途就绪时的送显结果，对比单缓冲撕裂与双缓冲垂直同步。"""
    front, back = "Frame_A", "Frame_A"
    visible_lines = []
    pending_flip = False
    for line in range(num_lines):
        if line == swap_scanline:
            if double_buffered:
                back = "Frame_B"
                pending_flip = True
            else:
                front = "Frame_B"
        visible_lines.append(front)
    if double_buffered and pending_flip:
        front, back = back, front
    tearing = len(set(visible_lines)) > 1
    return tearing, visible_lines, front
```

一帧 1920 乘 1080、32 bpp 全高清画面占 8,294,400 字节（7.91 MiB），60 Hz 刷新率下需持续读取 497.66 MB/s（3840 乘 2160 在 120 Hz 下更达 3.98 GB/s）。单缓冲下（`double_buffered` 为假），控制器刚将旧帧 `Frame_A` 扫至第 3 行时新帧 `Frame_B` 原地覆盖同一缓冲区，同屏上下半部错位拼接造成画面撕裂（screen tearing）。采用双缓冲加垂直同步架构后，读写空间隔离与页翻转流程如下图所示。

![光栅帧缓冲借离屏后台绘制与垂直消隐期原子页翻转消除单缓冲画面撕裂，以及数字音频脉冲编码调制依托环形乒乓双缓冲半满中断防止欠载断音的闭环。](fig/fb_vsync_pcm.svg){width=88%}

如上图上半部所示，显示控制器只扫前台缓冲（front buffer），渲染器只绘离屏后台缓冲（back buffer）；即便新帧中途绘毕也挂起请求，等到整屏扫完进入垂直消隐期瞬间，仅写一次基址寄存器原子互换前后指针（页翻转，page flipping），零像素拷贝即根除撕裂。针对高帧率交互场景下渲染耗时偶尔略超单个刷新周期（如 60 Hz 下超过 16.67 ms）就会错失本次 VSync 并被迫空等下一帧的延迟抖动问题，现代可变刷新率显示面板进一步允许显示控制器动态延长垂直消隐期直至后台新帧就绪再立即翻转送显，兼得无撕裂完整画面与灵敏跟手的交互体验。

在听觉通路端，模拟声波经抗混叠滤波后由模数转换器（analog-to-digital converter，简称 ADC）离散化为脉冲编码调制（pulse-code modulation，简称 PCM）整数序列。依奈奎斯特采样定理，采样率须超人耳 20 kHz 上限的两倍，故普遍采用 44.1 kHz 或 48 kHz；16 bit 线性量化提供 65536 级阶梯与约 $6.02 \times 16 + 1.76 \approx 98\ \text{dB}$ 信噪比。回放时，芯片间音频总线（Inter-IC Sound，简称 $\text{I}^2\text{S}$）按采样时钟匀速把样点喂入数模转换器（digital-to-analog converter，简称 DAC）。因 DAC 严格等时运转，一旦缓冲区读空发生欠载（buffer underrun）即产生刺耳爆音，声卡普遍采用前图下半部所示的环形乒乓双缓冲（ping-pong circular buffer），对半分为 A 区与 B 区，硬件读完 A 区跨入 B 区瞬间发半传输中断唤醒处理器回填 A 区，读完 B 区再发全传输中断回填 B 区。下面的 `calc_pcm_buffer_budget` 函数核算了字节率与防断音响应截止时限。

```python
def calc_pcm_buffer_budget(sample_rate_hz=48000, bit_depth=16, channels=2, half_buffer_frames=256):
    """核算线性 PCM 音频字节率、乒乓半缓冲区字节数及避免断音（Underrun）的最大中断响应时限。"""
    frame_bytes = (bit_depth // 8) * channels
    byte_rate = sample_rate_hz * frame_bytes
    half_bytes = half_buffer_frames * frame_bytes
    deadline_ms = (half_buffer_frames / sample_rate_hz) * 1000.0
    return byte_rate, half_bytes, round(deadline_ms, 3)
```

对 48 kHz、16 bit 双声道立体声流，每帧样点占 4 字节，持续速率为 192,000 B/s。交互游戏或语音通话为压低端到端声音延迟，常将单侧半缓冲设为 256 帧（1024 字节），留给处理器响应中断、混音合成并填满半区的绝对截止时限仅有 5.333 ms；后台音乐播放若将半缓冲放大至 4096 帧，虽将宽限期放宽至 85.3 ms，却会引入可感知的按键音效滞后。纵观全节，无论是每秒 192,000 B 的等时音频流，还是每秒 497.66 MB 的全高清帧缓冲像素流，若全靠处理器执行 `lw` 与 `sw` 指令逐字搬运有效载荷，计算核心将耗费大量周期充当数据拷贝工。在设备控制器侧引入独立向主存发起大块突发读写、仅在整块传输落定后发一次完成中断的专用硬件搬运引擎，正是第 3.5.2 节“直接内存访问”即将展开的核心机制。

## 参考来源

| 来源名称 | 作者或机构 | 年份 | 核心关联内容 |
|---|---|---|---|
| 《Computer Organization and Design, RISC-V Edition》（第 2 版） | David A. Patterson, John L. Hennessy | 2020 | 输入输出外设速率谱系、内存映射编址、程序查询轮询与异步中断硬件协同基础 |
| 《RISC-V Platform-Level Interrupt Controller Specification》与《Privileged Architecture》 | RISC-V International | 2023 | RISC-V 外部中断陷入现场、`Svpbmt` 设备内存属性、`fence iorw` 栅栏及 PLIC 网关仲裁与 `Claim`/`Complete` 规范 |
| 《Operating Systems: Three Easy Pieces》（第 36 章《I/O Devices》） | Remzi H. Arpaci-Dusseau, Andrea C. Arpaci-Dusseau | 2018 | 设备控制器控制、状态与数据三类寄存器协议、中断与轮询混合开销反转模型 |
| 《Embedded Systems: Introduction to Arm Cortex-M Microcontrollers》（第 5 版） | Jonathan W. Valvano | 2017 | GPIO 推挽开漏与施密特消抖、UART 十六倍过采样与硬件 FIFO、定时器 PWM 调制及 DAC 乒乓双缓冲设计 |
| 《Eliminating Receive Livelock in an Interrupt-Driven Kernel》（ACM TOCS） | Jeffrey C. Mogul, K. K. Ramakrishnan | 1997 | 高包率外设中断活锁定量临界模型与中断唤醒转定额轮询（NAPI 前身）奠基论文 |
