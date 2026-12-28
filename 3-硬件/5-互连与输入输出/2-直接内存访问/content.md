# 直接内存访问

在第 3.5.1 节介绍的输入输出基础中，中央处理器（central processing unit，简称 CPU）主机依托内存映射输入输出（memory-mapped I/O，简称 MMIO）读写外设寄存器，再配合轮询或硬件中断感知外设状态。这种由处理器亲自执行加载（`load`）与存储（`store`）指令在设备寄存器和动态随机存取存储器（dynamic random-access memory，简称 DRAM）主存之间逐字搬移数据的机制，称为编程输入输出（programmed I/O，简称 PIO）。对于每秒仅传输数千字节的键盘或通用异步收发器（universal asynchronous receiver/transmitter，简称 UART）串口，PIO 简洁且开销极低。然而当外设升级为带宽达 `7 GB/s` 至 `14 GB/s` 的非易失性内存主机控制器接口规范（Non-Volatile Memory Express，简称 NVMe）固态硬盘、速率达 `100 Gb/s` 至 `400 Gb/s` 的数据中心网卡以及经高速串行计算机扩展总线标准（Peripheral Component Interconnect Express，简称 PCIe）互连的加速器时，让超标量乱序核心充当“逐字搬运工”，既会受不可缓存总线往返延迟拖累将吞吐压低两个数量级，又会把整颗核心锁死在轮询循环内。如何把成块数据搬移下放给独立的直接内存访问（direct memory access，简称 DMA）引擎，同时守住虚拟内存抽象、处理器缓存一致性与物理地址安全隔离并跑满突发带宽，正是本小节探讨的核心问题。

为避免概念混淆，本小节预先明确三点表述约定。第一，“总线主设备”（bus master）特指具备主动发起读写地址事务权限的硬件模块（含 CPU 核心与 DMA 引擎），被动响应的存储控制器或外设配置口则称“总线从设备”（bus slave）；第二，地址空间严格区分进程虚拟地址（virtual address，简称 VA）、DRAM 物理地址（physical address，简称 PA）以及开启输入输出内存管理单元（I/O memory management unit，简称 IOMMU）后的设备虚拟地址（I/O virtual address，简称 IOVA）；第三，配套仓库 `code/dma_engine.py` 为剥离电气引脚细节、精确刻画描述符队列、缓存同步、页表翻译与突发切分的教学示意模型。全节按四步脉络递进展开，整体逻辑结构如下图所示。

![本小节的逻辑结构导图。围绕如何让高速外设脱离处理器逐字干预、自主突发读写离散物理主存并兼顾缓存一致性、地址隔离与硬件流水效率这一核心问题，依次剖析 PIO 瓶颈与总线主控四步握手、分散聚集描述符与无锁双环队列、缓存同步与 IOMMU 地址保护，以及片上 DMA 引擎双接口与二维分块微结构。](fig/roadmap.svg){width=94%}

第一部分将定量核算 PIO 逐字读写 `4 KiB` 与 `1 MiB` 数据块的总线往返延迟与核占用率瓶颈，引出 DMA 控制器作为独立总线主设备的四步握手生命周期，并对比独占突发与周期窃取对处理器访存延迟的影响。

第二部分将分析虚拟连续缓冲区在物理内存中离散分布的矛盾，阐述分散聚集 DMA 如何凭单次提交跨多个非连续物理页收发数据，并剖析提交队列与完成队列双环形缓冲、批量门铃与免清零相位翻转位机制。

第三部分将揭示非一致性 DMA 绕过处理器私有写回缓存引发的收发双向陈旧数据隐患，对比服务器硬件窥探互连与嵌入式显式刷回作废及反弹缓冲区方案，同时阐明 IOMMU 在连续 IOVA 映射、用户态安全零拷贝与防 DMA 攻击中的作用。

第四部分将拆解片上 DMA 引擎的控制从口与宽数据主口双接口微结构、片上弹性先进先出队列（first-in first-out，简称 FIFO）与非对齐字节桶形移位器、`4 KiB` 边界突发切分、多通道权重轮询仲裁，以及面向张量分块乒乓预取的二维步长传输。

读完本小节，读者应当能够定量解释 PIO 的扩展瓶颈，复述 DMA 四步握手与周期窃取的作用；能够说明分散聚集描述符如何化解物理页碎片，并推演双环队列指针与相位翻转位规则；能够区分收发两向缓存陈旧数据故障的成因与刷回作废顺序，阐明 IOMMU 在零拷贝与安全隔离中的双重价值；能够勾勒双接口 DMA 引擎的数据通路，解释 `4 KiB` 突发切分、非对齐重对齐与二维步长张量搬运机制（正文末尾附有简明参考解答，供学完对照自检）。

## 编程输入输出的扩展瓶颈与直接内存访问原理

