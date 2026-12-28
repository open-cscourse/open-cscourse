# 输入输出基础与外设

在前四节介绍的处理器微结构（第 3.2 节）、多级存储层次（第 3.3 节）与主存技术（第 3.4 节）中，计算核心与存储器构成了一套封闭的同步数字引擎。然而，计算机必须感知外部物理信号并向外输出控制动作与视听结果，输入输出（input/output，简称 I/O）子系统正是沟通封闭计算内核与外部世界的桥梁。与规整均一的主存颗粒截然不同，外部设备（peripheral device）横跨机械触点、液晶像素阵列、声学换能器与高速光电链路，持续吞吐速率从每秒不足百字节的机械键盘延伸至每秒数十吉字节（$\text{GB/s}$）的固态盘与高速网卡，跨度逾九个数量级。纳秒级同步运转的中央处理器（central processing unit，简称 CPU）主机依靠怎样的编址契约、异步中断仲裁与硬件缓冲机制协同如此悬殊的异构外设，正是本小节探讨的核心问题。

为明晰阐述边界，本小节预先确立三点约定。第一，本小节聚焦由 CPU 主机直接执行指令读写设备寄存器的程序控制输入输出（programmed I/O，简称 PIO）及配套中断体系；外设绕过处理器直接批量读写主存的直接内存访问（direct memory access，简称 DMA）将在第 3.5.2 节详述，总线仲裁与片上互连（如 AXI 与 PCIe）将在第 3.5.3 节展开，操作系统设备驱动分层与网络协议栈则分别归属第 4.1 节与第 4.2 节。第二，“外设”既包括外部接入的键盘、显示器与扬声器，也包括系统级芯片（system on chip，简称 SoC）内部集成的串口、定时器与引脚模块。第三，配套仓库 `code/io_peripherals.py` 中的 Python 代码为剥离模拟电气瞬态、精确刻画寄存器协议、中断仲裁与缓冲时序的教学示意模型。全节按四步脉络递进展开，整体逻辑结构如下图所示。

![本小节的逻辑结构导图。围绕纳秒级同步处理器如何协同速率横跨九个数量级的异构外设这一核心问题，依次剖析设备控制器三类寄存器与内存映射编址约束、轮询与中断开销反转及平台级中断控制器、嵌入式通用外设硬件机理，以及键盘、帧缓冲显示与数字音频的数据通路。](fig/roadmap.svg){width=94%}

第一部分将梳理典型外设横跨九个数量级的速率谱系，拆解设备控制器内部控制、状态与数据缓冲三类寄存器的硬件副作用语义，对比独立端口编址与内存映射输入输出，并从不可缓存页属性、编译器 `volatile` 限定符与硬件内存栅栏三层阐明设备内存访问铁律。

第二部分将定量核算忙等轮询在低频外设上的空转损耗与在百万级事件速率高速设备上的开销反转边界，拆解外部异步中断保护现场流程及电平触发与边沿触发的取舍，随后以 RISC-V 平台级中断控制器（PLIC）为例剖析优先级仲裁、阈值过滤与原子认领闭环，并说明消息信号中断（MSI）如何消除物理中断引脚瓶颈。

第三部分将深入微控制器与 SoC 最基础的三类嵌入式通用外设，剖析通用输入输出引脚（GPIO）的推挽开漏驱动、上下拉电阻与触点消抖，拆解通用异步收发器（UART）的串行帧格式、`16` 倍过采样与收发先进先出队列（first-in first-out，简称 FIFO）水位线，并阐述硬件定时器预分频、脉宽调制（PWM）与看门狗硬复位机理。

第四部分将剖析日常人机交互外设的数据通路，追踪键盘矩阵扫描生成通断码与事件队列的过程，核算光栅帧缓冲（framebuffer）显示的行步长对齐带宽并揭示单缓冲画面撕裂与双缓冲垂直同步（VSync）页翻转的时序根源，最后分析数字音频脉冲编码调制（PCM）的采样量化参数与环形乒乓双缓冲半满水位中断防断音机制。

读完本小节，读者应当能够区分设备控制器三类寄存器的语义，解释内存映射输入输出为何必须配合不可缓存页属性、`volatile` 限定符与内存栅栏指令；能够定量计算轮询与中断的开销反转点，阐述 RISC-V PLIC 的仲裁认领流程与 MSI 的优势；能够说明 GPIO 消抖、UART 异步帧解码与定时器 PWM 占空比调节的原理；能够核算帧缓冲显示带宽与 PCM 音频速率，并阐明双缓冲垂直同步与乒乓半满中断如何消除画面撕裂和音频断音（正文末尾附有简明参考解答，供学完对照自检）。

## 输入输出系统与设备寄存器访问机制

