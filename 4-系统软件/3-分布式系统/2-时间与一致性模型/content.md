# 时间与一致性模型

两台相隔百米、部署在同一数据中心机柜列两端的存储服务器，各自依赖主板上独立的石英晶体振荡器（quartz crystal oscillator，利用石英晶体压电谐振产生固定频率脉冲的硬件计时源）驱动本地物理墙钟。受晶体切割公差、元器件老化以及机柜冷热通道数摄氏度温差影响，普通商用服务器石英晶振普遍存在百万分之十至五十（parts per million，简称 ppm，每百万次振荡偏差 10 至 50 次）的时钟漂移（clock drift，两个时钟走速快慢的相对频率差）。哪怕清晨刚把两台机器的钟表拨到分毫不差，每经过一秒钟两机读数便会拉开 10 微秒至 50 微秒，一天 86400 秒之内就会累积出 0.86 秒至 4.32 秒的走偏；即便高频率运行网络校时守护进程，局域网交换机突发排队抖动仍会让两台服务器的本地读数保留数毫秒的时钟偏斜（clock skew，同一真实物理时刻两台机器本地时钟读数的瞬时差值）。倘若最简多副本键值存储直接读取每台服务器本地物理墙钟给写入打时间戳，并按时间戳大小裁决跨机并发写入的先后次序，客户端刚在时钟偏快的节点 A 发表原帖并通过 0.5 ms 局域网通知节点 B，好友读帖后立即在时钟偏慢 15 ms 的节点 B 发表回帖，回帖分到的物理时间戳便会小于原帖时间戳，全网按时间戳升序回放时必然把回帖排到原帖之前而彻底颠倒真实因果次序。当业务数据复制到多台服务器乃至跨大洲机房以抵御单机断电并实现全球用户就近低延迟读写时，分布式系统既要在缺乏全局共享硬件时钟的异步网络里精确刻画事件先后顺序，又要在百毫秒级跨洋传播时延与光缆中断面前界定多副本读写可见性契约。

## 石英晶振漂移与兰伯特逻辑时钟

为抑制石英晶振自由走偏，现代操作系统普遍在后台运行网络时间协议（network time protocol，简称 NTP，通过周期收发探测报文估算跨机时钟偏差与链路往返延迟的分层校时协议）[^432-lamport-1978]。设客户端节点 B 在自身本地时刻 $t_1$ 向上游时间源 S 发送校时请求，时间源 S 在其本地时刻 $t_2$ 收包并于其本地时刻 $t_3$ 发回响应，节点 B 在自身本地时刻 $t_4$ 收妥响应。令去程与回程真实单向传输时延分别为 $d_{\text{req}}$ 与 $d_{\text{resp}}$，节点 B 相对于时间源 S 的真实时钟偏斜为 $\theta$，则四枚时间戳满足线性关系 $t_2 - t_1 = d_{\text{req}} - \theta$ 与 $t_4 - t_3 = d_{\text{resp}} + \theta$。两式相加即可消去偏斜项，测得总往返链路时延 $\delta = d_{\text{req}} + d_{\text{resp}} = (t_4 - t_1) - (t_3 - t_2)$；然而单靠四枚本地读数无法拆解去程与回程各自占用的单向耗时，NTP 只能假设往返链路延迟完全对称（$d_{\text{req}} = d_{\text{resp}}$），据此给出偏斜估算值
$$\hat{\theta} = \frac{(t_4 - t_3) - (t_2 - t_1)}{2} = \theta + \frac{d_{\text{resp}} - d_{\text{req}}}{2}$$
上式清晰揭示了纯软件网络校时的物理误差界。当交换机出口发生微突发拥塞，使去程直通仅耗费 $d_{\text{req}} = 1\text{ ms}$ 而回程在缓冲区排队达 $d_{\text{resp}} = 35\text{ ms}$ 时，总往返时延 $\delta = 36\text{ ms}$，对称假设算出的校准量直接混入 $(35 - 1)/2 = 17\text{ ms}$ 的系统偏差；即便客户端连续采样八轮并挑选 $\delta$ 最小的一组报文做滤波，单次测量的最坏理论误差上界仍达 $\pm \delta / 2$。再叠加操作系统内核中断屏蔽、宿主机虚拟机调度抢占以及托管语言垃圾回收停顿，公有云跨主机本地墙钟残留数毫秒至数十毫秒偏斜属于常态，直接按本地墙钟排序极易产生因果倒置（causal inversion，具有真实因果依赖的后继事件被赋予更小时间戳而排到前驱之前），如下图所示。

![网络时间协议四时间戳在往返延迟不对称下的偏斜估算误差界，以及跨机墙钟偏斜导致回帖时间戳早于原帖的因果倒置过程。](fig/ntp_clock_skew.svg){width=90%}

[^432-lamport-1978]: 网络时间协议误差界分析参见 David L. Mills（IEEE Transactions on Communications，1991 年）；先行发生偏序与标量逻辑时钟由 Leslie Lamport 在《Time, Clocks, and the Ordering of Events in a Distributed System》（CACM，1978 年）中提出；全局一致性快照参见 K. Mani Chandy 与 Leslie Lamport（ACM TOCS，1985 年）。

Leslie Lamport 于 1978 年洞察到，异步消息系统中唯一影响程序状态演进的确定顺序源于进程指令流与跨机消息链，据此用三条公理严格定义先行发生关系（happened-before relation，记作 $\to$，刻画分布式事件因果可达性的严格偏序关系）。第一条是同进程程序顺序，同一进程内事件 $a$ 在指令流中先于事件 $b$ 执行则 $a \to b$；第二条是消息收发因果，事件 $a$ 为某节点发送报文 $m$ 而事件 $b$ 为另一节点接收同一报文 $m$，由于报文不可能在发出前被接收，必有 $a \to b$；第三条是传递性，满足 $a \to b$ 且 $b \to c$ 则必有 $a \to c$。若两事件既无 $x \to y$ 亦无 $y \to x$，表明二者各自推进时互不知晓对方存在，称二者处于并发关系（concurrent，记作 $x \parallel y$）。

