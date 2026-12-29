# 大模型推理基础与核心机制

当用户在对话框中按下回车键，一条流式请求穿过接入网关抵达一块 NVIDIA H100 SXM 80 GB 加速卡（双字节脑浮点（Brain Floating Point 16，简称 BF16）稠密峰值算力为 989 TFLOP/s，第三代高带宽显存（High Bandwidth Memory 3，简称 HBM3）带宽为 3.35 TB/s，算力与带宽之比对应的屋顶线平衡点约为 295 FLOP/B）。设卡上运行一个 80 亿参数的分组查询注意力（grouped-query attention，简称 GQA）Transformer 模型，共 $L = 32$ 层，隐藏维度 $d = 4096$，每层设 32 个查询头与 8 个键值头，单头维度 $d_h = 128$，BF16 模型权重约占 16 GB 显存。为了在屏幕上输出一段 300 个词元（token，文本经分词器切分后的最小离散符号单元）的回答，加速卡必须串行执行 300 次前后依赖的前向传播。每次前向传播穿过 32 层网络与上百个算子，仅产出一个词元编号整数；而在生成后续每个词元时，硬件都必须把 16 GB 权重连同不断增长的历史上下文状态从 HBM3 完整重读一遍。仅重读 16 GB 权重这一项操作，在 3.35 TB/s 的物理带宽极限下至少耗时 $16\text{ GB} / 3.35\text{ TB/s} \approx 4.8\text{ ms}$，将单请求流式解码上限限制在约每秒 209 个词元。

这组物理约束将大语言模型（large language model，简称 LLM）在线服务与传统单次前向的深度学习推理彻底区分开来。同一条请求内部共存着算力受限的并行初始化阶段与带宽受限的串行生成阶段；显存中占比最大的对象从静态只读权重变成了随生成步数单调膨胀、且输出长度事先未知的动态工作集；服务质量也必须同时约束首字响应时间与后续逐字流式生成的平滑度。围绕这一硬件与模型基线，现代推理引擎在底层算子之上演化出了迭代级连续调度、分段图捕获、虚拟分页显存管理以及跨请求前缀复用四层核心机制。

## 请求全链路、两阶段分裂与键值缓存账本

追踪一条推理请求从客户端到 GPU 的完整链路，其前半程与标准在线微服务一致。客户端通过 `curl` 发起带 `text/event-stream` 标志的流式调用，先经域名系统（Domain Name System，简称 DNS）解析就近入口，再跨网络逐跳转发至机房反向代理（局域网低于 1 ms、同城低于 5 ms、跨洲约 200 ms，后者已占去交互式首字预算的一大块），随后在业务网关完成密钥鉴权、配额限流与分布式计费审计。进入推理引擎前端后，请求首先经历渲染（rendering）：除文本分词外，还需套用对话模板、展开工具调用（tool call）函数声明或编码多模态特征，拼装为张量送入等待队列。GPU 完成预填充与逐词元解码期间，主机每拿到一个词元编号就执行增量反分词（incremental detokenization），沿事件流实时推回客户端，直至命中终止符 `<EOS>` 或长度上限。

在 GPU 内部，自回归生成（autoregressive generation，每步将新生成词元拼回序列末端以预测下一词元的过程）分裂为计算性格截然相反的两个阶段。设批大小为 $b$，输入提示长度为 $s_{\text{in}}$，隐藏维度为 $d$：

第一个阶段是预填充（prefill，又称并行模式）。引擎在单次前向传播中并行处理全部 $s_{\text{in}}$ 个输入词元，算出各层历史位置的键（key）向量与值（value）向量写入显存，并产出首个输出词元。该阶段每请求仅执行一次，线性投影与前馈多层感知机（multi-layer perceptron，简称 MLP）表现为 $(b \cdot s_{\text{in}}, d) \times (d, k)$ 的通用矩阵乘（general matrix multiply，简称 GEMM）。当 $s_{\text{in}} = 2048$ 时，即便 $b = 1$，每个加载进片上的 2 B 权重元素也可复用于 2048 个词元（4096 次浮点运算），算术强度（arithmetic intensity，每访问一字节主存数据所执行的浮点运算次数）超过 $1000\text{ FLOP/B}$，远超 H100 的 295 FLOP/B 拐点，落在峰值算力受限区；注意力计算量按 $O(s_{\text{in}}^2 d)$ 二次增长，长提示下同样受限于峰值算力。

第二个阶段是解码（decode，又称自回归模式）。从第二个输出词元起，每步前向仅处理每条序列刚生成的 1 个词元，线性层退化为 $(b, d) \times (d, k)$，生成 $N_{\text{out}}$ 个词元需串行迭代 $N_{\text{out}} - 1$ 次。当 $b = 1$ 时，线性层退化为通用矩阵向量乘（general matrix-vector multiply，简称 GEMV）：每读取 2 B 权重仅做 1 次乘加共 2 FLOP，算术强度约为 $1\text{ FLOP/B}$，比 295 FLOP/B 平衡点低两个数量级，彻底落在显存带宽受限区。即便批大小升至 $b = 32$，线性层算术强度约 $32\text{ FLOP/B}$，仍处带宽斜坡上；解码注意力用单查询向量扫描历史键值，算术强度同样维持在个位数。小批量下输出矩阵可切分的线程块还常少于流多处理器（streaming multiprocessor，简称 SM）数量，需借助第 7 章的上下文归约维并行切分（split-K）弥补占用率。端侧异构平台呈现出同一分化：在配备 RISC-V 簇与专用矩阵加速器的 Siracusa 芯片上部署微型语言模型，并行预填充可获约 1.23 倍加速，自回归解码因算术强度低且受限于片外状态搬运，加速比仅约 1.04 倍。

![H100 SXM 屋顶线模型上单流解码、批解码与长序列预填充的算术强度落点对比。](fig/roofline_prefill_decode.svg)

