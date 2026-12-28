# 总线与系统互连

在前两小节介绍的编程输入输出与中断体系（第 3.5.1 节）以及直接内存访问引擎（第 3.5.2 节）中，中央处理器（central processing unit，简称 CPU）主机、显示控制器、高速网卡与张量加速器均具备了主动读写主存与外设寄存器的硬件机制。这些异构主从模块唯有依托底层导线、时序握手与包交换链路才能真正交接地址、数据与响应信号。从系统级芯片（system on chip，简称 SoC）内部纳秒级响应的片上总线与交叉矩阵，延伸至印刷电路板（printed circuit board，简称 PCB）上跨越十余厘米的高速串行通道与多卡直连网，系统互连（system interconnect）构成了计算机硬件的数据动脉。多主核心与高速外设如何在导线偏斜、存储延迟与共享争用约束下实现无死锁反压、高并发流水与硬实时服务质量保障，正是本小节探讨的核心问题。

为明晰阐述边界，本小节预先确立三点约定。第一，本小节聚焦连接若干至十余个端口的共享总线、片上分层交叉开关及芯片间点对点高速串行协议；面向数十至数百核的多跳分组路由网络将在第 3.5.4 节展开，跨机柜网络与远程直接内存访问则归属第 4.2 节与第 8.2 节。第二，主动拍发读写地址请求的端口统称“主设备”（master 或 manager），被动译码地址并返回响应的存储体或外设控制器统称“从设备”（slave 或 subordinate）。第三，配套仓库 `code/bus_interconnect.py` 为剥离模拟电气参数、精确刻画周期级仲裁、双向握手切片、乱序标识、体冲突与包协议吞吐的教学示意模型。全节按四步脉络递进展开，整体逻辑结构如下图所示。

![本小节的逻辑结构导图。围绕多主核心与高速外设如何在导线偏斜、存储延迟与共享争用约束下实现高并发无死锁互连这一核心问题，依次剖析共享总线多主仲裁与分离事务流水、双向有效就绪防死锁握手与 AMBA AXI4 五通道架构、全连接交叉开关多体存储冲突与片上令牌桶服务质量，以及 PCIe 三层串行包协议栈与 CXL 及 NVLink 芯片间互连。](fig/roadmap.svg){width=94%}

第一部分将拆解地址、数据与控制信号的复用与分离取舍，推导同步总线受制于传播延迟与时钟偏斜的频率上限，对比固定优先级、轮询与赤字轮询多主仲裁，并定量揭示分离事务总线相对于原子锁总线的吞吐跃升。

第二部分将剖析双向 `VALID`/`READY` 握手协议与防组合死锁铁律，拆解切断双向长布线组合路径的双槽寄存器切片微结构，并系统阐述高级可扩展接口（AXI4）的五通道全双工分离、突发寻址与事务标识符乱序交织机制。

第三部分将分析 $N \times M$ 全连接交叉开关的并发度与平方级面积代价，核算多体交叉存储的体冲突率及异或哈希消冲突方法，并介绍现代 SoC 高低速分层桥接矩阵与基于令牌桶限流的硬件服务质量（QoS）调控。

第四部分将阐明板级高频互连从宽并行总线转向嵌入式时钟恢复串行差分通道的物理根源，拆解 PCIe 树形拓扑、三层包协议栈与信用流控窗口，最后介绍复用 PCIe 物理层的缓存一致性互连（CXL）及多卡高带宽直连网络（NVLink 与 NVSwitch）。

读完本小节，读者应当能够解释同步总线频率上限、赤字轮询仲裁及分离事务流水原理；能够复述双向 `VALID`/`READY` 防组合死锁铁律，推演双槽寄存器切片反压过程与 AXI4 同标识保序、异标识乱序规则；能够核算多体存储冲突率，说明分层总线与令牌桶 QoS 如何兼顾高吞吐与硬实时低延迟；能够阐明串行链路克服多线偏斜的机理，并定量计算 PCIe 帧开销与信用流控限制下的有效带宽（正文末尾附有简明参考解答，供学完对照自检）。

## 总线基础、多主仲裁与分离事务演进

早期连接处理器、主存与外设最经济的拓扑是共享总线（shared bus），所有模块分时复用同一组公共导线，将两两直连的平方级线束收敛为单一通道。物理总线由三组信号构成，第一组是主设备驱动目标物理地址供各从设备译码选通的地址线（address lines），第二组是双向传输有效载荷且位宽决定单拍字节数的数据线（data lines），第三组是传递读写方向、字节掩码、突发长度与握手状态的控制线（control lines）。在引脚受限的板级封装（如传统外设组件互连标准 Peripheral Component Interconnect，简称 PCI）中，常把地址与数据合并到同一组引脚时分复用，首拍广播地址、次拍起收发数据，虽省去近半焊盘却牺牲了单拍效率与地址预发流水；芯片内部金属布线充裕，因而现代片上高性能总线普遍采用地址线与数据线物理分离的独立通道。

