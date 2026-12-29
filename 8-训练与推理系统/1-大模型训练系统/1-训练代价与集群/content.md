# 训练代价与集群

将混合精度训练下的 70 亿参数语言模型直接加载到一张 80 GB 显存的加速卡上，程序在执行第一次矩阵乘法之前就会因显存耗尽而终止。按照主流训练配方，每个参数在显存中需要常驻 16 字节的模型状态，70 亿参数仅静态状态就占去 112 GB，远超单卡物理容量。即便假定存在一张显存无限大的单卡，在 15 万亿词元（token）语料上完成这 70 亿参数的预训练也需要约 $6.3 \times 10^{23}$ 次浮点运算（floating-point operations，简称 FLOP）。以单张 H100 SXM 加速卡半精度稠密峰值 989 TFLOP/s、实际有效利用率四成折算，单卡连续运行需要约 50.5 年；若将模型规模推至前沿常见的 700 亿参数，单卡耗时将超过五百年。

单卡装不下模型状态与激活，单机算不完海量词元，这两个定量事实决定了多卡多机协同是大模型预训练唯一可行的执行方式，系统效率直接决定一项训练工程能否在经济与工期上成立。以 700 亿参数配 15 万亿词元的预训练任务为例，集群整体算力利用率从 30% 提升到 50%，即可省下约 236 万 GPU 小时与超过 2.3 GWh 的电能，折合数百万美元的直接算力支出。整套分布式训练技术栈都围绕显存容量、计算效率与通信开销三者的定量交换展开：激活重计算用额外算力换取显存空间，参数分片用集合通信换取显存冗余消除，张量并行与流水线并行则用节点内高频通信或流水线空闲气泡换取超大模型跨卡驻留。算清显存与算力底账，俯瞰切分训练步的并行维度，并摸清物理集群的拓扑、存储、调度与上线验收机制，是一切并行系统落地的起点。

## 单卡显存墙与算力时间账本

大模型分布式训练发展为独立工程学科，根源在于模型算力需求增速与单芯片算力供给增速的长期剪刀差。2010 年代后，通用单芯片性能每 18 个月的增幅从约 2 倍放缓至约 1.05 倍，而深度学习预训练对总算力的需求呈指数级攀升[^811-sevilla-2022]。从通用中央处理器（central processing unit，简称 CPU）转向图形处理器（graphics processing unit，简称 GPU）与张量处理器（tensor processing unit，简称 TPU）等专用加速器，每一次架构换代只能把供给曲线的截距整体抬高一个台阶，却无法拉平需求与供给两条曲线的斜率差。显存容量的剪刀差更为尖锐：从 2016 年 16 GB 的 P100 到 2022 年 80 GB 的 H100，单卡高带宽显存（high bandwidth memory，简称 HBM）六年仅增长至 5 倍，同期前沿语言模型的参数规模却增长了四到五个数量级。

一步训练的显存占用由静态常驻模型状态与动态激活两部分构成。现代预训练普遍采用混合精度配合带解耦权重衰减的自适应矩估计优化器（adaptive moment estimation with decoupled weight decay，简称 AdamW）：前向与反向传播使用 2 字节的脑浮点半精度（brain floating point 16-bit，简称 BF16）或 IEEE 半精度（FP16）驱动高速张量核心（Tensor Core），而在参数更新阶段维护 4 字节单精度浮点（FP32）的主参数副本与动量统计量，防止微小的梯度更新量在半精度尾数下发生下溢归零。逐项清点单个参数的常驻开销：半精度参数占 2 字节、半精度梯度占 2 字节、单精度主参数副本占 4 字节、单精度一阶动量矩占 4 字节、单精度二阶方差矩占 4 字节，五项合计每参数 16 字节。由此可直接验算：70 亿参数常驻状态为 112 GB，700 亿参数为 1120 GB，1750 亿参数达 2800 GB，2000 亿参数更达 3200 GB。

静态状态之外，前向传播还须暂存各层中间输出供反向传播按链式法则求取权重梯度，这部分动态占用称为激活（activation）显存。对于层数为 $L$、隐藏维为 $h$、注意力头数为 $a$ 的标准自回归架构，在微批大小（micro-batch size）为 $b$、序列长度为 $s$ 时，不做重算的每层激活约为 $s b h (34 + 5 a s / h)$ 字节，随微批、序列长度、隐藏维与层数同步增长。以 32 层、隐藏维 4096、32 头的 70 亿参数模型在 $b = 2$、$s = 4096$ 下核算，原始激活高达 208.3 GB，几乎是静态状态的两倍；即便开启选择性激活重计算，将随序列长度平方增长的注意力分数与归一化中间态丢弃并在反向阶段重算（每层保留 $34 s b h$ 字节），单副本激活仍占 36.5 GB，此外还需预留集合通信临时缓冲区与显存分配器碎片。

![混合精度 AdamW 下 70 亿参数模型仅常驻状态即占 112 GB 超出单卡 80 GB 上限，且 15 万亿词元单卡需 50.5 年，千卡并行可压缩至 18.0 天。](fig/memory-and-compute-wall.svg)