在无锁基准上只需为每台机器增设一枚 64 位整数计数器，即可在不依赖任何物理晶振同步的前提下根除因果倒置，这便是标量逻辑时钟（scalar logical clock，每个节点用单个单调递增整数追踪因果链深度的轻量时钟机制）。节点 $i$ 维护初值为 0 的整数 $L_i$，每次发生本地状态变更或发出报文前先执行 $L_i \leftarrow L_i + 1$，并将最新计数值作为逻辑时间戳 $t_m = L_i$ 写入报文头部；接收节点 $j$ 收妥携带 $t_m$ 的报文时，将自身计数器跨越式推进至
$$L_j \leftarrow \max(L_j,\, t_m) + 1$$
这一推进法则每包仅付出 8 B 头部代价，却对任意因果相关事件对严格保证单向因果蕴含 $a \to b \implies L(a) < L(b)$。前例中节点 A 发原帖记 $L(a) = 1$，即便节点 B 物理墙钟慢了 15 ms，收帖后逻辑时钟立即更新为 $\max(0, 1) + 1 = 2$，回帖逻辑序号恒大于原帖，因果链顺序颠倒被彻底消除。

![兰伯特先行发生因果偏序时空图，展示标量逻辑时钟对因果链的单向严格递增保证，以及面对独立并发事件时逆命题不成立的判定盲区。](fig/lamport_happened_before.svg){width=90%}

然而标量逻辑时钟存在一道固有局限，其单向蕴含的逆命题并不成立。如上图所示，节点 B 收帖并回复获 $L(b) = 2$，与此同时与 A、B 毫无消息交互的节点 C 独立发生一次本地写入获 $L(c) = 1$。尽管数值大小满足 $L(c) < L(b)$，真实偏序关系却是并发 $c \parallel b$。单维整数将高维偏序图强行压缩到一维数轴上，导致存储层仅凭两枚标量时间戳无法区分“事件 $c$ 引发了事件 $b$”与“二者并发冲突”。若利用 `(L(m), sender_id)` 字典序打破平局来构造全序组播（total-order multicast，所有存活接收节点均按同一全局序列向上层交付消息的组播原语），各节点收包入队后不能立即交付，必须向全网广播带逻辑时间戳的确认，直到收齐其余所有节点发来的更大时间戳报文、确信全网绝不会再产生更小时间戳消息后才能出队交付，集群中任何一台无关慢节点或瞬时丢包都会阻塞全网交付吞吐。

在与因果顺序同构的分布式全局观测问题上，Chandy-Lamport 全局一致性快照（consistent global snapshot，不冻结业务执行流而切出满足因果封闭性的全局状态切面）同样绕开了物理时钟同步。在各节点由可靠先进先出（first-in first-out，简称 FIFO，同一信道内先发出的报文必先抵达）信道互联的前提下，发起节点保存本地内存状态后向所有出向信道注入分界控制包 `Marker`；任一节点首次从某条入向信道收到 `Marker` 时，当即保存本地状态并向所有出向信道转发 `Marker`，同时持续录制其余尚未收到 `Marker` 的入向信道上陆续抵达的在途业务报文，直至每条入向信道均收齐 `Marker`。FIFO 顺序确保切出的全局割集绝不会出现“收款方已将入账记入快照，而汇款方快照仍停留在扣款发包之前”的账目失衡，构成了分布式流处理系统异步容错检查点的理论基石。

## 向量时钟因果判别与混合物理时间窗口

既然单维标量整数无法反推因果先后或识别并发冲突，自然的演进方向便是为每个参与节点分配独立计数维度，升级为向量时钟（vector clock，用长度等于节点总数 $N$ 的整数数组充要刻画因果偏序关系的逻辑时钟）[^432-kulkarni-2014]。在含 $N$ 个节点的集群里，节点 $i$ 维护初值全 0 的数组 $V_i[0 \dots N-1]$，其中分量 $V_i[i]$ 记录节点 $i$ 自身已发生的事件总数，分量 $V_i[k]$（$k \ne i$）记录据节点 $i$ 目前所知节点 $k$ 已推进到的最新事件序号。每当节点 $i$ 执行本地事件或发包时，先递增自身维度 $V_i[i] \leftarrow V_i[i] + 1$ 并随报文附带完整快照 $V_m$；接收节点 $j$ 收包时先逐分量取最大值以并入发送方携带的前置因果历史，再递增自身维度
$$\forall k \in [0, N-1],\quad V_j[k] \leftarrow \max\big(V_j[k],\, V_m[k]\big), \qquad \text{随后}\quad V_j[j] \leftarrow V_j[j] + 1$$
定义向量偏序 $V(a) \le V(b)$ 为所有维度 $k$ 均满足 $V(a)[k] \le V(b)[k]$；若 $V(a) \le V(b)$ 且至少一维严格满足 $V(a)[k] < V(b)[k]$，则记为 $V(a) < V(b)$。由于第 $k$ 号节点的第 $V(a)[k]$ 次事件唯有经由消息因果链传递才能令另一节点的第 $k$ 维达到该数值，向量时钟达成了因果偏序的充分必要双射
$$V(a) < V(b) \iff a \to b$$
当两枚向量互不逐维小于等于（例如回帖 $[1, 1, 0]$ 与独立写入 $[0, 0, 1]$）时，无需任何跨机查询即可充要断定两事件互无因果关联而处于并发冲突状态 $b \parallel c$。

