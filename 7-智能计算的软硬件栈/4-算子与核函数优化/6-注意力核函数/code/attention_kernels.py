"""7.4.6 注意力核函数教学示意实现（仅依赖 Python 标准库）。

涵盖标准注意力与片外显存访存计数、支持因果掩码整块跳过的分块在线 Softmax
FlashAttention 前向核函数、面向单查询长上下文解码的 Flash-Decoding 切分与
对数指数和合并、分组查询注意力（GQA）头组打包算术强度核算、变长因果分块动态
负载均衡调度，以及跨归约边界融合与有限域概率指纹等价校验。
"""
import math


def standard_attention_with_io(Q, K, V, causal=False):
    """按标准三步流程实例化 N_q x N_kv 注意力矩阵并统计片外显存读写元素总数。"""
    n_q, d = len(Q), len(Q[0])
    n_kv = len(K)
    scale = 1.0 / math.sqrt(d)

    # 第一步从片外显存读取 Q 与 K，计算并写回完整分数矩阵 S
    S = [[0.0] * n_kv for _ in range(n_q)]
    for i in range(n_q):
        for j in range(n_kv):
            if causal and j > i:
                S[i][j] = -float("inf")
            else:
                S[i][j] = sum(Q[i][p] * K[j][p] for p in range(d)) * scale

    # 第二步从片外显存读回 S，逐行计算数值稳定 Softmax 并写回概率矩阵 P
    P = [[0.0] * n_kv for _ in range(n_q)]
    for i in range(n_q):
        row_max = max(S[i])
        exps = [math.exp(v - row_max) for v in S[i]]
        row_sum = sum(exps)
        for j in range(n_kv):
            P[i][j] = exps[j] / row_sum

    # 第三步从片外显存读回 P 与 V，计算并写回最终输出矩阵 O
    O = [[0.0] * d for _ in range(n_q)]
    for i in range(n_q):
        for p in range(d):
            O[i][p] = sum(P[i][j] * V[j][p] for j in range(n_kv))

    # 汇总三步读写元素总数，其中 S 与 P 共产生 4 * n_q * n_kv 次片外显存传输
    hbm_elems = (n_q * d + n_kv * d + n_q * n_kv) + (2 * n_q * n_kv) + (n_q * n_kv + n_kv * d + n_q * d)
    return O, {"hbm_elems": hbm_elems, "skipped_tiles": 0}


def online_softmax_tile_step(m_old, l_old, o_old, scores, v_tile):
    """在单个查询行上结合当前键值分块分数执行一步在线 Softmax 与部分输出重缩放。"""
    m_tile = max(scores)
    if m_tile == -float("inf"):
        return m_old, l_old, o_old
    m_new = max(m_old, m_tile)
    alpha = math.exp(m_old - m_new) if m_old > -float("inf") else 0.0
    p_row = [math.exp(s - m_new) for s in scores]
    l_new = alpha * l_old + sum(p_row)
    o_new = [
        alpha * o_old[p] + sum(p_row[c] * v_tile[c][p] for c in range(len(scores)))
        for p in range(len(o_old))
    ]
    return m_new, l_new, o_new


