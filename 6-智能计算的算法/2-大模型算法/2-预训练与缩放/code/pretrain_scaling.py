"""6.2.2 预训练与缩放教学示意代码（纯 Python 标准库实现）。"""
import math


def transformer_train_flops_per_token(num_layers, d_model, d_ff, seq_len, swiglu=True):
    """计算稠密自回归 Transformer 非嵌入主干参数量与单词元训练浮点运算量。"""
    ffn_matrices = 3 if swiglu else 2
    n_params = num_layers * (4 * d_model * d_model + ffn_matrices * d_model * d_ff)
    linear_flops = 6 * n_params
    attn_flops = 12 * num_layers * seq_len * d_model
    total_flops = linear_flops + attn_flops
    approx_err = abs(total_flops - linear_flops) / total_flops
    return {"n_params": n_params, "linear_flops": linear_flops,
            "attn_flops": attn_flops, "total_flops": total_flops, "approx_rel_err": approx_err}


def chinchilla_loss(n_params, d_tokens, E=1.8172, A=482.01, B=2085.43, alpha=0.3478, beta=0.3658):
    """按参数化幂律公式计算交叉熵损失 L(N, D) = E + A/N^alpha + B/D^beta。"""
    return E + A / (n_params ** alpha) + B / (d_tokens ** beta)


def chinchilla_optimal_nd(c_budget, A=482.01, B=2085.43, alpha=0.3478, beta=0.3658):
    """在固定训练算力 C = 6ND 下解析求解最小化幂律损失的最优参数量与词元数。"""
    a = beta / (alpha + beta)
    b = alpha / (alpha + beta)
    g_coeff = ((alpha * A) / (beta * B)) ** (1.0 / (alpha + beta))
    nd_budget = c_budget / 6.0
    return g_coeff * (nd_budget ** a), (nd_budget ** b) / g_coeff


def select_inference_optimal_model(target_loss, infer_tokens, candidates_n,
                                   E=1.8172, A=482.01, B=2085.43, alpha=0.3478, beta=0.3658):
    """给定目标验证损失与全生命周期累计推理词元数，求解总算力最低的模型规模。"""
    best = None
    for n in candidates_n:
        margin = target_loss - E - A / (n ** alpha)
        if margin <= 0.0:
            continue
        d_train = (B / margin) ** (1.0 / beta)
        c_total = 6.0 * n * d_train + 2.0 * n * infer_tokens
        rec = {"n_params": n, "d_train": d_train, "tokens_per_param": d_train / n, "c_total": c_total}
        if best is None or c_total < best["c_total"]:
            best = rec
    return best


def pack_documents_and_mask(docs, seq_len, eos_id=0):
    """将多篇变长文档拼接打包为定长序列，重置文档内位置并返回块对角因果掩码。"""
    tokens, doc_ids, pos_ids = [], [], []
    for d_idx, doc in enumerate(docs):
        for p_idx, tok in enumerate(list(doc) + [eos_id]):
            if len(tokens) < seq_len:
                tokens.append(tok)
                doc_ids.append(d_idx)
                pos_ids.append(p_idx)
    n_tok = len(tokens)
    mask = [[(doc_ids[i] == doc_ids[j]) and (j <= i) for j in range(n_tok)] for i in range(n_tok)]
    return tokens, doc_ids, pos_ids, mask


def wsd_lr_schedule(step, warmup_steps, stable_end_step, decay_steps, peak_lr, min_lr=0.0):
    """计算预热—稳定—快速衰减（WSD）调度器在给定训练步的学习率。"""
    if step < warmup_steps:
        return peak_lr * (step / max(1, warmup_steps))
    if step < stable_end_step:
        return peak_lr
    progress = min(1.0, (step - stable_end_step) / max(1, decay_steps))
    return peak_lr - (peak_lr - min_lr) * progress


def stabilize_qk_and_zloss(q_vec, k_vec, logits, target_id, use_qknorm=True, z_coeff=1e-4, eps=1e-6):
    """对比开启 QK-Norm 前后的注意力缩放内积，并计算叠加 z-loss 正则项的损失与梯度。"""
    d_head = len(q_vec)
    if use_qknorm:
        q_rms = math.sqrt(sum(v * v for v in q_vec) / d_head + eps)
        k_rms = math.sqrt(sum(v * v for v in k_vec) / d_head + eps)
        q_vec, k_vec = [v / q_rms for v in q_vec], [v / k_rms for v in k_vec]
    attn_logit = sum(a * b for a, b in zip(q_vec, k_vec)) / math.sqrt(d_head)
    m = max(logits)
    exps = [math.exp(z - m) for z in logits]
    log_z = m + math.log(sum(exps))
    probs = [e / sum(exps) for e in exps]
    z_grads = [2.0 * z_coeff * log_z * p for p in probs]
    return {"attn_logit": attn_logit, "log_z": log_z, "probs": probs,
            "total_loss": -logits[target_id] + log_z + z_coeff * (log_z ** 2), "z_grads": z_grads}
