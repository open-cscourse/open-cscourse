# 长上下文与分布式推理

在一张峰值算力 989 TFLOP/s、高带宽显存（high-bandwidth memory，简称 HBM）容量 80 GB、显存带宽 3.35 TB/s 的 H100 加速卡上部署 80 亿参数（8B）的稠密大语言模型时，单条 4K 词元（token）的日常对话请求仅占 512 MiB 的键值缓存（key-value cache，简称 KV 缓存），连续批处理引擎可承载数十名并发用户并将相邻输出词元延迟（inter-token latency，简称 ITL）稳定在 10 ms 以内。一旦场景转向整库代码审查或长篇财报分析，单条输入从 4K 扩展至 128K 乃至 1M 词元，或模型从 8B 扩至 70B 与 671B 参数，单卡推理引擎便同时撞上算力、显存容量与阶段干扰三堵高墙。128K 上下文在 8B 模型上需 16 GiB 键值缓存，到 1M 上下文时仅单条请求的键值缓存便达 128 GiB，直接超出单卡 80 GB 显存上限；与此同时，一条突发的长提示预填充会在数百毫秒至数秒内独占算力单元，导致同卡流式输出的解码请求全部停摆。突破单卡边界既要利用注意力稀疏结构削减冗余访存，更要将单机一体化实例重构为多卡并行、预填充与解码分离及全局缓存感知的分布式系统。

## 长上下文瓶颈与稀疏注意力推理

将上下文窗口从数千词元推向百万词元时，系统首先面临二次方预填充算力墙与线性键值带宽墙的双重夹击。沿用 8B 分组查询注意力（grouped-query attention，简称 GQA，通过让多个查询头共享同一组键值头来压缩缓存体积）模型的统一账本，模型共 32 层、8 个键值头、头维度 128，采用双字节脑浮点（brain floating point 16，简称 BF16）存储时，每个词元的键值缓存体积为 $2 \times 32 \times 8 \times 128 \times 2\text{ B} = 128\text{ KiB}$。当序列长度 $n$ 为 4096 时，单请求键值缓存为 512 MiB，预填充阶段在有效算力 680 TFLOP/s 下的首词元延迟（time to first token，简称 TTFT，即从请求到达至产出首个输出词元的耗时）约为 100 ms；当 $n$ 增至 131072（128K）时，单请求键值缓存升至 16 GiB，因果自注意力浮点运算量按 $O(n^2)$ 膨胀至 4.50 PFLOP，叠加线性层 2.10 PFLOP 后单卡预填充耗时逼近 10 s；若扩展至 1048576（1M）词元，8B 模型单请求键值缓存达 128 GiB，80 层、每词元键值缓存 320 KiB 的 70B GQA 模型单请求键值缓存更是高达 320 GiB（早期未采用激进键值共享的 LLaMA-70B 在百万词元下同样消耗约 164 GB 缓存），每解码一步仅从 HBM 读取历史缓存就要耗费近百毫秒。此外，旋转位置编码（rotary position embedding，简称 RoPE，用复平面旋转角编码词元相对距离）超出预训练长度后会出现注意力分布失真，工程上常配合位置插值（调小旋转基频以压缩等效位置跨度）与长文本微调来恢复外推质量。

系统侧削减长序列开销的切入点源于注意力权重矩阵的高度结构化稀疏特性。在自回归生成过程中，序列最开头的少数几个词元即使只包含换行符或无实义起始符，也会在各层持续分走极高比例的注意力权重，这种结构现象称为注意力汇聚点（attention sink，指序列首部位置因对所有后续词元可见而在 Softmax 归一化中承接冗余概率质量的锚点词元）[^824-xiao-2024]。由于 Softmax 函数强制要求所有历史位置的权重之和等于 1，当当前查询并不需要关注远距离上下文时，模型必须将多余的概率质量倾倒在最早出现且全局可见的起始位置上。一旦朴素的滑动窗口缓存将开头的四个起始词元淘汰出显存，归一化分母的基准瞬间崩塌，语言模型困惑度会从个位数骤升至 5158。StreamingLLM 针对这一机理给出了极简修正，在固定容量的局部滑动窗口之外永久常驻序列开头的 4 个汇聚锚点词元，并按照词元当前留在缓存槽位内的相对顺序重新赋予旋转位置编码。这一改动将长流式生成的复杂度从每步重算窗口的 $O(TL^2)$ 降至线性 $O(TL)$，在 4M 词元连续对话流中将困惑度稳定在 5.40（与重算基线的 5.43 持平）并取得最高 22.2 倍实测加速。为进一步挽留窗口中部的高价值信息，重击词元淘汰（heavy-hitter oracle，简称 H2O，根据历史累计注意力得分贪心保留核心词元的缓存替换策略）利用超过 95% 的注意力稀疏度与累计得分的幂律分布，在固定预算内同时保留首段汇聚点、历史累计得分最高的少量核心词元以及最近局部窗口[^824-zhang-2023]。不过任何物理淘汰策略都具有不可逆性，一旦某个早期细节词元被移出显存，后续出现的新查询便再也无法将其召回。

![长上下文全量缓存、纯滑动窗口与汇聚点加重要词元保留策略的显存结构对比。](fig/sink_window_kv.svg)

