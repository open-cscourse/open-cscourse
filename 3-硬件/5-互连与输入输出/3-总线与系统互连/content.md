# 总线与系统互连

在早期个人计算机与服务器主板中，传统外设组件互连标准（Peripheral Component Interconnect，简称 PCI）将处理器主桥、内存控制器与多块扩展卡全部挂接在同一组 32 位或 64 位并行共享导线上。电磁波在印刷电路板（printed circuit board，简称 PCB）铜走线上的传播耗时约为每厘米 65 至 70 ps；当总线延伸至 25 cm 并挂载多个插槽引脚时，多点寄生电容充放电与分支反射急剧劣化信号边沿，而数十根并行导线之间仅数毫米的绕线长度差异，便会在接收端引入上百皮秒的通道间传播偏斜（skew）。与此同时，多主设备分时争用同一组双向铜线，每次切换驱动源都必须插入总线周转空闲周期以防电气冲突。当全局同步时钟逼近 133 至 400 MHz 时，单周期采样窗口已被发送端触发器输出延迟、导线飞行时间、接收端建立时间与多线偏斜吞噬殆尽，宽并行共享总线由此陷入百兆赫兹级的频率瓶颈。

突破这一物理上限推动现代系统互连（system interconnect）走向片外与片上两条协同演进路线。在跨越数厘米至数十厘米的板级与多芯片封装尺度上，现代互连彻底摒弃多点共享并行总线，全面转向点对点高速串行差分包交换链路，孕育出高速串行计算机扩展总线标准（Peripheral Component Interconnect Express，简称 PCIe）、计算快速链接（Compute Express Link，简称 CXL）以及多加速器高带宽直连织物 NVLink。在系统级芯片（system on chip，简称 SoC）内部，纳米工艺多层金属布线提供了充裕的短距离走线资源，互连架构从早期单通道原子锁总线演进为高级可扩展接口（Advanced eXtensible Interface，简称 AXI）五通道分离流水线与分层交叉开关矩阵。沿着从共享总线仲裁与分离事务基准出发、逐步化解长线组合反压、队头阻塞、多体存储冲突、帧开销及跨芯片缓存一致性瓶颈的脉络，可以清晰算清现代计算机数据动脉的延迟与带宽账本。

## 并行共享总线偏斜瓶颈与多主分离事务

在模块数量较少的子系统中，共享总线（shared bus）依靠单组公共导线把两两直连的平方级线束收敛为线性端口开销。主动发起读写地址请求的模块称为主设备（master 或 manager），例如中央处理器（central processing unit，简称 CPU）核心与直接内存访问（direct memory access，简称 DMA）引擎；被动译码地址并返回响应的模块称为从设备（slave 或 subordinate），例如主存控制器与外设寄存器窗口。物理总线包含广播目标地址的地址线、双向搬运读写净荷的数据线，以及传递读写方向、字节掩码与握手状态的控制线。早期板级并行 PCI 为节省封装引脚将地址与数据合并时分复用，首拍发地址、次拍起传数据，牺牲了单拍效率与地址预发流水；片上金属布线充裕，现代片上高性能总线普遍将地址线与数据线物理分离。

按采样对齐方式划分，异步总线不设全局时钟，凭请求与应答边沿互锁握手兼容慢速外设，但往返确认与跨时钟域同步限制了峰值吞吐。同步总线由全局时钟上升沿统一采样，状态机极简，但最短时钟周期 $T_{\text{clk}}$ 必须严格满足：

$$T_{\text{clk}} > t_{\text{clk-q}} + t_{\text{prop}} + t_{\text{setup}} + t_{\text{skew}}$$

式中 $t_{\text{clk-q}}$ 为发送触发器输出延迟，$t_{\text{prop}}$ 为导线与容性负载传播延迟，$t_{\text{setup}}$ 为接收触发器建立时间，$t_{\text{skew}}$ 为时钟树与多根并行数据线间的综合偏斜。当传输速率迈向数吉比特每秒时，单比特窗口缩窄至 200 ps 以内，微小走线差都会令并行多线的 $t_{\text{skew}}$ 击穿采样窗口。为此，板级与芯片间高速互连改用串行器与解串器（Serializer/Deserializer，简称 SerDes）驱动的点对点低压差分通道，取消独立时钟线，通过线路编码在串行比特流中嵌入高频跳变，由接收端每对通道独立的时钟数据恢复（Clock and Data Recovery，简称 CDR）锁相环实时提取随路采样时钟，再在数字弹性缓冲器中对齐多通道字节边界，根除多线采样偏斜并将单通道速率推升至 32 至 64 GT/s（吉次传输每秒）。

