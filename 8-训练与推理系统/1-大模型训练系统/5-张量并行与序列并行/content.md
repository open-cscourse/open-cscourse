# 张量并行与序列并行

数据并行按样本维度切分训练批次，每张加速卡驻留一份完整模型副本。零冗余优化器（zero redundancy optimizer，简称 ZeRO）与全分片数据并行（fully sharded data parallel，简称 FSDP）进一步把持久化的参数、梯度和优化器状态均摊到各卡，却依然依赖一个隐含前提：执行任意单层计算之前，单卡的高带宽显存（high bandwidth memory，简称 HBM）必须装得下临时收集回来的单层完整权重，以及该层生成的全部中间激活。在单卡配备 80 GB 显存的 H100 SXM 节点上，一旦隐藏维度升至 8192 甚至 16384，或者序列长度拉长到数万乃至数十万词元，单层门控前馈网络的高维中间激活与词表输出层的对数几率（logits）张量就会突破数十吉字节，即便将微批大小压到 1 也无法在单卡内完成单层运算。

突破“单层必须装进单卡”限制的途径，是深入算子内部，把同一个线性投影或激活张量拆解到 $T$ 张加速卡上协同运算。这种在层内切分权重与激活的策略称为张量并行（tensor parallelism，简称 TP）[^815-shoeybi-2019]，与层间切分模型深度的流水线并行共同构成模型并行的两个正交方向。层内切分把单卡所需的层内权重、梯度、优化器状态及高维中间激活同步缩减至 $1/T$，付出的代价则是将集合通信搬进了每一层前向与反向传播的串行关键路径。理清相邻矩阵乘的配对切法、单节点 8 卡的物理带宽边界，以及沿序列维与专家维的重排布延伸，是构建大规模训练系统的核心基础。

## 张量并行原理

大语言模型的主体参数几乎全部集中在稠密线性投影之中，涵盖注意力子层的查询、键、值与输出投影矩阵 $W_Q, W_K, W_V, W_O$，以及前馈网络（feed-forward network，简称 FFN）中的升维与降维矩阵。这些投影在硬件底层统一归约为通用矩阵乘法（general matrix multiply，简称 GEMM）$Y = X A$，其中输入激活张量 $X$ 的二维展开形状为 $(b \cdot s, h)$（$b$ 为微批大小，$s$ 为序列长度，$h$ 为隐藏维度），权重矩阵 $A$ 的形状为 $(h, h_{\text{out}})$。由此，如何切分一层神经网络的问题，在代数上等价于如何把一次矩阵乘法切分到多张加速卡上。

线性代数中的分块矩阵乘法给出了两条基本恒等式，构成了整个张量并行的数学根基。第一条恒等式保持左矩阵 $X$ 完整，将右矩阵 $A$ 沿列方向（即输出特征维）切分为两个子块：

$$X \begin{bmatrix} A_0 & A_1 \end{bmatrix} = \begin{bmatrix} X A_0 & X A_1 \end{bmatrix}$$

该切分方式称为列并行（column parallelism）。在包含 $T$ 张加速卡的张量并行组内，输入激活 $X$ 在每张卡上持有一份数值相同的副本，第 $i$ 张卡仅存放权重列分片 $A_i \in \mathbb{R}^{h \times (h_{\text{out}}/T)}$，独立算出输出张量的第 $i$ 个列分片 $Y_i = X A_i$。列并行的前向计算过程无需跨卡交换数据，只有当下游算子要求看到完整输出 $Y$ 时，才需在末尾调用一次全收集（all-gather，将各卡持有的分片按切分维度拼接并广播到组内所有卡）。

第二条恒等式将右矩阵 $A$ 沿行方向（即输入特征维，也是矩阵乘法的归约维）切分为上下两个子块，同时要求左矩阵 $X$ 必须沿列方向做对应的配套切分：

$$\begin{bmatrix} X_0 & X_1 \end{bmatrix} \begin{bmatrix} A_0 \\ A_1 \end{bmatrix} = X_0 A_0 + X_1 A_1$$

该切分方式称为行并行（row parallelism）。第 $i$ 张卡持有输入列分片 $X_i \in \mathbb{R}^{(b \cdot s) \times (h/T)}$ 与权重行分片 $A_i \in \mathbb{R}^{(h/T) \times h_{\text{out}}}$，本地矩阵乘产出的结果 $Z_i = X_i A_i$ 已经具备完整的输出形状 $(b \cdot s, h_{\text{out}})$，但每个元素仅包含归约内积中的 $1/T$ 项贡献。为了恢复数值正确的输出 $Z = \sum_{i=0}^{T-1} Z_i$，各卡必须在出口调用一次求和全归约（all-reduce，对所有卡上的同形状张量执行逐元素规约求和，并把完整结果分发回每一张卡）。

站在分布式张量状态机的视角审视上述两种切法，一个跨多卡分布的逻辑张量在任意时刻必然处于三种语义状态之一：第一种是复制状态（replicated），每张卡都保存完整且数值一致的张量；第二种是分片状态（sharded），张量沿某一特定轴均分，每张卡仅保存局部切片；第三种是部分和状态（partial），每张卡持有的张量在形状上与全局张量相同，但必须跨卡相加才能还原真实数值。张量并行中的所有通信开销，本质上都源自算子推进过程中这三种分布式状态之间的转换：

| 源状态 | 目标状态 | 对应操作或集合通信原语 | 环形实现单卡发送字节量（设完整张量为 $V$ 字节） |
| --- | --- | --- | --- |
| 分片 | 复制 | 全收集（all-gather） | $\frac{T-1}{T} V$ |
| 部分和 | 复制 | 全归约（all-reduce） | $2\frac{T-1}{T} V$ |
| 部分和 | 沿某维分片 | 归约散播（reduce-scatter，求和后按指定维度切块分发） | $\frac{T-1}{T} V$ |
| 复制 | 沿某维分片 | 本地内存切片（local slice） | $0$（零通信） |
| 沿维 $u$ 分片 | 沿维 $v$ 分片 | 全对全（all-to-all，各卡向其余每张卡发送专属子块完成分布式转置） | $\frac{T-1}{T} V$ |

