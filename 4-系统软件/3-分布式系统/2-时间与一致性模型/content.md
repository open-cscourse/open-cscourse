# 时间与一致性模型

在第 4.3.1 节介绍的远程过程调用体系中，跨主机进程借助紧凑二进制序列化、持久化滑动窗口去重与单连接多路复用，打通了点对点请求与响应的容错通信通道。然而一旦分布式系统将同一份业务数据复制到多台服务器甚至跨大洲的多个地域机房，以抵御单机断电并让全球用户就近低延迟读写，两道深层基础难题便浮出水面。第一道难题关乎时间与事件顺序，在缺乏共享全局硬件时钟的异步网络中，各服务器主板石英晶振的固有漂移与网络校时的不对称排队延迟，使得本地墙上时间戳随时可能颠倒真实因果先后；第二道难题关乎多副本状态契约，当多个客户端并发向不同副本发起读写且同步报文经历不等长延迟甚至遭遇光缆中断时，存储系统究竟向应用程序承诺怎样的读写可见性规则，又该如何在强实时新鲜度、跨洋延迟与分区高可用之间做出取舍，正是本小节探讨的核心问题。

为确保概念边界清晰，本小节预先明确三点表述约定。第一，本小节聚焦**单对象（单寄存器或单键值项）在多副本复制下的一致性模型**（Consistency Models），区别于第 4.3.5 节讨论的跨多对象数据库事务并发隔离级别；第二，节点内部计算与收发消息统称为离散“事件”（event），客户端发起一次读或写操作则跨越从“调用时刻”（invocation）到“返回时刻”（response）的实时区间；第三，配套仓库 `code/time_consistency.py` 提供了纯标准库实现的逻辑时钟、因果组播缓冲、精确一致性历史检验器、会话版本向量与无冲突复制数据类型，全部结论均可由 `code/test.py` 直接核验。全节按四步脉络递进展开，整体逻辑结构如下图所示。

![本小节的逻辑结构导图。围绕缺乏全局精确物理时钟下如何刻画跨节点因果顺序并界定多副本读写契约这一核心问题，依次剖析物理时钟偏斜与逻辑时钟及有序组播、线性一致性与顺序一致性及 CAP 权衡、跨地域因果一致性与客户端四项会话保证，以及最终一致性并发冲突消解与并半格无冲突复制数据类型。](fig/roadmap.svg){width=94%}

第一部分将剖析石英晶振频率漂移与网络时间协议不对称延迟导致物理墙上时钟不可信的根源，阐述 Leslie Lamport 先行发生关系与标量逻辑时钟的单向蕴含性质，推演向量时钟充要刻画因果偏序与并发冲突的原理，并介绍混合逻辑时钟、全序与因果组播缓冲以及 Chandy-Lamport 全局一致性快照思想。

第二部分将建立强一致性模型谱系，阐明线性一致性（外部原子性）在调用至返回实时区间内选取瞬时生效点以兑现全局新鲜度保证的核心契约，对比省去跨机实时钟约束仅保单进程程序顺序的顺序一致性（呼应第 3.3 节多核存储一致性），并结合 CAP 定理与 PACELC 模型解析网络分区时强一致与高可用的取舍及常态延迟代价。

第三部分将转向广域低延迟场景下的弱一致性边界，解释跨洲复制放弃每次读写跨洋同步等待的物理动因，界定锁死因果依赖序而放开并发独立写入序的因果一致性，并给出依托客户端版本向量令牌实现的读己之所写、单调读、单调写与写后读跟随四项会话保证。

第四部分将深入最终一致性的收敛机理与并发写冲突消解策略，揭示按物理时间戳最后写入胜出静默丢弃并发更新的隐患，对比利用向量时钟保留并发兄弟分支交业务层合并的方案，并从并半格代数三定律出发，推演正负计数器与观察移除集合两类无冲突复制数据类型的自动收敛机制。

读完本小节，读者应当能够解释跨机物理时间戳产生因果倒置的原因，运用标量与向量时钟判定因果先后与并发冲突，并实现向量时钟因果组播缓冲；能够严格区分线性一致性与顺序一致性的实时边界，检验并发读写历史合法性，并阐明 CAP 与 PACELC 的工程含义；能够说明因果一致性与四项会话保证在广域异步复制中的协同机制；能够辨析最后写入胜出的数据丢失风险，并证明并半格无冲突复制数据类型在乱序重复同步下的确定性收敛性质（正文末尾附有简明参考解答，供学完对照自检）。

