# 计算图与执行范式

## 本节逻辑脉络与核心问题

<!-- 大纲 计算图抽象与范式张力 -->

![](fig/roadmap.svg){width=75%}

自动微分隐式依赖图上升为一等抽象后，框架须化解易用动态执行与全局整图优化的矛盾，处理动态控制流并向 7.3 AI 编译器移交图级中间表示。

## 数据与控制依赖边及动静态范式权衡

![](fig/paradigm_compare.svg){width=68%}

计算图以数据边约束求值次序与显存生命周期，以控制边约束副作用顺序；动态图便于交互调试，静态图分离构图与运行以释放全局优化。

## 惰性求值与物化屏障裁剪死分支

<!-- 大纲 求值模式与图捕获机制 -->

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

纯函数引用透明性保障图重排安全；惰性求值仅记录闭包节点，推迟至物化屏障处反向收集活跃祖先求值，自动跳过未被引用的冗余旁路。

## 代理张量追踪与源码语法树解析对比

![](fig/capture_routes.svg){width=70%}

代理张量追踪靠试运行一遍穿透复杂宿主封装，但会冻结动态分支并丢弃非张量副作用；源码语法树解析能保留多分支循环结构，却受限于静态语言子集。

## 代理张量重载拦截与符号追踪器

::: {.并排 left=54%}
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

`ProxyTensor` 不分配数值存储，拦截矩阵乘与加法后推导形状并追加静态单赋值节点，`trace_function` 仅试运行一次即可提取平坦计算图。

## 执行帧捕获、图断裂与守卫动静统一

<!-- 大纲 动态控制流与动静统一 -->

![](fig/dyn_static_unify.svg){width=70%}

框架在字节码执行帧入口核对守卫条件，命中则微秒级直达编译缓存；遇动态分支触发图断裂与解释器分段接力，超重编译上限则即时回退以保正确。

## 守卫缓存命中、失配重捕获与超限回退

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

每次调用先比对形状与分支标志守卫，失配且在预算内时补充特化缓存，超出 `max_entries` 时即时回退至 `ConcreteTensor` 阻断重编译风暴。

## 异步流发射气泡、整图下沉与编译器交接

<!-- 大纲 算子调度与编译器交接 -->

![](fig/runtime_handoff.svg){width=68%}

细碎小算子下主机分派慢于设备运算会产生空闲气泡，整图下沉消除主机气泡但仍受限于显存往返；框架层遂将函数化图级 IR 移交 7.3 编译器融合。

## 异步发射队列与整图下沉时序模拟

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

大核函数下异步队列可将气泡压至 `0` 微秒；8 个 `3` 微秒小核函数在 `12` 微秒主机分派下产生 `63` 微秒气泡，整图下沉可将总耗时从 `99` 微秒压至 `29` 微秒。