解码每步只需送入 1 个新词元，前提是在显存中维护了键值缓存（key-value cache，简称 KV 缓存）。无缓存的朴素实现（如教学串行代码 `gpt.c`）每步都要把长度 $t$ 的完整序列从头重算一遍；而相邻两步中历史位置的键向量 $K$ 与值向量 $V$ 恒定不变，历史查询向量 $Q_{1..t-1}$ 永不再用无需保存。仅缓存各层历史 $K$ 与 $V$ 并按步追加，即可把单步线性层计算量从 $O(t d^2)$ 降至 $O(d^2)$。对推理代码做多线程或跨批次并行时还需留意浮点归约顺序：不同拼批形状可能改变累加顺序导致舍入差异并采样出不同词元，强化学习训推一致性场景常需确定性归约核函数保障“批次不变性”（batch invariance）。

键值缓存虽名为缓存，在系统语义上却是不可随意丢弃的动态工作集（working set）：它没有低成本回源读取的下级副本，丢弃即意味着高昂重算，且随生成步数单调递增直至请求完结才整体释放。本节锚定模型（$L = 32$，$H_{kv} = 8$，$d_h = 128$，BF16 每元素 $b_{\text{elem}} = 2\text{ B}$）上单词元全层键值字节单价精确为：

$$\text{KV}_{\text{token}} = 2 \times L \times H_{kv} \times d_h \times b_{\text{elem}} = 2 \times 32 \times 8 \times 128 \times 2\text{ B} = 131072\text{ B} = 128\text{ KiB}$$

因子 2 对应键与值两份张量。由此推算，8 个词元恰好 1 MiB，16 词元块恰好 2 MiB，4096 上下文占 512 MiB。H100 80 GB 显存扣除 16 GB 权重后剩 64 GB，再留出约 4 GB 运行时激活与临时工作区，净键值容量池约为 60 GB，理想无碎片下最多同时容纳约 120 路 4096 长度请求。若换成 32 头多头注意力（multi-head attention，简称 MHA，$H_{kv} = 32$），单价翻 4 倍至 512 KiB，32 路即达 64 GiB 超出池上限；80 层 64 头的 700 亿参数 MHA 模型每词元高达 2.5 MiB，16 路 4096 并发便需 160 GiB。从 MHA 到多查询注意力（multi-query attention，简称 MQA）再到 GQA 的演进，直接受控于这一显存硬账本：决定单卡最大并发度的首要瓶颈往往是剩余键值显存容量。

![H100 80 GB 显存容量划分与 80 亿参数 GQA 模型键值缓存随并发路数的增长账本。](fig/kv_cache_ledger.svg)

与两阶段执行对应，流式服务的服务级目标（service-level objective，简称 SLO）必须拆分为两项延迟约束：首词元延迟（time to first token，简称 TTFT）衡量从提交请求到产出首个词元的时间，含排队、前端渲染、预填充与首字节回写，对话场景极为敏感；每输出词元延迟（time per output token，简称 TPOT），逐跳观测时又称词元间延迟（inter-token latency，简称 ITL），衡量相邻输出词元的时间间隔（对话 P99 约束常在 80 ms 至 200 ms，代码补全与长文摘要常严至数十毫秒）。端到端总延迟为 $T_{\text{e2e}} = \text{TTFT} + \text{TPOT} \times (N_{\text{out}} - 1)$。增大批大小 $b$ 可拉高全卡总吞吐（throughput），却也会拉长单步耗时使 TPOT 恶化，因此生产评估以有效通量（goodput，单位时间内严格满足全部延迟 SLO 的完成请求数）为准绳。集群可观测体系需同时覆盖准入排队、分位数延迟直方图、键值块占用与换入换出率、输入输出长度与命中率、分布式通信健康度以及单卡成本效率六类指标；甚至 GPU 最优能效频率也因预填充与解码分属不同瓶颈而异。

| 阶段属性 | 预填充阶段（Prefill） | 解码阶段（Decode） |
| --- | --- | --- |
| 每请求执行次数 | 仅执行 1 次 | 串行迭代 $N_{\text{out}} - 1$ 次 |
| 核心算子形状 | 大行数 GEMM 与 $O(s_{\text{in}}^2 d)$ 注意力 | 窄扁 GEMV / 小批矩阵乘与历史键值扫描 |
| H100 屋顶线位置 | 算术强度高，处峰值算力受限区 | 算术强度约 $b\text{ FLOP/B}$，处显存带宽受限区 |
| 键值缓存操作 | 一次性批量生成并写入全部提示词键值 | 每步读取全部历史键值，仅追加写入 1 个新词元 |
| 主导服务指标 | 首词元延迟（TTFT） | 每输出词元延迟（TPOT / ITL） |

## 从请求级静态批处理到迭代级连续批处理

既然单样本解码每步至少要花 4.8 ms 从 HBM3 读取一遍 16 GB 权重，而这 16 GB 权重对所有并发用户完全相同，那么将 $b$ 条请求的解码步合并进同一次前向传播，就能让每次读取的权重同时服务 $b$ 个词元，把线性层算术强度从约 $1\text{ FLOP/B}$ 推高到约 $b\text{ FLOP/B}$。批处理在大模型解码中承担着将带宽受限负载向算力平衡点推进的根本职责。

传统深度学习服务普遍采用请求级静态批处理（static batching）或带超时窗口的动态攒批（dynamic batching）：网关攒齐 $b$ 条请求拼成一个张量批次送入引擎，批内所有样本步调一致地向前迭代，直到整批全部结束才释放显存并接纳下一批。这套机制在图像分类或定长扩散模型上运转良好，因为同一批次内各样本的计算步数完全一致；一旦移植到自回归大模型推理上，立刻遭遇结构性失效。