def flash_attention_tiled(Q, K, V, br, bc, causal=False):
    """外层遍历查询分块、内层流式扫描键值分块的单遍在线 Softmax 注意力核函数。"""
    n_q, d = len(Q), len(Q[0])
    n_kv = len(K)
    scale = 1.0 / math.sqrt(d)
    O = [[0.0] * d for _ in range(n_q)]
    hbm_elems = 0
    skipped_tiles = 0

    for q_start in range(0, n_q, br):
        q_end = min(q_start + br, n_q)
        cur_br = q_end - q_start
        q_tile = [Q[q_start + r][:] for r in range(cur_br)]
        hbm_elems += cur_br * d
        m_i = [-float("inf")] * cur_br
        l_i = [0.0] * cur_br
        o_acc = [[0.0] * d for _ in range(cur_br)]

        for k_start in range(0, n_kv, bc):
            if causal and k_start > q_end - 1:
                skipped_tiles += 1
                continue
            k_end = min(k_start + bc, n_kv)
            cur_bc = k_end - k_start
            k_tile = [K[k_start + c][:] for c in range(cur_bc)]
            v_tile = [V[k_start + c][:] for c in range(cur_bc)]
            hbm_elems += 2 * cur_bc * d
            is_diag_tile = causal and (k_end - 1 > q_start)

            for r in range(cur_br):
                global_r = q_start + r
                scores = [
                    -float("inf") if (is_diag_tile and k_start + c > global_r)
                    else sum(q_tile[r][p] * k_tile[c][p] for p in range(d)) * scale
                    for c in range(cur_bc)
                ]
                m_i[r], l_i[r], o_acc[r] = online_softmax_tile_step(
                    m_i[r], l_i[r], o_acc[r], scores, v_tile
                )

        # 所有键值分块扫描完毕后，统一除以最终指数和并一次性写回片外显存
        for r in range(cur_br):
            inv_l = 1.0 / l_i[r]
            for p in range(d):
                O[q_start + r][p] = o_acc[r][p] * inv_l
        hbm_elems += cur_br * d

    return O, {"hbm_elems": hbm_elems, "skipped_tiles": skipped_tiles}


def merge_flash_decoding_splits(partials):
    """按对数指数和状态精确合并多个键值段算出的 (O_k, m_k, l_k)。"""
    d = len(partials[0][0])
    lses = [m_k + math.log(l_k) for _, m_k, l_k in partials]
    m_all = max(lses)
    lse_all = m_all + math.log(sum(math.exp(v - m_all) for v in lses))
    out = [0.0] * d
    for (o_k, _, _), lse_k in zip(partials, lses):
        w = math.exp(lse_k - lse_all)
        for p in range(d):
            out[p] += w * o_k[p]
    return out


def flash_decoding_split_kv(q_vec, K, V, num_splits, bc):
    """面向单查询解码沿键值序列维并行切分扫描，再归约合并各段局部结果。"""
    n_kv, d = len(K), len(q_vec)
    scale = 1.0 / math.sqrt(d)
    chunk = math.ceil(n_kv / num_splits)
    partials = []

    for s in range(num_splits):
        s_start = s * chunk
        s_end = min(s_start + chunk, n_kv)
        if s_start >= s_end:
            break
        m_loc = -float("inf")
        l_loc = 0.0
        o_num = [0.0] * d
        for k0 in range(s_start, s_end, bc):
            k1 = min(k0 + bc, s_end)
            scores = [
                sum(q_vec[p] * K[c][p] for p in range(d)) * scale
                for c in range(k0, k1)
            ]
            m_tile = max(scores)
            m_new = max(m_loc, m_tile)
            alpha = math.exp(m_loc - m_new) if m_loc > -float("inf") else 0.0
            p_vals = [math.exp(v - m_new) for v in scores]
            l_loc = alpha * l_loc + sum(p_vals)
            for p in range(d):
                pv = sum(p_vals[idx] * V[k0 + idx][p] for idx in range(k1 - k0))
                o_num[p] = alpha * o_num[p] + pv
            m_loc = m_new
        o_norm = [v / l_loc for v in o_num]
        partials.append((o_norm, m_loc, l_loc))

    return merge_flash_decoding_splits(partials)


def gqa_packed_arithmetic_intensity(n_qh, n_kvh, bc, d, elem_bytes=2):
    """对比解码阶段单个键值块上逐头计算与 GQA 头组打包的算术强度。"""
    g = n_qh // n_kvh
    flops = 2 * (2 * g * bc * d)
    unpacked_b = g * (2 * d + 2 * bc * d) * elem_bytes
    packed_b = (2 * g * d + 2 * bc * d) * elem_bytes
    return {
        "group_size": g,
        "unpacked_ai": round(flops / unpacked_b, 3),
        "packed_ai": round(flops / packed_b, 3),
    }