## 物理时钟偏斜与逻辑时钟及有序组播

单机多线程共享同一块主板计数器驱动的单调时钟，跨机节点则各自依赖独立**石英晶体振荡器**（quartz crystal oscillator）计时。受切割公差与环境温度波动影响，商用服务器晶振普遍存在百万分之十至五十（`10` 至 `50 ppm`）的**时钟漂移率**（clock drift），若无外部校准，每天可累积近一秒至数秒偏差。操作系统虽普遍运行**网络时间协议**（Network Time Protocol，简称 NTP）[^lamport-clocks] 向上游时间服务器周期校时，但 NTP 根据往返四时间戳 $(t_1, t_2, t_3, t_4)$ 估算两机**时钟偏斜**（clock skew）$\theta \approx \big((t_2 - t_1) + (t_3 - t_4)\big) / 2$ 时，隐含假设去程与回程网络延迟完全对称。在真实交换网络中，去程直通（如 `1 ms`）而回程遭遇突发排队（如 `35 ms`）的不对称延迟叠加上虚拟化停顿，致使跨机本地墙上时钟常有**数毫秒至数十毫秒的残余偏斜**。

[^lamport-clocks]: 先行发生偏序与标量逻辑时钟由 Leslie Lamport 在《Time, Clocks, and the Ordering of Events in a Distributed System》（CACM，1978 年）中提出；全局快照算法由 K. Mani Chandy 与 Leslie Lamport（ACM TOCS，1985 年）确立；向量时钟由 Colin J. Fidge 与 Friedemann Mattern（1988 年）独立提出，因果组播缓冲参见 Kenneth P. Birman 等（ACM TOCS，1991 年），混合逻辑时钟（HLC）参见 Sandeep S. Kulkarni 等（2014 年）。

直接按本地物理时间戳给跨节点事件排序极易产生**因果倒置**（causal inversion），如下图所示。节点 `A` 时钟偏快，在本地 `T = 105 ms` 发布原帖，经 `4 ms` 传至时钟偏慢 `15 ms` 的节点 `B`；`B` 读到原帖立即发表回帖时，本地读数仅为 `T = 94 ms`，按物理时间戳升序展示便会出现“回帖早于原帖”的错乱。

![物理时钟偏斜因果倒置、标量时钟对比向量时钟偏序判定以及因果组播缓冲与混合逻辑时钟机制图。左栏展示两节点时钟偏斜造成的“回帖时间戳早于原帖”倒置现象，并在三节点时空图上对比标量逻辑时钟的单向蕴含局限与向量时钟充要识别因果偏序及并发冲突的原理；右栏展示基于向量时钟拦截乱序到达回帖的因果组播挂起缓冲流程，以及兼顾物理时间贴合与严格因果单调的混合逻辑时钟与 Chandy-Lamport 全局快照割集。](fig/logical_vector_clocks.svg){width=94%}

Leslie Lamport 指出，异步消息系统中唯一确定的顺序源于程序流与消息因果链，据此由三条公理定义**先行发生关系**（Happened-Before Relation，记作 $\to$）。一是**同进程顺序**，同一进程内事件 $a$ 先于 $b$ 发生则 $a \to b$；二是**消息收发因果**，若 $a$ 为发送消息 $m$ 而 $b$ 为接收同一消息 $m$，必有 $a \to b$；三是**传递性**，$a \to b$ 且 $b \to c$ 蕴含 $a \to c$。若两事件既无 $x \to y$ 亦无 $y \to x$，则称二者**并发**（concurrent，记作 $x \parallel y$）。

**Lamport 标量逻辑时钟**为每个节点 $i$ 维护单个整数 $L_i$（初值 `0`），每次本地事件或发包前执行 $L_i \leftarrow L_i + 1$ 并随报文附带 $t_m = L_i$；接收节点 $j$ 收包时将计数器更新为
$$L_j \leftarrow \max(L_j,\, t_m) + 1$$
该规则严格保证**单向因果蕴含** $a \to b \implies L(a) < L(b)$，彻底消除了因果倒置。但**其逆命题并不成立**！如前图左栏中部所示，节点 `B` 收帖事件获 `L(b) = 2`，而无任何通信交集的节点 `C` 独立事件获 `L(c) = 1`，虽有 $L(c) < L(b)$，真实关系却是 $c \parallel b$。单维整数把偏序因果图压扁到数轴上，无法仅凭时间戳区分因果与并发。

