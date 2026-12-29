# 张量程序中间表示、循环调度与自动调优

## 计算与调度分离架构及 TensorIR 块契约

<!-- 大纲 计算调度分离与张量程序表示 -->

![](fig/compute_schedule_ir.svg){width=64%}

张量表达式以无副作用纯函数声明输出坐标的数学映射，将算法语义同多级缓存与并行线程策略彻底解耦。TensorIR 借助局部块迭代元与显式 `reads`、`writes` 读写子域契约隔离内外层循环，支撑毫秒级增量合法性校验与多硬件调度树派生。

## 循环拆分与跨轴重排构造片上局部性

<!-- 大纲 循环变换与硬件映射原语 -->

![](fig/loop_tiling.svg){width=64%}

朴素三重循环沿归约轴以 8192 字节长步长跨行读取 2048 阶右矩阵，反复冲刷一级缓存行并令实测算力跌破理论峰值的 5%。组合施加 `split` 与跨轴 `reorder` 将遍历轨迹重塑为常驻片上缓存的二维子块，使算术强度随块宽线性提升且最内层保持步长为 1 的连续访存。

## 计算位置移动与算子内联消除片外往返

![](fig/compute_at_inline.svg){width=64%}

默认独立循环迫使 16 MiB 中间矩阵全量写回片外全局显存后再由下游重读，额外耗费 32 MiB 片外访存带宽。对生产者施加 `compute_at` 配合存储折叠可将全局缓冲区收缩为数千字节的片上微块 `C_tile`，再经 `compute_inline` 将单射激活原地代换实现零中间落地。

## 显式循环轴拆分重排实现与访存定量核验

::: {.并排 left=55%}
```python
def split_and_reorder(axes, split_factors, new_order):
    """对显式循环轴列表按给定因子执行拆分，并按目标嵌套次序重排循环树。"""
    expanded = {}
    bounds = {}
    for name, extent in axes:
        bounds[name] = extent
        if name in split_factors:
            factor = split_factors[name]
            expanded[name + "_o"] = math.ceil(extent / factor)
            expanded[name + "_i"] = factor
        else:
            expanded[name] = extent
    reordered = [(ax, expanded[ax]) for ax in new_order]
    return {"loops": reordered, "bounds": bounds, "splits": dict(split_factors)}
```

| 调度配置（$13 \times 11 \times 15$） | 层数 | 误差 | 片外写回 |
| --- | --- | --- | --- |
| 朴素三重循环 | 3 | 0.0 | $2MN = 286$ |
| 因子 4 拆分重排 | 6 | 0.0 | $2MN = 286$ |
| 分块重排加尾声内联 | 6 | 0.0 | $MN = 143$ |
:::

非整除尺寸按因子 4 拆分重排为六层循环后与朴素循环零误差一致。启用尾声内联后片外写回减半，彻底省去中间矩阵落地。

## 归约轴分解释放窄空间维长归约并行度

![](fig/rfactor_parallel.svg){width=64%}

在大模型单请求自回归解码（$M = 1$）的通用矩阵向量乘中，空间轴过窄而归约维 $K$ 长达数千至上万，仅切分空间轴会令绝大多数计算核心闲置。先调用 `split(k, 32)` 再施加 `rfactor` 引入片上部分和数组 `C_rf`，即可把内层归约子轴升格为 32 路无锁并发空间轴并衔接线程束树状短归约。

## 循环携带依赖与距离向量合法性判据

<!-- 大纲 循环依赖与多面体合法性 -->

::: {.并排 left=55%}
```python
def analyze_loop_legality(num_loops, distance_vectors):
    """依据循环携带依赖的距离向量，判定各层可否直接并行以及相邻两层可否交换。"""
    can_parallel = [
        not any(all(d[p] == 0 for p in range(k)) and d[k] > 0 for d in distance_vectors)
        for k in range(num_loops)
    ]
    can_swap_adj = []
    for k in range(num_loops - 1):
        swapped_vecs = [d[:k] + (d[k + 1], d[k]) + d[k + 2:] for d in distance_vectors]
        swap_ok = all(next((v for v in sv if v != 0), 0) >= 0 for sv in swapped_vecs)
        can_swap_adj.append(swap_ok)
    return {"can_parallel": can_parallel, "can_swap_adj": can_swap_adj}
```

| 距离向量集合 | 外层并行 | 内层并行 | 交换层 |
| --- | --- | --- | --- |
| 空集（独立） | 合法 | 合法 | 合法 |
| $\{(1, 0)\}$ | 禁止 | 合法 | 合法 |
| $\{(1, -1)\}$ | 禁止 | 合法 | 禁止 |
| $\{(1, 0), (0, 1)\}$ | 禁止 | 禁止 | 合法 |
:::

原程序跨迭代依赖距离向量必定字典序严格为正。单层无携带依赖方可无同步并行，置换后保持字典序为正则保证循环交换保义。

## 二维波前依赖与多面体仿射倾斜变换

![](fig/dependence_polyhedral.svg){width=64%}