def schedule_causal_work_tiles(seq_lens, br, bc, num_sms):
    """对比变长因果注意力分块在顺序静态分配与按工作量降序动态派发下的负载峰值。"""
    work_costs = []
    for seq_len in seq_lens:
        num_q_tiles = math.ceil(seq_len / br)
        for q_blk in range(num_q_tiles):
            q_end = min((q_blk + 1) * br, seq_len)
            # 因果掩码下第 q_blk 个查询块仅需扫描列起点不超过 q_end - 1 的键值分块
            active_kv_tiles = math.ceil(q_end / bc)
            work_costs.append(active_kv_tiles)

    # 朴素顺序轮转分配容易使长序列底部重负载分块扎堆落在少数计算核心上
    naive_loads = [0] * num_sms
    for idx, cost in enumerate(work_costs):
        naive_loads[idx % num_sms] += cost

    # 按有效键值块数降序排列并动态派发给当前累计负载最轻的计算核心
    dynamic_loads = [0] * num_sms
    for cost in sorted(work_costs, reverse=True):
        lightest_sm = min(range(num_sms), key=lambda s: dynamic_loads[s])
        dynamic_loads[lightest_sm] += cost

    return {"naive_max": max(naive_loads), "dynamic_max": max(dynamic_loads), "ideal_avg": sum(work_costs) / num_sms}


def fused_rmsnorm_linear_tiled(x_vec, weight_mat, tile_k, eps=1e-6):
    """在单遍分块循环内同步累加平方和与未归一化点积，延迟至循环末尾统一除以均方根。"""
    d_in, d_out = len(x_vec), len(weight_mat[0])
    sq_sum = 0.0
    raw_out = [0.0] * d_out
    for k0 in range(0, d_in, tile_k):
        k1 = min(k0 + tile_k, d_in)
        x_tile = x_vec[k0:k1]
        sq_sum += sum(v * v for v in x_tile)
        for j in range(d_out):
            raw_out[j] += sum(x_tile[t] * weight_mat[k0 + t][j] for t in range(k1 - k0))
    inv_rms = 1.0 / math.sqrt(sq_sum / d_in + eps)
    return [v * inv_rms for v in raw_out]


def verify_fusion_fingerprint_mod_p(x_int, w_int, inv_rms_int, tile_k, prime=65521):
    """在有限域 Z_p 上用概率指纹微秒级核验跨归约边界延迟缩放与双遍参考图的代数等价性。"""
    d_in, d_out = len(x_int), len(w_int[0])
    # 参考内核级计算图先逐元素乘归一化因子，再做完整内积
    normed = [(v * inv_rms_int) % prime for v in x_int]
    ref_fp = [
        sum(normed[k] * w_int[k][j] for k in range(d_in)) % prime
        for j in range(d_out)
    ]
    # 候选分块融合图先分块累加线性内积，最后统一乘以标量因子
    cand_acc = [0] * d_out
    for k0 in range(0, d_in, tile_k):
        k1 = min(k0 + tile_k, d_in)
        for j in range(d_out):
            cand_acc[j] = (cand_acc[j] + sum(x_int[k] * w_int[k][j] for k in range(k0, k1))) % prime
    valid_fp = [(v * inv_rms_int) % prime for v in cand_acc]
    # 构造一个错误候选图（漏对第二个及之后分块施加归一化因子）验证指纹拦截
    buggy_fp = [
        (sum(x_int[k] * w_int[k][j] for k in range(min(tile_k, d_in))) * inv_rms_int
         + sum(x_int[k] * w_int[k][j] for k in range(min(tile_k, d_in), d_in))) % prime
        for j in range(d_out)
    ]
    return {"valid_match": valid_fp == ref_fp, "buggy_match": buggy_fp == ref_fp}
