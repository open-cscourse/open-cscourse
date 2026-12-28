# 图级中间表示、图捕获与图改写

## 本节逻辑脉络与核心问题

<!-- 大纲 图捕获与动态形状 -->

![](fig/roadmap.svg){width=74%}

Python 动态语义与变长序列阻碍静态导出，算子组合爆炸又限制手工规则。本节依次展开字节码图捕获与符号形状、图级中间表示与安全改写、确定性优化遍及搜索式图超优化。

## 字节码级图捕获、图断裂与运行期守卫

![](fig/dynamo_capture.svg){width=75%}

TorchDynamo 在字节码层做符号抽象求值，遇外部扩展或值分支时触发图断裂分段编译并续接后继子图，每次调用前借微秒级 C++ 守卫核验元数据以安全复用缓存。

## 符号维度守卫与变长序列重编译抑制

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

静态特化随每次序列变长引发重编译风暴；将可变维提升为区分广播特例的符号约束 $s_0 \ge 2$ 或对齐离散桶长，即可用常数份编译产物覆盖变长推理流。

## 纯函数式数据流图与现代安全改写接口

<!-- 大纲 图级中间表示与改写接口 -->

![](fig/graph_ir_structure.svg){width=75%}

纯函数式数据流图借单次赋值消除指针别名（原地更新先函数化），配合符号张量类型、数据流块、目标传递式调用与自底向上变换器实现安全整图改写。

## 确定性图级优化遍与并行矩阵乘子图合并

<!-- 大纲 确定性优化遍与子图替换 -->

![](fig/deterministic_passes.svg){width=75%}

恒等化简、反向活跃死代码消除与公共子表达式消除清空冗余分支，模式替换将共享左输入的并行窄矩阵乘合并为单次宽矩阵乘并预折叠常量权重拼接。

## 编译期常量折叠与连续逆转置代数对消

```python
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
```

对全常量输入的纯算子在编译期直接求值折叠（推理期将权重拼接与缩放离线化），并对满足置换抵消的连续逆转置直接做引用旁路对消。

## 正向结构哈希 CSE 与反向活跃分析 DCE

::: {.并排 left=55%}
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
```

```python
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
:::

左栏按算子名、重映射输入与静态属性构造哈希键连锁归并公共子图；右栏从输出逆向标记活跃闭包，单次线性裁剪悬挂死分支。

## 搜索式图超优化与部分等价自动校正

<!-- 大纲 搜索式图超优化与部分等价 -->

![](fig/superopt_taso_pet.svg){width=75%}

TASO 借候选枚举、随机指纹快筛与 SMT 证明自动生成替换规则并用回溯搜索规避遍序干扰；PET 进一步容许局部部分等价合并并自动合成轻量校正算子。

## 多形状随机输入指纹快速等价性过滤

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

在调用 SMT 定理证明器做任意维度符号证明之前，先在多组小形状随机实数输入上比对数值指纹，即可毫秒级剔除逾 99.99% 的非等价候选图对。
