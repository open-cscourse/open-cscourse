# 张量程序中间表示、循环调度与自动调优

## 本节逻辑脉络与核心问题

<!-- 大纲 计算调度分离与张量程序表示 -->

![](fig/roadmap.svg){width=74%}

同一融合子图在异构硬件上存在成千上万种循环顺序且性能悬殊。本节依次剖析计算调度分离与 TensorIR、循环变换原语、依赖与多面体合法性以及两代学习式自动寻优。

## 计算与调度分离架构及 TensorIR 块契约

![](fig/compute_schedule_ir.svg){width=74%}

张量表达式以无副作用纯函数声明“算什么”，TensorIR 引入局部块迭代元与显式读写域契约隔离内外层，支持毫秒级增量合法性校验与多目标硬件调度派生。

## 循环分块重排与跨算子计算位置内联

<!-- 大纲 循环变换与硬件映射原语 -->

![](fig/loop_primitives.svg){width=75%}

拆分配合跨维重排构造驻留片上缓存的二维小块遍历并保证连续访存；计算位置移动与算子内联将片外全局中间张量折叠为片上微块乃至零缓冲原地代换。

## 显式循环轴拆分重排与硬件并行归约分解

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

拆分与重排在无需修改上层计算定义的前提下将三维循环扩展为多级分块树，再串联线程绑定、短向量化、定长展开以及释放长归约维并行度的归约轴分解原语。

## 循环携带依赖与距离向量合法性判定

<!-- 大纲 循环依赖与多面体合法性分析 -->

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

原程序跨迭代依赖的距离向量必定字典序为正；单层无携带依赖方可无同步并行，置换后全体距离向量保持字典序为正则保证循环交换严格保义。

## 二维波前依赖网格与多面体仿射倾斜变换

![](fig/dependence_polyhedral.svg){width=73%}

方向 `(<, >)` 交换后翻转读写次序故非法；面对双轴携带依赖的二维波前网格，多面体模型施加仿射倾斜变换 $t = i + j, p = i$ 在每个逻辑时间步内解锁内层全并行。

## 波前倾斜并行推进与多面体工程边界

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

倾斜后同一时间步 $t$ 内各点读取旧波前并独立更新；纯多面体整数规划在高维融合编译耗时、非仿射动态寻址与硬件非线性建模上存在工程边界。

## 两代学习式自动调优与自动调度闭环对比

<!-- 大纲 自动调优与无模板自动调度 -->

![](fig/autotune_evolution.svg){width=73%}

第一代 AutoTVM 依托人工调度模板与梯度树代价模型初筛；第二代 Ansor 与 MetaSchedule 自动派生高层草图并演化原语变换轨迹，按梯度动态分配整网测速预算。

## 片上容量约束评分与模拟退火参数搜索

::: {.并排 left=50%}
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

代价模型先剔除超出片上缓存上限的分块，模拟退火在离散参数网格上以约一成评估预算锁定全局最优高吞吐配置。
