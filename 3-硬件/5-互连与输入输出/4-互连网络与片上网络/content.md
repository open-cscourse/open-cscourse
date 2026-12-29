# 互连网络与片上网络

当单颗片上系统（system-on-chip，简称 SoC）仅集成四至八颗处理器核心与少量外设控制器时，第 3.5.3 节介绍的分层高级可扩展接口（Advanced eXtensible Interface，简称 AXI）共享总线配合局部交叉开关（crossbar switch），足以在单周期或两周期内完成低延迟数据交换。随着现代众核中央处理器（central processing unit，简称 CPU）、图形处理器（graphics processing unit，简称 GPU）与人工智能张量加速器将计算核、末级缓存分片（last-level cache slice）及主存控制器扩展至 64 个乃至上百个节点，集中式交叉开关与共享环路同时撞上三道扩展高墙。第一道墙来自面积复杂度，$N$ 端口全连接交叉开关的内部交叉点与仲裁连线按 $O(N^2)$ 二次方膨胀，在 64 端口、256 比特位宽下仅多路选择器阵列便会耗尽数十平方毫米硅面积。第二道墙来自纳米工艺导线物理极限，横跨 10 mm 至 25 mm 裸片边长的全局金属长导线因电阻与电容乘积随线长平方增长，信号传播延迟远超单个高频时钟周期。第三道墙来自共享环路的扩展劣化，双向环网的最坏延迟按 $O(N)$ 线性恶化，且全网对分切面仅能提供固定 4 条单向通道，数十核并发访存时吞吐瞬间触顶。

突破这三道高墙的核心出路，是在芯片金属层或机柜光纤间放弃拉通全局专用长导线，改用规则分段短链路与分布式微型交换节点组成的数据包交换网络。2001 年，William J. Dally 与 Brian Towles 提出在硅片上用路由数据包替代拉通全局长导线的设计原则，奠定了现代片上网络（network-on-chip，简称 NoC）的体系结构基础[^354-dally-dac01]。整颗芯片被划分为规整拼块（tile），每个拼块内集成计算核、缓存分片以及负责协议打包的网络接口（network interface，简称 NI），拼块交界处部署微型片上路由器（router），相邻路由器间仅铺设单时钟周期即可跑完的定长分段金属线。无论是片上末级缓存一致性报文（第 3.3 节）、直接内存访问（direct memory access，简称 DMA，第 3.5.2 节）突发数据块，还是智算机群的跨节点张量同步，底层均由互连网络（interconnection network）的拓扑结构、交换流控、路由算法与路由器微结构四项正交要素共同决定延迟下限与带宽上限。

[^354-dally-dac01]: 片上网络以分段短导线多跳路由数据包替代全局长连线的论证由 William J. Dally 与 Brian Towles 在 2001 年设计自动化大会（DAC）论文《Route Packets, Not Wires, On-Chip Interconnection Networks》中提出，完整互连网络理论参见二人合著教材《Principles and Practices of Interconnection Networks》。

## 互连网络拓扑度量与折叠平面布线

网络拓扑定义了交换节点与物理链路的静态连接图。按计算终端是否直接挂接在每台交换节点上，拓扑分为直接网络（direct network）与间接网络（indirect network）。直接网络令每台路由器本地挂接计算核或缓存分片，兼具流量源宿与转发职责，代表如双向环网、二维网格与二维环面，契合芯片平面拼块；间接网络又称多级互连网络（multistage interconnection network），终端仅挂接在网络边缘，内部多级交换芯片专职转发，代表如蝴蝶网与胖树，广泛用于多 GPU 底座与机群交换网。

衡量拓扑优劣取决于相互制约的四项指标。第一项是节点度（node degree，记作 $d$），指单台路由器连接邻近路由器的双向端口数；计入本地挂接的 $c$ 个核端口后，内部开关总基数（radix）为 $d + c$，直接决定缓冲与交叉开关面积。第二项是网络直径（network diameter，记作 $D$），即任意两节点间最短路径跳数的最大值，决定最坏传输跨度。第三项是平均跳数（average hop count，记作 $H_{\text{avg}}$），决定轻载平均通信延迟与单包沿途充放电动态能耗。

第四项是对分宽度与对分带宽（bisection width and bisection bandwidth），框定了全网均匀随机通信的吞吐天花板。将 $N$ 节点网络等分为各含 $N/2$ 节点的左右两半，所有切法中被截断的最少双向物理链路数记作 $L_{\text{cut}}$。全双工双向链路含两条反向单向通道，因此对分单向通道宽度满足 $B_C = 2 L_{\text{cut}}$。设单条单向通道带宽为 $b$（位宽 $W$、频率 $f$ 时 $b = W \cdot f$；按每拍传输 1 枚流控微片归一化时 $b = 1$ 微片/周期），全网双向总对分带宽为 $B_B = B_C \cdot b$。在均匀随机流量（每节点每拍以速率 $\lambda$ 注入并等概率 $1/N$ 发往含自身在内的任意节点）下，左右半区各有 $N/2$ 个节点把 $1/2$ 的流量发往对侧，跨切面双向总需求为 $2 \times (N/2) \times (\lambda / 2) = N \lambda / 2 \le B_B$。兼顾本地注入端口速率上限 $b$，单节点最大可持续注入吞吐上限为：

