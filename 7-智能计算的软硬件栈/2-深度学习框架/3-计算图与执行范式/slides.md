# 计算图与执行范式

## 静态单赋值计算图与两类依赖边
<!-- 大纲 计算图抽象与范式张力 -->

![](fig/dag_ssa_edges.svg){width=64%}

- 静态单赋值规范约定每个节点唯一对应一次算子调用及其不可变输出张量，显式记录算子操作码、上游输入引用与形状步长类型元数据。
- 数据依赖边同时施加求值偏序约束与输出缓冲区显存保留生命周期约束。
- 控制依赖边不传递张量数值，专门约束原地更新、日志打印与随机数步进等副作用顺序，并保护无输出副作用节点免遭死节点消除误删。

## 综合两类依赖边的拓扑调度与死节点消除

::: {.并排 left=55%}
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
```

```python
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

- 三色深度优先遍历重遇栈上祖先节点（标记为 1）时立即检出非法依赖环。
- 合并遍历 `node.inputs + node.ctrl_deps` 确保副作用节点按序保留，未引用的孤立旁路则被安全剔除。
:::

## 命令式动态图与声明式静态图的权衡

![](fig/paradigm_compare.svg){width=64%}

- 命令式动态图在宿主解释算子时即时派发核函数并在反向后销毁求导图，天然支持原生条件循环与逐行断点调试，但缺失后继算子的全局优化视野。
- 声明式静态图将单次占位符符号构图期与脱离解释器的编译执行期分离，释放了跨算子融合、全局显存规划与独立部署潜力，却带来构图与运行割裂的开发约束。

## 纯函数约束、惰性求值与物化屏障
<!-- 大纲 求值模式与图捕获机制 -->

![](fig/lazy_barrier.svg){width=64%}

- 纯函数引用透明性与原地算子函数化消除了隐藏可变状态，使无数据依赖的子图重排、并行与激活重计算保持严格数学等价。
- 惰性求值在算子调用时仅创建轻量待求值闭包，推迟至读取张量具体数值或步末同步等物化屏障处才反向收集活跃祖先子图执行，自动跳过死分支。

## 物化屏障按需收集活跃祖先子图

::: {.并排 left=55%}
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

- 含未引用诊断旁路的前向程序中，立即求值无条件启动全部 4 次核函数，而 `materialize(l_out)` 仅回溯并执行支撑目标输出的 2 次活跃核函数。
- 训练循环内应避免频繁读取标量值，防止过早触发物化屏障将完整待求值图切碎为丧失融合空间的小片段。
:::

## 代理张量追踪与源码语法树解析对比

![](fig/capture_routes.svg){width=64%}

- 代理张量符号追踪通过传入无数值代理对象试运行一遍函数记录平坦计算图，能透明穿透复杂类与辅助函数封装，但会冻结动态分支并丢弃非张量副作用。
- 源码抽象语法树解析直接静态分析函数语法树并将分支与循环改写为图内嵌套子图原语，完整保留控制流拓扑，却仅能覆盖受限的静态语言子集。

## 代理张量算子重载与平坦图捕获

::: {.并排 left=55%}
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
:::

`ProxyTensor` 不分配数值缓冲区，拦截矩阵乘与加法后推导输出形状并追加静态单赋值节点，由 `trace_function` 单次试运行提取平坦计算图。

## 执行帧拦截、图断裂与守卫动静统一
<!-- 大纲 动态控制流与动静统一 -->

![](fig/dyn_static_unify.svg){width=64%}

- 图内结构化原语 `cond` 与 `while_loop` 以嵌套子图延迟至设备侧求值，要求双分支输出或循环携带状态保持一致的张量形状与数据类型签名。
- 字节码执行帧拦截器在入口以微秒级开销校验守卫条件，命中则直达编译缓存；遇动态数据分支时触发图断裂分段接力，超出缓存上限则即时回退以阻断重编译风暴。

## 守卫缓存命中、失配重捕获与超限回退

::: {.并排 left=55%}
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

- 设 `max_entries` 为 2 时，同形态重复调用直接命中缓存，标志翻转触发特化重捕获，第三种新形状越过预算后平滑切换至 `ConcreteTensor` 即时回退。
- 每处图断裂都会迫使中间激活写回片外 HBM 并阻断跨子图融合，性能调优需尽量消除热路径上非必要的图断裂。
:::

## 细碎算子异步发射气泡与整图下沉
<!-- 大纲 算子调度与编译器交接 -->

![](fig/async_vs_sunk.svg){width=64%}

- 大核函数计算受限场景下，CPU 主机可超前排满异步设备队列从而隐藏解释分派耗时；细碎小算子主机发射受限场景下，主机分派慢于设备执行会导致设备流布满空闲气泡。
- 整图下沉将全部核函数启动描述符与依赖拓扑一次性固化至底层运行时或硬件命令处理器，靠单次触发连续发射核函数彻底消除主机侧气泡。

## 异步发射队列与整图下沉时序定量对比

::: {.并排 left=55%}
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

- 单算子主机分派 12.0 微秒下，8 个 100.0 微秒大核函数的异步气泡为 0.0 微秒，总耗时 812.0 微秒，与整图下沉的 805.0 微秒基本持平。
- 8 个 3.0 微秒细碎小核函数在动态队列下累计产生 63.0 微秒空闲气泡（总耗时 99.0 微秒），整图下沉以 5.0 微秒单次触发将总耗时压至 29.0 微秒，取得约 3.4 倍加速。
:::

## 从框架图捕获到 7.3 AI 编译器的分层交接

![](fig/compiler_handoff.svg){width=64%}

- 整图下沉消除了主机发射气泡，但独立预编译库核函数之间仍须将中间激活往返读写至片外 HBM，受限于现代加速器的片外显存带宽瓶颈。
- 7.2 框架层完成求导构图、守卫捕获与原地副作用函数化后，向 7.3 AI 编译器层移交静态单赋值且带完整形状步长类型元数据的图级 IR，由编译器执行子图改写、跨算子融合、静态显存规划与目标机器码生成。