理解专用搬运硬件的必要性，需先核算处理器执行 PIO 的时间开销。假设驱动从挂接在 PCIe 根复合体（root complex）下方的固态硬盘读取 `4 KiB`（单页）或 `1 MiB` 数据存入主存。PIO 模式下，外设数据端口通过标记为“不可缓存”（uncacheable，简称 UC）的 MMIO 窗口暴露，处理器循环执行 `64` 位（`8 B`）加载指令从 MMIO 窗口取数，再执行存储指令写入可缓存的 DRAM 缓冲区。

两步指令的硬件代价极为悬殊。写向 DRAM 缓冲区时，处理器写回式缓存（第 3.3 节）与写合并缓冲自动把连续 `8 B` 聚合成 `64 B` 缓存行突发；反观读取不可缓存 MMIO 寄存器时，为防止对含副作用的外设先入先出队列产生多读或乱序破坏，微结构禁止投机预取与合并，每次仅发 `8 B` 非投机读事务并停顿等待跨 PCIe 链路往返。典型平台上单次不可缓存 PCIe MMIO 读延迟达 `200 ns` 至 `350 ns`。按 `250 ns` 计，单核轮询极限吞吐仅为 $8\ \text{B} / 250\ \text{ns} = 32\ \text{MB/s}$，不足 `PCIe 4.0 x4` 通道有效带宽（约 `7 GB/s`）的二百分之一，而整颗处理器核心在此期间 `100%` 陷于停顿。

直接内存访问（DMA）解除了算力核心必经数据通路的束缚[^hp-io]。系统引入具备独立总线主设备身份的 DMA 控制器（DMA controller，简称 DMAC，可作为 SoC 公共引擎或内嵌于网卡、NVMe 与加速器中），按下图左栏所示的四步握手生命周期接管成块传输。

[^hp-io]: 早期大型机如 IBM 709 已在输入输出通道处理器中引入脱离主运算器直访磁芯主存的思想；现代集成化总线主控 DMA、缓存一致性互连与 I/O 吞吐量化模型参见 John L. Hennessy 与 David A. Patterson 所著《Computer Architecture, A Quantitative Approach》关于存储与互连系统的分析。

![PIO 逐字中转瓶颈、DMA 总线主控四步握手生命周期与总线周期窃取时间轴对比图。左栏对比处理器循环执行不可缓存 MMIO 加载与主存存储的 PIO 模式，以及处理器仅在首尾配置门铃与响应单次中断、由独立 DMA 控制器自主发起宽突发读写的四步闭环；右栏展示 PIO 全程锁死处理器、DMA 独占突发模式以及 DMA 周期窃取交错让出总线的执行时间轴。](fig/pio_vs_dma.svg){width=94%}

第一步为参数配置与门铃启动。CPU 主机经 MMIO 从口向 DMAC 写入源地址、目的地址、字节数与方向控制字，最后写一次“门铃寄存器”（doorbell register）启动硬件，耗时仅数百纳秒，随后处理器立即切回计算线程或休眠。第二步为仲裁与自主突发搬运。DMAC 申请总线主控权，按 `64 B` 至 `256 B` 的宽突发事务（burst transaction）连续读写 DRAM 控制器与外设缓冲，硬件自动递增地址并递减字节计数。第三步为完成与单次中断上报。字节计数归零且末笔写响应落盘后，DMAC 更新状态并向中断控制器（第 3.5.1 节）拍发一次电平中断或消息信号中断（message signaled interrupt，简称 MSI 或 MSI-X），把上万次字级交互浓缩为一次完成通知。第四步为中断确认与缓冲回收。CPU 主机在简短中断例程中清除挂起位，将就绪缓冲区移交上层协议栈或应用。

配套代码 `code/dma_engine.py` 中的 `compare_pio_vs_dma` 定量核算了两种模式在 `4 KiB` 与 `1 MiB` 下的耗时及处理器开销。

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

如 `code/test.py` 核验所示，按单字 MMIO 往返 `250 ns`、DMA 首尾软件开销共 `1400 ns`（`1.4 us`）、突发有效带宽 `7.0 GB/s` 计，搬运 `4 KiB` 时 PIO 耗费 `128.0 us`，DMA 仅需 `1.99 us`；搬运 `1 MiB`（`131072` 字）时 PIO 飙升至 `32.77 ms` 且全程锁死单核，而 DMA 总墙钟耗时仅 `151.20 us`（提速 `216.72` 倍），CPU 介入仍固定为 `1.40 us`（占墙钟不足 `1%`），节省逾 `99.995%` 处理器周期。反之，传输 `8 B` 至 `16 B` 控制短字时，配描述符与中断切换反慢于单次直写寄存器，故高速外设常将极小命令直接内联进门铃写事务（内联 PIO），大块数据面则全权交由 DMA 承载。

