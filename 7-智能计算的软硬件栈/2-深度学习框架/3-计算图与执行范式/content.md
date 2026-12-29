# 计算图与执行范式

在现代深度学习系统中，模型研发效率与硬件执行效率之间存在一道深层的架构两难。研究人员习惯在通用处理器主机（下称 CPU 主机）上使用 Python 等动态宿主语言编写模型代码，每执行一行矩阵乘法、按元素加法或线性整流函数 $\text{ReLU}(x)=\max(0, x)$ 等携带明确张量形状与数据类型语义的上层张量算子，框架便立即经由 7.2.1 的算子分派表向加速设备下发底层核函数。这种逐算子即时派发模式允许开发者随处插入原生条件分支与调试断点，却让加速设备付出了沉重的运行代价。当一连串细碎的逐元素算子在高速加速器上每次仅需 2 至 4 微秒即可算完，而 CPU 主机解释字节码、查找分派表并组装启动参数却耗时 10 至 20 微秒时，设备执行流便陷入反复停机等待主机指令的微秒级空闲气泡；相邻算子的中间张量被迫在计算核心与片外高带宽显存（high-bandwidth memory，简称 HBM，即堆叠在加速芯片封装内、提供每秒数太字节带宽但仍位于寄存器与片上缓存外部的主显存）之间往返读写；框架运行时在发射当前算子时也看不到尚未解释的后续语句，失去了跨算子优化的全局视野。反过来，若要求开发者预先构造整张声明式静态计算图再交由底层引擎编译运行，虽能实施跨算子融合与显存复用，却又会割裂宿主语言语义，一旦遇到动态控制流或频繁变化的输入形状便面临构图失败与重复编译停顿。

回顾前两小节的演进脉络，7.2.1 建立了张量步长视图、模块状态容器与多设备算子分派骨架，7.2.2 的自动微分引擎则在幕后将单步前向运算轨迹记录为有向无环图（directed acyclic graph，简称 DAG，即由有向边连接且不含闭合回路的图结构），以便沿逆拓扑序回传伴随梯度。在那套求导机制里，计算图仅充当单步反向传播的临时记账结构，`loss.backward()` 完成后即刻销毁。一旦系统目标从单步求导扩展到整网跨层优化、低气泡调度与脱离 Python 解释器的独立部署，计算图就必须上升为框架与编译器共享的一等中间表示（intermediate representation，简称 IR，即位于源程序与目标机器码之间、供系统分析与等价变换程序逻辑的结构化表示）。围绕这一核心矛盾，现代框架演化出静态单赋值计算图结构、惰性求值与符号图捕获、执行帧级动静统一闭环，以及面向 7.3 AI 编译器的分层交接契约。

## 计算图抽象与编程范式的张力

当框架把 7.2.2 用于反向求导的依赖图提升为整图死代码剔除、显存生命周期规划与编译移交的核心载体时，仅保留父子张量的内存指针引用已不够充分，系统必须对图节点的不可变语义以及不同性质的依赖边给出严格的形式化界定。

从数据结构上看，一张计算图记作有向无环图 $G = (V, E)$。现代框架与编译器普遍采用静态单赋值（static single assignment，简称 SSA，即要求图中每个符号变量名仅由唯一一次算子调用赋值产出且此后绝不覆写的表示规范）组织节点集合 $V$。在静态单赋值规范下，每个节点 $v \in V$ 都唯一对应一次算子调用及其产出的不可变张量值，模型输入与可训练参数则统一表示为零输入的占位符（`placeholder`）节点。每个节点内部显式登记三项信息，第一项是算子操作码（如 `placeholder`、`matmul`、`add`、`scale` 或 `relu`）及静态属性（如缩放系数或归约轴），第二项是上游输入节点引用元组，第三项是输出张量的静态或符号元数据（涵盖形状、步长、数据类型与设备归属）。静态单赋值使框架无需运行复杂的指针别名消歧分析，即可顺着有向边追踪任意张量的唯一生产节点与全部消费节点。