按时序协同机制划分，同步总线（synchronous bus）以全局公共时钟上升沿对齐采样，状态机极简，但时钟周期必须满足 $T_{\text{clk}} > t_{\text{clk-q}} + t_{\text{prop}} + t_{\text{setup}} + t_{\text{skew}}$，即严格大于发送端寄存器输出延迟、导线最长传播延迟、接收端建立时间与时钟偏斜之和。电路板铜线每厘米传播约需 `65` 至 `70 ps`，`25 cm` 多负载总线叠加容性充放电与走线偏斜后极难逾越 `133` 至 `400 MHz` 瓶颈，长距离片上同步线也须分段插入流水线寄存器；异步总线（asynchronous bus）省去公共时钟，改凭请求与应答边沿互锁握手兼容异构慢速外设，但往返确认与跨时钟域同步开销限制了峰值吞吐。

当多核 CPU、显示 DMA 与网卡 DMA 竞争同一共享总线时，同一拍仅允许唯一主设备驱动信号线，裁决归属的总线仲裁器（bus arbiter）通过各端口独立的请求线 `REQ` 与授权线 `GNT` 运作，如下图所示。

![共享总线信号组织、多主仲裁器及原子锁总线对比分离事务总线时间轴图。左栏展示多主设备经请求与授权线向仲裁器竞争三组共享总线并访问主存与外设从口；右栏对比单笔事务独占全程空等主存延迟的原子锁总线，以及将地址请求与数据响应彻底解耦、允许多笔事务交叠流水的分离事务总线。](fig/bus_arb_split.svg){width=94%}

硬件仲裁器主要采用三类策略。固定优先级仲裁（fixed-priority）赋予硬实时主设备最高静态等级以确保极低响应延迟，但在高优流量密集时会令低优先级端口长期饥饿（starvation）。轮询仲裁（round-robin）在每次授权后将最高优先级游标顺移至下一端口，根除饥饿并确保有界等待，却无法按需调配异构带宽比例。针对各主设备突发拍数长短不一且需按权重分配带宽的场景，现代总线与多通道 DMA 广泛采用权重轮询或赤字轮询（deficit round-robin，简称 DRR）[^shreedhar-1996]。仲裁器为端口 $i$ 维护赤字计数器 `deficit[i]`，每轮游标扫过非空队列时注入配额 `quantum[i]`，仅当队首突发拍数不超过累计赤字时才放行并扣减拍数，余额跨轮留存，队列排空则立即清零防囤积特权。配套代码 `code/bus_interconnect.py` 中的 `simulate_drr_arbiter` 实现了该机制。

[^shreedhar-1996]: M. Shreedhar 与 George Varghese 于 1996 年在《IEEE/ACM Transactions on Networking》发表《Efficient Fair Queuing Using Deficit Round-Robin》，提出以 $O(1)$ 硬件开销对变长突发精确实现按权重公平调度的赤字轮询算法。

```python
def simulate_drr_arbiter(queues, quantums, steps):
    """按赤字轮询（DRR）策略调度多主设备请求队列，返回每次获胜的主设备编号与突发拍数序列。"""
    n = len(queues)
    pending = [list(q) for q in queues]
    deficits = [0] * n
    cursor = 0
    schedule = []
    for _ in range(steps):
        if not any(pending):
            break
        for _ in range(n):
            idx = cursor
            cursor = (cursor + 1) % n
            if not pending[idx]:
                deficits[idx] = 0
                continue
            deficits[idx] += quantums[idx]
            if pending[idx][0] <= deficits[idx]:
                beats = pending[idx].pop(0)
                deficits[idx] -= beats
                if not pending[idx]:
                    deficits[idx] = 0
                schedule.append((idx, beats))
                break
    return schedule
```

在 `code/test.py` 验证中，三个主设备的每轮配额设为 `[8, 4, 4]`（目标带宽权重比 `2` 比 `1` 比 `1`），待发请求突发队列分别为 `[[8, 8], [4, 4, 4], [12]]`。首轮游标依次向 `0` 号与 `1` 号注入 `8` 拍和 `4` 拍配额并立即放行其队首突发；当游标扫至队首为 `12` 拍长突发的 `2` 号主设备时，当轮攒得的 `4` 拍赤字尚不足以支付整包开销，硬件自动跳过并将这 `4` 拍余额留存至下轮。直至第三轮 `2` 号累计凑满 `12` 拍赤字后，才一次性完整发出该长突发，最终三方累计获权拍数精确收敛于 `16`、`12` 与 `12` 拍，既防止了长突发霸占总线阻塞短包，又严格兑现了长期带宽配比。

面对访问延迟数十拍的片外 DRAM（第 3.4 节），传统原子锁总线（atomic bus）将发地址、等主存取数与传数据捆绑为不可分割的独占周期——设地址 `1` 拍、主存延迟 `20` 拍、数据突发 `4` 拍，单笔事务锁死总线 `25` 拍而其中 `20` 拍总线上毫无有效信号跳变，其他亟待访问独立存储体或片上寄存器的主设备只能干等。分离事务总线（split-transaction bus）将请求阶段与响应阶段彻底解耦并为每笔在途请求打上源主设备标识，主设备 `M0` 拍出 `1` 拍地址 `A0` 后即刻释放请求通道，下一拍仲裁器便授权 `M1` 紧接着向另一存储体拍出 `A1`；待 `20` 拍寻址延迟过后，多体主存备妥的数据突发 `D0`、`D1`、`D2` 在独立的数据响应通道上背靠背紧密回传，如 `compare_atomic_vs_split_bus` 所示。