表中末列揭示了一条贯穿后续序列并行设计的流量守恒关系：在环形算法下，一次全归约的单卡发送字节量恰好等于一次归约散播与一次全收集之和。若从循环嵌套视角观察矩阵乘法 $C_{m,n} = \sum_k A_{m,k} B_{k,n}$，输出下标 $m$ 与 $n$ 属于互不依赖的空间循环，切分它们不产生部分和（列并行切分 $n$）；内积下标 $k$ 属于归约循环，切开后必在出口触发跨卡规约（行并行切分 $k$）。数据并行在前向切分样本维 $m$ 而零通信，反向算权重梯度 $\mathrm{d}W = X^{\mathsf T} \mathrm{d}Y$ 时样本维变成归约维 $k$，由此触发梯度全归约。两者底层遵循同一套分块归约法则。

如果孤立地切分单次矩阵乘法，无论列并行配全收集还是行并行配全归约，每次线性投影都要付出一次集合通信。Megatron-LM[^815-shoeybi-2019] 的关键洞察在于将两层连续的线性投影配对考察。以标准前馈网络 $Y = \mathrm{GeLU}(X W_1)$、$Z = Y W_2$ 为例，其中升维矩阵 $W_1$ 的形状为 $(h, 4h)$，降维矩阵 $W_2$ 的形状为 $(4h, h)$。倘若尝试对第一个矩阵 $W_1$ 采用行并行，各卡产出的 $X_i W_{1,i}$ 处于部分和状态；由于高斯误差线性单元（Gaussian error linear unit，简称 GeLU）是非线性函数，满足不等式 $\mathrm{GeLU}(U_0 + U_1) \neq \mathrm{GeLU}(U_0) + \mathrm{GeLU}(U_1)$，各卡无法在部分和上直接计算激活函数，必须在非线性层之前被迫插入一次全归约。

反过来采用“先列并行、后行并行”的配对顺序，局面就豁然开朗。令升维矩阵 $W_1$ 按列切分为 $W_{1,i} \in \mathbb{R}^{h \times (4h/T)}$，各卡算出的 $X W_{1,i}$ 处于沿特征维切开的分片状态；由于 GeLU 属于逐元素（element-wise）运算，对各个列分片独立施加 GeLU，与先拼成完整张量再施加 GeLU 拥有完全等价的数学结果：

$$\mathrm{GeLU}\!\left(X \begin{bmatrix} W_{1,0} & W_{1,1} \end{bmatrix}\right) = \begin{bmatrix} \mathrm{GeLU}(X W_{1,0}) & \mathrm{GeLU}(X W_{1,1}) \end{bmatrix}$$

这意味着从第一层矩阵乘进入非线性激活无需任何跨卡通信。更为巧妙的是，激活后的分片输出 $Y_i = \mathrm{GeLU}(X W_{1,i})$ 恰好处于沿列切分的状态，直接满足第二层行并行矩阵 $W_{2,i} \in \mathbb{R}^{(4h/T) \times h}$ 对输入布局的要求。各卡紧接着在本地算出部分和 $Z_i = Y_i W_{2,i}$，直到整个前馈子层的出口才执行唯一一次全归约恢复 $Z = \sum_i Z_i$。现代大模型广泛采用的门控线性单元（如 SwiGLU，$Z = (\sigma(X W_{\text{gate}}) \odot (X W_{\text{up}})) W_{\text{down}}$）同样契合这一配对：$W_{\text{gate}}$ 与 $W_{\text{up}}$ 同步按列切分，逐元素的激活与哈达玛积（Hadamard product）全部在分片内本地完成，$W_{\text{down}}$ 按行切分并在出口汇总。这种设计体现了分布式算子切分的一条普遍准则：让体积最大的 $4h$ 维中间激活保持分片驻留本地，把跨卡同步推迟到体积较小的 $h$ 维残差边界张量上。

![前馈网络先按列切再按行切消去中间通信的分块矩阵流](fig/mlp_col_row_pairing.svg)

下面的代码实现了带均方根层归一化（root mean square layer normalization，简称 RMSNorm）与残差连接的列行配对张量并行前馈块，清晰展示了零中间通信的本地计算与出口全归约：

```python
def tp_mlp_block(x_rep, norm_w, w1_shards, w2_shards, tracker):
    """普通张量并行前馈块：归一化与残差在每卡完整复制，末尾执行一次全归约。"""
    t = len(w1_shards)
    partials = []
    for r in range(t):
        u_local = rmsnorm(x_rep, norm_w)
        h_local = gelu(matmul(u_local, w1_shards[r]))
        partials.append(matmul(h_local, w2_shards[r]))
    z_full = all_reduce_sum(partials, tracker)
    return [
        [x_rep[i][j] + z_full[i][j] for j in range(len(x_rep[0]))]
        for i in range(len(x_rep))
    ]
```

同一套“先列后行”模式迁移到多头注意力（multi-head attention，简称 MHA）子层时，与多头结构形成了天然的物理对齐。设模型共有 $N_h$ 个注意力头，每个头的维度为 $d_k = h / N_h$。对 $W_Q, W_K, W_V$ 实施列并行，等价于沿注意力头维度将头均匀分配给 $T$ 张加速卡：每张卡完整持有 $N_h / T$ 个头的查询、键、值序列，在本地独立完成缩放点积注意力 $\mathrm{softmax}(Q_i K_i^{\mathsf T} / \sqrt{d_k}) V_i$，全程不产生任何跨卡依赖；随后，输出投影矩阵 $W_O$ 按行（即按头归属维度）切分，每张卡将本地 $N_h / T$ 个头的输出投影回 $h$ 维部分和，再经子层出口的一次全归约相加并与残差支路汇合。

