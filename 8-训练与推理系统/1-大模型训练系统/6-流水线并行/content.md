# 流水线并行

一个 700 亿参数的模型在混合精度训练下，参数、梯度与优化器状态合计约占每参数 16 字节、总量达 1120 GB，远超单张加速卡 80 GB 的高带宽显存容量。单台 8 卡节点内部依靠全互联 NVSwitch 提供数百 GB/s 级双向带宽，一旦跨出单机边界，节点间网卡的单向可用带宽便骤降至约 50 GB/s，比节点内互联低一个数量级。前一小节分析的张量并行（tensor parallelism，简称 TP，把单层内部的权重矩阵切分到多卡协同运算并在层内汇总）在每个 Transformer 层内需执行两次全归约，从单机 8 卡扩至双机 16 卡时实测吞吐退化约 43%。零冗余优化器（zero redundancy optimizer，简称 ZeRO，把参数、梯度与优化器状态分散存储在数据并行各卡上按需拉取）第三阶段同样要在每层计算前动态全收集参数，集合消息数随深度线性增长。

流水线并行（pipeline parallelism，简称 PP，将神经网络沿深度方向切分为若干段连续层并依次映射到不同设备上接力执行）采用点对点跨节点通信形态。每组设备负责一段连续层，称为一个流水线阶段（pipeline stage）；相邻阶段仅在切口处点对点传递单个激活张量，前向传边界激活，反向传同形状激活梯度。在相同的 8 卡至 16 卡跨节点基准上，流水线并行吞吐退化仅约 14%。大规模集群因此普遍遵循明确的拓扑准则，将高频集合通信的张量并行与专家并行留在节点内高速互联域，把低通信量的点对点流水线并行部署在 50 GB/s 跨节点链路上，再令数据并行（data parallelism，简称 DP，每组模型副本处理不同样本分片并在反向期间归约梯度）通信与反向计算重叠。这种极简通信付出的核心代价，是新增了流水线气泡（pipeline bubble，流水线填充与排空期间设备因等待上下游依赖而产生的空转时间）。围绕气泡闭合公式、在途激活显存上限与跨卡通信频次推进调度演化，构成了跨节点训练系统的核心脉络。

## 跨节点按层切分与微批次流水线

考察切分在两个 Transformer 层边界处的点对点传输开销。设单个输入分片的批次大小为 $b_\mu$、序列长度为 $s$、隐藏层维度为 $h$，采用双字节混合精度格式时，相邻阶段在每次前向切口处发送的字节数仅为

$$\text{Bytes}_{\text{P2P}} = b_\mu \cdot s \cdot h \cdot 2$$

反向传播时沿逆方向回传同等字节数的激活梯度。点对点收发仅涉及相邻两个阶段，既不存在全体设备等待最慢链路的全局同步屏障，也不会随并行度扩大而倍增单次消息体积。从计算图切分的视角审视，这种沿着算子边界将整张有向无环计算图划分为若干连续子图并在切边插入跨设备收发原语的做法，属于算子间并行（inter-operator parallelism，以完整算子或网络层为粒度将不同子图分配给不同设备执行），与张量并行所代表的算子内并行（intra-operator parallelism，切分单个算子内部的矩阵或张量循环维度由多卡并行计算同一算子）正交互补。

最直观的算子间并行实现是朴素模型并行，即把模型的 $L$ 层均分为 $p$ 段依次放置在 $p$ 张卡上，每次直接送入完整的一个小批次（mini-batch，单次优化器参数更新所聚合的完整一批训练样本）执行端到端前向与反向传播。尽管这种切分立即把每张卡的模型状态显存压低至 $1/p$，却无法带来任何训练加速。根源在于神经网络层间存在严格的串行数据依赖，阶段 $s$ 必须等待阶段 $s-1$ 算完前向并传出边界激活才能启动前向，反向阶段又必须等待阶段 $s+1$ 传回激活梯度才能启动反向。在任意时刻，整条链路上仅有 1 张卡处于有效运算状态，其余 $p-1$ 张卡全部处于空等状态。设单个阶段完成整批前向耗时 $t_f$、完成整批反向耗时 $t_b$（通常 $t_b \approx 2 t_f$，原因是反向传播需要分别求取对输入的激活梯度和对参数的权重梯度两项矩阵乘），单步总墙钟耗时为 $p(t_f + t_b)$，而每张卡的有效计算时间仅为 $t_f + t_b$，空转气泡占总墙钟时间的比例高达

$$f_{\text{naive}} = \frac{(p - 1)(t_f + t_b)}{p(t_f + t_b)} = \frac{p - 1}{p}$$

当阶段数 $p = 4$ 时，气泡占比达 $3/4 = 75.0\%$，算力利用率仅 $25.0\%$。双卡 ResNet-50 实测表明，朴素按层切分比单卡训练还慢约 7%，净增耗时恰来自跨卡拷贝期间的空等延迟。对于含并行分支的网络（如 Inception 多路卷积或双塔对比模型），独立分支可跨卡并发，由此产生设备放置（device placement，给定计算图与硬件集合求解端到端耗时最短的算子映射方案）优化问题，早期工作曾用强化学习以实测耗时为回报训练放置策略。但层层串接的 Transformer 几乎没有独立分支，纯静态放置无法突破 $1/p$ 的利用率上限。

![朴素按层切分在四阶段上的单批次串行执行时间线，任一拍仅一张卡有效运算，气泡占比高达 75%。](fig/naive_mp_serial.svg)