```python
def compare_atomic_vs_split_bus(num_txns, addr_cycles=1, mem_latency=20, data_beats=4):
    """对比原子锁总线与地址数据解耦分离事务总线的总耗时周期、数据总线利用率及吞吐加速比。"""
    atomic_cycles = num_txns * (addr_cycles + mem_latency + data_beats)
    req_done, resp_free = 0, 0
    for _ in range(num_txns):
        req_done += addr_cycles
        resp_free = max(resp_free, req_done + mem_latency) + data_beats
    total_data = num_txns * data_beats
    return {
        "atomic_cycles": atomic_cycles, "split_cycles": resp_free,
        "atomic_util": round(total_data / atomic_cycles, 4),
        "split_util": round(total_data / resp_free, 4),
        "speedup": round(atomic_cycles / resp_free, 2),
    }
```

如 `code/test.py` 验证，`8` 笔读事务在原子锁总线上耗费 `200` 拍，数据利用率仅 `16.0%`；分离事务流水将其压缩至 `53` 拍（提速 `3.77` 倍，利用率 `60.38%`），`64` 笔深流水下利用率更升至 `92.42%`。

## 双向握手机制与 AMBA AXI4 协议架构

为在片上模块间建立局部自治的无损弹性流控，ARM 高级微控制器总线架构（Advanced Microcontroller Bus Architecture，简称 AMBA）及 RISC-V 片上生态均以双向 `VALID`/`READY` 同步握手为基石，如下图所示。

![双向 VALID 与 READY 防死锁握手、双槽寄存器切片及 AMBA AXI4 五通道架构图。左栏上半部展示源端驱动有效信号、宿端驱动就绪信号的成拍条件与防组合死锁铁律，下半部展示切断双向组合长线的双槽防滑寄存器切片结构；右栏展示 AXI4 五条独立全双工通道、突发传输以及同标识保序、异标识乱序返回规则。](fig/axi_handshake_channels.svg){width=94%}

在单向通道上，发送源端驱动 `VALID` 指示数据有效，接收宿端驱动 `READY` 指示缓冲区可收（拉低即施加反压），仅当时钟上升沿采样到 `VALID` 与 `READY` 同时为高时成交一拍（beat），先后拉高或同拍拉高均合法。为防止发送端等待 `READY == 1` 才组合逻辑拉高 `VALID`、同时接收端又等待 `VALID == 1` 才组合逻辑拉高 `READY` 导致纯组合环路或互等死锁，协议确立两条防死锁铁律——第一，源端 `VALID` 严禁在组合逻辑上依赖对端 `READY`（宿端 `READY` 则允许依赖 `VALID`）；第二，源端 `VALID` 一旦拉高，在上升沿完成握手前绝不可撤回且随路载荷必须保持稳定。

在吉赫兹高频长布线物理实现中，若仅给前向信号打拍，反向 `READY` 仍会沿多级逻辑组合逆流成为时序瓶颈。插入双槽寄存器切片（register slice，又称防滑缓冲器 skid buffer）即可同时切断双向组合长线——下游 `m_valid`/`m_data` 由主输出槽 `pipe_reg` 直驱，上游 `s_ready` 由防滑备用槽空闲标志 `not skid_valid` 直驱。下游畅通时数据每拍经 `pipe_reg` 零气泡直通；下游骤拉低 `m_ready` 当拍，`pipe_reg` 原地保持未成交拍，而上游因看到上拍 `s_ready == 1` 发出的在途拍恰好滑入 `skid_reg` 暂存并令次拍 `s_ready` 变低，实现零丢拍无损反压，如 `AxiSkidBuffer` 所示。

```python
class AxiSkidBuffer:
    """切断前向 VALID 与反向 READY 组合路径的双槽寄存器切片（Skid Buffer）周期级状态机。"""

    def __init__(self):
        self.pipe_valid = False
        self.pipe_data = None
        self.skid_valid = False
        self.skid_data = None

    def outputs(self):
        """纯寄存器驱动当前拍对外握手信号，s_ready 绝不在组合逻辑上依赖下游 m_ready。"""
        s_ready = not self.skid_valid
        return s_ready, self.pipe_valid, self.pipe_data

    def step(self, s_valid, s_data, m_ready):
        """在时钟上升沿采样两端握手信号，推进主寄存器与防滑暂存槽状态并返回本拍输出。"""
        s_ready, m_valid, m_data = self.outputs()
        in_fire, out_fire = bool(s_valid) and s_ready, m_valid and bool(m_ready)
        if out_fire or not self.pipe_valid:
            if self.skid_valid:
                self.pipe_valid, self.pipe_data = True, self.skid_data
                self.skid_valid, self.skid_data = False, None
            else:
                self.pipe_valid, self.pipe_data = (True, s_data) if in_fire else (False, None)
        elif in_fire:
            self.skid_valid, self.skid_data = True, s_data
        return s_ready, m_valid, m_data
```

