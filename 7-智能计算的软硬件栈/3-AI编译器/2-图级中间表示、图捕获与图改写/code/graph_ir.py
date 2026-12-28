"""7.3.2 图级中间表示、图捕获与图改写教学示意代码（纯 Python 标准库实现）。"""
import math
import random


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


def make_node(name, op, args, attrs=None, shape=None, dtype="fp16"):
    """构造带符号形状与数据类型标注的纯函数式计算图单次赋值节点。"""
    return {
        "name": name,
        "op": op,
        "args": list(args),
        "attrs": dict(attrs or {}),
        "shape": tuple(shape or ()),
        "dtype": dtype,
    }


def _mat_transpose(mat):
    rows, cols = len(mat), len(mat[0])
    return [[mat[r][c] for r in range(rows)] for c in range(cols)]


def _mat_mul(a, b):
    m, k, n = len(a), len(a[0]), len(b[0])
    return [[sum(a[i][p] * b[p][j] for p in range(k)) for j in range(n)] for i in range(m)]


def _mat_binop(a, b, fn):
    return [[fn(x, y) for x, y in zip(ra, rb)] for ra, rb in zip(a, b)]


def _eval_single_op(op, vals, attrs):
    if op == "add":
        return _mat_binop(vals[0], vals[1], lambda x, y: x + y)
    if op == "mul":
        return _mat_binop(vals[0], vals[1], lambda x, y: x * y)
    if op == "transpose":
        return _mat_transpose(vals[0])
    if op == "matmul":
        return _mat_mul(vals[0], vals[1])
    if op == "concat_cols":
        return [ra + rb for ra, rb in zip(vals[0], vals[1])]
    if op == "split_cols":
        start, end = attrs["start"], attrs["end"]
        return [row[start:end] for row in vals[0]]
    raise ValueError(f"Unsupported op {op}")


def eval_graph(nodes, env, output_name):
    """按拓扑顺序求值二维张量计算图并返回指定输出节点的数值矩阵。"""
    values = {}
    for nd in nodes:
        op = nd["op"]
        if op == "input":
            values[nd["name"]] = env[nd["name"]]
        elif op == "const":
            values[nd["name"]] = nd["attrs"]["value"]
        else:
            in_vals = [values[a] for a in nd["args"]]
            values[nd["name"]] = _eval_single_op(op, in_vals, nd["attrs"])
    return values[output_name]


def constant_fold_and_algebra(nodes):
    """执行编译期常量折叠与连续两次二维转置的代数恒等对消。"""
    node_map, alias, out_nodes = {}, {}, []
    foldable = {"add", "mul", "transpose", "concat_cols"}
    for nd in nodes:
        args = [alias.get(a, a) for a in nd["args"]]
        if nd["op"] == "transpose" and node_map[args[0]]["op"] == "transpose":
            alias[nd["name"]] = node_map[args[0]]["args"][0]
            continue
        if nd["op"] in foldable and args and all(node_map[a]["op"] == "const" for a in args):
            folded = _eval_single_op(nd["op"], [node_map[a]["attrs"]["value"] for a in args], nd["attrs"])
            new_nd = make_node(nd["name"], "const", [], {"value": folded}, nd["shape"], nd["dtype"])
        else:
            new_nd = make_node(nd["name"], nd["op"], args, nd["attrs"], nd["shape"], nd["dtype"])
        node_map[new_nd["name"]] = new_nd
        out_nodes.append(new_nd)
    return out_nodes, alias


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


def eliminate_cse_and_dce(nodes, output_name):
    """串联公共子表达式消除遍与反向活跃死代码消除遍。"""
    deduped, remap = eliminate_common_subexpr(nodes)
    target = remap.get(output_name, output_name)
    return eliminate_dead_nodes(deduped, target), target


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


def estimate_graph_cost(nodes):
    """统计计算图中矩阵乘算子的启动次数与总乘加浮点运算量。"""
    shapes = {nd["name"]: nd["shape"] for nd in nodes}
    launches, macs = 0, 0
    for nd in nodes:
        if nd["op"] == "matmul":
            m_dim, k_dim = shapes[nd["args"][0]]
            _, n_dim = shapes[nd["args"][1]]
            launches += 1
            macs += m_dim * k_dim * n_dim
    return {"matmul_launches": launches, "total_macs": macs}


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