在稠密自回归模型中，一次前向传播里每个参数对每个输入词元执行一次乘加（计 2 次浮点运算）；反向传播既要求取输入激活梯度，又要求取当前层权重梯度，运算量约为前向的两倍（计 4 次浮点运算）。设非嵌入主干参数量为 $N$，训练总词元数为 $D$，预训练总运算量近似为 $C \approx 6ND$。该式略去了注意力分数矩阵的 $O(s^2)$ 项与词表嵌入层零头，不仅便于容量规划，也能反向复核公开文献数据：例如 1750 亿参数的 GPT-3 训练 3000 亿词元，按 $6ND$ 算出总运算量为 $3.15 \times 10^{23}$ FLOP，与原始论文汇报的 $3.14 \times 10^{23}$ FLOP 高度吻合；以单卡峰值 112 TFLOP/s 的早期 V100 折算，8 张卡若按约 31% 的实测利用率运行恰好需要 36 年，扩展至 512 张卡则缩短至约 6.8 个月，与早期工程统计完全自洽。

由于逐元素访存受限算子、流水线空闲与未隐藏的网络通信都会占用墙钟时间，业界采用模型算力利用率（model FLOPs utilization，简称 MFU，即模型本身必需的 $6ND$ 理论运算量与实测耗时内硬件峰值总算力的比值）衡量真实训练进展[^811-narayanan-2021]：

$$\text{MFU} = \frac{6 N D_{\text{step}}}{t_{\text{step}} \times G \times P_{\text{peak}}}$$

式中 $D_{\text{step}}$ 为单步全局词元数，$t_{\text{step}}$ 为单步实测耗时，$G$ 为加速卡总数，$P_{\text{peak}}$ 为单卡对应精度的稠密峰值算力。与之并存的硬件算力利用率（hardware FLOPs utilization，简称 HFU）在分子中额外计入了激活重计算多算的那一遍前向浮点运算；开启全量重计算时 HFU 会显著高于 MFU，但重算并未加快语料消化速度，故跨方案对比真实吞吐必须统一采用 MFU（H100 集群实测通常处在 35% 至 55% 区间）。以下代码封装了 16 字节常驻状态、激活显存、$6ND$ 工期与集群能耗的完整核算逻辑：

```python
def estimate_memory_gb(
    model: ModelSpec,
    micro_batch: int,
    seq_len: int,
    selective_recompute: bool = False,
) -> dict[str, float]:
    """核算混合精度 AdamW 常驻模型状态 (16N) 与单副本激活显存 (GB, 10^9 B)。"""
    param_gb = model.params * 2.0 / 1e9
    grad_gb = model.params * 2.0 / 1e9
    optimizer_gb = model.params * 12.0 / 1e9
    persistent_gb = param_gb + grad_gb + optimizer_gb

    sbh = seq_len * micro_batch * model.hidden_size
    if selective_recompute:
        per_layer_bytes = 34.0 * sbh
    else:
        attn_term = 5.0 * model.num_heads * seq_len / model.hidden_size
        per_layer_bytes = sbh * (34.0 + attn_term)
    activation_gb = model.layers * per_layer_bytes / 1e9

    return {
        "persistent_gb": persistent_gb,
        "activation_gb": activation_gb,
        "total_gb": persistent_gb + activation_gb,
    }


def estimate_training_budget(
    params: float,
    tokens: float,
    cluster: ClusterSpec,
    mfu: float,
) -> dict[str, float]:
    """基于 6ND 法则与 MFU 核算总浮点运算量、墙钟天数与集群能耗。"""
    total_flops = 6.0 * params * tokens
    eff_gpu_flops = cluster.peak_tflops * 1e12 * mfu
    single_gpu_sec = total_flops / eff_gpu_flops
    gpu_hours = single_gpu_sec / 3600.0
    total_gpus = cluster.num_nodes * cluster.gpus_per_node
    wall_days = gpu_hours / (total_gpus * 24.0)
    energy_mwh = gpu_hours * cluster.gpu_tdp_kw * cluster.facility_factor / 1000.0

    return {
        "total_flops": total_flops,
        "gpu_hours": gpu_hours,
        "single_gpu_years": single_gpu_sec / (365.25 * 86400.0),
        "wall_days": wall_days,
        "energy_mwh": energy_mwh,
    }
```

按 H100 SXM（稠密峰值 989 TFLOP/s）在 40% MFU 下实得 395.6 TFLOP/s 核算：70 亿参数配 15 万亿词元共 $6.3 \times 10^{23}$ FLOP，累计需 44.2 万 GPU 小时，单卡耗时 50.5 年，交由 1024 卡集群并行可在 18.0 天完成；放大十倍至 700 亿参数配 15 万亿词元则达 $6.3 \times 10^{24}$ FLOP，需 442.4 万 GPU 小时，动用 8192 卡连续满载仍需 22.5 天。算力账的背面是严峻的供电与散热挑战：单卡热设计功耗（thermal design power，简称 TDP）从 V100 的 300 W、A100 的 400 W 升至 H100 的 700 W 乃至新一代架构的 1000 W 至 1400 W，机柜功率密度的急剧上升直接促成了整机柜液冷设计。上述 442.4 万 GPU 小时作业仅 GPU 芯片本身就耗电 3.10 GWh；计入同节点 CPU、内存、高速网卡、交换机及数据中心电源使用效率（power usage effectiveness，简称 PUE）带来的 1.4 倍综合系数后，总耗电达 4.34 GWh，对应 22.5 天内持续约 8.0 MW 的机房负荷。国际能源署统计表明，超大规模数据中心内服务器本身占总功耗约 75%（其余为网络、存储与制冷）[^811-iea-2025]，节能的主战场恰在计算软件栈效率。高昂成本还确立了一条算法结构筛选铁律：按尺度定律（scaling law），若某项新结构提升 5% 模型效果却增加 50% 训练成本，直接将这 50% 算力预算用于扩大基线模型的参数或序列长度往往收益更高。正是这一机制令层间同构、呈线性堆叠、极易切分流水线的仅解码器（Decoder-Only）架构在千亿规模上全面取代了交叉连接复杂的编码器-解码器（Encoder-Decoder）路线。