建立在双向握手之上，高级可扩展接口第四代协议（Advanced eXtensible Interface 4，简称 AXI4）设立五条各自拥有独立 `VALID`/`READY` 握手对的单向通道，实现全双工读写分离——读通路含主发从收的读地址 `AR` 与从发主收、随每拍数据捎带状态码 `RRESP` 的读数据 `R`；写通路含主发从收的写地址 `AW`、附带逐字节写使能选通掩码 `WSTRB` 与突发末拍标志 `WLAST` 的写数据 `W`，以及从发主收的独立写响应 `B`（因写地址与写数据均顺向流往从口，主设备须凭逆向回传的一拍 `BRESP` 确认整笔写突发已安全落盘或检出地址越界错误，且协议允许写数据先于写地址发入互连缓冲）。为摊薄每笔事务的地址仲裁开销，主设备仅在 `AR` 或 `AW` 通道发一次首地址、突发拍数 `AxLEN`（`1` 至 `256` 拍）与单拍字宽 `AxSIZE`，从设备便在内部自动推算后续各拍地址（如第 3.5.2 节所述，单笔突发严禁跨越 `4 KiB` 从口译码页边界）。三种突发寻址模式各司其职，固定地址 `FIXED` 每拍反复读写同一物理端口，专供搬移外设硬件 FIFO；递增地址 `INCR` 每拍顺延一个字宽，服务于连续内存块 DMA；回绕地址 `WRAP` 则专供处理器第 3.3 节“关键字优先”（critical-word-first）缓存行填充——例如 `64 B` 缓存行在偏移 `48 B` 处发生加载缺失，核心直接以 `base + 48` 为首地址拍发 `4` 拍 `16 B` 的 `WRAP` 突发，首拍即取回急需关键字唤醒停顿流水线，后三拍自动回绕至行首补齐 `0..47 B`。

单纯将请求与响应分离若仍强迫所有读数据严格按地址发出次序返回，一旦队首请求遭遇需预充电加行激活的慢速 DRAM 行冲突，排在其后已命中片上高速 SRAM 或活跃 DRAM 行的快请求也会被堵在出口形成队头阻塞（head-of-line blocking）。AXI4 为此引入事务标识符 `AxID`（读通道 `ARID`/`RID`，写通道 `AWID`/`BID`），确立了“同标识严格保序、异标识自由乱序”的并发契约——相同 `AxID` 的多笔事务严格按请求先后返回以维护单线程因果内存序并省去主端重排电路；不同 `AxID` 的事务（来自不同主核或同一超标量核内独立的缓存缺失状态寄存器 MSHR）则无顺序束缚，先就绪的响应拍可随时超车在 `R` 或 `B` 通道交织回传。配套代码 `simulate_axi_ooo_reads` 验证了第 `1` 拍发出的异标识快命中请求 `hit_B0`（`ARID = 1`，第 `7` 拍完成）越过第 `0` 拍发出的慢缺失请求 `miss_A0`（`ARID = 0`，第 `26` 拍完成）先行回传、而同属 `ARID = 0` 的后续快请求 `hit_A1` 严格保序排在第 `28` 拍完成的时序。此外，面向无需突发与乱序的外设配置及纯流式管道，AMBA 还裁剪出固定单拍 `32`/`64` 位极简映射 MMIO 控制寄存器的 `AXI4-Lite`，以及彻底省去地址与响应通道、仅凭 `TLAST` 界定帧尾单向高速喷射样本或像素流的 `AXI4-Stream`。

```python
def simulate_axi_ooo_reads(requests, data_beats=2):
    """模拟 AXI4 读通道同 ARID 严格保序、异 ARID 乱序交织完成以消除慢速访问队头阻塞的时序。"""
    last_id_ready, candidates = {}, []
    for seq, (issue_cyc, arid, tag, mem_lat) in enumerate(requests):
        ordered_ready = max(issue_cyc + mem_lat, last_id_ready.get(arid, 0))
        last_id_ready[arid] = ordered_ready
        candidates.append((ordered_ready, seq, arid, tag))
    r_bus_free, completions = 0, []
    for ready_cyc, _, arid, tag in sorted(candidates):
        r_bus_free = max(r_bus_free, ready_cyc) + data_beats
        completions.append((tag, arid, r_bus_free))
    return completions
```

## 交叉开关、多体存储互连与片上服务质量

单一共享通道每拍至多传输一拍数据，要在空间维度倍增并发带宽，片上互连由共享总线演进为 $N \times M$ 全连接交叉开关（crossbar switch），如下图所示。

![全连接交叉开关与多体交叉存储体冲突及现代 SoC 分层互连与令牌桶服务质量架构图。左栏展示 N 乘 M 交叉矩阵无阻塞并发连接不同存储体、同体争用引发的体冲突仲裁以及异或哈希地址打散机制；右栏展示高速主干互连经降频桥接器挂载低速 APB 外设的分层组织，以及令牌桶限流配合高优直通保护硬实时主设备的硬件服务质量调控。](fig/crossbar_soc_qos.svg){width=94%}

交叉开关为 $M$ 个从口各配一套独立的 $N$ 选 $1$ 多路复用器与局部仲裁器（共 $N \cdot M$ 个交叉点），凡目标从口互异的请求均可全速并行无阻塞传输，理论峰值带宽提升至 $\min(N, M)$ 倍。但交叉多路器面积与数百位宽端口的全局交叉布线按 $O(N \cdot M)$ 平方膨胀，故平面交叉开关常限于 $4 \times 4$ 至 $16 \times 16$ 规模，更大规模多核阵列则需转向第 3.5.4 节的多跳片上网络。

