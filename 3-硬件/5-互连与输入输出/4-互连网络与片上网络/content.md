# 互连网络与片上网络

在第 3.5.3 节介绍的总线与交叉开关互连中，当片上系统（system-on-chip，简称 SoC）仅集成四至八颗处理器核心与少量外设时，分层高级可扩展接口（Advanced eXtensible Interface，简称 AXI）总线配合局部全连接交叉开关（crossbar）足以提供低延迟带宽。然而随着现代多核中央处理器（central processing unit，简称 CPU）、图形处理器（graphics processing unit，简称 GPU）与人工智能张量加速器将单芯片计算核、末级缓存分片（slice）及主存控制器推升至数十乃至上百个节点，集中式交叉开关同时撞上两道物理高墙。第一道墙是开关矩阵交叉点数按 $O(N^2)$ 二次方膨胀，在 `64` 端口与 `256` 位宽下仅多路选择器阵列与仲裁走线便会吞噬惊人硅面积；第二道墙是在纳米工艺下，晶体管开关延迟持续缩短，横跨整颗芯片（边长 `10 mm` 至 `25 mm`）的全局金属长线却因电阻电容（RC）乘积随线长平方增长而无法在单时钟周期内收敛。如何在十余核至百核规模上告别拉通全局专用长导线的思路，改用规则分段短导线组成的数据包交换片上网络（network-on-chip，简称 NoC）承托高吞吐、无死锁、低缓冲功耗且兼顾异构服务质量（quality of service，简称 QoS）的片上通信，正是本小节探讨的核心问题。

为避免口径歧义，本小节预先明确三点约定。第一，拓扑上严格区分“直接网络”（direct network，每台路由器均本地挂接计算核或存储分片，如二维网格与环面）与“间接网络”（indirect network，内部多级交换机仅负责转发而不直接挂接终端，如胖树与蝴蝶网）；第二，对分切面计量上明确区分“对分双向物理链路数” $L_{\text{cut}}$ 与“对分单向通道数” $B_C$（每条全双工双向链路含两条反向单向通道，满足 $B_C = 2 L_{\text{cut}}$）；第三，配套仓库 `code/noc_sim.py` 为剥离晶体管时序细节、精确刻画拓扑指标、虫孔流水延迟、通道依赖死锁检测、多虚通道仲裁与无缓冲偏转调度的教学周期级模型。全节按四步脉络递进展开，整体逻辑结构如下图所示。

![本小节的逻辑结构导图。围绕众核与异构芯片如何摆脱全局长导线与交叉开关瓶颈并兼顾高吞吐、无死锁与低功耗服务质量这一核心问题，依次剖析互连拓扑四维指标与折叠环面布线、虫孔交换信用流控与无死锁转弯路由、虚通道路由器五级压缩流水线，以及无缓冲热土豆偏转路由与异构端到端服务质量调度。](fig/roadmap.svg){width=94%}

第一部分将阐明“传输数据包替代拉通全局导线”的设计哲学，建立节点度、网络直径、平均跳数与对分带宽四项图论指标，定量对比环网、二维网格、二维环面及折叠环面、超立方体、胖树与集中式网格的工程取舍。

第二部分将拆解报文、数据包与头体尾三级流控微片（flit）切分，对比存储转发、虚切通与虫孔交换的零负载延迟与缓冲开销，核算信用流控往返缓冲下限，并借通道依赖图揭示环形死锁成因及维序路由、转弯模型与逃逸虚通道破环机制。

第三部分将拆解片上网络路由器微结构，剖析路由计算、虚通道分配、交叉开关仲裁、开关穿越与链路穿越五级流水线及其前瞻投机压缩技术，阐明多虚通道如何化解队头阻塞并隔离缓存一致性请求与响应协议级死锁。

第四部分将直面片上输入缓冲占据显著面积与静态功耗的瓶颈，介绍无缓冲热土豆偏转路由与黄金数据包防活锁机制，并探讨异构多核 SoC 中源端令牌桶限流、年龄分批仲裁与主存控制器协同的端到端服务质量保障。

读完本小节，读者应当能够解释十余核以上转向片上网络的物理动因，计算典型拓扑的节点度、直径、对分带宽与折叠环面跨距；能够推演存储转发与虫孔交换的零负载延迟及信用往返缓冲深度，运用通道依赖图分析维序路由与西向优先转弯模型如何消除死锁；能够勾勒虚通道路由器五级流水线，阐明多虚通道消除队头阻塞与协议类死锁的机理；能够说明无缓冲偏转路由与黄金数据包防饿死规则，并设计兼顾延迟敏感核与突发带宽加速器的片上网络服务质量方案（正文末尾附有简明参考解答，供学完对照自检）。

## 从交叉开关瓶颈到互连网络拓扑度量