为了在“大海捞针”式精确检索任务中避免不可逆丢词，新一代推理系统转向“全量保留键值记忆、每步仅按需读取常数子集”的软硬件协同稀疏路线。沿注意力头维度的静态剖析表明，模型内部的注意力头天然分化为两类功能角色：一类是检索头（retrieval head，需要扫描完整历史上下文以定位远距离关键事实的注意力头），压缩其缓存会立刻导致长文问答掉点；另一类是流式头（streaming head，仅依赖首部汇聚锚点与邻近局部窗口即可维持语义连贯的注意力头）[^824-xiao-duo-2024]。DuoAttention 在离线阶段引入可训练门控系数混合全量注意力与流式注意力输出，在合成密钥检索任务上识别出仅占少数的检索头，部署时仅向检索头分配全长键值缓存、将流式头压缩为常数长度缓存，使多头注意力（multi-head attention，简称 MHA）模型与 GQA 模型分别节省 2.45 倍与 1.65 倍显存，配合 4 比特键值量化后可在单张 80 GB 显卡上容纳 3.3M 词元上下文。沿序列页维度的动态筛选则以 Quest 为代表，它在显存中保留全部键值页，但在每个分页写入时预先记录页内键向量的逐维最小值 $k_i^{\min}$ 与最大值 $k_i^{\max}$；解码阶段用当前查询向量 $q$ 与页边界元数据计算页内注意力内积的严格上界 $\sum_i \max(q_i k_i^{\max}, q_i k_i^{\min})$，仅从 HBM 搬运上界得分最高的常数个物理页参与精确注意力计算，在 32K 上下文、2048 词元读取预算下令自注意力核函数提速 7.03 倍、端到端解码提速 2.23 倍[^824-tang-2024]。

![静态检索头流式头分离与动态页边界上界筛选相结合的块稀疏推理机制。](fig/sparse_head_page.svg)

将静态头裁剪与动态页筛选整合进生产引擎时，LServe 构建了统一块稀疏注意力框架，把汇聚块、局部块与动态命中页抽象为统一选中块列表，通过分层分页解耦核函数偏好的大物理页与剪枝算法需要的小逻辑页，并利用相邻解码步的时间局部性复用页选择结果，在 32K 至 256K 评测中保持稠密注意力精度并将长序列解码提速 1.3 至 2.1 倍[^824-yang-lserve-2025]。另一条路径如并行上下文编码（context expansion with parallel encoding，简称 CEPE）用 4.35 亿参数的小型双向编码器按 256 词元分块并行编码附加文档，经交叉注意力注入冻结的主干解码器，令 8K 训练长度平滑推广至 128K。若不修改稠密注意力语义而要压低超长提示的 TTFT，则需引入上下文并行（context parallelism，简称 CP，沿序列维将长输入切至多卡并环形传递键值分片的并行方式，代表为环形注意力 Ring Attention）。实测 MPT-7B 的 TTFT 从单张 A100 的 46 ms 降至双卡 34 ms 与四卡 26 ms（提速 1.76 倍），Llama-2-70B 从四卡 154 ms 降至八卡 114 ms（提速 1.35 倍）；受环形通信与短段效率制约，CP 加速呈亚线性，且单请求解码期仅含单个查询词元，需靠高并发或分片归约摊薄同步开销。

## 推理并行维度的延迟与吞吐帕累托前沿

当模型参数与长上下文键值缓存超出单卡容量，或者单卡带宽无法满足交互延迟要求时，推理负载必须分布到多卡多机集群。推理并行与训练并行虽然共享同一套底层集合通信原语，两者的性能约束却截然不同。训练系统的基本工作单元是耗时数百毫秒至数秒的优化器迭代步，大张量反向传播为通信与计算重叠提供了充裕窗口；自回归推理的基本工作单元则是单条用户请求，解码阶段第 $t+1$ 步严格依赖第 $t$ 步产出的词元与更新后的键值缓存，单步预算仅有 5 ms 至 15 ms（对应每秒 65 至 200 词元的交互输出速率），任何落在关键路径上的集合通信延迟都会毫无遮蔽地转化为用户可感知的卡顿。

| 并行维度 | 切分对象 | 核心收益 | 关键代价与适用边界 |
| --- | --- | --- | --- |
| 数据并行（DP） | 完整复制模型实例，按请求分发 | 实例间零通信，集群总吞吐近线性扩展 | 单副本不节省权重显存，无法降低单请求延迟 |
| 张量并行（TP） | 线性层按行列切分，键值头同步切分 | 并行读取权重分片，高速互连下显著压低单步耗时 | 每层包含两次全归约同步，仅限节点内高速域，受键值头数制约 |
| 流水线并行（PP） | 按层分段放置于不同卡，微批流水推进 | 仅相邻阶段点对点传激活，跨节点带宽需求极低 | 无法降低单请求单步延迟，微批不足时产生流水线气泡 |
| 上下文并行（CP） | 超长序列按位置切分，环形交换键值或查询 | 削减超长提示预填充 TTFT，均衡分摊单请求超大键值缓存 | 不节省权重显存，小批量解码期每步需跨卡归约局部注意力摘要 |
| 专家并行（EP） | 混合专家层的路由专家分散至不同卡 | 保持单专家大矩阵核函数效率，激活通信量低于高维 TP | 仅作用于专家层，小批量解码期全对全交换受延迟主导且易负载倾斜 |
| 预填充解码分离（PD） | 按请求生命周期拆分为预填充池与解码池 | 彻底消除两阶段抢占干扰，两池可独立选择最优并行度与扩缩容 | 需通过高速网络跨池传输键值缓存，引入分布式编排与容错开销 |

