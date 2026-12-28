# 对齐与强化学习后训练

## 本节逻辑脉络与核心问题

<!-- 大纲 序列决策与近端策略优化 -->

![](fig/roadmap.svg){width=74%}

词元级监督微调受困于示范上限与暴露偏差；本节依次剖析策略梯度与 PPO、偏好对齐与 DPO、可验证推理 GRPO 以及多步交互智能体训练。

## 广义优势估计与 PPO 非对称比率截断实现

::: {.并排 left=50%}
```python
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
```

```python
def ppo_clipped_objective(logp_new, logp_old, advantage, eps=0.2):
    """计算单步 PPO 截断替代目标及其对当前策略对数概率的解析梯度。"""
    ratio = math.exp(logp_new - logp_old)
    clipped = min(max(ratio, 1.0 - eps), 1.0 + eps)
    unclipped_term = ratio * advantage
    clipped_term = clipped * advantage
    if unclipped_term <= clipped_term:
        return unclipped_term, ratio, unclipped_term
    return clipped_term, ratio, 0.0
```
:::

逆序递推 GAE 折中单步差分与蒙特卡洛方差；截断目标按优势符号非对称阻断越界更新，配合参考策略散度惩罚防止策略崩塌。

## 人类反馈强化学习四模型循环与直接偏好优化

<!-- 大纲 人类反馈强化学习与偏好优化 -->

![](fig/rlhf_vs_dpo.svg){width=73%}

在线 RLHF 需同步驻留演员、评论家、参考与奖励四套模型（约 $36 P$ 字节）；DPO 利用最优策略闭式反解抵消配分函数，将静态显存减半至 $18 P$。

## 成对偏好奖励损失与 DPO 隐式错排权重

::: {.并排 left=48%}
```python
def bradley_terry_loss(r_chosen, r_rejected):
    """计算成对偏好奖励模型的负对数似然损失 -ln(sigmoid(r_w - r_l))。"""
    margin = r_chosen - r_rejected
    return math.log1p(math.exp(-abs(margin))) + (0.0 if margin >= 0.0 else -margin)
```

```python
def dpo_loss_and_implicit_gap(logp_pi_w, logp_pi_l, logp_ref_w, logp_ref_l, beta=0.1):
    """计算直接偏好优化 DPO 的损失值、隐式奖励差与错排梯度权重。"""
    r_hat_w = beta * (logp_pi_w - logp_ref_w)
    r_hat_l = beta * (logp_pi_l - logp_ref_l)
    gap = r_hat_w - r_hat_l
    loss = bradley_terry_loss(r_hat_w, r_hat_l)
    grad_weight = 1.0 / (1.0 + math.exp(gap)) if gap >= -40.0 else 1.0
    return loss, gap, grad_weight
```
:::

数值稳定展开消除大负边距指数上溢；隐式奖励差梯度权重对错排样本自动放大纠偏力度，排序正确时平滑衰减防过拟合。

## 评论家拟合瓶颈与 GRPO 组内相对优势归一化

<!-- 大纲 可验证奖励、GRPO 与推理扩展 -->

![](fig/ppo_vs_grpo.svg){width=74%}

长思维链下价值评论家开销巨大且拟合困难；GRPO 对同一问题并行采样 $G$ 条轨迹，以组内奖励均值与标准差直接归一化充当优势并免除评论家。

## GRPO 组相对优势与静态模型状态显存核算

::: {.并排 left=48%}
```python
def grpo_group_advantages(group_rewards, eps=1e-8):
    """对同一提示采样的 G 条回答按组内奖励均值与标准差归一化计算相对优势。"""
    g_size = len(group_rewards)
    mean_r = sum(group_rewards) / g_size
    var_r = sum((r - mean_r) ** 2 for r in group_rewards) / g_size
    std_r = math.sqrt(var_r)
    if std_r < eps:
        return [0.0] * g_size
    return [(r - mean_r) / (std_r + eps) for r in group_rewards]
```

```python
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
```
:::

全对或全错零方差组优势自动归零；配合确定性规则验证器后，$7\text{B}$ 模型静态训练状态显存从 $252\text{ GB}$ 精准降至 $126\text{ GB}$。

## 测试时计算扩展与推理大模型五阶段训练路线

![](fig/reasoning_scaling.svg){width=73%}

测试时扩展沿并行采样投票、过程奖励树搜索与顺序长链反思释放解码算力；工业推理模型串联冷启动、GRPO、拒绝采样、全场景对齐与小模型蒸馏。

## 多步工具交互智能体轨迹与隔离确定性沙箱

<!-- 大纲 智能体强化学习与环境沙箱 -->

![](fig/agentic_rl.svg){width=75%}

交错交互轨迹须屏蔽外部观察词元梯度；环境沙箱依托写时复制快照、离线固定索引、超时熔断与只读隐藏测试分区严防越权篡改刷分。

## 多轮交互中的环境观察词元动作掩码实现

```python
def agentic_masked_pg_loss(token_logprobs, action_mask, token_advantages):
    """仅对智能体生成的动作词元 (mask=1) 累加策略梯度损失，屏蔽环境观察词元 (mask=0)。"""
    active_count = sum(1 for m in action_mask if m == 1)
    if active_count == 0:
        return 0.0
    weighted_sum = sum(
        -lp * adv for lp, m, adv in zip(token_logprobs, action_mask, token_advantages) if m == 1
    )
    return weighted_sum / active_count
```

外部沙箱返回的报错堆栈与检索文本独立于策略参数 $\theta$，仅对 `mask=1` 的智能体动作词元累加对数似然梯度可消除伪造工具输出幻觉。