$$\lambda_{\max} = \min\!\left(b,\ \frac{2 B_B}{N}\right) = \min\!\left(b,\ \frac{2 B_C \cdot b}{N}\right) = \min\!\left(b,\ \frac{4 L_{\text{cut}} \cdot b}{N}\right).$$

围绕这四项指标与二维硅片最长导线跨距，主流拓扑的空间映射与折叠重排原理如下图所示。

![二维网格的对分切面与直径路径，以及折叠环面通过奇偶交错排布消除首尾长回环导线的物理布局。](fig/topology_folded.svg){width=92%}

双向环网（ring）每节点仅连左右两邻（$d = 2$），硬件极省，曾用于 8 至 12 核桌面处理器；但其直径按 $D = \lfloor N/2 \rfloor$ 线性增长，对分切面恒只截断 2 条双向链路（$B_C = 4$），64 核下均匀注入上限跌至 0.125 微片/周期。扩展至二维平面的 $\sqrt{N} \times \sqrt{N}$ 二维网格（2D mesh，如 Intel Xeon 网格互连）在内部连接东、西、南、北四邻（$d = 4$），连线跨距恒为 1 倍拼块间距（$1L$），极易模块化光刻拼块。设边长 $k = \sqrt{N}$，从左上角节点 (0, 0) 到右下角节点 (k-1, k-1) 的直径降至 $D = 2(k - 1)$，均匀流量平均跳数约为 $\frac{2}{3}(k - 1/k)$，正中切面截断 $k$ 条双向链路（$B_C = 2k$），64 核下单核上限提升 4 倍至 0.500 微片/周期。

二维网格边角节点度数不足 4，跨区流量易在中心十字区拥塞。在每行与每列首尾各补一条回环线即构成完全对称的二维环面（2D torus），将直径减半至 $D = 2\lfloor k/2 \rfloor$，对分通道翻倍至 $B_C = 4k$，64 核均匀上限达 1.000 微片/周期。然而如上图右上所示，朴素环面的首尾回环线（如 R0 连 R3）必须横跨 $(k - 1)L$（64 核达 $7L$），高额电阻电容延迟会拖慢主频。上图右下的折叠环面（folded torus）将行内模块按 R0、R1、R3、R2 奇偶交错重排，把首尾长回环线转化为均匀跨越 $2L$ 的对称短跳线，在不损失拓扑优势的前提下恢复了高频时序。

在更大规模或芯片间互连中，单芯片内的集中式网格（concentrated mesh，简称 CMesh）[^354-balfour-cmesh06]让邻近 4 核共享 1 台八端口路由器，把 64 核芯片路由器减至 16 台、直径从 14 跳缩至 6 跳，摊薄面积与跳数延迟（常配双倍线宽补足对分容量）。高维超立方体（hypercube，$N = 2^n$）连接二进制编号仅差 1 比特的节点，度与直径同为 $\log_2 N$ 且 $B_C = N$，但端口度随规模增长且平面投影长线交错。机群间接网络则以蝴蝶网（butterfly）和胖树（fat-tree，折叠 Clos 网，详见第 4.2.5 节）为代表：蝴蝶网路径唯一易发生内部冲突；胖树越靠近树根上行链路越宽以保持层间带宽守恒，用固定端口小交换芯片即可拼出无阻塞全对分带宽（$B_C = N$）与多路径负载均衡（如 NVSwitch 多 GPU 互连）。下表汇总了六类拓扑的定量指标。

[^354-balfour-cmesh06]: 四核集中式网格在多核芯片面积、功耗与延迟间的量化评估参见 James Balfour 与 William J. Dally 在国际超算大会（ICS 2006）发表的《Design Tradeoffs for Tiled CMP On-Chip Networks》。

