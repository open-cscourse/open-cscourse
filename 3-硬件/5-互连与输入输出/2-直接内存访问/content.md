# 直接内存访问

在第 3.5.1 节讨论的中断驱动加编程输入输出（programmed I/O，简称 PIO）机制中，外设虽能在数据就绪时通过中断唤醒中央处理器（central processing unit，简称 CPU），免去空转轮询等待，但把数据从外设搬入动态随机存取存储器（dynamic random-access memory，简称 DRAM）主存的工作，依然要由处理器核心亲自循环执行加载（`load`）与存储（`store`）指令逐字完成。每搬运 4 B 或 8 B 数据，超标量乱序核都必须跨越片外互连访问一次外设寄存器，再把取回的字写入主存。对于每秒仅收发数千字节的键盘或通用异步收发器（universal asynchronous receiver/transmitter，简称 UART）串口，逐字中转简洁可靠；然而当系统接入线速达 100 Gb/s 乃至 400 Gb/s 的数据中心网卡，或顺序读带宽达 7 GB/s 至 14 GB/s 的非易失性内存主机控制器接口规范（Non-Volatile Memory Express，简称 NVMe）固态硬盘时，让处理器逐字充当搬运工，既会因外设寄存器不可缓存的长往返延迟导致吞吐跌落两个数量级，更会耗尽整颗处理器核的全部指令周期。

要将处理器从字节搬移循环中解放出来，体系结构必须在互连总线上引入独立于处理器的第二类主动发起者，由专用硬件在后台直接完成外设与主存之间的成块突发传输，这便是直接内存访问（direct memory access，简称 DMA）。在具备主动发起读写地址事务能力的“总线主设备”（bus master，含 CPU 核心与 DMA 引擎）与被动响应请求的“总线从设备”（bus slave，含 DRAM 控制器与外设配置口）之间重新划分职责后，一连串系统级矛盾随之浮现。应用程序看到的连续虚拟地址（virtual address，简称 VA）空间在底层 DRAM 物理地址（physical address，简称 PA）空间中往往碎裂为离散页帧；绕过处理器私有高速缓存直访主存会破坏缓存一致性视图；赋予外设直接读写物理主存的权限更会敞开越界篡改内核的安全缺口。从单次成块卸载起步，依次攻克物理页碎片、多核队列锁争用、缓存陈旧数据、恶意越界访问与片上张量预取延迟，构成了现代 DMA 子系统的演进主线。

## 编程输入输出的扩展瓶颈与总线主控卸载

评估专用搬运引擎的工程价值，首先需要算清处理器亲自执行 PIO 逐字搬运的硬件时间账本。假设驱动程序需要从挂接在高速串行计算机扩展总线标准（Peripheral Component Interconnect Express，简称 PCIe）根复合体（root complex，连接处理器内存子系统与 PCIe 树形拓扑的桥接中枢）下方的固态硬盘或网卡读取 4 KiB（单个标准内存页）或 1 MiB 数据块存入主存。在 PIO 模式下，外设内部的数据端口经内存映射输入输出（memory-mapped I/O，简称 MMIO）暴露为一段特定物理地址区间，处理器在循环体内交替执行 64 位（8 B）`load` 指令读取该 MMIO 窗口，再执行 `store` 指令写入主存缓冲区。

这两条看似对称的访存指令在微结构层面的开销悬殊巨大。写往主存缓冲区的 `store` 指令命中可缓存区域，处理器私有写回式缓存（见第 3.3 节）与写合并缓冲（write-combining buffer）会自动将连续 8 B 写入聚合成完整的 64 B 缓存行突发事务。相反，外设数据端口通常连着具有读副作用的硬件队列，每读一次都会弹出队头元素，因此操作系统页表必须将该 MMIO 窗口标记为不可缓存（uncacheable，简称 UC）。面对不可缓存地址，乱序处理器核心严禁启用投机预取与多字合并，每次只能老老实实向片外拍发一笔 8 B 非投机读请求，并停顿等待数据跨越芯片内部互连与 PCIe 链路往返归来。在典型服务器与桌面平台上，单次不可缓存 PCIe MMIO 读事务的端到端往返延迟高达 200 ns 至 350 ns。按 250 ns 核算，哪怕整颗处理器核心把 100% 的时间都耗在紧凑取数循环里，单核极限搬运吞吐率也仅有 $8\ \text{B} / 250\ \text{ns} = 32\ \text{MB/s}$，尚不足四通道 PCIe 4.0 链路有效负载带宽（约 7.0 GB/s）的二百分之一；若要凑齐 100 Gb/s 网卡的线速流量，即便投入三百颗处理器核心并发执行 PIO 亦无法企及。

![编程输入输出（PIO）逐字中转与直接内存访问（DMA）引擎卸载主存传输的总线数据通路对比。](fig/pio_vs_dma_path.svg){width=92%}

直接内存访问通过切断算力核心与大块数据通路的强绑定化解了这一扩展危机[^352-hp-io]。如上图右侧所示，系统在片上系统（system on chip，简称 SoC）内部或高速外设板卡上集成具备独立总线主设备身份的 DMA 控制器（DMA controller，简称 DMAC），内部配备源目地址计数器、剩余字节计数器与突发状态机。一次完整的 DMA 数据块卸载遵循严密的三阶段协议闭环展开。

[^352-hp-io]: 早期大型机（如 IBM 709）已在专用输入输出通道处理器中实践了脱离主运算器直访磁芯主存的思想；现代集成化总线主控 DMA、缓存一致性互连开销与 I/O 带宽延迟量化分析参见 John L. Hennessy 与 David A. Patterson 所著《Computer Architecture: A Quantitative Approach》（第 6 版）存储与互连章节。