边集合 $E = E_{\text{data}} \cup E_{\text{ctrl}}$ 由数据依赖边与控制依赖边两类有向边组成。第一类是数据依赖边（data-dependency edge）$(u, v) \in E_{\text{data}}$，表示下游算子节点 $v$ 读取上游节点 $u$ 产出的张量作为操作数。数据依赖边同时施加两重约束，一重是求值偏序约束，调度器必须先算完节点 $u$ 才能启动节点 $v$；另一重是显存生命周期约束，节点 $u$ 的输出缓冲区必须保留至所有满足 $(u, v) \in E_{\text{data}}$ 的消费者节点全部读取完毕后，方可交还 7.2.1 的缓存式内存池复用。

仅有数据依赖边尚不足以刻画程序中的全部时序要求，因为程序里时常包含不产出张量返回值却改变外部可观测状态的副作用（side effect，如原地改写参数缓冲区、输出监控日志、推进伪随机数状态或触发分布式通信同步）操作，或者需要限制并发支路的瞬时显存占用。为此，计算图引入控制依赖边（control-dependency edge）$(u, v) \in E_{\text{ctrl}}$（记作虚线箭头 $u \dashrightarrow v$）作为第二类有向边。控制依赖边不传递张量数据，仅充当时序屏障，强制节点 $u$ 完成后才允许调度节点 $v$。在框架工程中，控制依赖边主要承担三项职责。第一项是保护原地更新的读写次序，例如前向节点 $a$ 读取权重 $W$ 计算激活，优化器节点 $b$ 原地更新权重 $W \leftarrow W - \alpha \nabla W$，插入控制依赖边 $a \dashrightarrow b$ 可防止权重在读取前被提前覆写。第二项是锚定日志打印、随机数步进或通信屏障等无输出副作用节点，避免死节点消除（dead-node elimination，即从图输出节点出发沿依赖边反向做可达性遍历并安全裁剪不可达孤立节点的化简过程）将其误删。第三项是调控峰值显存，在两条无数据依赖的高耗存并行支路之间插入控制依赖边，可强制两路串行错峰复用同一块缓存池显存。

![静态单赋值计算图同时维护传递张量与显存生命周期的数据依赖边，以及约束无输出副作用次序并防止其被死节点消除误删的控制依赖边。](fig/dag_ssa_edges.svg){width=88%}

给定计算图 $G = (V, E_{\text{data}} \cup E_{\text{ctrl}})$，任何合法的串行执行计划都必须是活跃子图的拓扑排序。下面的 `GraphIR` 方法展示了综合两类依赖边的拓扑调度、环路检测以及死节点消除过程。

```python
    def topo_schedule(self, targets=None):
        """综合数据依赖边与控制依赖边生成合法的拓扑执行序列。"""
        goal = list(targets or self.output_names)
        state, order = {}, []

        def visit(name):
            if state.get(name) == 2:
                return
            if state.get(name) == 1:
                raise ValueError(f"检测到依赖环 {name}")
            state[name] = 1
            node = self.nodes[name]
            for dep in node.inputs + node.ctrl_deps:
                visit(dep)
            state[name] = 2
            order.append(name)

        for g in goal:
            visit(g)
        return order

    def eliminate_dead_nodes(self):
        """基于输出节点反向可达性分析剔除未参与结果计算的死节点。"""
        live_order = self.topo_schedule(self.output_names)
        pruned = GraphIR()
        for name in live_order:
            n = self.nodes[name]
            pruned.add_node(n.op, n.inputs, n.shape, n.ctrl_deps, n.attr, name=n.name)
        pruned.output_names = list(self.output_names)
        return pruned
```

上述实现利用 `state` 三色深度优先遍历区分未访问节点、递归栈上正在展开的祖先节点（标记为 1）以及前驱已全部就绪的节点（标记为 2）。递归途中一旦重遇标记为 1 的节点即检出非法依赖环；合并遍历 `node.inputs + node.ctrl_deps` 则确保挂载在矩阵乘节点 `mm` 上的日志节点 `log_op` 既不会被死节点消除误删，又严格排在 `mm` 启动前运行，而未被引用的旁路 `unused_diag` 则因反向不可达被自动剔除。

界定计算图的数据结构后，紧随其后的架构抉择是开发者代码以何种时机生成并运行这张图。围绕构图与求值的时空关系，框架形成了命令式动态图与声明式静态图两种基础执行范式。

![命令式动态图在逐算子求值时即时分派核函数并在反向后销毁求导图，声明式静态图则分离符号构图期与编译运行期以换取整图优化视野。](fig/paradigm_compare.svg){width=88%}