[^432-kulkarni-2014]: 向量时钟由 Colin J. Fidge 与 Friedemann Mattern（1988 年）独立提出；因果组播交付缓冲参见 Kenneth P. Birman 等（ACM TOCS，1991 年）；混合逻辑时钟参见 Sandeep S. Kulkarni 等（2014 年）；TrueTime 架构参见 James C. Corbett 等《Spanner, Google's Globally-Distributed Database》（USENIX OSDI，2012 年）。

依托向量时钟可构建无全局阻塞的因果组播（causal-order multicast，仅强制有因果依赖的消息按序交付而允许并发独立消息在各节点即刻交付的轻量组播协议）。在此协议中，各节点仅在发出组播报文时才递增自身维度，本地已向上层交付的消息进度记录于向量 `vc`。接收端收到由发送者 `s` 发出、携带 `msg_vc` 的组播报文时，核验两项条件即可裁定能否当场交付。一是同源连续性条件 `msg_vc[s] == vc[s] + 1`，保证来自同一发送者的前序组播未发生丢包或乱序超车；二是前置依赖齐备条件，即对所有 $k \ne s$ 均满足 `msg_vc[k] <= vc[k]`，保证发送者发出该消息前所观测并依赖的全部第三方组播均已在本接收节点先行交付。如下图所示，节点 B 的回帖 $[1, 1, 0]$ 经网络捷径抢先抵达初态 $[0, 0, 0]$ 的节点 C 时，因前置维 $m_2[0] = 1 > C[0] = 0$ 被精准拦截并暂存入挂起队列 `hold_back`；待节点 A 的原帖 $[1, 0, 0]$ 抵达交付后，挂起队列自动连锁解锁回帖，在不等待无关节点 C 自发消息的前提下消除了因果乱序。

![向量时钟逐分量推进充要识别并发冲突，以及因果组播利用挂起缓冲队列拦截抢先抵达回帖并按因果序连锁解锁交付的流程。](fig/vector_clock_causal_broadcast.svg){width=92%}

下面的 `vc_happened_before`、`vc_concurrent` 与 `CausalBroadcastNode` 核心方法给出了向量偏序判定与因果组播挂起交付的完整实现。

```python
def vc_happened_before(va, vb):
    """充要因果偏序判定 V(a) < V(b) <=> a -> b。"""
    return vc_leq(va, vb) and any(x < y for x, y in zip(va, vb))


def vc_concurrent(va, vb):
    """判定两个事件互无因果依赖而处于并发状态 V(a) || V(b)。"""
    return not vc_leq(va, vb) and not vc_leq(vb, va)
```

```python
    def _can_deliver(self, sender, msg_vc):
        """核验发送者维恰为下一序号，且其余前置因果依赖维均已在本地交付。"""
        if msg_vc[sender] != self.vc[sender] + 1:
            return False
        return all(
            msg_vc[k] <= self.vc[k]
            for k in range(self.num_nodes)
            if k != sender
        )

    def receive(self, msg):
        """接收乱序网络报文，因果前置未齐备时暂存挂起队列，齐备后连锁解锁交付。"""
        self.hold_back.append(msg)
        progressed = True
        while progressed:
            progressed = False
            for item in list(self.hold_back):
                sender, msg_vc, payload = item
                if self._can_deliver(sender, msg_vc):
                    self.hold_back.remove(item)
                    self.vc[sender] = msg_vc[sender]
                    self.delivered.append((sender, payload, msg_vc))
                    progressed = True
```

向量时钟解决了并发识别难题，却面临两道规模化障碍。第一是元数据体积随节点数 $O(N)$ 线性增长，千节点存储集群中每条记录附带千维 64 位向量就会产生 8 KiB 存储与带宽放大；第二是纯计数序号与现实物理时间脱钩，分布式数据库无法直接响应“读取昨夜 23 时整一致性历史快照”这类按墙上时刻定位版本的查询。

为在固定 64 位（8 B）空间内同时兼顾物理墙钟贴近度与严格因果单调性，CockroachDB 与 MongoDB 普遍采用混合逻辑时钟（hybrid logical clock，简称 HLC，将物理毫秒值高位 `l` 与同毫秒逻辑追赶计数低位 `c` 打包进紧凑二元组的单调时钟）。下面的 `HybridLogicalClock` 展示了其推进机制。发包或本地事件读取本地墙钟 `pt_ms`，令 `l` 取旧 `l` 与 `pt_ms` 的较大值，`l` 未能前进时递增 `c` 以拉开同毫秒字典序，物理时间自然前进时将 `c` 清零；收包时令 `l` 取本地旧 `l`、来包 `msg_l` 与本地 `pt_ms` 三者最大值，并依据触顶分支更新 `c`。如下图所示，慢钟节点 B 在本地墙钟 94 ms 收到快钟节点 A 发来的 `(105, 0)` 时，立即将自身 HLC 推升至 `(105, 1)`，既严守 `(105, 1) > (105, 0)` 的因果单调蕴含，又令 `l` 与真实物理时间的偏差始终被 NTP 毫级偏斜封顶。

```python
class HybridLogicalClock:
    """混合逻辑时钟 HLC，紧贴物理墙上时钟 pt 同时保持严格因果单调递增。"""

    def __init__(self):
        self.l = 0
        self.c = 0

    def local_or_send(self, pt_ms):
        old_l = self.l
        self.l = max(old_l, pt_ms)
        self.c = (self.c + 1) if self.l == old_l else 0
        return (self.l, self.c)

    def receive(self, pt_ms, msg_l, msg_c):
        old_l = self.l
        self.l = max(old_l, msg_l, pt_ms)
        if self.l == old_l == msg_l:
            self.c = max(self.c, msg_c) + 1
        elif self.l == old_l:
            self.c += 1
        elif self.l == msg_l:
            self.c = msg_c + 1
        else:
            self.c = 0
        return (self.l, self.c)
```

