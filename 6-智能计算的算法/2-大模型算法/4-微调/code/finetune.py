"""6.2.4 微调配套教学示意代码（纯 Python 标准库实现）。

涵盖多轮指令监督微调的响应掩码损失与梯度屏蔽、低秩适配 LoRA 旁路前向与零开销原位合并、
全参数对比 LoRA 与 4 比特双重量化 QLoRA 的静态显存账本、权重分解低秩适配 DoRA，
以及参数空间去符号冲突的 TIES 多专家模型合并。
"""
import math


def matvec(W, x):
    """计算矩阵 W (d_out x d_in) 与列向量 x (d_in) 的乘积。"""
    return [sum(w_ij * x_j for w_ij, x_j in zip(row, x)) for row in W]


def masked_sft_loss_and_grad(logits_seq, labels_seq, ignore_index=-100):
    """仅对非 ignore_index 的助手回复词元计算平均交叉熵损失及对数几率梯度。"""
    n_valid = max(sum(1 for y in labels_seq if y != ignore_index), 1)
    total_loss, grads = 0.0, []
    for z, y in zip(logits_seq, labels_seq):
        if y == ignore_index:
            grads.append([0.0] * len(z))
            continue
        exps = [math.exp(v - max(z)) for v in z]
        probs = [e / sum(exps) for e in exps]
        total_loss -= math.log(max(probs[y], 1e-15))
        grads.append([(p - (1.0 if i == y else 0.0)) / n_valid for i, p in enumerate(probs)])
    return total_loss / n_valid, grads


def lora_forward(x, W0, A, B, alpha):
    """执行冻结主干 W0 与低秩旁路 (alpha / r) * B * (A * x) 的训练期前向计算。"""
    r = len(A)
    scale = alpha / r
    base_out = matvec(W0, x)
    low_rank_h = matvec(A, x)
    delta_out = matvec(B, low_rank_h)
    return [y0 + scale * dy for y0, dy in zip(base_out, delta_out)]


def lora_merge(W0, A, B, alpha):
    """推理部署前将低秩增量原位合并回主干权重 W_merged = W0 + (alpha / r) * B * A。"""
    r = len(A)
    scale = alpha / r
    d_out, d_in = len(W0), len(W0[0])
    return [
        [
            W0[i][j] + scale * sum(B[i][k] * A[k][j] for k in range(r))
            for j in range(d_in)
        ]
        for i in range(d_out)
    ]


def lora_b_zero_step_grad(x, A, grad_out, alpha):
    """计算 B=0 初始化下第 0 步损失对矩阵 B 的梯度 (alpha / r) * outer(grad_out, A * x)。"""
    r = len(A)
    scale = alpha / r
    ax = matvec(A, x)
    return [[scale * g_i * h_k for h_k in ax] for g_i in grad_out]


def estimate_finetune_memory_bytes(num_params, trainable_params, mode="full",
                                   block_size=64, dq_group_size=256):
    """核算全参数混合精度微调、BF16-LoRA 与 NF4 双重量化 QLoRA 的静态训练显存字节数。"""
    if mode == "full":
        return int(num_params * 16)  # 2B 权重 + 2B 梯度 + 12B FP32 AdamW 状态
    if mode == "lora_bf16":
        return int(num_params * 2 + trainable_params * 16)
    if mode == "qlora_nf4":
        bits_per_param = 4.0 + (8.0 / block_size) + (32.0 / (block_size * dq_group_size))
        frozen_bytes = math.ceil(num_params * bits_per_param / 8.0)
        return int(frozen_bytes + trainable_params * 16)
    raise ValueError(f"unknown mode {mode}")


def dora_merge_and_forward(x, W0, A, B, m_vec, alpha, eps=1e-12):
    """按输出通道解耦可训练幅度向量 m_vec 与低秩方向矩阵 V = W0 + (alpha / r) * B * A。"""
    V = lora_merge(W0, A, B, alpha)
    W_dora = []
    for m_i, row_v in zip(m_vec, V):
        norm_i = math.sqrt(sum(v * v for v in row_v)) + eps
        W_dora.append([m_i * (v / norm_i) for v in row_v])
    return W_dora, matvec(W_dora, x)


def ties_merge_task_vectors(base_vec, tuned_vecs, keep_ratio=0.5, scaling=1.0):
    """通过幅值修剪、共识主符号选举与同号均值合并融合多个下游微调专家模型。"""
    dim = len(base_vec)
    k_keep = max(1, int(round(dim * keep_ratio)))
    trimmed = []
    for vec in tuned_vecs:
        tau = [w - b for w, b in zip(vec, base_vec)]
        order = sorted(range(dim), key=lambda idx: abs(tau[idx]), reverse=True)
        keep_set = set(order[:k_keep])
        trimmed.append([tau[j] if j in keep_set else 0.0 for j in range(dim)])
    merged_tau = []
    for j in range(dim):
        col_sum = sum(t[j] for t in trimmed)
        if col_sum == 0.0:
            merged_tau.append(0.0)
            continue
        elected_sign = 1.0 if col_sum > 0.0 else -1.0
        agreed = [t[j] for t in trimmed if t[j] * elected_sign > 0.0]
        merged_tau.append(sum(agreed) / len(agreed) if agreed else 0.0)
    return [b + scaling * dt for b, dt in zip(base_vec, merged_tau)]