在第一阶段传输准备与门铃触发中，CPU 主机经轻量 MMIO 从接口向 DMAC 写入源目地址、字节数与方向控制位，最后写一次“门铃寄存器”（doorbell register，写入即触发硬件状态机启动的控制寄存器）。配置过程仅耗时数百纳秒，随后处理器立即返回执行计算线程或休眠。在第二阶段后台自主突发搬运中，DMAC 申请总线主控权，获准后直接在外设缓冲与 DRAM 控制器之间连续发起单次 64 B 至 256 B 的突发事务（burst transaction，单次发送首地址即可连续传输多个相邻数据拍的协议机制），硬件每拍自动递增地址并递减字节计数。在第三阶段完成上报与缓冲回收中，字节计数归零且末笔写响应落盘后，DMAC 更新状态字并向中断控制器（见第 3.5.1 节）拍发一次电平中断或消息信号中断（message signaled interrupt，简称 MSI 或扩展型 MSI-X，通过向特定主存地址写入消息字触发中断），将上万次字级交互浓缩为首尾两次轻量握手。

下面的 `compare_pio_vs_dma` 函数对单字往返 250 ns 的 PIO 模式与首尾控制耗时共 1400 ns（准备配参 600 ns 加中断处理 800 ns）、链路有效突发带宽 7.0 GB/s 的 DMA 模式进行了定量对比核算。

```python
def compare_pio_vs_dma(total_bytes, word_bytes=8, pio_roundtrip_ns=250.0,
                       dma_setup_ns=600.0, dma_irq_ns=800.0, link_bw_gbps=7.0):
    """定量对比 PIO 逐字搬运与 DMA 突发传输的总耗时、CPU 占用时间及加速比。"""
    num_words = (total_bytes + word_bytes - 1) // word_bytes
    pio_wall_ns = num_words * pio_roundtrip_ns
    dma_xfer_ns = total_bytes / link_bw_gbps
    dma_cpu_ns = dma_setup_ns + dma_irq_ns
    dma_wall_ns = dma_cpu_ns + dma_xfer_ns
    return {
        "pio_wall_ns": round(pio_wall_ns, 2), "dma_wall_ns": round(dma_wall_ns, 2),
        "dma_cpu_ns": round(dma_cpu_ns, 2), "wall_speedup": round(pio_wall_ns / dma_wall_ns, 2),
        "cpu_saved_ratio": round(1.0 - dma_cpu_ns / pio_wall_ns, 6),
    }
```

代入典型负载规模即可看清性能分水岭。传输单个 4 KiB 页面（512 个 64 位字）时，PIO 耗时 128.00 us，而 DMA 仅耗时 1.99 us；当数据块扩大至 1 MiB（131072 个字）时，PIO 墙钟耗时陡增至 32.77 ms 且在此期间 100% 占满单颗处理器核心，而 DMA 的总墙钟耗时仅为 151.20 us（端到端提速 216.72 倍），其中处理器核心实际介入配置与响应中断的时间固定为 1.40 us，不足总墙钟时间的 1%，释放了逾 99.995% 的处理器算力周期。反过来，这笔定量账也解释了小包短消息的反向权衡规律。若驱动仅需向外设下发 8 B 至 32 B 的短小控制命令，构造 DMA 描述符再等待完成中断的 1.40 us 固定开销反而高于直接执行一两次 MMIO 写指令，因此现代高速网卡与加速器普遍支持“内联传输”（inline PIO），将数十字节以内的微型负载直接塞进门铃写事务一并推给外设，大块负载则交由 DMA 突发管道承载。

![1 MiB 数据块传输下 PIO 全程阻塞对比 DMA 三阶段卸载与总线周期窃取交错时间线。](fig/dma_protocol_timeline.svg){width=94%}

当后台高速运转的 DMAC 与前台执行计算线程的 CPU 核心共同争抢同一个 DRAM 主存控制器时，DMAC 每次持有总线的粒度直接决定了处理器访存尾延迟。早期独占突发模式（burst mode）允许 DMAC 一旦赢下仲裁便持续霸占主存总线直至整块数兆字节全部搬完；尽管外设吞吐最高，但在此期间遭遇末级高速缓存（last-level cache，简称 LLC）缺失的 CPU 线程将被迫停顿排队数十至数百微秒。为兼顾外设高带宽与处理器低延迟，现代系统普遍采用上图下半部分所示的周期窃取模式（cycle stealing，在包交换片上互连中体现为限长交错突发）。由于 CPU 绝大多数指令与数据访问都命中片上私有缓存，主存总线存在大量天然空闲间隙；DMAC 每传完一笔 64 B 至 256 B 的短突发事务便主动让出一次仲裁槽位，使恰逢缓存缺失的处理器读请求能够立刻插队执行，在维持接近峰值 DMA 有效带宽的同时将处理器访存额外排队抖动收敛在数十纳秒以内。

## 分散聚集传输与双环形描述符队列

上一节的最简 DMA 模型隐含了一项苛刻前提，即待传输的整块缓冲区在 DRAM 物理地址空间中连续存放。然而结合第 3.3 节虚拟内存机制与第 4.1 节操作系统内存管理可知，当用户态程序调用 `malloc` 申请一块 1 MiB 缓冲区（涵盖 256 个连续的 4 KiB 虚拟页）时，操作系统页表仅保证它们在进程虚拟地址空间内首尾相连；在经历长时间多任务内存分配与回收后，这 256 个虚拟页映射到的真实物理页帧往往零散分布在 DRAM 的各个角落。