当 DMA 与 CPU 核心共享主存控制器时，总线持有粒度决定了处理器访存尾延迟，对应前图右栏三类模式。第一类独占突发模式（burst mode）一旦获准便锁住总线直至整块传完，吞吐最高却会让期间遭遇末级缓存缺失的 CPU 线程排队数十微秒；第二类周期窃取模式（cycle stealing，现代包交换互连中体现为细粒度交错突发）每传完 `64 B` 至 `256 B` 短突发即让出仲裁槽位，因 CPU 绝大多数指令命中私有缓存，DMA 可借空闲间隙高速推进，同时把 CPU 缓存缺失排队额外延迟控制在数十纳秒内；第三类透明模式仅在总线纯空闲拍传输，难以保障高速外设带宽下限，故现代片上互连（第 3.5.3 节）普遍采用限长交错突发配服务质量权重仲裁。

## 分散聚集传输与双环形描述符队列

基础 DMA 假设整块缓冲区在物理主存中连续存放，但结合第 3.3 节虚拟内存与第 4.1 节操作系统管理可知，用户进程调用 `malloc` 申请的 `1 MiB` 缓冲仅在虚拟地址上拥有连续 `256` 个 `4 KiB` 页面；经长期内存分配与回收后，对应物理页帧早已碎片化地散落在 DRAM 各处。若按单页拆成 `256` 次独立 DMA，逐页中断会再度拖垮吞吐；若由内核预留物理连续池并用处理器 `memcpy` 双向拼装中转，又会吞噬算力与内存带宽，丧失“零拷贝”（zero-copy）价值。

分散聚集 DMA（scatter-gather DMA，简称 SG-DMA）在主存中组织一张分散聚集列表（scatter-gather list，简称 SGL）化解该矛盾，如下图所示。每项描述符记录一段物理连续片区的起始地址、字节长度及结束或链接标志。

![虚拟连续缓冲区的物理离散映射、分散聚集（SG-DMA）描述符表以及无锁提交队列（SQ）与完成队列（CQ）双环交互图。左栏展示虚拟连续的 12 KiB 三页缓冲经页表映射至离散物理页帧后，由主存中的分散聚集描述符表引导硬件一次性自动聚合成帧；右栏展示 CPU 攒批写入提交队列尾部并敲响一次门铃、外设执行后向完成队列写入带翻转相位位（Phase Bit）的完成项供处理器免清零轮询的双环结构。](fig/sg_ring_queue.svg){width=94%}

发送方向（gather，聚集读取）上，例如内核生成的 `64 B` 网络包头与散落在三个物理页的用户负载，驱动只需在 SGL 中填入四项描述符并敲一次门铃，网卡 SG-DMA 便自动跨页抓取各段并在硬件内无缝拼成连续帧发往链路，整帧发完仅触发一次完成事件；接收方向（scatter，分散写入）上，硬件亦可按预先挂载的空闲页描述符链将超长流或分离后的包头与载荷散列填入不同物理页。早期链式描述符附带 `next_ptr` 指针，易受指针追踪延迟限制；现代 NVMe 与高速网卡普遍采用连续数组存放的表式 SGL，单次 `128 B` 突发读即可预取多条描述符。

在每秒数百万次输入输出操作（IOPS）并发下，若处理器与外设在同一描述符上原地覆写状态位，既需多核加锁，又会诱发 PCIe 写回与处理器轮询同一缓存行的乒乓失效，且难以支持外设内部多通道乱序完成。为此，现代网卡、NVMe、远程直接内存访问（remote direct memory access，简称 RDMA，见第 4.2.5 节）与图形处理器前端普遍采用前图右栏所示的“提交队列与完成队列双环形缓冲”（Submission Queue / Completion Queue，简称 SQ/CQ 双环）[^nvme-spec]，按每颗处理器核心独立分配一对主存定长环形数组以消除软件锁。

[^nvme-spec]: 无锁多队列提交环与完成环配合单比特相位翻转位（Phase Tag）的设计由 NVM Express 工作组在《NVM Express Base Specification》1.0 版（2011 年）中确立为高速存储标准接口，并与现代 100GbE/400GbE 网卡（如 Mellanox ConnectX 系列的 Send Queue / Completion Queue）共享同一生产者消费者硬件范式。

