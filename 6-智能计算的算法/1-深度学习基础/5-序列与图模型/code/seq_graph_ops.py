"""6.1.5 序列与图模型教学示意代码（纯 Python 标准库实现）。"""
import math


def rnn_vs_gated_bptt_norm(xs, W_hh, w_xh, forget_gate=None):
    """对比普通 Elman 循环单元与带遗忘门加性记忆单元经 T 步反向传播后的首步状态梯度范数。"""
    dim = len(w_xh)
    h = [0.0] * dim
    states = []
    for x_t in xs:
        if forget_gate is None:
            h = [
                math.tanh(sum(W_hh[i][j] * h[j] for j in range(dim)) + w_xh[i] * x_t)
                for i in range(dim)
            ]
        else:
            cand = [math.tanh(w_xh[i] * x_t) for i in range(dim)]
            h = [forget_gate * h[i] + (1.0 - forget_gate) * cand[i] for i in range(dim)]
        states.append(h)
    # 设末端时刻损失为 L_T = 0.5 * ||h_T||_2^2，则末端梯度 dL_T / dh_T = h_T
    grad = list(states[-1])
    grad_hT_norm = math.sqrt(sum(g * g for g in grad)) + 1e-30
    for t in range(len(xs) - 1, 0, -1):
        if forget_gate is None:
            local = [(1.0 - states[t][i] ** 2) * grad[i] for i in range(dim)]
            grad = [sum(W_hh[i][j] * local[i] for i in range(dim)) for j in range(dim)]
        else:
            grad = [forget_gate * g for g in grad]
    grad_h1_norm = math.sqrt(sum(g * g for g in grad))
    return grad_h1_norm, grad_h1_norm / grad_hT_norm


def clip_grad_l2_norm(grads, max_norm, eps=1e-12):
    """按全局二范数上限 max_norm 等比例缩放梯度向量，抑制梯度爆炸且保持下降方向不变。"""
    total_norm = math.sqrt(sum(g * g for g in grads))
    scale = min(1.0, max_norm / (total_norm + eps))
    clipped = [g * scale for g in grads]
    return clipped, total_norm


def luong_dot_attention(dec_h, enc_states):
    """使用解码状态查询全部源编码状态，经数值稳定 Softmax 加权生成动态上下文向量。"""
    scores = [sum(d * e for d, e in zip(dec_h, h_s)) for h_s in enc_states]
    m = max(scores)
    exps = [math.exp(s - m) for s in scores]
    denom = sum(exps)
    weights = [v / denom for v in exps]
    dim = len(dec_h)
    context = [
        sum(weights[s] * enc_states[s][k] for s in range(len(enc_states)))
        for k in range(dim)
    ]
    return context, weights


def gcn_layer_forward(adj, features, weights, use_relu=True):
    """执行加自环对称归一化图卷积前向传播 H_out = sigma(D_tilde^{-1/2} A_tilde D_tilde^{-1/2} H W)。"""
    n_nodes = len(adj)
    in_dim, out_dim = len(weights), len(weights[0])
    a_tilde = [
        [adj[i][j] + (1.0 if i == j else 0.0) for j in range(n_nodes)]
        for i in range(n_nodes)
    ]
    inv_sqrt_deg = [1.0 / math.sqrt(sum(row)) for row in a_tilde]
    agg = [[0.0] * in_dim for _ in range(n_nodes)]
    for i in range(n_nodes):
        for j in range(n_nodes):
            if a_tilde[i][j] != 0.0:
                norm_w = a_tilde[i][j] * inv_sqrt_deg[i] * inv_sqrt_deg[j]
                for k in range(in_dim):
                    agg[i][k] += norm_w * features[j][k]
    out = [[0.0] * out_dim for _ in range(n_nodes)]
    for i in range(n_nodes):
        for c in range(out_dim):
            val = sum(agg[i][k] * weights[k][c] for k in range(in_dim))
            out[i][c] = (val if val > 0.0 else 0.0) if use_relu else val
    return out


def node_feature_variance(features):
    """计算全图所有节点表示向量围绕全图质心的平均平方二范数离散度。"""
    n_nodes, dim = len(features), len(features[0])
    mean_vec = [sum(features[i][k] for i in range(n_nodes)) / n_nodes for k in range(dim)]
    return sum(
        sum((features[i][k] - mean_vec[k]) ** 2 for k in range(dim))
        for i in range(n_nodes)
    ) / n_nodes


def two_tower_recommend_score(emb_tables, user_fields, item_fields, W_user, W_item):
    """对高基数稀疏类别特征执行嵌入表查找池化，经用户塔与物品塔映射后计算内积推荐得分。"""
    emb_dim = len(W_user)
    out_dim = len(W_user[0])
    u_raw = [0.0] * emb_dim
    for tbl_name, cat_id in user_fields:
        row = emb_tables[tbl_name][cat_id]
        u_raw = [a + b for a, b in zip(u_raw, row)]
    v_raw = [0.0] * emb_dim
    for tbl_name, cat_id in item_fields:
        row = emb_tables[tbl_name][cat_id]
        v_raw = [a + b for a, b in zip(v_raw, row)]
    e_u = [max(0.0, sum(u_raw[k] * W_user[k][c] for k in range(emb_dim))) for c in range(out_dim)]
    e_i = [max(0.0, sum(v_raw[k] * W_item[k][c] for k in range(emb_dim))) for c in range(out_dim)]
    score = sum(a * b for a, b in zip(e_u, e_i))
    return score, e_u, e_i