携带距离向量 $(1, -1)$ 的反斜向循环在交换内外层后会翻转为 $(-1, 1)$ 并倒置先写后读真依赖次序。面对双轴均携带依赖的二维波前网格，多面体模型施加仿射倾斜变换 $t = i + j, p = i$ 使外层逻辑时间步 $t$ 独自承担全部跨步依赖，解锁每个时间切片内部同列节点的全并行执行。

## 波前倾斜并行推进实现与多面体工程边界

::: {.并排 left=55%}
```python
def run_wavefront_skewed_2d(init_grid):
    """通过多面体仿射倾斜变换 t = i + j, p = i 并行推进二维波前依赖循环。"""
    rows, cols = len(init_grid), len(init_grid[0])
    grid = [list(r) for r in init_grid]
    for t in range(2, rows + cols - 1):
        p_range = range(max(1, t - cols + 1), min(rows - 1, t - 1) + 1)
        # 同一时间步 t 内各点 p 彼此无依赖，同时读取上一波前算出新值
        updates = {(p, t - p): 0.5 * (grid[p - 1][t - p] + grid[p][t - p - 1]) for p in p_range}
        for (i, j), val in updates.items():
            grid[i][j] = val
    return grid
```

| 多面体规划局限 | 深度学习编译挑战 |
| --- | --- |
| 高维指数复杂度 | 多级融合分块易致分钟级编译停顿 |
| 仿射下标受限 | `gather` 与专家路由属动态寻址 |
| 线性目标失真 | 难刻画存储体冲突与张量核心排布 |
:::

仿射倾斜后同一时间步内各节点并发更新结果与串行循环零误差一致。现代编译器将多面体检验用于合法校验，上层寻优交由统计搜索。

## 参数化模板自动调优与统计代理代价模型

<!-- 大纲 自动调优与无模板自动调度 -->

![](fig/autotvm_loop.svg){width=64%}

单算子在多级存储切分、轴排列与展开深度上的合法组合可达千万量级，逐一上卡实测耗时难以承受。AutoTVM 从循环语法树提取静态访存与并发特征，采用成对排序损失训练 GBDT 代理代价模型配合并行模拟退火毫秒级初筛，每轮仅将数十个高分候选送入隔离真机实测并回填重训。

## 片上容量硬约束评分与模拟退火参数搜索

::: {.并排 left=55%}
```python
def estimate_tiled_matmul_score(M, N, K, cfg, sram_limit_bytes=65536, elem_bytes=2):
    """在片上缓存硬约束下估算分块矩阵乘法的有效吞吐评分，超限配置返回零分。"""
    bm, bn, bk, unroll = cfg["BM"], cfg["BN"], cfg["BK"], cfg["unroll"]
    sram_bytes = (bm * bk + bk * bn) * elem_bytes
    if sram_bytes > sram_limit_bytes or bm * bn > 16384:
        return 0.0
    tiles_m, tiles_n = math.ceil(M / bm), math.ceil(N / bn)
    hbm_read_bytes = tiles_m * tiles_n * (bm * K + K * bn) * elem_bytes
    hbm_total_bytes = hbm_read_bytes + M * N * elem_bytes
    arith_intensity = (2.0 * M * N * K) / hbm_total_bytes
    fill_eff = (M * N) / (tiles_m * bm * tiles_n * bn)
    vec_gain = 1.15 if (bn % 16 == 0) else (1.05 if (bn % 8 == 0) else 0.85)
    unroll_gain = 1.0 + 0.06 * min(unroll, 4) - (0.18 if unroll > 8 else 0.0)
    return round(arith_intensity * fill_eff * vec_gain * unroll_gain, 4)
```

```python
def simulated_annealing_autotune(candidates, score_fn, budget=28, seed=42):
    """使用模拟退火在离散候选调度空间内以有限评估预算搜索高吞吐分块配置。"""
    rng = random.Random(seed)
    curr_idx = rng.randrange(len(candidates))
    curr_score = score_fn(candidates[curr_idx])
    best_cfg, best_score = candidates[curr_idx], curr_score
    temp = 6.0
    for _ in range(budget - 1):
        step = rng.choice([-64, -16, -4, -1, 1, 4, 16, 64])
        next_idx = (curr_idx + step) % len(candidates)
        next_score = score_fn(candidates[next_idx])
        delta = next_score - curr_score
        if delta >= 0 or rng.random() < math.exp(delta / max(temp, 0.05)):
            curr_idx, curr_score = next_idx, next_score
            if curr_score > best_score:
                best_cfg, best_score = candidates[curr_idx], curr_score
        temp *= 0.88
    return best_cfg, best_score
```
:::

超限分块被容量硬约束剔除为零分。模拟退火以 28 次评估预算在 256 组候选中命中 $128 \times 128 \times 64$ 最优配置，得分提升逾 45 倍。

## 无模板草图演化自动调度与动态形状分桶

![](fig/ansor_sketch_search.svg){width=64%}

Ansor 与 MetaSchedule 免除人工编写模板，直接由静态结构规则从任意融合子图派生 `SSRSRS` 多级分块草图，经原语变换轨迹交叉变异发掘跨算子深层内联，并按整网延迟下降梯度将真机测速配额优先倾斜给高频瓶颈子图。针对在线推理动态跳变的批大小，编译器结合符号形状 TensorIR 与 2 的幂次形状桶区间分派表在微秒级选取特化核函数。