提交队列（SQ）上由 CPU 独占生产并推进 `sq_tail`，外设独占消费并推进 `sq_head`。驱动可在高速缓存内连续填好 `8` 至 `32` 条描述符，执行写屏障后仅写一次外设 MMIO 门铃告知最新 `sq_tail`（门铃批处理），大幅摊薄总线写延迟。完成队列（CQ）上改由外设按实际完成次序向 `cq_tail` 追加 `16 B` 或 `32 B` 的完成队列项（completion queue entry，简称 CQE，凭 `req_id` 关联乱序请求），CPU 顺着 `cq_head` 收割。为让处理器在环形数组回绕覆写时免读慢速 MMIO 指针且免除外设清零旧项，每条 CQE 内嵌 `1` 比特“相位翻转位”（Phase Bit）。初态下全环相位清 `0`，双方期望相位 `dev_phase` 与 `cpu_phase` 均置 `1`；第一圈新 CQE 皆带 `phase = 1`，每当 `cq_tail` 或 `cq_head` 越过末尾回绕至 `0` 号槽时，双方各自独立将相位按位取反（变 `0` 以区分上圈残留的 `1`）。配套代码 `code/dma_engine.py` 中的 `SqCqDmaRing` 实现了该机制。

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

在 `code/test.py` 的验证用例中，容量为 `4` 的双环队列首批暂存 `3` 笔请求（其中 `101` 号请求由三段离散地址组成的 SGL 聚合成完整的 `48 B` 报文）并仅敲一次门铃，随后第二批再提交 `3` 笔请求迫使 `cq_tail` 越过 `3` 号槽位回绕覆写 `0` 号与 `1` 号槽位；`poll_completions` 单凭匹配翻转后的 `cpu_phase == 0`，便在残留有第一圈 `phase == 1` 旧表项的环形数组中准确无误地收割了全部 `6` 笔完成记录。在百万级包率场景下，外设还会在此基础上叠加“中断合并”（interrupt coalescing）定时器与计数阈值，例如每凑齐 `32` 条 CQE 或超时 `20 us` 才发一次硬件中断，甚至配合操作系统内核的混合中断轮询框架（如 Linux 网络子系统的 NAPI）在高负载下临时屏蔽中断、纯靠软中断循环调用 `poll_completions` 收割主存完成环，将单包处理器控制开销压降至数十个时钟周期。

## 缓存一致性隐患与输入输出内存管理单元

当 DMA 引擎脱离处理器核心直访主存时，便与第 3.3 节介绍的处理器私有写回式高速缓存（write-back cache）产生视图分歧。在缺少硬件一致性窥探的通路（非一致性 DMA）上，CPU 修改的数据往往作为脏缓存行（`Modified` 态）暂存于片上静态随机存取存储器（SRAM），直至被替换时才写回 DRAM；外设 DMA 则直接读写 DRAM，既看不见未落盘脏行，其写入主存的新数据也不会自动作废处理器缓存旧副本，由此诱发下图左栏所示的收发双向陈旧数据（stale data）损坏。

![非一致性 DMA 绕过私有写回缓存引发的双向陈旧数据隐患与 IOMMU 地址翻译隔离机制图。左栏展示发送方向脏行滞留缓存导致外设发走旧垃圾、接收方向处理器命中旧缓存忽略主存新报文的两类隐患，以及软件显式刷回作废与服务器硬件窥探直注通路；右栏展示 IOMMU 按设备请求者标识符查独立 I/O 页表与 IOTLB 快表，将连续 IOVA 映射至授权物理页帧并当场拦截越界篡改内核内存的 DMA 攻击。](fig/coherence_iommu.svg){width=94%}

第一向隐患出现在外设发送（`CPU -> 外设`，Linux 驱动标为 `DMA_TO_DEVICE`）前。协议栈刚填好的待发报文仍滞留在 CPU 脏缓存行内，DRAM 对应单元仍是旧垃圾；若此刻直接敲门铃，网卡 DMA 从 DRAM 取数就会发走陈旧帧。正确规程要求驱动在写完缓冲后、敲门铃前显式执行“缓存刷回”（Cache Clean 或 Flush）并加内存屏障，强制脏行先落盘 DRAM。

第二向隐患出现在外设接收（`外设 -> CPU`，标为 `DMA_FROM_DEVICE`）后。外设已将新报文直写 DRAM，但若该缓冲区的部分缓存行因历史复用或处理器硬件预取器投机加载已驻留在 CPU 缓存中，处理器收包后去读便会直接命中缓存旧副本。此外，若接收缓冲区首尾未按 `64 B` 缓存行对齐，而与驱动正修改的相邻变量共享同一缓存行，DMA 接收期间该脏行一旦被替换写回，就会把 DRAM 里刚收到的新字节冲毁。因此接收缓冲区须严格按缓存行对齐，且驱动须在移交前及收包中断后执行“缓存作废”（Cache Invalidate），强制后续加载重读 DRAM。配套代码 `code/dma_engine.py` 中的 `NonCoherentCacheSim` 演示了这两类同步原语。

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

在 `code/test.py` 的核验中，未调用 `clean_range` 时外设发送端读出的是底层旧值 `OLD_DRAM_DAT`，执行刷回后方才读出新帧 `NEW_TX_FRAME`；接收端在缓存已驻留全零旧副本的前提下，未调用 `invalidate_range` 时处理器读回的仍是全零旧数据，执行作废后才准确拿到外设刚写入的 `FRESH_RX_PKT`。针对不同硬件成本预算与缓冲生命周期，现代计算机系统演化出下表归纳的四类 DMA 缓存同步与缓冲管理机制。

