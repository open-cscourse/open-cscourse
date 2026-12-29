# 推理框架与服务运维

在一张配备 80 GiB HBM3 显存的 H100 加速卡上，单次调用优化良好的底层矩阵乘核函数，可以在几十毫秒内完成一个 8B 参数分组查询注意力（grouped-query attention，简称 GQA）模型的前向计算。一旦将这段单批次推理脚本直接封装进同步阻塞的 Python Web 接口并接入两百路并发多轮对话，线上延迟便会在数秒内全线越界。客户端每轮请求都会携带数千词元的历史上下文涌入网卡，分词与对话模板拼接占用主线程事件循环，长短悬殊的提示词在同一批次内相互拖延，散乱分配的键值缓存（key-value cache，简称 KV 缓存）迅速耗尽显存并触发进程崩溃。从单卡核函数走向可持续承载生产流量的推理系统，核心矛盾已经从单算子浮点吞吐转向网络流式协议、动态显存块调度、跨卡进程协同与集群级状态编排的系统工程。

## 从单卡内核到流式推理服务栈

面向研究评测的离线批量脚本只需读取一组静态提示列表，在吞吐最大化目标下跑完所有词元即可返回；面向真实用户的在线推理服务则必须同时处理高并发连接、增量流式吐字与无状态会话续接。工业界普遍收敛到 OpenAI 兼容的 HTTP 接口规范，客户端固定访问 `/v1/chat/completions`、`/v1/models` 与 `/health` 等标准端点，与底层运行哪套推理引擎或哪款加速芯片彻底解耦。这种协议解耦让上层智能体应用无需修改业务代码即可在不同硬件后端之间平滑迁移。

剖析一次在线流式请求的完整生命周期，能够看清现代推理服务栈的内部骨架。多轮对话的会话状态默认保存在客户端，客户端每一轮都会把包含系统提示、历史问答与当前提问的完整 `messages` 数组重新发送给服务端，这也正是服务端前缀缓存能够在多轮交互中大幅削减重复计算的协议根源。请求体中携带 `"stream": true` 标志后，服务端通过服务器发送事件（server-sent events，简称 SSE）建立单向长连接，每当底层采样出一个新词元，便立即向套接字推送一行以 `data:` 开头的 JSON 增量片段（内容位于 `choices[0].delta.content`），直至生成结束发送 `data: [DONE]`，其余诸如 `top_k` 或思考模式开关等非标准扩展参数则统一通过 `extra_body` 字段透传。用户主观感受到的响应快慢由两个关键指标刻画，客户端发出请求到收到第一个 `data:` 分片的时间差构成首词元延迟（time to first token，简称 TTFT），后续相邻两个词元分片到达的时间间隔构成词元间延迟（inter-token latency，简称 ITL），其请求内均值即单词元生成耗时（time per output token，简称 TPOT）。

![OpenAI 兼容流式推理服务从网关渲染器经集中式调度核心到多卡 SPMD 工作进程的数据与控制路径。](fig/streaming_service_stack.svg)

如上图所示，请求进入服务端后首先穿过协议网关与渲染层。现代引擎将这一层称为渲染器而非单纯的分词器，原因在于它除了把字符串切分为词元 ID，还要渲染复杂的对话模板、解析工具调用结构并对图像或音频输入做张量预处理。在数千路流式连接并发扇出时，每个解码步向各客户端序列化微小的 JSON 分片都会累积出可观的软件开销，主流框架因此纷纷将网关与高频流式分发路径下沉至 Rust 或异步零拷贝进程实现。

穿过渲染层的词元序列随即进入运行在 CPU 上的集中式引擎核心。引擎核心由连续批处理（continuous batching，又称飞行中批处理 in-flight batching）调度器与分页块表分配器共同组成，在每个前向步开始前决定哪些排队请求获准进入当前批次、每条长提示切分多少词元参与分块预填充（chunked prefill），以及为新增词元分配哪些物理 KV 页号。为了避免把庞大的张量通过进程间管道反复拷贝，引擎核心仅将轻量级的步骤控制元数据（请求 ID、位置索引与物理块表偏移）经由共享内存或进程间通信（inter-process communication，简称 IPC）广播给后端工作进程组。

后端 GPU 侧采用单程序多数据（single program, multiple data，简称 SPMD）模型组织多卡执行。在张量并行（tensor parallelism，简称 TP）模式下，同一引擎核心统管多个 GPU 工作进程，每张卡各自持有切分后的模型权重分片与对称布局的分页 KV 显存池，按相同控制指令同步执行算子并在每层内部通过高速互连完成全规约通信；而在数据并行模式下，每个数据并行副本拥有各自独立的引擎核心，由上层协调器按负载分发请求，副本之间无需逐层同步。GPU 0 主工作进程在每步末尾完成概率采样，仅把极小的采样词元 ID 数组回传至引擎核心，经增量反分词后汇入 SSE 网关发回客户端。