硬件指令流水线依靠连续涌入的指令流填满取指、译码与执行各级部件；同理，深度学习模型要填满多阶段设备，必须在一个小批次内部拆出多件在途工作。Google 提出的 GPipe[^816-gpipe] 确立了微批次（micro-batch，将一个优化器步的小批次样本进一步沿批次维均匀切分成的更小调度单元）流水线范式。若仅考虑无反向传播的前向推理，$p$ 个阶段依次处理 $m$ 个微批次只需 $m + p - 1$ 拍（含 $p - 1$ 拍填充期与 $m$ 拍满载输出期），空转占比在 $m \gg p$ 时迅速逼近零。训练场景的难点在于前向与反向的数据依赖呈“V”字形对折，微批次 $i$ 必须穿过全部阶段到达末阶段 $p - 1$ 算出损失值后，才能沿阶段 $p - 1 \to p - 2 \to \dots \to 0$ 逆序回传梯度。

GPipe 采用全前向全反向调度（all-forward-all-backward，简称 AFAB，先将全部 $m$ 个微批次的前向传播依次送入流水线全部算完，再依次执行全部 $m$ 个微批次的反向传播并在各阶段本地累加权重梯度，最后统一执行一次优化器更新）。由于全部 $m$ 个微批次在正向与反向期间访问的都是完全相同的参数版本，且各微批次梯度之和与整批直接求导严格相等，GPipe 在数学语义上与单设备整批训练完全等价，不会引入任何收敛偏差。下面的 `build_gpipe_ops` 给出了离散拍级调度器中 GPipe 各阶段任务队列的构造逻辑：

```python
def build_gpipe_ops(
    p: int, m: int, t_f: int = 1, t_b: int = 2
) -> list[list[tuple[str, int, int, int]]]:
    """GPipe（AFAB）：先完成全部 m 个前向，再执行全部 m 个反向。"""
    ops: list[list[tuple[str, int, int, int]]] = []
    for _ in range(p):
        fwds = [("F", mb, 0, t_f) for mb in range(m)]
        bwds = [("B", mb, 0, t_b) for mb in range(m)]
        ops.append(fwds + bwds)
    return ops
```

由此可以直接推导同步微批次流水线的气泡闭合公式。设单微批次在单阶段上的前向时间为 $t_f$、反向时间为 $t_b$，且各阶段负载均衡。在第 0 阶段启动微批次 $0$ 的前向后，经过 $(p - 1) t_f$ 的前向填充期，微批次 $0$ 才抵达末阶段 $p - 1$；随后末阶段连续处理 $m$ 个微批次的前向，在时刻 $(m + p - 1) t_f$ 完成全部前向并立刻启动微批次 $0$ 的反向。反向部分完全对称，末阶段连续执行 $m$ 个微批次的反向耗时 $m t_b$，最后一个微批次 $m - 1$ 的反向从末阶段传回第 0 阶段还需经历 $(p - 1) t_b$ 的排空期。因此整步训练的总墙钟耗时 $T_{\text{total}}$ 为

$$T_{\text{total}} = (m + p - 1) t_f + (m + p - 1) t_b = (m + p - 1)(t_f + t_b)$$

在此期间，每个阶段实际执行的有效计算均为 $m$ 次前向与 $m$ 次反向，有效计算时长 $T_{\text{busy}} = m(t_f + t_b)$；剩余空转气泡时长恒为 $T_{\text{bubble}} = T_{\text{total}} - T_{\text{busy}} = (p - 1)(t_f + t_b)$。以空转面积占总墙钟时间的面积口径度量，流水线气泡占比严格等于

$$f_{\text{bubble}} = \frac{T_{\text{bubble}}}{T_{\text{total}}} = \frac{(p - 1)(t_f + t_b)}{(m + p - 1)(t_f + t_b)} = \frac{p - 1}{m + p - 1}$$

部分文献改用“气泡时间除以理想计算时间”的开销比口径 $r_{\text{bubble}} = (p - 1)/m$，两者满足 $f_{\text{bubble}} = r_{\text{bubble}} / (1 + r_{\text{bubble}})$，核对分母即可区分单微批下 $r_{\text{bubble}} = p - 1$ 与 $f_{\text{bubble}} = (p - 1)/p$。在全节统一的面积口径下，固定 $p = 4$：$m = 1$ 时气泡占 $3/4 = 75.0\%$；$m = 4$ 时降至 $3/7 \approx 42.9\%$（利用率 $57.1\%$）；$m = 32$ 时压低至 $3/35 \approx 8.6\%$。GPipe 在 8 阶段 TPU 上的实测与此一致，单微批仅加速 1.3 倍，$m = 4$ 升至 4.8 倍，$m = 32$ 达 6.3 倍。

![GPipe 全前向全反向调度在四阶段四微批次下的时间线，气泡率降至 42.9%，但各阶段必须跨中轴保留全部 m 份激活。](fig/gpipe_afab_bubble.svg)