处理器无法按访问主存的固定节拍直接驱动外设，根源在于物理介质的时间尺度悬殊。人类敲击键盘每秒不过十余次，串口终端每秒传输数千至数万字节，全高清显示面板每秒需吞吐数亿字节像素，高速非易失性内存主机控制器接口规范（Non-Volatile Memory Express，简称 NVMe）闪存与数据中心网卡更达数十吉字节每秒。代表性外设的速率跨度与时间约束如下表所示。

| 典型外设类别 | 物理信号特征 | 持续吞吐速率量级 | 时间约束与交互特征 |
|---|---|---|---|
| 机械键盘与鼠标 | 簧片通断与光学位移采样 | `10 B/s` 至 `1 kB/s` | 稀疏突发到达，人类交互感知延迟上限约 `10` 至 `20 ms` |
| 通用异步串口（UART） | 双线基带高低电平码元 | `1 kB/s` 至 `500 kB/s` | 无随路时钟，新字节到达前逾期未取即发生覆盖丢失 |
| 数字音频接口（PCM） | 定频声学电压采样序列 | `100 kB/s` 至 `2 MB/s` | 严格等时流（isochronous），毫秒级断流即产生爆音 |
| 光栅显示控制器 | 二维像素矩阵周期送显 | `500 MB/s` 至 `10 GB/s` | 硬实时扫描刷新，帧更新与扫描失步即引发画面撕裂 |
| 高速网卡与 NVMe 闪存 | 多通道千兆差分串行帧 | `10 GB/s` 至 `64 GB/s` | 每秒数百万次并发完成事件，中断上下文开销成瓶颈 |

由于外设介质涉及异构驱动电压、模拟采样与专用协议，CPU 主机均通过设备控制器（device controller）同物理外设交互。设备控制器对下管理电气驱动、串并转换与介质状态机，对上则向 CPU 主机暴露三类宽度规整（`8` 至 `64` 位）的编程寄存器窗口，如下图所示。

![设备控制器三类寄存器结构、两类编址空间对比与内存映射设备访问三重防护机制图。左栏展示 CPU 主机通过控制、状态与数据缓冲三类寄存器同设备控制器交互并跨越九个数量级外设速率；右栏对比独立端口编址与内存映射编址，并列出保障设备寄存器精确语义的页属性、编译器限定符与硬件内存栅栏三道防线。](fig/mmio_device_regs.svg){width=94%}

第一类是控制寄存器（control register），供处理器写入工作模式与触发命令，例如配置波特率分频值、设定引脚方向、开闭中断掩码或置位发送启动位。第二类是状态寄存器（status register），供处理器读取硬件当前态势，如接收数据就绪位（RX Ready）、发送器忙标志（TX Busy）或奇偶校验错误位；诸多状态位采用“写 `1` 清零”（write-one-to-clear，简称 W1C）设计，软件向目标位写 `1` 即可单独复位该标志，写 `0` 则不改写其他并发状态位，规避了“读出、修改、写回”竞态误清风险。第三类是数据缓冲寄存器（data buffer register），充当收发有效载荷的窗口；与普通静态随机存取存储器（static random-access memory，简称 SRAM）“写什么就读回什么”的幂等记忆语义截然不同，设备数据寄存器普遍伴随硬件副作用（hardware side effect）——读取一次串口数据寄存器会自动从硬件接收队列头部弹出一字节并清除就绪位，写入同一地址则会把字节推入独立的发送移位队列。

围绕处理器指令如何寻址上述寄存器，体系结构演化出前图右栏所示的两类编址范式。第一类是独立端口编址（port-mapped I/O，简称 PMIO），典型代表为传统 x86 架构。x86 在物理内存空间之外单独设立 `64 KiB`（`0x0000` 至 `0xFFFF`）专属端口空间，普通 `MOV` 指令无法触达，必须执行专用 `IN` 与 `OUT` 指令才能选通传统外设（如 `0x60` 键盘端口与 `0x3F8` 串口端口）。PMIO 不挤占早期窄位宽处理器的内存空间，却受限于 `64 KiB` 容量上限，无法映射现代图形处理器（graphics processing unit，简称 GPU）数吉字节的显存窗口，且不支持常规基址变址寻址，高级语言须借助内联汇编封装调用。第二类是内存映射输入输出（memory-mapped I/O，简称 MMIO）。在物理地址充裕的现代架构中，RISC-V 与 ARM 完全废除专用 I/O 指令，x86 上的 PCIe 外设也普遍采用 MMIO。芯片设计者在统一物理地址空间（physical address space）内划出专属区间分配给外设控制器（例如某 RISC-V SoC 将 `0x8000_0000` 起分配给片外 DRAM，将 `0x1000_0000` 分配给 UART，将 `0x0C00_0000` 分配给中断控制器）。处理器复用常规加载指令 `lw` 与存储指令 `sw` 即可经片上地址译码器直达对应外设寄存器，C 语言驱动亦可直接通过结构体指针操作硬件。