要达成因果偏序的**充分必要刻画**，须引入长度等于节点总数 $N$ 的**向量时钟**（Vector Clocks）。每个节点 $i$ 维护数组 $V_i[0 \dots N-1]$（初值全 `0`），其中 $V_i[i]$ 记录自身事件计数，$V_i[k]$ 记录节点 $i$ 所知晓的节点 $k$ 最新进度。本地事件或发包时递增本节点维 $V_i[i] \leftarrow V_i[i] + 1$ 并附带快照 $V_m$；节点 $j$ 收包时先逐维取最大值合并因果历史，再递增自身维度
$$\forall k \in [0, N-1],\quad V_j[k] \leftarrow \max\big(V_j[k],\, V_m[k]\big), \qquad \text{随后}\quad V_j[j] \leftarrow V_j[j] + 1$$
定义 $V(a) \le V(b)$ 为所有维度均满足 $V(a)[k] \le V(b)[k]$；若 $V(a) \le V(b)$ 且至少一维严格小于，则记为 $V(a) < V(b)$。向量时钟满足充要双射
$$V(a) < V(b) \iff a \to b$$
当两向量互不满足逐维小于等于（如 `[1, 1, 0]` 与 `[0, 0, 1]`）时，即可充要断定两事件处于并发冲突状态 $b \parallel c$。针对 $N$ 较大时向量开销增长的问题，分布式数据库（如 CockroachDB、MongoDB）常采用 `64` 位**混合逻辑时钟**（Hybrid Logical Clock，简称 HLC）二元组 `(l, c)`，高位 `l` 追踪迄今所见最大物理毫秒值 $\max(l_{\text{old}}, \text{pt}, l_m)$ 以支持按墙上时间查快照，低位 `c` 在同毫秒并发或物理时钟滞后回拨时递增以严守因果单调。

依托逻辑时钟可实现两类**有序组播**（Ordered Multicast）与全局快照机制。其一是**全序组播**（Total-Order Multicast），利用 `(L(m), sender_id)` 字典序构造全局唯一全序，各节点将收到的组播包按序入队并广播带逻辑时间戳的确认，待确信全网不会再产生更小时间戳报文后按同一顺序交付（容忍节点崩溃的全序广播等价于第 4.3.3 节共识协议）。其二是无锁轻量的**因果组播**（Causal-Order Multicast），仅要求 $m_1 \to m_2$ 的消息在所有节点按因果序交付。如前图右栏及 `code/time_consistency.py` 中的 `CausalBroadcastNode` 所示，节点仅在发出组播时递增自身维计数；接收端核验来自发送者 `s` 的 `msg_vc` 同时满足 `msg_vc[s] == vc[s] + 1`（同源连续无漏包）且对其余 $k \ne s$ 满足 `msg_vc[k] <= vc[k]`（发送者依赖的前置第三方组播均已在本地交付）时方可交付，否则暂存挂起队列 `hold_back`，彻底拦截“回帖先于原帖展现”。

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

同理，**Chandy-Lamport 全局一致性快照算法**（第 4.3.7 节流计算容错检查点基石）在不冻结业务的前提下，沿可靠先进先出（FIFO）信道广播分界标记 `Marker`。发起节点记录本地状态后向所有出边发 `Marker`；任一节点首次从某入边收到 `Marker` 时当即记录本地状态并向所有出边转发 `Marker`，同时持续录制其余未达 `Marker` 入边的在途业务报文直至各入边均收到 `Marker`。FIFO 信道确保切出的全局快照割集严格因果封闭，杜绝“收款已入快照而扣款未入快照”的账目失衡。

## 强一致性模型谱系与 CAP 权衡

当单份对象 `x`（初值 `0`）复制到多台存储节点后，每次客户端读写均跨越从调用时刻 $t_{\text{inv}}$ 到返回时刻 $t_{\text{res}}$ 的**实时执行区间** $[t_{\text{inv}},\, t_{\text{res}}]$。多客户端操作区间重叠或先后衔接时，何谓“表现得像读写单个原子副本”，由两类强一致性模型划定严格边界，如下图所示。