观察气泡公式 $(p - 1)/(m + p - 1)$，单纯增大微批次数 $m$ 似乎能无限压低空转损耗，但工程实践中存在三道刚性约束阻碍 $m$ 的无限制放大。第一道约束来自优化器收敛性决定的全局批次上限，固定全局批次去增大 $m$ 会迫使单微批次样本数 $b_\mu$ 同比缩小。第二道约束来自算子硬件效率，$b_\mu$ 缩至 1 到 2 条序列后，线性层通用矩阵乘法（general matrix multiplication，简称 GEMM，深度学习全连接投影与注意力变换所依赖的核心矩阵乘加运算）的批次词元维变得过于窄小，算术强度下降导致矩阵计算单元利用率滑坡，单步 $t_f$ 自身的拉长会抵消压低气泡省下的时间。

第三道也是对 GPipe 最致命的约束，在于全前向全反向调度引发的 $O(m)$ 在途激活显存墙。反向传播求权重梯度必须读取前向保存的中间层激活张量；由于 GPipe 规定所有 $m$ 个微批次的前向全部结束后才启动第一个反向，在全前向向全反向切换的中轴时刻，每个阶段都必须同时在显存中驻留全部 $m$ 份微批次的激活。设整网模型状态总量为 $M_{\text{state}}$，单微批次在单阶段产生的激活显存为 $a_\mu$，则 GPipe 单阶段峰值显存需求为

$$\text{Mem}_{\text{GPipe}} \approx \frac{M_{\text{state}}}{p} + m \cdot a_\mu$$

需要注意，流水线并行虽然把参数与优化器状态按 $1/p$ 均摊到了各卡，但每张卡依然要流经完整批次的全部 $m$ 个微批次，单卡累计处理的激活总量并未因按层切分而自动减少。由此形成了尖锐的系统矛盾：为了把气泡率压到 10% 以下必须显著放大 $m$，而放大 $m$ 会使 $m \cdot a_\mu$ 线性攀升直至触发内存溢出（out of memory，简称 OOM，设备显存分配请求超出物理高带宽显存上限导致进程崩溃）。GPipe 原论文不得不强制搭配激活重计算（activation recomputation，又称梯度检查点 gradient checkpointing，前向期间仅保留阶段或层边界输入张量、反向求导时重新执行一次段内前向以重新生成中间激活），虽将单微批次驻留开销 $a_\mu$ 大幅压低，却额外付出了约 33% 的重算浮点运算代价。要从根源上解除“加微批次压气泡”与“驻留激活撑满显存”之间的耦合，必须重构前向与反向的交错执行次序。

## 一前一反调度与在途激活封顶

GPipe 之所以积压 $m$ 份激活，根源在于微批次 $0$ 在时刻 $p t_f$ 就已经在末阶段算完了前向，却被迫一直等到时刻 $(m + p - 1) t_f$ 其余所有微批次前向收尾后才开始反向释放。一前一反调度（one-forward-one-backward，简称 1F1B，每个微批次抵达末阶段完成前向后立即转入反向回传，使各阶段在进入稳态后每执行一次新微批次前向便紧接执行一次早期微批次反向并当场释放其激活）[^816-pipedream]直接消除了这段无谓的驻留等待。

在同步 1F1B 调度下，每个阶段 $s \in \{0, 1, \dots, p - 1\}$ 的执行序列严格划分为预热期（warmup）、稳态期（steady state）与排空期（cooldown）三段。在预热期，由于第 0 个微批次的前向抵达末阶段并把反向梯度传回阶段 $s$ 需要跨越后方 $p - 1 - s$ 个阶段，阶段 $s$ 先连续执行 $\min(p - 1 - s, m)$ 次微批次前向以填满下游流水线。进入稳态期后，每当阶段 $s$ 执行完一个新微批次的前向，来自阶段 $s + 1$ 的早期微批次反向梯度恰好就绪，阶段 $s$ 立即执行该早期微批次的反向计算，并在反向算完的同一拍当场释放该微批次在本阶段驻留的激活缓存。当全部 $m$ 个微批次的前向均已发出后，阶段 $s$ 进入排空期，依次完成剩余 $\min(p - 1 - s, m)$ 个在途微批次的反向传播。代码实现如下面的 `build_1f1b_ops` 所示：

```python
def build_1f1b_ops(
    p: int, m: int, t_f: int = 1, t_b: int = 2
) -> list[list[tuple[str, int, int, int]]]:
    """同步 1F1B：预热 p-1-s 拍前向，稳态一前一反，最后排空。"""
    ops: list[list[tuple[str, int, int, int]]] = []
    for s in range(p):
        w = min(p - 1 - s, m)
        seq = [("F", fi, 0, t_f) for fi in range(w)]
        for bi, fi in enumerate(range(w, m)):
            seq.extend([("F", fi, 0, t_f), ("B", bi, 0, t_b)])
        seq.extend([("B", bi, 0, t_b) for bi in range(m - w, m)])
        ops.append(seq)
    return ops
```

考察 $m \ge p$ 时 1F1B 的精确时间线与显存上界。首先核验总完工拍数：在末阶段 $p - 1$ 上，预热前向数为 $p - 1 - (p - 1) = 0$，微批次 $0$ 在时刻 $(p - 1) t_f$ 抵达末阶段后立即连续交替执行 $F_0, B_0, F_1, B_1, \dots, F_{m-1}, B_{m-1}$。由于倒数第二阶段在 $B_0$ 回传前已提前算完 $F_1$，末阶段的 $m$ 组一前一反之间不存在任何断流空隙，最后一个反向 $B_{m-1}$ 在末阶段结束的时刻恰为 $(p - 1) t_f + m(t_f + t_b)$。随后 $B_{m-1}$ 沿前序 $p - 1$ 个阶段无阻塞回传耗时 $(p - 1) t_b$，在第 0 阶段收尾的总墙钟时间依然严格等于 $(m + p - 1)(t_f + t_b)$。这证明 1F1B 在总完工时间与气泡率上与 GPipe 完全相同，气泡占比依然为 $(p - 1)/(m + p - 1)$，不会多产生一拍额外气泡。