理解上述并行维度在生产环境中的取舍，需要把性能度量从单一标量还原为二维平面上的帕累托前沿（Pareto frontier，指在不牺牲一个指标的前提下无法继续改善另一个指标的最优配置包络线）。横轴度量单用户交互速率（单位为 tok/s/user，等于单步输出词元间隔 time per output token 即 TPOT 的倒数），代表终端用户感知的流式响应顺滑度；纵轴度量单卡聚合吞吐（单位为 tok/s/GPU，等于所有并发用户每秒产出词元总数除以总卡数），在集群满载时直接决定每百万词元的服务成本。提高单副本并发批量能够摊薄每次从 HBM 读取模型权重的固定带宽成本，从而推高纵轴的单卡聚合吞吐，但更大的激活计算量与键值读取量也会拉长单步耗时，使工作点沿横轴向左回退。

以两台 8 卡 H100 节点组成的 16 卡集群（节点内 NVLink 单向带宽 450 GB/s、双向 900 GB/s，节点间远程直接内存访问 remote direct memory access 简称 RDMA 单网卡带宽 50 GB/s）部署 70B BF16 稠密模型（80 层、隐藏维 8192、8 个键值头、权重体积 140 GB、每词元键值缓存 320 KiB、平均上下文 1024 词元）为例，我们可以用屋顶线（Roofline）与集合通信延迟模型精确刻画张量并行（tensor parallelism，简称 TP）、流水线并行（pipeline parallelism，简称 PP）与数据并行（data parallelism，简称 DP）在各个批量下的表现：

```python
def eval_decode_point(
    tp: int,
    pp: int,
    dp: int,
    batch_per_replica: int,
    ctx_len: int = 1024,
    cluster: ClusterSpec = ClusterSpec(),
    model: DenseModelSpec = DenseModelSpec(),
) -> Optional[ParetoPoint]:
    if tp * pp * dp != cluster.total_gpus:
        return None
    w_gb = model.weight_gb / (tp * pp)
    kv_shards = min(tp, model.kv_heads)
    kv_req_gb = (ctx_len * model.kv_kb_per_tok / (1024.0 * 1024.0)) / (kv_shards * pp)
    usable_kv_gb = cluster.hbm_gb - cluster.reserve_gb - w_gb
    if usable_kv_gb <= 0 or batch_per_replica * kv_req_gb > usable_kv_gb:
        return None

    mb = max(1.0, batch_per_replica / pp)
    t_mem_ms = ((w_gb + mb * kv_req_gb) / cluster.hbm_bw_gbs) * 1000.0

    lin_gflop = 2.0 * (model.params_b / (tp * pp)) * mb
    attn_gflop = 4.0 * (model.layers / pp) * (model.hidden / tp) * ctx_len * mb / 1e9
    eff_table = {1: 0.78, 2: 0.75, 4: 0.72, 8: 0.62, 16: 0.52}
    eff = eff_table.get(tp, 0.50)
    t_comp_ms = (lin_gflop + attn_gflop) / (eff * cluster.peak_tflops)
    t_kern_ms = max(t_mem_ms, t_comp_ms)

    t_tp_ms = 0.0
    if tp > 1:
        intra = tp <= cluster.gpus_per_node
        bw = cluster.nvlink_bw_gbs if intra else cluster.rdma_bw_gbs
        lat_ms = (0.014 if tp <= 4 else 0.022) if intra else 0.060
        vol_gb = 2.0 * (2.0 * (tp - 1) / tp) * mb * model.hidden * 2.0 / 1e9
        t_tp_ms = (model.layers / pp) * (lat_ms + (vol_gb / bw) * 1000.0)
```

将该模型在 16 卡集群上的全部合法并行配置展开后，帕累托包络线清晰地分化出三个物理区间。在右侧低延迟交互优先区（单用户速率高于 80 tok/s/user），节点内 8 路张量并行配 2 路数据并行（TP8-PP1-DP2）独占前沿：单用户批量 $B=1$ 时，每张卡仅需从 HBM 读取 17.5 GB 权重分片（耗时 5.22 ms），加上 80 层在 NVSwitch 上执行两次全归约（all-reduce，将各卡局部求和结果规约并广播至所有参与卡的集合通信操作）的 1.76 ms 同步开销，单步总耗时仅 7.01 ms，单用户交互速率高达 142.7 tok/s/user。相比之下，TP4-PP1-DP4 在 $B=1$ 时每卡需读取 35 GB 权重（耗时 10.45 ms），单用户速率止步于 86.2 tok/s/user。若盲目将张量并行跨节点扩至 16 卡（TP16-PP1-DP1），一方面 8 个键值头无法被 16 整除，导致键值缓存在跨卡秩间被迫冗余复制两份；另一方面每步 160 次全归约落入 50 GB/s 的跨机 RDMA 链路，仅固定同步延迟便增加 4.8 ms，$B=1$ 时交互速率反而跌至 132.9 tok/s/user，大批量峰值吞吐更是被限制在 519 tok/s/GPU，印证了张量并行严禁跨出节点内高速互连域的铁律。

![十六卡集群部署 70B 模型时不同并行配置在单用户交互速率与单卡聚合吞吐平面上的帕累托前沿。](fig/parallel_pareto.svg)

