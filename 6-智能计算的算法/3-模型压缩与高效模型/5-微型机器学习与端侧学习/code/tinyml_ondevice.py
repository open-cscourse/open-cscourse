"""6.3.5 微型机器学习与端侧学习配套教学示意代码（纯 Python 标准库实现）。"""
import math


def valid_conv3x3_relu(feat, kernel):
    """在三维特征图 H x W x C_in 上执行无填充 3x3 卷积与 ReLU 激活。"""
    h, w, c_in = len(feat), len(feat[0]), len(feat[0][0])
    c_out = len(kernel)
    out_h, out_w = h - 2, w - 2
    out = [[[0.0] * c_out for _ in range(out_w)] for _ in range(out_h)]
    for r in range(out_h):
        for c in range(out_w):
            for co in range(c_out):
                acc = 0.0
                for ci in range(c_in):
                    for kr in range(3):
                        for kc in range(3):
                            acc += feat[r + kr][c + kc][ci] * kernel[co][ci][kr][kc]
                out[r][c][co] = acc if acc > 0.0 else 0.0
    return out


def layerwise_stage_infer(x, kernels):
    """传统逐层全图推理，统计乒乓双缓冲机制下的峰值读写激活元素个数。"""
    cur = x
    peak_elems = 0
    for ker in kernels:
        nxt = valid_conv3x3_relu(cur, ker)
        cur_elems = len(cur) * len(cur[0]) * len(cur[0][0])
        nxt_elems = len(nxt) * len(nxt[0]) * len(nxt[0][0])
        peak_elems = max(peak_elems, cur_elems + nxt_elems)
        cur = nxt
    return cur, peak_elems


def patch_based_stage_infer(x, kernels, patch_hw):
    """按空间小块分片局部推进多层推理，消除浅层全图扩张中间激活尖峰。"""
    m_layers = len(kernels)
    h_in, w_in = len(x), len(x[0])
    h_out, w_out = h_in - 2 * m_layers, w_in - 2 * m_layers
    c_out = len(kernels[-1])
    stitched = [[[0.0] * c_out for _ in range(w_out)] for _ in range(h_out)]
    patch_peak = 0
    for r0 in range(0, h_out, patch_hw):
        for c0 in range(0, w_out, patch_hw):
            ph = min(patch_hw, h_out - r0)
            pw = min(patch_hw, w_out - c0)
            # 沿感受野反向截取覆盖当前输出小块所需的重叠输入区域
            cur = [row[c0 : c0 + pw + 2 * m_layers] for row in x[r0 : r0 + ph + 2 * m_layers]]
            for idx, ker in enumerate(kernels):
                nxt = valid_conv3x3_relu(cur, ker)
                c_e = len(cur) * len(cur[0]) * len(cur[0][0])
                n_e = len(nxt) * len(nxt[0]) * len(nxt[0][0])
                # 阶段末层输出直接写入紧凑拼接区，无需额外开辟独立输出块
                step_buf = c_e if idx == m_layers - 1 else (c_e + n_e)
                patch_peak = max(patch_peak, step_buf)
                cur = nxt
            for dr in range(ph):
                for dc in range(pw):
                    stitched[r0 + dr][c0 + dc] = cur[dr][dc]
    out_elems = h_out * w_out * c_out
    return stitched, out_elems + patch_peak


def training_sram_ledger(layers, mode, bias_start=0, sparse_plan=None,
                         lora_rank=4, act_bytes=1, param_bytes=1):
    """核算不同端侧微调策略的前向保存激活字节数与可训练参数驻留字节数。"""
    sparse_plan = sparse_plan or {}
    n_layers = len(layers)
    saved_act = 0
    trainable_params = 0
    if mode == "full":
        earliest = 0
    elif mode == "head_only":
        earliest = n_layers - 1
    elif mode in ("bias_only", "sparse"):
        earliest = min([bias_start] + list(sparse_plan.keys()))
    elif mode == "lora":
        earliest = 0
    else:
        raise ValueError("unknown mode")

    for idx, lyr in enumerate(layers):
        in_c, out_c = lyr["in_c"], lyr["out_c"]
        h, w, k = lyr["h"], lyr["w"], lyr["k"]
        in_elems = in_c * h * w
        out_elems = out_c * h * w
        is_head = idx == n_layers - 1
        # 反传经过的隐藏层需要保存 1 比特 ReLU 门控掩码以传递上游激活梯度
        if idx >= earliest and not is_head:
            saved_act += math.ceil(out_elems / 8)
        if mode == "full":
            saved_act += in_elems * act_bytes
            trainable_params += (out_c * in_c * k * k + out_c) * param_bytes
        elif mode == "head_only" and is_head:
            saved_act += in_elems * act_bytes
            trainable_params += (out_c * in_c * k * k + out_c) * param_bytes
        elif mode == "bias_only":
            if is_head:
                saved_act += in_elems * act_bytes
                trainable_params += (out_c * in_c * k * k + out_c) * param_bytes
            elif idx >= bias_start:
                trainable_params += out_c * param_bytes
        elif mode == "lora":
            # 低秩微调大幅压缩可训参数，但求低秩下投影矩阵梯度仍须缓存完整输入激活
            saved_act += in_elems * act_bytes
            trainable_params += lora_rank * (in_c * k * k + out_c) * param_bytes
        elif mode == "sparse":
            if is_head:
                saved_act += in_elems * act_bytes
                trainable_params += (out_c * in_c * k * k + out_c) * param_bytes
            else:
                if idx >= bias_start:
                    trainable_params += out_c * param_bytes
                if idx in sparse_plan:
                    keep_c = max(1, int(round(in_c * sparse_plan[idx])))
                    saved_act += keep_c * h * w * act_bytes
                    trainable_params += (out_c * keep_c * k * k) * param_bytes
    return {
        "saved_act_bytes": saved_act,
        "trainable_sram_bytes": trainable_params,
        "total_train_sram_bytes": saved_act + trainable_params,
    }