复用普通访存指令访问带副作用的 MMIO 寄存器时，必须叠加三道软硬件防护铁律，缺一不可。第一道是硬件页表与物理内存属性（如 x86 页表 `PCD/PWT` 位、ARM `Device-nGnRnE` 属性及 RISC-V 物理内存属性 PMA 与 `Svpbmt` 扩展），必须将 MMIO 区间标记为不可缓存且强序的设备内存（Uncacheable / Device Memory）。倘若误设为普通可缓存内存，轮询状态寄存器将永远命中片上 SRAM 缓存旧值而死循环，硬件预取器还可能擅自超前读取数据寄存器偷走接收字节，写回缓存更会吞并连续控制脉冲。第二道是高级语言编译器的 `volatile` 限定符。即便硬件已旁路缓存，对普通指针编写轮询循环 `while ((*status & 1) == 0) {}` 时，开启优化（如 `-O2`）的编译器见循环内无写入语句，便会把 `*status` 一次性读入通用寄存器死等；声明为 `volatile uint32_t *status` 可正告编译器每次读写均有外部副作用，强制逐次按源码位宽与顺序生成真实访存指令。第三道是处理器微结构的硬件内存栅栏（memory fence）。`volatile` 仅约束编译期指令生成，管不到运行期超标量处理器的写缓冲器（store buffer）与弱内存序重排。当驱动先在可缓存主存备妥待发数据块、再写不可缓存 MMIO 控制寄存器启动外设时，在 RISC-V 或 ARM 弱序核上，MMIO 写可能越过尚在写缓冲排队的普通主存写先行抵达设备。驱动必须在跨越主存域与设备域处显式插入栅栏指令（如 RISC-V 的 `fence iorw, iorw` 或 ARM 的 `DSB SY`），从微结构层面锁死“数据落定先于门铃触发”的因果次序。

## 轮询、中断与平台级中断控制器

建立安全的寄存器访问通路后，第二个核心问题是处理器何时去读写外设，工程上由此分化出轮询（polling）与中断（interrupt）两大同步机制。轮询又称忙等（busy-waiting），由 CPU 主机在循环中主动反复读取状态寄存器直至就绪位翻转。轮询免除了特权级切换与上下文压栈，单次响应仅需数十周期；但在稀疏随机事件下会让处理器空转耗尽整核算力。中断则将主动权交给外设，处理器配置完设备后照常执行计算任务，待外设收妥数据后主动拉高物理中断请求线（interrupt request，简称 IRQ）。回顾第 3.2 节，处理器在指令提交边界采样到外部异步中断且确认使能打开（如 RISC-V `mstatus.MIE = 1` 且 `mie.MEIE = 1`）时，硬件原子完成四步现场保护，即将断点指令地址存入 `mepc`、将异步中断原因号写入 `mcause`、关闭当前特权级全局中断防同级重入，并将 `PC` 跳往 `mtvec` 指向的中断服务程序（interrupt service routine，简称 ISR）；待 ISR 保存通用寄存器、服务外设并清除中断源后，执行 `mret` 恢复断点运行。在电气信号层，外设中断分为电平触发（level-triggered）与边沿触发（edge-triggered）两类。电平触发在未处理完前持续保持有效电平，支持多设备线或共享且不易丢事件，却要求 ISR 必须在开中断前彻底清除外设状态，否则会立刻重复陷入引发中断风暴；边沿触发以电平跳变沿锁存脉冲，不易因设备撤信号稍慢而重入，但在共享线或高噪场景下存在漏检重叠跳变沿的风险。

中断与轮询随着外设速率攀升呈现出鲜明的算力开销反转规律，配套代码 `code/io_peripherals.py` 中的 `eval_io_overhead` 定量刻画了这一边界。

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