![混合逻辑时钟二元组在接收端墙钟落后时保持因果单调推进，以及谷歌 Spanner 利用 TrueTime 误差窗口提交等待兑现全局外部实时顺序的对比。](fig/hlc_truetime_window.svg){width=92%}

需要注意，HLC 与向量时钟一样只追踪经由系统内部报文传递的显式因果链。倘若客户端甲在分片 A 提交完转账收到成功回执后，通过电话等带外渠道通知客户端乙立即去毫无报文往来的分片 B 读取快照，要免除跨分片握手而让全局时间戳直接反映真实物理先后，谷歌 Spanner 构建了软硬协同的真实时间接口（TrueTime application programming interface，简称 TrueTime，将硬件时钟不确定度显式暴露为闭区间 $[t_{\text{earliest}}, t_{\text{latest}}]$ 的物理授时接口）。每个数据中心同时部署全球定位系统（Global Positioning System，简称 GPS，卫星原子钟无线授时系统）接收机与铷原子钟，两类故障模式正交的硬件时间源互为冗余校准，将跨洲所有服务器的时钟误差半宽 $\epsilon$ 控制在 1 ms 至 7 ms 以内。如上图下半部所示，写事务 $T_1$ 在提交阶段选取 $s_1 = t_{\text{latest}}$ 作为全局提交时间戳，但在向客户端发出确认响应前，强制执行提交等待（commit-wait，推迟事务响应直至本地时钟最早可能值绝对越过提交时间戳的同步等待机制），暂停约 $2\epsilon$（2 ms 至 14 ms）直到 `TT.now().earliest > s_1` 才正式返回。由于 $T_1$ 返回那一刻真实物理时间必然已经大于 $s_1$，此后全球任何节点新启动的事务 $T_2$ 取到的时间戳 $s_2$ 必定满足 $s_2 > s_1$，从而把几毫秒的硬件误差上限直接换算为无锁全局快照读的外部一致性保证。

## 强线性一致性实时边界与分区延迟权衡

确立了度量事件顺序的时钟工具后，多副本存储系统必须向应用程序界定明确的一致性模型（consistency model，规定并发读写同一逻辑数据多份副本时何种返回值序列合法的状态契约）。为与第 4.3.5 节跨多键分布式事务隔离级别区分，本节聚焦初值为 0 的单个数据对象（单寄存器或单键值项 `x`）。在真实网络中，客户端发起的每次读或写操作都跨越从调用时刻 $t_{\text{inv}}$ 到返回时刻 $t_{\text{res}}$ 的有限实时区间 $[t_{\text{inv}},\, t_{\text{res}}]$。在多副本并发读写谱系中，最强的一致性标杆是 Maurice Herlihy 与 Jeannette Wing 于 1990 年确立的线性一致性（linearizability，又称外部原子性，要求多副本系统对外表现得如同每个操作均在自身调用至返回实时区间内的某个原子瞬间作用于单一副本）[^432-herlihy-1990]。

[^432-herlihy-1990]: 顺序一致性由 Leslie Lamport（IEEE TC，1979 年）定义；线性一致性由 Maurice P. Herlihy 与 Jeannette M. Wing（ACM TOPLAS，1990 年）确立；CAP 定理由 Eric A. Brewer（2000 年）提出并经 Seth Gilbert 与 Nancy Lynch（ACM SIGACT News，2002 年）证明；常态延迟扩展模型 PACELC 由 Daniel J. Abadi（IEEE Computer，2012 年）提出。

线性一致性要求能为历史中每个操作 $op_k$ 在其执行区间内部选定瞬时生效点 $t_k^* \in [t_{\text{inv}}(op_k),\, t_{\text{res}}(op_k)]$，使全部操作按生效点排成的全局全序同时满足两项准则。第一是单对象串行读写合法性，每次读操作均返回排在它前面最近一次写操作的值（无前序写则返初值 0）；第二是跨进程全局实时先后约束，只要操作 $op_1$ 的返回时刻在物理时间上严格早于 $op_2$ 的调用时刻（$t_{\text{res}}(op_1) < t_{\text{inv}}(op_2)$，无论是否跨越不同客户端），全局序列中 $op_1$ 就必须排在 $op_2$ 之前。这项约束兑现了至关重要的新鲜度保证（recency guarantee，前序写入一旦确认返回或已被任一客户端读出，此后全网任何新发起的读取都绝不会再看到旧值），如下图所示。图顶部第一条轨道中，`C2` 的读取区间与 `C1` 的写入 $W(x, 1)$ 重叠，生效点落在写前或写后皆合法；一旦 $W(x, 1)$ 跨越红虚线返回，随后发起读取的 `C3` 就必然读出最新值 1。同时线性一致性具有局部可组合性，每个独立键各自满足线性一致，合起来的全库单键操作历史便天然满足线性一致。

![单寄存器并发读写历史在三类一致性模型下的合法性分界，自上而下依次对比线性一致性瞬时生效点、仅满足顺序一致性的跨进程旧读与仅满足因果一致性的并发异序观察。](fig/linearizability_vs_sequential.svg){width=92%}

