#!/usr/bin/env python3
"""张量并行、词表损失并行、序列并行与环形注意力的纯标准库等价性与通信账本仿真。"""

import math


class CommTracker:
    """记录环形集合通信中单卡发送的字节数（BF16 默认每元素 2 字节）。"""

    def __init__(self, elem_bytes=2):
        self.elem_bytes = elem_bytes
        self.bytes_sent = 0

    def record_ring(self, num_elems_full, world_size, factor=1):
        # 环形全收集与归约散播单卡发送 (T-1)/T * V；环形全归约单卡发送 2*(T-1)/T * V
        sent = factor * (world_size - 1) * num_elems_full * self.elem_bytes // world_size
        self.bytes_sent += sent


def matmul(a, b):
    m, k, n = len(a), len(b), len(b[0])
    return [
        [sum(a[i][p] * b[p][j] for p in range(k)) for j in range(n)]
        for i in range(m)
    ]


def transpose(a):
    return [[a[i][j] for i in range(len(a))] for j in range(len(a[0]))]


def gelu(x):
    return [
        [0.5 * v * (1.0 + math.erf(v / math.sqrt(2.0))) for v in row]
        for row in x
    ]


def rmsnorm(x, weight, eps=1e-6):
    out = []
    for row in x:
        ms = sum(v * v for v in row) / len(row)
        inv = 1.0 / math.sqrt(ms + eps)
        out.append([v * inv * w for v, w in zip(row, weight)])
    return out


def all_reduce_sum(partials, tracker=None):
    t = len(partials)
    rows, cols = len(partials[0]), len(partials[0][0])
    if tracker is not None:
        tracker.record_ring(rows * cols, t, factor=2)
    return [
        [sum(partials[r][i][j] for r in range(t)) for j in range(cols)]
        for i in range(rows)
    ]


def all_gather_seq(seq_shards, tracker=None):
    t = len(seq_shards)
    full = [row[:] for shard in seq_shards for row in shard]
    if tracker is not None:
        tracker.record_ring(len(full) * len(full[0]), t, factor=1)
    return full


def reduce_scatter_sum_seq(partials, tracker=None):
    t = len(partials)
    s_full, cols = len(partials[0]), len(partials[0][0])
    if tracker is not None:
        tracker.record_ring(s_full * cols, t, factor=1)
    chunk = s_full // t
    shards = []
    for r in range(t):
        lo, hi = r * chunk, (r + 1) * chunk
        shards.append([
            [sum(partials[src][i][j] for src in range(t)) for j in range(cols)]
            for i in range(lo, hi)
        ])
    return shards


def tp_mlp_block(x_rep, norm_w, w1_shards, w2_shards, tracker):
    """普通张量并行前馈块：归一化与残差在每卡完整复制，末尾执行一次全归约。"""
    t = len(w1_shards)
    partials = []
    for r in range(t):
        u_local = rmsnorm(x_rep, norm_w)
        h_local = gelu(matmul(u_local, w1_shards[r]))
        partials.append(matmul(h_local, w2_shards[r]))
    z_full = all_reduce_sum(partials, tracker)
    return [
        [x_rep[i][j] + z_full[i][j] for j in range(len(x_rep[0]))]
        for i in range(len(x_rep))
    ]


def sp_mlp_block(x_seq_shards, norm_w, w1_shards, w2_shards, tracker):
    """序列并行配对张量并行：全收集拼回序列，归约散播求和并切回序列分片。"""
    t = len(w1_shards)
    u_shards = [rmsnorm(x_seq_shards[r], norm_w) for r in range(t)]
    u_full = all_gather_seq(u_shards, tracker)
    partials = [
        matmul(gelu(matmul(u_full, w1_shards[r])), w2_shards[r])
        for r in range(t)
    ]
    z_shards = reduce_scatter_sum_seq(partials, tracker)
    return [
        [
            [x_seq_shards[r][i][j] + z_shards[r][i][j] for j in range(len(norm_w))]
            for i in range(len(x_seq_shards[r]))
        ]
        for r in range(t)
    ]


def tp_linear_col_row_backward(x_rep, w1_shards, w2_shards, dz_rep, tracker):
    """验证共轭算子 f/g：前向出口 g 全归约，反向入口 f 对输入梯度做全归约。"""
    t = len(w1_shards)
    dx_partials, dw1_shards, dw2_shards = [], [], []
    for r in range(t):
        h_local = matmul(x_rep, w1_shards[r])
        dw2_shards.append(matmul(transpose(h_local), dz_rep))
        dh_local = matmul(dz_rep, transpose(w2_shards[r]))
        dw1_shards.append(matmul(transpose(x_rep), dh_local))
        dx_partials.append(matmul(dh_local, transpose(w1_shards[r])))
    dx_full = all_reduce_sum(dx_partials, tracker)
    return dx_full, dw1_shards, dw2_shards