![左栏展示多负载并行宽总线因走线长度微差与容性反射在百兆赫兹遭遇偏斜上限，右栏展示点对点低压差分串行链路借逐通道嵌入式时钟恢复将速率推升至数十吉次传输每秒。](fig/parallel_skew_serdes.svg){width=92%}

当多核 CPU、显示 DMA 与网卡 DMA 竞争同一共享通道时，同一拍仅允许唯一主设备驱动信号，总线仲裁器（bus arbiter）通过各端口专属的请求线 `REQ` 与授权线 `GNT` 裁决归属。固定优先级仲裁赋予硬实时主设备最高等级以保障低延迟，但在高优流量密集时会令低优先级端口长期饥饿；普通轮询仲裁每次授权后顺移最高优先级游标，根除饥饿却忽略了突发拍数差异与异构带宽配比。

针对变长突发并存且需按权重分配带宽的场景，现代片上互连与多通道 DMA 广泛采用赤字轮询（deficit round-robin，简称 DRR）仲裁[^353-shreedhar-1996]。仲裁器为端口 $i$ 维护赤字计数器 `deficit[i]`，每当游标扫过非空队列时注入配额 `quantum[i]`，仅当队首突发拍数不超过累计赤字时才放行并扣减拍数；余额不足则跳过并跨轮留存，队列排空则立即清零以防空闲端口积攒特权。下面的 `simulate_drr_arbiter` 函数给出了周期级实现。

[^353-shreedhar-1996]: M. Shreedhar 与 George Varghese 于 1996 年在《IEEE/ACM Transactions on Networking》发表《Efficient Fair Queuing Using Deficit Round-Robin》，提出以 $O(1)$ 硬件复杂度对变长分组或总线突发精确实现加权公平调度的赤字轮询机制。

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

设三个主设备每轮配额为 8、4 与 4 拍（带宽权重 2 比 1 比 1），待发队列分别为两笔 8 拍、三笔 4 拍与一笔 12 拍长突发。首轮 0 号与 1 号获注配额后即刻发出队首突发，2 号首轮仅攒得 4 拍赤字，不足以支付 12 拍长突发而自动跳过留存；直至第三轮 2 号凑满 12 拍赤字方一次性发出长突发，三方累计获权拍数精确收敛于 16、12 与 12 拍。

面对访问耗时数十拍的片外动态随机存取存储器（dynamic random-access memory，简称 DRAM），传统原子锁总线（atomic bus）将发地址、等主存取数与传数据捆绑为独占过程：若地址占 1 拍、DRAM 寻址占 20 拍、数据回传占 4 拍，单笔事务便独占总线 25 拍而空等 20 拍。分离事务总线（split-transaction bus）将请求与响应彻底解耦并附带源主设备标签[^353-hennessy-2017]：主设备拍出 1 拍地址后立即释放请求线供后续事务连续压入，待 20 拍延迟过后，多体主存备妥的数据突发在独立响应线上背靠背回传，如 `compare_atomic_vs_split_bus` 所示。

[^353-hennessy-2017]: John L. Hennessy 与 David A. Patterson 在《Computer Architecture: A Quantitative Approach》（第 6 版，Morgan Kaufmann，2017 年）中系统量化了分离事务总线、多体交叉存储冲突与片外互连延迟带宽积对处理器访存吞吐的制约。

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

在上述参数下，8 笔读事务在原子锁总线上需 200 拍（数据利用率仅 16.0%）；分离事务流水将其压缩至 53 拍，提速 3.77 倍，利用率升至 60.38%，64 笔深流水下稳态利用率更达 92.42%。

## 双向防死锁握手与片上 AXI 五通道架构

