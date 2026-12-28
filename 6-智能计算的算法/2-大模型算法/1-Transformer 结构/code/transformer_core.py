"""6.2.1 Transformer 结构核心算法纯 Python 标准库教学实现。"""
import math


def linear_map(x_rows, weight):
    """二维输入矩阵 x_rows (T x d_in) 右乘权重矩阵 weight (d_in x d_out)。"""
    d_in = len(weight)
    d_out = len(weight[0])
    return [
        [sum(row[k] * weight[k][j] for k in range(d_in)) for j in range(d_out)]
        for row in x_rows
    ]


def scaled_dot_product_attention(Q, K, V, causal=False, scale=True):
    """计算缩放点积注意力 Softmax(Q K^T / sqrt(d_k) + M) V，支持下三角因果掩码。"""
    seq_q, d_k, seq_k, d_v = len(Q), len(Q[0]), len(K), len(V[0])
    inv_s = (1.0 / math.sqrt(d_k)) if scale else 1.0
    out = []
    for i in range(seq_q):
        scores = [-float("inf") if (causal and j > i)
                  else sum(Q[i][c] * K[j][c] for c in range(d_k)) * inv_s for j in range(seq_k)]
        row_max = max(scores)
        exps = [0.0 if s == -float("inf") else math.exp(s - row_max) for s in scores]
        probs = [e / sum(exps) for e in exps]
        out.append([sum(probs[j] * V[j][c] for j in range(seq_k)) for c in range(d_v)])
    return out


def multi_head_self_attention(X, W_q, W_k, W_v, W_o, num_heads, causal=True):
    """将投影后的查询、键、值切分为 num_heads 个并行子空间分别计算注意力后再拼接投影。"""
    seq_len = len(X)
    d_model = len(W_o)
    d_k = d_model // num_heads
    Q_all = linear_map(X, W_q)
    K_all = linear_map(X, W_k)
    V_all = linear_map(X, W_v)
    head_outs = []
    for h in range(num_heads):
        s, e = h * d_k, (h + 1) * d_k
        Q_h = [row[s:e] for row in Q_all]
        K_h = [row[s:e] for row in K_all]
        V_h = [row[s:e] for row in V_all]
        head_outs.append(scaled_dot_product_attention(Q_h, K_h, V_h, causal=causal))
    concat = [[ val for h in range(num_heads) for val in head_outs[h][t] ] for t in range(seq_len)]
    return linear_map(concat, W_o)


def dot_product_saturation_probe(q, keys, scale=True):
    """测量缩放与否对高维点积注意力最大概率饱和度及主通道梯度系数 p*(1-p) 的影响。"""
    d_k = len(q)
    factor = (1.0 / math.sqrt(d_k)) if scale else 1.0
    scores = [sum(q[c] * k[c] for c in range(d_k)) * factor for k in keys]
    m = max(scores)
    exps = [math.exp(s - m) for s in scores]
    denom = sum(exps)
    probs = [e / denom for e in exps]
    p_max = max(probs)
    return {"max_prob": p_max, "peak_grad_factor": p_max * (1.0 - p_max)}


def rmsnorm(vec, gamma, eps=1e-6):
    """均方根层归一化 RMSNorm，省去均值中心化，仅按均方根缩放并乘可学习增益。"""
    ms = sum(v * v for v in vec) / len(vec)
    inv_rms = 1.0 / math.sqrt(ms + eps)
    return [v * inv_rms * g for v, g in zip(vec, gamma)]


def swiglu_ffn(x_rows, W_gate, W_up, W_down):
    """门控前馈网络 SwiGLU，计算 (SiLU(X W_gate) * (X W_up)) W_down。"""
    gate_proj = linear_map(x_rows, W_gate)
    up_proj = linear_map(x_rows, W_up)
    hidden = []
    for g_row, u_row in zip(gate_proj, up_proj):
        silu_g = [g / (1.0 + math.exp(-g)) for g in g_row]
        hidden.append([a * b for a, b in zip(silu_g, u_row)])
    return linear_map(hidden, W_down)


def decoder_layer_param_count(d_model, d_ff=None):
    """统计标准多头自注意力与三矩阵 SwiGLU 解码器单层参数量（默认 d_ff = 8/3 d_model）。"""
    if d_ff is None:
        d_ff = (8 * d_model) // 3
    attn_params = 4 * d_model * d_model
    ffn_params = 3 * d_model * d_ff
    norm_params = 2 * d_model
    return {"attn": attn_params, "ffn": ffn_params, "norm": norm_params,
            "linear_total": attn_params + ffn_params}