| 拓扑结构（$N$ 终端，$k = \sqrt{N}$） | 路由器度 $d$（不含核口） | 网络直径 $D$（64 核值） | 单向对分通道 $B_C$（64 核值） | 64 核均匀流量单核上限（微片/周期） | 二维平面最长导线跨距与工程特征 |
|---|---|---|---|---|---|
| 双向环网（Ring） | $2$ | $\lfloor N/2 \rfloor$（32） | $4$（4） | $0.125$ | 跨距 $1L$ 至 $2L$，路由器极简，十余核后对分带宽迅速饱和 |
| 二维网格（2D Mesh） | $4$（边角 $2, 3$） | $2(k - 1)$（14） | $2k$（16） | $0.500$ | 跨距恒为 $1L$，契合二维硅片模块化拼块 |
| 朴素二维环面（2D Torus） | $4$ | $2\lfloor k/2 \rfloor$（8） | $4k$（32） | $1.000$ | 回环线长达 $(k-1)L$（64 核为 $7L$），长线延迟制约主频 |
| 折叠二维环面（Folded Torus） | $4$ | $2\lfloor k/2 \rfloor$（8） | $4k$（32） | $1.000$ | 奇偶交错把最长导线封顶于 $2L$，兼得高主频与双倍对分 |
| 超立方体（Hypercube，$n=\log_2 N$） | $\log_2 N$（6） | $\log_2 N$（6） | $N$（64） | $1.000$ | 平面投影最长跨距达 $(N/2)L$，度随规模增长不利固定端口设计 |
| 四核集中网格（4-way CMesh） | 网格 $4$（加 $4$ 核口） | $2(k/2 - 1)$（6） | $k$（8，双宽 16） | $0.250$（双宽 $0.500$） | 路由器减至 $N/4$（16 台），跳数减半并摊薄缓冲面积 |

下面的 `analyze_topology` 函数按节点规模核算上述拓扑指标：

```python
def analyze_topology(kind, n_nodes):
    """定量计算典型互连拓扑的节点度、直径、单向对分通道数、均匀流量单核上限与最长跨距。"""
    if kind == "ring":
        deg, diam, bi_links, max_span = 2, n_nodes // 2, 2, 1
    elif kind in ("mesh2d", "torus2d", "folded_torus2d"):
        k = int(math.isqrt(n_nodes))
        assert k * k == n_nodes
        if kind == "mesh2d":
            deg, diam, bi_links, max_span = 4, 2 * (k - 1), k, 1
        elif kind == "torus2d":
            deg, diam, bi_links, max_span = 4, 2 * (k // 2), 2 * k, k - 1
        else:
            deg, diam, bi_links, max_span = 4, 2 * (k // 2), 2 * k, 2
```

## 微片切分、虫孔交换流控与无死锁路由

选定拓扑后，片上网络按“报文、数据包、流控微片”三级粒度组织传输，如下图所示。协议层生成的逻辑报文（message，如 64 B 缓存行写回或 4 KiB DMA 数据块）由源端网络接口拆为可独立寻址的数据包（packet），再切分为定长的流控微片（flow control digit，简称 flit）[^354-flit-phit]。排在首位的头微片（head flit）携带目的坐标、虚通道号与优先级标签，负责沿途触发选路并开辟通路；随后的体微片（body flit）免带路由头，纯载有效净荷并沿已建通路鱼贯前行；末尾的尾微片（tail flit）携带结束标志，穿过交叉开关时当场释放该包占用的通路状态。

[^354-flit-phit]: 流控微片（flit）是缓冲槽位分配与信用计数的最小逻辑单元，物理传输微片（physical transfer digit，简称 phit）是导线单周期并行传输的比特数。片上金属布线充裕，常取 128 比特至 512 比特宽并行链路，直接令 1 枚流控微片对齐 1 枚物理微片。

![数据包切分为头、体、尾三级微片配合上下游信用流控闭环，以及存储转发与虫孔交换跨三跳的时空流水对比。](fig/switching_pipeline.svg){width=92%}

设单包长 $L$ 比特、微片宽 $W$ 比特，共切分为 $L_f = \lceil L / W \rceil$ 枚微片，跨越 $H$ 跳，单跳路由器流水过站耗时 $t_r$ 拍、导线每微片耗时 $t_l$ 拍（片上常为 1 拍）。三代交换机制在延迟与缓冲开销上呈阶梯演进。

第一代存储转发（store-and-forward，简称 SAF）要求每跳收齐整包 $L_f$ 枚微片后才向下一跳发送，零负载延迟呈跳数与包长的乘积关系 $T_{\text{SAF}} = H \cdot (t_r + L_f \cdot t_l)$，且每端口必须配备至少容纳整包 $L_f$ 枚微片的大容量静态随机存取存储器（static random-access memory，简称 SRAM）缓冲。第二代虚拟直通（virtual cut-through，简称 VCT）在头微片抵站且下游拥有整包空闲空间时即刻跨跳流水转发，头微片经 $H(t_r + t_l)$ 拍抵终点，余下 $L_f - 1$ 枚微片紧跟耗时 $(L_f - 1)t_l$ 拍收齐，零负载延迟降为加性关系 $T_{\text{VCT}} = H(t_r + t_l) + (L_f - 1)t_l$；但头微片受阻时整包体微片仍须全部卷缩进当前路由器，输入端口依旧需要整包深缓冲。

第三代虫孔交换（wormhole switching）[^354-dally-seitz87]是现代片上网络的主力机制。虫孔交换在无拥塞时同样享有微片级跨跳加性低延迟：