要把这套流式服务栈稳定运行在延续前文统一口径的硬件与模型锚点上，即单张 H100 80 GiB 加速卡承载 8B 参数 GQA 模型（32 层、8 个键值头、头维度 128、BF16 精度下每词元 KV 缓存恰好占用 $2 \times 32 \times 8 \times 128 \times 2\text{ B} = 128\text{ KiB}$），工程师必须算清两个核心启动参数的联合账本。第一个参数是显存可用水位比例 `--gpu-memory-utilization`，它划定了引擎可支配的总显存上限；从中扣除固定的 16 GiB BF16 模型权重以及前向激活、通信缓冲与图捕获所需的工作区后，剩余空间全部划归分页 KV 缓存池。比例设得过高会在突发长序列激活峰值时触发显存溢出，设得过低则会压缩可驻留总词元数并限制并发批量。第二个参数是单步最大批处理词元预算 `--max-num-batched-tokens`，它限制了单次前向传播允许打包的预填充词元与解码词元总和。

![H100 80 GiB 显存三分水位账本与单步批词元预算对混合步延迟边界的联合约束。](fig/memory_token_budget.svg)

下面的容量核算函数定量展示了这两个参数如何共同锁定单卡并发容量与混合步延迟上界。

```python
def plan_h100_kv_budget(
    total_hbm_gib: float = 80.0, weight_gib: float = 16.0,
    workspace_gib: float = 6.0, gpu_memory_utilization: float = 0.90,
    kv_kib_per_token: int = 128, block_tokens: int = 16,
    max_num_batched_tokens: int = 2048,
) -> dict[str, float]:
    usable_gib = total_hbm_gib * gpu_memory_utilization
    kv_pool_gib = max(0.0, usable_gib - weight_gib - workspace_gib)
    tokens = int((kv_pool_gib * 1024 * 1024) // kv_kib_per_token)
    step_ms = round((max_num_batched_tokens * 16.0) / 700.0, 2)
    return {"kv_pool_gib": round(kv_pool_gib, 2), "max_kv_tokens": tokens,
            "num_blocks": tokens // block_tokens, "prefill_step_ms": step_ms}
```

代入 0.90 的显存利用率与 6 GiB 工作区预算后，单张 H100 可留出 50.0 GiB 的分页 KV 缓存池，折合 409,600 个驻留词元槽位，即 25,600 个大小为 16 词元的物理页；若业务平均驻留上下文长度为 3200 词元，单卡理论并发上限即被锁定在 128 路会话左右。与此同时，8B 稠密模型每处理一个词元约需 $2 \times 8 \times 10^9 = 16\text{ GFLOPs}$ 浮点运算，按 H100 实际可持续达到的 700 TFLOPS 矩阵吞吐估算，将单步词元预算设为 2048 时，混合了分块预填充与在途解码的单步执行耗时约为 46.81 ms，恰好守在 50 ms 的常见交互式 TPOT 门槛之内；倘若盲目追求预填充吞吐而将单步预算放宽至 8192 词元，单步耗时将拉长至 187.25 ms，同批次搭载的所有在途解码请求都会在这一步出现明显的吐字卡顿。

## 主流大模型推理框架的架构取舍与集群编排

对比过传统视觉或固定形状模型的部署流程后，一个深层架构分歧便浮出水面。在传统深度学习推理中，常见路径是在离线构建阶段把整张计算图交给静态图编译器，经过全局算子融合、静态内存规划与布局搜索后导出单一的固化执行计划；然而当今主流大模型推理引擎 vLLM[^825-kwon-2023]、SGLang[^825-zheng-2024] 与 TensorRT-LLM 均未将离线全图静态编译当作唯一核心，反而把架构重心放在运行时动态分页键值管理、连续批处理调度、分段计算统一设备架构图（CUDA Graph）与专用手工融合核函数之上。

造成这一分野的根源在于在线大模型负载的极端动态性与访存主导特征。在线服务中每隔二三十毫秒推进一个解码步，旧请求随时结束退出，新请求携带任意长度的提示词随时插入，前缀缓存命中情况每步不同，分页 KV 缓存的物理块索引更是在显存池中呈现非连续的动态散列分布。如果强行套用全图静态形状编译，每一次批大小或序列分块长度变化都会触发昂贵的即时重编译停顿；若为规避重编译而按最大上下文长度做静态零填充，又会浪费成倍的矩阵算力与 HBM 带宽。此外，大模型自回归解码的核心瓶颈在于跨页表搬运海量 KV 缓存以及消除主机端调度空泡，这类跨越请求生命周期的动态块分配与淘汰根本无法在离线编译期静态预知。