def apply_rope(vec, pos, base=10000.0, pos_scale=1.0):
    """对偶数维向量施加二维复平面旋转位置编码 RoPE，支持线性位置内插缩放因子 pos_scale。"""
    dim = len(vec)
    eff_pos = pos / pos_scale
    out = [0.0] * dim
    for i in range(dim // 2):
        theta = base ** (-2.0 * i / dim)
        angle = eff_pos * theta
        cos_a, sin_a = math.cos(angle), math.sin(angle)
        x0, x1 = vec[2 * i], vec[2 * i + 1]
        out[2 * i] = x0 * cos_a - x1 * sin_a
        out[2 * i + 1] = x0 * sin_a + x1 * cos_a
    return out


def ntk_scaled_base(base, dim, scale_factor):
    """计算 NTK-aware 动态基底放大后的新旋转基底，保留高频邻近分辨力并拉伸低频波长。"""
    return base * (scale_factor ** (dim / (dim - 2.0)))


def perplexity_from_logprobs(log_probs):
    """由真实下一词元的自然对数概率序列计算平均交叉熵损失与困惑度 Perplexity。"""
    nll = -sum(log_probs) / len(log_probs)
    return {"nll": nll, "ppl": math.exp(nll)}


def train_bpe(word_freqs, num_merges):
    """在词频字典上执行 num_merges 轮字节对编码 BPE 训练，返回按顺序记录的合并规则列表。"""
    splits = {w: list(w) + ["</w>"] for w in word_freqs}
    merges = []
    for _ in range(num_merges):
        pair_counts = {}
        for w, freq in word_freqs.items():
            syms = splits[w]
            for i in range(len(syms) - 1):
                pair = (syms[i], syms[i + 1])
                pair_counts[pair] = pair_counts.get(pair, 0) + freq
        if not pair_counts:
            break
        best = max(pair_counts.items(), key=lambda kv: (kv[1], kv[0]))[0]
        merges.append(best)
        for w in splits:
            syms, new_syms, i = splits[w], [], 0
            while i < len(syms):
                if i < len(syms) - 1 and (syms[i], syms[i + 1]) == best:
                    new_syms.append(best[0] + best[1])
                    i += 2
                else:
                    new_syms.append(syms[i])
                    i += 1
            splits[w] = new_syms
    return merges


def bpe_encode_word(word, merges):
    """按已学得的 BPE 合并规则顺序将单个词切分为子词序列。"""
    syms = list(word) + ["</w>"]
    for a, b in merges:
        merged, i = [], 0
        while i < len(syms):
            if i < len(syms) - 1 and syms[i] == a and syms[i + 1] == b:
                merged.append(a + b)
                i += 2
            else:
                merged.append(syms[i])
                i += 1
        syms = merged
    return syms


def bpe_decode_tokens(tokens):
    """将带词尾标记 </w> 的 BPE 子词序列无损拼接还原为原始文本。"""
    return "".join(tokens).replace("</w>", " ").strip()


def sample_top_p(logits, temperature=1.0, top_k=0, top_p=1.0, u=0.5):
    """依次执行温度缩放、Top-k 与 Top-p 核截断重归一化，并用均匀随机数 u 抽取词元下标。"""
    if temperature <= 0.0:
        best_idx = max(range(len(logits)), key=lambda idx: logits[idx])
        return best_idx, {best_idx: 1.0}
    scaled = [z / temperature for z in logits]
    m = max(scaled)
    exps = [math.exp(z - m) for z in scaled]
    total = sum(exps)
    ranked = sorted(enumerate(e / total for e in exps), key=lambda kv: -kv[1])
    if top_k > 0:
        ranked = ranked[:top_k]
    kept, cum = [], 0.0
    for idx, prob in ranked:
        kept.append((idx, prob))
        cum += prob
        if cum >= top_p:
            break
    renorm_sum = sum(p for _, p in kept)
    dist = {idx: p / renorm_sum for idx, p in kept}
    acc = 0.0
    for idx, _ in kept:
        acc += dist[idx]
        if u <= acc:
            return idx, dist
    return kept[-1][0], dist