2001 年，William J. Dally 与 Brian Towles 提出奠定现代片上互连体系的原则“传输数据包，而非拉通全局导线”（Route packets, not wires）[^dally-dac01]。与铺设专属长连线或大交叉开关的做法不同，片上网络在二维硅片金属层上铺设长度均一、仅连接相邻模块（tile）的分段短导线，并在模块交界处部署微型片上路由器（router）。处理器末级缓存一致性消息（第 3.3 节）或直接内存访问（DMA，第 3.5.2 节）突发事务由本地网络接口（network interface，简称 NI）打包注入路由器，经多跳接力抵达目标节点。分段短导线令单跳传输稳定收敛在单个高频周期内，多条不相交链路得以并发复用金属布线资源。

[^dally-dac01]: 片上网络“传输数据包替代拉通全局导线”的论证由 William J. Dally 与 Brian Towles 在 2001 年设计自动化大会（DAC）论文《Route Packets, Not Wires, On-Chip Interconnection Networks》中提出；完整互连网络理论参见二人合著教材《Principles and Practices of Interconnection Networks》。

衡量互连网络拓扑（topology）的优劣取决于相互制约的四项指标。第一项是节点度（node degree，记作 $d$），指单台路由器连接邻近路由器的双向端口数（计入本地核端口后内部开关基数 radix 为 $d + 1$，集中挂接 $c$ 核时为 $d + c$），直接决定路由器端口缓冲与内部交叉开关的硅面积与功耗。第二项是网络直径（network diameter，记作 $D$），即任意两节点间最短路径跳数的最大值，决定最坏跳数上限。第三项是平均跳数（average hop count，记作 $H_{\text{avg}}$），既决定零负载平均通信延迟，也同单包动态翻转能耗成正比。

第四项是对分宽度与对分带宽（bisection width and bisection bandwidth），决定全网均匀随机通信吞吐天花板。将 $N$ 节点网络等分为左右各 $N/2$ 节点的两半，所有切法中被切断的最少单向通道总数称为对分通道宽度 $B_C$（切面切断 $L_{\text{cut}}$ 条双向链路时 $B_C = 2 L_{\text{cut}}$）。设单条单向通道带宽为 $b$（位宽 $W$、频率 $f$ 时 $b = W \cdot f$，按每拍 `1` 微片归一化则 $b = 1\ \text{flit/cycle}$），全网双向总对分带宽为 $B_B = B_C \cdot b$。在均匀随机流量（每个源节点以速率 $\lambda$ 注入并等概率 $1/N$ 发往含自身在内的 $N$ 个节点）下，左右半区各有 $N/2$ 个节点把 $1/2$ 的注入流量发往对侧，双向跨越切面的总负载为 $2 \times \frac{N}{2} \times \frac{\lambda}{2} = \frac{N \lambda}{2} \le B_B$，由此导出单节点最大可持续注入吞吐上限为

$$\lambda_{\max} = \min\!\left(b,\ \frac{2 B_B}{N}\right) = \min\!\left(b,\ \frac{4 L_{\text{cut}} \cdot b}{N}\right).$$

围绕这四项指标，工业界演化出六类主流拓扑，其二维平面映射与折叠布线优化如下图所示。

![二维平面直接网络对分切面、集中式网格与二维环面折叠布线对比图。左栏上半部展示 4x4 二维网格的对分切面（切断 4 条双向链路，单向通道数为 8）与直径路径（6 跳），下半部对比 4 核共享 1 台路由器的集中式网格（CMesh）与胖树间接多级网；右栏对比朴素环面横跨整行的首尾长回环线与折叠环面（Folded Torus）奇偶交错排布将最长连线压缩至 2 倍模块间距的机理。](fig/topologies_folded.svg){width=94%}

双向环网（Ring）每节点仅连左右两邻（$d = 2$），开销极省，曾用于 `8` 至 `12` 核桌面处理器。但其直径按 $D = \lfloor N/2 \rfloor$ 线性增长，且对分切面恒只切断 `2` 条双向链路（$B_C = 4$），`64` 核下均匀流量单核上限跌至 `0.125` 微片每拍，逾十余核后迅速饱和。

升至二维平面即得到众核芯片广泛采用的 $\sqrt{N} \times \sqrt{N}$ 二维网格（2D Mesh，如 Intel Xeon Scalable 网格互连）。如前图左上所示，内部路由器连东、西、南、北四邻（$d = 4$），天然契合矩形硅片平面，所有物理连线仅跨 `1` 个模块间距（`1L`），极易模块化拼块（tiling）。代价是边角不对称，直径为 $D = 2(\sqrt{N} - 1)$，均匀流量平均跳数为 $\frac{2}{3}(\sqrt{N} - \frac{1}{\sqrt{N}}) \approx \frac{2}{3}\sqrt{N}$，对分切面切断 $\sqrt{N}$ 条双向链路（$B_C = 2\sqrt{N}$）。

