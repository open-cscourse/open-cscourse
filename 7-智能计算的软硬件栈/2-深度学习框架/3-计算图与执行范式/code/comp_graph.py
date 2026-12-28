"""7.2.3 计算图与执行范式教学示意实现（纯 Python 标准库）。"""
import ast
import inspect
import textwrap


def mat_add(a, b):
    """执行二维矩阵按元素加法，支持首维长度为 1 的行广播。"""
    rows, cols = len(a), len(a[0])
    return [
        [a[r][c] + b[0 if len(b) == 1 else r][c] for c in range(cols)]
        for r in range(rows)
    ]


def mat_mul(a, b):
    """执行二维矩阵乘法 (M, K) @ (K, N) -> (M, N)。"""
    m, k, n = len(a), len(a[0]), len(b[0])
    return [
        [sum(a[i][p] * b[p][j] for p in range(k)) for j in range(n)]
        for i in range(m)
    ]


def mat_scale(a, s):
    """将二维矩阵的每个元素乘以标量系数 s。"""
    return [[v * s for v in row] for row in a]


def mat_relu(a):
    """执行二维矩阵逐元素 ReLU 激活运算。"""
    return [[v if v > 0.0 else 0.0 for v in row] for row in a]


class GraphNode:
    """计算图中的单个算子节点，同时记录数据依赖输入与控制依赖前驱。"""

    def __init__(self, name, op, inputs, shape, ctrl_deps=(), attr=None):
        self.name = name
        self.op = op
        self.inputs = tuple(inputs)
        self.shape = tuple(shape)
        self.ctrl_deps = tuple(ctrl_deps)
        self.attr = attr


class GraphIR:
    """同时支持数据依赖边与控制依赖边的有向无环计算图中间表示。"""

    def __init__(self):
        self.nodes = {}
        self.output_names = []

    def add_node(self, op, inputs=(), shape=(), ctrl_deps=(), attr=None, name=None):
        """向图中追加一个新节点并返回其唯一节点名。"""
        node_name = name or f"v{len(self.nodes)}"
        self.nodes[node_name] = GraphNode(node_name, op, inputs, shape, ctrl_deps, attr)
        return node_name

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

    def execute(self, feed_dict, event_log=None):
        """按拓扑序求值整张计算图并返回各输出张量的结果。"""
        env = dict(feed_dict)
        for name in self.topo_schedule(self.output_names):
            node = self.nodes[name]
            if event_log is not None:
                event_log.append(name)
            if node.op == "placeholder":
                val = env[name]
            elif node.op == "matmul":
                val = mat_mul(env[node.inputs[0]], env[node.inputs[1]])
            elif node.op == "add":
                val = mat_add(env[node.inputs[0]], env[node.inputs[1]])
            elif node.op == "relu":
                val = mat_relu(env[node.inputs[0]])
            elif node.op == "scale":
                val = mat_scale(env[node.inputs[0]], node.attr)
            elif node.op == "side_effect":
                val = node.attr()
            else:
                raise KeyError(f"未知算子 {node.op}")
            env[name] = val
        if len(self.output_names) == 1:
            return env[self.output_names[0]]
        return tuple(env[k] for k in self.output_names)


class LazyTensor:
    """惰性求值张量封装，算子调用仅记录待求值闭包并推迟至物化屏障执行。"""

    def __init__(self, op, inputs=(), value=None, tracker=None):
        self.op = op
        self.inputs = tuple(inputs)
        self.value = value
        self.tracker = tracker if tracker is not None else inputs[0].tracker

    def __add__(self, other):
        return LazyTensor("add", (self, other))

    def relu(self):
        return LazyTensor("relu", (self,))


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

    def scale(self, factor):
        out_name = self.graph.add_node("scale", (self.name,), self.shape, attr=factor)
        return ProxyTensor(out_name, self.shape, self.graph)

    def relu(self):
        out_name = self.graph.add_node("relu", (self.name,), self.shape)
        return ProxyTensor(out_name, self.shape, self.graph)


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


def capture_ast_cond(fn, input_specs):
    """解析宿主函数的抽象语法树，将单层条件分支提取为带双子图的图内控制结构。"""
    tree = ast.parse(textwrap.dedent(inspect.getsource(fn)))
    func_def = tree.body[0]
    if_stmt = next(stmt for stmt in func_def.body if isinstance(stmt, ast.If))
    arg_names = [a.arg for a in func_def.args.args[1:]]

    def compile_branch(stmts):
        ret_stmt = next(s for s in stmts if isinstance(s, ast.Return))
        mod = ast.Module(
            body=[
                ast.FunctionDef(
                    name="_branch_fn",
                    args=ast.arguments(
                        posonlyargs=[],
                        args=[ast.arg(arg=a) for a in arg_names],
                        kwonlyargs=[],
                        kw_defaults=[],
                        defaults=[],
                    ),
                    body=[ret_stmt],
                    decorator_list=[],
                )
            ],
            type_ignores=[],
        )
        ast.fix_missing_locations(mod)
        ns = {}
        exec(compile(mod, "<ast_branch>", "exec"), ns)
        return trace_function(ns["_branch_fn"], input_specs)

    return compile_branch(if_stmt.body), compile_branch(if_stmt.orelse)


def run_cond(pred, true_graph, false_graph, feed_dict):
    """图内条件原语在运行时根据布尔谓词选择对应分支子图求值。"""
    if true_graph.nodes[true_graph.output_names[0]].shape != false_graph.nodes[false_graph.output_names[0]].shape:
        raise ValueError("条件原语的两个分支输出形状必须一致")
    chosen = true_graph if pred else false_graph
    return chosen.execute(feed_dict)


class ConcreteTensor:
    """即时求值张量封装，供守卫失配且超出编译缓存上限时执行即时回退。"""

    def __init__(self, data):
        self.data = data
        self.shape = (len(data), len(data[0]))

    def __matmul__(self, other):
        return ConcreteTensor(mat_mul(self.data, other.data))

    def __add__(self, other):
        return ConcreteTensor(mat_add(self.data, other.data))

    def scale(self, factor):
        return ConcreteTensor(mat_scale(self.data, factor))

    def relu(self):
        return ConcreteTensor(mat_relu(self.data))


class GuardSpec:
    """守卫条件记录子图捕获时依赖的输入张量形状与宿主控制标志。"""

    def __init__(self, shapes, flag):
        self.shapes = tuple(shapes)
        self.flag = flag

    def check(self, shapes, flag):
        """校验当前运行输入是否满足已编译子图的全部前置假设。"""
        return self.shapes == tuple(shapes) and self.flag == flag


class GuardedGraphCache:
    """结合守卫校验、按需重捕获与超限即时回退的动静统一执行器。"""

    def __init__(self, fn, arg_names, max_entries=2):
        self.fn = fn
        self.arg_names = tuple(arg_names)
        self.max_entries = max_entries
        self.entries = []
        self.stats = {"hits": 0, "traces": 0, "fallbacks": 0}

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