面对物理页碎片，若退回按 4 KiB 单页粒度分 256 次逐页配置启动基础 DMA，系统就要承受 256 次门铃写入与 256 次硬件完成中断，控制开销瞬间膨胀两个数量级；若改由操作系统内核在启动期预先保留一大片物理连续专用内存池，每次收发前都让处理器调用 `memcpy` 在用户态离散页与内核连续池之间双向复制拼装，又会白白消耗宝贵的处理器周期与双倍主存带宽，彻底破坏高速网络与存储追求的“零拷贝”（zero-copy，数据从用户缓冲区直达外设而不经内核中转复制的传输方式）目标。

![进程虚拟连续缓冲区经页表映射至离散物理页帧，并由主存分散聚集表（SGL）引导硬件单次跨页聚合成帧。](fig/scatter_gather_sgl.svg){width=94%}

为在不复制数据的前提下一次跨越多张离散物理页，硬件体系结构演进出分散聚集 DMA（scatter-gather DMA，简称 SG-DMA）。如上图所示，驱动程序不再通过 MMIO 寄存器直接向硬件喂入单一物理首地址，改为在主存中构建一张分散聚集列表（scatter-gather list，简称 SGL）。表中每一项描述符（descriptor）仅记录一段物理连续内存片区的起始物理地址、字节长度以及标志该请求是否完结的尾标记位。

在发送方向（gather，聚集读取）上，假设一笔 12 KiB 传输的三个虚拟页分别落在物理地址 `0x9000`、`0x2000` 与 `0x7000`，或网络协议栈的 64 B 包头位于内核页而应用载荷散落在用户页。驱动只需在主存 SGL 表中依次填好各段物理基址与长度并敲一次门铃，SG-DMA 硬件便自动预取描述符表，按序跨页读取各段并在内部无缝拼成连续数据帧发往链路，整帧传完仅触发一次完成中断。接收方向（scatter，分散写入）上，硬件同样可按空闲物理页描述符表将超长流或分离后的包头与载荷填入不同物理页。早期 SG-DMA 常用带 `next_ptr` 指针的链表组织描述符，易受串行指针追踪延迟拖累；现代 NVMe 与高速网卡普遍改用连续数组排布的表式 SGL，单次 128 B 突发读即可预取 8 条 16 B 描述符。

解决了单笔请求的跨页拼装后，高并发场景随即暴露出第二道瓶颈。当一块 NVMe 固态盘或 100 Gb/s 网卡每秒并发处理数百万次输入输出操作（I/O operations per second，简称 IOPS）时，多颗处理器核心上的工作线程会同时提交传输任务，外设内部多条并行通道也会按不同快慢乱序完成任务。如果沿用早期单环设计，让处理器与外设在同一块描述符内存上原地修改“就绪”与“已完成”状态位，不仅多核并发入队必须争抢软件互斥锁，外设通过 PCIe 写回状态位还会频繁作废处理器正在轮询的同一条缓存行，引发剧烈的一致性总线乒乓颠簸。

![生产者消费者双环形队列（SQ/CQ）头尾指针推进、门铃批处理与完成环回绕相位翻转（Phase Bit）无锁协同。](fig/sq_cq_ring.svg){width=94%}

现代高速存储（NVMe）、高速以太网卡、远程直接内存访问（remote direct memory access，简称 RDMA，见第 4.2.5 节）以及人工智能加速器前端，无一例外地收敛到了上图所示的“提交队列与完成队列双环形缓冲”（Submission Queue / Completion Queue，简称 SQ/CQ 双环）架构[^352-nvme-spec]。操作系统为每颗处理器核心独立分配一对驻留在可缓存主存中的定长环形数组，从根源上消除了跨核锁竞争，并将读写方向严格解耦为两条单向流水线。

[^352-nvme-spec]: 多核绑定的无锁提交环与完成环配合单比特相位翻转位（Phase Tag）机制，由 NVM Express 工作组在《NVM Express Base Specification》1.0 版（2011 年）中确立为高速非易失存储标准硬件接口，并与现代 100 Gb/s 至 400 Gb/s 网卡（如 ConnectX 系列芯片的发送队列与完成队列）共享同一生产者消费者异步队列范式。

在提交队列 SQ 上，CPU 核心是唯一的生产者，只在队尾 `sq_tail` 填入新请求描述符（附带唯一请求编号 `req_id`）；外设 DMA 引擎是唯一的消费者，顺着队头 `sq_head` 取指执行。得益于主存缓存命中，驱动可以在本地高速缓存中一口气连续填好 8 条甚至 32 条请求描述符，执行一条写内存屏障指令确保描述符对外设可见后，仅向慢速的外设 MMIO 门铃寄存器写入一次最新 `sq_tail` 值。这种“门铃批处理”（doorbell batching）将昂贵的 PCIe 不可缓存写开销均摊到了整批请求之上。

在完成队列 CQ 上，角色恰好反转。外设成为唯一生产者，每执行完一笔请求（允许乱序完成），就往 `cq_tail` 指向的槽位追加一条 16 B 或 32 B 的完成队列项（completion queue entry，简称 CQE，内含对应的 `req_id` 与实际传输字节数）；CPU 核心作为唯一消费者顺着 `cq_head` 轮询收割。这里隐藏着一个精巧的硬件同步难题：为了避免 CPU 每次轮询都去读慢速的设备 MMIO 寄存器查询 `cq_tail`，CPU 必须直接通过检查主存 CQE 槽位自身的状态位来判断新完成项是否已经落盘；而当定长环形数组写满一圈回绕到 0 号槽位覆写时，若要求驱动或外设在每圈消费后显式把旧槽位清零，又会徒增一倍的主存写流量。