## 扩展性边界与四个并行切分维度

将训练总耗时写为总计算量除以集群计算速率，分母中的集群计算速率可拆解为单设备有效速率、设备总数与并行扩展效率的乘积。设单个标准八卡节点的实测吞吐为 $T_1$（以整节点而非单卡为基线，可预先剥离节点内开销，把剩余损耗干净归因至跨节点网络），$n$ 个节点的总吞吐为 $T_n$，则扩展效率为 $T_n / (n T_1)$。扩展曲线随规模增大而弯曲压平的根源，取决于强扩展与弱扩展两种截然不同的并行模式。

强扩展（strong scaling）固定总问题规模，单纯靠加卡缩短单步耗时（对应切分固定层或固定微批的模型并行），受阿姆达尔定律（Amdahl's law）支配：设可并行计算比例为 $P$，无法并行的通信传输、同步等待与流水气泡占比为 $1 - P$，加速比 $S_{\text{strong}}(n) = 1 / ((1 - P) + P / n)$。当 $P = 0.95$ 时，无论投入多少张卡，最大加速比都被封顶在 20 倍，动用 1024 卡实得 19.6 倍（效率不足 2%），这决定了强扩展性质的模型切分必须严格留在局部高带宽域内。弱扩展（weak scaling）在加卡的同时同比例放大单步处理样本量（对应数据并行），遵循古斯塔夫森定律（Gustafson's law）$S_{\text{weak}}(n) = (1 - P) + P \cdot n$，同在 $P = 0.95$ 下 1024 卡加速比高达 972.9（效率 95%），因而是横向扩充集群总吞吐的主力维度。

然而弱扩展在万卡规模同样撞上两道天花板。算法侧，全局批大小超过临界上限会削弱梯度噪声并损害收敛；系统侧则直接遭遇跨节点通信墙。以 8192 张 H100 纯数据并行训练 700 亿参数模型为例，全局批取 1600 万词元，40% MFU 下单步前反向计算耗时仅为 2.07 秒；但 700 亿个 BF16 梯度共计 140 GB，若直接在 8192 卡间执行扁平跨节点环形全归约（All-Reduce，所有节点对张量求和并让每张卡拿到完整和），每卡需经跨节点 400 Gb/s（单向 50 GB/s）网卡收发约 $2 \frac{p-1}{p} \times 140 \approx 280\text{ GB}$ 数据，仅通信就耗时 5.60 秒，是计算时间的 2.7 倍。唯有先利用节点内单向 450 GB/s 的高速互连完成八卡本地聚合，使每张跨节点网卡的外发流量降至八分之一（通信时间压至约 0.73 秒），并在反向传播逐层产出梯度时异步重叠通信，再用模型并行分摊每卡持有的参数量，才能彻底跨越通信墙。

![强扩展受通信串行比例封顶而弱扩展受全局批上限制约，节点内 NVSwitch 分层归约可将 70B 跨节点梯度同步从 5.60 秒压至 0.73 秒。](fig/scaling-and-comm-wall.svg)

除了显存墙与通信墙，千卡规模训练还面临多维切分相互挤占的性能调优瓶颈、长周期训练中偶发精度漂移或硬件静默故障难以复现的排障瓶颈，以及如何让算法研究员免于手写底层通信代码的编程易用性诉求。为此，现代分布式训练软件栈统一划分为分布式用户接口、单节点子图执行引擎与多机通信协调层三个模块，并在演进中形成两条路线：一条是以 TensorFlow `Strategy` 族与 MindSpore 自动并行为代表的计算图内嵌式路线，编译器根据张量排布模型自动切分计算图并在跨设备边插入 `Send`/`Recv` 或归约算子；另一条是以 PyTorch 原语生态为代表的命令式路线，底层依托通用消息传递接口或加速卡专用通信库暴露集合与点对点原语，上层由 Megatron-LM 与 DeepSpeed 灵活构筑混合并行与分布式优化器。工程实现中须严防梯度聚合陷阱：跨数据并行副本汇总梯度必须求平均而非直接求和，否则等效学习率会被静默放大并行度倍数；在同步密集型预训练领域，对等的全归约也早已全面取代中心化参数服务器架构。对比只读权重的推理服务即可看清：推理副本间零通信，而分布式训练的一切系统复杂性皆源于所有工作进程必须在每一步严格一致地更新同一份可变参数状态。

从计算图划分视角审视，所有并行策略都可归结为两类操作：算子间并行（inter-operator parallelism）把不同层算子分给不同设备，仅在切口做小数据量点对点传输，但存在上下游依赖等待气泡；算子内并行（intra-operator parallelism）切分单个算子内部张量（包含切批次维的数据并行与切矩阵维的张量并行），设备全程繁忙但伴随高频集合通信。投射到 Transformer（自注意力与前馈网络堆叠架构）及稀疏混合专家模型（mixture of experts，简称 MoE，每层经门控仅激活少数专家子网络）的张量轴上，便构成引向后续各小节的四个并行切分维度：

![数据并行、张量与序列并行、流水线并行和专家并行分别沿四个张量维度切开训练步，并按通信频率映射至节点内外带宽域。](fig/four-parallel-cuts.svg)