![传统离线全图静态编译在大模型动态负载下的困境与现代推理引擎运行时主导加局部分段编译的协同边界。](fig/runtime_vs_static_compile.svg)

因此，编译器在现代大模型推理栈中退居“局部分段协作者”的位置，与动态运行时形成清晰的双层分工。动态运行时核心全面接管连续批处理步进组批与分页块表即时映射；算子执行层则采取精确的分治策略，将计算密集或页表访存极其敏感的核心算子（如不规则序列分页注意力、混合专家矩阵乘）直接委托给 FlashInfer、DeepGEMM 等硬件级手工优化核函数库，同时利用 `torch.compile` 等图层编译器对算术强度极低、纯受带宽限制的逐元素算子链（如均方根归一化 RMSNorm、旋转位置编码 RoPE、FP8 量化与反量化）实施自动局部融合。以 DeepSeek-V3 等复杂架构为例，原本散落在各并行分支上的索引、归一化、位置编码与缓存量化更新小算子经局部编译合并为五个紧凑的融合核函数，消除了大量中间全局显存读写，而核心多头潜在注意力与专家矩阵乘依然交由专用库执行。在此基础上，运行时仅针对注意力之外或按若干离散批大小分桶（如批大小 1、2、4、8 直至 256）分段录制 CUDA Graph，在保持页表动态寻址灵活性的前提下剥离了 CPU 逐个发射核函数的微秒级开销。

在这一共同基石之上，vLLM、SGLang 与 TensorRT-LLM 围绕各自的优先目标演化出鲜明的架构侧重。

![vLLM、SGLang 与 TensorRT-LLM 在键值调度、核函数解码与生产硬件边界上的架构侧重对比。](fig/engine_architecture_comparison.svg)

vLLM 的核心工程哲学是构建硬件无关的干净调度内核与最广泛的模型生态。它以基于内容哈希的分页块池管理前缀复用，并通过零开销异步调度把下一解码步的 CPU 元数据准备工作隐藏在当前 GPU 计算步背后；为了防止投机解码等高级特性把接受词元数同步回 CPU 而打断异步流水线，vLLM 用自定义 Triton 核函数将输入准备逻辑整体搬上 GPU，使多特性得以无损叠加。面对 $N$ 个上游模型框架与 $M$ 款异构加速芯片之间 $N \times M$ 的碎片化适配难题，vLLM 演进出基于 Python 入口点的树外（out-of-tree）硬件插件机制。以开源跨芯片软件栈 FlagOS 的 `vllm-plugin-FL` 为例，上游 API、连续批处理调度器与分页管理器原封不动，插件侧仅通过 `FLPlatform` 引导覆写底层工作进程、通信器（接入统一通信库 FlagCX）与算子注册表 `OpManager`，从而把适配复杂度收敛至 $N + M$。在算子分发上，`OpManager` 结合跨平台 Triton 通用算子库 FlagGems、芯片厂商原生库与精度参考库，依据端到端模型时间线剖析而非孤立单算子微基准自动择优；例如在 Qwen3-Next 剖析中，混合专家路由前的对齐记账算子 `moe_align_block_size` 在通用实现下拆成四段核函数并占去端到端耗时的 21.7%，自动调优将其切换至专用原生实现后占比降至 2.5%，带动全模型端到端吞吐提升 3% 至 4.6%。在新芯片适配早期，工程上常配合算子回退名单、下调静态显存水位（如在多卡 NPU 上把静态显存占比从 0.9 调至 0.7 以容纳更大的通信缓冲）以及 `--enforce-eager` 开关保障功能跑通，并以全模型输出分布相对于参考实现的库尔巴克-莱布勒散度（Kullback-Leibler divergence，简称 KL 散度）小于 0.01 作为严苛的精度验收门禁。