第一种范式是命令式动态图（imperative dynamic graph，常称按运行定义 define-by-run），以 PyTorch 默认模式与 TensorFlow 2.x 默认立即执行模式为代表。在动态图下，构图与数值求值在时间上合一。宿主解释器每执行到一条算子语句（如 `h = x @ w`），框架立即经分派表向设备流发射核函数算出结果，并在开启求导时同步将该运算追加为当步求导图的新节点；当步 `loss.backward()` 完成后，临时求导图即刻释放，下一训练步再随新输入重新解释建图。动态图的核心优势在于交互调试与控制流自由度。每行代码返回时张量已持有真实数值，支持随时打印与断点逐行检视，异常栈直接指向模型源码行号；前向函数内可直接书写依赖张量实时数值的原生 `if` 分支、动态 `while` 循环与递归结构。但逐算子即时执行也付出了高昂代价。算子下发瞬间框架看不到尚未解释的后续语句，缺失全局视野使其无法自动将相邻逐元素算子融合为单一核函数，迫使中间激活反复读写片外 HBM，无法预先剔除死分支或做整网静态显存规划，且运行强绑定 Python 解释器而难以直接部署至无 Python 的端侧或低延迟 C++ 服务环境。

第二种范式是声明式静态图（declarative static graph，常称先定义后运行 define-and-run），以早期 TensorFlow 1.x 及昇思 MindSpore 静态图模式为代表。静态图将程序生命周期切分为两个隔离阶段。第一阶段是符号构图期，Python 脚本充当描述拓扑的元程序（meta-program，即本身不执行数值计算、仅向框架登记图节点与依赖边以组装目标程序的宿主代码）运行一次，输入均为无数值符号占位符，算子调用只在内存中拼接完整静态图。第二阶段是编译与运行时执行期，完整计算图移交 C++ 图引擎或编译器，统一完成死节点消除、算子融合与静态内存规划后，脱离宿主解释器反复传入真实张量高速运行。静态图凭借全图视野获得了充分的跨算子优化与序列化独立部署能力，但构图期与运行期的割裂显著抬高了开发门槛。构图期书写的原生 `print(h)` 仅在建图时打印一次符号描述而在训练迭代中静默；原生 `if x > 0` 无法对无数值占位符求取真值；运行期报错也往往指向改写后的内部节点名而非用户源码。命令式动态图易写难优与声明式静态图易优难写的张力，推动现代框架向精细求值模式与自动图捕获演进。

## 求值模式与图捕获机制

为了让开发者继续以命令式语法书写网络，同时由框架自动提取可供优化的计算图，首先需要厘清决定图变换合法性与算子下发时机的两项基础语义，即可变状态管理规范与算子求值时机。

在状态与副作用管理上，主流框架分为面向对象可变状态与纯函数无副作用两条路线。以 PyTorch `nn.Module` 为代表的面向对象接口将权重与批归一化滑动统计量封装为可变属性，允许 `x.add_(1.0)` 等原地覆写并依赖全局隐式随机数状态。然而隐藏的可变状态会破坏图重排与重算的数学等价性；一旦编译器调整无直接数据边的节点次序，或像 7.2.2 激活重计算那样在反向期间重新求值某段前向子图，隐式原地覆写或随机数二次步进就会篡改结果。相比之下，以 JAX 与昇思 MindSpore 函数式接口为代表的纯函数范式（pure functional paradigm）要求被编译函数满足引用透明性（referential transparency，即函数输出完全由显式输入参数唯一决定，执行期间不原地修改任何输入或全局状态的程序性质）。参数字典、更新后的缓冲区统计量与伪随机数密钥全部经由显式入参与返回值传递，无数据依赖的子图因而可安全重排或重算。对于表层允许原地修改的命令式框架（如 PyTorch 2 编译栈），在向编译器移交计算图前也必须先执行函数化（functionalization，即自动把图中所有原地修改算子等价改写为产出新张量节点的纯数据流运算，仅在子图出口统一写回外部原缓冲区的净化过程）预处理，以恢复图级中间表示的引用透明性。