第一维是切分批次的数据并行（data parallelism，简称 DP，详见“数据并行”小节），每步归约一次梯度；若进一步将副本间重复持有的优化器状态、梯度与参数沿数据并行维分片存储、计算前按需收集，即零冗余优化器（zero redundancy optimizer，简称 ZeRO）与全分片数据并行（详见“显存优化”小节）。第二维是切分层内矩阵隐藏维与注意力头的张量并行（tensor parallelism，简称 TP）及切分残差与归一化路径序列维的序列并行（sequence parallelism，简称 SP，连同跨注意力切分长序列的上下文并行详见“张量并行与序列并行”小节），每层前反向各触发两次集合通信，单步集合通信高达 $O(L)$ 次。第三维是沿层深切分的流水线并行（pipeline parallelism，简称 PP，详见“流水线并行”小节），相邻阶段仅在微批切口做点对点收发。第四维是切分稀疏专家子网络的专家并行（expert parallelism，简称 EP），每层 MoE 触发两次全对全（All-to-All）动态词元路由。如何自动搜索多维最优组合详见“混合并行与自动并行”小节，而底层原语语义与延迟带宽代价模型将在紧邻的“集合通信”小节展开。

| 模型规模 | 层数 $L$ | 隐藏维 $h$ | 张量并行 TP | 流水线并行 PP | 数据并行 DP | 总卡数 | 全局批 | 峰值算力占比 |
|---|---|---|---|---|---|---|---|---|
| 1.7B | 24 | 2304 | 1 | 1 | 32 | 32 | 512 | 44% |
| 18B | 40 | 6144 | 8 | 1 | 32 | 256 | 1024 | 41% |
| 76B | 60 | 10240 | 8 | 4 | 32 | 1024 | 1792 | 43% |
| 145B | 80 | 12288 | 8 | 8 | 24 | 1536 | 2304 | 44% |
| 530B | 105 | 20480 | 8 | 35 | 9 | 2520 | 2520 | 49% |
| 1T | 128 | 25600 | 8 | 64 | 6 | 3072 | 3072 | 49% |

Megatron-LM 从 17 亿至 1 万亿参数（3072 卡、序列长 2048）的扩展实测[^811-narayanan-2021]清晰印证了三条拓扑映射铁律：张量并行度严格封顶于单节点内的 8 张卡，绝不跨节点；模型规模突破单节点显存后主要靠拉长流水线并行度（从 1 扩至 64）跨节点容纳层深；随隐藏维增大，大矩阵乘的计算量增速快于通信量增速，计算通信比改善令峰值算力占比从 41% 稳步升至 49%。

## 八卡计算节点与轨道优化集群网络

单台八卡 H100 托盘的总显存止步于 640 GB、BF16 稠密峰值算力约 7.9 PFLOP/s，单节点显存与算力的双重上限驱动集群沿两条正交方向扩张：纵向扩展（scale up）致力于做大单一超高速互连域（从标准 8 卡服务器演进至利用机柜级 NVLink 背板互连 72 张卡的 NVL72 整机柜架构），决定张量并行与专家并行的最大无损宽度；横向扩展（scale out）利用高速数据中心网络将成百上千个纵向域连成整座集群，决定总算力规模。

钻进一台双路八卡训练服务器内部，它由双插槽 CPU 控制单元、大容量主机内存与八卡计算单元组成，节点内拓扑直接决定主机到卡带宽、卡间带宽与卡间微秒级延迟。将卡内外的带宽层级并列对比，物理落差一目了然：卡内 HBM 显存带宽约 3350 GB/s；节点内第四代 NVLink 提供单卡单向 450 GB/s、双向 900 GB/s 互连；连接主机与外设的外设组件互连高速总线（Peripheral Component Interconnect Express，简称 PCIe）在 Gen5 x16 规格下单向约 64 GB/s；而每卡配属的跨节点 400 Gb/s 高速网卡单向线速仅为 50 GB/s。从卡内显存到跨节点网络，带宽逐级跌落 67 倍（NVLink 为跨节点网卡的 18 倍，PCIe 仅为 1.3 倍）。在节点内卡间拓扑演进上，早期的桥接器（bridge）直连族（如单环、双环、四卡分组全互连、二维环面与超立方体）无需独立交换芯片、硬件成本低，但非直连两卡必须多跳绕行，可用带宽随逻辑进程号到物理卡的映射剧烈波动；现代八卡训练服务器统一采用独立交换芯片族（如多颗 NVSwitch 构成的全互连底座），任意两卡之间均为一跳且享同等满额带宽，使框架划分张量并行组时完全免于物理槽位重排。

![双插槽八卡节点通过 NVSwitch 实现卡间双向 900 GB/s 一跳全互连，并在同颗 PCIe 交换芯片下配对网卡与 GPU 实现零拷贝直通。](fig/dgx-node-affinity.svg)

节点内部的另一项核心工程是双插槽非统一内存访问（non-uniform memory access，简称 NUMA，两颗 CPU 各管本地一半内存与一半 PCIe 根复合体）亲和性与“八卡配八网”对称挂载。如上图所示，每颗 CPU 下挂两颗 PCIe Gen5 交换芯片，每颗交换芯片下就近配对两张 GPU 与两张专属 400 Gb/s 网卡。这套配对拓扑为图形处理器直接远程内存访问（GPUDirect RDMA）打通了最短物理通路：远程直接内存访问（remote direct memory access，简称 RDMA）结合内核旁路（kernel bypass，用户态直投网卡硬件队列，免除系统调用与内核协议栈开销）与零拷贝（zero copy，网卡直接对目标显存发起传输，免除用户空间与内核空间主存缓冲区复制），令网卡经同一颗 PCIe 交换芯片直接读写配对 GPU 的 HBM 显存，全程既不触碰主机内存，也不横穿两颗 CPU 之间的超路径互连（Ultra Path Interconnect，简称 UPI）总线。多进程启动时同样须将第 $i$ 个工作进程绑定至第 $i$ 张卡所属的本地 NUMA 核心，避免数据预处理批次跨插槽绕行。