在二维网格每行与每列首尾各补一条回环线，便成为完全对称的二维环面（2D Torus），将直径减半至 $D = 2\lfloor \sqrt{N}/2 \rfloor$，同时把对分双向链路翻倍至 $2\sqrt{N}$（$B_C = 4\sqrt{N}$），均匀流量吞吐上限整整翻倍。但如前图右上所示，朴素环面的首尾回环线（如 `R0` 连 `R3`）须横跨整颗芯片达 $(\sqrt{N} - 1)L$，高昂 RC 延迟会拖慢全网主频。前图右下所示的“折叠环面”（Folded Torus）按 `R0, R1, R3, R2` 奇偶交错重排各行列物理坐标，把横跨整芯片的长回环线转化为均匀跨越 `2` 个模块间距（`2L`）的短跳线，在不损失拓扑优势的同时恢复了高频时序。

向高维或间接多级拓展还可获得更低直径。超立方体（Hypercube，$N = 2^n$）将 $n = \log_2 N$ 位编号仅差 `1` 比特的节点相连，度与直径同为 $\log_2 N$，对分通道达 $B_C = N$；但度随规模增长且二维平面投影长线交错，多见于机柜间互连。间接多级网络代表为蝴蝶网（Butterfly）与胖树（Fat-Tree，折叠 Clos 网，详见第 4.2.5 节）。蝴蝶网以小基数交换机经对数级连接终端，但源目路径唯一易受内部冲突制约；胖树越靠近树根上行链路越宽（层间总带宽守恒），用固定端口小交换机拼出全对分无阻塞带宽（$L_{\text{cut}} = N/2$）与多路径负载均衡，广泛用于多 GPU 交换芯片（如 NVSwitch）与集群。在单芯片内，前图左下的集中式网格（Concentrated Mesh，简称 CMesh）[^balfour-cmesh]让邻近 `4` 核共享 `1` 台路由器，把 `64` 核芯片路由器减至 `16` 台、跨路由器直径从 `14` 跳缩至 `6` 跳，有效摊薄面积与跳数延迟。下表汇总了六类拓扑在一般规模 $N$（$k = \sqrt{N}$）及 `64` 核下的定量指标。

[^balfour-cmesh]: 集中式网格在多核芯片面积、功耗与延迟间的量化评估参见 James Balfour 与 William J. Dally 在 ICS 2006 发表的《Design Tradeoffs for Tiled CMP On-Chip Networks》。

| 拓扑类型（$N$ 端点，$k = \sqrt{N}$） | 路由器度 $d$（不含核口） | 网络直径 $D$（`64` 核值） | 单向对分通道数 $B_C$（`64` 核值） | `64` 核均匀流量单核上限（微片/拍） | 二维平面最长导线跨距与工程特征 |
|---|---|---|---|---|---|
| 双向环网（Ring） | $2$ | $\lfloor N/2 \rfloor$（`32`） | $4$（`4`） | `0.125` | 跨距 `1L` 至 `2L`，路由器极简，十余核后带宽迅速饱和 |
| 二维网格（2D Mesh） | $4$（边角 $2, 3$） | $2(k - 1)$（`14`） | $2k$（`16`） | `0.500` | 跨距恒为 `1L`，契合二维硅片模块化拼块 |
| 朴素二维环面（2D Torus） | $4$ | $2\lfloor k/2 \rfloor$（`8`） | $4k$（`32`） | `1.000` | 回环线长达 $(k-1)L$（`7L`），长线 RC 延迟制约主频 |
| 折叠二维环面（Folded Torus） | $4$ | $2\lfloor k/2 \rfloor$（`8`） | $4k$（`32`） | `1.000` | 奇偶交错将最长线封顶于 `2L`，兼得高主频与双倍对分 |
| 超立方体（Hypercube，$n=\log_2 N$） | $\log_2 N$（`6`） | $\log_2 N$（`6`） | $N$（`64`） | `1.000` | 平面投影跨距随规模扩张，度随核数增长不利固定端口设计 |
| 四核集中网格（4-way CMesh） | 网格 $4$（加 $4$ 核口） | $2(k/2 - 1)$（`6`） | $k$（双倍线宽时 `16`） | `0.250`（双倍线宽时 `0.500`） | 路由器减至 $N/4$（`16` 台），跳数减半并摊薄缓冲面积 |

配套代码 `code/noc_sim.py` 中的 `analyze_topology` 实现了上述指标核算，并在 `code/test.py` 中完成了 `64` 核验证。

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

## 报文切分、虫孔交换流控与无死锁路由