| 同步与映射机制 | 硬件与软件协同工作方式 | 性能特征与硬件代价 | 典型适用平台与数据对象 |
|---|---|---|---|
| 硬件一致性互连与末级缓存直注 | PCIe 根复合体接入片上一致性目录窥探各核私有缓存；服务器直接数据输入输出（DDIO）把网卡收包直接注入共享末级缓存[^ddio] | 免除软件逐包刷缓存指令，收发数据免走 DRAM 往返、延迟最低；需一致性目录带宽并限制末级缓存占用路数防污染 | x86 与服务器级 Arm 平台的网卡、NVMe 及计算快速链路（CXL）加速器 |
| 流式显式刷回与作废映射 | 正常使用可缓存内存，驱动每次传输前后调用 `dma_map_single` 与 `dma_unmap_single` 按方向批量执行 `Clean` 或 `Invalidate` | 处理器读写缓冲区享受全速缓存命中，仅在传输边界付出按页长计的缓存维护开销 | 移动与嵌入式 SoC 非一致性外设的大块单向网络包及媒体帧 |
| 一致性非缓存内存池 | 通过页表属性将整片物理页标记为不可缓存或写合并（`dma_alloc_coherent`），处理器与外设每次读写均直达主存 | 彻底省去逐次缓存维护指令，但处理器频繁重复读取同一字时延迟偏高 | 高频双向零散共享的 SQ 与 CQ 描述符环形数组 |
| 反弹缓冲区（Bounce Buffer） | 当老旧 `32` 位外设寻址掩码够不到 `4 GiB` 以上高物理内存时，内核在低地址预留中转页并由处理器双向拷贝中转 | 兼容性兜底方案，引入额外整块内存拷贝与带宽损耗，高性能路径应极力规避 | 遗留窄位宽外设或未开启硬件地址重映射的受限场景 |

[^ddio]: 服务器处理器普遍集成的直接数据输入输出技术（如 Intel Data Direct I/O，简称 DDIO）默认划出末级缓存约 `10%` 的相连度路数供 PCIe 根复合体直接覆写与分配，使高速网卡收到的报文无需先落盘 DRAM 再被处理器读回缓存；而当大吞吐流式视频或存储数据无需处理器立即审阅时，外设可在 PCIe 事务层包头置位免窥探（`No-Snoop`）标志直写 DRAM，避免冲刷污染处理器的热工作集。

除一致性隐患外，外设直握物理主存主控权还带来物理地址空间裸露风险。早期系统中外设 DMA 直接使用真实物理地址寻址 DRAM，无论源于驱动指针越界、用户态直通误配，还是攻击者热插拔接入恶意雷电接口（Thunderbolt）或外部 PCIe 设备，外设只需在描述符内填入内核代码段、页表或密钥所在的物理页地址（如 `PA 0x0000`），即可绕过处理器特权级与内存管理单元（MMU）窃密或篡改内核，构成第 9.1 节硬件安全专题剖析的“DMA 攻击”（DMA attack）。

为此，现代服务器、桌面与移动 SoC 在互连根端口与主存之间部署了前图右栏所示的输入输出内存管理单元（IOMMU，Intel 称 VT-d，AMD 称 AMD-Vi，Arm 称系统内存管理单元 SMMU）[^iommu-benyehuda]。外设发出的 DMA 事务除携带设备虚拟地址 IOVA 外，还强制附带由互连硬件打上、外设无法伪造的请求者标识符（PCIe `16` 位总线设备功能号 `BDF` 或片上 `StreamID`）。IOMMU 依此索引设备上下文表定位该外设专属的独立多级 I/O 页表，先查片上输入输出地址转换快表（IOTLB），未命中则遍历页表核验映射存在性与读写权限位，通过后方才译为物理地址 `PA` 发往主存，违例则当场丢弃事务并触发安全异常中断。配套代码 `code/dma_engine.py` 中的 `SimpleIommu` 刻画了该隔离翻译过程。

[^iommu-benyehuda]: 关于 IOMMU 硬件页表架构、IOTLB 映射开销及虚拟化直通安全隔离的系统级评测，参见 Muli Ben-Yehuda 等人在 USENIX OSDI 发表的经典研究以及 Arm《System Memory Management Unit Architecture Specification（SMMUv3）》。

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