在算子求值时机上，命令式语法底层可采取立即求值（eager evaluation）或惰性求值（lazy evaluation）。立即求值在每条算子语句返回前就已分配显存并将核函数排入设备流。惰性求值则将记录运算意图与触发硬件执行解耦，代表系统包括面向加速线性代数编译器（Accelerated Linear Algebra，简称 XLA，即针对张量计算图执行跨算子融合及目标硬件代码生成的领域编译器）的 PyTorch/XLA Lazy Tensor 以及苹果 MLX 框架。惰性求值执行 `c = a + b` 时不分配结果显存也不启动核函数，仅在内存中创建轻量的待求值闭包（thunk，即仅保存算子操作码与上游输入引用、推迟实际计算的延迟记录节点）并立即返回。随着代码向下运行，运行时逐步累积出一张待求值有向无环图，直至触及物化屏障（materialization barrier，即宿主读取张量具体数值或显式调用 `mark_step()`、`eval()` 等步末同步接口时强制兑现待求值子图的边界），系统才反向收集活跃子图并一次性编译执行。

![惰性求值在算子调用时仅累积待求值闭包节点，推迟至物化屏障处才反向收集活跃祖先子图执行核函数并自动跳过未引用死分支。](fig/lazy_barrier.svg){width=88%}

下面的 `materialize` 函数展示了惰性求值在物化屏障处收集活跃祖先子图并按拓扑序执行核函数的核心过程。

```python
def materialize(target):
    """在物化屏障处按拓扑序统一求值目标张量的活跃祖先子图。"""
    visited, order = set(), []
    def collect(t):
        if id(t) not in visited and t.value is None:
            visited.add(id(t))
            for inp in t.inputs:
                collect(inp)
            order.append(t)
    collect(target)
    for node in order:
        node.tracker["kernel_runs"] += 1
        a = node.inputs[0].value
        node.value = mat_add(a, node.inputs[1].value) if node.op == "add" else mat_relu(a)
    return target.value
```

考察一段含诊断旁路的程序，叶子输入为 `lx` 与 `lb`，主干依次计算 `l_hidden = lx + lb` 与 `l_out = l_hidden.relu()`，旁路额外构造 `l_unused_branch = (l_hidden + lb).relu()` 但当步并未读取。立即求值会无条件启动全部 4 次核函数；惰性求值在前向语句返回时核函数运行次数仍为 0，调用 `materialize(l_out)` 触发物化屏障时，`collect` 仅将支撑 `l_out` 的 2 个活跃祖先纳入求值序列，自动跳过整条死分支。工程上使用惰性求值时需避免在循环内意外频繁读取标量，否则会过早触发物化屏障而切碎待求值图，且算子运行期错误也会推迟至屏障处才报出。

为了省去每步运行期重复构建闭包图的开销，现代框架进一步借助图捕获（graph capture）在即时编译（just-in-time compilation，简称 JIT，即运行期按实际输入形态将捕获的计算图动态编译为硬件机器码并缓存复用的技术）阶段从宿主函数中提取显式计算图。工业界演化出代理张量符号追踪与源码抽象语法树解析两条经典路线。

![代理张量符号追踪通过无数值试运行穿透复杂宿主封装但会冻结动态分支，源码语法树解析静态改写控制流为嵌套子图但受限于静态语言子集。](fig/capture_routes.svg){width=88%}

第一条路线是代理张量符号追踪（proxy-tensor symbolic tracing，简称追踪 tracing），代表机制包括 `torch.jit.trace`、`torch.fx` 与 JAX `jit` 追踪前端。其核心机制是构造不分配数值存储、仅携带符号节点名与形状类型元数据的代理张量（`ProxyTensor`），作为假输入传入目标函数试运行一遍。试运行期间，类继承、字典查找、模块容器遍历与定长 `for` 循环均由 Python 解释器自然执行展开；每当触及 `@`、`+` 或 `.relu()` 等张量运算，代理张量的重载方法便拦截调用、推导输出形状、向 `GraphIR` 追加静态单赋值节点并返回新代理张量。下面的代码展示了 `ProxyTensor` 重载拦截与 `trace_function` 符号追踪的配合。

```python
class ProxyTensor:
    """代理张量通过重载基础运算拦截宿主调用并向计算图写入符号节点。"""

    def __init__(self, name, shape, graph):
        self.name = name
        self.shape = tuple(shape)
        self.graph = graph

    def __matmul__(self, other):
        out_shape = (self.shape[0], other.shape[1])
        out_name = self.graph.add_node("matmul", (self.name, other.name), out_shape)
        return ProxyTensor(out_name, out_shape, self.graph)

    def __add__(self, other):
        out_name = self.graph.add_node("add", (self.name, other.name), self.shape)
        return ProxyTensor(out_name, self.shape, self.graph)
```