与线性一致性紧密相邻的模型，是 Leslie Lamport 于 1979 年提出的顺序一致性（sequential consistency，省去跨进程全局实时钟先后约束、仅要求全网共同观测到同一合法全局操作全序且保留各单进程内部程序顺序的一致性模型）。所谓程序顺序（program order，同一客户端进程在自身代码流中串行发起的多次操作先后次序），只限制单个进程内部不可乱序。观察上图中间第二条轨道，`C1` 在 $[0, 10]$ 完成 $W(x, 1)$ 返回后，`C2` 在严格更晚的 $[15, 20]$ 发起 $R(x)$ 却读回旧值 0。这直接违反跨进程新鲜度保证而不满足线性一致性；但因 `C1` 与 `C2` 各自仅含一条操作，省去跨机实时标尺后在虚拟全局序列中重排为“先 `C2` 读 0、后 `C1` 写 1”，既符合寄存器串行语义又未打乱任一单进程内部顺序，因此完全满足顺序一致性。多核处理器中核心私有写缓冲尚未刷入共享缓存时他核读到旧缓存行，或者协调服务 ZooKeeper 让写操作统一走领导者多数派排定全局全序、却允许默认读请求直接访问异步追赶的本地跟随者副本（若客户端需强一致读则须显式前置调用 `sync` 或如 etcd 执行多数派心跳确认的线性一致读），体现的正是顺序一致性与线性一致性的工程落差。唯有出现上图底部第三条轨道中 `C3` 依次读到 $1, 2$ 而 `C4` 依次读到 $2, 1$ 的相反并发写序时，因全网根本不存在统一全局写操作全序，才会连顺序一致性也一并违背。下面的 `check_register_history` 精确实现了这两级强一致性的回溯检验。

```python
def check_register_history(ops, require_realtime=True, init_val=0):
    """检验单寄存器读写历史是否满足线性一致性或顺序一致性。

    ops 元素为 (proc, kind, val, t_inv, t_res)，其中 kind 为 'W' 或 'R'。
    require_realtime=True 检验线性一致性（保留跨进程全局实时先后约束）；
    require_realtime=False 检验顺序一致性（仅保留同一进程内部程序顺序约束）。
    """
    n = len(ops)

    def must_precede(j, i):
        if require_realtime:
            return ops[j][4] < ops[i][3]
        return ops[j][0] == ops[i][0] and ops[j][4] < ops[i][3]

    memo = set()

    def search(mask, cur_val):
        if mask == (1 << n) - 1:
            return True
        state = (mask, cur_val)
        if state in memo:
            return False
        for i in range(n):
            if mask & (1 << i):
                continue
            # 若存在尚未安放的前置必先操作 j，则操作 i 当前不可作为下一生效点
            if any(not (mask & (1 << j)) and must_precede(j, i) for j in range(n)):
                continue
            _, kind, val, _, _ = ops[i]
            if kind == "R" and val == cur_val:
                if search(mask | (1 << i), cur_val):
                    return True
            elif kind == "W":
                if search(mask | (1 << i), val):
                    return True
        memo.add(state)
        return False

    return search(0, init_val)
```

广域分布式存储之所以无法全盘采用线性一致性，受制于一致性与可用性及分区容忍性权衡定理（consistency, availability, and partition tolerance theorem，简称 CAP 定理，证明异步网络发生消息丢弃分区时多副本系统无法兼得线性一致性与全存活节点无阻塞可用性）以及分区与常态延迟一致性权衡模型（partition-availability-consistency else latency-consistency model，简称 PACELC 模型，在分区取舍之外揭示无分区常态下延迟与一致性权衡的框架）。当跨机房光缆挖断引发网络分区（network partition，集群节点分裂为彼此无法收发同步报文的孤立子网）导致副本 R1 与 R2 失联、而 R1 刚落盘新写入 $W(x, 1)$ 时，发往 R2 的读请求只有两条出路。坚守线性一致性的 CP 路线（如 Paxos、Raft 与 etcd）强制失联少数派侧 R2 报错拒服或阻塞等待，牺牲少数派可用性以杜绝返回旧值与双主脑裂，契合分布式选主锁与金融扣款；坚守全存活节点无阻塞高可用的 AP 路线（要求每台未崩溃节点均在有限时间内返回非错误业务结果，如 Dynamo 与 Cassandra）允许两侧孤立副本即刻本地响应，容忍分区期返回旧值或产生并发分叉写。跨机房物理网线与路由器客观上不可能靠软件宣称永不故障，故不存在跨机房免分区系统，CAP 的真正工程含义是网络分区发生期间必须在强一致 C 与全节点无阻塞可用 A 之间二选一。PACELC 更进一步指出，哪怕在无分区的常态运行期（Else），光纤光速折射传播决定跨太平洋往返时延逾 150 ms，坚守强一致（EC）意味着每次写操作与线性读都必须承受百毫秒级跨洲多数派同步往返；若业务追求全球各地用户均享本地机房 1 ms 至 5 ms 的低延迟体验（EL），系统就必须允许本地落盘即刻返回并在后台异步复制，主动退向弱于线性一致性的状态契约。

## 广域因果一致性与客户端四项会话保证

跨洲多活系统为换取 1 ms 本地响应而采用异步复制后，绝不能放任所有更新完全无序回放。假若用户甲在东京副本发布照片原帖，好友乙读到照片后发表评论，或者系统管理员先撤销某离职员工的群组访问权限再在群内发布机密设计稿，一旦远端欧洲副本因跨洋重传乱序而先落地了评论或机密设计稿，就会引发悬空无主评论乃至越权泄密事故。因果一致性（causal consistency，强制所有存在因果依赖的操作在全网每个副本均按相同先后顺序呈现、而允许互无因果关联的并发写操作在各副本异序生效的一致性模型）[^432-terry-1994] 恰到好处地划定了异步保序红线。

[^432-terry-1994]: 因果存储一致性参见 Mustaque Ahamad 等（Distributed Computing，1995 年）；面向漫游客户端的四项会话保证由 Douglas B. Terry 等在《Session Guarantees for Weakly Consistent Replicated Data》（IEEE PDIS，1994 年）中提出；广域无阻塞高可用最强一致性边界证明参见 Wyatt Lloyd 等 COPS 系统（ACM SOSP，2011 年）。