$$T_{\text{WH}} = H \cdot (t_r + t_l) + (L_f - 1) \cdot t_l,$$

同时把缓冲区分配与流控粒度下沉至微片级，每条输入队列仅需 4 至 8 枚微片的浅缓冲。代价是头微片遇堵停顿时，当前浅缓冲装不下后续体微片，整串微片只能原地冻结在沿途连续多台上游路由器内，阻塞解除前跨多跳占住物理链路。

[^354-dally-seitz87]: 虫孔交换及通道依赖图（CDG）无环充要死锁定理由 William J. Dally 与 Charles L. Seitz 在 1987 年《IEEE Transactions on Computers》论文《Deadlock-Free Message Routing in Multiprocessor Interconnection Networks》中确立。

为防止浅缓冲溢出丢包，相邻虫孔路由器采用前图右上的基于信用的流控（credit-based flow control）：上游维护等于下游空闲微片槽数的信用计数器，发 1 枚微片减 1，归零即停发；下游微片出队腾槽时经反向窄信号线回传信用加 1。设前向走线、下游仲裁出队触发信用及反向回传更新计数器的完整信用往返周转拍数为 $T_{\text{CRT}}$（片上典型值为 4 拍）。欲使链路每拍满速发 1 枚微片而不断流空等，下游最小无泡缓冲深度必须覆盖往返周转拍数，即 $B_{\min} = T_{\text{CRT}}$。下面的 `zero_load_latency_and_credits` 函数核算了三类交换的延迟与缓冲下限：

```python
def zero_load_latency_and_credits(hops, packet_bits, flit_bits=128,
                                  t_router=2, t_link=1, credit_rt_cycles=4):
    """对比存储转发、虚切通与虫孔交换的零负载延迟拍数及端口最小无泡缓冲微片深度。"""
    num_flits = (packet_bits + flit_bits - 1) // flit_bits
    saf_cycles = hops * (t_router + num_flits * t_link)
    pipelined_cycles = hops * (t_router + t_link) + (num_flits - 1) * t_link
    return {
        "num_flits": num_flits,
        "saf_cycles": saf_cycles,
        "vct_cycles": pipelined_cycles,
        "wormhole_cycles": pipelined_cycles,
        "saf_min_buf_flits": num_flits,
        "vct_min_buf_flits": num_flits,
        "wormhole_min_buf_flits": max(1, credit_rt_cycles),
    }
```

以 2048 比特（16 枚 128 比特微片）数据包跨 6 跳（单跳过站 2 拍、走线 1 拍、信用往返 4 拍）为例：存储转发耗时 108 拍且需 16 微片深缓冲，虫孔交换仅需 33 拍（提速 3.27 倍）且满速无泡缓冲降至 4 微片。

虫孔数据包跨多跳“占有且等待”通道的特征，在路由成环时会诱发永久停顿的路由死锁（routing deadlock），如下图所示。

![四个虫孔数据包顺时针占线互等形成的通道依赖死锁，以及维序路由与西向优先转弯模型的破环机理。](fig/cdg_turn_deadlock.svg){width=92%}

如上图左栏所示，四个两跳虫孔包分别占满通道 C0 至 C3 的浅缓冲，头微片又各自等待下一条顺时针正交通道腾出信用，形成 C0 等 C1、C1 等 C2、C2 等 C3、C3 等 C0 的循环等待闭环（同构于第 4.1 节互斥资源死锁）。以有向通道为顶点、路由允许的入出通道转接为有向边构造通道依赖图（channel dependency graph，简称 CDG），无逃逸通道的路由算法严格无死锁的充要条件是其通道依赖图完全无环。针对二维网格顺逆时针共 8 种 90 度正交转弯，存在三层递进破环方案。

第一层维序路由（dimension-order routing，二维即 XY 路由）规定数据包须先沿水平 X 维走至列偏移归零，再转垂直 Y 维赴终点，一举禁止北转东、北转西、南转东、南转西全部 4 种从 Y 到 X 的转弯，顺逆双环各断两处，硬件极简但路径唯一、无法绕开局部拥塞。需要指出，若拓扑升级为带首尾回环线的二维环面（2D torus），单靠维序先走 X 再走 Y 仍不足以彻底消除死锁，因为同一行或同一列内部的回环线本身就构成一维单向物理环路；此时需要在每个维度内引入两条虚拟通道并划定一条基准日期变更线（dateline），规定未跨越回环边界的数据包走低号虚通道、一旦跨越首尾回环边界即单向升入高号虚通道，从而将一维闭合圆环展开成有向无环螺旋线。

