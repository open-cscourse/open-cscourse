"""6.2.5 对齐与强化学习后训练教学示意代码（纯 Python 标准库实现）。"""
import math


def bradley_terry_loss(r_chosen, r_rejected):
    """计算成对偏好奖励模型的负对数似然损失 -ln(sigmoid(r_w - r_l))。"""
    margin = r_chosen - r_rejected
    return math.log1p(math.exp(-abs(margin))) + (0.0 if margin >= 0.0 else -margin)


def dpo_loss_and_implicit_gap(logp_pi_w, logp_pi_l, logp_ref_w, logp_ref_l, beta=0.1):
    """计算直接偏好优化 DPO 的损失值、隐式奖励差与错排梯度权重。"""
    r_hat_w = beta * (logp_pi_w - logp_ref_w)
    r_hat_l = beta * (logp_pi_l - logp_ref_l)
    gap = r_hat_w - r_hat_l
    loss = bradley_terry_loss(r_hat_w, r_hat_l)
    grad_weight = 1.0 / (1.0 + math.exp(gap)) if gap >= -40.0 else 1.0
    return loss, gap, grad_weight


def gae_advantages(rewards, values, gamma=0.99, lam=0.95):
    """逆序递推计算广义优势估计 GAE，末态之后价值视为 0。"""
    n_steps = len(rewards)
    advantages = [0.0] * n_steps
    gae = 0.0
    for t in range(n_steps - 1, -1, -1):
        next_val = values[t + 1] if (t + 1) < n_steps else 0.0
        delta = rewards[t] + gamma * next_val - values[t]
        gae = delta + gamma * lam * gae
        advantages[t] = gae
    return advantages


def ppo_clipped_objective(logp_new, logp_old, advantage, eps=0.2):
    """计算单步 PPO 截断替代目标及其对当前策略对数概率的解析梯度。"""
    ratio = math.exp(logp_new - logp_old)
    clipped = min(max(ratio, 1.0 - eps), 1.0 + eps)
    unclipped_term = ratio * advantage
    clipped_term = clipped * advantage
    if unclipped_term <= clipped_term:
        return unclipped_term, ratio, unclipped_term
    return clipped_term, ratio, 0.0


def grpo_group_advantages(group_rewards, eps=1e-8):
    """对同一提示采样的 G 条回答按组内奖励均值与标准差归一化计算相对优势。"""
    g_size = len(group_rewards)
    mean_r = sum(group_rewards) / g_size
    var_r = sum((r - mean_r) ** 2 for r in group_rewards) / g_size
    std_r = math.sqrt(var_r)
    if std_r < eps:
        return [0.0] * g_size
    return [(r - mean_r) / (std_r + eps) for r in group_rewards]


def rl_state_memory_gb(param_billions, use_critic=True, use_neural_rm=True):
    """核算混合精度 AdamW 下强化学习后训练静态模型状态显存（单位 GB，10^9 字节）。"""
    trainable_bytes_per_param = 16  # BF16 权重 2B + BF16 梯度 2B + FP32 主权重与一二阶动量 12B
    frozen_bytes_per_param = 2      # 冻结模型仅保存 BF16 推理权重 2B
    total = (trainable_bytes_per_param + frozen_bytes_per_param) * param_billions  # 演员 + 参考模型
    if use_critic:
        total += trainable_bytes_per_param * param_billions
    if use_neural_rm:
        total += frozen_bytes_per_param * param_billions
    return total


def agentic_masked_pg_loss(token_logprobs, action_mask, token_advantages):
    """仅对智能体生成的动作词元 (mask=1) 累加策略梯度损失，屏蔽环境观察词元 (mask=0)。"""
    active_count = sum(1 for m in action_mask if m == 1)
    if active_count == 0:
        return 0.0
    weighted_sum = sum(
        -lp * adv for lp, m, adv in zip(token_logprobs, action_mask, token_advantages) if m == 1
    )
    return weighted_sum / active_count