失效的根源在于不同请求的输出长度差异悬殊且事先未知。设一个静态批次同时准入 3 条请求：R1 生成 24 个词元即吐出 `<EOS>`，R3 生成 48 个词元结束，而 R2 需生成 160 个词元。在静态批处理下，R1 在第 24 步后无法退场，必须在后续 136 步中持续参与填充（padding）空算，白白消耗算力与带宽；更严重的是 R1 占用的键值显存一直无法回收，早已到达等待队列的 R4、R5 被迫在门外排队百余毫秒。

Orca 提出的迭代级调度（iteration-level scheduling）[^822-orca-2022]，通称连续批处理（continuous batching）或飞行中批处理（in-flight batching），打破了请求级同进同出的边界。它将调度粒度从“一整批请求的生命周期”缩小到“单次前向迭代步”：每完成一步前向传播，调度器立即扫描运行集合，将本步命中 `<EOS>` 或长度上限的序列当场移出并回收其键值显存，同时立即从等待队列准入新请求补入空槽，如同每站下车即允许站台新乘客上车的公交车，消除了尾部填充空转。

![请求级静态批处理的尾部填充空转与迭代级连续批处理完结即退、即时补位的时间线对比。](fig/static_vs_continuous_batching.svg)

不同请求所处的历史位置各异（有的刚进预填充、有的已解码数十或数百步），之所以能无缝拼入同一次前向传播，源于 Transformer 算子的解耦特性。除自注意力层外，占参数量绝大部分的词嵌入、均方根层归一化（root mean square layer normalization，简称 RMSNorm）、QKV 投影、输出投影及前馈激活网络（如 SwiGLU MLP）全是逐词元独立（token-wise）且无状态的算子。引擎消去三维填充张量 $(b, s, d)$，把本步所有活跃词元沿首维直接首尾拼接为 $(N_{\text{tokens}}, d)$ 的紧凑二维张量，即可一次性算完全部线性与归一化核函数。唯独旋转位置编码（rotary position embedding，简称 RoPE）与自注意力需要区分词元归属及历史长度，只需通过额外的一维位置数组、序列长度偏移向量及键值块表交给注意力核函数处理。在真实对话负载上，连续批处理通常直接带来 2 至 4 倍的有效吞吐提升。

## 分块预填充、异步调度与分段 CUDA 图

实现迭代级连续批处理后，新的性能悬崖很快在混合负载的尾延迟上暴露出来。假设引擎当前正平稳地为 16 条对话请求执行逐词元解码，单步耗时仅约 8 ms；此时等待队列准入了一条携带 1792 个词元（甚至 32768 个词元）的长文档问答请求。若调度器遵循朴素策略，在下一步将该长提示词完整送入 GPU 执行整段预填充，单这一步前向传播需要处理近两千个词元，耗时骤升至约 48 ms（32768 词元长提示甚至高达数百毫秒）。在此期间，同批正在流式输出的 16 条解码请求全部被迫停摆陪跑，所有在线用户都会在屏幕上感受到一次明显的吐字卡顿。这种长预填充独占设备引发的队头阻塞（head-of-line blocking），正是生产环境中 P99 词元间延迟劣化最主要的元凶。

解决队头阻塞的核心抽象是引入全局统一的令牌预算（token budget），并在此基础上实施分块预填充（chunked prefill）[^822-agrawal-2024]。现代推理调度器在每一步决策时，不再单纯按“最大请求条数”限流，而是设定单步允许进入前向传播的最大活跃词元总数 $B_{\text{tok}}$（例如每步上限 256 或 512 个词元），并按“解码优先、预填充补余”的顺序做以下六项裁决：第一，为当前所有处于解码态的序列优先预留每条 1 个词元的预算；第二，计算剩余预算 $B_{\text{rem}} = B_{\text{tok}} - N_{\text{decode}}$，将正在预填充或新准入的长提示词按不超过 $B_{\text{rem}}$ 的粒度切分为小块（chunk）填入同一混合批次；第三，在启用投机解码时核算草稿词元是否超出词元与物理页配额；第四，检查等待队列是否有可复用前缀或已卸载键值块需要触发回载；第五，根据服务等级协议对高优请求执行插队准入；第六，当物理键值块耗尽时挑选低优序列执行抢占回收。

利用历史键值的因果掩码性质（第 $k$ 块的词元只需关注第 $1..k$ 块的键值，无需未来词元参与），一段 1792 词元的长提示在 256 词元预算与 16 路并发解码下，会被平滑拆解进约 8 个混合迭代步（每步处理 16 个解码词元加 240 个预填充词元），单步耗时始终收敛在约 11 ms 左右。原本高达 48 ms 的单次卡顿尖峰被彻底抹平。当然，分块大小本身存在双向工程权衡：切块过粗仍会抬高解码尾延迟；切块过细则会拉低预填充矩阵乘的有效行数与算术强度，且每块都要重复扫描前面已写入的历史前缀键值，轻微拉长长请求自身的 TTFT。当集群面临超高并发超长上下文、单卡时间片交错已难以兼顾双指标时，系统架构便会从单卡时间维度的“分块预填充”继续演进到多卡空间维度的“预填充与解码池物理分离”，相关跨卡架构将在后续分布式推理小节展开。

![整段长预填充引发队头阻塞延迟尖峰与按令牌预算分块预填充混合交错的时间线对比。](fig/chunked_prefill_timeline.svg)

将单步 GPU 执行时间压缩到 5 ms 至 11 ms 区间后，一个反直觉的瓶颈浮出水面：在 99% 浮点运算都发生在加速卡上的推理系统里，主机侧 CPU 的排程与内核派发开销往往成为限制吞吐的天花板。不妨算一笔时间账：训练系统单步迭代通常耗时数百毫秒至数秒，主机花费 2 ms 做 Python 簿记只占不到 1%；而在线解码每步仅约 5 ms，若主机在相邻两步之间耗费 $\Delta t = 1.2\text{ ms}$ 用于状态更新、张量拼装与算子发射，吞吐损失就高达 $\Delta t / (5 + 1.2) \approx 19.4\%$。随着 GPU 算力与显存带宽逐代跃升，单线程 CPU 性能却长期停滞，这一失衡比例还在持续扩大。