为在片上模块间建立局部自治的无损流控，Arm 高级微控制器总线架构（Advanced Microcontroller Bus Architecture，简称 AMBA）[^353-amba-axi]与 RISC-V 片上互连均以双向 `VALID` 与 `READY` 同步握手为基石。发送源端驱动 `VALID` 宣告载荷有效，接收宿端驱动 `READY` 宣告缓冲可收（拉低即施加反压），仅当时钟上升沿同时采样到两者为高时成交一拍（beat）。若源端等 `READY` 为高才组合拉高 `VALID`，而宿端又等 `VALID` 为高才组合拉高 `READY`，双方将陷入永不拉高的互等僵局。协议为此确立两条防死锁铁律：第一，源端 `VALID` 严禁在组合逻辑上依赖对端 `READY`；第二，`VALID` 一旦拉高，在上升沿完成握手前绝不可撤回且随路载荷必须保持稳定。

[^353-amba-axi]: Arm Limited，《AMBA AXI and ACE Protocol Specification》与《AMBA APB Protocol Specification》（2011 至 2021 年修订版），定义了双向 `VALID`/`READY` 防死锁握手契约、五通道分离突发、`AxID` 乱序完成、`AxQOS` 服务质量标签及高速主干向低速外设桥接的工业标准。

在 2 GHz 以上高频长距离片上走线中，若仅给前向信号打拍，反向 `READY` 仍会沿多级仲裁器组合逆流成为关键路径瓶颈。插入双槽寄存器切片（register slice，又称防滑缓冲器 skid buffer）即可同时斩断双向组合长线：发往下游的 `m_valid` 与 `m_data` 由主寄存器 `pipe_reg` 直驱，回馈上游的 `s_ready` 由备用槽空闲标志 `not skid_valid` 直驱。下游畅通时数据经 `pipe_reg` 每拍零气泡直通；下游骤拉低 `m_ready` 当拍，`pipe_reg` 原地保持未成交拍，而上游已发出的在途拍滑入备用槽 `skid_reg` 暂存并令次拍 `s_ready` 变低，达成零丢拍无损反压，如 `AxiSkidBuffer` 所示。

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

建立在双向握手之上，第四代高级可扩展接口（AXI4）设立五条各自拥有独立 `VALID`/`READY` 握手对的单向通道，实现读写全双工分离，如下图所示。读通路含主发从收的读地址 `AR` 与从发主收、随每拍捎带状态码 `RRESP` 及末拍标志 `RLAST` 的读数据 `R`；写通路含主发从收的写地址 `AW`、携带逐字节写选通掩码 `WSTRB` 及末拍标志 `WLAST` 的写数据 `W`，以及从发主收的独立写响应 `B`（因写地址与写数据均顺向流往从口，主设备须凭逆向回传的一拍 `BRESP` 确认整笔写突发落盘或检出越界异常，且写数据允许先于写地址发入缓冲）。

![左栏展示双向有效就绪防死锁握手规则与切断双向组合路径的双槽防滑切片，右栏展示 AXI4 读写五条独立单向通道以及同标识保序、异标识超车乱序回传机制。](fig/axi_channels_ooo.svg){width=94%}

为摊薄地址开销，主设备仅在 `AR` 或 `AW` 拍发一次首地址、突发拍数 `AxLEN`（1 至 256 拍）与字宽 `AxSIZE`，从设备自动递推后续地址（单笔突发严禁跨越 4 KiB 物理页译码边界）。固定地址模式（FIXED）反复读写同一端口以搬运外设硬件队列；递增地址模式（INCR）顺延字宽服务连续内存 DMA；回绕地址模式（WRAP）专供处理器“关键字优先”缓存行填充，例如 64 B 缓存行在偏移 48 B 处缺失时，核心直接从偏移 48 B 发起 4 拍 16 B 回绕突发，首拍即取回急需关键字唤醒流水线，后三拍自动回绕行首补齐前 48 B。此外，AMBA 还提供单拍访问外设寄存器的精简子集 `AXI4-Lite` 与无地址纯流式传输的 `AXI4-Stream`（凭 `TLAST` 界定帧尾）。

若分离事务仍强迫所有读数据按地址发出次序返回，一旦队首请求遭遇二十余拍的慢速 DRAM 行冲突，排在其后已命中片上静态随机存取存储器（static random-access memory，简称 SRAM）或活跃行的快请求就会被堵在出口形成队头阻塞（head-of-line blocking）。AXI4 为此引入事务标识符 `AxID`（读配对 `ARID`/`RID`，写配对 `AWID`/`BID`），规定同 `AxID` 严格保序以维护单线程内存因果序，异 `AxID`（来自不同核心或独立缺失状态保持寄存器 MSHR）自由乱序超车回传，如 `simulate_axi_ooo_reads` 所示。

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

