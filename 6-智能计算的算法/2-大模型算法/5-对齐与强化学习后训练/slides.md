# 对齐与强化学习后训练

## 自回归序列的马尔可夫决策建模与广义优势估计
<!-- 大纲 策略梯度与近端策略优化 -->

![](fig/mdp_gae.svg){width=64%}

自回归解码以提示加已生成前缀作为确定性状态，策略梯度以累积回报充当有符号步长调整采样词元概率。减去仅依赖状态的价值评论家基线绝不引入梯度偏差，配合广义优势估计可在 $O(T)$ 时间内折中估计偏差与采样方差。

## 近端策略优化的非对称概率比率截断边界

![](fig/ppo_clip.svg){width=64%}

复用旧策略缓存轨迹执行多步更新时，近端策略优化通过外层取小算子对新旧策略概率比率施加一阶软信赖域约束。正优势在比率越过 $1 + \epsilon$ 时清零梯度防概率膨胀，负优势在比率跌破 $1 - \epsilon$ 时清零梯度防过度抹杀词元，再叠加参考策略 KL 散度惩罚抑制奖励黑客。

## 逆序广义优势递推与单步截断目标实现

::: {.并排 left=55%}
| 参数条件 | 算法退化或梯度响应行为 |
| --- | --- |
| $\lambda = 0$ | 退化为低方差一步时序差分残差 $\delta_t$ |
| $\lambda = 1$ | 裂项相消还原无偏蒙特卡洛减基线估计 |
| $\hat{A}_t > 0,\; r_t > 1+\epsilon$ | 截断项更小，梯度清零阻止过度推高 |
| $\hat{A}_t < 0,\; r_t < 1-\epsilon$ | 截断项更小，梯度清零防止过度打压 |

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

逆序递推 `gae_advantages` 与非对称阻断 `ppo_clipped_objective` 共同构成了在线策略更新的稳定内核。

## 在线人类反馈强化学习的四模型协同与显存开销
<!-- 大纲 人类反馈强化学习与直接偏好优化 -->

![](fig/rlhf_four_models.svg){width=64%}

三阶段人类反馈强化学习先从成对优选与劣选比较中基于 Bradley-Terry 模型拟合标量奖励模型。在线 PPO 阶段须在显存中同步驻留可训练演员、可训练评论家、冻结参考策略与冻结奖励模型四套权重，混合精度 AdamW 下仅静态模型状态即占用 $36 P\text{ GB}$ 显存。

## 直接偏好优化的闭式映射与配分函数抵消

![](fig/dpo_bijection.svg){width=64%}

直接偏好优化利用带 KL 散度约束奖励最大化问题的唯一闭式最优解，将潜在奖励反解为当前策略与参考策略的对数概率比加配分函数项。代入同提示成对奖励差后难解配分函数精确抵消，免除奖励模型与评论家并将静态状态显存减半至 $18 P\text{ GB}$。

## 成对偏好损失与隐式奖励错排权重实现

::: {.并排 left=55%}
| 隐式奖励排序状态 | 错排权重与梯度更新行为 |
| --- | --- |
| $\hat{r}_\theta(y_w) < \hat{r}_\theta(y_l)$ | 权重 $w_\theta > 0.5$，自动放大纠偏梯度 |
| $\hat{r}_\theta(y_w) = \hat{r}_\theta(y_l)$ | 权重 $w_\theta = 0.5$，对优选与劣选均衡施力 |
| $\hat{r}_\theta(y_w) \gg \hat{r}_\theta(y_l)$ | 权重 $w_\theta \to 0$，平滑衰减抑制过拟合 |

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

按边距绝对值展开的 `bradley_terry_loss` 消除指数上溢，自适应错排权重保障离线偏好对齐稳定收敛。

## 可验证奖励强化学习与组相对策略优化
<!-- 大纲 可验证奖励、GRPO 与推理训练 -->

![](fig/grpo_group.svg){width=64%}

数学与代码任务依托编译器和符号引擎提供零幻觉的可验证奖励信号，彻底消除针对神经网络打分器的投机漏洞。组相对策略优化对同一问题并行采样 $G$ 条轨迹，直接用组内奖励均值与标准差构造相对优势，完全省去同规模价值评论家网络。

## 组内优势标准化与静态模型状态显存核算

::: {.并排 left=55%}
| 后训练范式 | 常驻模型集合 | $7\text{B}$ 静态显存 |
| --- | --- | --- |
| 在线 RLHF 与 PPO | 演员、评论家、参考、奖励 | $252\text{ GB}$ |
| 直接偏好优化 DPO | 演员策略、参考策略 | $126\text{ GB}$ |
| RLVR 与 GRPO | 演员策略、参考策略 | $126\text{ GB}$ |
| 去参考策略变体 | 仅可训练演员策略 | $112\text{ GB}$ |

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
    trainable_bytes_per_param = 16
    frozen_bytes_per_param = 2
    total = (trainable_bytes_per_param + frozen_bytes_per_param) * param_billions
    if use_critic:
        total += trainable_bytes_per_param * param_billions
    if use_neural_rm:
        total += frozen_bytes_per_param * param_billions
    return total
```
:::

零方差退化组由 `grpo_group_advantages` 安全置零，配合全组词元归一化与放宽上界截断保护低频反思词探索。

## 测试时计算扩展与推理模型五阶段训练路线

![](fig/reasoning_pipeline.svg){width=64%}

测试时计算扩展沿并行多路径投票选优、过程奖励树搜索剪枝与顺序长思维链试错回溯三条路径动态释放推理解码算力。工业级推理大模型串联长链冷启动、大规模 GRPO 推理强化、拒绝采样混合微调、全场景安全对齐以及面向轻量小模型的策略知识蒸馏五个阶段。

## 多轮工具交互轨迹掩码与隔离确定性沙箱
<!-- 大纲 智能体强化学习与隔离沙箱 -->

![](fig/agentic_sandbox.svg){width=64%}

多轮智能体交互轨迹由策略生成的动作段与外部沙箱返回的观察段交错拼接而成，环境转移核不含模型参数，因此必须仅对 $m_t = 1$ 的动作词元回传梯度。环境工程依托写时复制容器快照、超时熔断与只读隐藏测试分区，严防模型篡改测试断言或翻阅历史提交刷分。

## 多轮交互中的环境观察词元掩码损失实现

::: {.并排 left=55%}
| 轨迹片段类型 | 掩码取值 | 梯度处理原则 |
| --- | --- | --- |
| 用户任务提示 $x$ | $m_t = 0$ | 屏蔽梯度，不拟合输入分布 |
| 思考与工具调用 $a^{(k)}$ | $m_t = 1$ | 计入策略梯度与比率截断 |
| 沙箱返回观察 $o^{(k)}$ | $m_t = 0$ | 屏蔽梯度，防伪造工具输出 |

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
:::

函数 `agentic_masked_pg_loss` 严格屏蔽外部观察词元梯度，配合势函数奖励塑形与课程学习化解长视界冷启动难题。