![线性一致性对比顺序一致性的实时生效区间辨析以及 CAP 分区取舍与 PACELC 常态延迟权衡图。左栏上半部展示合法的线性一致历史，每个读写在自身调用至返回实时区间内均存在瞬时生效红点，前写返回后发起的新读必见最新值；左栏下半部展示满足顺序一致但违背线性一致的反例，跨进程新读在写返回后仍读到旧值，虽破坏全局实时新鲜度，但省去跨机实时钟约束后重排全局顺序仍保留各单进程内部程序顺序；右栏展示网络分区下 CP 强一致与 AP 无阻塞高可用的刚性分岔及无分区常态下的延迟与一致性权衡。](fig/strong_consistency_cap.svg){width=94%}

最强标杆是 Herlihy 与 Wing 定义的**线性一致性**（Linearizability，亦称**外部原子性**）[^herlihy-cap]。它要求为每个操作 $op_k$ 在其**实时执行区间内部**选出一个**瞬时生效点** $t_k^* \in [t_{\text{inv}}(op_k),\, t_{\text{res}}(op_k)]$，使得所有操作按生效点排成的全局序列同时满足两条准则。第一是**单对象串行合法性**，每次读返回前面最近一次写的值（无前序写则返初值）；第二是**全局实时先后约束**，凡操作 $op_1$ 的返回时刻严格早于 $op_2$ 的调用时刻（$t_{\text{res}}(op_1) < t_{\text{inv}}(op_2)$，无论是否跨客户端），全局序列中 $op_1$ 必排在 $op_2$ 之前。

[^herlihy-cap]: 顺序一致性由 Leslie Lamport（IEEE TC，1979 年）定义；线性一致性由 Maurice P. Herlihy 与 Jeannette M. Wing 在《Linearizability, A Correctness Condition for Concurrent Objects》（ACM TOPLAS，1990 年）中确立；CAP 定理由 Eric A. Brewer（2000 年）提出并经 Seth Gilbert 与 Nancy Lynch（ACM SIGACT News，2002 年）证明，常态扩展 PACELC 由 Daniel J. Abadi（IEEE Computer，2012 年）提出。

实时先后约束兑现了直观的**新鲜度保证**（Recency Guarantee）。如前图左栏上半部所示，`C2` 的读区间与 `C1` 的 `W(x, 1)` 区间重叠，生效点落在写前或写后皆合法；但一旦 `W(x, 1)` 已返回（或任一客户端已读出新值 `1` 返回），此后全网任何客户端（如 `C3`）新发起的读取都必见新值 `1`（好比用户改完密码电话告知同事，同事随即查询绝不会读到旧密码）。此外线性一致性具有**局部可组合性**，每个键独立满足线性一致即可保证全库单操作线性一致。

相比之下，Lamport 于 1979 年定义的**顺序一致性**（Sequential Consistency，呼应第 3.3 节多核处理器存储一致性）**省去了跨进程全局实时钟先后约束**，仅要求所有节点观察到**同一条合法全局操作全序**，且保留**每个单进程内部的程序顺序**（Program Order）。观察前图左栏下半部反例，`C1` 在 `[0, 10]` 完成 `W(x, 1)` 返回后，`C2` 在 `[15, 20]` 发起 `R(x)` 却读出初值 `0`。这直接违反新鲜度保证而**不满足线性一致性**；但因 `C1` 与 `C2` 各自仅一条操作，在虚拟全局全序中重排为 `[C2 读 0, C1 写 1]` 既合法又未破坏任何单进程内部顺序，故**满足顺序一致性**（恰如多核 CPU 写缓冲尚未刷入共享缓存前他核读旧值，或 ZooKeeper 写走多数派全序而允许客户端读异步追赶的本地从副本）。唯有当两个观察者以相反顺序看到两笔并发写入（如 `C3` 依次读到 `1, 2` 而 `C4` 依次读到 `2, 1`）时，因不存在统一全局全序，才会连顺序一致性也一并违背。配套代码 `code/time_consistency.py` 中的 `check_register_history` 精确刻画了二者的数学分界。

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