消除主机侧瓶颈需要从调度循环与内核发射两个层面同时动刀。在调度循环层面，早期同步架构严格按“CPU 排程第 $n+1$ 步 $\to$ CPU 准备元数据张量并拷贝至设备 $\to$ GPU 执行第 $n+1$ 步前向与采样 $\to$ 同步拷回采样词元检查 `<EOS>` $\to$ CPU 排程第 $n+2$ 步”串行运转，CPU 簿记完整地横亘在 GPU 关键路径上。现代引擎（如借鉴 NanoFlow 思想的 vLLM V1 异步调度器与 SGLang 重叠调度器）将其改造为零同步异步重叠排程（asynchronous overlapped scheduling）：当 GPU 正在执行第 $n+1$ 步核函数时，CPU 不等待该步采样结果，乐观地假设本步没有序列终止，提前排程并构建第 $n+2$ 步的输入元数据；唯有当第 $n+1$ 步结果异步回传确实发现某条序列命中 `<EOS>` 时，才在后续迭代丢弃多算的那一个投机词元并回收显存。配合用 Rust 重写前端高并发流式分发、异步化增量反分词，以及用自定义 GPU 核函数直接在设备侧物化块表偏移与逐行异构采样参数（如不同请求各自设定的温度与核采样阈值），主机到设备的小张量拷贝被移出稳态循环；即便叠加了接受词元数取决于运行时拒绝采样结果的投机解码，下一步准备核函数也能通过 GPU 流内依赖直接读取设备上的采样计数张量，无需触发昂贵的 CPU 与 GPU 同步阻塞。

在内核发射层面，则需要正面回应推理运行时中的 CUDA 图（CUDA Graph）机制。在 PyTorch 即时执行（eager execution）模式下，一个 32 层 Transformer 单步前向传播涵盖层归一化、线性投影、位置编码、注意力、激活门控与残差相加等超过 300 个细碎核函数。CPU 每发射一个核函数都要穿过 Python 绑定、框架分发器形状校验与驱动提交接口，单次主机派发耗时约 5 至 15 $\mu\text{s}$，300 次累加便高达 2 至 4 ms。在小批量解码场景下，GPU 算完一个微型核函数仅需几微秒，主机发射下一个核函数的指令还没赶到，时间线上便布满了核间启动气泡（回顾第 7 章关于核函数启动开销与图捕获的硬件机制），主机开销甚至占到单步墙钟时间的近一半。

完整 CUDA 图（full CUDA Graph）通过将整段前向发射序列预先录制为一张静态执行图，重放时仅需一次极薄的驱动调用即可由硬件流处理器连续派发全部核函数，将主机发射开销压至最低。然而完整图施加了三条严苛限制：捕获区内所有张量形状与显存地址必须完全固定、图内严禁夹杂任何主机 CPU 操作、且所选核函数分支在录制时即被冻结。大模型推理偏偏存在三类强动态性与完整图正面冲突：一是分块预填充与解码混合批次的活跃词元数每步都在跳变；二是注意力核函数常需依据运行时批内公共前缀重叠度动态切换级联注意力（cascade attention）等启发式分支；三是分层键值卸载路径会在层间插入主机内存异步搬运。

分段 CUDA 图（piecewise CUDA Graph）为这一矛盾提供了精巧折中。单层 Transformer 中具有历史状态依赖与运行时启发式分支的算子仅有自注意力层一处；前后的 RMSNorm、QKV 投影、RoPE、输出投影及 SwiGLU MLP 均为逐词元无状态算子，计算图仅取决于拉平后的活跃词元总数 $N_{\text{tokens}}$。引擎借由编译器（如 `torch.compile`）在每层自注意力前后主动插入有意的图断点（graph break），在启动预热期针对一组离散词元桶（如 $1, 2, 4, 8, 16, 32, 64, 128, 256$）为所有无状态分段预先录制分段 CUDA 图。运行时若混合批次含 19 个活跃词元，仅需轻量填充至 32 词元桶，在各层交替执行“重放前半段静态图 $\to$ 即时调用弹性分页注意力 $\to$ 重放后半段静态图”。单张 H100 上 4096 输入、批大小 1 解码实测显示，分段图比即时执行快 6% 至 39%，相比完整图最坏仅慢 2% 至 7%，批大小达 8 以上时差距收窄至 0% 至 2%。

![同步排程加即时执行的发射气泡与异步重叠排程加按桶分段 CUDA 图录制的流水线对比。](fig/piecewise_cuda_graph.svg)

下面这段模拟代码刻画了按词元桶对齐的分段 CUDA 图单步延迟模型，以及在全局令牌预算下“解码优先、剩余预算切块预填充”的核心迭代排程逻辑：

```python
def pad_to_graph_bucket(num_tokens: int) -> int:
    for b in GRAPH_BUCKETS:
        if b >= num_tokens:
            return b
    return num_tokens


def step_latency_ms(active_tokens: int, total_kv_blocks: int, use_cuda_graph: bool = True) -> float:
    if use_cuda_graph:
        padded_tokens = pad_to_graph_bucket(active_tokens)
        host_ms = HOST_PIECEWISE_GRAPH_MS
    else:
        padded_tokens = active_tokens
        host_ms = HOST_EAGER_MS
    return (
        host_ms
        + WEIGHT_READ_MS
        + padded_tokens * COMPUTE_PER_TOKEN_MS
        + total_kv_blocks * KV_READ_PER_BLOCK_MS
    )
```

在每次迭代步内部，调度器先扣减活跃解码序列所需的词元配额与新增物理块，再用剩余的 `budget_left` 对预填充序列做定长切块拼入同一批次：