如 `code/test.py` 所示，开启 IOMMU 既能拦截 `nic0` 写只读页、越界读内核页 `0x00000` 及 `evil_usb` 冒用他设映射等违规行为，又赋予系统两项关键工程收益。一是把离散的 `4 KiB` 物理页（如 `0x9000` 与 `0x2000`）映射为连续 IOVA 区间（`0x10000` 至 `0x11FFF`），简化外设寻址；二是支撑虚拟机直通与用户态安全内核旁路（第 4.2.5 节），依托 Linux 虚拟功能输入输出（VFIO）或 RDMA 内存注册将进程自有物理页写入设备 I/O 页表，使客户机或用户态进程（如 DPDK）直接操作双环与门铃实现安全零拷贝。为缓解大内存下 `4 KiB` 页超出 IOTLB 覆盖面的查表停顿，系统常采用 `2 MiB` 或 `1 GiB` 巨页映射，并配合 PCIe 地址转换服务（Address Translation Services，简称 ATS）在网卡或加速器本地维护授权地址转换缓存（ATC）。

## DMA 引擎微结构设计与二维张量分块搬运

从软件驱动与系统互连视角移入硅片内部，一颗商用片上系统（SoC）或人工智能加速器内的硬件 DMA 引擎究竟由哪些数字逻辑模块拼接而成？结合第 3.5.3 节即将深入展开的高级可扩展接口（Advanced eXtensible Interface，简称 AXI）握手机制，现代高吞吐 DMA 引擎普遍采用下图左栏所示的“主从双接口分离加片上弹性重对齐流水线”微结构[^amba-dma]。

![片上 DMA 引擎主从双接口与弹性重对齐微结构以及二维步长（2D Stride）张量分块乒乓预取图。左栏展示 32 位轻量 AXI4-Lite 控制从接口、多通道寄存器与权重轮询仲裁器、遵守 4 KiB 边界约束的读写突发切分器、片上弹性数据 FIFO 与非对齐字节桶形移位拼接器及宽位宽 AXI4 主接口；右栏展示硬件嵌套 X/Y 计数器从主存大矩阵跨步提取二维子块并紧凑装入片上 SRAM 乒乓双缓冲以隐藏访存延迟的过程。](fig/dma_microarch.svg){width=94%}

[^amba-dma]: 片上主从双接口分离、基于弹性重对齐 FIFO 的非对齐突发拆分与多通道仲裁微结构，可参见 Arm《CoreLink DMA-330 Technical Reference Manual》与《AMBA AXI and ACE Protocol Specification》。

在对外总线端口上，引擎清晰地划分为一窄一宽两套接口。顶部是位宽仅 `32` 位的轻量控制从接口（如 `AXI4-Lite` 或外设总线 `APB`），被映射进处理器的 MMIO 地址空间，专供 CPU 主机以极低门电路开销读写各通道的源目地址寄存器、分散聚集表基址、门铃触发位与中断状态字。底部则是位宽达 `128` 位（`16 B`）、`256` 位（`32 B`）乃至 `512` 位（`64 B`）的全功能 `AXI4` 高速数据主接口，内部拥有相互解耦的读地址（`AR`）、读数据（`R`）、写地址（`AW`）、写数据（`W`）与写响应（`B`）五条独立握手通道。依据排队论中的利特尔法则（Little's Law），在主存往返延迟 $L$ 达 `100 ns` 的片上网络上，若要跑满 $B = 51.2\ \text{GB/s}$ 的单引擎峰值带宽，任何时刻同时在途（in-flight）的未完成数据量至少需满足 $B \times L = 5120\ \text{B}$，相当于至少 `20` 笔 `256 B` 的突发读请求必须在首批数据返回前连续拍发出去。因此，读地址生成器摒弃“发一笔等一笔”的串行等待，依靠多笔未决事务（multiple outstanding transactions）深度流水化地填满互连管道。

在将软件提交的任意长度连续块转化为底层总线事务时，读写地址与突发切分器必须严格执行两项硬件协议铁律。第一项是单次突发最大拍数上限（例如 `AXI4` 增量突发上限为 `256` 拍，许多片上交叉开关为防长包饿死其他主设备进一步限制为 `16` 拍，在 `16 B` 总线位宽下对应单次最大 `256 B`）；第二项是 `AXI` 协议强制规定的“`4 KiB` 地址边界禁跨规则”。由于片上系统把 `4 KiB` 作为不同总线从设备的最小地址译码页粒度，协议严禁任何一笔突发传输在递增途中跨越 `4096 B` 的整数倍地址边界，否则同一笔突发的后半截拍数可能意外滑入另一台从设备的寄存器空间引发总线死锁。因此，哪怕软件请求从 `0x0FC0` 开始连续搬移 `384 B`，硬件突发切分器也必须在抵达 `0x1000` 边界前先行截断为第一笔 `64 B` 短突发，越过边界后再拍发第二笔 `256 B` 满突发与第三笔 `64 B` 尾突发。