交叉开关连接多体交叉存储（multi-banked interleaved memory，涵盖多体共享末级缓存 SRAM 阵列与多通道多体 DRAM 控制器）时，为避免连续数组集中压垮单一端口，硬件普遍按低位缓存行交叉寻址 `(addr >> 6) % M` 将相邻 `64 B` 缓存行依次轮转映射至 `M` 个独立存储体。一旦多个主口在同一拍请求的地址落入同一存储体编号（如前图左栏 `M2` 与 `M3` 同拍访问 `B3`），从口局部仲裁器每拍仅能授予其一，落败端口被拉低 `READY` 原地停顿排队，形成体冲突（bank conflict）。若 $N$ 个主口每拍独立均匀随机访问 $M$ 个存储体，任一存储体被命中的概率为 $1 - (1 - 1/M)^N$，系统每拍平均并发吞吐为 $M \cdot [1 - (1 - 1/M)^N]$（如 $N = 4, M = 8$ 时达 `3.31` 拍/周期）。然而在矩阵列读取或图像转置等按 `2` 的整数次幂固定步长跨步访存场景下（例如矩阵行宽 `512 B` 恰整除 $8 \times 64\ \text{B}$），四路并发列地址的低位体号将 `100%` 撞在同一存储体上，令 `8` 体交叉矩阵退化为每拍仅过 `1` 笔的单线串行队列，体冲突率高达 `75%`！高性能存储控制器与 GPU 片上共享内存为此引入“异或地址哈希”（XOR bank hashing），将代表列偏移的低位行号与代表矩阵行索引的高位地址段按位异或 `((line_idx ^ (line_idx >> 3)) % 8)` 生成目标存储体号，在不破坏连续顺序扫描零冲突特性的前提下，把 `2` 的幂跨步访问均匀打散到各存储体并恢复 `4.0` 拍/周期的满并发，如 `eval_crossbar_bank_conflict` 所示。

```python
def eval_crossbar_bank_conflict(addr_batches, num_banks=8, line_shift=6, xor_hash=False):
    """核算交叉开关访问多体交叉存储的每拍并发授予数与体冲突率，对比取模交错与异或哈希映射。"""
    total_reqs, granted_reqs = 0, 0
    for addrs in addr_batches:
        hit_banks = set()
        for addr in addrs:
            line_idx = addr >> line_shift
            bank = ((line_idx ^ (line_idx >> 3)) % num_banks) if xor_hash else (line_idx % num_banks)
            hit_banks.add(bank)
        total_reqs += len(addrs)
        granted_reqs += len(hit_banks)
    conflict_rate = (total_reqs - granted_reqs) / total_reqs if total_reqs else 0.0
    avg_concurrency = granted_reqs / len(addr_batches) if addr_batches else 0.0
    return round(avg_concurrency, 3), round(conflict_rate, 4)
```

在集成上百模块的 SoC 中，倘若把每秒仅收发数千字节的串口（UART）、通用引脚（GPIO）与定时器（第 3.5.1 节）也直接挂上运行在 `2 GHz`、`256` 位宽的主干交叉开关，每个慢速小外设都将背负庞大的五通道突发乱序门电路，并显著增大主干金属布线负载与静态漏电。因此，现代片上总线普遍采用高低速分层互连矩阵。高速主干层以支持硬件缓存一致性的互连（如 ARM 一致性枢纽接口 CHI 或 RISC-V TileLink Cached）与宽位宽 AXI4 交叉网连接多核 CPU 簇、张量加速器与多通道 DRAM 控制器；低速外设层则采用极简 `32` 位高级外设总线（Advanced Peripheral Bus，简称 APB）——APB 不设突发、不设多笔流水与乱序标识，仅靠“建立拍（Setup Phase，驱动地址与读写选通）加使能访问拍（Access Phase，拉高 `PENABLE` 完成单字读写）”两周期状态机运行在百兆赫兹低频时钟域，接口电路开销不足全功能 AXI4 的十分之一。两层之间通过一颗“AXI 转 APB 降频桥接器”相连，桥接器作为高速矩阵上的单一从口认领整片外设 MMIO 地址段，在内部完成跨时钟域同步、位宽收敛与单拍读写协议转换。

当低延迟敏感的 CPU 缓存缺失、受微秒级截止期约束的显示扫描硬实时流与贪婪倾泻请求的后台张量引擎（NPU）共享 DRAM 控制器时，若无节制放行后台洪峰，主存调度队列将被 NPU 塞满并导致显示欠载花屏。硬件服务质量（Quality of Service，简称 QoS）体系为此结合 `AxQOS` 优先级标签与入口令牌桶限流器（token bucket）——令牌桶按速率 $r$ 注牌并以桶深 $B_{\text{max}}$ 封顶后台最大突发洪峰，后台主控须耗牌方可发请求，为高 `AxQOS` 的硬实时流留出抢占直通槽位（显示控制器还可在行缓冲逼近低水位时动态抬升紧急度）。`simulate_soc_qos` 验证了该机制将硬实时最大等待压制在 `2` 拍以内且兼顾后台带宽利用的效果。