为此，硬件在每条 CQE 中嵌入了仅占 1 比特的“相位翻转位”（Phase Bit）。队列初始化时，全环所有 CQE 槽位的 `phase` 位均置为 0，而外设侧的写入相位标记 `dev_phase` 与处理器侧的期望相位标记 `cpu_phase` 均初始化为 1。第一圈运行期间，外设写入的每一条新 CQE 都携带 `phase = 1`，CPU 轮询 `cq_head` 看到槽位内 `phase == 1`（与 `cpu_phase` 相等）即确认该槽位是本圈刚到达的有效完成项；一旦 `cq_tail` 或 `cq_head` 推进越过环尾回绕至 0 号槽位，外设与 CPU 便各自独立将自身的相位标记按位取反（由 1 翻转为 0）。于是进入第二圈后，残留着第一圈 `phase = 1` 的未覆写槽位在期望 `cpu_phase = 0` 的处理器眼中自动呈现为“尚未就绪”，而外设新覆写入槽 0 的 `phase = 0` 表项则被精准识别为新完成记录。下面的 `SqCqDmaRing` 类完整实现了分散聚集提交、批量门铃与回绕相位翻转收割逻辑。

```python
    def stage_sgl(self, req_id, sgl):
        """CPU 向提交队列尾部写入一条分散聚集描述符，暂不敲响门铃。"""
        nxt = (self.sq_tail + 1) % self.size
        if nxt == self.sq_head:
            raise RuntimeError("SQ ring full")
        self.sq[self.sq_tail] = (req_id, list(sgl))
        self.sq_tail = nxt

    def ring_doorbell_and_run(self):
        """CPU 批量写一次门铃寄存器，DMA 引擎顺序消费全部待处理 SGL 并翻转回绕相位。"""
        self.doorbell_tail = self.sq_tail
        while self.sq_head != self.doorbell_tail:
            req_id, sgl = self.sq[self.sq_head]
            self.sq_head = (self.sq_head + 1) % self.size
            moved = 0
            for src_pa, dst_pa, length in sgl:
                self.dram[dst_pa : dst_pa + length] = self.dram[src_pa : src_pa + length]
                moved += length
            self.cq[self.cq_tail] = {"req_id": req_id, "bytes": moved, "phase": self.dev_phase}
            self.cq_tail = (self.cq_tail + 1) % self.size
            if self.cq_tail == 0:
                self.dev_phase ^= 1

    def poll_completions(self):
        """CPU 仅凭主存中完成项的相位位匹配收割完成状态，无需设备清零旧表项。"""
        done = []
        while self.cq[self.cq_head]["phase"] == self.cpu_phase:
            cqe = self.cq[self.cq_head]
            done.append((cqe["req_id"], cqe["bytes"]))
            self.cq_head = (self.cq_head + 1) % self.size
            if self.cq_head == 0:
                self.cpu_phase ^= 1
        return done
```

以容量为 4 个槽位的双环为例，当驱动首批连续暂存 3 笔请求（其中 101 号请求由三段离散地址拼成 48 B 完整报文）并敲一次门铃后，0 至 2 号 CQE 槽位全部写入 `phase = 1`；紧接着第二批再提交 3 笔请求时，`cq_tail` 填满 3 号槽位后立即回绕至 0 号与 1 号槽位并将 `dev_phase` 翻转为 0。此时处理器调用 `poll_completions` 仅在可缓存主存中顺序比对 `phase == cpu_phase`，无需任何清零写操作和 MMIO 读取便完成了跨圈收割。在每秒数百万包的线速压力下，现代网卡与 NVMe 控制器还在完成环上叠加“中断合并”（interrupt coalescing）硬件计数器与微秒级超时定时器，每攒够 32 条 CQE 或等待达 20 us 才拍发一次物理中断，并配合操作系统内核的混合中断轮询机制（例如 Linux 网络栈的 NAPI，流量空闲时靠中断唤醒，高流量到达后暂时屏蔽硬中断、改由软中断循环调用 `poll_completions` 批量收割完成环），将单次传输的平均处理器控制成本压缩到数十个时钟周期。

## 缓存一致性同步与输入输出内存管理单元

当外设 DMA 引擎绕开处理器核心直接同主存交换数据时，潜伏在存储层次结构（见第 3.3 节）中的另一重矛盾便会爆发。现代处理器核心为了隐藏百纳秒级的 DRAM 延迟，普遍配备多层私有写回式高速缓存（write-back cache），处理器修改过的数据作为脏缓存行（Modified 状态）暂存在片上静态随机存取存储器（static random-access memory，简称 SRAM）中，直到缓存容量不足被替换驱逐时才真正写回底层 DRAM。在未部署硬件一致性窥探互连的平台（广泛存在于各类移动终端、嵌入式与物联网 SoC）上，外设 DMA 控制器直接连往主存控制器，与处理器私有缓存之间彼此看不见对方的更新，由此引发下图左侧所示的收发双向陈旧数据（stale data）竞态故障。

![非一致性平台脏缓存竞态与软件显式刷洗作废机制对比服务器硬件一致性窥探与末级缓存直注通路。](fig/cache_coherence_sync.svg){width=94%}

第一类故障发生在数据发送路径（CPU 到外设，Linux 内核驱动接口标记为 `DMA_TO_DEVICE`）上。应用程序或协议栈刚刚组装好的待发送网络帧仍然驻留在处理器核心的脏缓存行里，底层 DRAM 对应物理地址处存放的还是上一次遗留的旧字节。如果驱动程序此刻直接敲响外设门铃，网卡 DMA 引擎绕过缓存径直从 DRAM 读取数据，发往网络的就会是一帧彻底错乱的陈旧垃圾数据。要消除发送竞态，驱动程序必须在填充完发送缓冲区之后、敲响门铃寄存器之前，对缓冲区覆盖的地址区间显式执行“缓存刷回”（Cache Clean 或 Flush）指令并插入内存屏障，强迫硬件将所有命中的脏缓存行先行写回 DRAM 主存。