为何分布式存储不全盘采用线性一致性？**CAP 定理**与 **PACELC 模型**揭示了其刚性物理代价。如前图右栏所示，当跨机房光缆中断引发**网络分区**（Partition，简称 **P**）导致副本 `R1` 与 `R2` 失联，而 `R1` 刚接收新写入 `W(x, 1)` 时，面对发往 `R2` 的请求存在两条分岔路线。若坚守**强线性一致性**（**CP** 路线，如第 4.3.3 至 4.3.4 节的 Paxos、Raft、etcd），失联少数派侧必须拒绝服务或阻塞等待以防返回过期旧值或脑裂，适用于选主锁与金融扣款；若坚守**全存活节点无阻塞高可用**（**AP** 路线，要求每个未崩溃节点均在有限时间内返回非错误业务响应，如第 4.3.6 节的 Dynamo、Cassandra），两侧副本均即刻响应，容忍分区期读旧值或并发分叉写。切忌将 CAP 误解为“任何时刻三选二”（跨机房物理网线不可能靠软件宣称永不断裂，即不存在所谓跨机房 CA 系统），CAP 的准确含义是**网络分区发生时必须在强线性一致 C 与全节点无阻塞可用 A 之间取舍**。**PACELC** 进一步指出，即便在无分区常态（**E**lse）下，强一致（**EC**）每次读写仍须承受跨地域多数派同步往返（跨洲逾 `150 ms`）的高延迟，追求本地机房毫秒级低延迟（**EL**）就必须放宽为异步复制与弱一致性。

## 因果一致性与客户端会话保证

在跨洲多活部署中选择 `PA/EL` 低延迟异步复制后，放弃全局唯一全序绝不等于放任因果错乱。若用户先发照片原帖 `W(post, "海景")`、好友读帖后发评论 `W(reply, "构图很棒")`，或管理员先将离职员工移出权限组再发布机密公告，一旦远端副本因异步乱序先落地评论或公告，便会引发悬空引用与越权泄密。**因果一致性**（Causal Consistency）[^causal-session] 精准切分了“必须全局保序的因果链”与“无需跨洋等待的并发写”，如下图所示。

[^causal-session]: 因果存储一致性由 Mustaque Ahamad 等（Distributed Computing，1995 年）定义；面向弱连接客户端的四项会话保证由 Douglas B. Terry 等在《Session Guarantees for Weakly Consistent Replicated Data》（IEEE PDIS，1994 年）中提出；广域无阻塞高可用最强一致性边界（Causal+）证明参见 Wyatt Lloyd 等 COPS 系统（ACM SOSP，2011 年）。

![广域复制下的因果一致性边界与客户端切换副本时的四项会话保证机制图。左栏展示因果一致性免除跨洋同步等待、严格锁定“发原帖到发评论”因果依赖顺序同时允许“用户甲与用户乙独立并发写”在亚太与欧美副本以相反顺序生效的机理；右栏展示负载均衡导致客户端漂移至异步滞后副本时，利用客户端缓存的已读与已写版本向量令牌兑现读己之所写、单调读、单调写与写后读跟随四项会话保证的闭环。](fig/causal_session_guarantees.svg){width=94%}

因果一致性规定，**凡存在因果依赖（同会话先后操作、读到前序写入后的新写入及传递闭包）的操作，全网所有副本必须按相同先后顺序呈现；凡互无因果关联的并发写操作（$W_1 \parallel W_2$），允许不同副本按各自收到次序异序生效**。如前图左栏所示，用户甲 `W(a, 1)` 与用户乙 `W(b, 2)` 并发独立修改各自资料，亚太副本可观察到 `W(a, 1) -> W(b, 2)` 而欧美副本观察到 `W(b, 2) -> W(a, 1)`（对应前文 `test.py` 中的历史 `H3`）。因并发写无需跨洋协商次序，本地副本附上因果依赖向量即可当场落盘返回，远端副本待前置依赖版本到齐后再回放生效。理论界已证明，**带确定性并发收敛的因果一致性是在网络分区下维持全节点无阻塞高可用所能达到的最强一致性上界**。

