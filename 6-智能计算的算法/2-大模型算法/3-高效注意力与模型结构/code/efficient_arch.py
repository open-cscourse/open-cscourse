"""6.2.3 高效注意力与模型结构配套教学示意代码（纯 Python 标准库实现）。"""
import math


def kv_cache_bytes_per_token(n_layers, d_head, variant, n_heads=32,
                             n_kv_heads=8, d_latent=512, d_rope=64, elem_bytes=2):
    """计算单个词元在全部层合计占用的键值缓存字节数（支持 MHA、GQA/MQA 与 MLA）。"""
    if variant == "mha":
        elems_per_layer = 2 * n_heads * d_head
    elif variant == "gqa":
        elems_per_layer = 2 * n_kv_heads * d_head
    elif variant == "mla":
        elems_per_layer = d_latent + d_rope
    else:
        raise ValueError("unknown variant")
    return n_layers * elems_per_layer * elem_bytes


def mla_single_head_scores(x_q, c_kv_seq, q_rope, k_rope_seq, W_q, W_uk, absorb=True):
    """对比 MLA 单头注意力显式解压键向量与矩阵吸收潜空间直算两种等价路径。"""
    d_head = len(W_q[0])
    inv_scale = 1.0 / math.sqrt(d_head + len(q_rope))
    q_nope = [sum(x_q[m] * W_q[m][r] for m in range(len(x_q))) for r in range(d_head)]
    scores = []
    if absorb:
        # 推理期将 W_uk^T 吸收进查询侧，q_abs = q_nope @ W_uk^T，直接与潜向量 c_kv 做内积
        d_c = len(c_kv_seq[0])
        q_abs = [sum(q_nope[r] * W_uk[c][r] for r in range(d_head)) for c in range(d_c)]
        for c_kv, k_r in zip(c_kv_seq, k_rope_seq):
            dot_c = sum(q_abs[c] * c_kv[c] for c in range(d_c))
            dot_r = sum(q_rope[p] * k_r[p] for p in range(len(q_rope)))
            scores.append((dot_c + dot_r) * inv_scale)
    else:
        # 训练期显式由潜向量还原键向量 k_nope = c_kv @ W_uk，再与 q_nope 做内积
        for c_kv, k_r in zip(c_kv_seq, k_rope_seq):
            k_nope = [sum(c_kv[c] * W_uk[c][r] for c in range(len(c_kv))) for r in range(d_head)]
            dot_c = sum(q_nope[r] * k_nope[r] for r in range(d_head))
            dot_r = sum(q_rope[p] * k_r[p] for p in range(len(q_rope)))
            scores.append((dot_c + dot_r) * inv_scale)
    return scores


def positive_feature_map(vec):
    """核化线性注意力的非负特征映射 phi(x) = elu(x) + 1。"""
    return [(v + 1.0) if v >= 0.0 else math.exp(v) for v in vec]


def causal_linear_attn_recurrent(Q, K, V, eps=1e-6):
    """按右结合利用固定尺寸状态矩阵 S_i 递推因果线性注意力，单步复杂度 O(d^2)。"""
    d_h, d_v = len(Q[0]), len(V[0])
    S = [[0.0] * d_v for _ in range(d_h)]
    z = [0.0] * d_h
    out = []
    for q_raw, k_raw, v in zip(Q, K, V):
        phi_q, phi_k = positive_feature_map(q_raw), positive_feature_map(k_raw)
        for c in range(d_h):
            z[c] += phi_k[c]
            S[c] = [S[c][r] + phi_k[c] * v[r] for r in range(d_v)]
        den = sum(phi_q[c] * z[c] for c in range(d_h)) + eps
        out.append([sum(phi_q[c] * S[c][r] for c in range(d_h)) / den for r in range(d_v)])
    return out


def causal_linear_attn_quadratic(Q, K, V, eps=1e-6):
    """按左结合 ((phi(Q) phi(K)^T) V) 计算因果核化注意力，时间复杂度 O(N^2 d)。"""
    phi_Q = [positive_feature_map(q) for q in Q]
    phi_K = [positive_feature_map(k) for k in K]
    d_h, d_v = len(phi_Q[0]), len(V[0])
    out = []
    for i in range(len(Q)):
        num = [0.0] * d_v
        den = eps
        for j in range(i + 1):
            sim = sum(phi_Q[i][c] * phi_K[j][c] for c in range(d_h))
            den += sim
            for r in range(d_v):
                num[r] += sim * V[j][r]
        out.append([v / den for v in num])
    return out


def zoh_discretize_1d(x_seq, dt_seq, a_cont, b_seq):
    """对一维选择性状态空间通道执行零阶保持离散化，生成仿射递推对 (a_bar, u_bar)。"""
    pairs = []
    for x_t, dt, b_t in zip(x_seq, dt_seq, b_seq):
        a_bar = math.exp(dt * a_cont)
        b_bar = ((a_bar - 1.0) / a_cont) * b_t
        pairs.append((a_bar, b_bar * x_t))
    return pairs


def ssm_associative_op(left, right):
    """一阶线性递推的二元结合算子，先后施加 left=(a1, u1) 与 right=(a2, u2)。"""
    a1, u1 = left
    a2, u2 = right
    return (a2 * a1, a2 * u1 + u2)


def ssm_scan_parallel(pairs, c_seq):
    """用 Kogge-Stone 对数深度并行前缀扫描求解状态空间序列，摆脱逐步串行依赖。"""
    n = len(pairs)
    cur = list(pairs)
    stride = 1
    while stride < n:
        nxt = list(cur)
        for i in range(stride, n):
            nxt[i] = ssm_associative_op(cur[i - stride], cur[i])
        cur = nxt
        stride *= 2
    return [c_t * h_t for (_, h_t), c_t in zip(cur, c_seq)]


def ssm_scan_sequential(pairs, c_seq):
    """按时间步串行递推 h_t = a_t * h_{t-1} + u_t 并输出 y_t = c_t * h_t。"""
    h = 0.0
    ys = []
    for (a_t, u_t), c_t in zip(pairs, c_seq):
        h = a_t * h + u_t
        ys.append(c_t * h)
    return ys


def moe_route_bias_free(affinities, biases, top_k):
    """无辅助损失动态偏置 Top-K 路由，用加偏置分数选路，用原始亲和度归一化加权。"""
    ranked = sorted(
        range(len(affinities)),
        key=lambda idx: affinities[idx] + biases[idx],
        reverse=True,
    )
    chosen = ranked[:top_k]
    denom = sum(affinities[idx] for idx in chosen) + 1e-12
    weights = [affinities[idx] / denom for idx in chosen]
    return chosen, weights


def update_expert_biases(biases, token_counts, gamma=0.05):
    """依据各专家实际分配词元数与均值的偏差，按固定步长动态微调选路偏置。"""
    mean_load = sum(token_counts) / len(token_counts)
    new_biases = []
    for b, cnt in zip(biases, token_counts):
        if cnt > mean_load:
            new_biases.append(b - gamma)
        elif cnt < mean_load:
            new_biases.append(b + gamma)
        else:
            new_biases.append(b)
    return new_biases