第二类故障发生在数据接收路径（外设到 CPU，标记为 `DMA_FROM_DEVICE`）上。网卡或固态盘已经通过 DMA 将新鲜到达的数据包直接写入 DRAM，但如果该接收缓冲区的若干缓存行因为此前处理上一批报文尚未被驱逐，或者在 DMA 传输途中被处理器激进的硬件预取器投机加载进了私有缓存，那么当完成中断到达、处理器执行 `load` 指令读取接收缓冲区时，就会直接命中片上缓存里的陈旧副本，完全无视 DRAM 中的新报文。更隐蔽的破坏来自非对齐边界共享：倘若接收缓冲区的首尾地址没有严格按照 64 B 缓存行边界对齐，导致缓冲区边缘字节与驱动程序正在修改的某个相邻状态变量落在同一条 64 B 缓存行内，那么在外设 DMA 向 DRAM 写入新报文期间，处理器侧那条脏缓存行一旦发生自然替换写回 DRAM，就会用缓存里的旧边缘字节把刚刚收到的外设新数据静默覆盖冲毁。因此，非一致性 DMA 的接收缓冲区必须严格按缓存行大小对齐分配，且驱动程序必须在移交缓冲区前以及收包完成后执行“缓存作废”（Cache Invalidate）指令，丢弃片上残留缓存副本以强制后续读取重新访问 DRAM。下面的 `NonCoherentCacheSim` 类重现了这两类竞态与显式同步原语的作用。

```python
    def clean_range(self, addr, length):
        """外设发送前由驱动显式刷回脏缓存行至 DRAM（DMA_TO_DEVICE）。"""
        start = (addr // self.line_bytes) * self.line_bytes
        for base in range(start, addr + length, self.line_bytes):
            if base in self.cache and self.cache[base][0]:
                self.dram[base : base + self.line_bytes] = self.cache[base][1]
                self.cache[base][0] = False

    def invalidate_range(self, addr, length):
        """外设接收后由驱动显式作废缓存行以强制重读 DRAM（DMA_FROM_DEVICE）。"""
        start = (addr // self.line_bytes) * self.line_bytes
        for base in range(start, addr + length, self.line_bytes):
            self.cache.pop(base, None)
```

在未执行 `clean_range` 时，处理器向地址 64 写入新帧后，外设发送端从 DRAM 读出的仍是底层旧值；刷回脏行后外设方能取到最新帧。反之在接收侧，若地址 192 所在的缓存行已被预先读入驻留，外设将新报文直写 DRAM 后处理器读到的依然是旧缓存全零字节，唯有执行 `invalidate_range` 作废缓存条目后，处理器才能准确读回外设刚写入的新报文。

软件按缓存行循环执行刷回与作废指令在搬运数兆字节缓冲时会产生可观的延迟开销。为此，从嵌入式芯片到数据中心服务器演化出了四类分工明确的 DMA 缓存同步与内存映射策略，归纳如下表所示。

| 同步与缓冲映射机制 | 软硬件协同工作机制 | 延迟带宽特征与硬件代价 | 典型部署场景与数据对象 |
|---|---|---|---|
| 硬件一致性互连与末级缓存直注 | PCIe 根复合体接入片上一致性目录自动窥探多核私有缓存；直接数据输入输出（DDIO）将收包直接写入共享 LLC[^352-ddio] | 驱动零刷缓存指令开销，热数据免走 DRAM 往返、延迟最低；消耗片上窥探目录带宽并需限制外设占用的 LLC 路数 | x86 与服务器级 Arm 处理器的高速网卡、NVMe 及计算快速链路（CXL）设备 |
| 流式显式刷洗与作废映射 | 缓冲区使用普通可缓存内存，每次单向 DMA 前后由驱动调用 `dma_map_single` 与 `dma_unmap_single` 批量执行 `Clean` 或 `Invalidate` | 处理器组装或解析数据时享有全速缓存命中，仅在传输交接边界支付一次按缓存行数线性增长的维护代价 | 移动与嵌入式 SoC 上非一致性外设的大块网络帧、音视频流及存储块读写 |
| 一致性非缓存共享内存池 | 页表将该物理页标记为不可缓存或写合并（如 `dma_alloc_coherent`），处理器与外设的每次读写均绕过缓存直达主存 | 彻底省去每次握手时的显式缓存维护指令，但处理器反复读取其中字段时无法命中缓存、单次读延迟偏高 | 处理器与外设高频双向零散读写的 SQ 提交环与 CQ 完成环描述符数组 |
| 反弹缓冲区（Bounce Buffer） | 当老旧 32 位外设物理寻址上限够不到 4 GiB 以上高地址物理页时，内核在低地址预留中转页并由处理器双向拷贝摆渡 | 纯软件兼容性兜底机制，额外消耗整块内存复制算力与主存带宽，高性能数据通路应通过硬件重映射予以规避 | 寻址位宽受限的遗留外设或未启用硬件输入输出页表重映射的兼容环境 |

[^352-ddio]: 现代服务器处理器集成的直接数据输入输出技术（如 Intel Data Direct I/O，简称 DDIO）默认划出共享末级缓存约 10% 的组相联路数供 PCIe 根复合体直接分配与覆写，使百吉比特网卡收到的网络包在几纳秒内即可被处理核从 LLC 命中读取；而面对无需处理器立刻检视的大吞吐流式视频落盘，外设可在 PCIe 事务层包头置位免窥探（`No-Snoop`）属性直写 DRAM，避免冲刷污染处理器的活跃工作集。