```python
def simulate_soc_qos(total_cycles, rt_arrivals, bulk_rate=0.4, bucket_max=4.0, service_cycles=3):
    """模拟令牌桶限流配合实时高优抢占的片上服务质量调控，统计实时主设备最大排队等待周期。"""
    rt_set = set(rt_arrivals)
    rt_queue = []
    tokens = bucket_max
    port_busy = 0
    max_rt_wait = 0
    rt_served, bulk_served = 0, 0
    for cyc in range(total_cycles):
        if cyc in rt_set:
            rt_queue.append(cyc)
        tokens = min(bucket_max, tokens + bulk_rate)
        if port_busy > 0:
            port_busy -= 1
        if port_busy == 0:
            if rt_queue:
                arr = rt_queue.pop(0)
                max_rt_wait = max(max_rt_wait, cyc - arr)
                port_busy = service_cycles
                rt_served += 1
            elif tokens >= 1.0:
                tokens -= 1.0
                port_busy = service_cycles
                bulk_served += 1
    return max_rt_wait, rt_served, bulk_served
```

## PCIe 协议栈与现代芯片间高速互连

当互连跨出硅片延伸至十余厘米主板走线时，宽并行总线在数吉赫兹高频下因电路板走线长度微差与串扰产生上百皮秒的通道间偏斜（lane-to-lane skew），直接超过了单比特采样窗口（如 `5 GT/s` 仅 `200 ps`）。因此，现代板级与芯片间互连全面转向基于串行器/解串器（Serializer/Deserializer，简称 SerDes）的点对点差分串行链路，核心标准即高速串行计算机扩展总线标准（PCIe）。SerDes 一方面以紧耦合低压差分对抵消共模电磁噪声，另一方面取消独立时钟线，借线路编码嵌入高频电平跳变，由接收端逐通道独立的锁相环时钟数据恢复（Clock and Data Recovery，简称 CDR）实时提取随路采样时钟，再在数字弹性缓冲中对齐多通道包边界，支持将 `1` 至 `16` 条全双工通道聚合为 `x1` 至 `x16` 宽链路。代表性代际与芯片间互连参数如下表所示。

| 互连代际与规范 | 单通道信号速率 | 物理线路编码机制 | 单向 `x1` 编码后带宽 | 单向 `x16` 编码后总带宽 | 典型应用场景与架构定位 |
|---|---|---|---|---|---|
| `PCIe 3.0` | `8.0 GT/s` | `128b/130b`（开销 `1.54%`） | `0.985 GB/s` | `15.75 GB/s` | 通用外设与主流固态盘 |
| `PCIe 4.0` | `16.0 GT/s` | `128b/130b`（开销 `1.54%`） | `1.969 GB/s` | `31.51 GB/s` | 高速 `NVMe` 闪存与桌面显卡 |
| `PCIe 5.0` | `32.0 GT/s` | `128b/130b`（开销 `1.54%`） | `3.938 GB/s` | `63.02 GB/s` | 数据中心网卡、推理卡与 `CXL 2.0` |
| `PCIe 6.0` | `64.0 GT/s`（`PAM4`） | `256 B` `FLIT`（带前向纠错） | `7.56 GB/s`（净流控单元） | `121.0 GB/s` | `800G` 网卡与 `CXL 3.0` 内存池 |
| `NVLink 4 / 5` | `100` 至 `200 Gb/s` 每对 | 高阶 `PAM4` 差分串行组 | 单链双向 `50` 至 `100 GB/s` | 整卡双向 `900 GB/s` 至 `1.8 TB/s` | 多 GPU 显存直连与 `NVSwitch` 交换 |

如下图所示，PCIe 拓扑呈点对点树形结构（同时向后兼容传统 PCI 配置空间枚举），树根是集成在处理器内部、统辖主桥与 `IOMMU`（第 3.5.2 节）的根复合体（Root Complex），中间可经 PCIe 交换开关（Switch）按地址或设备 ID 硬件路由扇出，叶节点为 GPU、NVMe 与网卡等端点（Endpoint）。

![PCIe 点对点树形拓扑、三层包协议栈与信用流控及 CXL 与 NVLink 芯片间互连架构图。左栏展示由根复合体、交换开关与各宽度端点构成的树形拓扑，以及自顶向下由事务层分组与信用流控、数据链路层循环冗余校验重传、物理层差分串行时钟恢复组成的三层协议栈；右栏对比复用 PCIe 物理层的 CXL 三路缓存一致性与内存池子协议，以及突破树形瓶颈的 NVLink 与 NVSwitch 多卡全对全高带宽直连网络。](fig/pcie_chip_interconnect.svg){width=94%}

