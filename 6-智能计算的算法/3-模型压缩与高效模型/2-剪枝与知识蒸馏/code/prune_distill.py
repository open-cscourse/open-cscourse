"""6.3.2 剪枝与知识蒸馏教学示意代码（纯 Python 标准库实现）。

包含五组核心机理演示函数
1. 硬件原生 2:4 半结构化幅值剪枝掩码与稀疏矩阵构造
2. 整输入通道结构化剪枝与无零填充的稠密矩阵物理收缩
3. 含激活离群通道下的 Wanda 权重乘激活范数剪枝与纯幅值剪枝重构误差对比
4. 弹性嵌套前馈子网按神经元重要性排序的按需切片抽取
5. 高温软标签知识蒸馏 KL 散度损失、解析梯度与 T^2 梯度缩放因子核验
"""
import math


def prune_2to4_semistructured(weight):
    """对每行每连续 4 个元素执行 2:4 半结构化幅值剪枝，仅保留组内幅值最大的 2 个权重。"""
    pruned = []
    for row in weight:
        assert len(row) % 4 == 0, "列宽须为 4 的整数倍以对齐 2:4 分组"
        new_row = [0.0] * len(row)
        for g in range(0, len(row), 4):
            ranked = sorted(range(4), key=lambda k: (abs(row[g + k]), -k), reverse=True)
            for keep_idx in ranked[:2]:
                new_row[g + keep_idx] = row[g + keep_idx]
        pruned.append(new_row)
    return pruned


def prune_structured_in_channels(weight, x_batch, keep_k):
    """按输入通道权重 L1 范数保留前 keep_k 列，将权重与输入直接物理收缩为稠密小矩阵。"""
    d_out, d_in = len(weight), len(weight[0])
    col_scores = [sum(abs(weight[i][j]) for i in range(d_out)) for j in range(d_in)]
    kept = sorted(
        sorted(range(d_in), key=lambda j: (col_scores[j], -j), reverse=True)[:keep_k]
    )
    w_dense = [[weight[i][j] for j in kept] for i in range(d_out)]
    x_dense = [[sample[j] for j in kept] for sample in x_batch]
    return w_dense, x_dense, kept


def linear_forward(x_batch, weight):
    """计算批量线性变换 Y = X @ W^T，其中 X 形状为 N x d_in，W 形状为 d_out x d_in。"""
    return [
        [sum(x_row[j] * w_row[j] for j in range(len(w_row))) for w_row in weight]
        for x_row in x_batch
    ]


def wanda_row_prune(weight, calib_x, keep_per_row, use_wanda=True):
    """按 Wanda 准则 |W_ij| * ||X_j||_2（或纯幅值）逐输出行保留得分最高的前 keep_per_row 列。"""
    n_samples, d_in = len(calib_x), len(weight[0])
    act_l2 = [math.sqrt(sum(calib_x[n][j] ** 2 for n in range(n_samples))) for j in range(d_in)]
    out_w = []
    for row in weight:
        scores = [abs(row[j]) * (act_l2[j] if use_wanda else 1.0) for j in range(d_in)]
        top_cols = set(sorted(range(d_in), key=lambda j: (scores[j], -j), reverse=True)[:keep_per_row])
        out_w.append([row[j] if j in top_cols else 0.0 for j in range(d_in)])
    return out_w


def wanda_vs_magnitude_prune(weight, calib_x, keep_per_row):
    """对比纯权重幅值准则与激活感知 Wanda 准则在校准集上的免微调剪枝输出重构均方误差。"""
    n_samples = len(calib_x)
    y_orig = linear_forward(calib_x, weight)
    results = {}
    for tag, flag in (("magnitude", False), ("wanda", True)):
        w_hat = wanda_row_prune(weight, calib_x, keep_per_row, use_wanda=flag)
        y_hat = linear_forward(calib_x, w_hat)
        mse = sum(
            (u - v) ** 2 for r0, r1 in zip(y_orig, y_hat) for u, v in zip(r0, r1)
        ) / (n_samples * len(weight))
        results[tag] = {"weight": w_hat, "mse": mse}
    return results


def extract_nested_ffn_submodel(w_up, w_down, neuron_scores, target_dim):
    """按中间神经元重要性重排并切片抽取中间维为 target_dim 的紧凑稠密前馈子网。"""
    inter_dim = len(w_up)
    order = sorted(range(inter_dim), key=lambda k: (neuron_scores[k], -k), reverse=True)
    kept = order[:target_dim]
    sub_w_up = [w_up[k][:] for k in kept]
    sub_w_down = [[row[k] for k in kept] for row in w_down]
    return sub_w_up, sub_w_down, kept


def softmax_temp(logits, temp=1.0):
    """计算带温度系数 temp 的数值稳定 Softmax 概率分布。"""
    scaled = [z / temp for z in logits]
    m = max(scaled)
    exps = [math.exp(v - m) for v in scaled]
    s = sum(exps)
    return [e / s for e in exps]


def kd_kl_loss_and_grad(student_logits, teacher_logits, temp):
    """计算温度 temp 下软标签 KL 散度蒸馏损失及其对学生对数几率的未缩放与 T^2 补偿梯度。"""
    p_s = softmax_temp(student_logits, temp)
    p_t = softmax_temp(teacher_logits, temp)
    kl_loss = sum(pt * math.log(pt / ps) for pt, ps in zip(p_t, p_s) if pt > 0.0)
    raw_grad = [(ps - pt) / temp for ps, pt in zip(p_s, p_t)]
    scaled_grad = [(temp ** 2) * g for g in raw_grad]
    return kl_loss, raw_grad, scaled_grad


def discrete_kl_divergence(p_target, q_model, mode="forward", eps=1e-12):
    """计算离散分布间的前向 KL(P || Q)（均值寻求）或反向 KL(Q || P)（模式寻求）。"""
    if mode == "forward":
        return sum(
            p * math.log(max(p, eps) / max(q, eps)) for p, q in zip(p_target, q_model) if p > 0.0
        )
    if mode == "reverse":
        return sum(
            q * math.log(max(q, eps) / max(p, eps)) for p, q in zip(p_target, q_model) if q > 0.0
        )
    raise ValueError("mode must be 'forward' or 'reverse'")
