# 图级中间表示、图捕获与图改写

将宿主语言编写的即时动态深度学习模型送入编译器优化流水线时，系统面临的第一道门槛是如何跨越动态解释执行与静态整图分析之间的语义鸿沟。真实生产环境中的模型代码混杂着 Python 解释器的可变对象状态、第三方 C 语言扩展调用、依赖张量实时元素数值的条件分支，以及原地修改缓冲区的视图别名操作。承接 7.2.3 剖析的命令式立即执行与声明式整图执行张力，以及 7.3.1 确立的多层下降架构，AI 编译器在最顶端的图级中间表示（graph-level intermediate representation，简称图级 IR，指以高维张量算子为节点、以张量数据依赖为有向边的顶层程序抽象）上，必须依次跨越三道工程关卡。编译器前端首先要在不破坏数据相关控制流与原地别名副作用语义的前提下，从动态宿主程序中稳健提取有向无环计算图，并抑制大语言模型变长序列引发的重复编译开销；接着要设计携带精确符号形状、元素数据类型与算子布局契约的纯函数式数据流图及非破坏式改写接口；最后还要在算子组合呈指数级膨胀的等价代数空间中，协同确定性优化遍（pass，指对中间表示执行一次完整遍历分析或等价结构变换的模块化编译阶段）与自动搜索式图超优化，避免贪心局部重写落入次优陷阱，将原始模型重塑为可高效映射至底层设备核函数（kernel，指发射到图形处理器或专用 AI 加速器上并行执行的设备端程序）的规整拓扑。

## 字节码级图捕获、图断裂与符号形状守卫

早期深度学习框架尝试过两类朴素整图提取路线，但在复杂动态模型上均频频受阻。第一类是源码级静态子集解析（如早期 TorchScript 脚本模式），前端直接解析 Python 抽象语法树并翻译为脱离宿主解释器的静态类型中间语言。由于 Python 允许运行期动态增删属性、反射绑定方法并传递任意闭包，静态子集解析器只能覆盖极小一部分宿主语法，只要辅助函数中出现一处未受支持的容器操作或外部扩展调用，整图编译就会报错中止。第二类是单次具体输入追踪（如 `torch.jit.trace`），它用一组真实张量试运行一遍前向函数，把沿途分派的底层张量算子按发生顺序录制成一条无分支线性图。具体追踪虽绕开了宿主语法障碍，却会把试跑当次输入碰巧走过的条件分支与循环展开次数硬编码固化；后续推理一旦遇到触发另一条分支或不同循环次数的输入，复用该追踪图就会静默产出错误数值。

为了同时满足兼容任意合法 Python 代码与严守动态控制流语义两项硬约束，现代编译器前端转而采取在解释器栈帧边界按需拦截、遇阻即分段回退的字节码捕获策略。PyTorch 2 编译入口 `torch.compile` 及其前端 TorchDynamo 确立了这一架构[^732-pytorch2-asplos]。利用 CPython 开放的帧求值钩子（PEP 523 接口），TorchDynamo 在目标函数即将解释执行字节码前接管栈帧，在 CPU 主机上对 Python 字节码执行符号化抽象求值。前端维护虚拟操作数栈与局部变量表，将输入张量封装为仅携带形状、精度、设备与步长元数据的轻量符号代理对象，在模拟步进 `LOAD_FAST`、`CALL_FUNCTION` 等指令时将纯张量运算依次登记成图，全程无需分配加速器显存或启动设备核函数。

[^732-pytorch2-asplos]: `torch.compile` 与 TorchDynamo、AOTAutograd、TorchInductor 组成的编译栈由 Jason Ansel 等人于 2024 年在 ASPLOS 论文《PyTorch 2, Faster Machine Learning Through Dynamic Python Bytecode Transformation and Graph Compilation》中发表，确立了字节码重写、图断裂分段编译、函数化与符号形状守卫协同的动态语言编译架构。

字节码符号求值兼容复杂宿主程序的核心安全阀，是图断裂（graph break，指捕获途中遇到无法纳入纯张量图的操作时主动截断当前子图并切回宿主解释器的分段机制）与续接函数（continuation function，指为断裂点之后剩余字节码自动合成的恢复捕获入口函数）。模拟执行途中一旦遇到外部 C 扩展输入输出调用、全局非张量复杂状态修改，或是必须读取设备张量实时元素值才能决定走向的数据依赖跳转，TorchDynamo 立即触发图断裂并分三步接力执行。第一步将断裂前积累的纯张量运算打包为前缀子图 $G_1$ 送交后端编译，并在改写字节码中先调用 $G_1$ 算出当时虚拟栈上的真实中间张量；第二步将控制权交还原生 CPython 解释器，在真实张量与宿主对象上准确执行那条不支持的操作或值判断；第三步立即跳入预先合成的续接函数重新挂载捕获钩子，将后半程张量运算继续捕获编译为后继子图 $G_2$。