跨出节点后，集群网络严格分离为东西向与南北向两套物理平面。东西向网络（east-west fabric）专职互连所有计算节点的八张高速 RDMA 网卡，承载全部集合通信与流水线消息，直接决定多机扩展效率；南北向网络（north-south fabric）采用普通 TCP 网络或独立存储交换网，负责镜像拉取、外部存储读写、遥测监控上报与研究员远程登录。正如 DGX SuperPOD（每单元 140 台节点共 1120 张卡）为计算平面与 Lustre 并行存储平面分别铺设两套独立叶脊交换网，物理双网分离能够彻底杜绝千卡同步写检查点的突发流量冲击微秒级敏感的梯度全归约。

| 东西向网络方案 | 协议栈机制 | 单跳延迟量级 | 工程运维与适用特征 |
|---|---|---|---|
| InfiniBand | 独立原生链路层与传输层，基于硬件信用的无损流控 | 亚微秒（$< 1\ \mu\text{s}$） | 大规模同步预训练标杆，支持自适应路由与交换机网内归约 |
| RoCEv2 | 将 RDMA 报文封装在 UDP/IP 中运行于融合以太网交换机上 | $2\text{--}5\ \mu\text{s}$ | 复用以太网交换机生态，依赖精准调优无损流控（PFC 与 ECN）防拥塞塌陷 |
| 云端 EFA | 云厂商自研以太网底座上的用户态可靠数据报传输 | $10\text{--}15\ \mu\text{s}$ | 公有云大规模跨节点数据并行，延迟敏感维须压在节点内 NVSwitch 域 |

东西向网络普遍采用三层胖树（Fat-Tree）拓扑：T0 端点层为计算节点 GPU 与网卡（NVSwitch 纵向域独立于胖树之外），T1 叶交换机层汇聚机柜跨节点流量，T2 脊交换机层将所有叶交换机全互连。当叶交换机下联端口总带宽与上联脊层总带宽相等时，超额订阅比（oversubscription ratio，又称收敛比）为 1:1，整网无阻塞，任意节点组合皆享满额全局横截面带宽；为压低万卡集群的光模块与脊交换机造价，许多集群采用 2:1 超额订阅比（上联总带宽减半），此时跨子树作业的横截面带宽折半，必须依靠调度器把单个作业聚拢在同一棵叶交换子树内部。

![轨道优化两层胖树令跨节点同号加速卡经同一轨道叶交换机一跳直达，并与南北向存储及管理网在物理上严格分离。](fig/rail-fat-tree-network.svg)

配合胖树的标准布线称为轨道优化（rail-optimized）拓扑：把所有计算节点的第 $i$ 号网卡统一接入第 $i$ 号轨道叶交换机，构成 8 条平行轨道。如此一来，不同节点上相同本地编号（`LOCAL_RANK`）的 GPU 之间仅需经同一台轨道叶交换机一跳直达，无需上穿脊层。这一布线与混合并行天然咬合：节点内 8 卡跑张量并行或先做 NVSwitch 本地归约，跨节点则由同号卡沿各自专属轨道并行完成一跳全归约；一旦布线或网卡设备枚举顺序错位，流量被迫绕行脊层，在收敛网络上便会触发隐蔽的带宽折损。当规模继续向十万卡迈进、胖树交换机成本不可承受时，工业界还采用组内密连、组间直连的蜻蜓（Dragonfly）及机柜级原子块拓扑，或如 TPU 集群那样采用仅连多维坐标近邻的三维环面（3D Torus）拓扑：评价拓扑须同时权衡物理近邻间的本地带宽与跨全网的全局横截面带宽，三维环面本地带宽极高且造价低，适合规则近邻环归约，而胖树在任意跨节点横截面带宽上更具通用优势。

## 四层存储阶梯与成组拓扑感知调度

向数千张卡持续供给数万亿词元并承受高频检查点突发写入，依赖按“离计算越近越快越私有、离得越远越共享越持久”组织的四层存储阶梯。一次完整预训练的数据流会依次贯穿全部四层：数百 TB 原始网页与代码沉淀在对象存储语料湖中；分词与预处理将其打包为紧凑二进制序列写入整集群共享的并行文件系统；作业启动时热数据分片被预取至各节点的本地非易失性内存主机控制器接口固态盘（Non-Volatile Memory Express，简称 NVMe）做高速缓存，使稳态训练步的数据读取完全不碰南北向网络；每隔数百步保存容错状态时，数千卡并发将分布式权重与优化器状态写回并行文件系统，最终里程碑产物再异步归档回对象存储。

| 存储层级 | 典型实现 | 共享与持久语义 | 单节点吞吐量级 | 核心承载负载 |
|---|---|---|---|---|
| 本地暂存层 | 节点本地 NVMe、`tmpfs` | 单机单作业私有，节点重建即清空 | 约 14 GB/s | 热语料分片缓存、容器镜像解包、高随机小 I/O |
| 并行文件系统 | Lustre、GPFS、WEKA | 整集群共享，完整 POSIX 语义 | 约 3 至 10 GB/s | 分词打包活跃训练集顺序读、千卡检查点突发写 |
| 共享网络存储 | 企业级 NFS（ZFS、ONTAP） | 整集群共享，完整 POSIX 语义 | 约 0.5 至 2.5 GB/s | 团队主目录、训练代码仓库与实验配置文件 |
| 对象存储语料湖 | S3、GCS、Azure Blob | 跨集群跨地域持久，对象接口 | 单流 0.1 至 0.5 GB/s（可线扩） | 百 TB 级原始语料库与检查点长期归档 |