在因果一致性模型下，同一会话先后发起的操作、客户端读到前序写入值后发起的新写入以及它们的传递闭包，均携带显式因果依赖元数据，远端地域副本在后台回放某条更新前必须核验其前置依赖版本是否均已本地生效；相反，对于东京用户甲更新个人签名与纽约用户丙更新各自收藏夹这类互无因果关联的并发独立写入（$W_1 \parallel W_2$），两地副本完全无需跨洋同步协商次序，均可本地毫秒级落盘返回，并允许亚太与欧美副本按各自收包先后异序呈现。分布式系统理论已严格证明，配备确定性并发收敛函数的因果一致性（Causal+），是在网络分区下维持全存活节点无阻塞高可用所能达到的理论最强一致性上界。

即便各服务端副本内部严格遵照因果序回放，站在单一客户端会话视角，当负载均衡器或移动网络切换将同一用户的连续请求先后派往异步复制进度不一的不同从副本时，用户仍会遭遇明显的状态倒退。为此 Douglas Terry 等人在 Bayou 协同存储系统中确立了面向单客户端视角的四项会话保证（session guarantees，在弱一致性副本群上保障单一客户端连续读写不发生自我矛盾与时光倒流的单调性契约），如下图所示。

![客户端携带已写与已读版本向量令牌在异步副本间切换时的版本门槛校验流程，以及由此兑现的读己之所写、单调读、单调写与写后读跟随四项会话保证。](fig/session_guarantees_vv.svg){width=92%}

第一项是读己之所写（read-your-writes，客户端完成写入后自身后续读取必能看见包含该次写入或更新覆盖值的状态），消除用户刚改完昵称或密码、刷新页面却又退回旧资料的困惑。第二项是单调读（monotonic reads，客户端一旦读到某数据版本后，后续任何读取都绝不再退回比该版本更陈旧的历史状态），杜绝连续下拉刷新收件箱时刚看到的新邮件突然消失的时光倒流。第三项是单调写（monotonic writes，同一客户端先后发出的多笔写入在所有副本上均严格按发出先后次序串行生效），防止作者先存初稿后存修订定稿时远端副本乱序让旧初稿反过来覆盖新定稿。第四项是写后读跟随（writes-follow-reads，客户端读到前序写入 $W_0$ 后发出的新写入 $W_2$ 在所有副本上均排在 $W_0$ 之后执行），确保客户端跨节点漫游时发出的回复在全网任何副本都不会排在所读原帖之前。

工程落地无需依赖脆弱的固定节点粘性会话绑定，只需令客户端在本地会话上下文缓存两枚轻量版本向量（version vector，追踪客户端已观测到的各存储副本最新写入序号的整数数组），分别记录本会话已写进度 `write_vv` 与已读进度 `read_vv`。如 `SessionClient` 代码所示，当客户端切换至异步滞后的副本 R2 发起读取时，汇总门槛向量 `req = max(write_vv, read_vv)` 并核验 `vc_leq(req, replica.vv)`；一旦发现 R2 尚未追平会话门槛，便令请求在 R2 短暂挂起等待后台复制流追平，或由路由层透明改派至已追平副本，在保持本地低延迟异步架构的同时兑现单客户端自洽体验。

```python
    def write(self, replica, key, val, writes_follow_reads=True):
        """满足单调写（要求副本追平 write_vv）与写后读跟随（要求追平 read_vv）。"""
        dep = list(self.write_vv)
        if writes_follow_reads:
            dep = [max(w, r) for w, r in zip(dep, self.read_vv)]
        if not vc_leq(dep, replica.vv):
            return False
        rid = replica.replica_id
        next_seq = replica.vv[rid] + 1
        entry = (rid, next_seq, tuple(dep), key, val)
        replica.store[key] = val
        replica.vv[rid] = next_seq
        replica.op_log.append(entry)
        self.write_vv = [max(w, v) for w, v in zip(self.write_vv, replica.vv)]
        return True

    def read(self, replica, key, read_your_writes=True, monotonic_reads=True):
        """满足读己之所写（追平 write_vv）与单调读（追平 read_vv），拒绝时光倒流。"""
        req = [0] * len(replica.vv)
        if read_your_writes:
            req = [max(a, b) for a, b in zip(req, self.write_vv)]
        if monotonic_reads:
            req = [max(a, b) for a, b in zip(req, self.read_vv)]
        if not vc_leq(req, replica.vv):
            return (False, None)
        self.read_vv = [max(r, v) for r, v in zip(self.read_vv, replica.vv)]
        return (True, replica.store.get(key))
```

## 最终一致性冲突消解与无冲突复制数据类型

位于弱一致性谱系最底端的是全球域名系统、离线协同应用与无主多活存储广泛采纳的最终一致性（eventual consistency，放弃实时同步等待、仅承诺当针对某键的新写入停止后经有限时间后台同步所有存活副本终将收敛至相同状态的活性契约）[^432-shapiro-2011]。各副本在后台持续运行反熵（anti-entropy，副本间周期交换摘要或状态差异以修复因丢包与分区产生数据分歧的后台同步过程）。当网络分区或跨洲多主架构允许不同副本在同一窗口内各自接收针对同一键的并发修改时，数据不丢失与确定性收敛便完全系于并发写冲突消解机制，其工程演进经历了三代方案。

[^432-shapiro-2011]: 最终一致性工程实践参见 Werner Vogels（CACM，2009 年）与 Giuseppe DeCandia 等 Amazon Dynamo 论文（ACM SOSP，2007 年）；无冲突复制数据类型（CRDT）半格代数理论及 PN-Counter、OR-Set 构造由 Marc Shapiro、Nuno Preguiça、Carlos Baquero 与 Marek Zawirski 在《Conflict-Free Replicated Data Types》（SSS，2011 年）中系统奠定。