设每笔读响应占 2 拍：第 0 拍发出的慢缺失 `miss_A0`（`ARID` 为 0，耗时 24 拍）尚在寻址时，第 1 拍发出的异标识快命中 `hit_B0`（`ARID` 为 1，耗时 4 拍）直接超车于第 7 拍率先回传；而第 2 拍发出的同标识快命中 `hit_A1`（`ARID` 为 0）则严格排在 `miss_A0`（第 26 拍完成）之后的第 28 拍保序送达。

## 片上交叉开关、多体存储哈希与分层服务质量

单条通道每拍至多传输一拍数据，要在空间维度倍增并发带宽，片上互连演进为连接 $N$ 个主口与 $M$ 个从口的全连接交叉开关（crossbar switch）[^353-dally-2004]。交叉开关为每个从口独立配置一套 $N$ 选 1 多路复用器与局部仲裁器，凡目标从口互异的请求均可全速并行传输，峰值带宽扩大至 $\min(N, M)$ 倍；但交叉多路器与宽总线全局布线按 $O(N \cdot M)$ 平方膨胀，故平面交叉开关常限于 $4 \times 4$ 至 $16 \times 16$ 规模，更大规模多核阵列需转向第 3.5.4 节的多跳片上网络。

[^353-dally-2004]: William J. Dally 与 Brian Towles，《Principles and Practices of Interconnection Networks》（Morgan Kaufmann，2004 年），奠定了交叉开关面积复杂度、多端口仲裁、基于信用的无损流控与互连服务质量的理论分析框架。

交叉开关连接多体交叉存储（multi-banked interleaved memory，如多体共享缓存 SRAM 或多体 DRAM 控制器）时，常按缓存行低位取模 `(addr >> 6) % M` 将相邻 64 B 缓存行轮转映射至 $M$ 个存储体。多个主口同拍落入同一存储体即触发体冲突（bank conflict），落败端口被拉低 `READY` 停顿排队。$N$ 个主口独立均匀随机访问 $M$ 个存储体时，每拍平均并发吞吐为 $M \cdot [1 - (1 - 1/M)^N]$（$N = 4, M = 8$ 时达 3.31 笔/拍）。但在矩阵按列读取或图像转置等 2 的整数次幂固定步长访存下（如矩阵行宽 512 B 恰为 $8 \times 64\ \text{B}$），4 路并发列地址的低 3 位体号 100% 撞在同一存储体上，令 8 体交叉网退化为每拍仅过 1 笔的串行队列，体冲突率高达 75%。高性能存储控制器与图形处理器（graphics processing unit，简称 GPU）共享内存为此引入异或地址哈希（XOR bank hashing），将低位行号与代表矩阵行索引的高位地址按位异或 `((line_idx ^ (line_idx >> 3)) % 8)` 生成体号，既保留连续扫描零冲突特性，又将 512 B 跨步访问均匀打散并恢复每拍 4.0 笔满并发，如 `eval_crossbar_bank_conflict` 所示。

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

在集成上百模块的 SoC 中，若把串口、通用引脚与定时器等低速小外设直接挂上 2 GHz、256 位宽的主干矩阵，每个慢速外设都须背负庞大的五通道乱序电路并加剧主干漏电与布线负载。现代片上互连为此采用高低速分层桥接：高速主干以宽位宽一致性矩阵互连 CPU 簇、神经网络张量引擎（neural processing unit，简称 NPU）与 DRAM；低速外设则收拢至 32 位无突发、无流水的高级外设总线（Advanced Peripheral Bus，简称 APB），仅凭“建立拍驱动地址、访问拍拉高 `PENABLE` 采样”两周期极简状态机运行在百兆赫兹低频域，经一颗“AXI 转 APB 降频桥接器”与主干解耦相连。