除了缓存视图分歧，把主存总线的读写主控权直接交给外设还带来了严峻的物理内存安全隔离问题。在没有额外硬件保护的早期计算机中，外设 DMA 发出的地址直接作为真实物理地址送往 DRAM 控制器，完全绕开了管辖处理器核心的内存管理单元（memory management unit，简称 MMU）与操作系统内核态特权级检查。无论是用户态高性能程序误填了损坏的描述符指针，还是恶意攻击者通过机箱外部的雷电接口（Thunderbolt）或热插拔 PCIe 插槽接入伪造外设，只要外设在 DMA 读写事务中填入操作系统内核代码段、页表或加密密钥所在的物理地址（例如低地址页 `0x0000`），就能在处理器毫无察觉的情况下任意窃取全机机密内存或篡改内核提权，这便是第 9.1 节硬件安全专题探讨的“DMA 攻击”（DMA attack）。

![输入输出内存管理单元（IOMMU）基于不可伪造设备标识的独立 I/O 页表转换、连续 IOVA 拼接与越界 DMA 攻击拦截。](fig/iommu_isolation.svg){width=94%}

为了在I/O互连入口处补齐等同于处理器 MMU 的硬件保护屏障，现代服务器、桌面处理器与高端移动 SoC 普遍在 PCIe 根端口及片上主存互连入口处部署了上图所示的输入输出内存管理单元（I/O memory management unit，简称 IOMMU，在 Intel 平台称为 VT-d，在 AMD 平台称为 AMD-Vi，在 Arm 平台称为系统内存管理单元 SMMU）[^352-iommu]。开启 IOMMU 后，外设在描述符与总线事务中使用的地址不再是裸物理地址 PA，而变为受控的设备虚拟地址（I/O virtual address，简称 IOVA）。

[^352-iommu]: 关于 IOMMU 多级 I/O 页表结构、IOTLB 未命中性能开销、巨页优化以及用户态直通安全隔离机制的系统级评测，参见 Muli Ben-Yehuda 等人在 Ottawa Linux Symposium 发表的评估论文以及 Arm《System Memory Management Unit Architecture Specification（SMMUv3）》技术规范。

每当外设发起一笔 DMA 读写请求，PCIe 根端口或片上互连硬件都会在事务包头上强制打上该外设专属、软件与外设自身均无法伪造的硬件请求者标识符（在 PCIe 总线上为 16 位总线设备功能号 Bus/Device/Function，简称 BDF；在片上总线上为流标识符 StreamID）。IOMMU 截获事务后，首先用请求者标识符索引主存中的“设备上下文表”，定位操作系统内核为该特定外设单独建立的多级 I/O 页表基址；随后优先查询片上输入输出地址转换快表（I/O translation lookaside buffer，简称 IOTLB），若快表未命中则由硬件页表遍历器逐级查表，同时核验目标 IOVA 页面是否已映射以及当前读或写操作是否符合页表项权限位。核验全部通过后，IOMMU 才将 IOVA 替换为转换后的真实物理页帧地址 PA 发往 DRAM；一旦发现越界访问未映射页、向只读页发起写入或跨设备冒用地址，IOMMU 当场在根端口丢弃该笔总线事务并向操作系统拍发安全页故障中断。下面的 `SimpleIommu` 类展示了按设备身份隔离的页表映射与权限拦截逻辑。

```python
    def map_page(self, dev_id, iova, pa, perm="RW"):
        """为指定外设建立单个页面的 IOVA 到物理页帧映射与访问权限。"""
        if iova % self.page_bytes != 0 or pa % self.page_bytes != 0:
            raise ValueError("unaligned page address")
        self.io_pt[(dev_id, iova // self.page_bytes)] = (pa // self.page_bytes, perm)

    def translate(self, dev_id, iova, access="R"):
        """拦截外设 DMA 事务，核验设备身份、页表命中与读写权限并返回物理地址。"""
        vpn, offset = divmod(iova, self.page_bytes)
        entry = self.io_pt.get((dev_id, vpn))
        if entry is None:
            raise PermissionError(f"IOMMU unmapped fault dev={dev_id} iova={hex(iova)}")
        pfn, perm = entry
        if access not in perm:
            raise PermissionError(f"IOMMU permission fault dev={dev_id} access={access}")
        return pfn * self.page_bytes + offset
```

依托这套硬件重映射机制，IOMMU 为现代系统架构同时带来了三项核心工程收益。第一是防越界安全隔离与安全内核旁路（见第 4.2.5 节），借助 Linux 虚拟功能输入输出（Virtual Function I/O，简称 VFIO）框架或 RDMA 内存注册，操作系统内核只需把某个用户态进程（如数据平面开发套件 DPDK 应用）或虚拟机客户机名下的物理页写入该直通网卡（如 `nic0`）的独立 I/O 页表，即可放心地把门铃寄存器与双环队列直接暴露给用户态直接驱动，既达成微秒级安全零拷贝，又彻底杜绝了该网卡写只读页、越界窥探内核页 `0x0000` 或另一台热插拔外设 `evil_usb` 冒用映射的可能。第二是物理碎片重拼与高位宽救济，IOMMU 可以将离散物理页 `0x9000` 与 `0x2000` 映射为设备眼中的连续 IOVA 区间 `0x10000` 至 `0x11FFF`，甚至把高于 4 GiB 的物理页映射进 32 位低 IOVA 窗口，从而免去昂贵的软件反弹缓冲区拷贝。第三是快表扩展协同，由于吉字节级大缓冲按 4 KiB 映射极易超出片上 IOTLB 容量引发高昂的多级查表停顿，生产环境常结合 2 MiB 或 1 GiB 巨页（huge page）映射，并启用 PCIe 地址转换服务（Address Translation Services，简称 ATS），允许可信高速网卡或图形处理器在板卡本地维护经过 IOMMU 授权的地址转换缓存（Address Translation Cache，简称 ATC），将翻译延迟移出主存关键路径。