设处理器主频为 `2 GHz`，单次中断进出 ISR 与缓存抖动总开销 `isr_cycles = 1200` 周期，而轮询检查并取走单笔事件仅需 `poll_cycles = 30` 周期。如 `code/test.py` 验证与下图左栏所示，对 `100 Hz` 键盘事件，中断仅占单核 `0.006%` 算力，忙等轮询却浪费 `100%` 周期；对 `115200 bps`（每秒 `11520` 帧）的串口，逐字节中断耗费 `0.6912%` 算力，若借 `16` 字节硬件 FIFO 将触发水位线设为 `14` 字节（`fifo_watermark = 14`），中断率立降 `14` 倍至 `0.0494%`。反之，当高速网卡或 NVMe 固态盘每秒涌入 `250` 万次事件时，逐事件中断开销冲至单核的 `150%`——一旦事件率越过临界值 `1.67 MHz`，处理器全部周期均耗在进出 ISR 的现场切换上而无法推进任何上层业务，陷入中断活锁（interrupt livelock）[^mogul-1997]；此时改用主动轮询处理同等 `250` 万次事件仅需 `3.75%` 的有效指令周期。这正是 Linux 网络 NAPI（低速中断唤醒、高速关中断切定额轮询）以及 DPDK 与 SPDK 用户态专核全速轮询驱动的体系结构根源。

[^mogul-1997]: Jeffrey C. Mogul 与 K. K. Ramakrishnan 于 1997 年在《ACM Transactions on Computer Systems》发表《Eliminating Receive Livelock in an Interrupt-Driven Kernel》，揭示了高包率下的中断活锁机理并奠定了中断转定额轮询的现代驱动架构。

![轮询与中断开销反转边界及 RISC-V PLIC 平台级中断控制器仲裁认领闭环架构图。左栏展示低频外设下中断的高能效、硬件 FIFO 水位线对中断斜率的削减以及百万级事件速率下中断活锁向主动轮询的反转；右栏展示多外设请求经网关锁存、待决位图、上下文使能矩阵、优先级阈值过滤至原子认领与完成通知的硬件闭环，以及底部消息信号中断向内存写事务的演进。](fig/plic_interrupt_flow.svg){width=94%}

在挂载数十个外设的多核 SoC 中，汇聚外设请求并裁决投递目标的枢纽是中断控制器，代表性实现包括 RISC-V 平台级中断控制器（Platform-Level Interrupt Controller，简称 PLIC）、x86 高级可编程中断控制器（I/O APIC 与 Local APIC）以及 ARM 通用中断控制器（Generic Interrupt Controller，简称 GIC）。如前图右栏所示，RISC-V PLIC 通过 MMIO 寄存器实现四步仲裁闭环。第一，各中断源（编号 `1..N`，`0` 保留表示无中断）经网关（gateway）锁存进入待决位图 `IP`，且网关在当前请求未收到完成通知前自动阻断同源后续信号。第二，每个源配有独立优先级（`0` 为禁用，值越大越优先），每个处理器硬件线程上下文（Context）配有独立使能位图 `IE`。第三，组合逻辑在同属 `IP = 1` 且 `IE = 1` 的候选源中选出最高优先级（并列时严格由源编号更小者胜出），仅当该优先级严格大于目标上下文的 `Threshold` 阈值寄存器时，才拉高该核的外部中断引脚 `MEIP` 或 `SEIP`。第四，目标核读取上下文专属的 `Claim` 寄存器原子获取获胜源号（硬件同步清零 `IP` 位以防多核重复认领），服务完毕后再将该源号写回同一地址的 `Complete` 寄存器以重开网关。配套代码 `code/io_peripherals.py` 中的 `RiscvPlic` 完整实现了该仲裁状态机。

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

面向多队列高速 PCIe 外设向数十核并发投递成百上千路中断的需求，现代互连进一步演化出消息信号中断（Message Signaled Interrupts，简称 MSI 与 MSI-X，含 RISC-V 高级中断架构 AIA 中的 IMSIC）。MSI 彻底免除了物理中断边带铜线，外设直接沿数据总线向中断控制器的特定门铃物理地址发出一笔携带向量号的 `32` 位标准内存写事务（posted write），既消除了引脚数量瓶颈与共享线查询损耗，又借总线写保序规则天然确保中断抵达核心时前序主存数据必定全局可见。

## 典型嵌入式通用外设原理与编程接口

掌握了寄存器编址与中断控制器之后，本部分深入剖析几乎每一颗微控制器与 SoC 都标配的三类嵌入式基础外设——通用输入输出引脚、通用异步收发器与硬件定时器，它们的内部电路结构与时序状态机如下图所示。

![三类典型嵌入式通用外设微结构原理图。左栏展示 GPIO 的三态方向驱动、上下拉电阻网络、施密特触发器消抖与引脚复用；中栏展示 UART 无随路时钟异步串行帧格式、`16` 倍过采样居中判决与收发 FIFO 水位线；右栏展示硬件定时器预分频自动重装载计数、比较匹配生成 PWM 方波与独立看门狗硬复位保护。](fig/embedded_peripherals.svg){width=94%}