当业务重心移向左侧高吞吐成本优先区（例如给定交互速率下限为 30 tok/s/user 并追求最大单卡产出）时，最优配置发生了反转：TP4-PP1-DP4 在单用户速率低于 65 tok/s/user 后全面反超 TP8-PP1-DP2，在单副本批量 512 时达到 4097 tok/s/GPU（对应 32.0 tok/s/user），比同交互速率下 TP8-PP1-DP2 的 3007 tok/s/GPU 高出 36%。造成反转的物理根源在于算术强度跨过了 H100 的屋顶线拐点（$989\text{ TFLOP/s} \div 3.35\text{ TB/s} \approx 295\text{ FLOP/B}$）：大批量解码下线性层已从显存带宽受限转为张量核计算受限，权重读取耗时被矩阵乘计算完全掩盖；此时继续把矩阵切碎到 8 路不仅无法缩短访存时间，反而因窄分块张量核利用率下降（从 0.72 降至 0.62）以及翻倍的 NVLink 全归约流量损耗了有效吞吐。至于流水线并行（如 TP4-PP2-DP2），它在 $B=1$ 时按顺序串行经过两个 40 层阶段，总权重读取时间与 TP4 相同（单用户速率 86.1 tok/s/user），但每卡权重占用减半至 17.5 GB，为超大模型或超长上下文腾出了宝贵的键值缓存空间，在微批填满流水线后同样能逼近 4091 tok/s/GPU 的高吞吐极限。工业界在 GB200 平台上部署 1.6 万亿参数稀疏模型与 Kimi K2.5 模型的实测规律与上述推导完全吻合：极低延迟档位倾向于单池高维张量并行（如 TP8 或不分离的 4 路张量专家混合并行），高吞吐档位则收缩副本内张量并行宽度，转而扩大数据并行副本数并启用阶段分离架构。

## 预填充与解码分离的生产者消费者架构

在单实例连续批处理引擎中，预填充与解码共享同一组显卡并在同一个调度循环内交错执行，两个阶段的物理诉求却存在根本性冲突。预填充阶段一次处理数千至数万个输入词元，核心算子是大尺寸通用矩阵乘（general matrix multiplication，简称 GEMM），属于典型的计算受限负载，单卡只需极小并发即可跑满张量核峰值，其服务级目标（service-level objective，简称 SLO，即系统向用户承诺的延迟与可用性达标红线）聚焦于首词元延迟 TTFT；解码阶段每步仅替每个活跃请求处理单个词元，核心算子退化为矩阵向量乘（general matrix-vector multiplication，简称 GEMV），属于典型的显存带宽受限负载，必须聚合成百上千的并发批量才能提高权重复用率，其 SLO 聚焦于单步输出间隔 TPOT 与 P99 ITL。将两种迥异的负载强行捆绑在同一组计算资源上，无论怎样调节批大小或增配机器，都会陷入顾此失彼的结构性困局。

同卡混部引发的首要故障是队头阻塞（head-of-line blocking，指耗时漫长的前序任务占住共享执行管道而导致后续短任务被迫排队停顿的现象）。在 4 张 H100 组成的同构集群上部署 8B BF16 模型，面对每 22 ms 到达一条请求、其中 80% 为 1024 词元常规对话、20% 为 12288 词元长文档分析（每条请求生成 64 词元，SLO 设定为 TTFT 不超过 600 ms 且单请求 P99 ITL 不超过 20 ms）的真实混合流量时，单条 12K 长提示在单张 H100 上的连续预填充耗时高达 421 ms。若不开启预填充切分，这条长请求一旦进入执行批次，该卡上正在流式生成的所有在线对话便会瞬间冻结 421 ms，导致集群 P99 ITL 飙升至 429.7 ms，同时满足双项延迟指标的有效吞吐即通量（goodput，单位时间内满足全部 SLO 约束的完成请求占比或速率）跌至 8%。若开启分块预填充（chunked prefill），将 12K 提示切成 24 个 512 词元的小块与解码批次拼成混合步，虽然消除了数百毫秒的极端冻结，但每个 512 词元分块仍需约 15 ms 算力，叠加 8 ms 的解码访存后单步耗时被拉长至 23.6 ms，持续越过 20 ms 的 ITL 红线；同时，12K 长提示被迫横跨 24 个混合迭代步才能算完且反复重读历史键值前缀，导致 P95 TTFT 恶化至 756.7 ms，集群通量仅剩 6%。

![同卡无分块混部、同卡分块预填充与预填充解码分离部署的时间线及队头阻塞对比。](fig/colocated_vs_pd_timeline.svg)

预填充与解码分离（prefill-decode disaggregation，简称 PD 分离，如 DistServe 提出的将集群物理划分为专用预填充卡池与专用解码卡池的生产者消费者架构）从拓扑根源上解开了这一死结[^824-zhong-2024]。在分离架构（工程上常记作 XpYd，即 $N_P = X$ 个预填充实例配对 $N_D = Y$ 个解码实例）中，请求到达后先进入预填充池以高算力利用率编码全部输入词元并生成键值缓存，随后经高速网络点对点收发写入目标解码实例的预留分页槽位；解码池彻底免受突发长提示的算力抢占，得以维持大并发批量并以均匀平稳的毫秒级步长持续自回归输出。更深层的红利来自两侧独立配置最优并行策略：以 DeepSeek-V3 线上部署为例，预填充池配置 4 路张量序列并行、8 路数据并行与 32 路专家并行，解码池则配置 4 路张量序列并行、80 路数据并行与高达 320 路的带冗余专家并行[^824-deepseek-2024]。