## 片上引擎微结构与二维张量分块搬运

完成了从协议握手、操作系统队列到缓存与页表隔离的系统全景拼图后，我们将视线聚焦到硅片内部的数字逻辑层，拆解一颗商用 SoC 或人工智能加速器内的硬件 DMA 引擎微结构。结合第 3.5.3 节即将详细展开的高级可扩展接口（Advanced eXtensible Interface，简称 AXI，当代片上互连事实标准协议）通道机制，高吞吐片上 DMA 引擎普遍采用下图左侧所示的“主从双接口分离加片上弹性重对齐流水线”硬件设计[^352-amba-dma]。

[^352-amba-dma]: 片上 DMA 引擎的主从双接口分离、基于弹性重对齐 FIFO 与桶形移位器的非对齐字节拼接、4 KiB 边界突发拆分以及多通道仲裁设计，可参见 Arm《CoreLink DMA-330 Technical Reference Manual》与《AMBA AXI and ACE Protocol Specification》工业标准文档。

![片上 DMA 引擎主从双接口、4 KiB 边界突发切分与非对齐重对齐微结构，以及二维步长张量分块乒乓双缓冲预取。](fig/dma_engine_2d.svg){width=94%}

在对外总线端口划分上，引擎被明确拆解为位宽与复杂度截然不同的一从一主两套接口。位于控制面的是一套仅 32 位宽的轻量级从接口（如 AXI4-Lite 或高级外设总线 APB），挂载在处理器核心的低速配置总线上，供驱动读写多通道控制寄存器组中的源目基址、步长参数、SGL 指针、门铃位与中断掩码，硬件门电路面积开销极小。位于数据面的则是一套位宽高达 128 位（16 B）、256 位（32 B）乃至 512 位（64 B）的全功能 AXI4 高速主接口，直接接入片上高带宽交叉开关或片上网络，内部拥有彼此独立握手的读地址（`AR`）、读数据（`R`）、写地址（`AW`）、写数据（`W`）和写响应（`B`）五条物理通道。

要想占满宽阔的片上数据总线，地址生成流水深度必须服从排队论利特尔法则（Little's Law）。设片上互连加主存控制器的平均读往返延迟为 $L = 100\ \text{ns}$，单引擎在 1 GHz 主频、512 位（64 B）位宽下的峰值带宽为 $B = 64\ \text{GB/s}$；若要消除数据断流气泡，互连管道内同时在途（in-flight）的未完成字节数至少需达带宽延迟积 $B \times L = 6400\ \text{B}$。按单笔突发 256 B 计，读地址通道 `AR` 必须在首笔数据返回前连续拍发至少 $6400 / 256 = 25$ 笔在途未决读请求（multiple outstanding transactions），依靠深度流水掩盖访存延迟。

在将软件提交的任意地址与长度转化为底层 AXI4 突发时，硬件突发切分器严守两条协议铁律。第一是单笔最大突发拍数上限（AXI4 上限 256 拍，片上交换矩阵常限制为 16 拍即 16 B 位宽下的 256 B，以防长包阻塞其他主设备）；第二是 AXI 强制规定的“4 KiB 地址边界禁跨规则”。因片上系统以 4 KiB 作为不同从设备的最小地址译码页粒度，任何一笔突发在地址递增途中均不得跨越 4096 B 整数倍边界，否则后半截数据拍可能滑入相邻从设备引发总线死锁。例如软件请求从 `0x0FC0`（距 `0x1000` 边界仅剩 64 B）连续搬运 384 B 时，切分器必须在 `0x1000` 前截断为第一笔 64 B 短突发，跨界后再依次拍发 `0x1000` 起始的 256 B 满突发与 `0x1100` 起始的 64 B 尾突发。

夹在读写通道之间的是数千字节的片上弹性先进先出队列（first-in first-out，简称 FIFO）与字节桶形移位器（barrel shifter，单周期内将宽字按任意字节偏移移位拼接的组合逻辑阵列）。弹性 FIFO 既吸收源目两侧的速率波动与握手反压（如外设恒速涌入而 DRAM 恰逢刷新停顿），又作为写突发水位门限攒够整笔突发再集中写出。面对首地址未对齐总线宽字的软件缓冲区（如剥离 14 B 以太网头后载荷始于 `0x100E`、目标始于 `0x2003`），数据通路仍按对齐宽字满速突发读源端，由暂存器与桶形移位器将前拍高字节与后拍低字节错位拼接对齐，并在首尾拍精细驱动字节写选通掩码 `WSTRB`，在不触碰相邻边缘字节的前提下维持满位宽吞吐。多通道复用时，前端仲裁器在突发切片边界重评估，为硬实时流保留限额抢占，对同级后台通道执行权重轮询（weighted round-robin，简称 WRR）公平调度。