每次子图捕获还会成对生成一组运行期守卫（runtime guard，指编译期提取并在后续每次调用入口快速核验输入元数据与控制流前提是否仍成立的前置布尔校验集合）。凡在抽象求值期影响过图拓扑或算子分派的前提假设，包括设备编号、元素精度 BF16、全局自动求导开关状态、分支读取的宿主配置整数以及张量维度步长关系，均被编译为紧凑的 C++ 校验函数。后续调用进入该栈帧时，CPU 主机仅耗费数微秒核验守卫；全部通过即跳过解释器与编译前端直调缓存核函数，一旦某项失配则针对新条件重新捕获并增补缓存。字节码捕获、图断裂续接与运行期守卫的协同流程如下图所示。

![字节码级符号抽象求值在不支持操作处触发图断裂与续接编译，并在后续调用时通过微秒级运行期守卫直接复用缓存核函数。](fig/bytecode_capture_break.svg){width=92%}

运行期守卫对张量维度的约束方式直接决定了动态推理负载下的编译开销。固定分辨率视觉推理的输入恒为 $32 \times 3 \times 224 \times 224$，采用静态形状特化（static shape specialization，指把具体整数维度作为编译期字面常量固化进机器码并生成等式守卫的策略）即可稳定命中缓存。然而在大语言模型服务与强化学习后训练中，预填充提示词的词元（token）序列长度从数十跨越至数万，自回归解码每步键值缓存有效长度递增 1，连续批处理拼装的活跃批次大小也随流量实时波动。若继续使用静态形状特化，长度 517 编译出的产物在下一轮遇到长度 518 时立刻守卫失配，短短数百次变长请求就会触发数百次耗时数秒的重编译，引发重编译风暴（recompilation storm），主机编译耗时远超设备端收益，大量重复尺寸的二进制核函数还会耗尽代码缓存与显存池。

抑制重编译风暴的根本机制是符号形状（symbolic shapes，指将可变维度抽象为带代数范围约束的符号整数变量并在全图做符号维度代数推导的机制）。开启符号形状后，序列长度被提升为符号变量 $s_0$；输入隐状态形状记为 $(B, s_0, 4096)$ 时，下游多头拆分后的张量形状由代数引擎自动推导为 $(B, 32, s_0, 128)$，缓冲区字节偏移与核函数网格尺寸也一并编译为关于 $B$ 与 $s_0$ 的算术表达式，留待运行期启动核函数前代入当次真实整数求值。在生成符号维度守卫时，编译器会将 $s_0 = 0$（空张量）、$s_0 = 1$ 与 $s_0 \ge 2$ 明确拆开，对常规变长路径生成不等式守卫 $s_0 \ge 2$。单独剥离长度 1 的原因源于 7.2.1 介绍的张量广播（broadcasting）语义，长度为 1 的轴步长常设为 0 并具备自动复制扩张行为，而长度大于或等于 2 的轴遵循正步长连续访问；收紧为 $s_0 \ge 2$ 既能在通用动态图中安全剔除隐式广播分支，又能让 2 至数万的所有变长序列共享同一份编译产物。

工程部署中，符号形状常进一步与分桶填充特化（shape bucketing，指预先设定有限组对齐的离散长度桶并将输入补齐至最近桶长以兼顾硬件对齐与有限编译次数的策略）结合。如 7.3.5 与 7.4.2 所述，加速卡矩阵张量核心与宽向量加载指令在维度为 16、64 或 128 的整数倍时吞吐最高，静态显存池面对有限几种离散尺寸也更易实现低碎片复用；按 128 倍数或二次幂划分离散桶并附带掩码，只需缓存寥寥数份对齐调优图即可覆盖全量服务。同时还须区分输入形状可变与数值依赖的动态性（data-dependent dynamism，指算子输出形状由输入张量的运行期元素数值决定、核函数执行完前主机无法获知的情形），例如去重算子 `unique` 的输出长度或专家混合路由中落入某专家的真实词元数；此类情形无法靠输入分桶解决，图级 IR 须借助运行期形状绑定原语（如 Apache TVM Relax 中的 `match_cast`）动态绑定新符号变量并配合动态内存分配器处理。三种形状守卫策略的缓存行为对比如图所示。

![面对长度持续波动的词元请求流，静态精确特化频繁触发重编译，分桶填充与区分广播特例的符号不等式守卫则将编译产物收敛至常数份。](fig/symbolic_shape_guards.svg){width=92%}

下面用纯 Python 标准库编写的 `guard_dispatch` 函数定量展示三种策略在变长请求流下的编译次数差异。