硬件协议栈自底向上分为三层。最底层物理层负责将单个报文连续字节按条带化（byte striping）轮流分发至 `Lane 0..15` 并行收发，配合扰码与线路编码保障高频跳变密度——`PCIe 3.0` 至 `5.0` 采用每 `128` 比特载荷加 `2` 比特同步头的 `128b/130b` 编码，把早期 `PCIe 1.0/2.0` 中 `8b/10b` 编码高达 `20%` 的损耗骤压至 `1.54%`，令 `PCIe 5.0`（`32.0 GT/s`）单向 `x16` 链路达到 $32.0 \times \frac{128}{130} \times 16 / 8 \approx 63.02\ \text{GB/s}$（`PCIe 6.0` 更借四电平脉冲幅度调制 `PAM4` 与固定 `256 B` 流控单元 `FLIT` 前向纠错翻倍至超百吉字节每秒）。中间数据链路层为每帧上层报文冠以 `12` 位递增序列号、追加 `32` 位链路循环冗余校验码 `LCRC` 并将副本留存片上重传缓冲（Replay Buffer）；对端核验无误则回传短帧 `ACK` 数据链路层分组释放缓冲，一旦检出串行误码或丢帧则回传 `NAK` 触发发送端硬件自动回滚重传，对上层屏蔽一切物理误码。最顶层事务层组装与解析事务层分组（TLP，含 `12` 至 `16 B` 包头及最高 `4096 B` 数据净荷，常见协商上限为 `256 B` 或 `512 B`），将操作划分为两类——内存写与 MSI-X 中断门铃写属于“投递事务”（Posted），采用发后即忘单向流水，无需目的端回传任何事务层确认包；内存读与配置空间访问则属于“非投递事务”（Non-Posted），请求方发出仅含地址、长度与唯一未决标签（Tag）的读请求 TLP 后，须等待目的端取妥数据并沿反方向回传携带相同 Tag 的带数据完成分组（`CplD`）。同时，事务层为投递（`P`）、非投递（`NP`）与完成（`Cpl`）设立三套物理隔离的虚拟缓冲池（防止完成包被写洪峰堵死引发协议死锁），实施基于信用的流控（credit-based flow control）——接收端持续向对端通告各池空闲包头与数据槽信用额度，发送端每发一包扣减本地信用，额度不足即在源头暂缓，从根源上实现零溢出无损传输。`calc_pcie_tlp_bandwidth` 定量核算了帧封装开销与 `CplD` 信用窗口对有效吞吐的制约。

```python
def calc_pcie_tlp_bandwidth(
    gt_per_s=32.0, lanes=16, encoding=(128, 130),
    payload_bytes=256, overhead_bytes=22, cpld_credits_bytes=None, rtt_ns=250.0,
):
    """核算 PCIe 物理层编码后带宽、事务层 TLP 净荷有效带宽及信用流控窗口限制下的非投递读吞吐。"""
    raw_gb_s = gt_per_s * (encoding[0] / encoding[1]) * lanes / 8.0
    posted_gb_s = raw_gb_s * (payload_bytes / (payload_bytes + overhead_bytes))
    eff_gb_s = (
        posted_gb_s if cpld_credits_bytes is None else min(posted_gb_s, cpld_credits_bytes / rtt_ns)
    )
    return round(raw_gb_s, 2), round(posted_gb_s, 2), round(eff_gb_s, 2)
```

在 `PCIe 5.0 x16`（`63.02 GB/s`）上计入每包 `22 B` 帧头校验开销后，`8 B` 细粒度写的有效带宽仅 `16.80 GB/s`，而 `256 B` DMA 投递写跃升至 `58.03 GB/s`；对往返延迟 `250 ns` 的非投递读，若发起端 `CplD` 接收信用仅配 `4 KiB`，吞吐将被带宽延迟积锁死在 `16.38 GB/s`，扩充至 `16 KiB` 以上方能跑满 `58.03 GB/s`。

面向异构计算与大模型系统，芯片间互连进一步沿“低延迟缓存一致性共享”与“多加速器超宽直连交换”两个维度突破。第一条路线是直接建立在 `PCIe 5.0/6.0` 物理电气层与标准插槽之上的计算快速链接（Compute Express Link，简称 CXL）[^sharma-cxl]。传统 PCIe 缺乏双向硬件缓存一致性，CPU 与加速器共享细粒度指针结构时不得不付出微秒级软件队列同步与刷缓存代价；CXL 在同组 SerDes 引脚上动态复合三路子协议，其中 `CXL.io` 完整兼容 PCIe 配置枚举、中断与传统块 DMA，`CXL.cache` 允许智能网卡或专用加速器以 `64 B` 缓存行为粒度按需一致性窥探主机缓存，而 `CXL.mem` 则允许主机 CPU 直接凭常规 `load`/`store` 指令以百纳秒级低延迟透明读写扩展卡上的大容量 DRAM 内存池，突破单颗处理器封装的内存通道引脚上限。第二条路线是服务于大模型张量并行与全规约（All-Reduce）集合通信（第 5 章与第 8 章）的多卡高带宽直连网络，典型工业代表为 `NVLink` 与 `NVSwitch`（以及开放标准 `UALink`）。若节点内 `8` 颗或机柜内 `72` 颗算力达数千 TFLOPS 的 GPU 仅靠各自的 `PCIe 5.0 x16` 插槽经根复合体迂回互通，单向不足 `60 GB/s` 的树形收敛带宽将令计算阵列长期停顿于通信等待；通过芯片四周数十对专属高速 SerDes 汇聚至多颗全对全无阻塞交叉交换芯片 `NVSwitch`，单颗 GPU 可获得双向 `900 GB/s`（第四代）至 `1.8 TB/s`（第五代）的显存语义直连与硬件网内规约吞吐。而大规模多跳交换拓扑、无死锁路由算法与虫孔虚拟通道流控，正是下一小节（第 3.5.4 节“互连网络与片上网络”）即将系统展开的主题。