最底层的数字交互接口是通用输入输出引脚（general-purpose input/output，简称 GPIO）。方向寄存器 `DIR` 控制互补金属氧化物半导体（CMOS）输出三态门的通断，输出模式下提供推挽（push-pull）与开漏（open-drain）两种形态。推挽利用上下互补晶体管主动拉高至 $V_{\text{DD}}$ 或拉低至 `0 V`，驱动强、边沿陡；开漏关断上管，仅靠下管拉低或高阻断开，配合上拉电阻支持多设备挂载于同一导线实现“线与”（wired-AND）共享（如传感总线 $\text{I}^2\text{C}$）且免除高低对顶短路风险。为消除多线程或 ISR 执行“读出、改单比特、写回”时的并发竞态，现代控制器增设独立置位（`OUT_SET`）与清零（`OUT_CLR`）寄存器，写 `1` 仅原子翻转目标引脚。输入模式下，为防止外部开关断开时高阻悬空（floating）引脚拾取电磁杂波随机跳变，片内集成了可编程上拉（pull-up）与下拉（pull-down）电阻锚定默认电平。针对机械簧片闭合或弹开瞬间持续 `5` 至 `20 ms` 的物理弹跳（contact bounce），硬件先借高低双阈值迟滞施密特触发器（Schmitt trigger）整形电压毛刺，再配合数字消抖滤波或定时连续采样（如每 `5 ms` 采样、连续三次一致才确认）滤除抖动。此外，焊盘前端均配有引脚复用器（Pin Mux），由配置寄存器在通用 GPIO、串口或定时器通道间按需切换封装引脚连通关系。

第二类常驻外设是承担控制台日志打印与模组通信的通用异步收发器（universal asynchronous receiver/transmitter，简称 UART）。与携带独立时钟线的同步接口不同，UART 仅用发送线 `TX` 与接收线 `RX` 两根信号线实现全双工通信，收发双方不共享时钟导线，必须事先约定相同的每秒码元传输速率——波特率（baud rate，常见值如 `9600` 或 `115200 bps`）。如前图中栏所示，线路空闲时维持逻辑高电平 `1`；发送单字节时，发送器先拉低一个码元周期发出起始位（start bit，`0`）打破静默，接着按最低有效位先行（LSB-first）次序逐拍送出 `5` 至 `8` 位数据位（`D0..D7`），随后可选附加 `1` 位奇偶校验位（parity bit，偶校验令数据位加校验位中 `1` 的总个数为偶数，奇校验则为奇数），最后拉高 `1` 至 `2` 个码元周期发出停止位（stop bit，`1`），确保与下一帧的起始下降沿之间留出明确的高电平间隔。在最普遍的 `8N1` 配置（`1` 起始位、`8` 数据位、无校验、`1` 停止位）下，每传输 `1` 字节有效载荷共消耗 `10` 个码元周期，有效载荷带宽效率为 `80%`（例如 `115200 bps` 对应最高每秒 `11520` 字节）。

缺乏随路时钟时，接收器依靠硬件 `16` 倍过采样状态机对齐码元中心。内部采样时钟以标称波特率的 `16` 倍运行，捕获线路下降沿后先计 `8` 拍复核起始位正中是否确为低电平以剔除毛刺，确认后每隔 `16` 拍采样一次（常配中心 `3` 拍多数表决），稳稳落在 `D0` 至停止位的眼图中央。只要收发双方相对时钟频偏总和小于约 $\pm 4\%$，累积 `10` 位漂移仍不足半个码元（`8` 拍），下一帧起始下降沿即可重新归零相位。配套代码 `code/io_peripherals.py` 中的 `encode_uart_frame` 与 `decode_uart_frame` 演示了异步帧编解码与奇偶及帧格式检错（framing error）逻辑。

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

为免除高波特率下逐字节中断的开销并防止处理器稍有迟疑就发生移位覆盖（overrun error），现代工业级 UART（如经典的 `16550A` 与 ARM `PL011`）均内置 `16` 至 `64` 字节深度的收发硬件 FIFO。接收 FIFO 除按水位线（如满 `14` 字节）触发批量读取中断外，还专门配有接收字符超时中断（RX timeout interrupt）——倘若对端只发来短短 `3` 字节命令便停手，虽未触及 `14` 字节水位线，只要线路连续静默超过约 `4` 个字符周期，硬件便主动补发一次超时中断唤醒处理器取走尾部残留字节，兼顾了大块吞吐批处理与短包交互低延迟。