![同步 1F1B 调度在四阶段六微批次下的预热、稳态与排空三段式时间线，总完工拍数与 GPipe 完全相等。](fig/1f1b_schedule_timeline.svg)

其次核算各阶段同时驻留的激活微批次峰值。阶段 $s$ 在预热期累积了 $p - 1 - s$ 份激活，迈入稳态期的第一个前向执行完毕时，驻留激活份数升至 $p - s$；紧接着执行的反向立即释放 1 份最老的激活，使驻留数回落至 $p - 1 - s$。此后稳态期每一次“一前一反”严格遵循“新增 1 份、释放 1 份”的守恒律，排空期则单调递减至零。因此，阶段 $s$ 在整个训练步内同时驻留的激活微批次数被严格封顶在 $p - s$（当 $m \ge p$ 时）：第 0 阶段最多驻留 $p$ 份，第 1 阶段驻留 $p - 1$ 份，直至末阶段 $p - 1$ 全程最多仅驻留 $1$ 份激活。单阶段峰值显存公式随之改写为

$$\text{Mem}_{\text{1F1B}, s} \approx \frac{M_{\text{state}}}{p} + \min(m,\ p - s) \cdot a_\mu \le \frac{M_{\text{state}}}{p} + p \cdot a_\mu$$

这一上界揭示了 1F1B 在大模型系统演进中的真正价值。1F1B 本身虽不直接改写固定 $m$ 下的气泡公式，却将峰值激活显存从 $O(m)$ 永久封顶至 $\le p$，彻底切断了微批次数 $m$ 与显存溢出之间的耦合锁链。系统工程师由此得以在不增加单卡激活显存的前提下放心将 $m$ 推高至 $32$ 乃至 $64$，借由大 $m$ 把气泡率压低到可接受区间。与此同时，$p - s$ 的分布规律表明 1F1B 各阶段的激活显存天然前重后轻，第 0 阶段比末阶段多承担 $(p - 1) a_\mu$ 的激活开销；实际调优中常针对前几个阶段单独开启选择性激活重计算，或让前段少分配一至两层以平衡全链路显存水位。

![四阶段流水线下 GPipe 与 1F1B 的峰值驻留激活对比，1F1B 将激活显存与微批次数彻底解耦并呈现前段倾斜。](fig/activation_memory_compare.svg)

工程文献中有一处常见误读需要纠正。部分资料把 1F1B 等同于异步更新，误以为它必然产生多版本权重与陈旧梯度。事实上，“一前一反”仅规定前后向算子的交错次序，同步与否是与之正交的另一维度。PipeDream 原系统虽采用无排空异步更新，但今日 Megatron-LM、DeepSpeed 与 PyTorch 流水线引擎部署的全是带排空屏障的同步 1F1B（亦称 PipeDream-Flush 或 DAPPLE）：同一步内全部 $m$ 个微批次共享同一份权重，梯度累加后在排空末尾统一更新，与单卡整批训练数值等价。

用一组贴近生产的 700 亿参数训练账本即可看清上述机制的定量协同关系。取 80 层 Transformer 模型，隐藏维 $h = 8192$，注意力头数 $n_{\text{heads}} = 64$，序列长度 $s = 4096$，跨 8 台机器划分为 $p = 8$ 个流水线阶段（每阶段 10 层），每个节点内部 8 张卡采用张量并行加序列并行，单微批次取 $b_\mu = 1$ 条序列，微批次数设为 $m = 32$。首先核算气泡与跨节点通信：面积口径下气泡占比为 $(8 - 1)/(32 + 8 - 1) = 7/39 \approx 17.9\%$；每个阶段切口单次点对点传输体积为 $1 \times 4096 \times 8192 \times 2 \approx 67.1\text{ MB}$，在单向 50 GB/s 的跨节点网络上耗时约 $1.34\text{ ms}$。对比单阶段单微批次前向浮点运算量，约为 $2 \times (70 \times 10^9 / 8) \times 4096 \approx 7.17 \times 10^{13}\text{ FLOP}$，由节点内 8 张有效算力 400 TFLOP/s 的加速卡协同执行耗时约 $22.4\text{ ms}$；跨节点通信耗时仅占阶段计算时间的约 6.0%，通过异步非阻塞收发即可隐藏在相邻微批次计算背后。再核算第 0 阶段的激活显存：单层单微批次激活约 $6.5\text{ GB}$，经节点内 8 卡序列并行分摊后每卡每层约 $0.81\text{ GB}$，10 层阶段的单微批次激活 $a_\mu \approx 8.1\text{ GB}$。三种配置的峰值激活账本对照如下：

| 调度与重计算策略 | 第 0 阶段驻留微批数 | 第 0 阶段激活显存 | 80 GB 显存可行性（扣除模型状态后） |
| --- | --- | --- | --- |
| GPipe（AFAB，$m = 32$） | $32$ | 约 $259.2\text{ GB}$ | 严重超出物理显存，直接触发 OOM |
| 同步 1F1B（$m = 32$） | $8$ | 约 $64.8\text{ GB}$ | 虽封顶于 $p$，但叠加模型状态后余量极紧 |
| 同步 1F1B + 选择性激活重计算 | $8$ | 约 $20.0\text{ GB}$ | 充裕容纳模型状态与通信缓冲，生产可用 |