当低延迟敏感的 CPU 缓存缺失、受微秒级行消隐截止期约束的显示扫描与满线速倾泻请求的后台 NPU 共享主存控制器时，硬件服务质量（Quality of Service，简称 QoS）体系将优先级标签 `AxQOS` 与入口令牌桶（token bucket）限流器协同部署：令牌桶按恒定速率注牌并以桶深封顶后台最大突发，后台主控须耗牌方可发请求；高 `AxQOS` 实时流则享有免牌抢占直通槽位，如 `simulate_soc_qos` 所示。在单笔服务 3 拍、实时请求每 20 拍到达的 120 拍窗口内，后台注牌率 0.20、桶深 2.0 即可将实时流最大排队等待严格控制在 2 拍以内，同时后台仍完成 20 笔以上传输。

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

## PCIe 树形分层协议栈、信用流控与净荷效率

当互连跨出芯片焊球进入十余厘米主板走线时，板级扩展全面转向 PCIe 高速串行点对点包交换体系[^353-pcie-spec]。每条通道（Lane）由发送与接收两对独立低压差分线构成全双工通路，支持在链路训练阶段将 1 至 16 条通道弹性聚合成 x1 至 x16 宽链路，历代核心参数演进如下表所示。

[^353-pcie-spec]: PCI-SIG，《PCI Express Base Specification》（Revision 5.0 与 Revision 6.0），以及 Ravi Budruk、Don Anderson 与 Tom Shanley，《PCI Express System Architecture》（Addison-Wesley），系统规范了 PCIe 树形拓扑、三层分组封装、链路层序列号重传与事务层三池信用流控机制。

| 互连规范与代际 | 单通道信号速率 | 物理层线路编码机制 | 单向 x1 编码后带宽 | 单向 x16 编码后总带宽 | 典型系统定位与代表负载 |
|---|---|---|---|---|---|
| PCIe 3.0 | 8.0 GT/s | 128b/130b（编码开销 1.54%） | 0.985 GB/s | 15.75 GB/s | 主流通用外设与企业级固态盘 |
| PCIe 4.0 | 16.0 GT/s | 128b/130b（编码开销 1.54%） | 1.969 GB/s | 31.51 GB/s | 高性能 NVMe 闪存阵列与桌面显卡 |
| PCIe 5.0 | 32.0 GT/s | 128b/130b（编码开销 1.54%） | 3.938 GB/s | 63.02 GB/s | 数据中心高速网卡、推理卡与 CXL 2.0 |
| PCIe 6.0 | 64.0 GT/s（PAM4） | 256 B FLIT（含轻量前向纠错） | 7.56 GB/s | 121.0 GB/s | 800G 网卡、训推加速卡与 CXL 3.0 |
| NVLink 4 / 5 | 每差分对 100 至 200 Gb/s | 高阶 PAM4 高速差分串行组 | 单链双向 50 至 100 GB/s | 整卡双向 900 GB/s 至 1.8 TB/s | 多 GPU 显存语义直访与 NVSwitch 交换 |

如下图所示，PCIe 逻辑拓扑呈点对点无环树（软件视角向后兼容传统 PCI 配置空间枚举）。树根为处理器内部的根复合体（Root Complex），统辖主机内存桥与输入输出内存管理单元（input-output memory management unit，简称 IOMMU）；向下既可 x16 直连 GPU 端点（Endpoint），也可经 PCIe 交换开关（Switch）按地址区间或设备号硬件路由扇出，挂载非易失性内存主机控制器接口规范（Non-Volatile Memory Express，简称 NVMe）固态盘与高速网卡等叶节点。每段链路均为独占阻抗匹配的全双工管道，多外设并发收发互不争抢电气介质。

![左栏展示根复合体、交换开关与各宽度端点构成的点对点全双工树形拓扑，右栏展示自顶向下依次封装的事务层分组、数据链路层序列号循环冗余校验与物理层字节条带化三层协议栈。](fig/pcie_tree_stack.svg){width=94%}

每段链路两端由三级硬件协议栈协同运作。最底层物理层将完整报文按字节条带化（byte striping）轮流分发至并行通道同步收发，并施加伪随机多项式扰码与直流平衡编码，既抹平电磁辐射能量尖峰，又确保串行比特流具备密集的零一跳变供接收端锁相环持续跟踪相位。PCIe 3.0 至 5.0 以每 128 比特载荷前置 2 比特同步头的 128b/130b 编码取代早期损耗达 20% 的 8b/10b 编码，将编码开销骤压至 1.54%，令 PCIe 5.0（32.0 GT/s）单向 x16 链路达到 $32.0 \times \frac{128}{130} \times 16 / 8 \approx 63.02\ \text{GB/s}$；PCIe 6.0 更借每符号承载 2 比特的四电平脉冲幅度调制（4-level pulse amplitude modulation，简称 PAM4）与固定 256 B 流控单元（flow control unit，简称 FLIT）架构，配合低延迟前向纠错码在不牺牲端到端延迟的前提下将单槽单向编码带宽推高至 121.0 GB/s。