```python
def guard_dispatch(cache, seq_len, dynamic=False, bucket=0):
    """根据静态精确形状、分桶填充或符号维度约束校验守卫并统计编译次数。"""
    if bucket > 0:
        padded = math.ceil(seq_len / bucket) * bucket
        guard_key = ("bucket", padded)
    elif dynamic:
        guard_key = ("sym_s0>=2",) if seq_len >= 2 else ("exact", seq_len)
    else:
        guard_key = ("exact", seq_len)
    hit = guard_key in cache
    if not hit:
        cache[guard_key] = f"compiled_graph_{len(cache)}"
    return {"hit": hit, "guard": guard_key, "num_compiled": len(cache)}
```

当请求流依次送入 17、35、64、129、190、255、310、500 共 8 个互异长度并随后送入单步解码长度 1 时，静态精确特化累计编译 9 次；步长 128 的离散分桶收敛至 128、256、384、512 共 4 份产物；符号不等式守卫则让前 8 个变长请求全部复用同一份 $s_0 \ge 2$ 产物，仅对长度 1 的广播边界额外编译 1 次，总计仅需 2 份产物。

## 纯函数式数据流图、类型契约与多层方言接口

捕获出的张量运算序列随即被组织为编译器内存中的图级 IR，代表性工程实例包括 PyTorch FX 图、Apache TVM 的 Relay 与 Relax 图表示，以及多层中间表示（Multi-Level Intermediate Representation，简称 MLIR，指通过可组合方言在同一基础设施内承载从高层张量图到底层硬件指令的编译框架）中的 StableHLO 与 TOSA 高层方言。相较于 7.3.1 结尾所述侧重跨平台文件序列化的 ONNX 格式，内存图级 IR 专为高频静态分析与拓扑改写而设计，首要任务是消除指针别名并显式暴露数据依赖。

传统标量编译器普遍采用控制流图（control flow graph，简称 CFG，指以顺序指令基本块为节点、以分支跳转为有向边的程序表示），C 或 C++ 程序通过指针频繁向内存发起读取与原地覆写；交换两条指令前必须运行复杂且高度保守的指针别名分析（alias analysis，指静态判定不同指针在运行期是否可能指向重叠内存区域的分析技术）。神经网络的主干计算则是高维张量算子的数学复合，天然契合纯函数式数据流图（dataflow graph，简称 DFG，指以无副作用算子为节点、以不可变数据值传递为有向边的计算表示）。整张数据流图构成有向无环图（directed acyclic graph，简称 DAG，指不含任何有向环路的图），并满足静态单次赋值（static single assignment，简称 SSA，指每个中间名字仅由唯一算子节点定义一次且不可原地覆写的约束形式）。由于每条有向边代表逻辑上不可变的张量值，不存在任何隐式指针篡改，任意两个无有向路径连通的节点在数学上必然独立，编译器仅凭拓扑可达性即可直接判定并列关系并安全重排子图。

在工程栈中，纯前向推理图的权重完全冻结，天然贴合无状态纯数据流性质；前反向联合训练图则既要跨阶段向反向图传递中间激活（见 7.2.2）并推进随机失活（Dropout）的伪随机种子状态，又频繁混有算法工程师为省显存手写的原地修改算子（如 `add_()`、`copy_()`）与切片视图写入。若放任原地修改留在图中，单次赋值不变性便会失效。现代训练编译栈（如 PyTorch 2 的 AOTAutograd）因此在图优化前先运行一道函数化（functionalization，指将所有原地修改算子与视图别名写入等价重写为接收旧张量值、返回新逻辑张量值的纯函数式算子并显式串联随机状态令牌的预处理遍）。经过函数化净化后，全部图改写遍均在零别名纯数据流图上运行；待进入 7.3.3 的底层显存复用规划阶段时，编译器再依据生命周期分析将安全位置自动还原为原地内存覆写。

为使各改写遍无需运行张量即可静态核验合法性，图级 IR 在每条 SSA 值边上显式标注结构化张量类型（structural tensor type，指把张量形状、元素精度与逻辑布局编码为一等编译期静态类型的类型契约）。结构化张量类型包含三项核心要素，其一是支持静态整数与符号代数式的形状元组（如 $(B, s_0, 4096)$），用于静态检验矩阵乘内维匹配与拼接轴对齐；其二是精确区分 FP32、FP16、BF16、INT8 与 INT4 的元素数据类型，确保混合精度提升与常量折叠舍入唯一确定；其三是逻辑内存布局或步长单调性属性（如区分通道优先 NCHW 与通道置末 NHWC），使编译器在图级即可分辨某次转置属于零拷贝步长视图变换还是需要发射物理重排核函数。同时每个节点成对维护指向上游输入的参数数组（use-def 链）、算子静态属性字典以及指向下游消费者的反向使用者链表（def-use 链）。函数化净化与结构化张量类型契约如下图所示。