第一代方案是按物理时间戳最后写入胜出（last-write-wins，简称 LWW，合并分歧副本时无条件保留本地时间戳数值最大一版而丢弃其余并发版本的覆盖策略）。如下图所示，手机端连接副本 R1 在本地墙钟 102 ms 为购物车写入 `{"Book"}` 并收到成功确认，与此同时平板端连接时钟偏快 8 ms 的副本 R2 在 106 ms 向同一购物车并发写入 `{"Pen"}`；后台反熵合并时 LWW 比较 $106 > 102$，直接用 `{"Pen"}` 静默覆盖全网，导致已确认成功的 `"Book"` 永久丢失且无任何报错记录。LWW 因此只适用于整份传感器状态覆写或不可变唯一键写入。第二代方案是 Dynamo 式向量时钟保留并发兄弟版本（siblings，互不支配的并发分叉写入分支在存储层并列保留并交还客户端业务代码手工合并）。R1 的 `[1, 0] {"Book"}` 与 R2 的 `[0, 1] {"Pen"}` 在下次读取时一并返回给购物车服务取并集；但若分区前已含 `"Book"`，分区期间用户在 R2 主动删掉 `"Book"` 得空集 `{}`，而在 R1 新加 `"Pen"` 得 `{"Book", "Pen"}`，业务层单纯对两份兄弟快照做集合并集就会让已删除的 `"Book"` 异常复活。

![按物理时间戳最后写入胜出在时钟偏斜下静默丢弃并发商品的风险，以及基于并半格代数的正负计数器与观察移除集合无协调自动收敛流程。](fig/crdt_semilattice_merge.svg){width=92%}

第三代方案是由 Marc Shapiro 等人创立的无冲突复制数据类型（conflict-free replicated data type，简称 CRDT，通过将数据结构状态空间与合并算子构造为满足严格半格代数定律的结构、使任意并发修改无需中心协调即可确定性自动无损收敛的复制数据类型）。在基于状态传播的收敛型 CRDT 中，副本状态集 $S$ 与二元汇合算子 $\sqcup$（对应 `merge` 方法）构成并半格（join-semilattice，配备偏序关系且任意两元素均存在唯一最小上界的代数结构），对任意状态 $A, B, C$ 同时满足交换律 $A \sqcup B = B \sqcup A$（免疫报文乱序抵达）、结合律 $(A \sqcup B) \sqcup C = A \sqcup (B \sqcup C)$（免疫任意多跳同步拓扑）以及幂等律 $A \sqcup A = A$（免疫反熵重传引发的重复合并）。只要各副本本地修改均沿半格偏序单调递进，历经任意次乱序重复 `merge` 后无需多数派投票必然收敛至同一最小上界。

两类工业级高频 CRDT 展示了如何将非幂等的加减与增删转化为并半格运算。第一类是用于多活点赞数与配额统计的正负计数器（positive-negative counter，简称 PN-Counter，按节点隔离单调递增累加槽与单调递增累减槽并逐维取最大值汇合的分布式计数器）。若副本只存单个整数，同步做加法会因重复收包令计数翻倍（违背幂等律），直接取最大值又会丢弃并发增量。`PNCounter` 为 $N$ 个副本分别配置专属正向累加数组 `p[0..N-1]` 与负向累减数组 `n[0..N-1]`，规定节点 $i$ 执行 `inc` 或 `dec` 时只允许递增自身负责的槽位 `p[i]` 或 `n[i]`，对外读值为 $\sum p - \sum n$；跨副本 `merge` 对每一槽位逐维执行 `max(a, b)`，凭借 `max` 天然的交换、结合与幂等性质分毫不差地汇聚全网增减。

```python
class PNCounter:
    """基于状态的并半格正负计数器（PN-Counter CRDT）。"""

    def __init__(self, node_id, num_nodes):
        self.node_id = node_id
        self.p = [0] * num_nodes
        self.n = [0] * num_nodes

    def inc(self, delta=1):
        self.p[self.node_id] += delta

    def dec(self, delta=1):
        self.n[self.node_id] += delta

    def value(self):
        return sum(self.p) - sum(self.n)

    def clone(self):
        cp = PNCounter(self.node_id, len(self.p))
        cp.p, cp.n = list(self.p), list(self.n)
        return cp

    def merge(self, other):
        """逐维取最大值构成最小上界，天然满足交换律、结合律与幂等律。"""
        self.p = [max(a, b) for a, b in zip(self.p, other.p)]
        self.n = [max(a, b) for a, b in zip(self.n, other.n)]
        return self
```

第二类是根除集合“删后复活”难题的观察移除集合（observed-remove set，简称 OR-Set，为每次元素添加生成全局唯一实例标签且在移除时仅墓碑化本地已观察标签的新增优先无冲突集合）。`ORSet` 每次执行 `add(elem)` 均递增本地序号生成全局唯一标签 `(self.node_id, self.seq)` 存入 `adds[elem]`；执行 `remove(elem)` 时，仅将当前本副本已经观察到的存活标签并入墓碑集合 `tombstones`，绝不误伤远端分区同一时刻并发生成的新标签；跨副本 `merge` 对 `adds` 标签集与 `tombstones` 分别取标准集合并集（生产系统中待全网所有副本均确认已收妥某墓碑版本后，可在后台安全垃圾回收陈旧墓碑元数据）。如前图下半部所示，分区一侧删除旧实例 `(Book, t1)` 而另一侧并发重加同款图书生成 `(Book, t2)` 时，汇合后 `t1` 被墓碑精准注销防复活，未进墓碑的 `t2` 完好保留，自动达成符合直觉的并发新增优先语义。