```python
def trace_function(fn, input_specs):
    """将各输入替换为代理张量并试运行一次宿主函数以捕获平坦计算图。"""
    graph = GraphIR()
    proxies = []
    for arg_name, shape in input_specs:
        ph = graph.add_node("placeholder", shape=shape, name=arg_name)
        proxies.append(ProxyTensor(ph, shape, graph))
    out = fn(*proxies)
    graph.output_names = [out.name]
    return graph
```

代理张量追踪能无感穿透任意复杂的类与辅助函数封装并产出干净的平坦图，但因试运行仅走过单条路径而存在三类盲区，分别是数据或标志依赖的 `if` 分支被冻结为单条路径、依赖误差收敛的动态 `while` 循环被固化为常数轮数，以及 `print` 日志或原生随机数等非张量副作用在试运行后丢失。

第二条路线是源码与抽象语法树解析（source-code and abstract syntax tree parsing），代表机制包括 `torch.jit.script`、TensorFlow AutoGraph 与昇思 MindSpore 静态图源码编译器。该路线跳过函数试运行，直接通过反射读取函数源码文本并解析为抽象语法树（abstract syntax tree，简称 AST，即以树状层级节点表达源代码语法结构的数据表示），再由静态语法树编译器将 `ast.If` 的真假语句块和 `ast.While` 的循环体编译封装为图内控制算子。源码解析保留了完整多分支与循环拓扑，却受困于动态语言的静态可分析边界；真实 Python 代码中常见的动态属性查找 `getattr`、自由变量闭包、异构字典、元类修饰与第三方 C 扩展库均超出静态子集，极易触发编译失败。权衡得失后，PyTorch 将 `torch.fx` 收敛为仅含 `placeholder`、`call_function`、`call_method`、`call_module`、`get_attr` 与 `output` 六类标准节点的纯 Python 符号追踪器以便捷编写图变换，并将动态控制流难题交由执行帧级动静统一架构化解。

## 动态控制流与动静统一

在前沿神经网络中，混合专家模型（Mixture-of-Experts，简称 MoE，即层内并列多个专家子网络、运行时按输入词元特征动态选通少数专家参与运算的条件计算结构）的词元路由、自适应早退网络（early-exit network，即浅层预测置信度达标时提前终止深层推理的结构）、变长自回归生成以及依梯度范数触发的异常步跳过逻辑，均引入了大量动态控制流。代理张量遇到 `if x.sum() > 0` 时因无真实数值可判别真假，朴素追踪只能报错中止。对此，现代框架从图内结构化控制流原语与字节码执行帧分段守卫两个层面协同求解。

第一个层面是在计算图中间表示内定义结构化控制流原语（structured in-graph control-flow primitives），使整张图无需退回宿主解释器即可在设备运行时内原生执行分支与循环[^723-tf-switch]。在 XLA 高层算子中间表示（High-Level Operations，简称 HLO）、JAX `jax.lax` 与 PyTorch `torch.cond` 中，最核心的两个高阶算子是条件原语 `cond(pred, true_subgraph, false_subgraph, operands)` 与循环原语 `while_loop(cond_subgraph, body_subgraph, init_state)`。`cond` 在外层图中作为单个节点接收运行时零维布尔张量 `pred` 与共享输入 `operands`，内部嵌套真假两张独立静态子图，设备运行时算出 `pred` 后仅调度对应子图。为确保下游静态节点在编译期拥有唯一确定的输入类型，`cond` 强制要求真假双分支输出张量在数量、数据类型与形状维度上严格一致，`while_loop` 也要求循环体每轮输出的携带状态与初始状态 `init_state` 保持相同的张量结构与元数据签名。

[^723-tf-switch]: 早期数据流系统（如 TensorFlow 1.x）曾用平坦图上的非结构化跳转节点 `Switch`、`Merge` 与 `NextIteration` 拼装分支和循环，但非结构化控制流使编译器难以静态界定循环边界与显存生命周期，现代框架与编译器已普遍转向嵌套子图形式的结构化 `cond` 与 `while_loop` 原语。