在图像裁剪以及第 5 章图形处理器（graphics processing unit，简称 GPU）、第 7 章神经网络处理器（neural processing unit，简称 NPU）等张量计算架构中，DMA 进一步演化出面向多维内存布局的硬件加速能力。如前图右侧所示，主存中的大矩阵按行主序存放且行距为 `src_stride` 字节，而片上高速暂存器（scratchpad SRAM，显式管理地址的片上低延迟存储器）在每次分块矩阵乘（见第 7.4 节）中仅需提取高 `y_rows` 行、每行宽 `x_bytes` 字节的矩形子分块（tile）。一维 DMA 面对行间 `src_stride - x_bytes` 的跨步空隙只能拆成 `y_rows` 条零碎描述符；现代 NPU 搬运引擎与 GPU 张量内存加速器（Tensor Memory Accelerator，简称 TMA）则内置嵌套的二维 X/Y 步长计数器，构成“二维步长 DMA”（2D Stride DMA）。软件仅下发一条含 `x_bytes`、`y_rows`、`src_stride` 与 `dst_stride` 的描述符，硬件每传完一行 `x_bytes` 便自动将源指针跳增 `src_stride`、目的指针跳增 `dst_stride`（取 `x_bytes` 即在片上紧凑连续存放）。下面的 `split_axi_bursts` 与 `dma_copy_2d_stride` 函数刻画了 4 KiB 边界切分与二维跨步提取行为。

```python
def split_axi_bursts(start_addr, total_bytes, beat_bytes=16, max_beats=16, boundary=4096):
    """将长传输按 AXI4 最大突发拍数与 4 KiB 地址边界切分为合法突发事务列表。"""
    bursts = []
    cur_addr, rem = start_addr, total_bytes
    max_burst_bytes = beat_bytes * max_beats
    while rem > 0:
        dist_to_4k = boundary - (cur_addr % boundary)
        chunk = min(rem, max_burst_bytes, dist_to_4k)
        bursts.append((cur_addr, chunk))
        cur_addr += chunk
        rem -= chunk
    return bursts


def dma_copy_2d_stride(dram, scratchpad, src_base, dst_base, x_bytes, y_rows, src_stride, dst_stride):
    """硬件二维步长 DMA 将主存行主序大矩阵中的子分块紧凑搬移至片上暂存器。"""
    for row in range(y_rows):
        s_off = src_base + row * src_stride
        d_off = dst_base + row * dst_stride
        scratchpad[d_off : d_off + x_bytes] = dram[s_off : s_off + x_bytes]
    return y_rows * x_bytes
```

在张量算子的实际执行流水线中，二维步长 DMA 进一步与片上 SRAM 的“乒乓双缓冲”（ping-pong double buffering）机制紧密咬合。片上暂存器被均分为缓冲 A 与缓冲 B 两块独立存储体：在第 $k$ 个计算周期内，张量脉动阵列或矩阵核心从缓冲 B 全速读取当前分块执行高密度乘累加运算；同一时刻，二维步长 DMA 引擎在后台异步并行运转，从片外主存跨步提取第 $k+1$ 个分块悄然填入缓冲 A；待双方各自完结后，下一周期仅需在硬件内翻转一次缓冲区角色指针即可无缝衔接。只要单块矩阵乘累加的计算耗时大于或等于单块二维 DMA 搬运耗时（即算子计算访存比越过硬件屋顶线平衡点），数百纳秒的片外主存长延迟就被彻底隐藏在后台 DMA 预取流水线之下，使昂贵的张量算力阵列得以维持接近理论峰值的持续有效吞吐。

纵观直接内存访问的完整技术演进，它从最初替处理器分担逐字搬移苦力的简单地址计数器起步，一路生长出跨离散物理页零拷贝拼装的分散聚集表、消除多核锁争用与慢速寄存器轮询的相位翻转双环队列、弥合私有缓存与主存视图鸿沟的软硬件一致性机制、捍卫物理主存边界的 IOMMU 地址转换层，直至演变为驱动现代人工智能算力流水线的多维张量异步预取引擎。当一颗芯片内部同时活跃着数十颗乱序处理器核心、多台高并发 DMA 主引擎、一致性窥探目录与外部高速加速器时，这些并发主设备拍发出的海量突发读写包究竟如何在硅片内部与芯片之间高效路由、仲裁并避免拥塞死锁，正是下一节片上与片间互连将要揭开的底层网络图景。

## 参考来源

| 来源类型 | 文献、课程或技术手册名称 | 核心对应内容 |
|---|---|---|
| 经典教材 | John L. Hennessy, David A. Patterson，《Computer Architecture: A Quantitative Approach》（第 6 版），Morgan Kaufmann，2017 | 存储层次、总线主控 DMA 吞吐与延迟量化模型、缓存一致性互连开销分析 |
| 经典教材 | David A. Patterson, John L. Hennessy，《Computer Organization and Design, RISC-V Edition》（第 2 版），Morgan Kaufmann，2020 | 编程输入输出（PIO）、中断驱动 I/O、DMA 周期窃取与虚拟内存交互机制 |
| 内核文档与专著 | Linux Kernel Documentation，《Dynamic DMA Mapping Guide》（`Documentation/core-api/dma-api.rst`）及《Linux Device Drivers》（第 3 版），O'Reilly | 流式 DMA 显式刷洗与作废、一致性非缓存池、分散聚集列表与反弹缓冲区规范 |
| 工业接口规范 | NVM Express Workgroup，《NVM Express Base Specification》（2.0 版） | 提交队列与完成队列（SQ/CQ）双环形缓冲、门铃批处理及相位翻转位（Phase Tag） |
| 硬件架构手册 | Arm Limited，《AMBA AXI and ACE Protocol Specification》、《CoreLink DMA-330 TRM》与《Arm SMMUv3 Architecture Specification》 | AXI4 独立五通道、4 KiB 突发边界、写选通掩码 `WSTRB`、主从双接口及片上 IOMMU |
| 学术会议论文 | Muli Ben-Yehuda 等，《The Price of Safety: Evaluating IOMMU Performance》（OLS 2007）；Alex Markuze 等，《True IOMMU Protection from DMA Attacks》（ASPLOS 2016） | IOMMU 多级 I/O 页表翻译开销评测、IOTLB 瓶颈优化与防越界 DMA 攻击隔离机制 |