这张账本清晰展现了系统设计的因果链条：1F1B 先把激活显存随 $m$ 的线性膨胀封顶在 $p$，再配合针对注意力中间项的选择性重计算将单卡激活压入 20 GB 安全水位，从而支撑 $m = 32$ 的大批次流水。此时留待解决的下一个瓶颈，是如何在 $p = 8$ 与 $m = 32$ 均已受限的前提下，把剩余 17.9% 的气泡比例再压低一半。

## 交错式虚拟阶段与通信气泡权衡

在气泡公式 $(p - 1)/(m + p - 1)$ 中，物理阶段数 $p$ 的下界由模型状态总容量决定，微批次数 $m$ 的上界由全局批次大小和单算子矩阵效率封顶。回顾头尾填充与排空耗时 $(p - 1)(t_f + t_b)$ 的物理含义，它正比于微批次穿过前 $p - 1$ 个阶段的单段延迟 $t_f + t_b$。如果我们把每张卡负责的层段拆得更细，让微批次用原来几分之一的时间就能走完每一段并尽早把下游设备激活，头尾空等面积便会同比例缩小。

Megatron-LM 提出的交错式一前一反调度（interleaved 1F1B，将整网划分为 $p \cdot v$ 个更细的连续层块，按轮转顺序让每张物理设备持有 $v$ 段不相邻的层块并以批次波次交错推进前后向）[^816-megatron-interleaved]正是利用这一原理压缩气泡，其中每个细粒度层块称为一个虚拟流水线阶段（virtual pipeline stage，又称模型分块 model chunk，是单次前向或反向调度的最小层组合单元）。以 8 段虚拟层块映射到 $p = 4$ 张物理设备、每卡持有 $v = 2$ 个虚拟阶段为例：设备 0 持有虚拟阶段 0 和 4，设备 1 持有虚拟阶段 1 和 5，设备 2 持有虚拟阶段 2 和 6，设备 3 持有虚拟阶段 3 和 7。单个微批次在完成第一圈虚拟阶段 $0 \to 1 \to 2 \to 3$ 后，由设备 3 点对点回绕发送给设备 0 继续第二圈虚拟阶段 $4 \to 5 \to 6 \to 7$，故这一拓扑又称为环形流水线（looping pipeline）。

为了防止同一台物理设备上的第一圈前向与第二圈前向争抢时间槽，交错式 1F1B 要求总微批次数 $m$ 必须为物理阶段数 $p$ 的整数倍。每 $p$ 个微批次组成一个波次：设备先让本波次的 $p$ 个微批次依次跑完各自的第一段虚拟阶段，紧接着无缝切入同一波次的第二段虚拟阶段，直至走完 $v$ 圈。由于单段虚拟阶段的层数缩减为原来的 $1/v$，单段前向与反向耗时分别降为 $t_f / v$ 与 $t_b / v$。单个设备完成全部 $m$ 个微批次、每微批次 $v$ 段的累计有效计算时长保持 $m \cdot v \cdot (t_f/v + t_b/v) = m(t_f + t_b)$ 不变，而流水线首尾填充与排空的空转时长被直接除以 $v$，缩减为 $(p - 1)(t_f + t_b)/v$。总墙钟耗时变为 $(v m + p - 1)(t_f + t_b)/v$，对应的面积口径气泡占比严格压缩为

$$f_{\text{interleaved}} = \frac{(p - 1)(t_f + t_b) / v}{(v m + p - 1)(t_f + t_b) / v} = \frac{p - 1}{v m + p - 1}$$

在开销比口径下同样清晰可见 $r_{\text{interleaved}} = (p - 1)/(v m)$，即气泡开销精确缩小为常规 1F1B 的 $1/v$。将 $v = 2$ 代入上一节的 700 亿参数账本（$p = 8, m = 32$），气泡占比立即从 $7/39 \approx 17.9\%$ 降至 $7/71 \approx 9.9\%$；若取 $v = 5$（每虚拟阶段 2 层），气泡进一步降至 $7/167 \approx 4.2\%$。下面的 `build_interleaved_1f1b_ops` 展示了按 $p$ 微批次波次与预热公式 $(p - 1 - s) \times 2 + (v - 1) p$ 构造交错执行队列的完整过程：

```python
def build_interleaved_1f1b_ops(
    p: int, v: int, m: int, t_f: int = 1, t_b: int = 2
) -> list[list[tuple[str, int, int, int]]]:
    """交错式 1F1B：每卡持有 v 个不相邻虚拟阶段，要求 m 为 p 的整数倍。"""
    if m % p != 0:
        raise ValueError("Interleaved 1F1B requires m % p == 0")
    fwds: list[tuple[str, int, int, int]] = []
    bwds: list[tuple[str, int, int, int]] = []
    for wave in range(m // p):
        base = wave * p
        for c in range(v):
            for mb in range(base, base + p):
                fwds.append(("F", mb, c, t_f))
        for c in range(v - 1, -1, -1):
            for mb in range(base, base + p):
                bwds.append(("B", mb, c, t_b))

    ops: list[list[tuple[str, int, int, int]]] = []
    for s in range(p):
        warmup = min((p - 1 - s) * 2 + (v - 1) * p, m * v)
        seq = list(fwds[:warmup])
        bi = 0
        for fi in range(warmup, m * v):
            seq.append(fwds[fi])
            seq.append(bwds[bi])
            bi += 1
        seq.extend(bwds[bi:])
        ops.append(seq)
    return ops
```