对于旨在压缩推理键值缓存的分组查询注意力（grouped-query attention，简称 GQA，由多个查询头共享一组键值头）与多查询注意力（multi-query attention，简称 MQA，所有查询头共享单一键值头），按头切分引入了一条刚性的拓扑约束：设键值头总数为 $N_{kv}$，标准无冗余切分要求张量并行度 $T$ 整除且不超过 $N_{kv}$。例如某模型配置 64 个查询头与 8 个键值头，当 $T = 8$ 时每张卡恰好分得 8 个查询头与 1 个完整的键值头；倘若强行将张量并行度扩至 $T = 16$，单个键值头无法在不引入核内通信的前提下拆半计算注意力分数，工程上只能在相邻两张卡之间复制相同的键值头权重并在反向传播时额外同步其梯度，这会削弱显存缩减收益。

![注意力与前馈子层按头与按列行配对切分的关键路径](fig/mha_tp_critical_path.svg)

观察整层的数据流图可以准确清点单层的通信次数。定义一对共轭通信算子 $f$ 与 $g$：子层入口的算子 $f$ 在前向传播中是零开销的恒等映射（输入激活本身已处于复制状态），在反向传播中则必须执行一次全归约（根据多元链式法则，复制输入 $X$ 汇总了 $T$ 条列并行支路的梯度贡献 $\partial \mathcal{L}/\partial X = \sum_{i=0}^{T-1} (\partial \mathcal{L}/\partial Y_i) W_{1,i}^{\mathsf T}$，每卡本地仅算出其中一项部分和）；子层出口的算子 $g$ 则恰恰相反，前向传播执行一次全归约汇总行并行部分和，反向传播对复制梯度执行零开销的恒等透传。由于每个解码器层串联了注意力与前馈两个子层，单层在前向传播中触发 2 次全归约，在反向传播中同样触发 2 次全归约，合计每层每步必须完成 4 次关键路径全归约。

把真实的硬件与模型参数代入上述公式，就能算清张量并行不可逾越的物理带宽边界。选取单节点配备 8 张 H100 SXM 80 GB 加速卡的标准集群作为基准锚点：节点内 8 卡通过第三代 NVSwitch 全互联，单卡单向有效链路带宽约为 450 GB/s；跨节点通过 400 Gb/s 远程直接内存访问（remote direct memory access，简称 RDMA）网络互联，单卡对应单向网卡带宽约为 50 GB/s，两者相差整整 9 倍。考察一个隐藏维 $h = 8192$、层数 $L = 80$（对应 70B 参数规模）、单卡微批词元数 $b \cdot s = 4096$ 的训练任务，采用脑浮点半精度（brain floating point 16，简称 BF16，每元素占 2 字节）存储激活。此时，单个残差边界激活张量的体积为：

$$V = 4096 \times 8192 \times 2\text{ B} = 67108864\text{ B} = 64\text{ MiB}$$

在环形全归约算法中，单次操作要求每张卡在全双工链路上同时向外发送并向内接收 $2\frac{T-1}{T} V$ 字节的数据：当 $T = 8$ 时精确单向流量为 $112\text{ MiB}$，渐近上界（忽略 $(T-1)/T$ 折减系数）约为 $2V = 128\text{ MiB}$。单层前反向共 4 次全归约，80 层模型单步训练累计执行 320 次全归约，单卡精确收发流量为 $35\text{ GiB}$，按渐近口径计则超过 $40\text{ GiB}$（约合十进制 43.0 GB）。

与数据并行中可在反向传播期间与前序层梯度计算流水重叠的桶式全归约不同，张量并行的这 320 次全归约严丝合缝地卡在层间串行依赖链上：第 $\ell$ 层出口的全归约尚未收齐，第 $\ell + 1$ 层入口的层归一化就拿不到完整输入向量，因而无法与相邻层的计算重叠。在单节点 8 卡内部，依靠 450 GB/s 的单向 NVSwitch 带宽，传输约 40 GiB 数据仅耗时约 84 ms 至 95 ms（百毫秒量级）；对比 70B 模型在 4096 词元上跨 8 张 H100 的单步前反向计算耗时（按单卡有效算力 400 TFLOP/s 至 450 TFLOP/s 计约为 430 ms），百毫秒级的机内同步开销完全处于可承受区间。一旦将张量并行组扩出单节点（例如 $T = 16$ 跨两台服务器），环形或树形全归约的瓶颈链路立刻跌落至 50 GB/s 的跨机 RDMA 网络，单步阻塞通信时间陡增至 750 ms 至 860 ms，叠加上跨交换机多跳延迟后逼近 1 秒，反过来远超计算耗时本身。

从计算强度（每通信 1 字节所支撑的浮点运算次数）也能推导出一致的定性规律。对形状为 $(h, h)$ 的线性层，单卡分摊的矩阵乘浮点运算量为 $2 (b \cdot s) h^2 / T$，随并行度 $T$ 增大而线性递减；边界全归约的数据量却固定在 $4 (b \cdot s) h$ 字节附近，几乎不随 $T$ 减小。两者相除得到的通信计算强度正比于 $h / T$，每将张量并行度翻一倍，计算强度就恶化一半，而且单卡分片矩阵乘会退化成“瘦长条”形状，导致张量核心（Tensor Core）分块填充率下滑。实测吞吐曲线清晰印证了这一断崖：在单节点内部从 $T = 2$ 扩至 $4$、再扩至 $8$ 时，单卡每秒词元吞吐仅平缓回落约 10% 至 12%；而从 $T = 8$ 跨节点跳至 $T = 16$ 的瞬间，单卡吞吐立即下跌逾 42%。工业界大规模预训练（从百亿模型直至万亿参数配置）普遍遵循一条工程铁律：张量并行度只取能装下单层状态的最小值，且封顶在单节点高带宽域（通常 8 卡）以内，跨节点规模扩展交由流水线并行与数据并行承担。