![训练数据流自对象存储分词打包入并行文件系统并预取至本地 NVMe，千卡检查点突发并发写回并行文件系统后异步归档。](fig/storage-four-tiers.svg)

生产存储有两条铁律。第一，并行文件系统畏惧海量小文件：Lustre 等系统将元数据与数据块分离存储，集中式元数据服务无法承受数千进程并发 `open()` 数百万个独立样本文件，故训练语料一律预先打包成少量数 GB 的大文件配索引顺序读取。第二，本地 NVMe 绝非持久存储：集群将计算节点视作随时可杀掉重装的无状态耗材，把检查点仅写在本地盘上会在单机故障时造成训练进度永久丢失。在多租户权限控制上，集群以 LDAP 集中管理身份，在共享存储上划分 `/home/<org>/<user>` 与 `/scratch/<org>/<user>`，并在作业派发末端实施权限降级：普通用户提交 `sbatch` 请求至 root 权限的 `slurmctld` 与目标机 `slurmd`，最终由 `slurmd` 派生出以该提交用户普通身份运行的 `slurmstepd` 进程拉起训练容器，既满足调度特权又保证计算全程无宿主机 `sudo` 权限。

训练作业具有成组、独占、长周期与放置敏感四项特征，由此塑造了 Slurm 与 Kubernetes 两条调度路线的取舍：

| 对比维度 | Slurm（高性能计算批处理路线） | Kubernetes（云原生容器编排路线） |
|---|---|---|
| 成组调度能力 | 原生支持全组节点同时就绪分配 | 原生逐 Pod 调度易死锁，须外挂 Volcano 或 Kai |
| 资源分配与拓扑 | 独占整卡、原生感知 NVLink 域与胖树子树 | 弹性伸缩，拓扑感知放置依赖专门插件 |
| 故障自愈与接口 | 依赖热备节点池与外部作业重试，`sbatch` 简洁直观 | 控制器状态调谐自带容器自愈，常配 SkyPilot 等研究接口 |
| 最擅长负载 | 大规模同构同步预训练 | 推理服务、强化学习（CPU 采样加 GPU 训练）异构弹性负载 |

成熟预训练集群在容量规划时均预留热备余量（可调度总节点数等于满载训练节点数加热备池节点数）：例如 BLOOM-176B 平台共采购 52 台八卡节点，日常 48 台（384 卡）参与同步训练、4 台作为热备，单机故障时即刻从热备池顶替续跑，无需缩减并行度或改动学习率配方。而在 Kubernetes 上若不加装成组调度（gang scheduling，即全有或全无的原子整组分配），两个各申请 64 节点的作业可能分别占住 40 与 24 台节点互相等死，引发经典的半分配资源死锁。

无论底层调度器是谁，多节点 PyTorch 作业均按“每节点起单容器、每容器由 `torchrun` 按卡派生 8 个进程、经键值存储会合（rendezvous）建组”的三层结构拉起。以下是在 8 台八卡节点（共 64 卡）上启动三维混合并行的标准脚本：

```bash
#SBATCH --nodes=8
#SBATCH --ntasks-per-node=1
#SBATCH --gpus-per-node=8

MASTER_ADDR=$(scontrol show hostnames "$SLURM_JOB_NODELIST" | head -n 1)
export MASTER_ADDR MASTER_PORT=29500 CUDA_DEVICE_MAX_CONNECTIONS=1

srun --ntasks-per-node=1 --container-mount=/scratch:/scratch \
     --container-image="nvcr.io/nvidia/pytorch:25.11-py3" \
  torchrun --nproc_per_node=8 --nnodes=8 --rdzv_backend=c10d \
           --rdzv_id="$SLURM_JOB_ID" --rdzv_endpoint="$MASTER_ADDR:$MASTER_PORT" \
           train.py --tp-size 8 --pp-size 4 --dp-size 2
```

脚本中 `--ntasks-per-node=1` 令 Slurm 在每节点仅启动一个 `torchrun`（若误写为 8，将拉起 8 个 `torchrun` 各派生 8 个子进程，64 个进程争抢 8 张卡即刻崩溃）；`--rdzv_endpoint` 动态解析首台分配节点主机名并借内置 `c10d` TCP 存储完成会合；`CUDA_DEVICE_MAX_CONNECTIONS=1` 将单卡硬件工作队列数限制为 1，确保先投递的异步通信核函数严格先于后续矩阵乘启动，使张量并行的通信计算重叠生效。启动前必须核对两条等式：一是并行度乘积 $\text{TP} \times \text{PP} \times \text{DP} = 8 \times 4 \times 2 = 64$ 等于总卡数，框架把 `TP=8` 放在最内层编号令每个张量并行组完整落在单机 NVSwitch 域内，`PP=4` 放在外层跨节点点对点传微批；二是全局批大小等于微批大小、梯度累积步数与 `DP=2` 的乘积（如微批 2、累积 8 步、序列长 4096 时，全局批为 32 条序列共 131072 词元），漏算 `DP` 因子会导致等效学习率静默偏离配方。

## 节点软件栈分界与三阶段上线验收