![函数化预处理将原地更新改写为纯值返回的单次赋值数据流节点，并在每条张量值边上显式编码符号形状、元素精度与逻辑布局契约。](fig/dfg_ssa_type_contract.svg){width=92%}

当端到端大模型编译模块将外层动态循环、主机 I/O 与分布式集合通信一并纳入高层函数时（承接 7.3.1 的 MLIR 跨层视图），单一扁平无环图已不足以囊括全局。以 TVM Relax 与 MLIR 函数级方言为代表的现代图级 IR 引入了数据流块（dataflow block，指在含控制流函数体内显式划定、经验证器强制保证内部零副作用且局部状态不外逃的纯函数式无环子图区域）与目标传递式调用（destination-passing style，简称 DPS，指由调用方预先分配输出显存缓冲并作为显式参数传入算子或库函数的调用约定）。外层语句块可包含分支跳转与通信调用，而一旦进入数据流块作用域，所有图级代数化简与子图替换遍便可忽略块外控制流，在块内自由重排节点且绝不扰乱块外副作用次序。与此同时，高层改写期算子全程保持 `Y = MatMul(X, W)` 的纯值返回形式以规避输出写指针别名；待本小节代数改写全部完成、准备对接 cuBLAS 等厂商算子库与 7.3.3 静态显存池之前，编译器统一执行目标传递化下降遍，将每个算子显式改写为携带预分配输出缓冲的 `MatMul_DPS(X, W, out=Y_buf)`。

在工程实现图改写遍时，若一边正序遍历节点列表一边原地增删节点，极易诱发迭代器失效、破坏拓扑序或残留悬空反向指针。工业级编译器因此将图操作严格划分为三类安全接口，即只读收集统计量与依赖闭包的访问者（Visitor）、负责静态类型推导并新建合法节点的图构造器（IR Builder），以及按拓扑序自底向上扫描旧图并通过重映射字典构造新子图的变换器（Mutator）。替换子图时变换器通过 `replace_all_uses_with` 原语统一切换下游引用，最后批量回收零引用旧节点。数据流块隔离、目标传递化下降与安全改写接口如下图所示。

![数据流块在高层函数内划定无副作用纯张量优化区并分阶段下降为目标传递式调用，配合自底向上变换器实现非破坏式安全改写。](fig/dataflow_block_dps_mutator.svg){width=92%}

## 确定性数据流优化遍与声明式子图改写

在纯函数式数据流块之上，编译器前端首先运行一组无需启发式搜索、命中条件即必然降低运行开销的确定性图优化遍。第一道是常量折叠与常量传播（constant folding and constant propagation，指在编译期直接求出所有输入均为已知常量的纯算子结果，以新常量节点取代运行期调用并向下游连锁传播的优化遍）。它既能预先算出 $1 / \sqrt{d_k}$ 等注意力标量系数，又能在权重冻结的推理图中将权重的固定转置、缩放系数乘法、反量化系数展开与列拼接全部提前至离线编译期算完，同时设置广播体积膨胀阈值以防小标量常量被提前展开成数百兆字节文件。

第二道是公共子表达式消除（common subexpression elimination，简称 CSE，指识别相同输入与相同静态属性下的重复纯算子节点并归并为单次计算的优化遍）。沿拓扑正序扫描时，变换器用“算子操作码、重映射规范化后的输入节点名元组、排序后的静态属性元组”构造结构哈希键；一旦命中已登记哈希键即直接重映射复用，且上游节点合并后会自动令同构下游节点算出的哈希键一并合一，单遍扫描即可自底向上折叠整片重复公共子图。第三道是死代码消除（dead code elimination，简称 DCE，指裁剪无任何通往图输出消费者路径且无副作用的悬挂分支的优化遍），它通过反向活跃分析（backward liveness analysis，指从图输出节点集合逆着输入边遍历以标记所有活跃依赖闭包的线性算法）一次性连根拔除未用监控头与改写遗留旧分支。第四道是代数恒等化简（algebraic identity simplification，指依据数学恒等律消去空操作或成对抵消互逆算子链的改写遍），涵盖零元加法与单位元乘法消除、连续重塑合并、同精度空转换剥离以及连续逆转置对消（如二维矩阵 $(X^\top)^\top = X$ 直接旁路原输入）。下面给出 `eliminate_common_subexpr` 与 `eliminate_dead_nodes` 的核心代码。

