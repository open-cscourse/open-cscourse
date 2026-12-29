# 图级中间表示、图捕获与图改写

## 字节码级图捕获、图断裂与运行期守卫
<!-- 大纲 字节码图捕获与动态形状 -->

![](fig/bytecode_capture_break.svg){width=64%}

TorchDynamo 利用帧求值钩子对 Python 字节码执行符号抽象求值，遇到外部扩展或数据依赖分支时主动触发图断裂回退解释器，并通过续接函数恢复捕获后继子图。

每次捕获同步编译出微秒级 C++ 运行期守卫以核验设备、精度、步长与分支前提，守卫命中时直接绕过解释器与编译器前端复用缓存核函数。

## 变长序列重编译风暴与符号维度策略

![](fig/symbolic_shape_guards.svg){width=64%}

大语言模型预填充变长提示词与自回归逐步增长序列会使静态精确形状守卫频繁失配，触发阻塞主机的重编译风暴并耗尽设备代码缓存。

将可变维度提升为符号整数并拆离广播特例 $s_0 = 1$ 与常规路径 $s_0 \ge 2$，或配合 128 倍数离散分桶填充，即可用常数份编译产物覆盖全量变长推理流。

## 守卫分派缓存与三种动态形状编译收敛

::: {.并排 left=55%}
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

面对 8 个互异序列长度加单步解码长度 1 的输入流，静态精确特化累计触发 9 次编译，步长 128 的分桶填充收敛为 4 份对齐产物，而符号不等式守卫仅需编译 2 份动态产物。

针对输出长度取决于张量实时元素值的数值依赖动态性，图级中间表示需进一步借助 `match_cast` 等运行期形状绑定原语协同动态内存分配器处理。
:::

## 原地副作用函数化与张量结构类型契约
<!-- 大纲 纯函数式数据流图与安全改写 -->

![](fig/dfg_ssa_type_contract.svg){width=64%}

训练图中的原地更新算子与切片别名写入先经函数化预处理重写为纯值返回的单次赋值节点，消除隐式指针别名后即可直接凭有向无环图可达性判定并列独立关系。

每条单次赋值边均显式挂载由符号形状元组、元素数据类型与逻辑内存布局构成的结构化张量类型，使改写遍无需运行真实张量即可静态核验维度与精度合法性。

## 数据流块隔离、目标传递下降与变换器接口

![](fig/dataflow_block_dps_mutator.svg){width=64%}

数据流块在容纳动态控制流与分布式通信的高层函数内圈定零副作用纯张量优化区，代数改写完成后再经目标传递化下降显式传入预分配输出缓冲以对接厂商算子库与静态显存池。

只读访问者、图构造器与自底向上变换器分工协作并通过 `replace_all_uses_with` 统一切换下游引用，从机制上杜绝原地增删节点导致的迭代器失效与拓扑逆序。

## 编译期常量折叠与连续逆转置代数对消
<!-- 大纲 确定性优化遍与声明式子图替换 -->

::: {.并排 left=55%}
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

常量折叠在编译期直接求出全常量输入子图，可在固定权重的推理部署阶段将权重转置、缩放乘法与列拼接全部离线化，并设体积膨胀阈值阻止小标量广播提前展开。

代数恒等化简利用置换互逆性质将连续两次二维转置直接旁路回原输入张量，消除两次全张量显存读写。
:::

## 正向结构哈希 CSE 与反向活跃闭包 DCE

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

左栏按操作码、重映射输入与排序属性构造结构哈希键自底向上连锁归并同构重复子图，右栏从图输出逆向追踪活跃依赖闭包并一次性线性裁剪无消费者的悬挂分支。

## 多遍确定性清理与并行矩阵乘合并流水线

![](fig/deterministic_rewrite_pipeline.svg){width=64%}

恒等对消、反向活跃死代码消除与公共子表达式消除率先清理冗余分支并使两路矩阵乘的左输入合二为一，为触发下游声明式子图合并创造精确匹配条件。

声明式模式替换依据分块乘法分配律将两次窄矩阵乘合并为单次宽矩阵乘加零拷贝列切片，随后再由常量折叠将权重拼接离线化。

## 并行线性投影合并与跨算子布局对消

::: {.并排 left=55%}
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

拓扑位置谓词确认第二个右操作数先于首个矩阵乘定义，排除隐藏串行依赖；同类代数重排可将 $64 \times 4$ 低秩连乘 $(A U) V$ 改写为 $A (U V)$，使乘加量从 32768 次降至 2048 次。

跨算子布局转换遍按各算子内层访存偏好（如张量核心卷积偏好 NHWC、深度卷积偏好 NCHW）成对插入转换节点，并跨逐元素算子推沉对消冗余物理重排。
:::

## 自动枚举图超优化、形式证明与等价饱和
<!-- 大纲 搜索式图超优化与部分等价校正 -->

![](fig/taso_superopt_flow.svg){width=64%}

TASO 基于基础算子规范有界枚举候选子图，经随机指纹毫秒级分桶与 SMT 求解器一阶逻辑形式证明自动合成数百条跨算子严格等价替换规则。

在线编译阶段结合硬件实测代价回溯搜索或 e-graph 非破坏式等价饱和全局提取，彻底规避手工贪心改写的遍序冲突陷阱。

## 多形状随机输入指纹毫秒级等价性快筛

::: {.并排 left=55%}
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

对数万张枚举子图直接两两调用符号定理证明器会产生数亿次昂贵逻辑求解，在多组小形状随机实数输入上比对数值哈希指纹可在毫秒内筛除逾 99.99% 的非等价图对。

仅落入同一指纹哈希桶的极少数候选对移交 Z3 等 SMT 求解器做任意符号维度的严格证明，兼顾规则发现速度与数学健全性。
:::

## 部分等价批量合并与轻量校正算子合成

![](fig/pet_partial_equivalence.svg){width=64%}

PET 放宽局部全区域严格等价限制，将核尺寸或填充不同的异构支路打包为在核心有效下标子域相等的单次高吞吐批量张量运算，并基于多面体下标差集自动合成零拷贝切片或窄边框补偿算子。

编译器同时对有限精度浮点重结合实行分级管控，放行矩阵乘代数重排而锁定数值稳定 Softmax 复合原语，并将改写就绪的计算图移交 7.3.3 执行跨算子融合与显存复用规划。