第二层转弯模型（turn model）[^354-glass-turn92]在不增加额外虚通道的前提下，于二维网格顺逆两环各精准剪断 1 种转弯：如上图右栏的西向优先（west-first）规定凡需往西走的包出发时必须先走完西向，一旦迈向东、北、南即终生禁再向西；全网仅禁止“北转西”与“南转西” 2 种转弯，保留 6 种转弯供向东半平面推进的流量动态自适应避堵（与之对称的还有禁止北转东与北转西的北向最后模型，以及禁止北转西与东转南的负向优先模型）。第三层基于 José Duato 定理引入逃逸虚通道（escape virtual channel）：自适应虚通道组放开全部 8 种转弯自由选路，同时单设至少 1 条严格运行无环 XY 路由的逃逸虚通道供超时受阻包滑入排空，兼得全自适应选路与全局零死锁。下面的 `has_cdg_cycle` 核心片段用拓扑排序判定给定转弯集是否含环：

[^354-glass-turn92]: 西向优先等三类最小禁转弯破环模型参见 Christopher J. Glass 与 Lionel M. Ni 在 ISCA 1992 发表的《The Turn Model for Adaptive Routing》；无环逃逸虚通道定理参见 José Duato 在 1993 年《IEEE TPDS》发表的论文。

```python
    for node in list(in_map.keys()):
        for c_in in in_map[node]:
            for c_out in out_map[node]:
                d_in, d_out = c_in[2], c_out[2]
                if d_out == opp[d_in]:
                    continue
                if d_in == d_out or (d_in, d_out) in allowed_turns:
                    adj[c_in].append(c_out)
                    indeg[c_out] += 1
    q = collections.deque(ch for ch, deg in indeg.items() if deg == 0)
    visited = 0
    while q:
        u = q.popleft()
        visited += 1
        for v in adj[u]:
            indeg[v] -= 1
            if indeg[v] == 0:
                q.append(v)
    return visited < len(channels)
```

在 $3 \times 3$ 网格上检验可知，放开 8 种转弯或仅禁 1 种转弯时拓扑排序无法消去全部通道，返回 `True`（存在环路）；XY 四转弯与西向优先六转弯则全部消去并返回 `False`（严格无环）。

## 虚通道路由器微结构与流量饱和渐近墙

解决了无死锁选路后，单队列虫孔路由器仍受困于严重折损吞吐的队头阻塞（head-of-line blocking，简称 HoL 阻塞）。若每个物理输入端口仅设一条先进先出（first-in first-out，简称 FIFO）队列，如下图所示，当队头包 A 因东输出口信用归零而停顿时，紧随其后欲去往空闲北输出口的包 B 也被挡在同一管道内无法参与开关仲裁，令空闲北口空转饥饿（单 FIFO 大交叉开关在均匀流量下的极限饱和吞吐仅约 $2 - \sqrt{2} \approx 58.6\%$）。

![单先进先出队列中的队头阻塞现象，以及多虚拟通道时分复用单条物理链路并发转发与隔离协议虚拟网络的原理。](fig/virtual_channel_hol.svg){width=92%}

William J. Dally 提出的虚拟通道（virtual channel，简称 VC，常称虚通道）[^354-dally-vc92]将逻辑缓冲队列与物理传输导线解耦：单条物理入线在路由器内扇出至多条并列的独立浅缓冲队列（如上图右栏的 VC0 与 VC1），各自独立维护路由状态与下游信用。包 A 在 VC0 等待东口信用期间，随后入站的包 B 分流进入 VC1，在下一拍开关仲裁中越过停顿的 VC0 直通空闲北口，在单条物理导线上实现细粒度时分复用超车。下面的 `simulate_hol_vs_vc` 仲裁循环定量复现了该收益：

[^354-dally-vc92]: 虚拟通道解耦逻辑缓冲状态与物理导线以消除队头阻塞的经典研究参见 William J. Dally 在 1992 年《IEEE TPDS》发表的《Virtual-Channel Flow Control》。

```python
        east_ready = (cycle % east_period) == 0
        for offset in range(num_vcs):
            vid = (rr_ptr + offset) % num_vcs
            if not vcs[vid]:
                continue
            dst, t_in = vcs[vid][0]
            if dst == "N" or (dst == "E" and east_ready):
                vcs[vid].popleft()
                if cycle < active_window:
                    active_done += 1
                if dst == "N":
                    north_latencies.append(cycle - t_in + 1)
                rr_ptr = (vid + 1) % num_vcs
                break
```

当东输出口每 6 拍仅接纳 1 枚微片、北输出口每拍畅通时，单 FIFO 活跃注入期吞吐仅 0.50 微片/周期、北向平均排队达 23.5 拍；切分为双虚通道后，活跃期吞吐升至 0.8333 微片/周期（提升 66.7%），北向平均延迟回落至 1.0 拍基准。