![节点内 NVSwitch 与跨节点 RDMA 下张量并行耗时与吞吐悬崖](fig/tp_scaling_cliff.svg)

除主干解码器层外，首尾两端的词表嵌入层 $E \in \mathbb{R}^{V_{\text{vocab}} \times h}$ 与语言模型输出头在十万级大词表（如 $V_{\text{vocab}} = 128256$）下同样体量惊人：仅单个词嵌入表在 $h = 8192$ 时就包含逾 10.5 亿参数（BF16 下占 2 GiB），必须纳入张量并行切分。输入侧的词表并行嵌入将词表按行均分为 $T$ 段连续编号区间，第 $r$ 张卡仅存放词编号区间 $[v_{\text{start}}, v_{\text{end}})$ 对应的子表。查表时，各卡先构造区间布尔掩码，将命中区间的全局词编号平移为本地偏移 `id - v_start`，并将未命中区间的临时索引置零以防数组越界；查出本地向量后，必须再次利用布尔掩码把未命中位置的输出显式清零（否则未命中词会错误携带本地第 0 行词向量），最后经一次全归约求和即可拼回完整词嵌入序列。

输出侧的语言模型投影头 $h \to V_{\text{vocab}}$ 采用列并行切分，每张卡直接算出词表维分片对数几率 $L_r \in \mathbb{R}^{(b \cdot s) \times (V_{\text{vocab}}/T)}$。倘若为了计算交叉熵损失而在出口执行全收集拼回完整对数几率矩阵，在 $b \cdot s = 4096$、$V_{\text{vocab}} = 128256$ 下，仅单步半精度对数几率就重达 1 GiB，转换成单精度浮点数（FP32）执行归一化指数函数（softmax）更要额外吞噬逾 2 GiB 显存与可观的通信带宽。损失并行（loss parallelism）通过在线分解对数配分函数彻底消除了这次全词表收集：各卡先在本地词表分片上求每行最大值 $m_{r,t}$，执行第一次标量全归约取最大值得全局行最大值 $m_t = \max_r m_{r,t}$ 以保证指数运算数值稳定；接着各卡在本地计算平移指数和 $\sum_k \exp(L_{r,t,k} - m_t)$ 以及真实标签命中位置的分片对数几率（未命中卡记 0），再执行两次标量求和全归约得出全局配分分母与目标项 $x_{t, y_t}$，即可在本地精确合成交叉熵 $-\left(x_{t, y_t} - m_t - \ln \sum \exp(L_t - m_t)\right)$ 及其分片解析梯度。三次全归约每次传输的仅是长度为 $b \cdot s = 4096$ 的一维单精度向量（16 KiB），通信字节量比全收集 1 GiB 矩阵缩减了四个数量级以上。

![词表切分投影与免全收集在线并行交叉熵数据流](fig/vocab_loss_parallel.svg)

下面这段代码完整呈现了免全收集的词表并行交叉熵前向归约流程：

```python
    local_max = [[max(row) for row in shard] for shard in logits_shards]
    global_max = [max(local_max[r][i] for r in range(t)) for i in range(n_tok)]

    exp_shards = []
    local_sum_exp = [[0.0] * n_tok for _ in range(t)]
    local_target_logit = [[0.0] * n_tok for _ in range(t)]
    for r in range(t):
        v_start, v_end = r * vocab_per_rank, (r + 1) * vocab_per_rank
        rank_exp = []
        for i, row in enumerate(logits_shards[r]):
            exps = [math.exp(val - global_max[i]) for val in row]
            rank_exp.append(exps)
            local_sum_exp[r][i] = sum(exps)
            if v_start <= targets[i] < v_end:
                local_target_logit[r][i] = row[targets[i] - v_start]
        exp_shards.append(rank_exp)

    global_sum_exp = [sum(local_sum_exp[r][i] for r in range(t)) for i in range(n_tok)]
    target_logit = [sum(local_target_logit[r][i] for r in range(t)) for i in range(n_tok)]
    losses = [
        -(target_logit[i] - global_max[i] - math.log(global_sum_exp[i]))
        for i in range(n_tok)
    ]
```

## 张量并行的实现

把分块矩阵代数落地为工业级深度学习框架代码，核心在于让集合通信原语无缝接入自动微分图。在动态图框架中，开发者无需在反向传播路径上手工编写发送与接收指令，只需把前文定义的共轭算子对 $f$ 与 $g$（以及更一般的全收集与归约散播转置对）封装为同时具备前向与反向方法的自定义自动求导函数：前向做全收集的算子，其反向梯度传播恰好是对上游梯度做归约散播；前向做本地切片的算子，其反向梯度传播恰好是全收集；前向恒等的复制分支算子 $f$，其反向传播则是将各分片回传的输入梯度部分和做全归约相加。下面的代码验证了列并行接行并行线性块在反向传播中通过算子 $f$ 汇总输入梯度的精确对称关系：

```python
def tp_linear_col_row_backward(x_rep, w1_shards, w2_shards, dz_rep, tracker):
    """验证共轭算子 f/g：前向出口 g 全归约，反向入口 f 对输入梯度做全归约。"""
    t = len(w1_shards)
    dx_partials, dw1_shards, dw2_shards = [], [], []
    for r in range(t):
        h_local = matmul(x_rep, w1_shards[r])
        dw2_shards.append(matmul(transpose(h_local), dz_rep))
        dh_local = matmul(dz_rep, transpose(w2_shards[r]))
        dw1_shards.append(matmul(transpose(x_rep), dh_local))
        dx_partials.append(matmul(dh_local, transpose(w1_shards[r])))
    dx_full = all_reduce_sum(dx_partials, tracker)
    return dx_full, dw1_shards, dw2_shards
```