交错式虚拟阶段本质上是一笔“用跨卡点对点通信频次换取计算设备利用率”的定量交易，引入了三项必须纳入预算的工程代价。第一项代价是跨阶段点对点通信总量的成倍放大。在非交错流水线中，每个微批次单向穿越 $p - 1$ 道设备边界，前后向合计产生 $2(p - 1) m$ 次跨卡发送；引入 $v$ 个虚拟阶段后，整条链路共有 $p v - 1$ 道全部横跨不同物理设备的虚拟阶段切口（包含 $v - 1$ 次从末设备回绕至首设备的环形跳跃），总跨卡消息数增至 $2(p v - 1) m$ 次，约为原来的 $v$ 倍以上（例如 $p = 4, v = 2, m = 8$ 时由 48 次增至 112 次）。在 50 GB/s 的跨节点网络上，单次传输 67.1 MB 的 1.34 ms 延迟固定不变，而可供掩盖通信的单虚拟段前向计算时间已缩短至 $t_f / v$；一旦 $v$ 切得过大导致单段计算不足以覆盖点对点传输，网络暴露延迟便会反噬气泡收益。因此 Megatron-Core 等生产引擎通常将每个虚拟阶段控制在 2 至 4 个 Transformer 层。

![四卡二虚拟阶段交错式流水线映射与气泡压缩对比，单块粒度减半使头尾气泡缩减但跨卡点对点传输翻倍。](fig/interleaved_1f1b_virtual.svg)

第二项代价体现在激活显存小幅抬升与遍历顺序的权衡。观察 `build_interleaved_1f1b_ops` 中的预热步数 $(p - 1 - s) \times 2 + (v - 1) p$，为了在第一批反向到达前填满多圈虚拟流水线，设备需要在预热期多暂存若干个单层块规模为 $a_\mu / v$ 的微批次激活，折算回整卡激活体积约为非交错 1F1B 的 $(1 + (v - 1)/p)$ 倍。此外，当同一时刻既有早先微批次等待进入下一圈后段层（深度优先，尽快让在途微批次走完末阶段进入反向释放，从而压低驻留显存），又有新微批次等待进入第一圈前段层（广度优先，优先填满跨节点流水线以压低气泡）时，调度器面临显存与气泡的细粒度折中；Llama 3.1 的大规模预训练框架便实现了深度优先与广度优先可调的交错式流水线引擎，按集群显存余量动态选取波次宽度。

## 阶段均衡实现与零气泡调度演进

前述气泡公式均假定各阶段耗时严格相等。真实系统中，全局流水步调受制于最慢阶段，任一阶段慢 20% 都会迫使所有其余阶段每拍陪等 20%，形成木桶效应。工程调优遵循固定四步：先定最小阶段数 $p$ 装下状态与激活；再把切口选在张量最小的 Transformer 层边界（$b_\mu \times s \times h$），避开宽度 $4h$ 的前馈层内部或多张量注意力内部；接着配平各阶段实测耗时；最后定 $m$ 与 $v$ 压低气泡。

即便切口均在层边界，简单均分层数仍会引发首尾失衡：第 0 阶段多出词嵌入查表，末阶段多出超大词表输出投影（$h \times V$，现代模型 $V$ 常超 12 万）与全词表交叉熵损失，开销常抵 2 至 4 个常规层。自动划分研究在剖析每层耗时与显存后，借助动态规划（如 PipeDream）或整数线性规划（integer linear programming，简称 ILP，以整数决策变量与线性不等式约束求解全局最优切点或排程）搜索均衡切分；同构 Transformer 实践中则常直接从首阶段减 1 层、末阶段减 2 至 3 层（如 80 层切 4 段配为 19、23、23、15 层）抹平短板。

引擎实现层面需重点防范双向通信死锁与模型侵入陷阱。1F1B 稳态期相邻阶段常在同一拍边界互发前向激活与反向梯度；若双方均先调用同步阻塞发送再调用接收，张量超出底层网络缓冲后便会互等死锁。生产引擎普遍采用偶数阶段“先发后收”、奇数阶段“先收后发”的奇偶交错配对，或以异步非阻塞 `isend` 与 `irecv` 批量提交。

![首尾阶段大词表算子负载失衡的减层配平策略，以及稳态双向点对点传输的奇偶交错防死锁机制。](fig/stage_balance_and_p2p.svg)

框架接口由早期基于远程过程调用（remote procedure call，简称 RPC，跨网络触发远端进程执行函数并管理远端对象引用）的 `Pipe` 演进至原生 `torch.distributed.pipelining`，nanotron 等框架则以 `PipelineBlock`、`TensorPointer` 与 `PipelineBatchState` 封装切分与收发队列。落地改写需注意三点：用保留全局层号的 `nn.ModuleDict` 替代重编下标的 `nn.ModuleList` 以对齐检查点键名；非首阶段 `embed_tokens` 为空时令 `forward` 直接收发单一张量；按有效词元归一的损失在与完全分片数据并行（fully sharded data parallel，简称 FSDP，PyTorch 原生按数据并行维分片参数状态并在层计算前后全收集与归约分散的并行器）叠加时须按数据并行度校准缩放因子。此外，训练中流水线靠多微批充当吞吐工具，而自回归推理解码每步串行穿过 $p$ 个阶段且缺乏并发微批，串行耗时直接累加至单词元生成时延（time per output token，简称 TPOT，解码阶段每输出一词元的平均墙钟间隔），故推理中仅作超大模型容量承载工具。