图内原语适合性能关键的核心模块，但若强求模型仓库每一处宿主分支或日志都手工改写为 `cond`，便会重陷静态图的改写负担。为实现零代码侵入的动态兼容，以 PyTorch 2（图捕获前端为 `TorchDynamo`，统一入口为 `torch.compile`）为代表的现代框架构建了整合字节码执行帧拦截、守卫条件校验、图断裂分段接力与即时回退的动静统一（dynamic-static unification）闭环[^723-pep523]。

[^723-pep523]: CPython 虚拟机自 Python 3.6 起通过 Python 增强提案第 523 号（PEP 523）提供帧求值 C 钩子 `_PyInterpreterState_SetEvalFrameFunc`，允许即时编译模块在默认解释器启动前无侵入地接管函数调用栈帧。

![动静统一执行器在字节码帧入口核对守卫条件，命中时直达编译缓存，遇动态语句时触发图断裂分段接力，超缓存上限时即时回退。](fig/dyn_static_unify.svg){width=88%}

该闭环将捕获切入点下移至宿主语言虚拟机的执行帧（execution frame，即虚拟机在每次函数调用时创建的运行时栈帧，保存局部变量表、操作数求值栈与字节码指令序列）入口。帧拦截器接管栈帧后，在虚拟操作数栈上逐条对字节码（如 `CALL_FUNCTION`）做符号模拟求值，将连续张量运算累积进局部计算图。遇到无法静态决断的指令（如依赖隐藏态张量实时范数的条件跳转 `POP_JUMP_IF_FALSE`、外部 C 库调用或日志打印）时，求值器在避免报错中止与单分支冻结的同时，主动触发一次图断裂（graph break）。拦截器先将断裂点前累积的纯张量运算封口编译为前半段高速子图，把断裂点后各分支剩余字节码封装为恢复延续函数，并将当前栈帧改写为三步接力执行。运行时第一步在加速设备上执行前半段编译子图算出真实中间张量；第二步退回标准 Python 解释器在真实数值上求值条件跳转或外部调用；第三步解释器刚跨过动态语句进入目标分支，恢复函数入口便重新接管并以编译态运行后半段子图。局部图断裂以“张量密集区段编译融合、少量动态语句退回解释器接力”兼容了完整 Python 语义。

为省去重复捕获与编译，框架为每张编译子图配对生成一组极轻量的布尔前置断言，称为守卫条件（guard）。守卫条件记录子图依赖的全部输入与环境假设，涵盖输入张量的阶数、具体形状（或符号维度的上下界与整除关系）、步长、数据类型、设备编号及宿主控制标志（如 `model.training`），并与编译产物成对存入帧缓存表。后续调用进入执行帧时，C++ 守卫检查器在数微秒内核对守卫列表；全部命中则走快路径直达缓存编译核函数。若控制标志翻转或序列长度越界导致守卫失配，且尚未超出缓存容量预算，系统便针对新形态重捕获特化子图（或泛化为符号维度）补充入库；若输入形状与状态每步剧烈抖动而反复击穿守卫、触及缓存上限，即遭遇重编译风暴（recompilation storm，指动态输入频繁失配引发持续重复编译、编译耗时远超核函数加速收益的退化现象），执行器便触发即时回退（eager fallback）交还命令式立即执行引擎，在阻断编译停顿的同时确保结果精确。下面的 `GuardedGraphCache.call` 演示了这一闭环调度逻辑。

```python
    def call(self, flag, *arrays):
        """优先校验守卫复用缓存图，失配时重捕获并在超限时回退至立即执行。"""
        shapes = tuple((len(a), len(a[0])) for a in arrays)
        feed = dict(zip(self.arg_names, arrays))
        for guard, graph in self.entries:
            if guard.check(shapes, flag):
                self.stats["hits"] += 1
                return graph.execute(feed)
        if len(self.entries) < self.max_entries:
            self.stats["traces"] += 1
            graph = trace_function(lambda *ps: self.fn(flag, *ps), list(zip(self.arg_names, shapes)))
            self.entries.append((GuardSpec(shapes, flag), graph))
            return graph.execute(feed)
        self.stats["fallbacks"] += 1
        return self.fn(flag, *[ConcreteTensor(a) for a in arrays]).data
```