```python
        budget_left = 10**9 if token_budget is None else max(0, token_budget - len(step_decode))
        step_prefill: List[Tuple[SequenceState, int]] = []
        for s in prefilling:
            if budget_left <= 0 or avail_blocks <= 0:
                break
            rem = len(s.spec.prompt_tokens) - s.prefilled
            tail_free = (BLOCK_TOKENS - len(s.tokens) % BLOCK_TOKENS) % BLOCK_TOKENS
            if len(s.block_table) > 0 and cache.blocks[s.block_table[-1]].ref_count > 1:
                tail_free = 0
            max_new_tokens = tail_free + avail_blocks * BLOCK_TOKENS
            # Reserve 1 extra slot if prefill completes in this step
            usable_for_prompt = max_new_tokens - 1 if max_new_tokens >= rem + 1 else max_new_tokens
            if token_budget is None and usable_for_prompt < rem:
                break
            chunk = rem if token_budget is None else min(rem, budget_left, usable_for_prompt)
            if chunk > 0:
                added = chunk + (1 if s.prefilled + chunk == len(s.spec.prompt_tokens) else 0)
                blks_used = max(0, (added - tail_free + BLOCK_TOKENS - 1) // BLOCK_TOKENS)
                avail_blocks -= blks_used
                step_prefill.append((s, chunk))
                budget_left -= chunk
                if token_budget is None:
                    break
```

## 分页注意力、虚拟块表与写时复制

即便调度器做到了零气泡的连续批处理，倘若底层键值缓存依然沿用传统深度学习框架的连续张量分配方式，单卡并发批大小 $b$ 仍会被严重的显存碎片扼住咽喉。传统框架要求每条序列的键值张量在显存地址空间中保持连续，而每条请求最终会输出多少个词元在准入时无法预知，分配器只能按模型支持的最大序列长度 $T_{\text{max}}$（例如 2048 或 4096 个词元）在请求进入时一次性划出一整块连续显存。

这种静态连续预留同时制造了三类显存浪费：第一类是未来预留（reservation），即请求在后续解码步确实会用到、但在当前时刻尚为空闲的槽位；第二类是内部碎片（internal fragmentation），即请求在远未达到 $T_{\text{max}}$ 时便生成 `<EOS>` 结束，导致尾部那一大段过度分配的槽位在整个生命周期内从未写入过任何数据（例如按 2048 预留 256 MiB，实际输入加输出仅 500 词元，逾七成空间全程空置）；第三类是外部碎片（external fragmentation），即不同序列按不同上限反复分配与释放后，在物理地址空间中留下一批大小参差不齐、谁也装不下的孤立空隙。多项独立系统实测表明，静态连续预留体制下真正存放有效词元状态的键值显存仅占 20% 至 40%，高达 60% 至 80% 的宝贵 HBM 容量被碎片白白吞噬，直接导致可并发批大小缩水至原来的三分之一以下。

熟悉操作系统内核的读者一眼就能认出，这与早期计算机直接操作连续物理内存所遭遇的困境完全同构。vLLM 提出的分页注意力（PagedAttention）[^822-kwon-2023]将操作系统虚拟内存分页机制完整迁移到了应用层的键值显存管理中。引擎在启动时将全部可用键值显存池（如前文算出的 60 GB 池）切分为大小完全相等的物理键值块（physical KV block）。设块大小 $B = 16$ 个词元，在我们的 80 亿参数 GQA 锚定模型上，单个物理块跨越全部 32 层的精确容量为 $16 \times 128\text{ KiB} = 2\text{ MiB}$，60 GiB 显存池整整齐齐地化作 30720 个标准物理块。

每条进入引擎的请求只拥有自己视角下连续编号的逻辑块序列（逻辑块 0、逻辑块 1、逻辑块 2……），同时维护一张专属的块表（block table，对应操作系统的进程页表），记录每个逻辑块号到物理块号的映射以及当前尾块已填入的词元计数。物理块严格遵循“填满上一块才按需申请下一块”的原则动态分配，同一请求相邻两个逻辑块映射到的物理块在 HBM 中完全不必相邻。由于所有物理块尺寸整齐划一，外部碎片直接归零；内部碎片被严格限制在每条序列的最后一个未填满物理块以内，最多浪费 $B - 1 = 15$ 个词元（平均仅浪费约 8 个词元即 1 MiB）。面对数百至数千词元的真实请求，键值显存有效利用率从不足四成一举跃升至 96% 以上，同等显存下可承载的并发解码批大小随之扩大 3 至 5 倍。

![连续静态预留的三类显存碎片与分页注意力逻辑块表按需映射非连续物理块的结构对比。](fig/paged_attention_mapping.svg)

分页注意力之所以在数学与硬件执行上完全等价于连续张量注意力，是因为自注意力对历史位置的加权聚合满足分块结合律：借助第 7 章介绍的在线归一化指数（online softmax）递推公式，注意力核函数只需顺着当前请求的块表指针，每次从 HBM 非连续地址抓取一个 16 词元的物理键值块进片上共享存储，局部更新运行最大值与分母累加和，遍历完块表即可得到精确无损的输出向量。块大小 $B$ 选在 16 或 32 个词元，既保证了每次从 HBM3 发起的合并访存粒度足够宽（每层每头连续读取 $16 \times 128 \times 2\text{ B} = 4\text{ KiB}$），又把尾块内部碎片压在极低水平。

把分页注意力与操作系统虚拟内存对照时，还必须认清两处关键的领域差异：

| 对比维度 | 操作系统虚拟内存 | 推理引擎分页注意力 |
| --- | --- | --- |
| 地址映射对象 | 进程虚拟页映射到物理页帧（如 4 KiB） | 请求逻辑键值块映射到 HBM 物理块（如 16 词元 2 MiB） |
| 物理空间分配时机 | 首次触碰虚拟页触发缺页异常时按需分配 | 前一个键值块 16 槽填满、追加新词元时按需分配 |
| 共享与分叉原语 | 进程 `fork` 共享只读物理页并支持写时复制 | 并行采样与束搜索共享提示词块，尾块分叉写时复制 |
| 容量耗尽淘汰粒度 | 按单个冷物理页淘汰，进程其余页仍可继续运行 | 按整条请求淘汰或抢占，半截历史键值无法独立解码 |
| 被抢占状态恢复手段 | 只能从磁盘交换分区将原页数据完整读回内存 | 既可经总线从主机内存换入，也可丢弃后重算预填充 |