选定拓扑后，片上网络按下图左上所示的“报文、数据包、流控微片”三级粒度组织传输。协议层生成的报文（message，如 `64 B` 缓存行写回或 `4 KiB` DMA 数据块）由网络接口拆为独立寻址的数据包（packet），再切分为定长的流控微片（flow control digit，简称 flit）[^flit-phit]。排在首位的头微片（head flit）携带目的坐标、虚通道号与服务质量标签，负责沿途触发路由并开辟通路；随后的体微片（body flit）免带路由头，纯载有效净荷并沿既定通路鱼贯前行；末尾的尾微片（tail flit）置位结束标志，穿过路由器时当场释放该包占用的通路状态。物理层单周期并行传输的比特数称物理微片（physical transfer digit，简称 phit），片上金属线宽充裕（常取 `128 bit` 至 `512 bit`），通常直接令 `1` 个流控微片对齐 `1` 个物理微片。

[^flit-phit]: 流控微片（flit）是缓冲分配与信用流控的最小逻辑单元，物理微片（phit）是导线单拍传输的硬件位宽单元。板级高速串行链路受引脚限制常需多拍拼出 `1` 个流控微片，片上宽并行导线则常令二者一比一对齐。

![微片三级切分、信用流控、存储转发与虫孔交换流水延迟对比及通道依赖死锁破环图。左栏上半部展示数据包切分为头、体、尾微片及上下游信用（Credit）扣减返还闭环，下半部用时空流水图对比跨 3 跳传 4 微片包时存储转发的乘积延迟与虫孔交换的加性流水延迟；右栏上半部展示 4 个虫孔包顺时针占线互等形成的通道依赖闭环死锁，下半部对比 XY 维序路由禁止 4 种转弯与西向优先模型仅禁止 2 种转弯的破环机理。](fig/wormhole_deadlock.svg){width=94%}

设单包长 $L$ 比特、微片宽 $W$ 比特（共 $L_f = \lceil L / W \rceil$ 枚微片），跨越 $H$ 跳，单跳路由器流水耗时 $t_r$ 拍、导线每微片耗时 $t_l$ 拍（片上常为 `1` 拍），三类交换机制在延迟与缓冲上差异悬殊。

第一类存储转发（Store-and-Forward，简称 SAF）要求每跳收齐整包 $L_f$ 枚微片后才向下一跳发送，零负载延迟为乘积关系 $T_{\text{SAF}} = H \cdot (t_r + L_f \cdot t_l)$，且每端口须配整包深度大容量静态随机存取存储器（SRAM）缓冲。第二类虚切通（Virtual Cut-Through，简称 VCT）在头微片抵站且下游有整包空位时即刻跨跳流水转发，头微片经 $H(t_r + t_l)$ 拍抵终点，余下 $(L_f - 1)$ 枚微片紧跟耗时 $(L_f - 1)t_l$ 拍，延迟降至加性关系 $T_{\text{VCT}} = H(t_r + t_l) + (L_f - 1)t_l$；但受阻时整包须卷缩进当前路由器，端口仍须预留整包深缓冲。

第三类正是现代片上网络主力方案虫孔交换（Wormhole Switching）[^dally-seitz87]。虫孔交换在无拥塞时与虚切通同享微片级流水低延迟

$$T_{\text{WH}} = H \cdot (t_r + t_l) + (L_f - 1) \cdot t_l,$$

却将缓冲与流控下沉至微片级，每输入队列仅需 `4` 至 `8` 枚微片的浅缓冲。代价是头微片受阻停顿时，单台浅缓冲装不下后续体微片，整串微片只能原地停在沿途多台上游路由器内，阻塞解除前跨多跳占住物理链路。

[^dally-seitz87]: 虫孔交换及通道依赖图（CDG）无环充要死锁定理由 William J. Dally 与 Charles L. Seitz 在《IEEE Transactions on Computers》（1987 年）论文《Deadlock-Free Message Routing in Multiprocessor Interconnection Networks》中确立。

为严防浅缓冲溢出丢包，相邻虫孔路由器采用前图左上的信用流控（credit-based flow control）。上游维护下游缓冲空槽信用计数，发微片减 `1`、归零停发；下游微片出队时经反向信号线回传信用加 `1`。欲使链路满速每拍发 `1` 枚微片且不断流，下游最小无泡缓冲深度 $B_{\min}$ 须覆盖信用往返周转拍数 $T_{\text{CRT}}$（含前向走线、下游出队触发信用及反向信用回传生效拍数，典型值为 `4` 拍即 `4` 微片深度）。配套代码 `code/noc_sim.py` 中的 `zero_load_latency_and_credits` 核算了该对比。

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

如 `code/test.py` 所示，`16` 微片包（`2048 bit`）跨 `6` 跳时，存储转发需 `108` 拍与 `16` 微片缓冲，虫孔交换仅需 `33` 拍（快 `3.27` 倍）且无泡缓冲压至 `4` 微片。