中间数据链路层负责逐跳检错与硬件自动重传，对上层彻底屏蔽高频铜线热噪声与串扰误码。发送端为下发报文前置 2 B（含 12 位递增序列号）序号头、尾附 4 B（32 位）链路循环冗余校验码 `LCRC`，并将整帧副本暂存进片上重传缓冲器（Replay Buffer）。接收端逐包核验序号连续性与 `LCRC` 余数：核验无误则沿反向通道捎带或单独回传确认短帧 `ACK`，通知发送端批量释放该序号及更早的已确认副本；一旦检出比特翻转或序号空缺，立即回传否认短帧 `NAK`，触发发送端硬件状态机自动回滚重传指针并按序重发受损帧及其后所有在途帧，全程在百纳秒量级硬件内闭环修复，无需操作系统介入。

最顶层事务层组装与解析事务层分组（Transaction Layer Packet，简称 TLP，含 12 至 16 B 包头与 0 至 4096 B 数据净荷），将操作分为两类，如下图所示。内存写与 MSI-X 中断门铃写属于“投递事务”（Posted），发起端将携带目标物理地址与写净荷的 `MemWr` 分组发入链路即告本端事务完结，采用发后即忘单向流水而无需目的端回传任何事务层回执；内存读、输入输出访问与配置空间读写则属于“非投递事务”（Non-Posted），请求端先发出一帧不含数据净荷、仅含目标地址、读取字节长度、16 位请求者标识（总线号、设备号与功能号组合）及唯一未决标签（Tag）的读请求 `MemRd` 分组，随即释放正向链路供其他事务复用，待目标端从本地存储阵列取妥数据后，再构造一帧或多帧携带相同请求者标识与 `Tag` 的带数据完成分组 `CplD` 沿反向链路异步路由归位。

![左栏对比免事务层回执的单向投递写与借唯一标签异步回传完成包的非投递切分读，右栏展示发送端信用账本配合接收端三套物理隔离缓冲池实现零溢出无损流控与链路重传。](fig/pcie_split_credit.svg){width=94%}

为彻底杜绝接收缓冲溢出丢包，并防止海量投递写堵满单一队列导致读完成包 `CplD` 无法通行而引发全网死锁，事务层在每一跳接收端设立投递池（`P`）、非投递池（`NP`）与完成池（`Cpl`）三套物理隔离的虚拟接收缓冲池，实施基于信用的流控（credit-based flow control）：接收端持续回告各池空闲包头与数据信用额度，发送端每发一包扣减本地信用账本，额度不足即在源头暂缓该类分组发射，从根源上实现零丢包无损传输。

实际外设 DMA 有效吞吐同时受“帧封装开销”与“非投递读完成信用窗口”两道定量门槛制约。以物理编码后速率 63.02 GB/s 的 PCIe 5.0 x16 链路为例，计入每帧 16 B 寻址头、2 B 序号与 4 B `LCRC` 共 22 B 固定开销，设链路协商的最大载荷尺寸（Maximum Payload Size，简称 MPS）为单包净荷字节数，则投递写净荷效率为 $\text{MPS} / (\text{MPS} + 22)$；对于往返延迟为 $\text{RTT}$ 的非投递读，根据利特尔法则，在途未决读数据总量不得超出本端预留的 `CplD` 完成池信用字节数 $C_{\text{cpld}}$，读吞吐同时受带宽延迟积上限 $C_{\text{cpld}} / \text{RTT}$ 钳制，如 `calc_pcie_tlp_bandwidth` 所示。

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

