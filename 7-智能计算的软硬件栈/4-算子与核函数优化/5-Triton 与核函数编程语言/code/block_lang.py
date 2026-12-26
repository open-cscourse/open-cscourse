"""7.4.5 Triton 与核函数编程语言配套可执行示意代码（纯 Python 标准库实现）。

包含五部分可执行模型与验证，全部由 test.py 自动核验：
1. 块级单程序多数据（Blocked SPMD）执行模型与带边界掩码的一维向量加法、融合行级 Softmax。
2. 二维分块矩阵乘法（带 K 维累加与边界掩码）的块级执行模拟。
3. 块到线程的布局映射（连续合并访存布局与共享内存异或无冲突布局 Swizzle 对比）。
4. 自动调优配置搜索、片上共享内存容量约束过滤与启发式剪枝。
5. 大模型与智能体生成核函数的多形状正确性校验、反作弊检查与 fast_p 指标评测。
"""
import math


# ---------- 1. 块级 SPMD 执行模型与带掩码向量加法、行级融合 Softmax ----------

def arange(start, end):
    """生成半开区间 [start, end) 的块内连续偏移向量。"""
    return list(range(start, end))


def block_load(buf, offsets, mask, other=0.0):
    """按偏移向量与布尔掩码从全局缓冲区安全加载一个数据块，越界通道填默认值。"""
    return [buf[idx] if m else other for idx, m in zip(offsets, mask)]


def block_store(buf, offsets, values, mask):
    """按偏移向量与布尔掩码将一个数据块安全写回全局缓冲区，自动跳过越界通道。"""
    for idx, val, m in zip(offsets, values, mask):
        if m:
            buf[idx] = val


def vector_add_block_kernel(x_buf, y_buf, out_buf, n_elements, block_size, pid):
    """单个块级程序实例执行一段长度为 block_size 的带掩码向量加法。"""
    block_start = pid * block_size
    offsets = [block_start + i for i in arange(0, block_size)]
    mask = [idx < n_elements for idx in offsets]
    x_tile = block_load(x_buf, offsets, mask, other=0.0)
    y_tile = block_load(y_buf, offsets, mask, other=0.0)
    out_tile = [a + b for a, b in zip(x_tile, y_tile)]
    block_store(out_buf, offsets, out_tile, mask)


def launch_1d_grid(num_programs, kernel_fn, *args):
    """在一维启动网格上依次调度所有相互独立的块级程序实例。"""
    for pid in range(num_programs):
        kernel_fn(*args, pid)


def fused_row_softmax_kernel(x_buf, out_buf, n_cols, block_size, row_pid):
    """单个程序实例在片上一次完成整行加载、最大值平移、指数归约与写回。"""
    row_base = row_pid * n_cols
    col_offs = arange(0, block_size)
    mask = [c < n_cols for c in col_offs]
    global_offs = [row_base + c for c in col_offs]
    row = block_load(x_buf, global_offs, mask, other=-float("inf"))
    row_max = max(row)
    exps = [math.exp(v - row_max) if m else 0.0 for v, m in zip(row, mask)]
    denom = sum(exps)
    probs = [e / denom for e in exps]
    block_store(out_buf, global_offs, probs, mask)


# ---------- 2. 二维分块矩阵乘法核函数模拟 ----------

def matmul_block_kernel(a_buf, b_buf, c_buf, M, N, K, pid_m, pid_n, BM, BN, BK):
    """计算输出矩阵中坐标为 (pid_m, pid_n)、尺寸为 BM x BN 的单个输出分块。"""
    offs_m = [pid_m * BM + i for i in range(BM)]
    offs_n = [pid_n * BN + j for j in range(BN)]
    acc = [[0.0 for _ in range(BN)] for _ in range(BM)]
    for k0 in range(0, K, BK):
        offs_k = [k0 + p for p in range(BK)]
        a_tile = [
            [a_buf[m * K + k] if (m < M and k < K) else 0.0 for k in offs_k]
            for m in offs_m
        ]
        b_tile = [
            [b_buf[k * N + n] if (k < K and n < N) else 0.0 for n in offs_n]
            for k in offs_k
        ]
        for i in range(BM):
            for j in range(BN):
                acc[i][j] += sum(a_tile[i][p] * b_tile[p][j] for p in range(BK))
    for i, m in enumerate(offs_m):
        for j, n in enumerate(offs_n):
            if m < M and n < N:
                c_buf[m * N + n] = acc[i][j]


# ---------- 3. 块到线程布局与共享内存 Swizzle 消除存储体冲突 ----------

def shared_bank_conflicts(num_lanes, row_stride, use_swizzle=False, num_banks=32):
    """统计单条线程束按列读取二维共享内存第 0 列时落入同一存储体的最大冲突路数。"""
    bank_hits = {}
    for lane in range(num_lanes):
        row = lane
        # 开启异或交错重排后，第 row 行的逻辑第 0 列映射到物理列 (0 ^ (row % num_banks))
        col = (0 ^ (row % num_banks)) if use_swizzle else 0
        word_addr = row * row_stride + col
        bank = word_addr % num_banks
        bank_hits[bank] = bank_hits.get(bank, 0) + 1
    return max(bank_hits.values())


# ---------- 4. 自动调优配置过滤与代价估算 ----------

def filter_and_score_configs(M, N, K, candidates, sram_limit_bytes=98304, elem_bytes=2):
    """过滤超出硬件片上共享内存上限的非法分块配置，并估算有效吞吐评分。"""
    valid = []
    for cfg in candidates:
        bm, bn, bk = cfg["BM"], cfg["BN"], cfg["BK"]
        stages = cfg["num_stages"]
        sram_need = stages * (bm * bk + bk * bn) * elem_bytes
        if sram_need > sram_limit_bytes:
            continue
        tiles_m = math.ceil(M / bm)
        tiles_n = math.ceil(N / bn)
        fill_ratio = (M * N) / (tiles_m * bm * tiles_n * bn)
        arithmetic_intensity = (2.0 * bm * bn * bk) / ((bm * bk + bk * bn) * elem_bytes)
        pipeline_gain = 1.0 + 0.12 * min(stages - 1, 3)
        score = arithmetic_intensity * fill_ratio * pipeline_gain
        valid.append((round(score, 3), sram_need, cfg))
    valid.sort(key=lambda item: item[0], reverse=True)
    return valid


# ---------- 5. 智能体生成核函数的验证闭环与 fast_p 评测 ----------

def evaluate_generated_kernel(candidate_fn, ref_fn, test_inputs, baseline_ms, cand_ms,
                              uses_forbidden_call=False, speedup_p=1.0, tol=1e-5):
    """校验候选核函数是否不含违规调用、在多组形状上数值精确，并判定是否达标 fast_p。"""
    if uses_forbidden_call:
        return {"correct": False, "speedup": 0.0, "fast_p": False, "reason": "forbidden_call"}
    for inp in test_inputs:
        out_cand = candidate_fn(inp)
        out_ref = ref_fn(inp)
        if len(out_cand) != len(out_ref):
            return {"correct": False, "speedup": 0.0, "fast_p": False, "reason": "shape_mismatch"}
        for u, v in zip(out_cand, out_ref):
            if math.isnan(u) or abs(u - v) > tol:
                return {"correct": False, "speedup": 0.0, "fast_p": False, "reason": "value_error"}
    speedup = baseline_ms / cand_ms
    return {"correct": True, "speedup": round(speedup, 3), "fast_p": speedup > speedup_p, "reason": "ok"}