判断 PD 分离在给定硬件上是否划算，取决于消除混部干扰所挽回的时间收益能否覆盖跨节点键值传输、分布式编排与放置失误三项新增开销之和，即满足判据 $\Delta t_{\text{消除干扰}} > t_{\text{键值暴露传输}} + t_{\text{编排调度}} + t_{\text{放置偏差}}$。因此，精确核算跨节点 RDMA 传输键值缓存的带宽预算与流水隐藏能力是架构设计的生命线。仍以 8B BF16 模型（每词元键值缓存 128 KiB，共 32 层）与单网卡 50 GB/s 的跨机 RDMA 通路为例，一条 4096 词元提示产生的键值缓存总量为 $4096 \times 128\text{ KiB} = 512\text{ MiB}$（约 0.537 GB），若等全部 32 层算完再整包串行发送，网络传输耗时为 $0.537\text{ GB} \div 50\text{ GB/s} = 10.74\text{ ms}$；对于 12288 词元长提示，1.5 GiB（约 1.611 GB）键值缓存整包直传需 32.21 ms。现代键值传输引擎（如 Mooncake Transfer Engine、NIXL 与 UCX 零拷贝通道）利用逐层异步流水机制，在预填充实例算完第 $l$ 层注意力并写出键值块的瞬间，立即触发网卡直接内存读取（RDMA Write/Send）向解码实例异步推送第 $l$ 层缓存，同时张量核无缝启动第 $l+1$ 层计算。由于单层预填充计算耗时大于单层键值传输耗时，前 31 层的网络搬运完全隐藏在预填充计算背后，关键路径上仅暴露最后一层（总量的 $1/32$）加上约 0.15 ms 的队列建链开销，使 4K 与 12K 提示的暴露传输延迟分别压缩至 0.49 ms 与 1.16 ms，仅占解码卡 3350 GB/s HBM 带宽不到 1.5% 的背景写入余量。反之，若集群仅具备千兆或万兆以太网（有效带宽 1 GB/s 以下）且业务请求均为百词元级短提示，数十毫秒的暴露传输开销就会反噬分离收益，此时同机聚合部署更为稳妥。

![PD 分离架构下键值缓存逐层异步 RDMA 流水传输与速率匹配实例池配比机制。](fig/pd_rdma_pipeline.svg)

确定了单请求传输开销后，集群容量规划的核心任务是确定预填充实例数 $N_P$ 与解码实例数 $N_D$ 的配比，以免一侧积压排队而另一侧空转等待。将分离集群视作一条稳态生产者消费者流水线，速率匹配（rate matching，通过对齐预填充池请求产出速率与解码池请求消耗速率来直接解析实例配比并收缩并行搜索空间的方法）给出了简洁的容量平衡方程。设工作负载的平均输入长度为 $\bar{L}_{\text{in}}$、平均输出长度为 $\bar{L}_{\text{out}}$，单个预填充实例处理一条平均请求的计算耗时为 $T_P(\bar{L}_{\text{in}})$，则预填充池的最大请求生产速率为 $\mu_P = N_P / T_P(\bar{L}_{\text{in}})$；单个解码实例在满足 TPOT 红线的目标并发批量 $B_D$ 下，单步迭代耗时为 $T_{\text{step}}(B_D, \bar{L}_{\text{in}} + \bar{L}_{\text{out}}/2)$，完成一条请求的 $\bar{L}_{\text{out}}$ 个词元分摊到单卡上的等效服务时间为 $T_D = \bar{L}_{\text{out}} \cdot T_{\text{step}} / B_D$，解码池的最大请求消费速率即为 $\mu_D = N_D / T_D$。令生产速率略大于或等于消费速率以避免解码池饥饿同时控制预填充排队，即可解出理想配比：

$$\frac{N_P}{N_D} \approx \frac{T_P(\bar{L}_{\text{in}})}{\bar{L}_{\text{out}} \cdot T_{\text{step}}(B_D) / B_D}$$

下面的代码实现了逐层流水 RDMA 暴露延迟核算与速率匹配配比求解：

```python
def rdma_kv_transfer_ms(
    prompt_tokens: int,
    rdma_bw_gbs: float = 50.0,
    layer_pipelined: bool = True,
    num_layers: int = 32,
) -> float:
    # 8B BF16 KV cache: 128 KiB per token transferred across 50 GB/s RDMA
    kv_bytes = prompt_tokens * 128.0 * 1024.0
    full_ms = (kv_bytes / (rdma_bw_gbs * 1e9)) * 1000.0
    exposed_ms = full_ms / num_layers if layer_pipelined else full_ms
    return 0.15 + exposed_ms


def rate_match_pd_ratio(
    avg_prompt: int,
    avg_output: int,
    target_decode_batch: int = 32,
) -> float:
    # Ratio N_P / N_D matching prefill producer rate with decode consumer rate
    t_p = prefill_exec_ms(avg_prompt)
    avg_ctx = avg_prompt + avg_output // 2
    t_d_step = decode_exec_ms(target_decode_batch * avg_ctx, target_decode_batch)
    t_d_per_req = (avg_output * t_d_step) / target_decode_batch
    return t_p / t_d_per_req
```

回到前文 4 张 H100 服务 8B 混合流量（平均输入 $\bar{L}_{\text{in}} = 3277$ 词元、平均输出 $\bar{L}_{\text{out}} = 64$ 词元、解码目标批量 $B_D = 16$）的基准场景，代入 `rate_match_pd_ratio` 可得理论配比 $N_P / N_D = 2.72$，对应 4 卡预算下的最优拓扑为 3 张预填充卡配 1 张解码卡（3P1D）。对比同预算下的四种架构形态可以直观看到速率匹配的威力：同卡无分块混部通量仅 8%（P99 ITL 429.7 ms），同卡 512 分块混部通量仅 6%（P95 TTFT 756.7 ms 且 P99 ITL 23.6 ms）；若拍脑袋按对等比例拆成 2P2D，解码侧虽然将 P99 ITL 压至 8.1 ms，但预填充池产能不足引发严重排队，P95 TTFT 高达 1153.1 ms，通量停留在 52%；而采用速率匹配导出的 3P1D 配置后，预填充排队迅速消退，P95 TTFT 降至 583.6 ms，单张高聚合度解码卡仍将 P99 ITL 稳定在 8.8 ms，整集群有效通量跃升至 98%，在不增加一张显卡的前提下实现了超过 12 倍的有效服务能力提升。

