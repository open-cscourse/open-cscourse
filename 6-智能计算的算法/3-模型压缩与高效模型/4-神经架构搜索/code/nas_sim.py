"""6.3.4 神经架构搜索教学示意代码：连续松弛、单路径超网、免训练代理、延迟查找表与帕累托进化搜索。"""
import math
import random


def softmax_weights(alphas):
    """对单条边上的候选算子架构参数做数值稳定 Softmax 归一化。"""
    m = max(alphas)
    exps = [math.exp(a - m) for a in alphas]
    total = sum(exps)
    return [e / total for e in exps]


def darts_mixed_edge(x_vec, alphas, ops):
    """按连续松弛概率对候选算子输出加权求和，得到混合边输出向量。"""
    probs = softmax_weights(alphas)
    out = [0.0] * len(x_vec)
    for p, op_fn in zip(probs, ops):
        y_vec = op_fn(x_vec)
        for i, val in enumerate(y_vec):
            out[i] += p * val
    return out


def discretize_arch(edge_alphas, op_names):
    """搜索结束后在每条边上取架构权重最大的候选算子导出离散子网。"""
    chosen = []
    for alphas in edge_alphas:
        best_idx = max(range(len(alphas)), key=lambda k: alphas[k])
        chosen.append(op_names[best_idx])
    return chosen


def darts_bilevel_step(x_train, y_train, x_val, y_val, op_scales, alphas, base_ops,
                       lr_w=0.2, lr_alpha=0.5):
    """单步交替执行训练集算子参数更新与验证集架构参数更新（一阶近似）。"""
    # 内层步骤在训练集上固定架构参数 alphas，更新各候选算子缩放权重 op_scales
    probs = softmax_weights(alphas)
    base_train = [fn(x_train) for fn in base_ops]
    pred_tr = [
        sum(probs[k] * op_scales[k] * base_train[k][i] for k in range(len(base_ops)))
        for i in range(len(x_train))
    ]
    n_tr = float(len(x_train))
    for k in range(len(base_ops)):
        grad_w = sum(
            2.0 * (pred_tr[i] - y_train[i]) * probs[k] * base_train[k][i]
            for i in range(len(x_train))
        ) / n_tr
        op_scales[k] -= lr_w * grad_w

    # 外层步骤在验证集上基于更新后的 op_scales，更新架构参数 alphas
    base_val = [fn(x_val) for fn in base_ops]
    branch_val = [[op_scales[k] * v for v in base_val[k]] for k in range(len(base_ops))]
    pred_val = [
        sum(probs[k] * branch_val[k][i] for k in range(len(base_ops)))
        for i in range(len(x_val))
    ]
    n_val = float(len(x_val))
    grad_p = [
        sum(2.0 * (pred_val[i] - y_val[i]) * branch_val[k][i] for i in range(len(x_val))) / n_val
        for k in range(len(base_ops))
    ]
    dot_gp = sum(probs[k] * grad_p[k] for k in range(len(base_ops)))
    for k in range(len(alphas)):
        grad_alpha = probs[k] * (grad_p[k] - dot_gp)
        alphas[k] -= lr_alpha * grad_alpha


def spos_train_step(supernet_w, x_scalar, y_target, rng, lr=0.1):
    """单路径均匀采样超网训练步，每层仅激活并更新一条随机采样的候选分支。"""
    path = [rng.randrange(len(ops)) for ops in supernet_w]
    acts = [x_scalar]
    for l, op in enumerate(path):
        acts.append(acts[-1] * supernet_w[l][op])
    grad = 2.0 * (acts[-1] - y_target)
    for l in range(len(path) - 1, -1, -1):
        op, w_old = path[l], supernet_w[l][path[l]]
        supernet_w[l][op] = w_old - lr * grad * acts[l]
        grad = grad * w_old
    return path, (acts[-1] - y_target) ** 2


