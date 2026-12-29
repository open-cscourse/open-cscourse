"""无损投机采样、期望加速比模型与树形注意力掩码验证（纯 Python 标准库实现）。"""

import math
import random


def sample_categorical(probs: list[float], rng: random.Random) -> int:
    """按离散概率分布采样一个词元下标。"""
    threshold = rng.random()
    cumulative = 0.0
    for idx, prob in enumerate(probs):
        cumulative += prob
        if threshold <= cumulative:
            return idx
    return len(probs) - 1


def speculative_step(
    draft_probs: list[list[float]],
    draft_tokens: list[int],
    target_probs: list[list[float]],
    rng: random.Random,
) -> list[int]:
    """执行一轮草稿长度为 gamma 的无损投机采样，产出 1 至 gamma+1 个词元。"""
    gamma = len(draft_tokens)
    accepted: list[int] = []
    for i in range(gamma):
        x = draft_tokens[i]
        p_i, q_i = target_probs[i], draft_probs[i]
        accept_prob = 1.0 if q_i[x] <= 0.0 else min(1.0, p_i[x] / q_i[x])
        if rng.random() < accept_prob:
            accepted.append(x)
        else:
            residual = [max(0.0, p_v - q_v) for p_v, q_v in zip(p_i, q_i)]
            mass = sum(residual)
            norm_res = [r / mass for r in residual]
            accepted.append(sample_categorical(norm_res, rng))
            return accepted
    # 全部 gamma 个草稿均被接受时，额外从目标模型第 gamma+1 个分布采样奖励词元
    accepted.append(sample_categorical(target_probs[gamma], rng))
    return accepted


def expected_speedup(alpha: float, gamma: int, cost_ratio: float) -> tuple[float, float]:
    """计算条件接受率 alpha、草稿步数 gamma 与相对成本 c 下的期望词元数和墙上加速比。"""
    if abs(1.0 - alpha) < 1e-12:
        expected_tokens = float(gamma + 1)
    else:
        expected_tokens = (1.0 - alpha ** (gamma + 1)) / (1.0 - alpha)
    speedup = expected_tokens / (cost_ratio * gamma + 1.0)
    return expected_tokens, speedup


# 由父节点下标数组构造拓扑感知的树形因果掩码（1 表示祖先可见，0 表示屏蔽）
def build_tree_mask(parents: list[int]) -> list[list[int]]:
    n = len(parents)
    mask = [[0] * n for _ in range(n)]
    for node in range(n):
        anc = node
        while anc != -1:
            mask[node][anc] = 1
            anc = parents[anc]
    return mask


def verify_greedy_tree(
    parents: list[int],
    node_tokens: list[int],
    target_argmax: list[int],
) -> tuple[list[int], list[int]]:
    """在单次目标模型树前向结果上执行贪心树路径验证，返回接受词元序列与节点路径。"""
    children: list[list[int]] = [[] for _ in parents]
    for idx, parent in enumerate(parents):
        if parent != -1:
            children[parent].append(idx)

    accepted_tokens: list[int] = []
    accepted_nodes: list[int] = [0]
    cur = 0
    while True:
        pred_token = target_argmax[cur]
        accepted_tokens.append(pred_token)
        matched_child = -1
        for child in children[cur]:
            if node_tokens[child] == pred_token:
                matched_child = child
                break
        if matched_child == -1:
            break
        cur = matched_child
        accepted_nodes.append(cur)
    return accepted_tokens, accepted_nodes


def total_variation_acceptance(p: list[float], q: list[float]) -> float:
    """计算单步理论接受率 alpha = sum_v min(p(v), q(v)) = 1 - D_TV(p, q)。"""
    tv = 0.5 * sum(abs(pv - qv) for pv, qv in zip(p, q))
    return 1.0 - tv