虫孔跨跳占线特征在路由成环时会诱发死锁（deadlock）。如前图右上所示，`4` 个顺时针两跳包各自占住一条通道 `C0` 至 `C3`，头微片又分别等待下一条正交通道腾空，形成循环等待（同构于第 4.1 节互斥死锁）。以有向通道为顶点、允许转接关系为有向边构造通道依赖图（channel dependency graph，简称 CDG），确定性路由无死锁当且仅当 CDG 完全无环。针对二维网格顺逆时针共 `8` 种 `90` 度转弯，存在前图右下所示的三层破环方案。

第一层是维序路由（Dimension-Order / XY 路由），规定数据包须先沿水平 X 维走至列偏移归零，再转垂直 Y 维，由此一举禁止全部 `4` 种从 Y 转 X 的转弯（北转东、北转西、南转东、南转西），顺逆两环各断两处，硬件极简但无法绕开拥塞。第二层是转弯模型（Turn Model）[^glass-turn92]，如“西向优先”（West-First）规定凡需往西走的包出发时须先走完西向，一旦迈向南、北、东即终生禁再向西；全场仅禁止“北转西”与“南转西” `2` 种转弯，保留 `6` 种转弯供东向半平面流量自适应避堵。第三层是全自适应路由配合逃逸虚通道（Escape VC），自适应虚通道放开全部 `8` 种转弯，另设至少 `1` 条严格跑无环 XY 路由的逃逸虚通道供超时受阻包迁入排空，凭 José Duato 定理保障全局零死锁。配套代码 `code/noc_sim.py` 中的 `has_cdg_cycle` 对此给出了拓扑排序判定。

[^glass-turn92]: 转弯模型参见 Christopher J. Glass 与 Lionel M. Ni 在 ISCA 1992 发表的《The Turn Model for Adaptive Routing》；无环逃逸虚通道定理参见 José Duato 在《IEEE TPDS》（1993 年）发表的研究。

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

在 `code/test.py` 的 $3 \times 3$ 网格核验中，放开 `8` 种转弯或仅禁 `1` 种转弯均检出环路（`True`），XY 四转弯与西向优先六转弯则严格无环（`False`）。

## 片上网络路由器微结构与虚通道机制

把虫孔流控与破环路由落实到硅片电路，便得到下图左栏所示的虚通道（virtual channel，简称 VC）片上路由器微结构[^peh-dally01]。在一台连接四邻加本地核网络接口的 `5` 端口路由器中，内部由输入多虚通道队列组、路由计算器、虚通道分配器、交叉开关仲裁器与 `5 × 5` 多路选择器交叉开关矩阵构成。

[^peh-dally01]: 虚通道路由器五级流水线延迟模型与投机开关分配微结构参见 Li-Shiuan Peh 与 William J. Dally 在 HPCA 2001 发表的《A Delay Model and Speculative Architecture for Pipelined Routers》。

![虚通道路由器微结构五级压缩流水线与消除队头阻塞原理图。左栏上半部展示单条物理入线复用的多条虚通道队列（按一致性消息类隔离）、路由与虚通道及开关仲裁逻辑、5x5 交叉开关矩阵与反向信用线，下半部展示经典五级流水经前瞻路由与投机开关分配压缩至 2 拍过站加 1 拍走线；右栏对比单 FIFO 队列因队头包卡在东口导致后方北向包陪绑停顿的队头阻塞，以及多虚通道共享物理线超车并发与隔离协议死锁的机理。](fig/router_vc_pipeline.svg){width=94%}

微片过站在经典微结构中分为前图左下的五级硬件流水，前两级为数据包级控制（仅头微片执行一次），后三级为微片级传输（头、体、尾每枚微片逐拍执行）。第一级路由计算（Route Computation，简称 `RC`）由头微片比对目的坐标与当前坐标，按 XY 或转弯模型算出输出物理方向。第二级虚通道分配（Virtual-Channel Allocation，简称 `VA`）为头微片申请绑定下游目标输入端口中空闲的一条输出虚通道号 `out_vc`；绑定后整包体微片与尾微片直接沿用该映射，免再走 `RC` 与 `VA`。第三级交叉开关分配（Switch Allocation，简称 `SA`）每拍在握有 `out_vc` 且下游信用大于 `0` 的各虚通道队头微片间执行两阶段轮询仲裁，选出当拍 `5 × 5` 开关获准组合。第四级交叉开关穿越（Switch Traversal，简称 `ST`）推动获胜微片穿过开关矩阵，同时扣减上游信用并向上一跳回传本槽腾空信用。第五级链路穿越（Link Traversal，简称 `LT`）驱动微片跨分段金属线，在下拍锁存入下一跳虚通道缓冲。