[^sharma-cxl]: Debendra Das Sharma 等人在《ACM Computing Surveys》（2024 年）发表的《An Introduction to the Compute Express Link (CXL) Interconnect》系统综述了 CXL 复用 PCIe SerDes 物理层实现低延迟缓存一致性与内存池化的架构演进。

## 本节核心问题参考解答

关于同步总线频率上限、赤字轮询仲裁与分离事务流水原理。同步总线时钟周期须大于寄存器输出延迟、导线传播延迟、建立时间与时钟偏斜之和，电路板多负载电容与走线偏斜将宽并行同步总线限制在数百兆赫兹内。多主争用下，固定优先级易致低优饥饿，普通轮询忽略突发拍数与带宽权重，赤字轮询（DRR）每轮注入拍数配额并跨轮留存余额，实现无饥饿且精确按权重分配带宽。分离事务总线将地址请求与数据响应解耦，发完地址立即释放通道供后续请求连续流水压入，隐藏数十拍 DRAM 寻址延迟并将稳态数据利用率推升至 `90%` 以上。

关于双向 `VALID`/`READY` 防死锁铁律、双槽寄存器切片与 AXI4 乱序标识规则。通道仅在上升沿采样到 `VALID` 与 `READY` 同高时成拍；为防双向组合环路与互等死锁，源端 `VALID` 严禁在组合逻辑上依赖对端 `READY`，且拉高后须携载荷保持稳定直至握手完成。双槽寄存器切片以主槽 `pipe_reg` 直驱 `m_valid`、以备用槽空标志直驱 `s_ready`，畅通时每拍零气泡直通，下游拉低 `m_ready` 当拍将在途拍滑入 `skid_reg` 并拉低次拍 `s_ready`，切断双向组合长线。AXI4 设 `AR`、`R`、`AW`、`W`（带 `WSTRB`）与 `B` 五条独立全双工通道，规定同 `AxID` 严格保序、异 `AxID` 自由乱序返回以消除慢速行冲突队头阻塞。

关于交叉开关多体存储冲突、分层总线组织与令牌桶服务质量（QoS）。$N \times M$ 交叉开关支持异体无阻塞并发，但面积与布线按 $O(N \cdot M)$ 膨胀；低位交叉多体存储在遇到 `2` 的幂跨步访问时会发生严重同体冲突，借高低位异或地址哈希可打散映射恢复满并发。现代 SoC 以高频宽位宽 `CHI`/`AXI4` 主干连接核心与主存，经 `AXI-to-APB` 降频桥隔离低功耗窄位宽 `APB` 慢速外设；互连入口以令牌桶限制后台加速器的平均注入率与突发洪峰，配合高 `AxQOS` 抢占直通守住显示扫描与 CPU 访存的低延迟截止期。

关于串行差分通道消偏斜原理、PCIe 信用流控带宽核算及 CXL 与 NVLink 定位。高频下并行多线传播偏斜超出单比特窗口，PCIe 改用低压差分对配合嵌入式时钟与逐通道独立 `CDR` 恢复采样时钟，消除多线偏斜并支持 `x1` 至 `x16` 聚合。协议栈含物理层（`PCIe 5.0` `32 GT/s` `128b/130b` 单向 `x16` 达 `63.02 GB/s`）、数据链路层（序号、`LCRC` 与 `ACK`/`NAK` 重传保无损）及事务层（免回执投递写与待 `CplD` 非投递读）；接收端按三池预通告缓冲信用实现零丢包流控，非投递读的 `CplD` 信用池须覆盖链路带宽延迟积方能跑满净荷带宽。`CXL` 复用 PCIe 物理层叠加 `.io`/`.cache`/`.mem` 实现跨设备缓存一致与内存池直访，`NVLink` 与 `NVSwitch` 则以单卡双向 `900 GB/s` 至 `1.8 TB/s` 全对全直连突破树形瓶颈支撑多卡并行计算。

## 参考来源

- John L. Hennessy, David A. Patterson，《Computer Architecture, A Quantitative Approach》（第 6 版，中译本《计算机体系结构，量化研究方法》），Morgan Kaufmann 出版，2017 年（多体交叉存储冲突、分离事务总线与互连带宽延迟量化分析经典教材）。
- William J. Dally, Brian Towles，《Principles and Practices of Interconnection Networks》，Morgan Kaufmann 出版，2004 年（交叉开关复杂度、仲裁器、信用流控与服务质量奠基专著）。
- Arm Limited，《AMBA AXI and ACE Protocol Specification》与《AMBA APB Protocol Specification》，2011—2021 年（`VALID`/`READY` 握手防死锁铁律、五通道突发、`AxID` 乱序、`AxQOS` 及分层桥接规范）。
- PCI-SIG，《PCI Express Base Specification》（Revision 5.0 / 6.0），以及 Ravi Budruk, Don Anderson, Tom Shanley，《PCI Express System Architecture》，Addison-Wesley 出版（SerDes 时钟恢复、树拓扑、TLP/DLLP 重传与信用流控参考）。
- Compute Express Link Consortium，《Compute Express Link (CXL) Specification》及 Debendra Das Sharma 等，《An Introduction to the Compute Express Link (CXL) Interconnect》，发表于《ACM Computing Surveys》，2024 年；Alexander Ishii 等，《NVLink-Network Switch》，发表于《IEEE Hot Chips 34》，2022 年。