当模型中相邻两个算子选择了互不兼容的分片布局时，系统必须在有向图的边上自动插入张量重排布（tensor redistribution）通信原语。复制、行分片与列分片构成一个闭合转换三角：从任意分片升维回复制状态调用全收集，从复制降维回任意分片仅需零开销的本地内存切片，而在行分片与列分片之间直接切换切分轴则调用全对全。“先列后行”配对之所以高效，正是因为上游列并行的输出状态与下游行并行的输入状态在中间节点处严丝合缝地对齐为同一维度的分片，令边上的重排布代价归零。

为了避免侵入修改模型前向代码，现代单程序多数据（single program multiple data，简称 SPMD，所有加速卡运行同一份程序代码但各自处理所分配的数据或权重分片）训练框架普遍采用设备网格（device mesh，如 PyTorch 的 `DeviceMesh`，将物理加速卡编号组织为多维逻辑网格）搭配分布式张量（distributed tensor，如 `DTensor`，在本地物理张量外封装逻辑形状及每个网格维度上的 `Replicate()`、`Shard(dim)` 或 `Partial()` 状态标记）。工程师只需为目标模型编写一份声明式切分字典，例如指定注意力层的查询键值投影采用 `ColwiseParallel`、输出投影采用 `RowwiseParallel`、归一化层采用 `SequenceParallel`，并将交叉熵计算包裹进 `loss_parallel` 上下文，框架便会在模块入口与出口自动挂载可微重排布钩子，把单机模型转换为多维并行图。

工程实现中最隐蔽的数值故障往往出在随机数生成器（random number generator，简称 RNG）的状态管理上，必须严格区分复制区与分片区两套种子纪律。在模型参数初始化阶段，假如组内 $T$ 张卡沿用完全相同的随机种子各自初始化分片权重，每张卡上的注意力头或前馈列分片就会退化为完全雷同的克隆矩阵，破坏模型有效秩；因此分片参数初始化必须按卡号偏移随机种子（或由同一种子生成完整矩阵后切片）。到了前向训练执行随机失活（dropout，按固定概率随机将部分激活置零并缩放其余元素以防止过拟合）时，规则恰好一分为二：作用在纯张量并行残差边界等复制激活上的随机失活，组内所有卡必须共享完全同步的相同随机种子，否则同一逻辑张量在不同卡上被掩掉的位置各异，前向同步假设立即崩溃；反之，作用在注意力头分片内部或前馈网络 $4h/T$ 中间分片上的随机失活，每张卡必须维护彼此独立的差异化随机种子流，如此拼合起来才等价于单卡在完整大张量上施加独立随机掩码。这套种子耦合带来两项运维推论：其一，训练检查点（checkpoint）同时绑定了分片权重与各卡随机状态流，调整张量并行度续训时必须借助离线重分片（resharding）工具；其二，由于分片改变了矩阵乘分块顺序，而浮点加法不满足结合律，开启张量并行后的损失曲线与单卡基准在统计上等价，但不会逐比特重合。针对关键路径通信，部分框架实现了细粒度异步张量并行，将全收集或归约散播切分为微块与局部矩阵乘流水并发；由于通信核函数同样占用流多处理器（streaming multiprocessor，简称 SM）资源并争抢显存带宽，实测重叠增益通常低于理论上界。

## 序列并行与上下文并行

审视普通张量并行的显存账本可以发现一处明显的短板：虽然矩阵乘内部的 $4h$ 中间激活和注意力多头激活均已按 $1/T$ 切开，但位于两个子层前后的层归一化（layer normalization，简称 LayerNorm 或 RMSNorm）、残差加法以及边界随机失活算子，依然在组内每张卡上冗余地重复执行，迫使每张卡完整保留多份形状为 $(b, s, h)$ 的残差流激活副本。在隐藏维 8192、单卡序列 4096 词元的 80 层模型中，仅每层两处归一化输入加上残差流的多份 $(b, s, h)$ 半精度张量就要在每张卡上占去十余吉字节的激活显存，限制了微批大小与序列长度的进一步提升。

序列并行（sequence parallelism，简称 SP）[^815-korthikanti-2023] 在不增加哪怕一个字节通信流量的前提下填补了这块拼图。观察层归一化的数学定义，均值与均方根统计量仅沿着单个词元的隐藏特征维 $h$ 归约求取，不同序列位置上的词元彼此完全独立；残差相加与随机失活更是纯粹的逐元素操作。这意味着在非矩阵乘的残差主干区，每张卡只需要完整的隐藏维 $h$，根本不需要持有完整的序列长度 $s$。序列并行据此将残差流、层归一化与边界随机失活统一沿序列维切分为 $(b, s/T, h)$：每张卡仅对分配给自己的 $s/T$ 个词元执行完整 $h$ 维的归一化。