多虚通道同时还用于根除高层缓存一致性协议（第 3.3 节）的跨层协议死锁。即便底层采用无环 XY 路由，若读请求（Request）与数据响应（Response）共用同一条虚通道，当主存控制器的接收槽位（例如容量为 2 笔事务）已被早先到达的读请求填满、必须先把已读出的缓存行封装成数据响应包发往片上网络才能腾槽接纳新请求，而连接主存的网络缓冲队列恰在此时又被后续涌来的新读请求彻底塞满并等待主存接收时，主存控制器与片上网络便会在接口处形成双向循环死等，无任何一笔响应能够完成交付。商用多核互连（如 Arm AMBA 5 CHI 与 RISC-V 生态开源的 TileLink）将多虚通道静态划分为严格隔离的虚拟网络（virtual network，简称 VN），如 VN0 专载主存请求、VN1 专载缓存间窥探转发、VN2 专载最终数据响应与确认，并强制所有计算核终端的网络接口无条件持续消费排空最高等级 VN2 中的响应数据包（严禁在处理响应时反向等待低等级新请求）。由于最高等级 VN2 出口始终畅通，主存积压的响应包总能顺利注入 VN2 排空并释放内部槽位，进而逐级疏通窥探与请求队列，自顶向下彻底切断跨端点协议死锁环。

整合多虚通道队列、选路与仲裁器即构成五端口片上虚通道路由器微结构[^354-peh-dally01]，如下图所示。

[^354-peh-dally01]: 虚通道路由器五级流水时序模型与投机交叉开关分配架构参见 Li-Shiuan Peh 与 William J. Dally 在 HPCA 2001 发表的《A Delay Model and Speculative Architecture for Pipelined Routers》。

![五端口虚通道路由器的数据通路与仲裁微结构，以及借前瞻路由和投机开关分配将五级流水压缩至二拍过站的过程。](fig/router_pipeline.svg){width=92%}

经典微结构按上图下半部第一行的五级硬件流水推进，前两级仅头微片执行一次，后三级由每枚微片逐拍执行。第一级路由计算（route computation，简称 RC）由头微片比对目的坐标算出输出端口方向。第二级虚通道分配（virtual-channel allocation，简称 VA）为头微片申请绑定目标输出端口下游一条空闲的输出虚通道号 `out_vc`，后续体微片与尾微片直接沿用该映射。第三级交叉开关分配（switch allocation，简称 SA）通常采用面积紧凑的两阶段可分离仲裁器（separable allocator）每拍求解开关匹配：假设路由器有 $P = 5$ 个物理端口、每端口设 $V$ 条虚通道，第一阶段先在每个物理输入端口内部用 $V:1$ 轮询仲裁器从握有合法 `out_vc` 且下游信用大于 0 的就绪虚通道中选出 1 名输入代表（确保同一物理入线每拍至多送出 1 枚微片），第二阶段再在每个物理输出端口处用 $P:1$ 轮询仲裁器从争抢该出线的不同方向输入代表中选出 1 名最终获胜者，生成当拍 $5 \times 5$ 开关无冲突一对一配对。第四级交叉开关穿越（switch traversal，简称 ST）推动获胜微片穿过宽位宽多路选择器交叉开关矩阵，扣减下游信用并向上一跳回传腾槽信用。第五级链路穿越（link traversal，简称 LT）驱动微片跨分段金属线锁存进下一跳缓冲。

为避免四拍过站加一拍走线拖慢访存，高性能路由器普遍实施两项流水压缩。一是前瞻路由（lookahead routing，又称下一跳路由计算 NRC），在上一跳过站时并行预算出头微片抵达下一跳后的目标输出方向随包携带，入站即省去首拍串行 RC。二是投机交叉开关分配（speculative switch allocation），让正在申请 VA 的头微片同拍乐观投机参与 SA（赋予已获 `out_vc` 的非投机请求更高优先级以防浪费带宽，VA 落败则仅作废投机结果下拍重试），从而把单跳过站压缩至 2 拍。

综合拓扑对分、虫孔流水与多虚通道仲裁后，64 核网络在均匀随机流量下的负载延迟曲线如下图所示。

![六十四核均匀随机流量下双向环网、单队列网格、多虚通道网格与折叠环面的平均排队延迟及对分饱和渐近墙。](fig/load_latency_wall.svg){width=88%}

轻载区几乎无排队冲突，平均延迟收敛于由平均跳数决定的平坦零负载下限 $T_0$（折叠环面最低、二维网格次之、环网最高）。随单核注入率 $\lambda$ 攀升逼近饱和容量，缓冲排队延迟呈双曲线陡增并撞上垂直渐近墙：64 核环网在 0.125 前率先饱和；单队列网格受队头阻塞拖累在 0.29 附近提前失速，引入多虚通道后饱和拐点大幅右移逼近 0.50 的对分理论上限；折叠环面多虚通道则把低延迟工作区间进一步延伸至 0.70 微片/周期以上。

## 无缓冲偏转路由与异构端到端服务质量