表中最后两行揭示了推理独有的抢占（preemption）权衡。当空闲物理块耗尽需暂停低优请求时，存在换出（swapping）与重算（recomputation）两条路径：换出将受害序列物理块经 PCIe 或芯片间互联拷入主机内存、恢复时拷回，受制于两次总线传输；重算直接丢弃物理块、恢复时将已有词元拼成新提示重跑预填充，受制于一次并行算力，短序列或总线繁忙时重算往往更快。此外，将全量 GQA 与滑动窗口注意力或固定状态大小的门控线性注意力交错堆叠的混合架构，打破了单一块粒度假设；若静态切分两个独立内存池，流量偏移时易导致一池耗尽而另一池半空。现代引擎在同一后备物理池上运行时按层类型动态调节分配粒度（全注意力按词元块、线性状态按序列槽），将混合模型显存浪费率控制在 0% 至 12% 以内。

引入块表间接寻址后，单请求多分支并发生成的显存共享也水到渠成。在并行采样（parallel sampling，同一提示并发生成 $k$ 条续写）与束搜索（beam search）中，$k$ 条分支的提示词键值完全一致。分页管理器为每个物理块维护引用计数 `ref_count`：派生分支时浅拷贝父序列 `block_table` 并将沿途物理块 `ref_count` 加 1，实现零字节拷贝共享。若提示末尾落在未填满的尾块上，分支追加差异化词元时检测到 `ref_count > 1`，便触发写时复制（copy-on-write）：将原尾块引用减 1，新申请一个物理块拷入已有词元后再写入新词元，前面已满的提示块全程共享。

以下代码展示了物理块按需分配、尾块写时复制以及序列分叉的完整实现：

```python
    def append_tokens(self, seq: SequenceState, new_tokens: List[int]) -> None:
        for tok in new_tokens:
            offset = len(seq.tokens) % self.block_size
            if offset == 0:
                seq.block_table.append(self._alloc_raw_block())
            else:
                last_bid = seq.block_table[-1]
                if self.blocks[last_bid].ref_count > 1:
                    self.blocks[last_bid].ref_count -= 1
                    copied_bid = self._alloc_raw_block()
                    self.blocks[copied_bid].tokens = list(self.blocks[last_bid].tokens)
                    seq.block_table[-1] = copied_bid
            cur_blk = self.blocks[seq.block_table[-1]]
            cur_blk.tokens.append(tok)
            seq.tokens.append(tok)
            if self.enable_prefix_cache and len(cur_blk.tokens) == self.block_size:
                blk_idx = len(seq.block_table) - 1
                parent_h = 0 if blk_idx == 0 else (self.blocks[seq.block_table[blk_idx - 1]].block_hash or 0)
                h = self._chain_hash(parent_h, tuple(cur_blk.tokens))
                cur_blk.block_hash = h
                self.hash_to_block[h] = cur_blk.block_id

    def fork_sequence(self, parent: SequenceState, new_spec: RequestSpec) -> SequenceState:
        child = SequenceState(
            spec=new_spec,
            prefilled=parent.prefilled,
            decoded=parent.decoded,
            tokens=list(parent.tokens),
            block_table=list(parent.block_table),
        )
        for bid in child.block_table:
            self.blocks[bid].ref_count += 1
        return child
```

## 基数树前缀缓存、多级卸载与智能体感知调度

写时复制解决了单次请求内部多条采样分支的键值共享，而真实生产流量中更庞大的冗余存在于跨请求与跨轮次之间。企业级应用的系统提示词（system prompt）连同工具函数声明动辄长达三四千个词元，成千上万名用户的每一次提问都顶着完全相同的系统前缀；多轮对话中，用户发起第 $m$ 轮提问时，客户端会将前 $m-1$ 轮的全部问答历史拼在前面重新发来，而前 $m-1$ 轮的键值状态在上一轮结束时明明刚刚在这张卡上算过；文档检索增强生成（retrieval-augmented generation，简称 RAG）针对同一份长报告的连续追问、以及智能体（agent）多步推理中不断追加的工具轨迹，同样呈现出极高的前缀重合度。

前缀缓存（prefix caching）通过延迟回收已完结请求的物理键值块，将键值复用从“请求内”扩展到了“跨请求生命周期”。在基于块表的内容寻址实现（如 vLLM 自动前缀缓存）中，每当一个物理键值块填满 16 个词元，管理器便将“前驱块的链式哈希值 + 当前块 16 个词元编号元组”合并计算出一个唯一的内容链式哈希（chained content hash），登记到全局哈希表中。因为自回归因果注意力下某块内部各层的键值数值严格且唯一地由从句首到该块末尾的完整词元序列决定，链式哈希相等即保证物理键值张量逐位等价。与此同时，SGLang 提出的基数树注意力（RadixAttention）[^822-zheng-2024]将所有驻留词元序列组织成一棵压缩前缀树（radix tree，将单分支词元链合并到一条树边上的紧凑字典树），树节点直接挂载对应的物理键值块指针。

无论采用链式块哈希还是基数树索引，其物理块生命周期管理遵循同一套引用计数与最近最少使用（least recently used，简称 LRU）协同淘汰协议：当一条请求生成结束时，管理器将它持有的各个物理块 `ref_count` 减 1；若某满块的 `ref_count` 归零，管理器并不销毁其数据或抹除哈希索引，而是将该块挂入“可淘汰缓存 LRU 队列”。后续新请求抵达时，准入器在毫秒内完成最长公共前缀匹配，将命中的历史物理块 `ref_count` 重新加 1（若此前为 0 则从 LRU 队列摘除并重新锁定），直接填入新请求的块表并跳过这部分提示词的预填充计算；唯有当真正空闲的物理块耗尽时，分配器才从 LRU 队列头部驱逐最久未被命中的零引用缓存块覆写新数据。