def vocab_parallel_cross_entropy(logits_shards, targets, vocab_per_rank):
    """词表并行交叉熵：免全收集完整词表张量，仅靠标量级全归约完成精确损失与梯度计算。"""
    t = len(logits_shards)
    n_tok = len(targets)
    local_max = [[max(row) for row in shard] for shard in logits_shards]
    global_max = [max(local_max[r][i] for r in range(t)) for i in range(n_tok)]

    exp_shards = []
    local_sum_exp = [[0.0] * n_tok for _ in range(t)]
    local_target_logit = [[0.0] * n_tok for _ in range(t)]
    for r in range(t):
        v_start, v_end = r * vocab_per_rank, (r + 1) * vocab_per_rank
        rank_exp = []
        for i, row in enumerate(logits_shards[r]):
            exps = [math.exp(val - global_max[i]) for val in row]
            rank_exp.append(exps)
            local_sum_exp[r][i] = sum(exps)
            if v_start <= targets[i] < v_end:
                local_target_logit[r][i] = row[targets[i] - v_start]
        exp_shards.append(rank_exp)

    global_sum_exp = [sum(local_sum_exp[r][i] for r in range(t)) for i in range(n_tok)]
    target_logit = [sum(local_target_logit[r][i] for r in range(t)) for i in range(n_tok)]
    losses = [
        -(target_logit[i] - global_max[i] - math.log(global_sum_exp[i]))
        for i in range(n_tok)
    ]

    grad_shards = []
    for r in range(t):
        v_start, v_end = r * vocab_per_rank, (r + 1) * vocab_per_rank
        rank_grad = []
        for i in range(n_tok):
            g_row = [e / (global_sum_exp[i] * n_tok) for e in exp_shards[r][i]]
            if v_start <= targets[i] < v_end:
                g_row[targets[i] - v_start] -= 1.0 / n_tok
            rank_grad.append(g_row)
        grad_shards.append(rank_grad)
    return sum(losses) / n_tok, grad_shards


def ring_attention_causal(q_shards, k_shards, v_shards, pos_shards):
    """环形因果注意力：查询驻留本地，键值块绕环轮转，通过在线指数归约增量合并。"""
    t = len(q_shards)
    d_head = len(q_shards[0][0])
    scale = 1.0 / math.sqrt(d_head)
    c_len = len(q_shards[0])

    m_state = [[-math.inf] * c_len for _ in range(t)]
    l_state = [[0.0] * c_len for _ in range(t)]
    acc_state = [[[0.0] * d_head for _ in range(c_len)] for _ in range(t)]

    cur_k = [shard[:] for shard in k_shards]
    cur_v = [shard[:] for shard in v_shards]
    cur_pos = [pos[:] for pos in pos_shards]

    for _step in range(t):
        for r in range(t):
            for qi in range(c_len):
                q_pos = pos_shards[r][qi]
                for ki in range(c_len):
                    if cur_pos[r][ki] > q_pos:
                        continue
                    score = sum(
                        q_shards[r][qi][d] * cur_k[r][ki][d] for d in range(d_head)
                    ) * scale
                    m_old = m_state[r][qi]
                    m_new = max(m_old, score)
                    alpha = 0.0 if m_old == -math.inf else math.exp(m_old - m_new)
                    beta = math.exp(score - m_new)
                    l_state[r][qi] = l_state[r][qi] * alpha + beta
                    m_state[r][qi] = m_new
                    for d in range(d_head):
                        acc_state[r][qi][d] = (
                            acc_state[r][qi][d] * alpha + beta * cur_v[r][ki][d]
                        )
        cur_k = [cur_k[(r - 1) % t] for r in range(t)]
        cur_v = [cur_v[(r - 1) % t] for r in range(t)]
        cur_pos = [cur_pos[(r - 1) % t] for r in range(t)]

    return [
        [
            [acc_state[r][qi][d] / l_state[r][qi] for d in range(d_head)]
            for qi in range(c_len)
        ]
        for r in range(t)
    ]


def zigzag_partition_indices(seq_len, world_size):
    """对称混排（Zig-Zag）因果序列切分：每卡配对首尾两个块以消除下三角掩码负载不均。"""
    assert seq_len % (2 * world_size) == 0
    sub_block = seq_len // (2 * world_size)
    rank_indices = []
    for r in range(world_size):
        head_start = r * sub_block
        tail_start = (2 * world_size - 1 - r) * sub_block
        indices = list(range(head_start, head_start + sub_block)) + list(
            range(tail_start, tail_start + sub_block)
        )
        rank_indices.append(indices)
    return rank_indices


def ep_all_to_all_moe(tokens_by_rank, routes_by_rank, expert_weights):
    """专家并行全对全仿真：按路由表派发词元至目标专家所在卡，计算后按原路径回收。"""
    t = len(tokens_by_rank)
    send_boxes = [[[] for _ in range(t)] for _ in range(t)]
    for src in range(t):
        for tok_idx, (vec, (dst_expert, gate)) in enumerate(
            zip(tokens_by_rank[src], routes_by_rank[src])
        ):
            send_boxes[src][dst_expert].append((src, tok_idx, gate, vec))

    # 第一次全对全（dispatch）：send_boxes[src][dst] -> recv_boxes[dst][src]
    return_boxes = [[[] for _ in range(t)] for _ in range(t)]
    for dst in range(t):
        w_e1, w_e2 = expert_weights[dst]
        for src in range(t):
            for orig_src, tok_idx, gate, vec in send_boxes[src][dst]:
                out_vec = matmul(gelu(matmul([vec], w_e1)), w_e2)[0]
                return_boxes[dst][orig_src].append((tok_idx, gate, out_vec))

    # 第二次全对全（combine）：按原始卡与词元槽位重组加权输出
    d_model = len(tokens_by_rank[0][0])
    outputs = [
        [[0.0] * d_model for _ in range(len(tokens_by_rank[r]))]
        for r in range(t)
    ]
    for src in range(t):
        for dst in range(t):
            for tok_idx, gate, out_vec in return_boxes[dst][src]:
                for d in range(d_model):
                    outputs[src][tok_idx][d] += gate * out_vec[d]
    return outputs