在百核芯片实测中，片上网络功耗可占全芯片的 20% 至 36%，其中多端口输入虚通道缓冲连同分配器常占据单台路由器 30% 至 60% 的硅面积与静态漏电；而通用多核经私有缓存过滤后的日常平均注入率常低于 0.15 微片/节点/周期，大量缓冲长期空置漏电。为此，Thomas Moscibroda、Chris Fallin 与 Onur Mutlu 等人提出无缓冲偏转路由（bufferless deflection routing，代表为 BLESS 与低复杂度 CHIPPER）[^354-fallin-chipper11]，彻底砍掉输入虚通道队列（仅留 1 拍同步锁存器）与反向信用线，其选路原理与异构芯片服务质量架构如下图所示。

[^354-fallin-chipper11]: 无缓冲偏转路由承袭自分布式热土豆路由（hot-potato routing），片上零丢包条件与黄金数据包防活锁微结构详见 Thomas Moscibroda 与 Onur Mutlu 在 ISCA 2009 发表的 BLESS 论文及 Chris Fallin 等人在 HPCA 2011 发表的 CHIPPER 论文。

![无缓冲热土豆偏转路由配合黄金数据包消除活锁，以及异构片上网络从源端限流到主存协同的三级服务质量闭环。](fig/deflection_hetero_qos.svg){width=92%}

无缓冲路由器实现“零队列且零丢包”，依托网格内部路由器入端口数与出端口数严格相等（4 入 4 出）的对称性：剔除抵达终点的弹出微片，且仅在有空余出端口时才放行本地新微片入网，每拍需离站的在途微片至多 4 枚，必定人人有出端口可走。如上图左栏所示，两枚微片 P1 与 P2 同拍争抢缩短曼哈顿距离的有效近路（productive port）东口时，高优先级的 P1 走东口近路，落败的 P2 当拍被热土豆式“偏转”（deflect）推向空闲北口绕远前行，各微片独立携序号并在终点网络接口重组。为了进一步缩短单拍路由关键路径，CHIPPER 甚至用两级级联的 $2 \times 2$ 置换偏转网络（permutation deflection network）取代传统全局交叉开关与两阶段分配器，每个 $2 \times 2$ 基本块仅需比较两枚入站微片谁具有黄金头衔并各自独立选路，便能以极小门延迟完成四端口无冲突偏转置换。与之相伴的工程折中十分鲜明：在注入率低于 0.20 微片/周期的轻中负载通用多核应用中，无缓冲路由器延迟接近带缓冲虚通道路由器且节省逾三成路由器功耗；但在高强度连续突发流量下，频繁偏转绕行会消耗额外链路带宽，使其最大饱和吞吐率较深缓冲多虚通道路由器下降约 25% 至 35%。

为防止低优先级微片在重载下反复遭偏转而陷入网内无限兜圈的活锁（livelock），同时避免对宽时间戳做每拍全排序拉长关键路径，CHIPPER 采用“黄金数据包”（golden packet）周期轮转机制：全网按 $2D$ 拍纪元轮流指定唯一一个 `(源节点, 包槽号)` 为黄金数据包，路由器仅凭相等比较器便赋予其最高选路权，保证其绝不偏转并在至多直径 $D$ 跳内必达终点；黄金头衔遍历全网，从而严格封顶所有微片的最坏滞留时间。下面的 `simulate_bufferless_deflection` 核心片段展示了黄金优先与偏转选路逻辑：

```python
        for (rx, ry), flits in at_router.items():
            flits.sort(key=lambda f: (0 if f["pid"] == golden_pid else 1, f["t0"], f["pid"]))
            used_ports = set()
            for f in flits:
                cur_dist = abs(f["dst"][0] - rx) + abs(f["dst"][1] - ry)
                valid, productive = [], []
                for name, dx, dy in dirs:
                    nx, ny = rx + dx, ry + dy
                    if 0 <= nx < grid_k and 0 <= ny < grid_k and name not in used_ports:
                        valid.append((name, nx, ny))
                        if abs(f["dst"][0] - nx) + abs(f["dst"][1] - ny) < cur_dist:
                            productive.append((name, nx, ny))
                chosen = productive[0] if productive else valid[0]
                if not productive:
                    deflections += 1
                used_ports.add(chosen[0])
                next_flight.append({**f, "x": chosen[1], "y": chosen[2]})
```

在现代异构多核 SoC 中，同一张片上网络需要同时承载乱序 CPU 末级缓存缺失读、显示音频等时流等尾延迟极度敏感型流量，以及 GPU、神经网络处理器（neural processing unit，简称 NPU）与 DMA 连续喷涌的带宽密集型洪流。无差别轮询下，加速器微片洪流会填满沿途共享缓冲，将 CPU 缓存缺失尾延迟推高数倍。为此，商用异构互连普遍部署前图右栏的三级端到端服务质量（quality of service，简称 QoS）闭环[^354-grot-kilonoc11]。