![基数树前缀哈希命中及 LRU 回收与并行采样写时复制尾块分叉的物理块引用计数机制。](fig/cow_and_radix_cache.svg)

下面这段代码完整呈现了新请求准入时的链式哈希前缀锁定，以及请求完结时物理块转入 LRU 待淘汰池的闭环机制：

```python
    def match_and_pin_prefix(self, seq: SequenceState) -> None:
        if not self.enable_prefix_cache:
            return
        prompt = seq.spec.prompt_tokens
        full_blocks = len(prompt) // self.block_size
        parent_h = 0
        for idx in range(full_blocks):
            chunk = prompt[idx * self.block_size : (idx + 1) * self.block_size]
            h = self._chain_hash(parent_h, chunk)
            bid = self.hash_to_block.get(h)
            if bid is None:
                break
            blk = self.blocks[bid]
            if blk.ref_count == 0:
                self.cached_lru.pop(bid, None)
            blk.ref_count += 1
            seq.block_table.append(bid)
            seq.tokens.extend(chunk)
            seq.prefilled += self.block_size
            self.prefix_hit_tokens += self.block_size
            parent_h = h
```

请求生成完毕调用 `free_sequence` 时，满块凭借已登记的 `block_hash` 平滑留驻 `cached_lru` 字典，等待后续请求命中复用或按序淘汰：

```python
    def free_sequence(self, seq: SequenceState) -> None:
        for bid in seq.block_table:
            blk = self.blocks[bid]
            blk.ref_count -= 1
            if blk.ref_count == 0:
                if self.enable_prefix_cache and blk.block_hash is not None:
                    self.cached_lru[bid] = blk.block_hash
                else:
                    blk.tokens = []
                    blk.block_hash = None
                    self.free_ids.append(bid)
        seq.block_table.clear()
```

将前文四项核心机制依次叠加在同一组混合负载（24 条带有 384 词元公共系统提示的并发请求，含参差不齐的输出长度与两条 1792 词元的长文档问答，键值池容量为 640 个 16 词元物理块）上运行离散事件模拟，可以清晰观察到每一层机制单独解决的系统瓶颈与定量收益：

| 演进阶段配置 | 输出吞吐（词元/秒） | 平均 TTFT（ms） | P99 ITL（ms） | 已分配空间有效率 | 前缀复用词元数 |
| --- | --- | --- | --- | --- | --- |
| 1. 静态批处理 + 连续预留 + 即时执行 | 228.5 | 2501.9 | 8.5 | 27.1% | 0 |
| 2. 连续批处理 + 分页注意力 + 即时执行 | 725.7 | 117.3 | 47.7 | 98.7% | 0 |
| 3. 叠加分块预填充（256 预算）+ 分段图 | 951.5 | 136.7 | 11.2 | 98.7% | 0 |
| 4. 叠加链式块哈希 LRU 前缀缓存 | 1149.8 | 23.4 | 11.0 | 97.3% | 8832 |

账本中的四步跃迁环环相扣：从阶段 1 到阶段 2，分页注意力将已分配键值空间的有效词元占比从 27.1% 拉升至 98.7%，配合迭代级连续批处理消除了排队锁步等待，输出吞吐跃升 3.18 倍，平均 TTFT 从 2.5 秒骤降至 117.3 ms，但两条 1792 词元的长提示整段预填充把 P99 词元间延迟推高到了 47.7 ms；阶段 3 引入 256 词元令牌预算切块与按桶分段 CUDA 图后，P99 ITL 回落 4.26 倍至 11.2 ms，同时省去主机发射气泡使吞吐再增 31%；阶段 4 启用前缀哈希缓存后，后续 23 条请求直接命中复用 8832 个系统提示词元，免去重复预填充算力，将平均 TTFT 进一步压缩 5.84 倍至 23.4 ms，总输出吞吐达到静态基线的 5.03 倍。

在工程落地中，使用前缀缓存必须严守两条系统边界。第一，前缀缓存省去的是公共前缀的预填充计算量，主要降低 TTFT 与预填充算力成本（多家商用推理接口据此对缓存命中词元提供低至一两折的阶梯计费），但解码阶段每一步依然要从 HBM 读取完整历史键值，单步 TPOT 并不会因为前缀来自缓存而缩短；同时提示词模板必须保持前缀纯净，倘若开发者在系统提示开头拼入了每秒跳变的当前时间戳，第 0 号块的链式哈希每次都会改变，整条序列的后续块哈希随之全部失效，线上命中率瞬间归零。第二，在多卡多实例集群中，传统轮询或最少连接负载均衡对各实例内部驻留了哪些前缀一无所知，会把同一多轮会话随机打散到不同节点令缓存白建；集群入口必须配套键值缓存感知路由器，综合评估目标实例的前缀重合度与当前排队负载，在“命中缓存省下的预填充时间”与“热门节点排队等待时间”之间求解联合最优。

当单条智能体轨迹跨越数十轮工具调用、或企业活跃前缀攀升至数 TB 时，单卡 60 GB HBM 无法全部容纳，由此催生出四级键值存储与异步卸载体系（如 SGLang HiCache、LMCache、Mooncake 及 NVIDIA Dynamo 键值块管理器）：G1 层为 GPU HBM3 热页，服务活跃批次；G2 层为主机双倍数据率同步动态随机存取内存（Double Data Rate DRAM，简称主机 DRAM）温页，暂存刚结束或工具等待期会话；G3 层为本地非易失性内存主机控制器接口固态硬盘（Non-Volatile Memory Express Solid-State Drive，简称 NVMe SSD）冷页，经 GPU 直连存储（GPUDirect Storage，简称 GDS）绕过主机拷贝直通读写；G4 层为基于远程直接内存访问（Remote Direct Memory Access，简称 RDMA）的跨节点分布式键值池。底层通过统一键值传输库（如 NIXL 或 vLLM `MultiConnector`）向上暴露统一内存段异步传输接口，向下挂载各类互联插件，并严格校验两端的张量排布、量化精度与块大小兼容性。