若四拍过站加一拍走线串行执行，跨 `8` 跳访存仅路由便耗 `40` 拍。高性能多核芯片普遍采用两项流水压缩技术。一是前瞻路由（Lookahead Routing，记作 `NRC`），在上一跳过站时并行预计算“下一跳的目标输出方向”随头微片携带，抵站即省去 `RC` 直入 `VA`；二是投机开关分配（Speculative Switch Allocation），让正申请 `VA` 的头微片同拍并行投机参与 `SA`（赋予已获 `VA` 的非投机请求更高优先级以防冲突，`VA` 落败则仅作废投机结果下拍重试），从而把路由器单跳过站从 `4` 拍压至 `2` 拍。

为何每个物理输入口要拆成多条虚通道队列，而非放一条等容量的单先进先出（FIFO）队列？首要动因是消除前图右上的队头阻塞（head-of-line blocking，简称 HoL 阻塞）[^dally-vc92]。单 FIFO 下，若队头包 `A` 因东输出口信用耗尽而停顿，紧随其后欲去往空闲北输出口的包 `B` 也被死死挡在队列内，令北向空闲链路空转荒废（单 FIFO 开关均匀流量极限吞吐仅约 `58.6%`）。划分多虚通道（前图右下的 `VC0` 与 `VC1`）后，一条物理线在时分复用下虚拟出多条独立逻辑缓冲车道。`A` 在 `VC0` 等东口信用期间，入站的 `B` 分流进入 `VC1`，在下一拍 `SA` 仲裁中越过停顿的 `A` 赢取开关时间片直通空闲北口。配套代码 `code/noc_sim.py` 中的 `simulate_hol_vs_vc` 定量复现了这一收益。

[^dally-vc92]: 虚通道解耦逻辑缓冲状态与物理传输导线以消除队头阻塞的经典论证参见 William J. Dally 在《IEEE TPDS》（1992 年）发表的《Virtual-Channel Flow Control》。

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

在 `code/test.py` 中，东口每 `6` 拍收 `1` 微片、北口每拍畅通时，单 FIFO 活跃期吞吐仅 `0.50` 微片每拍、北向平均延迟达 `23.5` 拍；双虚通道将活跃期吞吐推升至 `0.8333` 微片每拍（提升 `66.7%`），北向延迟骤降至 `1.0` 拍。

虚通道的第二重关键作用是隔离高层协议“请求与响应消息类死锁”。即便底层采用无环 XY 路由，若第 3.3 节缓存一致性中的读请求（`Request`）与数据响应（`Response`）共用同一虚通道，当主存控制器被请求填满、急需向网络发响应腾空槽位，而网络队列又被后续新请求塞满等待主存接收时，就会爆发跨网络与端点的双向互锁。工业界互连（如 Arm AMBA CHI 与开源 TileLink）将虚通道静态划为独立虚拟网络（Virtual Network，简称 VN），如 `VN0` 跑请求、`VN1` 跑窥探转发、`VN2` 跑数据响应，端点承诺无条件排空最高类 `VN2` 响应包，从而根除协议级死锁（由 `code/noc_sim.py` 中的 `simulate_protocol_vn_isolation` 验证）。

## 无缓冲偏转路由与片上网络服务质量

在百核级芯片实测中，片上网络功耗可占全芯片的 `20%` 以上，其中多端口输入 SRAM 或寄存器虚通道缓冲连同分配逻辑常占据单台路由器 `30%` 至 `60%` 的硅面积与高额静态漏电；而通用多核日常缓存缺失的平均链路注入率常低于 `0.15` 微片每节点每拍，大量缓冲长期空置漏电。为此，Thomas Moscibroda 与 Onur Mutlu 提出无缓冲偏转路由（Bufferless Deflection Routing，代表为 BLESS 与低复杂度 CHIPPER）[^fallin-chipper11]，彻底砍掉输入虚通道队列（仅留 `1` 拍同步锁存器）与信用流控。其实现“零缓冲且零丢包”依托网格内部路由器入端口数与出端口数严格相等（均为 `4`）的性质，排除本地弹出微片且仅在有空槽时允许本地新注入后，每拍在途微片至多 `4` 枚，必定人人有出端口可走。

[^fallin-chipper11]: 无缓冲偏转路由承袭自分布式“热土豆路由”（Hot-Potato Routing），片上落地与黄金数据包防活锁微结构参见 Thomas Moscibroda 与 Onur Mutlu 在 ISCA 2009 发表的 BLESS 论文及 Chris Fallin 等人在 HPCA 2011 发表的 CHIPPER 论文。

如下图所示，无冲突时微片正常驶入缩短距离的有效近路端口（productive port）；一旦两枚微片（如左栏 `P1` 与 `P2`）同拍争抢东口，高优先级的 `P1` 走东口近路，落败的 `P2` 免于排队或丢弃，转而像烫手山芋一样当拍被“偏转”（deflect）推向空闲北口绕远前行，后续再伺机折返，各微片独立携序号由终点网络接口重组。