SGLang 则深度聚焦于复杂智能体多轮工作流、前沿大规模混合专家模型与高速结构化输出。它提出基数树注意力（RadixAttention），不再把 KV 缓存视作用完即弃的请求私有缓冲，而是用一棵动态基数树统一维护所有历史与在途请求的词元前缀映射，结合最近最少使用（least recently used，简称 LRU）策略自底向上淘汰冷分支，并配套分层缓存系统 HiCache 将溢出块平滑卸载至主机内存与本地磁盘，天然契合树状思维搜索与反复携带长工具轨迹的智能体流量。在受约束生成场景下，SGLang 将 JSON 模式或正则表达式离线编译为压缩有限状态机（compressed finite-state machine，简称压缩 FSM），一旦状态机路径上出现唯一确定的多词元固定语法片段（如字段名与括号引号序列），解码器无需逐步采样验证即可单步跳转直出多个词元。此外，SGLang 将预填充与解码分离（prefill-decode disaggregation，简称 PD 分离）作为一等内置服务模式，栈内自带阶段感知网关，换取极致前沿性能的同时也带来了比单体引擎更宽的组件监控面。

TensorRT-LLM 代表了深耕单一硬件平台峰值性能的工程路线。需要区分的是，通用推理编译器 TensorRT 接收静态图导出 `.plan` 引擎，而 TensorRT-LLM 是专为大模型构建的完整运行时栈；它在经历早期纯离线构建范式后，于 1.0 版本全面转向以 PyTorch 为默认后端的架构与 `AutoDeploy` 自动图转换流水线，大幅缩短了新模型发布到上线优化的距离。凭借对 Hopper 架构 FP8 与 Blackwell 架构 NVFP4 低精度核函数以及默认开启的重叠调度器的深度打磨，TensorRT-LLM 在同代 NVIDIA 硬件上往往握有最高的算子峰值上限。它给生产工程界留下的深刻经验在于“特性组合远比孤立特性困难”，为此官方专门维护了其他框架少有的特性组合支持矩阵。一个典型冲突发生在引导解码、投机解码与完整 CUDA Graph 三者同开的场景。引导解码要求在每步采样前依据语法状态生成词元掩码，投机解码则由草稿模型一次提议多个词元并由目标模型并行验证；两者叠加后，草稿提议每前进一步、验证拒绝每回退一步，草稿侧与目标侧的两套语法状态机都必须精确同步前进或回滚以维持接受率与输出合法性。更棘手的是，CPU 上的语法推进与掩码构造若按常规方式在采样前做主机与设备同步，会直接违反完整 CUDA Graph 内部禁止包含主机同步操作的约束。工程团队最终将 CPU 语法计算封装为专用流上的 CUDA 回调（callback）一并捕获进计算图重放，过程中不得不逐一排解主机内存与异步回调之间的数据竞争，以及 Python 全局解释器锁与 CUDA 运行时互斥锁交叉等待引发的死锁。这一案例清晰揭示了孤立微基准收益无法直接相乘的工程现实。

当推理规模从单机八卡扩展到多机几十卡的推理集群时，单实例引擎之上的分布式控制面便成为决定集群效率的关键。位于服务层的 NVIDIA Dynamo[^825-dynamo-2025] 本身并不执行矩阵运算，而是向下统管 vLLM、SGLang 或 TensorRT-LLM 实例，围绕“绝不重算可复用键值、随实时负载弹性伸缩、组件故障无感容错”三条原则构建集群级编排。

![集群级 NVIDIA Dynamo 全局键值感知路由、弹性预填充解码池与 KVBM 四级存储协同架构。](fig/dynamo_cluster_orchestration.svg)

如上图所示，Dynamo 通过四根核心支柱把分散的引擎实例组织成有机整体。底层的键值块管理器（KV Block Manager，简称 KVBM）在接口层显式划分出 G1（GPU HBM 显存）、G2（主机内存）、G3（本地高速固态盘）与 G4（远端外部存储）四级存储层次，底层依托低延迟传输库 NIXL 通过远程直接内存访问（remote direct memory access，简称 RDMA）异步搬运键值块，并将块的创建与淘汰以事件流形式实时广播到控制面。值得注意的一条实验法则是，在拥有数太字节 HBM 的超大规模卡池中若活跃上下文远未触及显存上限，开启多级卸载几乎测不出正向收益；分层缓存只有在真实键值容量承压、能够通过复用历史键值省去预填充重算并将省下的 GPU 划归解码池时才能释放显著价值。

上层的全局智能路由器订阅键值事件流重建全集群缓存视图，对入站请求按最长前缀亲和与负载均衡联合打分后精准投递；资源规划器则根据实时流量形状动态调配预填充池与解码池的实例配比，并通过基于租约（lease）的工作进程注册表实现故障节点过期自动摘除。在采用真实多轮会话数据集 Mooncake 轨迹承载 Qwen3-32B（共 16 张 GPU）的公开递进对照实验中，从 8 副本 TP2 的轮询聚合基线出发，仅将路由策略改为键值感知路由即可显著压低首词元延迟；进一步切换为 8 个 TP1 预填充实例配 1 个 TP8 解码实例（关闭解码侧冗余的本地前缀树，挂载独立的模型卷与持久化编译缓存卷加速重启）后，预填充的高算力并行需求与解码的跨八卡高聚合带宽需求各得其所，叠加键值路由使集群整体有效吞吐提升约 32%。