站在单个客户端会话视角，当负载均衡器将移动端请求动态派往不同异步从库时，Douglas Terry 等人提出的**四项会话保证**（Session Guarantees，见前图右栏）可彻底消除用户的状态回退困惑。
1. **读己之所写**（Read-your-writes），客户端执行写入 $W_1$ 后，自身后续读取必见包含 $W_1$（或更新覆盖值）的状态，杜绝“刚改完昵称刷新又变回旧名”；
2. **单调读**（Monotonic Reads），客户端一旦读到版本 $v_5$，后续任何读取绝不再退回比 $v_5$ 更旧的版本 $v_3$，杜绝下拉刷新时新邮件凭空消失的时光倒流；
3. **单调写**（Monotonic Writes），同一客户端先后发出的 $W_1$ 与 $W_2$ 在所有副本均严格按先 $W_1$ 后 $W_2$ 的顺序执行，防止迟到的旧初稿覆盖新修订版；
4. **写后读跟随**（Writes-follow-reads），客户端读到写入 $W_0$ 后发起的新写入 $W_2$，在所有副本均排在 $W_0$ 之后生效，保障跨客户端回复不先于原帖落盘。

无需绑定脆弱的固定节点粘性会话，只需令客户端在会话上下文携带**已读版本向量 `read_vv` 与已写版本向量 `write_vv`** 两枚令牌即可实现全部四项保证，如 `code/time_consistency.py` 中的 `SessionClient` 所示。当客户端漂移至异步滞后的副本 `R2` 时，校验 `R2.vv` 是否已逐维大于等于会话门槛向量；未追平前令 `R2` 短暂挂起等待异步日志或重路由至已追平副本。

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

## 最终一致性与无冲突复制数据类型

弱一致性谱系的底线是全球域名系统（DNS）与无主键值存储广泛采用的**最终一致性**（Eventual Consistency）[^vogels-crdt]，它仅承诺一项**收敛活性（Convergence）**，即停止对某键发起新写入后，经异步后台反熵同步（第 4.3.6 与 4.3.9 节），所有存活副本终将收敛到相同状态。在允许分区两侧同时独立写入的多主或无主架构中，核心难点在于**并发写冲突消解**，其演进分为如下图所示的三条技术路径。

[^vogels-crdt]: 最终一致性工程实践参见 Werner Vogels《Eventually Consistent》（CACM，2009 年）与 Giuseppe DeCandia 等 Amazon Dynamo 论文（ACM SOSP，2007 年）；无冲突复制数据类型（CRDT）半格代数体系由 Marc Shapiro、Nuno Preguiça、Carlos Baquero 与 Marek Zawirski 在《Conflict-Free Replicated Data Types》（SSS，2011 年）中系统奠定。

![最终一致性下并发写入冲突消解路线对比与基于并半格代数的 CRDT 无协调自动收敛机制图。左栏对比按物理时间戳最后写入胜出在时钟偏斜下静默覆盖丢失已确认商品的风险，以及利用向量时钟识别互不支配并发分支保留兄弟版本交由业务层合并的策略；右栏展示满足交换律、结合律与幂等律的并半格状态合并算子，并剖析正负计数器逐槽取最大值与观察移除集合绑定唯一标签精准打墓碑以兼顾防删后复活与并发新增优先的原理。](fig/eventual_crdt_convergence.svg){width=94%}

第一条路径是**按物理时间戳最后写入胜出**（Last-Write-Wins，简称 **LWW**），同步时仅保留本地墙上时间戳最大的值。如前图左栏上半部所示，副本 `R1` 在 `T = 102 ms` 加入购物车商品 `{"Book"}`，时钟偏快 `8 ms` 的副本 `R2` 在 `T = 106 ms` 并发加入 `{"Pen"}`，LWW 合并后直接丢弃已向用户确认成功的 `"Book"`！LWW 会静默吞没并发更新，仅适用于全量状态快照覆写或不可变唯一键写入。

第二条路径是 Dynamo 式**向量时钟保留并发兄弟版本**（Siblings）。如前图左栏下半部所示，`R1` 的 `[1, 0] {"Book"}` 与 `R2` 的 `[0, 1] {"Pen"}` 互不支配，存储引擎并列保留双分支返回给客户端，由业务代码取并集写回 `[2, 1] {"Book", "Pen"}`。然而业务手工合并既繁琐又易触发“删后异常复活”，若分区前含 `"Book"`，分区期一侧删除 `"Book"` 而另一侧新增 `"Notebook"`，单纯对两份快照取集合并集会令刚删掉的 `"Book"` 重新复活。