如下图所示，未合并的 8 B 细粒度寄存器写因 22 B 帧头开销占比过高，有效带宽仅 16.80 GB/s（效率 26.7%）；扩大至 64 B 缓存行粒度后迅速回升至 46.90 GB/s（效率 74.4%）；当采用服务器主板普遍协商的 256 B 或 512 B 最大载荷尺寸执行连续块 DMA 投递写时，有效净荷带宽分别跃升至 58.03 GB/s（效率 92.1%）与 60.42 GB/s（效率 95.9%），逼近 4096 B 极限载荷下的 62.68 GB/s 渐近线。而在跨越根复合体与主存控制器、典型往返延迟为 250 ns 的非投递读路径上，若外设端点仅配置了 4 KiB `CplD` 完成接收信用池，即便单包载荷已设为 256 B，实际读吞吐仍会被带宽延迟积上限 $4096\ \text{B} / 250\ \text{ns}$ 严格钳制在 16.38 GB/s；工程上不仅要将端点完成信用池容量扩充至 16 KiB 以上以覆盖约 14.5 KiB 的在途飞行数据量，还必须同步开启 10 位扩展未决标签（支持最高 768 至 1024 笔并发未决读请求），非投递 DMA 读方能全速释放 58.03 GB/s 的帧净荷带宽。

![在每包固定 22 B 开销的 PCIe 5.0 x16 链路上，有效净荷带宽随最大载荷尺寸显著攀升，而非投递读还须突破完成信用池与往返延迟比值上限。](fig/pcie_mps_efficiency.svg){width=94%}

## CXL 一致性内存域与多卡高带宽全互连织物

迈入异构计算与大模型时代，传统 PCIe 暴露出缺乏双向硬件缓存一致性以及单槽树形汇聚带宽不足两项局限：CPU 与加速器共享细粒度指针结构时需付出微秒级软件刷缓存与队列同步代价；而单向约 63 GB/s 的 PCIe 5.0 x16 树根带宽远无法匹配单卡算力数千 TFLOPS、片上高带宽显存（High Bandwidth Memory，简称 HBM）带宽达数 TB/s 的多加速器集群。芯片间互连由此沿“纵向低延迟一致性内存池化”与“横向多卡无阻塞全互连”双向突破。

纵向一致性演进标准是直接复用 PCIe 5.0 与 6.0 物理电气层及标准插槽形态的计算快速链接（CXL）[^353-sharma-cxl]。如下图所示，CXL 在同一组 SerDes 引脚上动态时分复合三路各司其职的子协议：`CXL.io` 完整兼容 PCIe 设备发现枚举、配置空间管理、MSI-X 中断与传统块 DMA，保障现有操作系统内核平滑运行；`CXL.cache` 允许智能网卡或专用加速器按 64 B 缓存行粒度一致性窥探（snoop）主机物理内存，免去主机与外设间细粒度共享队列的显式软件刷缓存开销；`CXL.mem` 则把加速器本地内存或专用内存扩展卡上的大容量 DDR DRAM 池映射进主机统一物理地址空间，使主机 CPU 凭常规 `load` 与 `store` 访存指令即可经芯片内一致性主桥（Home Agent）以百纳秒级低延迟透明直访扩展内存池，从而按缓存行热冷分层扩充单台服务器的可用内存容量与总带宽，突破单颗处理器封装焊球对内存通道数的物理限制。

[^353-sharma-cxl]: Debendra Das Sharma 等人在《ACM Computing Surveys》（2024 年）发表的《An Introduction to the Compute Express Link (CXL) Interconnect》，系统阐述了 CXL 复用 PCIe SerDes 物理层复合 `.io`、`.cache` 与 `.mem` 三子协议实现跨芯片缓存一致性与分层内存池化的体系结构。

![CXL 复用标准 PCIe 串行物理层动态复合设备管理、设备窥探主机缓存与主机指令直访扩展内存三路子协议，构建跨芯片 64 B 硬件缓存一致性内存域。](fig/cxl_three_protocols.svg){width=94%}