![无缓冲热土豆偏转路由黄金数据包防活锁与异构多核 SoC 片上网络端到端服务质量架构图。左栏展示剔除输入 SRAM 虚通道队列后，两枚同争东口的微片由高优者走近路、低优者偏转至空闲北口绕行以达成零缓冲零丢包，并借周期轮转的“黄金数据包”消除偏转活锁；右栏展示异构 SoC 面对 CPU 延迟敏感缺失流与 GPU/NPU 突发带宽洪流时，通过源端网络接口令牌桶限流、路由器优先级虚通道与年龄分批仲裁以及 DRAM 主存控制器继承 QoS 标签形成端到端保障闭环。](fig/deflection_qos.svg){width=94%}

无缓冲偏转在轻中负载下显著节省面积与静态功耗，高负载下则面临饱和吞吐下降与“活锁”（livelock，低优微片反复遭偏转在网内无限兜圈饿死）挑战。对 `4` 端口宽时间戳做“最老微片优先”全排序会拉长高频关键路径，CHIPPER 改用轻量的“黄金数据包”（Golden Packet）轮转机制。全网按略大于直径的纪元（如 $2D$ 拍）轮流指定唯一一个 `(源节点, 包槽号)` 为黄金数据包，路由器仅凭相等比较器便赋予其最高选路权，保证其绝不偏转并在至多 $D$ 跳内必达终点，黄金头衔遍历全网从而严格封顶所有微片的最坏滞留拍数（见 `code/noc_sim.py` 中的 `simulate_bufferless_deflection`）。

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

在现代异构多核 SoC 中，片上流量呈现极化特征。乱序 CPU 末级缓存缺失读（单包 `64 B` 却直接卡住指令提交）与显示音频实时等时流属于延迟敏感型流量；GPU、神经网络处理器（NPU）与二维 DMA 连续喷涌的特征图大块搬运则属于带宽密集型洪流。无差别公平轮询下，加速器微片洪流会灌满共享缓冲，将 CPU 缓存缺失尾延迟推高数倍。为此，商用异构互连普遍部署前图右栏的三级端到端服务质量（QoS）架构[^grot-kilo-noc]。

[^grot-kilo-noc]: 异构片上网络源端限流、时间分批（Batching）防饿死仲裁与主存端到端协同参见 Boris Grot 等人在 ISCA 2011 发表的《Kilo-NOC》及 Arm《AMBA 5 CHI Architecture Specification》。

第一级在加速器源端网络接口实施“令牌桶限流”（token-bucket throttling），按配额速率 `bucket_rate` 补令牌、桶深 `bucket_burst` 限突发，令牌耗尽时将流量拦在本地而不挤占公共网络缓冲（并可按 CPU 缺失延迟动态调速）。第二级在共享路由器内划分高优快车道虚通道优先放行 CPU 缺失包，同时叠加“年龄感知权重”或“时间分批调度”（batching，旧时间窗批次排空前禁新包无限插队）防止后台流量饿死。第三级将头微片 `4` 比特服务质量标签（如 `AxQOS`）全程透传至 DRAM 主存控制器调度队列，优先开页服务高紧急度 CPU 缺失读，消除末端优先级反转。配套代码 `code/noc_sim.py` 中的 `simulate_hetero_qos` 展示了该效果。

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

如 `code/test.py` 所示，GPU 高强突发期间，开启源端令牌桶与高优虚通道将 CPU 最坏缺失排队从 `43` 拍压回 `1` 拍零排队基准，同时 GPU 仍利用空闲周期高效传完 `54` 枚微片。这些拓扑对分、信用流控、虚通道隔离与端到端服务质量机制，同样直接延伸为第 4.2.5 节无损数据中心网络与第 8 章大模型集群高速芯片间互连的底层基石。

## 本节核心问题参考解答

关于十余核以上转向片上网络的动因、四项拓扑指标与折叠环面原理。核数升至数十以上时，集中式交叉开关交叉点按 $O(N^2)$ 暴涨，且全局长金属线受 RC 平方律限制无法单周期收敛；片上网络以单拍可达的规则分段短导线和嵌入式路由器多跳接力复用布线资源。拓扑由决定路由器面积的节点度 $d$、决定最坏跳数的直径 $D$、决定平均延迟能耗的平均跳数以及决定均匀流量单核饱和上限 $\lambda_{\max} = \min(b, 2B_B/N)$ 的对分带宽 $B_B$ 刻画。二维网格契合平面拼块；二维环面补首尾回环使直径减半、对分翻倍，并借“折叠环面”奇偶交错排布将 $(k-1)L$ 长回环线消解为最长仅跨 `2L` 的均匀短线；集中式网格靠多核共享一台路由器减半跳数并摊薄面积。