第三条路径是由 Marc Shapiro 等人奠定的**无冲突复制数据类型**（Conflict-free Replicated Data Types，简称 **CRDT**）。基于状态的收敛型 CRDT 令副本状态集 $S$ 与二元合并算子 $\sqcup$（`merge`）在代数上构成**并半格**（Join-Semilattice），对任意状态 $A, B, C$ 同时满足**交换律** $A \sqcup B = B \sqcup A$（免疫乱序抵达）、**结合律** $(A \sqcup B) \sqcup C = A \sqcup (B \sqcup C)$（免疫任意同步拓扑）与**幂等律** $A \sqcup A = A$（免疫重复反熵广播）。只要本地修改沿半格偏序单调递进，各副本经任意次乱序重复 `merge` 无需中心协调必定收敛到同一最小上界！

前图右栏与 `code/time_consistency.py` 给出了两类经典构造。第一类是**正负计数器**（**PN-Counter**），若直接广播单整数做加法合并会因重复收包翻倍（违背幂等律），直接取 `max` 又会吞掉并发增量。PN-Counter 为 $N$ 个副本隔离专属正累加数组 `P[0..N-1]` 与负累减数组 `N[0..N-1]`，节点 $i$ 仅修改自身槽位 `P[i]` 或 `N[i]`，读值为 $\sum P - \sum N$，跨副本 `merge` 对每一槽位逐维取 `max`（天然满足交换、结合与幂等三律），分毫不差汇聚全网增减。第二类是**观察移除集合**（**OR-Set**），每次 `add(elem)` 动态生成全局唯一实例标签 `(node_id, seq)` 存入 `adds[elem]`；`remove(elem)` **仅将本地当前已观察到的存活标签移入墓碑集 `tombstones`**；`merge` 时对 `adds` 标签集与 `tombstones` 分别取标准集合并集。当分区一侧删除旧标签 `tag1` 而另一侧并发重加同一商品生成新标签 `tag2` 时，合并后 `tag1` 被精准注销（防历史旧项复活）而未进墓碑的 `tag2` 完好保留（并发新增优先 Add-Wins）。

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

下表汇总了四类一致性模型的工程权衡坐标。对于分布式锁、元数据选主与金融扣款等严禁脑裂或读旧值的业务，如何在节点崩溃恢复故障下真正实现容错的线性一致复制状态机，将在第 4.3.3 节“复制与共识”与第 4.3.4 节“Raft 与协调服务”深入展开；跨分片外部一致性事务则在第 4.3.5 节剖析。

| 一致性模型与机制 | 全局顺序与实时新鲜度契约 | 网络分区可用性与常态延迟 | 典型工业系统与适用业务场景 |
|---|---|---|---|
| 线性一致性（外部原子性） | 全局唯一全序且严守调用至返回实时区间新鲜度 | `CP`（失联少数派拒服），常态需跨副本多数派往返 | `etcd`、`Consul`、`Spanner`，分布式锁与账本扣款 |
| 顺序一致性 | 全局唯一合法全序，仅保单进程内部程序顺序 | 写走多数派全序，本地从库异步读可获低读延迟 | 多核硬件存储序、`ZooKeeper` 默认异步本地读 |
| 因果一致性与会话保证 | 有因果依赖操作全局同序，并发独立写入允许异序 | `AP`（分区可写可读），本地副本就近极低延迟响应 | `COPS`、MongoDB 因果会话，跨地域评论流与权限同步 |
| 最终一致性与半格 CRDT | 停写后终将收敛同态，靠 `max` 或唯一标签集无锁合并 | `AP`（弱连接与离线可写），零跨机协调极低延迟 | `Dynamo`、`Riak`、Redis 多活 CRDT，购物车与协同编辑 |

## 本节核心问题参考解答