```python
def eliminate_common_subexpr(nodes):
    """按拓扑正序计算纯算子结构哈希键，归并重复计算的公共子表达式。"""
    seen, remap, deduped = {}, {}, []
    for nd in nodes:
        args = tuple(remap.get(a, a) for a in nd["args"])
        if nd["op"] not in ("input", "const"):
            key = (nd["op"], args, tuple(sorted(nd["attrs"].items())))
            if key in seen:
                remap[nd["name"]] = seen[key]
                continue
            seen[key] = nd["name"]
        deduped.append(make_node(nd["name"], nd["op"], args, nd["attrs"], nd["shape"], nd["dtype"]))
    return deduped, remap


def eliminate_dead_nodes(nodes, output_name):
    """从输出节点逆向追踪活跃依赖闭包，线性裁剪无消费者的悬挂死分支。"""
    by_name, live, stack = {nd["name"]: nd for nd in nodes}, set(), [output_name]
    while stack:
        cur = stack.pop()
        if cur not in live:
            live.add(cur)
            stack.extend(by_name[cur]["args"])
    return [nd for nd in nodes if nd["name"] in live]
```

在基础数据流清理之上，前端进一步执行声明式子图模式替换（declarative subgraph pattern rewriting，指通过声明源子图拓扑模板、类型约束谓词与目标子图模板来自动执行子图同构匹配与拓扑重组的改写机制），典型工程实现包括 MLIR 基于 TableGen 领域特定语言的声明式重写法则（Declarative Rewrite Rules，简称 DRR，指将源与目标算子树编写为声明式规则并自动生成 C++ 匹配改写代码的框架）以及 PyTorch FX 子图模式匹配器。工业界高频部署四类声明式子图改写范式。

第一类是并行线性投影合并。在 6.2.1 介绍的 Transformer 层中，同一输入激活 $X \in \mathbb{R}^{M \times K}$ 常在自注意力入口并行右乘查询、键、值权重 $W_Q, W_K, W_V$，或在 SwiGLU 门控前馈层并行右乘 $W_1 \in \mathbb{R}^{K \times N_1}$ 与 $W_2 \in \mathbb{R}^{K \times N_2}$。分开执行两次窄矩阵乘既触发两次核函数分派，又把输入 $X$ 从片外显存重复读取两遍，小批次解码时还易令流式多处理器闲置。利用分块矩阵乘法右分配律 $X [W_1, W_2] = [X W_1, X W_2]$，模式替换遍将共享左输入且互不依赖的两个矩阵乘合并为单次宽为 $N_1 + N_2$ 的矩阵乘加两个零拷贝列切片视图；推理图中再接一遍常量折叠，权重拼接节点 `concat_cols` 即在编译期离线折叠为单一连续权重常量。确定性清理遍与并行矩阵乘合并的协同拓扑演进如下图所示。

![恒等对消、公共子表达式消除与反向活跃死代码消除协同清理冗余分支，声明式子图合并与常量折叠则将双窄矩阵乘归并为单次宽矩阵乘。](fig/deterministic_rewrite_pipeline.svg){width=92%}

下面给出执行并行矩阵乘模式匹配与拓扑安全改写的 `rewrite_parallel_matmul` 实现。

```python
def rewrite_parallel_matmul(nodes):
    """匹配共享左输入的独立并行矩阵乘子图，合并为单次宽矩阵乘加列切片。"""
    by_lhs, pos = {}, {nd["name"]: idx for idx, nd in enumerate(nodes)}
    for nd in nodes:
        if nd["op"] == "matmul":
            by_lhs.setdefault(nd["args"][0], []).append(nd)
    pair = next(
        ((k, v[0], v[1]) for k, v in by_lhs.items()
         if len(v) == 2 and pos[v[1]["args"][1]] < pos[v[0]["name"]]),
        None,
    )
    if pair is None:
        return list(nodes)
    lhs, m1, m2 = pair
    n1, n2 = m1["shape"][1], m2["shape"][1]
    k_dim, m_dim = next(nd["shape"][1] for nd in nodes if nd["name"] == lhs), m1["shape"][0]
    repl = [
        make_node("w_cat", "concat_cols", [m1["args"][1], m2["args"][1]], shape=(k_dim, n1 + n2)),
        make_node("y_cat", "matmul", [lhs, "w_cat"], shape=(m_dim, n1 + n2)),
        make_node(m1["name"], "split_cols", ["y_cat"], {"start": 0, "end": n1}, m1["shape"]),
        make_node(m2["name"], "split_cols", ["y_cat"], {"start": n1, "end": n1 + n2}, m2["shape"]),
    ]
    out = []
    for nd in nodes:
        if nd["name"] == m1["name"]:
            out.extend(repl)
        elif nd["name"] != m2["name"]:
            out.append(nd)
    return out
```

其中谓词 `pos[v[1]["args"][1]] < pos[v[0]["name"]]` 负责静态守卫拓扑合法性，确认第二个矩阵乘的右操作数定义在第一个矩阵乘之前，排除了右操作数依赖第一个矩阵乘输出的伪并行串行链，确保原地合并后全图拓扑序依然严密成立。