def synflow_proxy_score(layer_weights):
    """免训练零样本 SynFlow 代理打分，在全一输入与绝对值权重下汇总突触显著性。"""
    abs_mats = [[[abs(w) for w in row] for row in mat] for mat in layer_weights]
    acts = [[1.0] * len(abs_mats[0][0])]
    for mat in abs_mats:
        nxt = [sum(w * a for w, a in zip(row, acts[-1])) for row in mat]
        acts.append(nxt)
    grad = [1.0] * len(acts[-1])
    score = 0.0
    for idx in range(len(abs_mats) - 1, -1, -1):
        mat = abs_mats[idx]
        prev_act = acts[idx]
        prev_grad = [0.0] * len(prev_act)
        for r, row in enumerate(mat):
            for c, w_abs in enumerate(row):
                score += w_abs * (grad[r] * prev_act[c])
                prev_grad[c] += grad[r] * w_abs
        grad = prev_grad
    return score


def predict_lut_latency(arch, latency_lut):
    """查逐层算子硬件查找表，累加预测端到端延迟、总计算量并统计峰值激活内存。"""
    total_ms = 0.0
    total_flops = 0.0
    peak_kb = 0.0
    for layer_idx, op_name in enumerate(arch):
        entry = latency_lut[(layer_idx, op_name)]
        total_ms += entry["latency_ms"]
        total_flops += entry["flops_m"]
        if entry["peak_kb"] > peak_kb:
            peak_kb = entry["peak_kb"]
    return {"latency_ms": round(total_ms, 3), "flops_m": round(total_flops, 2), "peak_kb": peak_kb}


def expected_lut_latency(layer_probs, op_names, latency_lut):
    """计算连续松弛架构分布下的可微期望硬件延迟，供硬件感知梯度搜索使用。"""
    exp_ms = 0.0
    for layer_idx, probs in enumerate(layer_probs):
        for p, op_name in zip(probs, op_names):
            exp_ms += p * latency_lut[(layer_idx, op_name)]["latency_ms"]
    return exp_ms


def pareto_frontier(candidates):
    """在最大化准确率、最小化实测延迟的双目标空间提取非支配帕累托最优前沿。"""
    ordered = sorted(candidates, key=lambda c: (c["latency_ms"], -c["acc"]))
    frontier = []
    best_acc = -1.0
    for cand in ordered:
        if cand["acc"] > best_acc:
            if frontier and frontier[-1]["latency_ms"] == cand["latency_ms"]:
                frontier[-1] = cand
            else:
                frontier.append(cand)
            best_acc = cand["acc"]
    return frontier


def aging_evolution_hw_search(op_names, num_layers, eval_fn, latency_limit_ms,
                              pop_size=12, sample_size=4, steps=40, seed=42):
    """带硬件延迟硬约束的老化进化架构搜索，每步变异锦标赛最优父代并淘汰最老个体。"""
    rng = random.Random(seed)
    population = []
    best_valid = None

    def score_arch(arch):
        nonlocal best_valid
        metrics = eval_fn(arch)
        valid = metrics["latency_ms"] <= latency_limit_ms
        # 超出硬件延迟上限时施加线性罚分，引导早期种群向合法延迟区间收敛
        over_ms = max(0.0, metrics["latency_ms"] - latency_limit_ms)
        fitness = metrics["acc"] - 5.0 * over_ms
        record = {"arch": list(arch), "acc": metrics["acc"],
                  "latency_ms": metrics["latency_ms"], "fitness": fitness}
        if valid and (best_valid is None or record["acc"] > best_valid["acc"]):
            best_valid = record
        return record

    while len(population) < pop_size:
        init_arch = [rng.choice(op_names) for _ in range(num_layers)]
        population.append(score_arch(init_arch))

    for _ in range(steps):
        tour = rng.sample(population, sample_size)
        parent = max(tour, key=lambda item: item["fitness"])
        child_arch = list(parent["arch"])
        mut_layer = rng.randrange(num_layers)
        choices = [op for op in op_names if op != child_arch[mut_layer]]
        child_arch[mut_layer] = rng.choice(choices)
        population.append(score_arch(child_arch))
        population.pop(0)  # 淘汰最早进入队列的老个体，保持种群持续探索活力
    return best_valid