为了衔接序列并行区 $(b, s/T, h)$ 与张量并行矩阵乘区 $(b, s, h)$，系统将原本位于子层出口的那一次全归约一分为二：上游行并行线性层算出形状为 $(b, s, h)$ 的部分和之后，改用一次归约散播（reduce-scatter），在完成跨卡求和的同时直接沿序列维将结果切分为 $(b, s/T, h)$ 散播给各卡，供随后的残差加法、随机失活与下一子层的层归一化在 $1/T$ 序列分片上原地执行；紧接着在进入下一子层的列并行矩阵乘之前，调用一次全收集（all-gather）沿序列维拼回完整的 $(b, s, h)$ 输入。反向传播按自动微分转置规则将两者对调：列并行入口反向做归约散播汇总并切分输入梯度，行并行出口反向做全收集拼回上游梯度。再核对一次通信账本：前向由单层 2 次全归约变成了 2 次归约散播加 2 次全收集，而单次归约散播与单次全收集的环形单卡发送量各为 $\frac{T-1}{T} V$，相加恰好等于单次全归约的 $2\frac{T-1}{T} V$。总通信字节数实现零增长，整张网络中原本冗余复制的全部 $(b, s, h)$ 边界激活显存却实实在在地除以了 $T$（从 64 MiB 降至 $T = 8$ 时的 8 MiB），唯一多出的记账动作仅是在反向传播结束时对层归一化那几千个缩放参数的梯度做一次微不足道的全归约（因为各卡归一化如今看到了不同的词元子集）。

![普通张量并行拆分为归约散播加序列并行加全收集的零额外通信激活减半](fig/sp_rs_ag_memory.svg)

下面的代码展示了序列并行与张量并行配对的前馈子层，对比前文的 `tp_mlp_block` 可以直观验证归约散播加全收集对边界激活的压缩：

```python
def sp_mlp_block(x_seq_shards, norm_w, w1_shards, w2_shards, tracker):
    """序列并行配对张量并行：全收集拼回序列，归约散播求和并切回序列分片。"""
    t = len(w1_shards)
    u_shards = [rmsnorm(x_seq_shards[r], norm_w) for r in range(t)]
    u_full = all_gather_seq(u_shards, tracker)
    partials = [
        matmul(gelu(matmul(u_full, w1_shards[r])), w2_shards[r])
        for r in range(t)
    ]
    z_shards = reduce_scatter_sum_seq(partials, tracker)
    return [
        [
            [x_seq_shards[r][i][j] + z_shards[r][i][j] for j in range(len(norm_w))]
            for i in range(len(x_seq_shards[r]))
        ]
        for r in range(t)
    ]
```

当训练上下文从几千词元扩展到 128K 乃至百万词元级别时，单靠附着在张量并行上的序列并行仍会触碰两重天花板：一方面，序列并行组与张量并行组绑定，并行度受限于单节点 8 卡；另一方面，每次进入列并行线性层与多头注意力时仍需通过全收集恢复整条长序列 $(b, s, h)$，百万词元下的瞬时键值激活依然会撑爆单机显存。上下文并行（context parallelism，简称 CP）突破这一限制的思路，是将沿序列维切分 $(b, s/P, h)$ 推广到跨越 $P$ 张加速卡的整个模型全生命周期：层归一化、线性投影与前馈网络在词元之间毫无交互，各卡全程只处理本地 $s/P$ 个词元，权重按数据并行方式复制并在反向同步梯度即可；全网唯一需要跨词元交互的算子只剩下自注意力机制。围绕如何补齐跨卡词元之间的注意力相关性，演进出了两条互补的技术路线。

第一条路线是环形注意力（ring attention）[^815-liu-2023]。将 $P$ 张卡逻辑上排成单向环，每张卡的本地查询分块 $Q_r$（长度 $c = s/P$）始终驻留不动，同时将键值分块 $(K, V)$ 放入双缓冲沿环逐跳传递 $P - 1$ 轮。在第 $t$ 轮中，每张卡一边调用异步点对点通信把当前手头的键值块发给下一跳邻居并接收上一跳传来的新键值块，一边用当前键值块与本地查询 $Q_r$ 计算分块注意力，并利用与快注意力（FlashAttention）同源的在线归一化指数归约（online softmax，每行仅维护当前运行最大值 $m$、缩放指数累加分母 $\ell$ 与输出累加向量，每收到一块新键值便用 $\exp(m_{\text{old}} - m_{\text{new}})$ 动态修正历史累加值）完成无损增量合并，全程无需物化 $s \times s$ 注意力矩阵，且不受注意力头数上限约束。

环形注意力在自回归因果掩码（causal mask，第 $t$ 个词元只能关注位置不超过 $t$ 的历史词元）下会遭遇严重的算力负载倾斜：若将长度为 $s$ 的序列按自然顺序连续切给 4 张卡，第 0 张卡仅需计算自身下三角小块，其余 3 轮收到的未来键值块全部被掩码跳过，而最后一张卡对所有历史键值块都要做满矩阵计算，4 卡有效工作量之比悬殊至 $1 : 3 : 5 : 7$。工程上的标准解法是对称首尾混排（Zig-Zag partitioning）：将全序列均匀细分为 $2P$ 个子块，令第 $r$ 张卡配对持有头部第 $r$ 块与尾部倒数第 $r$ 块（即下标 $2P - 1 - r$），全局旋转位置编码（rotary position embedding，简称 RoPE）仍按真实全局位置编号施加，如此每张卡承担的有效因果内积对数便实现了严格相等的精确均衡：

```python
def zigzag_partition_indices(seq_len, world_size):
    """对称混排（Zig-Zag）因果序列切分：每卡配对首尾两个块以消除下三角掩码负载不均。"""
    assert seq_len % (2 * world_size) == 0
    sub_block = seq_len // (2 * world_size)
    rank_indices = []
    for r in range(world_size):
        head_start = r * sub_block
        tail_start = (2 * world_size - 1 - r) * sub_block
        indices = list(range(head_start, head_start + sub_block)) + list(
            range(tail_start, tail_start + sub_block)
        )
        rank_indices.append(indices)
    return rank_indices
```

同时需要注意环形注意力的通信掩盖边界：单轮分块注意力计算量正比于 $c^2 = (s/P)^2$，单轮传递键值块的字节数正比于 $c = s/P$，两者之比随 $P$ 增大按 $1/P$ 退化；只有单卡分片长度 $c$ 足够长（通常数千词元以上）且配合分组查询注意力压缩键值体积时，计算耗时才能掩盖环传耗时。