紧接在读写通道之间的是数千字节的“片上弹性数据 FIFO”与“非对齐字节桶形移位拼接器”。弹性 FIFO 一方面吸收源目两侧的瞬时速率差与握手反压（如外设恒速到达而主存恰逢刷新停顿），另一方面作为写突发发射水位门限，攒够整笔突发再申请写通道以防零散占线。同时，软件缓冲区常未对齐到 `16 B` 总线字边界（如剥离 `14 B` 以太网头后网际协议头始于 `0x100E`，目标始于 `0x2003`）。借助暂存锁存器与桶形移位器（barrel shifter），数据通路仍按对齐宽字全速突发读源端，在内部将前拍尾部与后拍头部有效字节错位拼接对齐，并在首尾拍精细驱动字节写选通掩码线（`WSTRB`），既不触碰边缘外的相邻主存字节，又在主体部分维持满位宽吞吐。

当音频播放、显示扫描刷新与存储块读写复用同一多通道控制器时，前端调度仲裁器须兼顾实时性与公平性。纯固定优先级虽保障实时流零延迟抢占，却易在大块拷贝中饿死低优通道；现代引擎普遍采用分级混合仲裁，在突发切片边界重评估，为硬实时外设赋予限额高优先级，对同级后台通道施加权重轮询（weighted round-robin，简称 WRR），按配额比例交错调度突发事务。

更进一步，在图像裁剪以及第 5 章、第 7 章讨论的人工智能张量加速器（如 GPU 张量核心与专用神经网络处理器 NPU）中，待搬运对象常常不同于一维连续数组，而体现为嵌套在超大规模二维或高维张量内部的一个矩形子分块（tile）。例如主存按行主序存放行距为 `src_stride` 字节的 $H \times W$ 矩阵，算子分块核函数（第 7.4 节）仅需提取高 `y_rows` 行、每行宽 `x_bytes` 字节的子块装入片上高速暂存器（scratchpad SRAM）。一维 DMA 因相邻行相隔 `src_stride - x_bytes` 字节而不得不拆出 `y_rows` 条零碎描述符；现代加速器专用 DMA（如 NVIDIA 张量内存加速器 TMA 与各类 NPU 搬运单元）则内置前图右栏所示的“二维步长 DMA”（2D Stride DMA），凭一条含 `x_bytes`、`y_rows`、`src_stride` 与 `dst_stride` 的描述符，由硬件 X/Y 嵌套计数器在每传完一行 `x_bytes` 后自动把源指针跳增 `src_stride`、目的指针跳增 `dst_stride`（取 `x_bytes` 即紧凑排列）。配套代码 `code/dma_engine.py` 给出了 `AXI4` `4 KiB` 突发切分与二维步长搬运的核心实现。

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

在 `code/test.py` 中，起始于 `0x0FC0`（距 `4 KiB` 边界仅余 `64 B`）的 `384 B` 传输被 `split_axi_bursts` 精准切分为 `(0x0FC0, 64)`、`(0x1000, 256)` 与 `(0x1100, 64)` 三笔合法突发；而 `dma_copy_2d_stride` 从 `8 × 8` 矩阵偏移 `(1, 2)` 处跨步提取出 `3 × 4` 子块并紧凑落入片上 `12 B` 暂存区。在实际深度学习矩阵乘法或注意力算子流水线中，片上暂存器 SRAM 被一分为二划作“乒乓双缓冲”（ping-pong double buffer），当张量计算阵列全速读取“缓冲 B”执行当前第 $k$ 块乘累加运算时，异步二维 DMA 引擎在后台并行从高带宽主存跨步预取第 $k+1$ 块张量填入“缓冲 A”，下一轮迭代双方交换指针角色。只要单块算术计算耗时覆盖单块二维 DMA 传输耗时，数百纳秒的片外主存延迟便被彻底隐藏在算力流水线背后，使宝贵的矩阵计算单元维持接近满载的持续利用率。

## 本节核心问题参考解答

关于 PIO 在高吞吐外设上的扩展瓶颈、DMA 四步握手闭环与周期窃取机制。PIO 由处理器循环执行不可缓存 MMIO 加载与主存存储逐字中转数据，每次 `8 B` 外设读取都无法合并缓存行且须承受数百纳秒总线往返停顿，吞吐上限仅数十兆字节每秒并把整颗处理器核心 `100%` 锁死。DMA 引入独立总线主设备接管数据面，遵循“处理器配参敲门铃、DMA 引擎自主发起宽突发读写主存、整块完成触发单次中断、处理器确认回收缓冲”四步闭环，把百万字节级搬运的处理器核占用率压降至 `1%` 以内；面对总线争用，周期窃取（交错突发）让 DMA 每传完一笔短突发便主动让出仲裁槽位，避免像独占突发那样长时间阻塞处理器的末级缓存缺失请求。