当服务从纯文本扩展到视觉语言等多模态输入时，前缀缓存还会遭遇一个隐蔽的哈希碰撞陷阱。主流视觉语言模型经过视觉编码器提取图像特征后，在词元序列中往往填充一串固定 ID（例如 1000）的图像占位词元。若路由器和引擎依然仅按词元 ID 序列做前缀匹配，两张截然不同的图片配上相同提问“请解出图中的几何题”，就会生成完全相同的词元 ID 前缀并错误命中彼此的 KV 缓存块，导致张冠李戴的严重事故。生产多模态服务栈必须把多模态原始内容的摘要哈希一并纳入查找键，将查询接口升级为 `lookup(tokens, mm_hash)` 并在缓存事件流中同步广播该哈希；对于重负载多模态或扩散生成流水线，还可进一步演进为编码、预填充与解码（E/P/D）三段分离，利用嵌入缓存与键值缓存两级跳算消除异构阶段的资源争用。

## 端侧单用户内存墙与低比特推理部署

将大模型从数据中心机柜迁移到个人笔记本电脑、智能手机或嵌入式开发板，系统面临的物理约束会发生根本逆转。端侧设备只服务面前的单一用户，并发请求批量恒定为 1，云端依靠连续批处理把数十路解码拼成矩阵乘来摊薄权重读取开销的手段彻底失效。在批量为 1 的自回归解码阶段，模型每生成一个词元都必须把全部参数从内存中完整流式读取一遍并与单个激活向量相乘，核心算子退化为通用矩阵向量乘（general matrix-vector multiplication，简称 GEMV），算术强度跌至约 $1\text{ FLOP/B}$，生成速率纯粹受制于端侧统一内存带宽。这种访存制约在低功耗微控制器上表现得尤为极端，实测表明片上神经网络加速器在以通用矩阵乘（general matrix multiplication，简称 GEMM）为主的并行预填充阶段可带来约 1.23 倍加速，而在自回归解码阶段仅剩 1.04 倍收益；唯有拓宽近存流式带宽，或者将层权重切分驻留在多颗芯片的片上静态随机存取存储器中彻底免除片外访存，才能获得超线性的解码加速。

![端侧单用户批量为 1 硬约束下 BF16 半精度与 4 比特分组量化跨越统一内存带宽墙的定量对比。](fig/edge_quantization_bandwidth.svg)

我们可以在一台配备 100 GB/s 统一内存带宽的轻薄笔记本上为 8B 模型算一笔直观的物理账。若保持 BF16 半精度格式，仅模型权重就高达 16 GB，在 8 GB 或 16 GB 内存的主流消费级终端上连操作系统留存空间都无法满足，直接触发内存溢出或灾难性的磁盘交换；即便在 32 GB 内存机型上勉强常驻，每生成一个词元横跨总线搬运 16 GB 权重至少需要 $16\text{ GB} / 100\text{ GB/s} = 160\text{ ms}$，理论极限速率仅为 6.2 词元/秒，远低于人类流畅阅读所需的每秒 15 至 20 词元。反之，若采用 4 比特分组权重量化，每组参数共享少量缩放因子与零点元数据，8B 模型的总权重体积即从 16 GB 压缩至约 4.5 GB，不仅能轻松装入移动端与笔记本内存，单步理论访存耗时更骤降至 $4.5\text{ GB} / 100\text{ GB/s} = 45\text{ ms}$，对应 22.2 词元/秒的流畅交互速率。在更为紧凑的 RISC-V 架构 SpacemiT K3 开发板上部署 Qwen3-0.6B 的 4 比特量化模型时，实测提示处理可达 53.8 词元/秒、自回归生成达 26.9 词元/秒，足以在数瓦功耗预算内支撑本地离线助手。

围绕端侧低比特部署，开源与学术界形成了三条各具代表性的技术路线。第一条路线是作为本地推理事实标准的 llama.cpp 与底层张量库 ggml。它将模型权重与分词元数据统一打包进单文件 GGUF 格式，支持丰富的分组量化档位，运行时由后端调度器按算子支持度将计算图自动切分到 CPU 与集成 GPU 或 NPU 上，既提供命令行交互工具 `llama-cli`，也内置了暴露 `/v1/chat/completions` 接口的轻量级服务进程 `llama-server`。为了降低异构端侧芯片接入成本，类似 `ggml-flagos` 的统一插件架构将厂商适配契约收敛为涵盖设备初始化、内存拷贝、流同步与核函数启动的 17 个标准 C 语言函数接口，允许硬件厂商以独立二进制核函数包形式交付，并在 KL 散度小于 0.01 的门禁下逐个算子逼近原生后端性能（如在 AMD 890M 集成显卡上运行 4B 量化模型达到 45.3 ms/词元，逼近原生路径的 41.2 ms/词元）。