```python
class ORSet:
    """观察移除集合（Observed-Remove Set CRDT，并发增删下保持新增优先确定性收敛）。"""

    def __init__(self, node_id):
        self.node_id = node_id
        self.seq = 0
        self.adds = {}
        self.tombstones = set()

    def add(self, elem):
        """为每次新增绑定全局唯一标签 (node_id, seq)，区别于历史已删除实例。"""
        self.seq += 1
        tag = (self.node_id, self.seq)
        self.adds.setdefault(elem, set()).add(tag)
        return tag

    def remove(self, elem):
        """仅将当前本地已观察到的存活标签打入墓碑集，绝不误杀未知并发新标签。"""
        observed = self.adds.get(elem, set()) - self.tombstones
        self.tombstones.update(observed)

    def elements(self):
        return {
            elem
            for elem, tags in self.adds.items()
            if len(tags - self.tombstones) > 0
        }
```

下表将多副本一致性谱系的四级核心模型置于统一的顺序契约、分区延迟代价与工程选型坐标下加以归纳对照。

| 一致性模型与支撑机制 | 全局顺序与实时新鲜度契约 | 分区取舍与常态延迟特征 | 代表系统与典型业务场景 |
|---|---|---|---|
| 线性一致性（多数派共识或 TrueTime 等待） | 全局唯一全序，严守调用至返回实时区间新鲜度 | CP 路线（失联少数派拒服），常态需跨副本多数派往返 | etcd、Consul、Spanner，分布式选主锁与资金扣款 |
| 顺序一致性（全序写加异步本地读） | 全局唯一合法全序，仅保留单进程内部程序顺序 | 写操作走多数派排序，本地从副本异步读取获低读延迟 | 多核处理器存储模型、ZooKeeper 默认本地异步读 |
| 因果一致性与客户端会话保证（版本向量） | 有因果依赖操作全局同序，并发独立写入允许异序 | AP 路线（分区可读写），本地机房毫秒级低延迟响应 | COPS、MongoDB 因果会话，跨洲评论流与权限同步 |
| 最终一致性与并半格 CRDT（分槽取大或唯一标签） | 停写后终将收敛同态，靠交换结合幂等算子无锁汇合 | AP 路线（弱连接与离线可写），零跨机协调极低延迟 | Dynamo、Riak、Redis 多活模块，购物车与协同文档 |

从石英晶振微秒级漂移到逻辑与混合时钟，再到从线性一致性延伸至并半格 CRDT 的状态契约谱系，分布式系统在缺乏全局共享时钟的异步网络中标定了实时新鲜度、跨洋光速延迟与分区高可用的刚性物理边界。对于分布式选主锁、集群元数据与金融账本等绝不允许脑裂或陈旧读取的核心状态，当存储集群直面领导者进程突然崩溃、磁盘落盘抖动以及网络分区反复切分时，究竟如何令多台不可靠服务器在每一条状态机日志的顺序上达成不可推翻的容错一致，将在后续第 4.3.3 节“复制与共识”与第 4.3.4 节“Raft 与协调服务”深入展开，而跨多键分片的原子提交与外部一致性并发控制则将在第 4.3.5 节剖析。

## 参考来源

| 类别 | 文献或教材名称与出处 | 对应核心内容 |
|---|---|---|
| 奠基论文 | Leslie Lamport, "Time, Clocks, and the Ordering of Events in a Distributed System", Communications of the ACM, 21(7), 1978 | 先行发生因果偏序公理、标量逻辑时钟与全序组播 |
| 经典论文 | K. Mani Chandy, Leslie Lamport, "Distributed Snapshots: Determining Global States of Distributed Systems", ACM TOCS, 3(1), 1985 | 基于先进先出信道分界标记的全局一致性快照算法 |
| 经典论文 | Colin J. Fidge (ACS 1988); Friedemann Mattern (1988); Kenneth P. Birman, André Schiper, Pat Stephenson, ACM TOCS, 9(3), 1991 | 向量时钟充要因果偏序刻画与因果组播挂起交付缓冲 |
| 系统论文 | Sandeep S. Kulkarni et al., "Logical Physical Clocks and Consistent Snapshots in Globally Distributed Databases", 2014; James C. Corbett et al., "Spanner: Google's Globally-Distributed Database", USENIX OSDI, 2012 | 混合逻辑时钟 HLC 二元组设计与 TrueTime 不确定窗口提交等待 |
| 理论基石 | Leslie Lamport, IEEE Transactions on Computers, 28(9), 1979; Maurice P. Herlihy, Jeannette M. Wing, "Linearizability: A Correctness Condition for Concurrent Objects", ACM TOPLAS, 12(3), 1990 | 顺序一致性定义、线性一致性实时区间生效点与局部可组合性 |
| 理论综述 | Seth Gilbert, Nancy Lynch, "Brewer's Conjecture and the Feasibility of Consistent, Available, Partition-Tolerant Web Services", ACM SIGACT News, 33(2), 2002; Daniel J. Abadi, IEEE Computer, 45(2), 2012 | CAP 定理异步网络形式化证明与常态延迟权衡模型 PACELC |
| 系统论文 | Douglas B. Terry et al., "Session Guarantees for Weakly Consistent Replicated Data", IEEE PDIS, 1994; Wyatt Lloyd et al., "Don't Settle for Eventual: Scalable Causal Consistency for Wide-Area Storage with COPS", ACM SOSP, 2011 | 客户端四项会话保证与广域无阻塞高可用最强因果一致性边界 |
| 经典论文 | Marc Shapiro, Nuno Preguiça, Carlos Baquero, Marek Zawirski, "Conflict-Free Replicated Data Types", SSS, 2011; Giuseppe DeCandia et al., "Dynamo: Amazon's Highly Available Key-Value Store", ACM SOSP, 2007 | 版本向量并发兄弟分支、并半格代数三定律与 PN-Counter 及 OR-Set |
| 权威教材 | Martin Kleppmann, Designing Data-Intensive Applications（中译本《数据密集型应用系统设计》）, O'Reilly Media, 2017（第 8 章与第 9 章） | 不可靠物理时钟误差、线性一致性对比顺序及因果一致性工程全景 |
