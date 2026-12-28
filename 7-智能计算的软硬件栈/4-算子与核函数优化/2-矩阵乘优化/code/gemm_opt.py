"""7.4.2 矩阵乘优化配套教学模型（纯 Python 标准库实现）。

涵盖朴素与共享内存加寄存器双层分块访存统计、分组矩阵乘统一网格映射、
二级缓存分组重排调度、Split-K 与 Stream-K 切分、环形满空屏障状态机验证以及混合精度数值校验。
"""
import math


def naive_gemm_with_stats(a_buf, b_buf, M, N, K):
    """按朴素三重循环执行矩阵乘，统计无片上缓存复用时的全局显存元素读取总次数。"""
    c_buf = [0.0] * (M * N)
    hbm_reads = 0
    for i in range(M):
        for j in range(N):
            acc = 0.0
            for k in range(K):
                # 每次乘加均从片外全局显存读取 1 个左矩阵元素与 1 个右矩阵元素
                acc += a_buf[i * K + k] * b_buf[k * N + j]
                hbm_reads += 2
            c_buf[i * N + j] = acc
    return c_buf, {"hbm_reads": hbm_reads}


def hierarchical_tiled_gemm(a_buf, b_buf, M, N, K, BM, BN, BK, TM, TN):
    """模拟线程块共享内存分块嵌套线程二维外积寄存器分块，精确统计两级读取次数。"""
    c_buf = [0.0] * (M * N)
    hbm_reads = 0
    sram_reads = 0
    for bm0 in range(0, M, BM):
        bm_eff = min(BM, M - bm0)
        for bn0 in range(0, N, BN):
            bn_eff = min(BN, N - bn0)
            block_acc = [[0.0] * bn_eff for _ in range(bm_eff)]
            for bk0 in range(0, K, BK):
                bk_eff = min(BK, K - bk0)
                # 第一层由线程块协作从全局显存合并读取有效子块装入片上共享内存
                s_a = [[a_buf[(bm0 + r) * K + (bk0 + p)] for p in range(bk_eff)] for r in range(bm_eff)]
                s_b = [[b_buf[(bk0 + p) * N + (bn0 + c)] for c in range(bn_eff)] for p in range(bk_eff)]
                hbm_reads += bm_eff * bk_eff + bk_eff * bn_eff
                # 第二层在每个寄存器微块上沿当前归约步长执行二维外积更新
                for tm0 in range(0, bm_eff, TM):
                    tm_eff = min(TM, bm_eff - tm0)
                    for tn0 in range(0, bn_eff, TN):
                        tn_eff = min(TN, bn_eff - tn0)
                        for p in range(bk_eff):
                            reg_a = [s_a[tm0 + ir][p] for ir in range(tm_eff)]
                            reg_b = [s_b[p][tn0 + ic] for ic in range(tn_eff)]
                            sram_reads += tm_eff + tn_eff
                            for ir in range(tm_eff):
                                for ic in range(tn_eff):
                                    block_acc[tm0 + ir][tn0 + ic] += reg_a[ir] * reg_b[ic]
            for r in range(bm_eff):
                for c in range(bn_eff):
                    c_buf[(bm0 + r) * N + (bn0 + c)] = block_acc[r][c]
    return c_buf, {"hbm_reads": hbm_reads, "sram_reads": sram_reads}


def grouped_gemm_unified_grid(problems, BM, BN):
    """将多组尺寸不等的矩阵乘展平为单次启动的统一虚拟分块网格并完成计算。"""
    tile_table, outputs = [], []
    for g_idx, (a_g, b_g, m_g, n_g, k_g) in enumerate(problems):
        outputs.append([0.0] * (m_g * n_g))
        for pm in range(math.ceil(m_g / BM)):
            for pn in range(math.ceil(n_g / BN)):
                tile_table.append((g_idx, pm, pn))
    for g_idx, pm, pn in tile_table:
        a_g, b_g, m_g, n_g, k_g = problems[g_idx]
        for r in range(pm * BM, min((pm + 1) * BM, m_g)):
            for c in range(pn * BN, min((pn + 1) * BN, n_g)):
                outputs[g_idx][r * n_g + c] = sum(a_g[r * k_g + k] * b_g[k * n_g + c] for k in range(k_g))
    return outputs, len(tile_table)


def l2_grouped_tile_schedule(grid_m, grid_n, group_m):
    """将一维线程块编号重排为按 group_m 行分组的二维输出分块坐标序列。"""
    coords = []
    num_pid_in_group = group_m * grid_n
    for pid in range(grid_m * grid_n):
        group_id = pid // num_pid_in_group
        first_pid_m = group_id * group_m
        group_size_m = min(grid_m - first_pid_m, group_m)
        in_group = pid % num_pid_in_group
        pid_m = first_pid_m + (in_group % group_size_m)
        pid_n = in_group // group_size_m
        coords.append((pid_m, pid_n))
    return coords


def count_wave_unique_strips(coords, wave_size):
    """统计首批并发波次的 wave_size 个线程块合计需要拉取的不同输入行列分块带数。"""
    wave = coords[:wave_size]
    unique_a_rows = {m for m, _ in wave}
    unique_b_cols = {n for _, n in wave}
    return len(unique_a_rows) + len(unique_b_cols)