第二条路线是以麻省理工学院 TinyChat 与激活感知权重量化（activation-aware weight quantization，简称 AWQ）[^825-lin-2024]为代表的算法与核函数协同设计。AWQ 观察到权重矩阵中约 1% 对应大幅值激活特征的显著通道对量化误差极其敏感，通过在离线阶段按激活幅值对这些显著通道做等价放大缩放，无需混合精度分支即可保住 4 比特权重与 16 比特激活（W4A16）的模型精度。TinyChat 进而消除了运行期解包 4 比特权重的指令瓶颈，它在离线打包阶段预先按照目标处理器的单指令多数据（single instruction, multiple data，简称 SIMD）寄存器位宽交错重排半字节权重顺序，使得在 128 位 ARM NEON 等向量单元上仅需三条按位与和移位逻辑指令即可并行解包整组权重（单此一项即带来约 1.2 倍提速），并把反量化操作与矩阵向量乘、双矩阵乘与归一化指数函数整体融合在寄存器内完成，杜绝了中间全精度张量写回主存，相较常规半精度基线取得三倍以上的端到端加速。

第三条路线是以 MLC-LLM 为代表的跨平台编译生成架构。面对桌面操作系统、iOS 与 Android 手机、国产百元级单板机、掌机 Vulkan 后端乃至纯浏览器内 WebGPU（如 WebLLM）的极端平台碎片化，MLC-LLM 主张由机器学习编译器统一吸收底层差异，通过动态形状符号规划、算子融合与平台感知代码生成，将同一份低比特模型编译为各端原生着色器或机器码，搭配极简通用运行时与几乎零开销的内置结构化解码器，实现了跨终端形态的一致交付。

## 双重延迟约束下的容量规划与服务运维

推理服务正式上线投产后，运维团队面临的首要陷阱是用离线饱和吞吐代替线上真实服务能力。在离线压测中，客户端一次性塞满请求队列且不设超时门槛，调度器可以把批次拼到最大以换取亮眼的每秒总生成词元数；然而在线交互场景同时受到首词元延迟与单词元生成耗时两项服务等级目标（service level objective，简称 SLO，例如要求 TTFT 不超过 500 ms 且单请求 p99 TPOT 不超过 50 ms）的刚性约束。业界权威基准 MLPerf Inference[^825-reddi-2020] 专门将带延迟约束的 Server 赛道与纯拼吞吐的 Offline 赛道分开计分，同一系统在前者下的达标吞吐往往只有后者的 0.55 至 0.80 倍。衡量线上推理集群真实容量的核心标尺应当是有效吞吐（goodput），即单位时间内同时满足 TTFT 与 TPOT 双重 SLO 门槛的完成请求数。

![双重 SLO 约束下到达率越过拐点后的有效吞吐塌陷曲线以及解码期基于键值水位的扩缩容修正。](fig/goodput_kv_autoscaling.svg)

下面的评测器代码清晰区分了裸请求吞吐、裸词元吞吐与双重 SLO 约束下的有效吞吐。

```python
@dataclass
class RequestTrace:
    prompt_tokens: int
    output_tokens: int
    ttft_ms: float
    tpot_p99_ms: float


def evaluate_goodput(
    traces: list[RequestTrace], window_sec: float,
    ttft_slo_ms: float = 500.0, tpot_slo_ms: float = 50.0,
) -> dict[str, float]:
    out_toks = sum(r.output_tokens for r in traces)
    ok = [r for r in traces if r.ttft_ms <= ttft_slo_ms and r.tpot_p99_ms <= tpot_slo_ms]
    return {"bare_rps": round(len(traces) / window_sec, 2),
            "bare_tok_s": round(out_toks / window_sec, 1),
            "goodput_rps": round(len(ok) / window_sec, 2),
            "slo_attainment": round(len(ok) / max(1, len(traces)), 3)}
```