第二条路线是以 DeepSpeed-Ulysses[^815-jacobs-2023] 为代表的全对全头转置。在计算完查询键值投影后、进入核心注意力之前，各卡发起一次全对全通信，将张量的切分维度由“沿序列切分、持全部注意力头 $(b, s/P, H)$”原地转置为“持完整序列、沿注意力头切分 $(b, s, H/P)$”；随后每张卡直接在本地少数几个完整头上调用高度优化的标准整序列快注意力核函数（无需因果混排，也不存在多轮环传启动延迟），算完后再经第二次全对全转置回沿序列切分的 $(b, s/P, H)$ 进入后续投影与前馈层。全对全头转置简洁高效，代价是并行度 $P$ 受键值头总数 $N_{kv}$ 硬性封顶。在超长上下文生产系统中，两条路线常融合为二维统一序列并行（unified sequence parallelism，简称 USP）：机内利用高带宽 NVSwitch 运行全对全头转置，机间通过 RDMA 网络运行环形注意力，两级并行度相乘即可支撑百万级上下文；面对真实预训练语料中长短样本悬殊的分布，调度器还会按词元总数动态调整微批的上下文并行度以避免短样本冗余通信。

![环形注意力与全对全头转置两类长序列上下文并行对比](fig/cp_ring_vs_ulysses.svg)

## 专家并行与混合专家训练

沿着前馈网络的宽度继续扩容时，稠密模型每增加一倍参数就会同步增加一倍单词元浮点运算量。混合专家（mixture of experts，简称 MoE）架构通过稀疏激活打破了参数规模与单步算力的线性捆绑：将解码器层中的单个稠密前馈网络替换为 $E$ 个结构相同、权重独立的专家前馈子网，并配一个轻量级门控路由器 $G(x) = \mathrm{softmax}(x W_g)$；每个词元仅选取门控得分排名前 $k$（通常 $k$ 取 1 至 8，远小于 $E$）的少数专家参与计算并按门控权重加权求和。如此总参数量可扩充至数百亿乃至数千亿，单词元激活计算量却维持在与小型稠密模型相当的水平。

当单层数十至上百个专家的总权重装不进单张卡时，除了沿用张量并行切分单个大专家的内部矩阵，更自然的切分轴是专家并行（expert parallelism，简称 EP）[^815-lepikhin-2021]：直接沿专家编号维度将 $E$ 个完整专家均匀分布到 $P_{\text{ep}}$ 张加速卡上，每张卡驻留 $E / P_{\text{ep}}$ 个独立专家。由于专家并行不切分非专家模块（如注意力层与词嵌入层），它在五维混合并行网格中总是与数据并行共享同一批硬件资源：在注意力子层，这 $P_{\text{ep}}$ 张卡按数据并行（或上下文并行）方式各自持有互不重叠的本地词元批次；进入混合专家子层时，各卡先并行算出本地词元的 top-$k$ 目标专家编号，随后执行第一次全对全通信（称为派发，dispatch），把每个词元的 $h$ 维隐藏向量投递到其目标专家所在的加速卡；各卡收齐发往本地专家的全部词元后，重排为按专家分桶的连续张量并调用分组矩阵乘法（grouped GEMM，在单次核函数启动中批量并行完成多个尺寸各异的专家矩阵乘，避免逐专家使用循环启动数十次碎小核函数导致算力利用率跌至个位数）算出专家输出；最后执行第二次全对全通信（称为回收，combine），将输出向量按原路径送回词元出发卡，乘上门控系数还原出原始序列顺序。单层两次全对全的单卡理论发送量约为 $2 \cdot B_{\text{tok}} \cdot h \cdot b_{\text{elem}} \cdot k \cdot (P_{\text{ep}} - 1) / P_{\text{ep}}$ 字节（$B_{\text{tok}}$ 为单卡本地词元数，$b_{\text{elem}}$ 为元素字节数），这在分布式状态机视角下正是从“按样本维分片”切换到“按专家维分片”再切回来的两次边界重排布代价。

![专家并行全对全词元派发与回收数据流](fig/ep_all_to_all_flow.svg)

混合专家训练的系统吞吐受制于两道紧密咬合的工程挑战。第一道挑战是由动态数据路由引发的专家负载偏斜。与张量并行和序列并行中各卡严格均等的计算切分不同，每个专家分得多少词元完全取决于当前批次语料与门控权重；由于派发和回收两次全对全都是整组同步栅栏，哪怕只有一张卡上的热门专家聚集了三倍于均值的词元，其余 $P_{\text{ep}} - 1$ 张卡算完后也只能原地空等最慢卡收尾，整组有效吞吐完全由负载最重的那张卡决定。工程上通常从容量截断与路由均衡两端协同治理：一方面设定容量因子（capacity factor）$c_f \ge 1.0$，将单个专家单步最多接收的词元上限截断为 $C = \lceil c_f \cdot k \cdot B_{\text{tok}} \cdot P_{\text{ep}} / E \rceil$，超出容量的溢出词元直接走残差支路跳过或降级重路由以锁定显存与最坏时延上界；另一方面在损失函数中叠加鼓励各专家词元占比均匀的辅助负载均衡损失，或者采用无辅助损失的动态专家偏置项（为长期过载专家的路由打分略微下调偏置、为空闲专家上调偏置，在不干扰语言建模主损失梯度的前提下维持动态均衡）[^815-deepseek-2024]。