第三类核心外设是提供精确时间基准与功率调制的硬件定时器（hardware timer）。如前图右栏所示，高频片上总线时钟（如 `100 MHz`）先经可编程预分频器（prescaler，简称 `PSC`）整数分频，驱动计数器寄存器 `CNT` 匀速递增，每当 `CNT` 触及自动重装载寄存器（auto-reload register，简称 `ARR`）设定上限时自动归零并向中断控制器拍发周期溢出中断，为操作系统时间片轮转调度提供节拍心跳（tick）。在此基础上增设捕获比较寄存器（capture/compare register，简称 `CCR`），令 `CNT < CCR` 期间引脚输出高电平、`CNT >= CCR` 期间输出低电平，即可由纯数字逻辑直接输出频率由 `ARR` 决定、高电平占空比（duty cycle）精确等于 $\text{CCR} / \text{ARR}$ 的脉宽调制（pulse-width modulation，简称 PWM）方波。借助发光二极管人眼视觉暂留或直流电机电感惯性的天然低通滤波效应，调节数字寄存器 `CCR` 即可近乎无热损地平滑控制屏幕背光亮度、散热风扇转速与舵机转角。与之同源的看门狗定时器（watchdog timer，简称 WDT）则由片上独立低频振荡器驱动倒计时，正常运行的系统软件必须定期写特定序列将其清零（俗称“喂狗”）；一旦软件因内核死锁或强电磁干扰跑飞而逾期未喂狗，计数器归零瞬间直接拉动全芯片硬复位引脚，构成无人值守嵌入式装备的最后一道自愈安全防线。

## 人机交互外设的数据通路与缓冲同步

站在通用引脚、串行总线与中断缓冲的基石之上，本部分进一步追踪日常计算机与人类感官交互的三大核心外设——键盘、帧缓冲显示器与数字音频设备的数据通路与实时缓冲同步机制，整体架构如下图所示。

![人机交互外设（键盘矩阵扫描、光栅帧缓冲显示双缓冲同步与数字音频 PCM 乒乓缓冲）数据通路图。上半部左栏展示键盘行列扫描生成通断码与环形事件队列；上半部右栏对比单缓冲扫描中途改写引发的画面撕裂与前后双缓冲配合垂直消隐页翻转的无撕裂送显；下半部展示数字音频采样量化经环形乒乓双缓冲半满水位中断喂入数模转换器的防断音闭环。](fig/hci_fb_audio.svg){width=94%}

在文本输入端，百键键盘为节省芯片引脚，在电路板上铺设例如 `8` 行乘 `16` 列的交叉导电矩阵，仅用 `24` 根引脚即覆盖 `128` 个键位交点（高阶键盘在键旁串联隔离二极管消除多键同按的电流倒灌“鬼键”，实现全键无冲）。键盘微控制器按毫秒周期逐行扫描并回读列线，经去抖确认闭合或弹开后，并不直接输出 ASCII 字符，改为上报标志物理键位动作的扫描码（scan code）——按下发通码（Make Code），松开发断码（Break Code）。操作系统唯有拿到原始通断对，方能结合 `Shift`、`Ctrl` 按住状态、连发计时与多语种布局合成最终输入事件。主机经中断或通用串行总线人机接口类（USB HID）收妥键值后，ISR 仅将其推入内核环形队列便即刻返回，交由上层窗口系统异步唤醒应用消费。

在视觉输出端，显示器依靠主存或显存内的二维像素数组——帧缓冲（framebuffer）与光栅显示控制器（display controller）协同成像。主流 `24` 位真彩色（RGB888）在内存中常补齐 `8` 位透明度或填充位存为每像素 `32` 位（bits per pixel，简称 `32 bpp`，对齐 `4` 字节字宽）。相邻两行首地址的字节跨度称为行步长（stride 或 pitch）；为对齐第 3.4 节所述 `64` 字节缓存行与 DRAM 突发边界，当水平字节数无法整除 `64` 时（如 `1366 x 768` 在 `32 bpp` 下单行有效像素为 `5464` 字节），硬件要求行末补 `40` 字节对齐至 `5504` 字节，像素 `(x, y)` 按 $y \times \text{Stride} + 4x$ 寻址。显示控制器按像素时钟（pixel clock）自左向右、自上而下逐行扫描，经 HDMI 或 DisplayPort 差分链路送往面板；每行末尾附带水平消隐期（horizontal blanking），整帧最底行扫完后附带垂直消隐期（vertical blanking，占帧周期约 `3%` 至 `8%`，期间发出垂直同步信号 `VSync`）。配套代码 `code/io_peripherals.py` 中的 `calc_framebuffer_bandwidth` 与 `simulate_scanout_frame` 核算了扫描带宽并对比了单双缓冲的送显行为。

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