阶段分离的思想还在向异构硬件混部与算子级解耦两个方向延伸。既然预填充渴求浮点算力而解码渴求显存容量与带宽，两池便无需采购同款芯片：开源通信栈 FlagOS 给出了英伟达 A800 承担预填充池、沐曦 MC550 国产加速卡承担解码池的生产验证方案，通过在 vLLM 键值传输层接入跨芯通信库 FlagCX 的点对点管道，对齐两端分页粒度与数据排布格式，从而按各阶段物理瓶颈独立优化整机采购成本。若改按算子类别切分，则形成注意力与前馈分离（attention-FFN disaggregation，简称 AFD，即注意力计算后经点对点通信转交前馈或专家层，如 Step-3 模型系统协同架构）：注意力子层受键值容量与带宽制约而偏好数据并行，前馈或专家子层受算力与全交换制约而偏好张量并行或专家并行。但 PD 分离在单条请求周期内仅跨池传输一次键值缓存，物理 AFD 却要在每一层都将激活张量跨设备池往返搬运一趟，对互连延迟极为苛刻。主流框架（如 vLLM 与 SGLang）多采取同卡并行策略分离的折中方案，令注意力层按数据并行独立持有各自分片的键值缓存（DP-Attention），令专家层按专家并行共享权重，既规避了逐层跨池搬运，又消除了键值跨秩复制。在多模态场景中，视觉与音频编码器进一步促成编码、预填充、解码（E/P/D）三段分离，配合嵌入缓存与键值缓存两级复用跳过冗余计算。

## 前缀缓存感知路由与分离式控制面

当集群由数十个数据并行副本与分离的预填充、解码实例池构成时，前端流量网关的路由决策直接决定了集群的有效吞吐上限。传统的四层或七层 HTTP 负载均衡器（如轮询或最少活跃连接）只能观测到网络连接数与请求速率，对各推理实例显存中驻留的前缀缓存状态、当前批次处于预填充密集还是解码密集阶段、以及请求自身的输入长度形状一无所知。在多轮智能体（Agent）工具调用、长系统提示词共享或代码库问答场景下，随机或轮询分发会导致拥有相同前缀的请求散落到不同节点重复建立相同的键值块，引发缓存抖动（cache thrashing），令前缀缓存命中率大幅滑坡。

构建大模型感知路由器的核心挑战，是在不向每条请求引入同步跨机查询开销的前提下掌握全局缓存视图，并在“命中缓存省下的预填充时间”与“目标节点当前队列的等待时间”之间求得精确平衡。现代分布式推理控制面（如 NVIDIA Dynamo 与 Mooncake 路由器）采用事件驱动的近似状态同步机制：每个工作节点在本地基数树（radix tree，按词元块前缀层级组织并支持最长公共前缀共享复用的树状索引结构）中插入或淘汰物理键值块时，异步向事件平面推送一条轻量级块哈希变更消息；路由器在内存中增量维护各节点缓存块集合的近似镜像，收到新请求时即可在本地以微秒级耗时完成最长前缀匹配计算。在多模态服务中，不同图片在词元序列里往往共享完全相同的图像占位符 ID（例如连续若干个 1000），若仅对词元整数序列做哈希，不同图片会被错误判定为前缀命中并引发张冠李戴的生成结果；工程修法是将多模态原始字节的内容摘要 `mm_hash` 一并拼入链式块哈希输入，从根源上保证跨模态块键的唯一性。

![事件驱动前缀缓存基数树同步与命中节省同队列排队联合折中路由决策。](fig/kv_aware_router.svg)

拥有近似缓存视图后，路由选择需要求解一道最小化预计首词元延迟的联合优化问题：

```python
    def route(
        self,
        tokens: Sequence[int],
        mm_hashes: Optional[Dict[int, str]] = None,
        policy: str = "kv_load_aware",
    ) -> Tuple[int, float]:
        b_hashes = compute_block_hashes(tokens, self.block_size, mm_hashes)
        best_id = 0
        best_score = float("inf")

        for w in self.workers:
            hit_toks = self.prefix_match_tokens(w.worker_id, b_hashes)
            miss_toks = len(tokens) - hit_toks
            est_ttft_ms = (w.queued_tokens + miss_toks) / self.prefill_tok_per_ms
            if policy == "min_load":
                score = float(w.queued_tokens)
            elif policy == "max_prefix":
                score = float(-hit_toks * 1e6 + w.queued_tokens)
            else:
                score = est_ttft_ms
            if score < best_score:
                best_score = score
                best_id = w.worker_id

        chosen = self.workers[best_id]
        hit = self.prefix_match_tokens(best_id, b_hashes)
        actual_ttft_ms = (chosen.queued_tokens + (len(tokens) - hit)) / self.prefill_tok_per_ms
        return best_id, actual_ttft_ms
```

考察一组典型的四节点在线快照：一条 4000 词元的新请求到达单卡预填充速率为 40 tok/ms 的集群，节点 0 命中 50% 前缀（免算 2000 词元）且当前排队 1600 词元，节点 1 命中 20% 且排队 2400 词元，节点 2 命中高达 90%（仅需补算 400 词元）但因热门前缀聚集已积压 7600 词元，节点 3 零命中但排队最少仅 1200 词元。纯最小负载策略会将请求发往节点 3，完整计算 4000 词元加上排队共耗时 $(1200 + 4000) / 40 = 130\text{ ms}$；纯贪心最大前缀策略会盯住 90% 命中率将请求塞进过载的节点 2，结果省下的预填充远抵不上漫长的队列等待，实际 TTFT 高达 $(7600 + 400) / 40 = 200\text{ ms}$；而联合代价模型准确算出节点 0 的预计耗时仅 $(1600 + 2000) / 40 = 90\text{ ms}$，在避免热点过载的同时充分利用既有缓存。线上生产报告显示，启用键值与负载联合路由可将集群 TTFT 缩短约一半、整体吞吐提升 1.6 倍；同时应用侧需严防系统提示词模板反模式，例如将每秒变化的当前时间戳放在系统提示最开头会使整棵前缀树从首块起全部失效，必须将动态字段移至共享静态指令之后。