将这套评测逻辑作用于前文 H100 80 GiB 承载 8B GQA 模型（平均 2048 提示词元、256 输出词元）的稳态负载扫描时，系统会展现出极具迷惑性的性能悬崖。当请求到达率从每秒 8 路攀升至 13.0 路的最优工作拐点时，有效吞吐同步增长至 13.0 请求/秒，达标率保持 100%；一旦到达率继续推高至 15.5 路，排队等待时间与混合步耗时双双越过阈值，此时监控面板上的裸生成速率反而爬升至 3558.4 词元/秒（裸完成率 13.9 请求/秒），有效吞吐却腰斩至 5.6 请求/秒；当到达率增至 18.0 路时，裸吞吐依旧维持在 3558.4 词元/秒的高位，但几乎所有请求的首字等待或吐字间隔均已违约，有效吞吐彻底跌零。要想在线前准确测出这一拐点，基准评测必须严守四项铁律，包括回放带有真实前缀复用分布的会话轨迹（而非无复用的均匀随机乱码）、同时覆盖热缓存与冷未命中工况、借助自动化超参搜索工具（如 FlagScale 针对并行度、块大小与批词元上限做联合调优，不同配置在服务端可拉开 3 倍吞吐差距，在异构端侧芯片上差距更大）寻优，以及务必按线上拟开启的确切特性组合（量化、引导解码、投机解码与分离式路由全部同开）做最终验收。

紧随评测之后的第二个生产运维盲区，是照搬传统微服务或训练集群的习惯，用 GPU 算力利用率（如 Tensor Core 浮点利用率）驱动自动扩缩容。在长上下文高并发解码场景下，这种做法会导致严重的扩容漏报。我们仍以单张 H100 80 GiB 上并发解码 128 路长度为 3072 词元的会话为例核算硬件状态，此时驻留总词元数高达 $128 \times 3072 = 393,216$，已经占去 409,600 词元 KV 池容量的 96.0%；每一个解码步都必须从 HBM3 读取 16 GB 权重外加约 51.5 GB 活跃 KV 缓存，合计 67.5 GB 显存流量，在 2.8 TB/s 实效带宽下耗时约 24.1 ms，而这一步实际完成的线性层与注意力浮点运算仅约 2.07 TFLOPs，折算出的持续算力约为 86 TFLOPS，仅占 H100 峰值 989 TFLOPS 算力的 8.7%。传统监控看到不足 10% 的算力占用便误判机器空闲而拒绝扩容，殊不知显存带宽早已饱和且 KV 缓存池正处于触发抢占换出与尾延迟恶化的临界边缘。

因此，生产推理集群的容量规划与弹性扩缩控制器必须直接锚定分页 KV 缓存水位与准入队列中的待预填充词元深度，如下列控制逻辑所示。

```python
def decide_autoscaling(
    current_replicas: int, sm_compute_util: float,
    kv_cache_usage: float, queued_prefill_tokens: int,
    max_batched_tokens: int = 2048,
) -> tuple[int, str]:
    naive = current_replicas + (1 if sm_compute_util > 0.75 else 0)
    queue_steps = queued_prefill_tokens / max_batched_tokens
    if kv_cache_usage >= 0.82 or queue_steps >= 3.0:
        return current_replicas + 1, f"scale_out(naive={naive})"
    if kv_cache_usage <= 0.35 and queue_steps < 0.5 and current_replicas > 1:
        return current_replicas - 1, f"scale_in(naive={naive})"
    return current_replicas, f"steady(naive={naive})"
```

当活跃 KV 水位越过 82% 警戒线，或者排队等待预填充的积压词元数超过 3 个单步词元预算时，控制器无视低迷的算力百分比立即触发水平扩容，在发生缓存抢占颠簸前接住增量流量。为了防止新扩容实例因漫长的磁盘权重读取与即时图编译错过流量洪峰，现代推理运维普遍将模型编译缓存（CUDA Graph 追踪与核函数调优产物）挂载于独立持久卷，并引入诸如 Model Express 的快速张量流式加载与进程解耦显存权重服务，通过点对点高速网络直接从存活节点流式复制权重张量，配合词元级请求无损迁移将冷启动与故障恢复压缩至秒级。在日常值班排障中，中位数延迟正常而 p99 尾延迟劣化通常指向调度与系统层干扰而非底层核函数退化，运维人员可依据下表按症状快速收敛排查半径。