突破 $(p - 1)/(v m + p - 1)$ 气泡下界的前沿探索分两条路线。第一条路线放弃同步排空屏障以消除气泡：AMPNet 完全异步更新但在大数据集上损害收敛；PipeDream 用权重暂存保留多份历史权重却抵消了显存收益；PipeDream-2BW 压至双缓冲两份权重并容忍一步陈旧梯度。因千亿预训练难以承受收敛风险，主流生产仍坚守同步路线。

第二条路线在严守同步精确梯度的前提下填平空隙，代表为零气泡流水线（zero-bubble pipeline，把线性层反向拆为激活梯度算子 $B$ 与权重梯度算子 $W$，用无跨卡依赖的 $W$ 填入空隙以消除同步气泡）[^816-zerobubble]。线性层 $Y = X W^\top$ 的反向原本合并为耗时 $2 t_f$ 的单块，实则包含两步独立矩阵乘：对输入求导 $\nabla_X = \nabla_Y W$（算子 $B$，耗时约 $t_f$）位于上游阶段反向的关键路径上，必须即刻回传；对权重求导 $\nabla_W = \nabla_Y^\top X$（算子 $W$，耗时约 $t_f$）无跨阶段下游依赖，只需在优化器步前完成。剥离 $W$ 后反向回传提速至单拍一级：在峰值驻留激活仍不超过 $p$ 的 ZB-H1 调度中，各阶段先紧接执行 $F$ 与 $B$ 使 $B_0$ 单拍级联赶回第 0 阶段，把首阶段空等从 $3(p - 1)$ 拍压至 $p - 1$ 拍，再以延后的 $W$ 填满稳态与排空空隙，零额外显存与通信即可削去三分之二气泡：

```python
def build_zb_h1_ops(
    p: int, m: int, t_f: int = 1, t_b_act: int = 1, t_w: int = 1
) -> list[list[tuple[str, int, int, int]]]:
    """零气泡 ZB-H1：反向拆为激活梯度 B 与权重梯度 W，峰值激活不超过 p。"""
    if m < p:
        raise ValueError("ZB-H1 requires m >= p")
    ops: list[list[tuple[str, int, int, int]]] = []
    for s in range(p):
        seq: list[tuple[str, int, int, int]] = []
        fi, bi, wi = 0, 0, 0
        for _ in range(p - 1 - s):
            seq.append(("F", fi, 0, t_f))
            fi += 1
        for _ in range(s + 1):
            seq.append(("F", fi, 0, t_f))
            fi += 1
            seq.append(("B", bi, 0, t_b_act))
            bi += 1
        for _ in range(m - p):
            seq.append(("W", wi, 0, t_w))
            wi += 1
            seq.append(("F", fi, 0, t_f))
            fi += 1
            seq.append(("B", bi, 0, t_b_act))
            bi += 1
        while bi < m:
            seq.append(("W", wi, 0, t_w))
            wi += 1
            seq.append(("B", bi, 0, t_b_act))
            bi += 1
        while wi < m:
            seq.append(("W", wi, 0, t_w))
            wi += 1
        ops.append(seq)
    return ops
```

放宽预热激活上限（ZB-H2 或 ILP 排程）并配合带后验数值校验回滚的本地优化器步进，各阶段气泡即可彻底归零。双向流水线从对称拓扑填隙：Chimera 同时运行正反两条流水线但需双份参数；DeepSeek-V3 的 DualPipe[^816-dualpipe] 融合 $B/W$ 拆分与两端对向双流，使稳态下混合专家全对全通信完全被另一股流的计算掩盖，FlagScale 的 DualPipeV 再借镜像折叠为“V”形单份参数排布省去权重副本。长序列小批量场景下，TeraPipe 还利用自回归因果依赖沿序列维切分词元块充当流水填充维。

![常规 1F1B 与零气泡 ZB-H1 在四阶段四微批次下的同刻度对比，拆分 B 与 W 在不增加峰值显存下直接缩短 6 拍。](fig/zero_bubble_bw_split.svg)

最后审视流水线与 ZeRO-3（或 FSDP）的组合冲突：1F1B 在阶段内高频切换 $m$ 个微批次，若每次切换都重新全收集层参数，集合通信量将放大 $m$ 倍。ZeroPP 等分块调度规定在释放某层已收集权重前连续让多个在途微批次批量算完该层，以略粗的按层批处理化解通信风暴。四类核心机制的能力边界对照如下：

| 并行或分片维度 | 切分对象 | 核心通信原语与频次 | 核心优势与扩展短板 |
| --- | --- | --- | --- |
| 数据并行（DP） | 训练批次样本 | 梯度全归约，每更新步一次 | 实现无侵入；单卡须装下完整模型状态 |
| ZeRO-3 / FSDP | 模型参数、梯度与优化器状态 | 参数全收集与梯度归约分散，每层一次 | 显存分片彻底；集合消息次数随层数与微批切换增长 |
| 张量并行（TP） | 单层内部权重矩阵与激活 | 激活全归约或全收集，每层两次 | 化解超大单层与激活峰值；强依赖节点内 NVSwitch 高带宽 |
| 流水线并行（PP） | 模型深度方向连续层段 | 切口激活点对点收发，每微批每切口一次 | 跨节点通信量极小；存在填充排空气泡、首尾失衡与代码侵入 |