第二类范式是结合律重排与降维算子前移。例如低秩适配支路中的三矩阵连乘 $(A U) V$，当形状为 $A \in \mathbb{R}^{64 \times 4}$、$U \in \mathbb{R}^{4 \times 64}$、$V \in \mathbb{R}^{64 \times 4}$ 时，左结合先算 $64 \times 64$ 稠密矩阵共需 $64 \times 4 \times 64 + 64 \times 64 \times 4 = 32768$ 次乘加；应用结合律改写为 $A (U V)$ 先算出 $4 \times 4$ 小矩阵，乘加次数骤降至 $4 \times 64 \times 4 + 64 \times 4 \times 4 = 2048$ 次，算力消耗缩减至十六分之一。同理，将切片提取逆向前移至逐元素激活 ReLU 之前，可直接省去被裁区域的无效激活计算。第三类范式是复合算子整体识别替换，前端将由七八个基础算子拼成的缩放点积注意力、层归一化（LayerNorm）或均方根归一化（RMSNorm）子图整体折叠为单个粗粒度复合算子节点，以便后端直接绑定分块融合核函数库（详见 7.4.4 与 7.4.6）。

第四类范式是逐算子数据布局选择与跨算子转换对消。硬件上的最优数据排布必须由各算子内层循环的访存模式逐算子倒推决定，例如图形处理器张量核心执行常规卷积与 $1 \times 1$ 点卷积时偏好通道置末的 NHWC 布局以实施连续向量加载，而逐通道独立的深度可分离卷积或 CPU 向量核往往偏好通道优先 NCHW 或通道分块布局 NCHWc（见 7.4.1）。为避免每个算子进出口反复做全张量物理重排，全局布局转换遍先围绕重计算算子成对插入正向（由 NCHW 转 NHWC）与逆向（由 NHWC 转 NCHW）布局转换节点，再利用逐元素加乘与激活算子对空间排列不敏感的性质，将逆向转换沿数据流向下游推沉、将正向转换向上游外提；一旦成对互逆转换在中间相遇即由恒等遍对消，仅在相邻算子内层访存偏好真正切换的边界处保留最少次数的物理重排。

## 搜索式图超优化、等价饱和与部分等价校正

随着模型演化出分组查询注意力、多尺度空洞卷积、细粒度专家混合路由与交错门控支路，手工扩充模式规则库面临三大结构性瓶颈。其一是覆盖盲区，仅十余种基础张量算子在 3 至 5 节点规模下结合不同轴与步幅就能衍生出上万种合法子图，人工总结的数十条规则极易因等价写法变换而失配。其二是遍序冲突（phase-ordering problem，指按固定顺序贪心原地应用局部规则时，前一条改写破坏了本可触发后续更高收益大子图合并的结构锚点，或在对称规则间往复振荡的难题）。其三是手工编写跨卷积、填充与切片的 C++ 边界谓词极易遗漏整除或对齐条件而埋下静默数值错误。

沿着 7.3.1“从手工规则迈向自动搜索”与“从严格等价拓展至松弛等价”两条横轴，编译器引入了图级超优化（graph superoptimization，指基于算子数学规范通过自动枚举、等价性证明与代价搜索自动发现最优等价计算图的编译技术）。在严格等价横轴上，贾志豪等人提出的张量代数超优化器（Tensor Algebra SuperOptimizer，简称 TASO）实现了图替换规则的自动生成与形式化证明[^732-taso-sosp]，其四阶段闭环如下图所示。

[^732-taso-sosp]: TASO 由 Zhihao Jia、Oded Padon、James Thomas、Todd Warszawski、Matei Zaharia 与 Alex Aiken 于 2019 年在 SOSP 论文《TASO, Optimizing Deep Learning Computation with Automated Generation of Graph Substitutions》中提出，开创了候选子图自动枚举、随机指纹分桶快筛与一阶逻辑 SMT 自动定理证明相结合的图替换规则合成路线。

![张量代数超优化器通过有界候选枚举、随机指纹毫秒级分桶与定理证明器自动合成形式验证规则库，再以全局搜索规避贪心遍序冲突。](fig/taso_superopt_flow.svg){width=92%}

离线规则生成仅需输入十余个基础算子的参数规范与代数公理。第一阶段在有界节点数（如不超过 4 至 5 个算子）与小示例维度（2、4、8）内穷举构造数万张语法合法的候选子图。若直接对数亿对候选图调用定理证明器，求解耗时将无法承受，因此第二阶段引入随机指纹快速过滤（randomized fingerprint filtering，指在多组小尺寸随机实数输入上对候选图求值并按输出数值哈希分桶，从而以毫秒级开销批量剔除绝大多数不等价图对的概率筛查机制）。基于多项式恒等测试原理，不等价函数在多组连续随机实数点上输出完全重合的概率极低，仅一步数值指纹分桶即可筛除逾 99.99% 的非等价图对。下面给出浓缩该机理的 `verify_rewrite_by_fingerprint` 实现。