如 `code/test.py` 所示，一帧 `1920 x 1080`、`32 bpp` 全高清画面占 `8,294,400` 字节（`7.91 MiB`），`60 Hz` 刷新率下需持续读取 `497.66 MB/s`（`3840 x 2160`、`120 Hz` 更飙升至 `3.98 GB/s`，须靠下一小节的专用显示 DMA 引擎承载）。在单缓冲下（`double_buffered=False`），显示控制器刚将旧帧 `Frame_A` 扫至第 `3` 行时，新帧 `Frame_B` 原地覆盖同一缓冲区，令上半屏旧画面与下半屏新画面错位拼接，产生刺眼的画面撕裂（screen tearing）。采用双缓冲配合垂直同步（double buffering with VSync）后，显示控制器仅扫前台缓冲（front buffer），渲染器仅绘离屏后台缓冲（back buffer）；纵使新帧提前绘毕也推迟至整屏扫完后的垂直消隐期内，才单周期原子互换前台基址指针（页翻转，page flipping，零内存拷贝），彻底根除撕裂（可变刷新率技术 FreeSync 与 G-Sync 进一步动态伸缩垂直消隐期以兼顾无撕裂与低输入延迟）。

在听觉通路端，模拟声压电压经抗混叠滤波后由模数转换器（analog-to-digital converter，简称 ADC）离散化为脉冲编码调制（pulse-code modulation，简称 PCM）数字序列。依奈奎斯特采样定理，采样率 $f_s$ 须超人耳 `20 kHz` 听觉上限的两倍，故音乐与系统混音普遍采用 `44.1 kHz` 或 `48 kHz`；`16 bit` 线性量化提供 `65536` 级阶梯与约 $6.02 \times 16 + 1.76 \approx 98\ \text{dB}$ 信噪比（录音室常用 `24 bit`）。回放时，片内音频总线（Inter-IC Sound，简称 $\text{I}^2\text{S}$）按采样时钟匀速把样点喂入数模转换器（digital-to-analog converter，简称 DAC）。因 DAC 严格等时运转，一旦缓冲区断流（欠载断音，buffer underrun）即产生刺耳爆音，音频硬件普遍采用环形乒乓双缓冲（ping-pong circular buffer），平分为前半区 `Buffer A` 与后半区 `Buffer B`。配套代码 `code/io_peripherals.py` 中的 `calc_pcm_buffer_budget` 核算了字节率与防断音响应时限。

```python
def calc_pcm_buffer_budget(sample_rate_hz=48000, bit_depth=16, channels=2, half_buffer_frames=256):
    """核算线性 PCM 音频字节率、乒乓半缓冲区字节数及避免断音（Underrun）的最大中断响应时限。"""
    frame_bytes = (bit_depth // 8) * channels
    byte_rate = sample_rate_hz * frame_bytes
    half_bytes = half_buffer_frames * frame_bytes
    deadline_ms = (half_buffer_frames / sample_rate_hz) * 1000.0
    return byte_rate, half_bytes, round(deadline_ms, 3)
```

对于 `48 kHz`、`16 bit` 双声道立体声流，每帧立体声样点占 `4` 字节，持续速率为 `192,000 B/s`；若交互游戏或语音通话为压低端到端声音延迟，将单侧半缓冲区设为 `256` 帧样点（`1024` 字节），则当硬件音频接口刚读完 `Buffer A` 跨入 `Buffer B` 并触发“半传输完成中断”时，处理器从接收中断、混音合成到填满 `Buffer A` 的绝对截止时限（deadline）仅有短短 `5.333 ms`！反过来，若将半缓冲区放大至 `4096` 帧（`85.3 ms`），虽大幅放宽了中断容忍度，却又会令游戏按键音效产生明显滞后感。这也从侧面印证了，无论是每秒 `192 kB` 的乒乓音频流，还是每秒近 `500 MB` 的帧缓冲像素流，若全凭 CPU 主机在中断里逐字执行 `lw`/`sw` 搬运数据，处理器将沦为疲于奔命的数据搬运工——如何引入独立的硬件搬运引擎把 CPU 从繁重的数据拷贝中彻底解放出来，正是下一小节（第 3.5.2 节“直接内存访问”）即将揭晓的主题。

## 本节核心问题参考解答

关于设备控制器三类寄存器语义及内存映射输入输出（MMIO）的三重软硬件访问约束。设备控制器通过控制寄存器接收模式配置与动作命令，通过状态寄存器汇报就绪、忙与错误标志（常配写 `1` 清零防并发误清），通过带读写弹出推入副作用的数据缓冲寄存器交接载荷。MMIO 将外设寄存器编入统一物理地址空间并用常规访存指令读写，因而必须第一在页表与物理内存属性中标为不可缓存强序设备内存以防缓存拦截、预取偷读与写合并；第二在 C 代码中加 `volatile` 禁止编译器将寄存器读值缓存在通用寄存器或删减连续写脉冲；第三在跨主存与设备域处插入 `fence iorw, iorw` 等硬件内存栅栏，防止弱序超标量核重排“主存备妥数据”与“写控制寄存器启动设备”的先后顺序。