| 线上可观测异常症状 | 首要怀疑的系统层瓶颈 | 优先核查的监控指标与处置动作 |
|---|---|---|
| TTFT 显著升高，但解码期 ITL 保持平稳 | 预填充排队积压、前端渲染阻塞或前缀未命中 | 核查准入队列等待时长、提示词长度分布漂移及前缀命中率，评估扩容预填充池 |
| ITL 中位数健康，但 p99 尾延迟剧烈抖动 | 长提示未分块抢占解码步、集合通信或主机回调卡顿 | 检查 `--max-num-batched-tokens` 是否过大，排查跨卡通信尖峰与主机侧语法掩码同步 |
| 显存频繁告警或实际并发度远低于预期 | KV 池预算受挤压、上下文上限虚高或内存碎片 | 核查活跃驻留词元水位、工作区预留及 `--max-model-len` 配置，按需开启分层卸载 |
| 开启 PD 分离或投机解码后有效吞吐反而下降 | 跨节点 KV 传输带宽受限、亲和路由失效或草稿接受率过低 | 测量 NIXL/RDMA 实际传输耗时、核对键值感知路由配置及线上真实流量的投机接受率 |

从单张加速卡上的分页显存块与分段编译协同，到跨机集群的键值感知路由与预填充解码弹性池，再到端侧单用户内存墙突破与双重 SLO 有效吞吐闭环，现代推理系统已演进为横跨编译运行时、分布式网络与控制面编排的精密基础设施。支撑这套高吞吐推理底座上一切智能体与推理模型持续进化的源头，正是下一节即将展开的大规模后训练、强化学习与训练推理混合协同系统。

[^825-kwon-2023]: Woosuk Kwon, Zhuohan Li, Siyuan Zhuang, Ying Sheng, Lianmin Zheng, Cody Hao Yu, Joseph E. Gonzalez, Hao Zhang, Ion Stoica. Efficient Memory Management for Large Language Model Serving with PagedAttention. *Proceedings of the 29th Symposium on Operating Systems Principles (SOSP)*, 2023.
[^825-zheng-2024]: Lianmin Zheng, Liangsheng Yin, Zhiqiang Xie, Chuyue Sun, Jeff Huang, Cody Hao Yu, Shiyi Cao, Christos Kozyrakis, Ion Stoica, Joseph E. Gonzalez, Clark Barrett, Ying Sheng. SGLang: Efficient Execution of Structured Language Model Programs. *Advances in Neural Information Processing Systems (NeurIPS)*, 2024.
[^825-dynamo-2025]: NVIDIA Corporation. NVIDIA Dynamo: A Datacenter Scale Distributed Inference Serving Framework, Technical Documentation and Architecture Whitepaper, 2025.
[^825-lin-2024]: Ji Lin, Jiaming Tang, Haotian Tang, Shang Yang, Wei-Ming Chen, Wei-Chen Wang, Guangxuan Xiao, Xingyu Dang, Chuang Gan, Song Han. AWQ: Activation-Aware Weight Quantization for On-Device LLM Compression and Acceleration. *Proceedings of Machine Learning and Systems (MLSys)*, 2024.
[^825-reddi-2020]: Vijay Janapa Reddi et al. MLPerf Inference Benchmark. *Proceedings of the 47th Annual International Symposium on Computer Architecture (ISCA)*, 2020.

## 参考来源

| 来源类别 | 课程、文献或技术手册名称 | 核心对应内容 |
|---|---|---|
| 高校课程 | UC Berkeley, Scalable AI: Bridging Theory, Understanding, and Practice (Spring 2026), Lectures 18–20 | 高性能推理框架概览、TensorRT-LLM 特性组合案例、NVIDIA Dynamo 分布式架构与 vLLM 引擎演进 |
| 高校课程 | UC San Diego, CSE 291A / DSC 291 Data Systems for Machine Learning (2025 Winter & 2026 Spring) | vLLM 零开销调度与模块化工程实践、MLC-LLM 跨平台编译部署栈 |
| 高校课程 | MIT 6.5940 TinyML and Efficient AI Computing (2026 Fall), Lecture 13 & Lab 5 | AWQ 激活感知权重量化、TinyChat SIMD 寄存器权重重排与端侧核函数融合 |
| 开源课程与实践 | 智源研究院 FlagOS 公开课程与最佳实践（课时 44、FlagOS 推理框架、FlagScale 与 FlagRelease 实验手册） | 树外硬件插件 `vllm-plugin-FL`、算子端到端自动调优、多芯片部署流水线与 K3 开发板 `llama.cpp` 实验 |
| 高校与科研实验 | 中国科学院计算技术研究所《智能计算系统》自定义开发实验课件；PULP Platform DATE 2025 报告 | 寒武纪 MLU 平台 vLLM 迁移适配；低功耗微控制器片上内存划分与最小片外流量推理 |
| 学术论文 | Kwon et al. (SOSP 2023); Zheng et al. (NeurIPS 2024); Lin et al. (MLSys 2024); Reddi et al. (ISCA 2020) | PagedAttention 分页机制、RadixAttention 与压缩有限状态机、端侧 W4A16 量化及 MLPerf 双赛道评测 |