[^354-grot-kilonoc11]: 异构片上网络的源端令牌桶限流、时间分批（batching）防饿死仲裁及主存端到端协同机制参见 Boris Grot 等人在 ISCA 2011 发表的《Kilo-NOC》及 Arm《AMBA 5 CHI Architecture Specification》。

第一级在加速器源端网络接口实施硬件令牌桶限流（token-bucket throttling），每拍按配额速率 `bucket_rate` 补令牌、桶深 `bucket_burst` 限制突发，令牌耗尽时将流量拦在加速器本地而不侵占公共网络缓冲（并可按 CPU 缺失延迟动态调速）。第二级在共享路由器内为 CPU 缺失读设高优先级快车道虚通道优先仲裁过站，同时叠加年龄权重或时间分批调度（旧时间窗批次排空前禁新包无限插队）防止后台流量饿死。第三级将头微片携带的 4 比特服务质量标签（如 `AxQOS`）全程透传至动态随机存取存储器（dynamic random-access memory，简称 DRAM）主存控制器，优先开页服务高紧急度 CPU 缺失读，消除末端优先级反转。下面的 `simulate_hetero_qos` 核心片段对比了该调控逻辑：

```python
        if enable_qos:
            tokens = min(bucket_burst, tokens + bucket_rate)
            while gpu_ni_q and tokens >= 1.0:
                gpu_vc_q.append(gpu_ni_q.popleft())
                tokens -= 1.0
            if cpu_q:
                cpu_lats.append(cyc - cpu_q.popleft() + 1)
            elif gpu_vc_q:
                gpu_vc_q.popleft()
                gpu_done += 1
```

在 GPU 连续 40 拍突发期间，未开启管控时 CPU 缓存缺失最坏排队达 43 拍；启用源端令牌桶与高优虚通道后，CPU 缺失读最坏排队压回 1 拍零等待基准，同时 GPU 仍利用空闲周期高效传完 54 枚微片。本节建立的拓扑对分守恒界、虫孔信用流控、通道依赖破环、多虚通道隔离与端到端服务质量机制，直接延伸为第 4.2.5 节无损数据中心网络与第 8 章大模型集群高速多 GPU 互连的共同基石。

## 参考来源

| 文献 / 手册 / 课程名称 | 作者或机构（年份） | 本节核实采用的机制与定量事实 |
|---|---|---|
| 《Principles and Practices of Interconnection Networks》及 DAC 论文《Route Packets, Not Wires, On-Chip Interconnection Networks》 | William J. Dally, Brian Towles（2004 / 2001） | 片上分段短导线数据包网络替代全局长连线原则、拓扑对分带宽上界推导、折叠环面 $2L$ 跨距布局与信用往返缓冲下限 |
| 《On-Chip Networks》（第 2 版，Synthesis Lectures on Computer Architecture） | Natalie Enright Jerger, Tushar Krishna, Li-Shiuan Peh（2017） | 片上网络三级微片切分、前瞻路由压缩流水线、缓存一致性请求与响应虚拟网络（VN）协议级死锁隔离 |
| 《Deadlock-Free Message Routing in Multiprocessor Interconnection Networks》（IEEE TC）与《Virtual-Channel Flow Control》（IEEE TPDS） | William J. Dally, Charles L. Seitz（1987）；William J. Dally（1992） | 虫孔交换跨跳占线特征、通道依赖图（CDG）无环充要死锁定理、多虚拟通道解耦物理链路消除单 FIFO 队头阻塞 |
| 《The Turn Model for Adaptive Routing》（ISCA）与《A New Theory of Deadlock-Free Adaptive Routing in Wormhole Networks》（IEEE TPDS） | Christopher J. Glass, Lionel M. Ni（1992）；José Duato（1993） | 二维网格 8 种正交转弯裁剪、西向优先仅禁 2 种转弯保留部分自适应选路、无环逃逸虚通道支持全自适应无死锁路由 |
| 《A Delay Model and Speculative Architecture for Pipelined Routers》（HPCA）与《Design Tradeoffs for Tiled CMP On-Chip Networks》（ICS） | Li-Shiuan Peh, William J. Dally（2001）；James Balfour, William J. Dally（2006） | 虚通道路由器 RC/VA/SA/ST/LT 五级流水与投机开关分配压缩、四核集中式网格（CMesh）跳数与面积折中 |
| 《A Case for Bufferless Routing in On-Chip Networks》（ISCA）、《CHIPPER》（HPCA）与《Kilo-NOC》（ISCA）及《AMBA 5 CHI Architecture Specification》 | Thomas Moscibroda, Chris Fallin, Boris Grot, Onur Mutlu 等（2009 / 2011）；Arm | 无缓冲热土豆偏转路由零丢包对称性、黄金数据包轮转消除偏转活锁、异构 SoC 源端令牌桶限流与 `AxQOS` 主存协同 |