def split_k_gemm(a_buf, b_buf, M, N, K, BM, BN, split_k):
    """沿归约维 K 均匀切分为 split_k 段并行计算部分和，再经归约合并为最终输出矩阵。"""
    grid_m = math.ceil(M / BM)
    grid_n = math.ceil(N / BN)
    k_slice = math.ceil(K / split_k)
    partials = [[0.0] * (M * N) for _ in range(split_k)]
    for pid_k in range(split_k):
        k_start = pid_k * k_slice
        k_end = min(K, k_start + k_slice)
        for pm in range(grid_m):
            for pn in range(grid_n):
                for r in range(pm * BM, min((pm + 1) * BM, M)):
                    for c in range(pn * BN, min((pn + 1) * BN, N)):
                        partials[pid_k][r * N + c] = sum(
                            a_buf[r * K + k] * b_buf[k * N + c] for k in range(k_start, k_end)
                        )
    c_out = [sum(partials[s][idx] for s in range(split_k)) for idx in range(M * N)]
    return c_out, split_k * grid_m * grid_n


def stream_k_partition(grid_m, grid_n, k_tiles, num_sms):
    """将全局所有乘加迭代步均匀摊派给常驻处理器，并统计跨处理器共享的边界输出块数。"""
    total_iters = grid_m * grid_n * k_tiles
    base = total_iters // num_sms
    rem = total_iters % num_sms
    assignments = []
    cursor = 0
    tile_owners = {}
    for sm in range(num_sms):
        span = base + (1 if sm < rem else 0)
        start, end = cursor, cursor + span
        assignments.append((start, end))
        for it in range(start, end):
            out_tile = it // k_tiles
            tile_owners.setdefault(out_tile, set()).add(sm)
        cursor = end
    shared_tiles = sum(1 for owners in tile_owners.values() if len(owners) > 1)
    return assignments, shared_tiles


def step_ring_slot(st, op, phase):
    """校验单个环形槽位在一次满空屏障等待或到达事件下的状态与奇偶相位转移。"""
    if op == "wait_empty" and st["mode"] == "EMPTY" and st["empty_p"] != phase:
        st["p_ready"] = True
    elif op == "produce_arrive_full" and st["mode"] == "EMPTY" and st["p_ready"]:
        st.update(mode="FULL", full_p=st["full_p"] ^ 1, p_ready=False)
    elif op == "wait_full" and st["mode"] == "FULL" and st["full_p"] != phase:
        st["c_ready"] = True
    elif op == "consume_arrive_empty" and st["mode"] == "FULL" and st["c_ready"]:
        st.update(mode="EMPTY", empty_p=st["empty_p"] ^ 1, c_ready=False)
    else:
        return False
    return True


def verify_ring_trace(num_stages, events):
    """用有限状态机校验环形多缓冲满空双屏障与奇偶相位翻转事件序列的并发安全性。"""
    slots = [{"mode": "EMPTY", "full_p": 0, "empty_p": 1, "p_ready": False, "c_ready": False}
             for _ in range(num_stages)]
    in_flight = 0
    for idx, (op, s, phase) in enumerate(events):
        if not step_ring_slot(slots[s], op, phase):
            return {"ok": False, "step": idx, "error": op + "_violation"}
        in_flight += (1 if op == "produce_arrive_full" else -1 if op == "consume_arrive_empty" else 0)
        if not (0 <= in_flight <= num_stages):
            return {"ok": False, "step": idx, "error": "bounded_lag_violation"}
    return {"ok": True, "in_flight": in_flight, "error": "none"}


def build_ring_trace(num_stages, num_steps, bug=None):
    """生成指定槽位数与总步数的生产者消费者交错事件序列，可按需注入三类典型同步缺陷。"""
    events = []
    consumed = 0
    for step in range(num_steps):
        if step >= num_stages:
            c_slot = consumed % num_stages
            c_wait_phase = (consumed // num_stages) % 2
            if bug != "skip_wait_full":
                events.append(("wait_full", c_slot, c_wait_phase))
            events.append(("consume_arrive_empty", c_slot, c_wait_phase))
            consumed += 1
        p_slot = step % num_stages
        p_wait_phase = (step // num_stages) % 2
        if bug == "no_phase_flip":
            p_wait_phase = 0
        if bug != "skip_wait_empty":
            events.append(("wait_empty", p_slot, p_wait_phase))
        events.append(("produce_arrive_full", p_slot, p_wait_phase))
    while consumed < num_steps:
        c_slot = consumed % num_stages
        c_wait_phase = (consumed // num_stages) % 2
        if bug != "skip_wait_full":
            events.append(("wait_full", c_slot, c_wait_phase))
        events.append(("consume_arrive_empty", c_slot, c_wait_phase))
        consumed += 1
    return events


def verify_gemm_numerical(c_cand, a_vals, b_vals, M, N, K, unit_roundoff, abs_floor=1e-5):
    """以双精度浮点参考积为基准，结合归约维长度 K 校验混合精度矩阵乘的数值误差上界。"""
    c_ref = [sum(float(a_vals[i * K + k]) * float(b_vals[k * N + j]) for k in range(K))
             for i in range(M) for j in range(N)]
    rel_bound = 4.0 * math.sqrt(K) * unit_roundoff
    diff_sq, ref_sq = 0.0, 0.0
    for cand_v, ref_v in zip(c_cand, c_ref):
        if math.isnan(cand_v) or math.isinf(cand_v):
            return {"ok": False, "reason": "nan_or_inf", "rel_frob": float("inf")}
        err = abs(cand_v - ref_v)
        if err > abs_floor + rel_bound * abs(ref_v):
            return {"ok": False, "reason": "elem_exceeded", "rel_frob": float("inf")}
        diff_sq, ref_sq = diff_sq + err * err, ref_sq + ref_v * ref_v
    rel_frob = math.sqrt(diff_sq) / max(math.sqrt(ref_sq), 1e-12)
    return {"ok": rel_frob <= rel_bound, "reason": "ok", "rel_frob": rel_frob}