关于轮询与中断的算力开销反转规律、RISC-V PLIC 仲裁闭环与消息信号中断（MSI）。在百赫兹低频交互外设上，中断仅占十万分之几算力而忙等轮询空转耗尽整核；随外设事件率升至百万赫兹量级（如高速网卡与 NVMe），逐事件中断上下文切换周期超过单核总预算引发中断活锁，主动或定额轮询（如 NAPI、DPDK）及硬件 FIFO 水位批处理因省去现场切换反获高吞吐优势。RISC-V PLIC 经网关锁存待决位图 `IP`，结合每上下文使能矩阵 `IE` 选出最高优先级源（同级源号最小者胜出），在严格大于 `Threshold` 时通知核心；核心原子读 `Claim` 取走源号并清待决，处理完写 `Complete` 重开网关。MSI 进一步把中断转化为发往门铃物理地址的标准内存写事务，消除了物理引脚数量限制与共享线查询开销，并借总线写保序确保数据先于中断可见。

关于 GPIO 消抖、UART 异步串行过采样解码与硬件定时器 PWM 原理。GPIO 输出侧支持强驱动推挽与支持多设备线与的开漏模式，输入侧借上下拉电阻消除悬空态，并以施密特触发器迟滞整形配合多周期连续采样滤除毫秒级机械触点弹跳。UART 无随路时钟，按空闲高、起始位 `0`、低位先行数据位、可选奇偶校验位与停止位 `1` 组帧；接收器借 `16` 倍过采样时钟在起始下降沿后计 `8` 拍定位中心，此后每 `16` 拍在码元正中稳健采样，并配硬件 FIFO 水位与超时中断兼顾批处理与短包响应。硬件定时器对分频时钟递增计数至 `ARR` 产生周期节拍，比较寄存器 `CCR` 按 $\text{CCR} / \text{ARR}$ 比例输出可调占空比 PWM 方波，独立低频看门狗定时器则在软件死锁逾期未清零时触发硬复位自愈。

关于帧缓冲显示带宽、双缓冲垂直同步防撕裂与数字音频 PCM 乒乓缓冲防断音机制。全高清 `1920 x 1080`、`32 bpp`、`60 Hz` 未压缩帧缓冲每秒需持续读取 `497.66 MB/s`（非对齐分辨率还须按缓存行补齐行步长 `Stride`）。单缓冲下若在逐行扫描中途原地写入新帧，同屏上下半部将错位拼出新旧两帧造成画面撕裂；采用前后双缓冲并仅在整帧扫完的垂直消隐期（`VSync`）原子翻转前台基址指针即可彻底消除撕裂。数字音频按奈奎斯特采样率（如 `48 kHz`）与线性量化位深（如 `16 bit` 双声道对应 `192 kB/s`）向 DAC 等时供数，依托环形乒乓双缓冲在硬件读完前半区时触发半满中断限期填满后半区、读完后半区再回填前半区，可在数毫秒低延迟预算内杜绝缓冲区欠载断音。

## 参考来源

- David A. Patterson, John L. Hennessy，《Computer Organization and Design, RISC-V Edition》（第 2 版，中译本《计算机组成与设计，硬件/软件接口，RISC-V 版》），Morgan Kaufmann 出版，2020 年（输入输出设备编址、轮询与异步中断协同基础）。
- RISC-V International，《RISC-V Platform-Level Interrupt Controller Specification》与《The RISC-V Instruction Set Manual, Volume II, Privileged Architecture》，2023 年（RISC-V 外部中断陷入、PMA/`Svpbmt` 设备内存属性、`fence iorw` 栅栏以及 PLIC 网关、优先级阈值与 `Claim`/`Complete` 权威规范）。
- Remzi H. Arpaci-Dusseau, Andrea C. Arpaci-Dusseau，《Operating Systems, Three Easy Pieces》，2018 年（第 36 章《I/O Devices》关于状态控制数据三类寄存器契约、中断与轮询混合反转开销及设备驱动交互的经典阐述）。
- Jonathan Valvano，《Embedded Systems, Introduction to Arm Cortex-M Microcontrollers》（第 5 版），2017 年（GPIO 推挽开漏与按键消抖、UART `16` 倍过采样与硬件 FIFO、硬件定时器 PWM 调制及 DAC 音频双缓冲工程设计经典教材）。
- Jeffrey C. Mogul, K. K. Ramakrishnan，《Eliminating Receive Livelock in an Interrupt-Driven Kernel》，发表于《ACM Transactions on Computer Systems》，1997 年（高事件率外设中断活锁定量模型与中断唤醒转轮询机制奠基论文）。