分离式部署还将单条请求的生命周期拆跨到多组有状态进程之上，催生了弹性规划器与跨进程容错机制。规划器（planner）结合离线性能画像与在线流量预测动态调整 $N_P$ 与 $N_D$ 实例数：在输入 3000 词元、输出 1000 词元且流量呈正弦波动的基准实验中，以 30 s 周期重配 P/D 实例数的规划器将 TTFT 与 TPOT 违约率分别削减约 80% 与 75%，同时节省 5% 显卡。为突破新实例从磁盘读取数百 GB 权重的冷启动瓶颈，生产环境由常驻显存守护服务持有权重，新工作进程通过零拷贝指针重映射直接导入权重与图追踪缓存（如 Model Express 点对点分发），将扩容耗时从分钟级压至秒级。跨进程容错则依靠路由器高可用状态共享、全链路取消信号传播（客户端断开时立即终止预填充与 RDMA 传输）以及词元级解码迁移共同兜底。

## 大规模混合专家推理与负载均衡

前沿超大规模基础模型（如 671B 总参数、每词元激活 37B 参数的 DeepSeek-V3，以及万亿参数级稀疏模型）普遍采用细粒度混合专家（mixture-of-experts，简称 MoE，将前馈网络拆分为上百个独立专家子网并由门控网络为每个词元动态激活其中前 $k$ 个专家的稀疏架构）结合多头潜在注意力（multi-head latent attention，简称 MLA，将键值矩阵投影压缩为低秩潜在向量以大幅缩减键值缓存体积的注意力结构）。在这类架构中，专家权重占据了总显存的绝大部分，专家并行（expert parallelism，简称 EP，将不同专家子网分散放置于多张加速卡并通过全对全通信路由词元激活的并行方式）由此成为大规模推理的原生骨架。每个 MoE 层的执行包含门控选路、全对全分发（dispatch）、本地分组矩阵乘（grouped GEMM）与全对全合并（combine）四个步骤，设词元总批量为 $B_{\text{tok}}$、隐藏维为 $D$、激活元素字节数为 $b_a$、每词元激活专家数为 $k$，单层两次全对全交换（all-to-all）的总通信字节数约为 $2 B_{\text{tok}} D b_a k$。

在大规模 EP（常称 WideEP，跨 32 至 320 卡分布专家）推理中，首要障碍是小批量解码期的通信与核函数固定开销放大。小规模 EP 常用全收集（all-gather）把词元广播至全部卡再过滤，扩展到数十卡时绝大部分广播带宽被浪费；同时若按总扩展行数 $M \times k$ 静态启动线程块，单秩平均仅 $1/\text{EP}$ 的行有效，大量空跑会拖慢延迟并破坏静态图捕获。现代引擎（如 TensorRT-LLM WideEP 与 DeepEP）改用按需全对全传输（`all-to-all-v`），仅向目标 top-$k$ 专家所在秩发送激活，并用持久线程块动态认领有效词元以兼容 CUDA 图；实测在 30 至 36 tok/s/user 处，EP32 较 EP4 提速 2.7 至 8 倍。由于解码期跨机全对全仍受跳步延迟 $\alpha$ 限制，生产系统要么将解码 EP 收敛在机柜高速域内，要么用双微批乒乓交错把一组微批的跨机通信掩盖在另一组的计算背后。

![大规模专家并行的按需全对全分发合并数据流与热点专家在线复制负载均衡。](fig/moe_wideep_eplb.svg)

第二道障碍是动态路由倾斜引发的木桶效应。训练阶段可以通过设定专家容量上限直接丢弃溢出词元，线上推理服务则严禁丢弃任何用户词元，否则会立刻造成生成文本语义断裂。由于全对全合并必须等待最慢的一张卡算完才能进入下一层，整个 EP 组的算力有效利用率直接退化为“平均每卡分配词元数除以最忙单卡词元数”。为此，大规模 MoE 服务引入了专家并行负载均衡器（expert parallelism load balancer，简称 EPLB，在线统计各专家激活热度并动态重排专家物理放置位置与复制热点专家副本的调度机制）[^824-deepseek-2024]。如上图右侧所示，重排前 GPU 0 持有的两个热门专家 E0 与 E1 分别涌入 8K 与 6K 词元（合计 14K 词元），而 GPU 1 持有的两个冷门专家 E2 与 E3 各仅分到 1K 词元（合计 2K 词元），整步耗时完全被 14K 词元的过载卡拖慢，双卡有效算力利用率仅为 $8\text{K} / 14\text{K} = 57.1\%$；启用 EPLB 为每卡预留冗余专家槽位、将热门专家 E0 与 E1 跨卡复制并将流量均摊后，GPU 0（承载 E0 副本 4K、E1 副本 3K 与 E2 1K）与 GPU 1（承载 E0 副本 4K、E1 副本 3K 与 E3 1K）的负载精确对齐在 8K 词元，单步专家计算耗时立降 43%。由于话题热度随时间与层深不断漂移，生产系统采用后台滑动窗口统计加按层滚动热更新策略，每次迭代仅平滑替换少数几层的冗余专家权重映射，在不中断在线解码流的前提下持续削平负载尖峰。而在超长上下文、低并发的另一个极端场景下，系统还可以启用键值缓存分片解码（如 Helix Parallelism 路线），将单条长请求的百万词元键值缓存切分到多张卡上，解码每步向各卡广播极小的查询向量，各卡在本地分片上独立计算局部注意力输出与在线 Softmax 对数求和指数统计量，最后做一次轻量级标量与单向量归约合并，用每步一次微秒级同步换取多卡聚合的 HBM 容量与带宽。