```python
def verify_rewrite_by_fingerprint(orig_fn, cand_fn, shapes, trials=4, tol=1e-9):
    """在多组小尺寸随机输入上快速比对输出指纹，筛除不等价的候选子图替换。"""
    rng = random.Random(2026)
    for shape_cfg in shapes:
        for _ in range(trials):
            sample = {k: [[rng.uniform(-1.0, 1.0) for _ in range(c)] for _ in range(r)]
                      for k, (r, c) in shape_cfg.items()}
            out_ref, out_cand = orig_fn(sample), cand_fn(sample)
            if len(out_ref) != len(out_cand) or len(out_ref[0]) != len(out_cand[0]):
                return False
            if any(abs(u - v) > tol for ra, rb in zip(out_ref, out_cand) for u, v in zip(ra, rb)):
                return False
    return True
```

为排除仅在维度等于 2 等特殊巧合下成立的伪恒等式，第三阶段将同桶幸存候选图对连同算子一阶逻辑公理（双线性分配律、拼接切片分块对应律、转置对偶律等）编码为逻辑蕴含命题，送入可满足性模理论求解器（Satisfiability Modulo Theories solver，简称 SMT 求解器，指结合布尔可满足性搜索与一阶背景理论决策过程自动核验公式有效性或构造反例的形式推理引擎，如 Z3），严格证明其在任意合法符号维度下恒成立，在数分钟内即可自动合成并证明逾 600 条非平凡重写规则。

进入第四阶段在线搜索时，两类全局机制用于克服遍序冲突。一类是 TASO 的硬件实测代价回溯搜索，通过在目标加速卡上实测算子核函数延迟并引入大于 1 的松弛系数 $\alpha$（如 $\alpha = 1.05$），容许搜索路径短暂接纳延迟微增 5% 的拆解过渡图以跳出贪心局部极小值。另一类更彻底的现代方案是基于等价类图（equivalence graph，简称 e-graph，指把等价子表达式共享收纳进同一等价类节点、以非破坏式增补同时保留全部历史等价变体的紧凑分层图结构）的等价饱和（equality saturation，指在 e-graph 上并行反复应用全部验证规则直至饱和，再借整数线性规划一次性全局提取最低延迟计算图的方法，代表系统如 Tensat[^732-tensat-mlsys]），因旧拓扑从不被原地擦除而从根源上消除了规则应用次序的干扰。

[^732-tensat-mlsys]: Tensat 由 Yichen Yang、Phitchaya Mangpo Phothilimthana 等人于 2021 年在 MLSys 论文《Equality Saturation for Tensor Graph Superoptimization》中提出，利用 e-graph 等价饱和与整数线性规划全局提取将张量图超优化速度提升一个数量级以上并消除了遍序依赖。

沿着等价性强度横轴继续推进，局部全坐标严格等价要求仍会阻碍跨异构支路的批量合并。例如多尺度视觉模块常对同一特征图 $X$ 并行执行无填充 $1 \times 1$ 卷积与带零填充 $3 \times 3$ 卷积，或并行执行尺寸不一的线性支路；因边界像素填充效应与核尺寸不同，任何将两者打包进单次分组卷积或批量通用矩阵乘（Batched GEMM）的合并图都会在外围坐标或交叉通道上产出差异值，从而被严格等价检验直接淘汰。王昊等人提出的部分等价变换系统（Partially Equivalent Transformations，简称 PET）突破了这一盲区[^732-pet-osdi]，其机理如下图所示。

[^732-pet-osdi]: PET 由 Hao Wang、Jidong Zhai、Mingyu Gao 等人于 2021 年在 OSDI 论文《PET, Optimizing Tensor Programs with Partially Equivalent Transformations and Automated Corrections》中提出，容许局部有效子域部分等价合并并基于多面体下标映射自动合成轻量校正算子。

![部分等价变换将核尺寸或填充不同的异构支路打包为单次高吞吐批量算子，并针对有效子域外的差异自动合成轻量切片或边框校正算子。](fig/pet_partial_equivalence.svg){width=92%}

PET 允许候选合并算子仅满足部分等价（partial equivalence，指合并子图产出的张量在某个连续核心有效下标子域内与原多支路严格相等的局部松弛关系），随后利用多面体仿射下标差集分析，针对有效子域之外的差异自动合成轻量校正算子以恢复端到端严格等价。若属于将 $1 \times 1$ 核补零嵌入 $3 \times 3$ 核或补齐打包批量矩阵乘的超集包含型差异，系统自动插入零拷贝切片提取（Slice）切出有效核心；若属于不同填充模式引起的最外圈单像素偏差，则自动合成仅在极窄边框子集上做微型加减补偿的边界修正节点，只要硬件实测确认批量大算子节省的时间大于冗余计算与轻量校正开销之和便予采纳。