计算节点软件栈存在一条严格的硬件分界线：纯用户态组件可以装进容器随实验切换，触碰硬件的驱动与内核模块必须固化在宿主机镜像中。自顶向下切开节点：最上层是研究员自定义的开放容器镜像，内含训练代码、深度学习框架、NVIDIA 集合通信库（NVIDIA Collective Communications Library，简称 NCCL，及 `libfabric` 或 `UCX` 网络插件）与 CUDA 用户态库（cuBLAS、cuDNN）；中间是宿主机运维管控的用户态服务（容器运行时、`slurmd` 或 `kubelet`、遥测代理）；底层是宿主机内核模块（决定最高支持 CUDA 版本的 `nvidia.ko`、支撑网卡直读显存的 `nvidia-peermem`、RDMA 网卡驱动 `mlx5` 与 Lustre/GPFS 内核客户端）以及裸金属或直通虚拟化底座。容器工具包充当上下接缝，在容器拉起时将匹配宿主机驱动的用户态动态库与 `/dev/nvidia*` 设备节点注入容器。

令人棘手的“单卡单机正常、五百卡挂起或降速十倍”几乎都源于这条接缝上的三类规模依赖型错配：一是容器内 CUDA 版本超出宿主机 `nvidia.ko` 支持上限；二是容器内缺失与集群网络匹配的 NCCL 传输插件，单机测试全程走 NVSwitch 毫无异常，一跨节点 NCCL 便静默回退至普通内核 TCP 套接字（通过环境变量 `NCCL_DEBUG=INFO` 查看选中后端即可识别），带宽骤降十倍乃至在大张量同步时挂死；三是宿主机未加载 `nvidia-peermem` 内核模块，迫使跨节点 RDMA 数据绕经主机内存拷贝。

![成组拓扑感知调度将整组节点紧凑放置于同一子树并配热备池，新集群须依次通过单机压测、存储冒烟与集合通信负载三级验收。](fig/gang-scheduling-and-validation.svg)

因此，任何新建或扩容集群在交付研究员上线前，必须依次通过三阶段漏斗验收，任一阶段未达理论基线或同批节点中位数均禁止放行。

第一阶段是单机硬件与热稳态压测。在每张卡上连续数千次执行大规模稠密通用矩阵乘（general matrix multiply，简称 GEMM，如 $8192$ 阶方阵乘，单次运算量 $2 \times 8192^3$ FLOP），同时完成三项体检：一是核验残差错误计数必须严格为 0，抓出浮点单元缺陷、显存位翻转及高温满载下的静默数据损坏（silent data corruption，简称 SDC，算错数值却不抛异常）；二是核对 FP16、BF16 与 FP32 实测吞吐在同批节点间的一致性；三是持续满载烤机，揪出短测正常但在持续功耗下过热降频 15% 的隐患卡。同时运行 `nvBandwidth` 校验卡间与主机到卡拷贝带宽（排查单根 NVLink 掉线），并用 FIO 压测本地 NVMe 读写性能。

第二阶段是系统连通与并发存储冒烟。重点核验 LDAP 身份认证、调度器拓扑配置、容器运行时挂载以及数十节点并发读写并行文件系统的聚合 FIO 带宽。这套轻量冒烟测试还须写入节点开机与维护后自检脚本，一旦探测异常即自动将节点置为排空隔离（drain）状态，避免研究员作业撞上故障机。

第三阶段是东西向通信路径与真实负载验收。使用 `all_reduce_perf`（检验数据并行与张量并行归约通路）和 `alltoall_perf`（检验专家并行全对全通路）将消息从 256 MB 倍增扫描至 16 GB，同时配合单机网卡回环验证轨道对齐。判读输出时必须区分两个带宽指标：算法带宽（$\text{algbw} = S / t$，$S$ 为消息字节数，$t$ 为耗时）仅反映应用视角速率；而 $p$ 进程环形全归约经归约分散与全收集两阶段在每卡物理链路上实际收发了 $2 \frac{p-1}{p} S$ 字节，折算后的总线带宽（`busbw`）才能同网卡或 NVSwitch 的物理线速直接比对：

$$\text{busbw} = \text{algbw} \times \frac{2(p - 1)}{p}$$

以下函数给出了 `all_reduce_perf` 的带宽换算关系及轨道优化胖树在子树内外放置时的总线带宽表现：

```python
def nccl_ring_allreduce_bw(
    size_bytes: int, num_ranks: int, elapsed_sec: float
) -> tuple[float, float]:
    algbw = (size_bytes / 1e9) / elapsed_sec
    busbw = algbw * (2.0 * (num_ranks - 1) / num_ranks)
    return algbw, busbw


def simulate_cluster_allreduce(
    size_bytes: int,
    job_nodes: int,
    cluster: ClusterSpec,
    ranks_per_node: int = 8,
    rail_aligned: bool = True,
) -> dict[str, float]:
    """模拟单机或跨节点轨道优化胖树上的全归约耗时、algbw 与 busbw。"""
    total_ranks = job_nodes * ranks_per_node
    size_gb = size_bytes / 1e9
    ring_factor = 2.0 * (total_ranks - 1) / total_ranks

    if job_nodes == 1:
        eff_intra_bw = cluster.nvswitch_uni_gbps * 0.90
        elapsed_sec = (size_gb * ring_factor) / eff_intra_bw
        algbw, busbw = nccl_ring_allreduce_bw(size_bytes, total_ranks, elapsed_sec)
        return {"elapsed_ms": elapsed_sec * 1e3, "algbw_gbps": algbw, "busbw_gbps": busbw}

    cross_pod = (job_nodes > cluster.pod_nodes) or (not rail_aligned)
    taper = cluster.oversubscription if cross_pod else 1.0
    per_nic_bw = (cluster.nic_uni_gbps * 0.96) / taper

    # 节点内 r 张卡配 r 张独立网卡并行建环时，节点总出口带宽为 r * per_nic_bw
    node_egress_bw = ranks_per_node * per_nic_bw
    intra_limit_bw = cluster.nvswitch_uni_gbps * 0.90 * (ranks_per_node / max(1, ranks_per_node - 1))
    bottleneck_bw = min(node_egress_bw, intra_limit_bw)

    elapsed_sec = (size_gb * ring_factor) / bottleneck_bw
    algbw, busbw = nccl_ring_allreduce_bw(size_bytes, total_ranks, elapsed_sec)
    return {
        "elapsed_ms": elapsed_sec * 1e3,
        "algbw_gbps": algbw,
        "busbw_gbps": busbw,
        "per_nic_gbps": per_nic_bw,
    }
```