将缓存上限 `max_entries` 设为 2 后依次发起四次调用，首次以标志为真、批大小为 2 调用触发首次捕获入库（追踪 1 次）；第二次同形态调用命中守卫直接复用（命中 1 次）；第三次将标志翻转为假触发第二次特化捕获入库（追踪 2 次）；第四次再将批大小改为 3 时守卫失配且达上限 2，自动切换至 `ConcreteTensor` 即时回退（回退 1 次）。工程调优中还需注意，每处图断裂都会迫使前半子图将中间张量写回片外 HBM 并阻断跨断裂点融合，因此消除热路径上非必要的图断裂仍是关键优化步骤。

## 算子调度、整图执行与向编译器的交接

即便尚未实施跨算子核函数融合，把同一串算子放在动态图里逐个派发执行与放在捕获后的静态子图里集中下沉执行，在 CPU 主机与加速设备的协同效率上依然存在显著落差。

结合 7.1.3 的硬件命令队列与 7.2.1 的异步设备流，动态图立即执行下的每个算子都经历两级异步流水。CPU 主机侧须依次完成字节码解释、分派表检索、形状步长推导、缓存池分配并向设备流写入启动描述符，单算子主机分派耗时记作 $t_{\text{host}}$（混合栈上通常为 8 至 20 微秒），入队后立即返回解释下一条语句；加速设备侧按序从队列取出核函数执行，第 $i$ 个核函数设备耗时记作 $t_{\text{kernel}, i}$。在大批次矩阵乘等设备计算受限（compute-bound，指单核设备耗时显著大于主机分派耗时、总吞吐由设备算力或显存带宽决定的状态）场景下，单核耗时达 100 微秒以上，远超 12 微秒的主机开销，主机超前排满队列使设备流满载连续运行。反之，在细碎逐元素运算、层归一化或大模型自回归单步解码等主机发射受限（host-bound，指单核设备耗时短于主机分派耗时、设备频繁停机等待主机指令的状态）场景下，加速器仅需 2 至 4 微秒即算完一核，主机准备下一算子却需 12 微秒，设备流中便布满断续的空闲气泡（idle bubbles）；中途若穿插 `loss.item()` 等主机同步读取，更会瞬间排空异步队列。

整图下沉执行（whole-graph sinking，代表机制包括 C++ 静态图运行时、昇思 MindSpore 整图下沉以及 NVIDIA CUDA Graphs 硬件任务图录制重放）正是为了根除逐算子主机开销而设计。当无断裂子图被捕获且固定显存地址后，系统预先将整张图全部核函数的启动描述符与依赖拓扑一次性固化至底层 C++ 运行时或设备硬件命令处理器中。每步迭代时 CPU 主机仅发出单次触发指令（耗时 $t_{\text{sunk}}$ 约 5 微秒），底层便按拓扑序连续发射全部核函数，彻底消除主机侧发射气泡。

![细碎小算子序列下主机逐算子分派慢于设备运算会产生显著空闲气泡，整图下沉以单次触发连续发射全部核函数从而消除主机侧气泡。](fig/async_vs_sunk.svg){width=88%}

下面的 `simulate_execution_timeline` 函数定量模拟了动态异步队列与整图下沉执行的总完成耗时及设备端空闲气泡。

```python
def simulate_execution_timeline(kernel_us_list, host_dispatch_us=12.0, sunk_launch_us=5.0):
    """对比动态异步发射队列与整图下沉执行的总完成耗时及设备端空闲气泡。"""
    host_end, dev_end, dev_bubble = 0.0, 0.0, 0.0
    for idx, k_us in enumerate(kernel_us_list):
        host_end += host_dispatch_us
        dev_start = max(host_end, dev_end)
        if idx > 0 and dev_start > dev_end:
            dev_bubble += dev_start - dev_end
        dev_end = dev_start + k_us
    sunk_total = sunk_launch_us + sum(kernel_us_list)
    return {"eager_total_us": round(dev_end, 2), "eager_bubble_us": round(dev_bubble, 2),
            "sunk_total_us": round(sunk_total, 2)}
```