横向多加速器带宽演进的代表架构则是支撑大模型张量并行与全规约（All-Reduce）集合通信（第 5 章与第 8 章）的 NVLink 与 NVSwitch 直连织物[^353-ishii-nvswitch]（以及同一技术定位的开放加速器互连联盟标准 UALink）。如下图所示，若节点内 8 颗 GPU 仅靠各自 PCIe 5.0 x16 插槽经处理器根复合体或普通 PCIe 交换机迂回通信，每步张量切分同步都不得不挤过单向不足 64 GB/s 的树根窄口，高算力矩阵单元将长期停顿在跨卡通信屏障上。为此，现代高密训练服务器在每颗 GPU 封装四周布设数十对专属高速 PAM4 差分串行通道，绕开主机 PCIe 树，将节点内 8 颗乃至整机柜 72 颗 GPU 的全部 NVLink 端口全交叉汇聚至多颗无阻塞交叉交换芯片 NVSwitch：任意两卡上的线程核均可直接凭统一虚拟地址以加载存储指令无阻塞读写远端任意 GPU 的 HBM 显存，令单卡跨芯片双向聚合带宽跃升至 900 GB/s（第四代 NVLink）与 1.8 TB/s（第五代 NVLink，达到同代 PCIe x16 的 14 倍以上）；此外，NVSwitch 交换芯片内部还直接集成了硬件浮点向量加法与极值网内规约算子，把传统多卡多轮点对点搬运累加的全规约通信收敛为交换芯片内的单次并发读取、硬件求和与单次组播写回，成倍削减跨卡集合通信的链路流量与尾延迟。

[^353-ishii-nvswitch]: Alexander Ishii 等人在《IEEE Hot Chips 34 Symposium》（2022 年）发表的《NVLink-Network Switch: NVIDIA's Switch Chip for High Communication-Bandwidth SuperPODs》，详述了多端口全交叉 NVSwitch 交换架构与硬件网内集合通信规约引擎的设计细节。

![左栏展示多卡经 PCIe 树根迂回的汇聚带宽瓶颈，右栏展示多颗 GPU 经 NVSwitch 组成全交叉无阻塞直连织物并支撑高速显存直访。](fig/nvlink_nvswitch_fabric.svg){width=94%}

从单组导线的多主赤字轮询与分离事务，到片上 AXI4 双槽防滑握手、五通道乱序突发与多体异或哈希交叉网，再到板级 PCIe 串行随路时钟恢复、三池信用流控、CXL 一致性内存池与 NVSwitch 全交叉织物，单跳共享通道与中等规模全交叉开关的定量脉络已清晰合拢。当片上核心继续扩展至数十上百个计算瓦片，或集群扩展至数千节点时，$O(N^2)$ 全连接交叉矩阵在面积与引脚上均触及上限，系统必须迈入多跳分组路由网络；网格、环面与胖树拓扑上的路由器微结构、无死锁路由算法及虫孔虚拟通道流控，将在下一小节（第 3.5.4 节“互连网络与片上网络”）接续展开。

## 参考来源

| 来源类型 | 文献或规范名称 | 核心对应内容 |
|---|---|---|
| 经典教材 | John L. Hennessy, David A. Patterson，《Computer Architecture: A Quantitative Approach》（第 6 版），Morgan Kaufmann，2017 | 分离事务总线吞吐建模、多体交叉存储体冲突核算与带宽延迟积分析 |
| 互连专著 | William J. Dally, Brian Towles，《Principles and Practices of Interconnection Networks》，Morgan Kaufmann，2004 | $N \times M$ 交叉开关面积复杂度、多端口公平仲裁、信用流控与服务质量机制 |
| 论文文献 | M. Shreedhar, George Varghese，《Efficient Fair Queuing Using Deficit Round-Robin》，IEEE/ACM ToN，1996 | 赤字轮询（DRR）按拍数配额兼顾防饥饿与变长突发加权带宽分配 |
| 工业规范 | Arm Limited，《AMBA AXI and ACE Protocol Specification》与《AMBA APB Protocol Specification》，2011 至 2021 | 双向 `VALID`/`READY` 防死锁铁律、双槽寄存器切片、五通道 `AxID` 乱序与分层桥接 |
| 工业规范 | PCI-SIG，《PCI Express Base Specification》（Rev 5.0 / 6.0）；Ravi Budruk 等，《PCI Express System Architecture》 | SerDes 随路时钟恢复、点对点树拓扑、三层分组 `LCRC` 重传与三池信用流控 |
| 综述与架构论文 | Debendra Das Sharma 等，《An Introduction to the Compute Express Link (CXL) Interconnect》，ACM CSUR，2024；Alexander Ishii 等，《NVLink-Network Switch》，IEEE Hot Chips 34，2022 | CXL 三子协议跨芯片缓存一致性内存池、NVLink 与 NVSwitch 无阻塞全互连与网内规约 |