以八卡 H100 单节点实测为例（$p = 8$，系数 $1.75$）：256 MiB（$268,435,456$ 字节）消息耗时 $1097.0\ \mu\text{s}$ 时，算法带宽为 244.7 GB/s，乘以 1.75 得总线带宽 428.2 GB/s，随消息增大至 2 GiB 饱和在 450 GB/s 单向线速附近（启用交换机网内归约协议时折算值可略超单向点对点峰值），且核验错误列 `#wrong` 必须全为 0。跨节点验收时，单轨道（每机 1 卡）饱和 `busbw` 应贴近单张 400 Gb/s 网卡的 48 GB/s；八卡八网全量参与时整机聚合出口达 400 GB/s，同一无阻塞叶交换子树内的饱和 `busbw` 应达 370 至 390 GB/s，若扩展跨过 32 节点边界时跌至 190 GB/s 左右，便直接暴露了 2:1 脊层超额订阅收敛或轨道错位。

验收的收官一步是运行多尺度真实预训练步与开源 MLPerf Training 端到端基准（以训练至固定目标精度的墙钟时间综合考核计算、网络、存储与框架，作为横向体检参照），重点排查跨机柜扩展效率断崖与慢节点（straggler）。在同步集合通信的木桶效应下，最慢一张卡决定全组几千张卡的单步进度；通过统计各进程单步耗时分布剔除尾部降频节点后，集群正式移交上线（上线后的长周期遥测、有效训练时间占比与容错恢复见“训练框架、容错与运维”小节）。至此，训练代价账本与底层物理集群均已就位；而所有并行维度在 NVSwitch 与轨道 RDMA 网络上的协同动作，最终都归结为几类核心集合通信原语的执行效率，下一小节将进入“集合通信”，系统拆解原语语义、拓扑算法与延迟带宽代价模型。

[^811-sevilla-2022]: Sevilla et al., "Compute Trends Across Three Eras of Machine Learning," *IJCNN*, 2022.
[^811-narayanan-2021]: Narayanan et al., "Efficient Large-Scale Language Model Training on GPU Clusters Using Megatron-LM," *SC*, 2021.
[^811-iea-2025]: International Energy Agency (IEA), *Energy and AI*, 2025.

## 参考来源

| 来源 | 课程、教材、论文或技术文档 | 对应本节内容 |
|---|---|---|
| UC Berkeley Scalable AI | *Building AI/HPC Systems for Pre-Training* & *Inference at Scale* | 单节点显存与算力上限、纵向与横向扩展、东西向与南北向网络、胖树与轨道优化、四层存储与权限切换、Slurm 与 Kubernetes 成组调度、节点软件栈分界与三阶段上线验收 |
| Stanford CS149 | *Parallel Computing: Mapping AI Applications to the AI Datacenter* & *Specialized Hardware for DNN Processing* | 并行维度与通信原语映射、DGX SuperPOD 双网分离拓扑、Megatron-LM 千卡扩展规律、训练硬件与能耗账本 |
| UCSD CSE/DSC 291 | *Deep Learning Systems: Optimizations and Parallelization Basics* | 单芯片算力增速与模型需求剪刀差、算子内与算子间计算图划分视角、MFU 与 HFU 度量口径 |
| CMU 15-418 / 15-618 | *Parallel Computer Architecture and Programming: Heterogeneity and Specialization* | 训练加速卡热设计功耗代际演进、数据中心功率密度与供电开销构成 |
| 《智能计算系统》 | 中科院计算所教材第九章《大模型计算系统》 | 八卡计算节点构成、桥接直连族与交换族互连对比、RDMA 零拷贝与内核旁路、BLOOM-176B 集群热备节点配置 |
| Hugging Face | *The Ultra-Scale Playbook: Training LLMs on GPU Clusters* & *Nanotron Multi-Node Training* | 显存、计算效率与通信三大约束交换关系、16 字节常驻状态账本、`sbatch` 与 `torchrun` 多节点会合启动及并行度不变量 |
| AISystem（ZOMI） | 《分布式集群系列》《分布式算法系列·大模型训练挑战》《大模型对 AI 系统的挑战》 | 内存墙、通信墙、性能墙、调优墙与开发墙归纳、训练耗时因子分解、声明式计算图切分与原语式分布式框架对比 |
| Narayanan et al. (SC 2021) | *Efficient Large-Scale Language Model Training on GPU Clusters Using Megatron-LM* | 1.7B 至 1T 参数三维混合并行在 3072 张 GPU 上的扩展配置与实测算力占比 |
| Sevilla et al. (2022) | *Compute Trends Across Three Eras of Machine Learning* | 机器学习三个时代的训练算力需求增长统计 |
| International Energy Agency | *Energy and AI* (2025) | 全球超大规模数据中心用电量增长趋势与服务器、网络、制冷功耗占比 |
| MLCommons | *MLPerf Training Benchmark Suite (v6.0)* | 以训练至目标精度的端到端耗时作为集群整机外部验收参照 |
