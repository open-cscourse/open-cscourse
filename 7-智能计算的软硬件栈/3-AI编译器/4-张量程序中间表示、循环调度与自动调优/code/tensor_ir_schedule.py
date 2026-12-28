"""7.3.4 张量程序中间表示、循环调度与自动调优教学示意实现（纯 Python 标准库）。"""
import math
import random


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


def execute_scheduled_matmul_relu(a_mat, b_mat, bias, sched, inline_epilogue=False):
    """按调度后的多重循环嵌套次序执行矩阵乘加偏置与 ReLU，并统计片外全局写回元素数。"""
    M = sched["bounds"]["i"]
    N = sched["bounds"]["j"]
    K = sched["bounds"]["k"]
    splits = sched["splits"]
    c_buf = [[0.0 for _ in range(N)] for _ in range(M)]
    env = {}

    def resolve_coord(axis):
        if axis in splits:
            return env[axis + "_o"] * splits[axis] + env[axis + "_i"]
        return env[axis]

    def walk(depth):
        if depth == len(sched["loops"]):
            i, j, k = resolve_coord("i"), resolve_coord("j"), resolve_coord("k")
            if i < M and j < N and k < K:
                c_buf[i][j] += a_mat[i][k] * b_mat[k][j]
            return
        loop_var, extent = sched["loops"][depth]
        for val in range(extent):
            env[loop_var] = val
            walk(depth + 1)

    walk(0)
    if inline_epilogue:
        # 尾声算子内联到分块累加写回阶段，中间结果 C 不落地片外显存，仅写回最终输出 Y
        y_buf = [
            [max(0.0, c_buf[i][j] + bias[j]) for j in range(N)]
            for i in range(M)
        ]
        global_writes = M * N
    else:
        # 未内联时先将完整中间矩阵 C 写回片外显存，再启动独立循环写出 Y
        y_buf = [[0.0 for _ in range(N)] for _ in range(M)]
        for i in range(M):
            for j in range(N):
                y_buf[i][j] = max(0.0, c_buf[i][j] + bias[j])
        global_writes = 2 * M * N
    return y_buf, global_writes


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


def run_antidiag_loop(init_grid, swap_loops=False):
    """在携带距离向量 (1, -1) 依赖的二维网格上对比原序合法执行与非法交换内外层的结果。"""
    rows = len(init_grid)
    cols = len(init_grid[0])
    grid = [list(r) for r in init_grid]
    if not swap_loops:
        for i in range(1, rows):
            for j in range(0, cols - 1):
                grid[i][j] = grid[i - 1][j + 1] + 1.0
    else:
        for j in range(0, cols - 1):
            for i in range(1, rows):
                grid[i][j] = grid[i - 1][j + 1] + 1.0
    return grid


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