第二道挑战是跨节点全对全通信的拓扑收敛与计算重叠。当专家并行扩展至数十卡跨越多台服务器（例如 DeepSeek-V3 采用 64 路跨节点专家并行）时，无约束的 top-$k$ 路由会让单个词元发往过多远端节点，在跨机 50 GB/s RDMA 链路上造成扇出拥塞。生产系统一方面引入节点受限路由（限制单词元的 top-$k$ 专家最多分布在 $M$ 个物理节点内，机内先合并目的域再跨网卡传输、落地后经 NVSwitch 扇出），另一方面采用双微批交错调度，将前一个微批的全对全通信与后一个微批的注意力或专家分组矩阵乘在独立硬件流上重叠，把跨机全对全开销隐藏在计算耗时之下。

纵观本小节的演进主线，张量并行借列行配对与词表损失并行拆开了单层大权重矩阵，序列并行借归约散播与全收集的等流量拆分消除了边界冗余复制激活，上下文并行与专家并行又分别借环形传递和全对全转置突破了超长序列与稀疏容量的扩展瓶颈。然而，对每个稠密主干层而言，每层 4 次关键路径阻塞同步的物理铁律决定了层内切分只能驻留在单节点 8 卡 450 GB/s 的高速互联域内。当数百亿乃至数千亿参数模型在单节点 8 卡总计 640 GB 显存内仍装不下全部网络层、必须在 50 GB/s 跨节点网络上继续纵向拆分时，并行策略就必须转向按层段切分模型深度的流水线并行。

## 参考来源

| 来源类型 | 课程、文献或手册名称 | 对应核心内容 |
| --- | --- | --- |
| 学术论文 | Shoeybi et al., *Megatron-LM: Training Multi-Billion Parameter Language Models Using Model Parallelism* (arXiv:1909.08053, 2019) | 前馈与注意力先列后行配对切分、共轭算子 $f/g$ 与词表并行损失 |
| 学术论文 | Korthikanti et al., *Reducing Activation Recomputation in Large Transformer Models* (MLSys, 2023) | 序列并行将全归约拆为归约散播加全收集、零额外通信字节削减边界激活 |
| 学术论文 | Liu et al., *Ring Attention with Blockwise Transformers for Near-Infinite Context* (ICLR, 2024) | 环形注意力点对点传键值块、在线指数归约合并与通信计算重叠 |
| 学术论文 | Jacobs et al., *DeepSpeed Ulysses: System Optimizations for Enabling Training of Extreme Long Sequence Transformer Models* (arXiv:2309.14509, 2023) | 全对全序列维与注意力头维转置及长序列线性通信复杂度分析 |
| 学术论文 | Lepikhin et al., *GShard: Scaling Giant Models with Conditional Computation and Automatic Sharding* (ICLR, 2021) | 混合专家架构、专家并行全对全词元派发回收与容量因子截断机制 |
| 技术报告 | DeepSeek-AI, *DeepSeek-V3 Technical Report* (arXiv:2412.19437, 2024) | 无辅助损失负载均衡偏置、节点受限专家路由与双微批全对全计算重叠 |
| 开源手册 | Hugging Face, *The Ultra-Scale Playbook: Training LLMs on GPU Clusters*（含 Picotron 与 Nanotron 文档） | 张量并行跨节点吞吐断崖实测、序列并行批大小扩展与上下文并行对比 |
| 大学课程 | CMU 10-414/714 *Deep Learning Systems* & CMU 15-442/642 *Machine Learning Systems* | 复制/分片/部分和三态状态机转换、数据并行与张量并行通信复杂度对比 |
| 大学课程 | UCSD CSE 234 *Data Systems for Machine Learning* & UC Berkeley *Scalable AI* | 循环嵌套空间维与归约维切分分类、分组矩阵乘与混合专家端到端性能优化 |
| 大学课程 | Stanford CS149 *Parallel Computing* & MIT 6.5940 *TinyML and Efficient Deep Learning Computing* | 归约维切分通信重叠定量算例、多维并行策略显存与算力利用率权衡 |
| 教材与讲义 | 陈云霁等《智能计算系统》（第二版）、AISystem 分布式训练讲义、FlagOS 开放课程与 FlagScale 实践文档 | 可微分集合通信算子、张量重排布三角与二维统一序列并行工程实践 |

[^815-shoeybi-2019]: Mohammad Shoeybi, Mostofa Patwary, Raul Puri, Patrick LeGresley, Jared Casper, and Bryan Catanzaro. Megatron-LM: Training Multi-Billion Parameter Language Models Using Model Parallelism. *arXiv preprint arXiv:1909.08053*, 2019.
[^815-korthikanti-2023]: Vijay Anand Korthikanti, Jared Casper, Sangkug Lym, Lawrence McAfee, Michael Andersch, Mohammad Shoeybi, and Bryan Catanzaro. Reducing Activation Recomputation in Large Transformer Models. *Proceedings of Machine Learning and Systems (MLSys)*, 2023.
[^815-liu-2023]: Hao Liu, Matei Zaharia, and Pieter Abbeel. Ring Attention with Blockwise Transformers for Near-Infinite Context. *International Conference on Learning Representations (ICLR)*, 2024.
[^815-jacobs-2023]: Sam Ade Jacobs, Masahiro Tanaka, Chengming Zhang, Minjia Zhang, Shuaiwen Leon Song, Samyam Rajbhandari, and Yuxiong He. DeepSpeed Ulysses: System Optimizations for Enabling Training of Extreme Long Sequence Transformer Models. *arXiv preprint arXiv:2309.14509*, 2023.
[^815-lepikhin-2021]: Dmitry Lepikhin, HyoukJoong Lee, Yuanzhong Xu, Dehao Chen, Orhan Firat, Yanping Huang, Maxim Krikun, Noam Shazeer, and Zhifeng Chen. GShard: Scaling Giant Models with Conditional Computation and Automatic Sharding. *International Conference on Learning Representations (ICLR)*, 2021.
[^815-deepseek-2024]: DeepSeek-AI. DeepSeek-V3 Technical Report. *arXiv preprint arXiv:2412.19437*, 2024.