def select_sparse_update_plan(candidates, sram_budget):
    """在给定片上内存预算下，利用分组动态规划挑选精度增益最大的稀疏层与通道比例。"""
    by_layer = {}
    for layer_idx, ratio, acc_gain, cost_bytes in candidates:
        by_layer.setdefault(layer_idx, []).append((ratio, acc_gain, cost_bytes))
    dp = {0: (0.0, {})}
    for layer_idx in sorted(by_layer):
        nxt_dp = dict(dp)
        for used_b, (gain_so_far, plan_so_far) in dp.items():
            for ratio, gain, cost in by_layer[layer_idx]:
                nb, ng = used_b + cost, gain_so_far + gain
                if nb <= sram_budget and (nb not in nxt_dp or ng > nxt_dp[nb][0]):
                    nxt_dp[nb] = (ng, {**plan_so_far, layer_idx: ratio})
        dp = nxt_dp
    best_cost, (best_gain, best_plan) = max(dp.items(), key=lambda kv: (kv[1][0], -kv[0]))
    return {"gain": round(best_gain, 4), "cost_bytes": best_cost, "plan": best_plan}


def qas_quantized_sgd_step(q_w, s_w, q_b, s_x, grad_qw, grad_qb, lr, use_qas=True):
    """对比朴素整数梯度更新与量化感知缩放（QAS）修正后的定点权重偏置更新。"""
    s_b = s_w * s_x
    w_fix = (1.0 / (s_w * s_w)) if use_qas else 1.0
    b_fix = (1.0 / (s_b * s_b)) if use_qas else 1.0
    new_qw = [max(-127, min(127, int(round(q - lr * w_fix * g)))) for q, g in zip(q_w, grad_qw)]
    new_qb = [int(round(q - lr * b_fix * g)) for q, g in zip(q_b, grad_qb)]
    return new_qw, new_qb, [q * s_w for q in new_qw], [q * s_b for q in new_qb]


def sigmoid(z):
    """数值稳定的标量逻辑斯谛激活函数。"""
    return 1.0 / (1.0 + math.exp(-max(-30.0, min(30.0, z))))


def estimate_diagonal_fisher(weights, dataset):
    """在旧任务样本分布上按模型预测分布计算对角费舍尔信息重要度。"""
    fisher = [0.0] * len(weights)
    for x, _ in dataset:
        p = sigmoid(sum(w * xi for w, xi in zip(weights, x)))
        var_y = p * (1.0 - p)
        for i, xi in enumerate(x):
            fisher[i] += var_y * xi * xi
    return [f / len(dataset) for f in fisher]


def train_continual_ewc(w_init, dataset, lr, steps, fisher=None, w_anchor=None, ewc_lambda=0.0):
    """带弹性权重固化（EWC）二次正则惩罚的端侧流式适应更新。"""
    w = list(w_init)
    for _ in range(steps):
        grad = [0.0] * len(w)
        for x, y in dataset:
            err = sigmoid(sum(wi * xi for wi, xi in zip(w, x))) - y
            for i, xi in enumerate(x):
                grad[i] += err * xi / len(dataset)
        if fisher is not None and w_anchor is not None and ewc_lambda > 0.0:
            for i in range(len(w)):
                grad[i] += ewc_lambda * fisher[i] * (w[i] - w_anchor[i])
        w = [wi - lr * gi for wi, gi in zip(w, grad)]
    return w