取单算子主机分派 12.0 微秒、整图下沉单次触发 5.0 微秒核算。连续调度 8 个各耗时 100.0 微秒的大核函数时，动态异步队列的设备气泡为 0.0 微秒，总耗时 812.0 微秒，与整图下沉的 805.0 微秒几乎一致；而连续调度 8 个各耗时 3.0 微秒的小核函数时，动态异步队列累计产生高达 63.0 微秒的设备气泡，总耗时膨胀至 99.0 微秒，整图下沉则将气泡清零并将总耗时压至 29.0 微秒，未改动一行核函数代码即取得约 3.4 倍加速。

即便如此，只要整图下沉中的各节点仍分别调用预编译的独立库核函数，前一核函数产出的中间张量就依然要先写回片外 HBM，再由下一核函数从片外 HBM 读回片上寄存器，在算力增速远超显存带宽增速的现代加速器上依旧受困于“访存墙”。

![7.2 深度学习框架层完成张量编排、求导构图、守卫捕获与原地副作用函数化后，以静态单赋值图级 IR 向 7.3 AI 编译器层移交跨算子优化。](fig/compiler_handoff.svg){width=88%}

要跨越单算子核函数的片外显存边界生成融合核函数，系统必须进入编译中间表示变换与代码生成阶段，7.2 深度学习框架层与 7.3 AI 编译器层由此围绕图级中间表示（graph-level intermediate representation，简称图级 IR）建立分层解耦契约。上游 7.2 框架层面向开发者与动态宿主生态，负责提供张量步长视图、模块参数管理与多设备分派（7.2.1），依据局部伴随规则构造前反向求导图（7.2.2，编译模式下常由提前自动微分图捕获组件 Ahead-of-Time Autograd 简称 `AOTAutograd` 预先将前向与反向联合展开为同一张基础算子图），再通过代理追踪、语法树解析或字节码帧守卫机制提取纯张量子图、完成原地副作用函数化净化并衔接图断裂与即时回退（7.2.3）。框架层向下游交付的契约产物，是一张满足静态单赋值规范、无隐藏可变状态副作用、且显式标注算子语义与张量形状、步长、数据类型（含符号动态维度约束）元数据的图级 IR。下游 7.3 AI 编译器层接过这张纯净计算图后，无需再处理 Python 字节码或模块对象，专注在图级 IR 上依次执行代数化简与等价子图改写（7.3.1 与 7.3.2）、跨算子核函数融合与全局静态显存复用规划（7.3.3），随后下降至张量循环程序 IR（7.3.4）以及线程块与硬件指令层 IR（7.3.5），生成目标加速器机器码并交还框架守卫缓存调度执行。

## 参考来源

| 来源文献与课程 | 对应内容与核心机制 |
| --- | --- |
| 中国科学院计算技术研究所《智能计算系统》（2024 年第二版）第五章“编程框架机理” | 计算图数据依赖边与控制依赖边定义、命令式与声明式编程模型、动态图与静态图的构图和执行机制对比 |
| 卡内基梅隆大学 10-414/714《Deep Learning Systems》（2026 年秋）第 4、11 讲 | 静态单赋值计算图节点表示、立即求值与惰性求值物化屏障、CPU 主机与加速设备异步流调度开销分析 |
| Jason Ansel 等，PyTorch 2, Faster Machine Learning Through Dynamic Python Bytecode Transformation and Graph Compilation，《ASPLOS 2024》 | `TorchDynamo` 字节码执行帧拦截（PEP 523）、守卫条件校验、图断裂分段编译、函数化与 `AOTAutograd` 前反向联合图捕获 |
| James Reed 等，torch.fx, Practical Program Capture and Transformation for Deep Learning in Python，《MLSys 2022》 | 代理张量符号追踪机制、六类标准节点图级中间表示，以及符号追踪与源码抽象语法树解析的工程权衡 |
| Martín Abadi 等，TensorFlow, A System for Large-Scale Machine Learning，《OSDI 2016》 | 有向数据流计算图模型、控制依赖边副作用与峰值显存约束，以及图内控制流设计演进 |
| 开源教程 AISystem（ZOMI）第三章与第五章 | 动静态图转换原理、结构化图内控制流原语 `cond` 与 `while_loop`、细碎算子异步发射气泡与整图下沉执行 |
| TensorFlow `tf.function` 与 AutoGraph、JAX 纯函数变换与 `jax.lax`、昇思 MindSpore 官方技术文档 | 纯函数引用透明性约束、源码抽象语法树控制流改写、动静统一编译缓存与整图下沉运行时机制 |