关于三级微片切分、虫孔交换特征、信用往返深度及无死锁路由。报文拆为独立寻址的数据包，再切为建路头微片、净荷体微片与释放资源的尾微片。存储转发每跳收齐整包再发，延迟呈乘积关系 $H(t_r + L_f t_l)$；虚切通与虫孔交换展开微片跨跳流水，延迟压至加性关系 $H(t_r + t_l) + (L_f - 1)t_l$。虫孔交换仅需微片级浅缓冲（满速无断流最小缓冲深度等于信用往返周转拍数 $T_{\text{CRT}}$），代价是头微片受阻时整串体微片跨多跳原地占线。当通道依赖图成环时跨跳占线会引发循环等待死锁；XY 维序路由禁止全部 `4` 种从 Y 转 X 的转弯，西向优先转弯模型仅禁北转西与南转西 `2` 种转弯保留部分自适应，全自适应路由则借无环逃逸虚通道兜底排空消除死锁。

关于虚通道路由器五级压缩流水线及多虚通道消除队头阻塞与协议类死锁的机理。经典路由器按包级的路由计算（`RC`）、虚通道分配（`VA`）与微片级的开关分配（`SA`）、开关穿越（`ST`）加链路穿越（`LT`）五级推进，借上一跳预计算下一跳方向的“前瞻路由”与同拍并行的“投机开关分配”可压缩至 `2` 拍过站。单 FIFO 输入口中，受阻于拥塞输出口的队头包会挡死后方去往空闲输出口的包（队头阻塞）；多虚通道时分复用物理线后，无拥塞虚通道可独立赢取开关仲裁越过停顿包输出。同时将一致性请求、转发与响应分置到独立虚拟网络，令高类响应无阻塞排空，可根除跨网络与端点的协议级互锁死锁。

关于无缓冲偏转路由防活锁规则及异构 SoC 端到端服务质量架构。输入虚通道缓冲常占路由器 `30%` 至 `60%` 面积与可观漏电；无缓冲偏转路由利用内部路由器入出端口数相等的性质砍掉输入队列，争用落败微片当拍热土豆式偏转至其他空闲端口绕行，轻中负载下兼具低功耗与零丢包，并由周期轮转、享有最高选路权的“黄金数据包”保证有界跳数必达以消除活锁。异构 SoC 通过在 GPU/NPU 源端网络接口设令牌桶限流削峰、在共享路由器设高优虚通道配年龄或时间分批防饿死仲裁、并将头微片 `QoS` 标签透传至 DRAM 主存控制器优先调度 CPU 缺失读，达成低尾延迟与高带宽兼顾的端到端服务质量闭环。

## 参考来源

- William J. Dally, Brian Towles，《Principles and Practices of Interconnection Networks》，Morgan Kaufmann 出版，2004 年；以及《Route Packets, Not Wires, On-Chip Interconnection Networks》，发表于《DAC》，2001 年（互连网络拓扑度量、折叠环面、虫孔信用流控与虚通道路由器奠基教材与论文）。
- Natalie Enright Jerger, Tushar Krishna, Li-Shiuan Peh，《On-Chip Networks》（第 2 版），Morgan & Claypool 出版，2017 年（片上网络流水压缩、一致性虚拟网络隔离与异构互连专著）。
- William J. Dally, Charles L. Seitz，《Deadlock-Free Message Routing in Multiprocessor Interconnection Networks》，发表于《IEEE Transactions on Computers》，1987 年；William J. Dally，《Virtual-Channel Flow Control》，发表于《IEEE TPDS》，1992 年；Christopher J. Glass, Lionel M. Ni，《The Turn Model for Adaptive Routing》，发表于《ISCA》，1992 年；José Duato，《A New Theory of Deadlock-Free Adaptive Routing in Wormhole Networks》，发表于《IEEE TPDS》，1993 年。
- Li-Shiuan Peh, William J. Dally，《A Delay Model and Speculative Architecture for Pipelined Routers》，发表于《HPCA》，2001 年；James Balfour, William J. Dally，《Design Tradeoffs for Tiled CMP On-Chip Networks》，发表于《ICS》，2006 年。
- Thomas Moscibroda, Onur Mutlu，《A Case for Bufferless Routing in On-Chip Networks》，发表于《ISCA》，2009 年；Chris Fallin, Chris Craik, Onur Mutlu，《CHIPPER, A Low-Complexity Bufferless Deflection Router》，发表于《HPCA》，2011 年；Boris Grot, Joel Hestness, Stephen W. Keckler, Onur Mutlu，《Kilo-NOC, A Heterogeneous Network-on-Chip Architecture for Scalability and Service Guarantees》，发表于《ISCA》，2011 年。