![四级键值存储层次与智能体外部工具调用空档期的异步换出及提前预取流水线。](fig/tiered_kv_offload.svg)

多级卸载与智能体感知调度（agent-aware scheduling）结合能释放可观收益。智能体调用轨迹由框架脚手架主导，利用历史轨迹构建前缀树剖析模型可较准预测下一步输出长度与延迟敏感度，实现快慢池分级路由。遇到耗时约 30 s 的外部代码沙箱或搜索工具调用时，引擎在工具启动瞬间将数万词元键值异步换出至 G2 主机 DRAM 腾出 HBM，待工具返回前再经直接内存访问（Direct Memory Access，简称 DMA）提前预取回 HBM。只要满足“异步回载耗时低于全量重算预填充耗时”并限制回载突发带宽，即可在近乎零 TTFT 损失下大幅提升 HBM 周转率。

纵观整条推理链路，高性能大模型服务早已超越了单一矩阵乘核函数的局部竞速，演变为算子执行（融合注意力与分段 CUDA 图）、毫秒级异步调度（连续批处理与令牌预算分块预填充）、虚拟分页显存管理（块表映射、写时复制与多级卸载）以及集群缓存感知路由四大子系统的精密咬合。在这些基础机制之上，若要进一步突破单流解码每步只产出一个词元的串行延迟下界，或是支撑十万词元级超长上下文与预填充解码跨机分离部署，则分别需要引入投机解码与跨节点分布式推理架构，这两条脉络将在接下来的两个小节中依次展开。

## 参考来源

| 来源类型 | 课程、论文或技术文献 | 核心采纳机制 |
| --- | --- | --- |
| 高校课程 | UC Berkeley Scalable AI（S2026）Lect 18, 19-2, 20-1, 22 | 两阶段特征、TTFT/ITL 分解、异步排程与分段 CUDA 图、混合分配器、Dynamo 四级存储与 NIXL、智能体感知路由 |
| 高校课程 | UCSD CSE/DSC 291 Deep Learning Systems（2024sp–2026sp） | 键值工作集语义、连续批处理迭代状态、GPU 原生输入准备、Mooncake 与 `MultiConnector` |
| 高校课程 | CMU 15-442 / 15-642 Machine Learning Systems（2025sp–2026sp） | 逐词元线性层与注意力解耦、块表寻址、RadixAttention 与 LRU 淘汰、重叠排程延迟终止判定 |
| 高校课程 | MIT 6.5940 TinyML and Efficient AI Computing（2024fa–2026fa） | GQA 键值字节账、屋顶线实测对比、批处理演进与有效通量权衡 |
| 教材与课程 | 智能计算系统（AICS）第九章及大模型系统软件研讨课 | 张量形状退化、split-K 归约、分页消除碎片、前缀缓存计费效应 |
| 高校课程 | 南京大学操作系统（2026sp）Lect 21 与实验 M6 | `curl` 流式推理全链路、`gpt.c` 朴素自回归与并行归约批次不变性 |
| 高校课程 | UC Berkeley CS162（2024fa）Lect 25；ETH Zürich CompArch（2026fa）Lect 18 | 三类显存碎片量化、分页注意力与操作系统虚拟内存对照、换出与重算权衡 |
| 课程与教程 | FlagOS（课时 10, 44）；Stanford CS149（f26）Lect 20；PULP Deeploy | 内存墙与计算墙、阶段异构能效频率、端侧并行与自回归加速比差异 |
| 学术论文 | Yu et al., *Orca*, OSDI 2022；Kwon et al., *PagedAttention*, SOSP 2023 | 迭代级连续批处理；虚拟分页块表与写时复制 |
| 学术论文 | Agrawal et al., *Sarathi-Serve*, OSDI 2024；Zheng et al., *SGLang*, NeurIPS 2024 | 统一令牌预算与分块预填充；基数树跨请求前缀缓存 |

[^822-orca-2022]: Gyeong-In Yu, Joo Seong Jeong, Geon-Woo Kim, Soojeong Kim, and Byung-Gon Chun, "Orca: A Distributed Serving System for Transformer-Based Generative Models," in *Proceedings of the 16th USENIX Symposium on Operating Systems Design and Implementation (OSDI)*, 2022, pp. 521–538.
[^822-kwon-2023]: Woosuk Kwon, Zhuohan Li, Siyuan Zhuang, Ying Sheng, Lianmin Zheng, Cody Hao Yu, Joseph E. Gonzalez, Hao Zhang, and Ion Stoica, "Efficient Memory Management for Large Language Model Serving with PagedAttention," in *Proceedings of the 29th Symposium on Operating Systems Principles (SOSP)*, 2023, pp. 611–626.
[^822-agrawal-2024]: Amey Agrawal, Nitin Kedia, Ashish Panwar, Jayashree Mohan, Nipun Kwatra, Bhargav S. Gulavani, Alexey Tumanov, and Ramachandran Ramjee, "Taming Throughput-Latency Tradeoff in LLM Inference with Sarathi-Serve," in *Proceedings of the 18th USENIX Symposium on Operating Systems Design and Implementation (OSDI)*, 2024, pp. 117–134.
[^822-zheng-2024]: Lianmin Zheng, Liangsheng Yin, Zhiqiang Xie, Chuyue Sun, Jeff Huang, Cody Hao Yu, Shiyi Cao, Christos Kozyrakis, Ion Stoica, Joseph E. Gonzalez, Clark Barrett, and Ying Sheng, "SGLang: Efficient Execution of Structured Language Model Programs," in *Advances in Neural Information Processing Systems (NeurIPS)*, 2024.