最后，图改写落地到硬件时还须界定有限精度浮点数非严格结合律的数值边界[^732-fp-reassoc]。在 IEEE 754 半精度 FP16 与脑浮点 BF16 下，合并矩阵乘或结合律重排改变累加分组次序会在末位引入机器舍入精度量级的微小差异。主流 AI 编译器对此实施分级管控，对矩阵乘法、线性投影与卷积变换默认放行实数线性代数恒等律以释放张量核心并行吞吐，同时将 7.2.2 剖析的减行最大值数值稳定 Softmax 与对数指数和锁定为受保护复合原语，禁止代数遍拆散平移减法而诱发指数上溢。

[^732-fp-reassoc]: 以半精度 FP16（相对舍入精度 $\epsilon \approx 9.77 \times 10^{-4}$）和单精度 FP32（$\epsilon \approx 1.19 \times 10^{-7}$）为例，长度为 $K$ 的内积改变累加分组次序引起的相对偏差通常在 $O(\sqrt{K}\,\epsilon)$ 量级（最坏同号上界 $O(K\epsilon)$）；图编译器回归测试通常将 FP32 容差设为 $10^{-5}$ 至 $10^{-6}$，将 FP16 与 BF16 容差设为 $10^{-2}$ 至 $10^{-3}$（浮点数表示参见 2.1.2）。

至此，原始动态模型已经过分段字节码捕获、符号形状守卫收敛、函数化单次赋值转换以及确定性与超优化图改写，蜕变为无冗余、宽并行的规整高层计算图。然而，若图中首尾相连的宽矩阵乘法、偏置加法、门控激活与残差连接仍逐个独立发射核函数，庞大的中间激活张量依旧要在片外高带宽显存与片上计算核心之间反复往返。下一小节 7.3.3 将立足这张改写就绪的计算图，展开下降至单算子循环层之前的最后两项全局图级决策，即跨算子融合与全局显存生命周期复用规划。

## 参考来源

| 文献或课程来源 | 发表出处与年份 | 对应本小节核心机制 |
|---|---|---|
| Jason Ansel 等，《PyTorch 2, Faster Machine Learning Through Dynamic Python Bytecode Transformation and Graph Compilation》 | ACM ASPLOS，2024 年 | TorchDynamo 字节码符号抽象求值、图断裂与续接函数、微秒级 C++ 运行期守卫、AOTAutograd 函数化及符号形状动态编译 |
| Zhihao Jia、Oded Padon、James Thomas、Todd Warszawski、Matei Zaharia 与 Alex Aiken，《TASO, Optimizing Deep Learning Computation with Automated Generation of Graph Substitutions》 | ACM SOSP，2019 年 | 有界候选子图自动枚举、小输入随机指纹分桶快筛、基于一阶公理与 SMT 求解器的形式化等价证明及代价引导回溯搜索 |
| Yichen Yang、Phitchaya Mangpo Phothilimthana 等，《Equality Saturation for Tensor Graph Superoptimization》（Tensat） | MLSys，2021 年 | 基于 e-graph 等价类图的非破坏式等价饱和扩展与全局整数线性规划子图提取，消除图改写遍序冲突 |
| Hao Wang、Jidong Zhai、Mingyu Gao 等，《PET, Optimizing Tensor Programs with Partially Equivalent Transformations and Automated Corrections》 | USENIX OSDI，2021 年 | 跨异构支路的部分等价批量合并空间与基于多面体下标差集的切片及边框轻量校正算子自动合成 |
| Ruihang Lai、Junru Shao、Siyuan Feng 等，《Relax, Composable Abstractions for End-to-End Dynamic Machine Learning》及陈天奇等公开课程《Machine Learning Compilation》 | arXiv 2311.02103，2023 年 | 一等符号形状结构化张量类型、数值依赖动态形状 `match_cast`、数据流块纯度隔离、目标传递式下降与访问者变换器架构 |
| Chris Lattner 等，《MLIR, Scaling Compiler Infrastructure for Domain Specific Computation》与 Jared Roesch 等《Relay, A High-Level Compiler for Deep Learning》（含卡内基梅隆大学 10-414/714 课程讲义） | IEEE/ACM CGO，2021 年；arXiv 1904.08368，2019 年 | 多层方言与 TableGen 声明式重写法则（DRR）、纯函数式 SSA 数据流图、常量折叠、结构哈希 CSE、反向活跃 DCE 与跨算子数据布局转换遍 |