关于物理时钟偏斜成因、标量与向量时钟的区别及因果组播规则。石英晶振温度漂移与 NTP 双程不对称排队延迟使跨机物理时钟常有数毫秒至数十毫秒偏斜，直接排序会引发“回帖早于原帖”倒置。Lamport 标量逻辑时钟靠 $L_j \leftarrow \max(L_j, t_m) + 1$ 仅具单向蕴含 $a \to b \implies L(a) < L(b)$，无法反推因果或识别并发；向量时钟为各节点设独立维，达成充要双射 $V(a) < V(b) \iff a \to b$ 并精准识别互不支配的并发事件 $V(a) \parallel V(b)$，HLC 则以 `(l, c)` 兼顾墙上时间查询与因果单调。向量时钟因果组播仅在 `msg_vc[s] == local_vc[s] + 1` 且其余维 `msg_vc[k] <= local_vc[k]` 时交付，否则挂起等待前置消息。

关于线性一致性与顺序一致性的分界以及 CAP 与 PACELC 含义。线性一致性要求操作在调用至返回实时区间内存在瞬时生效点，既符合串行规范又尊重跨进程真实时间先后（前写返回后新读必见最新值的新鲜度保证）；顺序一致性省去跨进程实时钟约束，仅要求全局统一合法全序并保留各单进程内部程序顺序。CAP 指出发生网络分区（P）时必须在强线性一致（CP，失联少数派拒服）与全存活节点无阻塞可用（AP）间取舍；PACELC 指出即便无分区常态（Else）下，强一致（EC）仍须付出跨地域多数派同步高延迟，低延迟（EL）须靠异步复制。

关于因果一致性边界与客户端四项会话保证。因果一致性强制所有副本对有因果依赖的操作按同序呈现，允许无因果并发写异序生效，免除跨洋锁步且构成 AP 下最强一致性上界。读己之所写、单调读、单调写与写后读跟随四项会话保证，可由客户端携带已读向量 `read_vv` 与已写向量 `write_vv`，在访问异步副本前校验副本进度向量是否已逐维追平会话门槛来实现。

关于最后写入胜出（LWW）缺陷与并半格 CRDT 收敛原理。按物理时间戳 LWW 会用较大时间戳静默覆盖并永久丢失并发更新；纯向量时钟兄弟快照若盲目取并集则会令已删除元素复活。基于并半格的 CRDT 要求合并算子满足交换律、结合律与幂等律，在乱序重复同步下自动收敛。PN-Counter 按节点隔离正负槽位并逐槽取 `max` 免除重复累加；OR-Set 为每次 `add` 绑定唯一标签 `(node_id, seq)`，`remove` 仅墓碑化本地已观察到的标签，合并取集合并集，兼顾防删后复活与并发新增优先。

## 参考来源

- Leslie Lamport，《Time, Clocks, and the Ordering of Events in a Distributed System》，发表于《Communications of the ACM》第 21 卷第 7 期，1978 年（先行发生因果偏序与逻辑时钟奠基论文）；K. Mani Chandy, Leslie Lamport，《Distributed Snapshots, Determining Global States of Distributed Systems》，发表于《ACM TOCS》，1985 年。
- Maurice P. Herlihy, Jeannette M. Wing，《Linearizability, A Correctness Condition for Concurrent Objects》，发表于《ACM TOPLAS》第 12 卷第 3 期，1990 年（线性一致性定义与可组合性）；Leslie Lamport，《How to Make a Multiprocessor Computer That Correctly Executes Multiprocess Programs》，发表于《IEEE TC》，1979 年（顺序一致性定义）。
- Seth Gilbert, Nancy Lynch，《Brewer's Conjecture and the Feasibility of Consistent, Available, Partition-Tolerant Web Services》，发表于《ACM SIGACT News》，2002 年（CAP 定理证明）；Daniel J. Abadi，《Consistency Tradeoffs in Modern Distributed Database System Design》，发表于《IEEE Computer》，2012 年（PACELC 模型）。
- Douglas B. Terry 等，《Session Guarantees for Weakly Consistent Replicated Data》，发表于《IEEE PDIS》，1994 年（四项客户端会话保证）；Wyatt Lloyd 等，《Don't Settle for Eventual, Scalable Causal Consistency for Wide-Area Storage with COPS》，发表于《ACM SOSP》，2011 年。
- Marc Shapiro, Nuno Preguiça, Carlos Baquero, Marek Zawirski，《Conflict-Free Replicated Data Types》，发表于《SSS》，2011 年（并半格 CRDT、PN-Counter 与 OR-Set 体系）；Martin Kleppmann，《Designing Data-Intensive Applications》（中译本《数据密集型应用系统设计》），O'Reilly 出版，2017 年。