回顾全节演进，从百万词元稀疏键值筛选、多卡帕累托前沿并行权衡，到预填充解码物理分离、事件驱动前缀缓存路由与百卡级混合专家在线负载均衡，现代推理系统的性能上限已由跨节点数据流编排、内存复用与尾延迟隔离共同塑造。上述系统手段均保持模型原有的数值精度与逐步生成范式；若要在显存带宽与串行步数的物理天花板下继续撬动成倍能效收益，则需步入下一小节的模型量化与投机解码。

## 参考来源

| 来源类型 | 课程、论文或技术资料名称 | 对应核心内容 |
| --- | --- | --- |
| 高校课程 | UC Berkeley, Scalable AI: Bridging Theory, Understanding, and Practice (Spring/Fall 2026, Lectures 4–6, 18–20) | 推理并行维度、帕累托前沿、速率匹配、WideEP、NVIDIA Dynamo 分离式控制面与 vLLM 内存管理 |
| 高校课程 | UC San Diego, CSE 234 / CSE 291A Data Systems for Machine Learning (2025 Winter / 2026 Spring) | 服务通量定义、连续批处理队头阻塞、预填充解码分离与 DeepSeek-V3 部署架构剖析 |
| 高校课程 | CMU 15-442 / 15-642 Machine Learning Systems (2024/2025 Spring, Lectures 19, 21) | 长上下文键值缓存定量账本、RoPE 位置插值外推、StreamingLLM 注意力汇聚点与 H2O 淘汰机制 |
| 高校课程 | MIT 6.5940 TinyML and Efficient AI Computing (2026 Fall, Lectures 13, 15) | 长上下文稀疏注意力系统设计、DuoAttention、Quest 与 LServe 块稀疏融合服务引擎 |
| 高校与开源课程 | 中国科学院计算技术研究所“智能计算系统”大模型研讨课（2024 第 9 讲）；FlagOS 开源课程《FlagCX 跨芯通信案例讲解》 | 上下文并行 TTFT 实测扩展性、推理侧 EP/PDD/AFD 三类通信范式与 A800+MC550 异构芯片 PD 分离 |
| 学术论文 | Xiao et al., "Efficient Streaming Language Models with Attention Sinks" (ICLR 2024); Zhang et al., "H2O: Heavy-Hitter Oracle for Efficient Generative Inference of LLMs" (NeurIPS 2023) | 注意力汇聚点成因、缓存内相对位置重编码与累计注意力得分幂律缓存淘汰 |
| 学术论文 | Zhong et al., "DistServe: Disaggregating Prefill and Decoding for Goodput-optimized Large Language Model Serving" (OSDI 2024); DeepSeek-AI, "DeepSeek-V3 Technical Report" (2024) | 预填充解码分离生产者消费者架构、跨节点键值传输预算、大规模分离并行配置与 EPLB 负载均衡 |

[^824-xiao-2024]: Guangxuan Xiao, Yuandong Tian, Beidi Chen, Song Han, and Mike Lewis, "Efficient Streaming Language Models with Attention Sinks," in *International Conference on Learning Representations (ICLR)*, 2024.
[^824-zhang-2023]: Zhenyu Zhang, Ying Sheng, Tianyi Zhou, Tianlong Chen, Lianmin Zheng, Ruisi Cai, Zhao Song, Yuandong Tian, Christopher Ré, Clark Barrett, Zhangyang Wang, and Beidi Chen, "H2O: Heavy-Hitter Oracle for Efficient Generative Inference of Large Language Models," in *Advances in Neural Information Processing Systems (NeurIPS)*, 2023.
[^824-xiao-duo-2024]: Guangxuan Xiao, Jiaming Tang, Jingwei Zuo, Junxian Guo, Shang Yang, Haotian Tang, Yao Fu, and Song Han, "DuoAttention: Efficient Long-Context LLM Inference with Retrieval and Streaming Heads," *arXiv preprint arXiv:2410.10819*, 2024.
[^824-tang-2024]: Jiaming Tang, Yilong Zhao, Kan Zhu, Guangxuan Xiao, Baris Kasikci, and Song Han, "Quest: Query-Aware Sparsity for Efficient Long-Context LLM Inference," in *International Conference on Machine Learning (ICML)*, 2024.
[^824-yang-lserve-2025]: Shang Yang, Junxian Guo, Haotian Tang, Qinghao Hu, Guangxuan Xiao, Jiaming Tang, Yujun Lin, Zhijian Liu, Yao Lu, and Song Han, "LServe: Efficient Long-Context LLM Serving with Unified Sparse Attention," *arXiv preprint arXiv:2502.14866*, 2025.
[^824-zhong-2024]: Yinmin Zhong, Shengyu Liu, Junda Chen, Jianbo Hu, Yibo Zhu, Xuanzhe Liu, Xin Jin, and Hao Zhang, "DistServe: Disaggregating Prefill and Decoding for Goodput-optimized Large Language Model Serving," in *USENIX Symposium on Operating Systems Design and Implementation (OSDI)*, 2024.
[^824-deepseek-2024]: DeepSeek-AI, "DeepSeek-V3 Technical Report," *arXiv preprint arXiv:2412.19437*, 2024.