单一并行维度无法独自撑起数千张加速卡上的万亿参数训练：节点内需要张量并行与序列并行削平单层激活与大矩阵延迟，跨节点需要流水线并行以最小的点对点激活消息跨越 50 GB/s 网络链路，外层还需要数据并行与分片优化器横向扩展全局样本吞吐。如何把数据并行、张量并行、序列并行、流水线并行与专家并行正交编排进统一的多维通信网格，并借助代价模型自动搜索最优切分组合，正是下一小节“混合并行与自动并行”要解决的系统问题。

## 参考来源

| 来源类型 | 课程、论文或技术手册 | 本小节核实复用的核心内容 |
| --- | --- | --- |
| 开源手册 | Hugging Face《The Ultra-Scale Playbook》（Pipeline Parallelism 章）及 nanotron 技术文档 | 跨节点 TP（退化 43%）与 PP（退化 14%）实测对照、`PipelineBlock`/`TensorPointer`/`PipelineEngine` 架构与 FSDP 损失缩放细节 |
| 大学课程 | UCSD CSE 234《Data Systems for Machine Learning》（Inter- and Intra-Operator Parallelism 讲次） | 算子间与算子内并行分类、设备放置、GPipe、1F1B、交错式 1F1B、TeraPipe、Chimera、AMPNet、PipeDream/2BW 及自动阶段划分 |
| 大学课程 | CMU 15-442《Machine Learning Systems》与 CMU 10-414/714《Deep Learning Systems》 | 面积口径与开销比口径气泡公式推导、同步 1F1B 峰值驻留激活上界与交错式虚拟阶段 |
| 大学课程 | UC Berkeley《Scalable AI: Bridging Theory, Understanding, and Practice》（Pipeline Parallelism & AutoPipeline 讲次） | 70B 模型气泡、边界通信与激活显存定量账本，阶段切点与首尾均衡准则，PyTorch `ModuleDict` 与检查点落地问题 |
| 大学课程 | MIT 6.5940《TinyML and Efficient Deep Learning Computing》与 Stanford CS149 / CMU 15-418 | 四阶段微批次气泡缩减算例与并行深度学习流水线利用率分析 |
| 开源课程 | 智源 FlagOS 开放课程（课时 30“模型并行 II”、课时 33“混合并行”）及 FlagScale 技术报告 | 交错式流水线工程配置、DualPipe 双向流重叠与 V 形折叠 DualPipeV、ZeroPP 协同分块调度 |
| 教材与教程 | 陈云霁等《智能计算系统》（第五章、第九章）及 AISystem 开源教程（05Framework/04Parallel） | 双卡 ResNet-50 朴素切分与微批切分实测数据，以及对“1F1B 必然异步”常见误读的辨析纠正 |
| 原始论文 | Huang et al. (NeurIPS 2019), Narayanan et al. (SOSP 2019 / SC 2021), Qi et al. (ICLR 2024), DeepSeek-AI (2024) | GPipe、PipeDream 与交错式 1F1B、Zero-Bubble 反向 $B/W$ 拆分（ZB-H1/ZB-H2）及 DeepSeek-V3 DualPipe |

[^816-gpipe]: Yanping Huang, Youlong Cheng, Ankur Bapna, Orhan Firat, Dehao Chen, Mia Chen, HyoukJoong Lee, Jiquan Ngiam, Quoc V. Le, Yonghui Wu, and Zhifeng Chen. 2019. GPipe: Efficient Training of Giant Neural Networks using Pipeline Parallelism. In *Advances in Neural Information Processing Systems 32 (NeurIPS 2019)*.

[^816-pipedream]: Deepak Narayanan, Aaron Harlap, Amar Phanishayee, Vivek Seshadri, Nikhil R. Devanur, Gregory R. Ganger, Phillip B. Gibbons, and Matei Zaharia. 2019. PipeDream: Generalized Pipeline Parallelism for DNN Training. In *Proceedings of the 27th ACM Symposium on Operating Systems Principles (SOSP '19)*, 1–15. 同步排空版本的 1F1B 调度参见 Shiqing Fan et al., *DAPPLE: A Pipelined Data Parallel Approach for Training Large Models* (PPoPP '21)。

[^816-megatron-interleaved]: Deepak Narayanan, Mohammad Shoeybi, Jared Casper, Patrick LeGresley, Mostofa Patwary, Vijay Korthikanti, Dmitri Vainbrand, Prethvi Kashinkunti, Julie Bernauer, Bryan Catanzaro, Amar Phanishayee, and Matei Zaharia. 2021. Efficient Large-Scale Language Model Training on GPU Clusters Using Megatron-LM. In *Proceedings of the International Conference for High Performance Computing, Networking, Storage and Analysis (SC '21)*.

[^816-zerobubble]: Penghui Qi, Xinyi Wan, Guangxing Huang, and Min Lin. 2024. Zero Bubble Pipeline Parallelism. In *The Twelfth International Conference on Learning Representations (ICLR 2024)*.

[^816-dualpipe]: DeepSeek-AI. 2024. DeepSeek-V3 Technical Report. *arXiv preprint arXiv:2412.19437*.