关于分散聚集描述符化解物理页碎片的原理以及 SQ/CQ 双环相位翻转规则。操作系统分配的虚拟连续大缓冲区在 DRAM 物理内存中往往映射为大量离散的 `4 KiB` 物理页帧；分散聚集 DMA 在主存建立记录各段物理基址与长度的描述符列表（SGL），使硬件凭单次门铃自动跨页聚集发送或分散接收，免除了逐页中断或内核连续缓冲区拷贝。现代高速外设采用每核绑定的无锁提交队列（SQ）与完成队列（CQ）双环形缓冲，处理器攒批填好 SQ 后仅写一次门铃；完成项内嵌 `1` 比特相位翻转位（Phase Bit），外设写尾与处理器读头每次越过末尾回绕至 `0` 号槽位时各自将期望相位取反，使处理器纯靠轮询可缓存主存即可区分本轮新完成项与上圈残留旧项，免除了清零开销与慢速 MMIO 读取。

关于非一致性 DMA 双向陈旧数据隐患的同步顺序以及 IOMMU 的双重系统价值。在绕过处理器私有写回缓存的非一致性通路上，外设发送前处理器刚写入的新数据仍滞留在脏缓存行中，驱动必须在敲门铃前执行 `Clean`（刷回）令脏行落盘主存，防止外设发走旧垃圾；外设接收后新报文直写主存，驱动必须在读取前执行按缓存行对齐的 `Invalidate`（作废）清空历史残留或投机预取的旧缓存副本，防止命中过期数据或脏行驱逐覆写新包（服务器平台则可借 PCIe 硬件窥探、DDIO 末级缓存直注与 CXL 在硬件层自动维护一致）。IOMMU 截取外设不可伪造的请求者标识符并查独立 I/O 页表将 `IOVA` 翻译为物理地址，既能把碎片物理页拼成连续 `IOVA` 简化外设寻址，又能在虚拟机直通与用户态内核旁路零拷贝中严密拦截越界读写内核内存的 DMA 攻击。

关于主从双接口 DMA 引擎微结构、`4 KiB` 突发切分、非对齐重对齐与二维步长预取。片上 DMA 引擎以窄位宽轻量从接口（如 `AXI4-Lite`）接收处理器配置，以宽位宽全功能主接口（`AXI4` 独立读写五通道）并发拍发多笔未决突发请求填满带宽延迟积。突发切分器按最大拍数与 `AXI` 禁止跨越 `4 KiB` 从设备译码边界的规则自动拆分长传输；内部弹性 SRAM FIFO 吸收读写两侧速率差与反压，并配合暂存器与字节桶形移位器将源目偏移不一致的字节流错位拼接对齐，在首尾拍辅以字节写选通掩码 `WSTRB` 实现无损写入。二维步长 DMA 利用嵌套的 X/Y 硬件计数器在每传完一行 `x_bytes` 后自动跳增 `src_stride`，将主存大张量中的矩形子块紧凑搬入片上暂存器乒乓双缓冲，实现访存延迟与张量核计算的并行重叠隐藏。

## 参考来源

- John L. Hennessy, David A. Patterson，《Computer Architecture, A Quantitative Approach》（第 6 版，中译本《计算机体系结构，量化研究方法》），Morgan Kaufmann 出版，2017 年（存储层次、总线互连、DMA 吞吐建模与缓存一致性协同经典教材）。
- David A. Patterson, John L. Hennessy，《Computer Organization and Design, RISC-V Edition》（第 2 版），Morgan Kaufmann 出版，2020 年（编程输入输出、中断驱动 I/O、DMA 周期窃取与虚拟内存物理页交互基础讲授）。
- Linux Kernel Documentation，《Dynamic DMA Mapping Guide》（`Documentation/core-api/dma-api.rst` 与 `dma-api-howto.rst`）及 Jonathan Corbet, Alessandro Rubini, Greg Kroah-Hartman，《Linux Device Drivers》（第 3 版），O'Reilly 出版（流式 DMA 刷缓存同步、一致性缓冲、分散聚集列表与反弹缓冲区工业级规范）。
- NVM Express Workgroup，《NVM Express Base Specification》（2.0 版，提交队列与完成队列双环形缓冲、门铃批处理及相位翻转位 Phase Tag 标准定义）；Arm Limited，《AMBA AXI and ACE Protocol Specification》与《Arm System Memory Management Unit Architecture Specification（SMMUv3）》（`4 KiB` 突发边界、写选通掩码及片上 IOMMU 地址翻译规范）。
- Muli Ben-Yehuda, Jimi Xenidis, Michal Ostrowski, Karl Rister, Alexis Bruemmer, Leendert van Doorn，《The Price of Safety, Evaluating IOMMU Performance》，发表于《Ottawa Linux Symposium（OLS）》，2007 年；Alex Markuze 等，《True IOMMU Protection from DMA Attacks, When Copy is Faster than Zero Copy》，发表于《ASPLOS》，2016 年。
