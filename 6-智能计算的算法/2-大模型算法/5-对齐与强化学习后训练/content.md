# 对齐与强化学习后训练

在 6.2.4 中，监督微调（supervised fine-tuning，简称 SFT）借助人工指令与示范回答对，通过最大化词元级条件对数似然引导预训练基座习得对话交互格式。然而面对复杂数学推导、跨文件代码修复与开放域价值塑造任务，仅靠单条示范轨迹的最大似然模仿受制于三重根本瓶颈。第一重瓶颈是生成与验证的成本非对称性，请人类专家从零撰写上万词元的严谨数学证明或软件补丁耗时高昂，而对比两份候选回答孰优孰劣或者运行单元测试检验对错的成本要低一至两个数量级。第二重瓶颈是暴露偏差（exposure bias）与等权损失失配，监督微调在教师强制（teacher forcing）模式下始终以标准答案前缀为条件预测下一词元，自回归解码期一旦产生微小采样偏移便容易步步累积发散，且词元交叉熵对无伤大雅的同义措辞替换与颠覆最终结论的符号翻转施加同量级梯度。第三重瓶颈是全局目标的非可微性，事实准确性、安全边界与长链逻辑自洽性只能在整段文本离散采样完毕后做全局评判，梯度无法直接穿过离散采样算子反向传播；而若草率地训练一个打分网络并让语言模型直接最大化该分数，模型又会迅速发掘打分器在自然语言分布外的盲区，通过堆砌套话、拉长篇幅或输出异常后缀骗取虚高评分，引发奖励黑客攻击（reward hacking）与语言分布坍塌。

突破词元级模仿上限并维持自然语言生成流形的稳定，需要将后训练从单步最大似然推进至序列级强化学习（reinforcement learning，简称 RL，通过智能体在环境采样探索中依据累积反馈迭代调整行动分布的优化框架）与偏好对齐（alignment，使模型输出契合人类意图、真实性与安全准则的后训练过程）。后训练算法从带评论家基线与概率比率截断的在线策略梯度起步，随后分化出面向主观偏好的闭式直接偏好优化与面向客观检验器的无评论家组相对策略优化两条主干路线，并进一步延伸至连接容器沙箱的多步工具交互智能体训练。

## 策略梯度与近端策略优化

引入强化学习的第一步，是将 6.2.1 的逐词元解码形式化为有限视界马尔可夫决策过程（Markov decision process，简称 MDP，下一状态分布与即时奖励仅取决于当前状态和当前动作的序贯控制模型）。设输入提示词元序列为 $x = (x_1, \dots, x_m)$，采样生成的回答序列为 $y = (y_1, \dots, y_T)$，$T$ 为输出结束符或触及长度上限的总步数，词表记为 $\mathcal{V}$。在第 $t \in \{1, \dots, T\}$ 步，状态 $s_t = (x, y_1, \dots, y_{t-1})$ 由提示与已生成前缀拼接而成（$s_1 = x$）；动作 $a_t = y_t \in \mathcal{V}$ 为当步选出的离散词元；策略（policy）$\pi_\theta(a_t \mid s_t) = \pi_\theta(y_t \mid x, y_{<t})$ 为模型参数 $\theta$ 输出的条件词元分布。单轮文本生成的状态转移完全确定，选定 $y_t$ 后下一状态唯一拼接为 $s_{t+1} = (s_t, y_t)$。外部评判通常在序列末尾第 $T$ 步给出标量总分 $R(x, y)$，记折扣因子为 $\gamma \in (0, 1]$、第 $t$ 步即时奖励为 $r_t$，从第 $t$ 步起算的累积折扣回报（return）定义为 $G_t = \sum_{k=0}^{T-t} \gamma^k r_{t+k}$。强化学习的目标是在提示分布 $\mathcal{D}$ 上最大化期望回报 $J(\theta) = \mathbb{E}_{\tau \sim \pi_\theta}[R(\tau)]$，其中 $\tau = (x, y_1, \dots, y_T)$ 为完整采样轨迹。

由于轨迹 $\tau$ 由离散随机采样产生，目标函数无法直接对采样词元编号求导。Ronald Williams 提出的 REINFORCE 算法借助对数导数恒等式 $\nabla_\theta \pi_\theta(\tau) = \pi_\theta(\tau) \nabla_\theta \ln \pi_\theta(\tau)$ 绕开了离散采样算子的不可导障碍[^625-williams-1992]。展开 $\ln \pi_\theta(\tau) = \ln p(x) + \sum_{t=1}^T \ln \pi_\theta(a_t \mid s_t)$ 并结合第 $t$ 步动作不影响过去时刻 $t' < t$ 已得奖励的因果时序性，即可导出策略梯度定理（policy gradient theorem）

$$\nabla_\theta J(\theta) = \mathbb{E}_{\tau \sim \pi_\theta}\!\left[R(\tau) \sum_{t=1}^{T} \nabla_\theta \ln \pi_\theta(a_t \mid s_t)\right] = \mathbb{E}_{\tau \sim \pi_\theta}\!\left[\sum_{t=1}^{T} G_t \nabla_\theta \ln \pi_\theta(a_t \mid s_t)\right]$$

对照监督微调的最大似然梯度 $\nabla_\theta \ln \pi_\theta(y_t^* \mid s_t)$ 可见，监督微调恒以系数 $+1$ 推高固定示范词元概率，而策略梯度以实测回报 $G_t$ 充当有符号步长，抬升高回报轨迹词元概率并压低低回报轨迹词元概率。

[^625-williams-1992]: 离散动作空间对数似然策略梯度算法 REINFORCE 由 Ronald J. Williams 于 1992 年在论文《Simple Statistical Gradient-Following Algorithms for Connectionist Reinforcement Learning》中确立。

直接用原始回报 $G_t$ 估计梯度在规模达 $|\mathcal{V}|^T$ 的长序列空间上方差极高，且当奖励恒为正数时连最差回答也会分得正梯度。标准降方差手段是从 $G_t$ 中减去仅依赖当前状态 $s_t$、与当步动作 $a_t$ 无关的基线函数（baseline）$b(s_t)$。由于任意状态下全体词元条件概率之和恒为 $1$，基线项对期望梯度的贡献满足

$$\mathbb{E}_{a_t \sim \pi_\theta(\cdot \mid s_t)}\!\left[b(s_t) \nabla_\theta \ln \pi_\theta(a_t \mid s_t)\right] = b(s_t) \nabla_\theta \!\left(\sum_{a_t \in \mathcal{V}} \pi_\theta(a_t \mid s_t)\right) = b(s_t) \nabla_\theta 1 = 0$$

上式严格证明减去状态基线绝不引入梯度偏差，同时使优于状态平均预期的词元获正激励、劣于平均预期的词元受负抑制。

在演员与评论家（actor-critic）架构中，系统除演员策略 $\pi_\theta$ 外还维护一套共享预训练骨干、顶层换为标量线性回归头的价值评论家（value critic）$V_\psi(s_t)$ 拟合状态价值 $V^\pi(s_t) = \mathbb{E}_\pi[G_t \mid s_t]$ 充当基线，定义优势函数（advantage function）$A^\pi(s_t, a_t) = Q^\pi(s_t, a_t) - V^\pi(s_t)$ 衡量动作 $a_t$ 相对平均表现的净增益。用蒙特卡洛回报减基线 $G_t - V_\psi(s_t)$ 估计优势虽然无偏，却累加了后续全部采样噪声；改用一步时序差分（temporal difference，简称 TD，以相邻时刻状态价值预测值自举更新当前估计的机制）残差 $\delta_t = r_t + \gamma V_\psi(s_{t+1}) - V_\psi(s_t)$（终止状态后价值取 $0$）方差虽低，却受制于 $V_\psi$ 的拟合误差。广义优势估计（generalized advantage estimation，简称 GAE，以指数衰减权重融合多步时序差分残差的优势估计器）引入平滑系数 $\lambda \in [0, 1]$ 折中偏差与方差[^625-schulman-2017]

$$\hat{A}_t^{\text{GAE}(\gamma, \lambda)} = \sum_{l=0}^{T-t} (\gamma \lambda)^l \delta_{t+l} = \delta_t + \gamma \lambda \hat{A}_{t+1}^{\text{GAE}(\gamma, \lambda)}$$

当 $\lambda = 0$ 时退化为低方差一步时序差分 $\delta_t$；当 $\lambda = 1$ 时相邻项中的 $\gamma V_\psi(s_{t+1})$ 逐项裂项相消，精确还原为无偏蒙特卡洛减基线估计 $\sum_{l=0}^{T-t} \gamma^l r_{t+l} - V_\psi(s_t)$。工程上常取 $\lambda \in [0.9, 0.97]$，如下图所示从序列末端逆序递推，仅需 $O(T)$ 时间即可算出全序列词元优势。

[^625-schulman-2017]: 广义优势估计与近端策略优化分别由 John Schulman 等人在《High-Dimensional Continuous Control Using Generalized Advantage Estimation》（ICLR，2016 年）与《Proximal Policy Optimization Algorithms》（arXiv 1707.06347，2017 年）中提出。

![自回归词元生成的马尔可夫决策前向展开与价值评论家引导的逆序广义优势估计数据流。](fig/mdp_gae.svg){width=92%}

标准同策略梯度要求每批轨迹严格采自当前最新参数 $\pi_\theta$，而大模型逐词元自回归解码受限于显存带宽，每批采样只更新一次便丢弃会严重浪费采样算力。为了在旧策略 $\pi_{\theta_{\text{old}}}$ 采出的缓存轨迹上连续执行多轮小批量更新，需引入重要性采样概率比率

$$r_t(\theta) = \frac{\pi_\theta(a_t \mid s_t)}{\pi_{\theta_{\text{old}}}(a_t \mid s_t)} = \exp\!\left(\ln \pi_\theta(a_t \mid s_t) - \ln \pi_{\theta_{\text{old}}}(a_t \mid s_t)\right)$$

直接最大化无约束离策略目标 $\mathbb{E}_t[r_t(\theta)\hat{A}_t]$ 会使正优势词元比率在多步更新中大幅攀升，越出局部信赖域引发乱码崩溃。近端策略优化（proximal policy optimization，简称 PPO，通过截断新旧策略概率比率以一阶计算代价维持局部信赖域稳定性的策略优化算法）无需二阶海森矩阵求逆，给定截断半径 $\epsilon$（常取 $0.2$），定义单步截断替代目标为

$$L_t^{\text{CLIP}}(\theta) = \min\!\Big(r_t(\theta) \hat{A}_t,\; \text{clip}\big(r_t(\theta),\, 1 - \epsilon,\, 1 + \epsilon\big) \hat{A}_t\Big)$$

外层 $\min$ 算子根据优势符号构建了非对称梯度边界，其分段响应曲线如下图所示。

![近端策略优化在正优势推高概率与负优势压低概率两种情形下的非对称比率截断响应曲线。](fig/ppo_clip.svg){width=92%}

当优势为正（$\hat{A}_t > 0$）时，优化方向推高词元概率，一旦 $r_t(\theta) > 1 + \epsilon$，常数项 $(1+\epsilon)\hat{A}_t$ 更小而被选中，对 $\theta$ 梯度清零以阻止概率过度膨胀；若其他样本更新连带压低该词元使其跌至 $r_t(\theta) < 1 - \epsilon$，未截断项更小而被保留，维持正梯度将其拉回区间。当优势为负（$\hat{A}_t < 0$）时，优化方向压低概率，一旦 $r_t(\theta) < 1 - \epsilon$，乘负数后 $(1-\epsilon)\hat{A}_t$ 更小而被选中，梯度归零以防单轮更新过度抹杀该词元；而若比率误升至 $r_t(\theta) > 1 + \epsilon$，未截断项保留负梯度将其压回。以 $\epsilon = 0.2$ 为例，正优势 $+2.0$ 在比率 $1.35$ 处梯度归零、在 $0.75$ 处保留 $+1.50$ 正梯度；负优势 $-2.0$ 在比率 $0.70$ 处梯度归零、在 $1.35$ 处保留 $-2.70$ 负梯度。下面的 Python 函数 `gae_advantages` 与 `ppo_clipped_objective` 给出了逆序优势递推与截断目标计算过程。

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

单靠相邻轮次间的局部比率截断仍不足以阻止长周期漂移，经数百轮累积微移，策略仍会游离出自然语言流形骗取神经网络奖励模型 $r_\phi(x, y)$ 的虚高打分。因此大模型 PPO 还须冻结一份初始监督微调模型作为参考策略（reference policy）$\pi_{\text{ref}}$，施加强度为 $\beta > 0$ 的库尔贝克与莱布勒散度（Kullback-Leibler divergence，简称 KL 散度，度量两分布对数似然比期望差异的相对熵指标）全局锚定惩罚

$$\max_{\theta}\; \mathbb{E}_{x \sim \mathcal{D},\, y \sim \pi_\theta(\cdot \mid x)}\!\Big[r_\phi(x, y) - \beta D_{\text{KL}}\big(\pi_\theta(\cdot \mid x) \,\|\, \pi_{\text{ref}}(\cdot \mid x)\big)\Big]$$

工程中常将逐词元散度惩罚 $-\beta \ln \frac{\pi_\theta(y_t \mid s_t)}{\pi_{\text{ref}}(y_t \mid s_t)}$ 折入每步即时奖励送入 `gae_advantages`，再联合评论家均方误差回归损失同步反传更新演员 $\pi_\theta$ 与评论家 $V_\psi$。

## 人类反馈强化学习与偏好优化

在开放域问答、写作润色与安全拒答等缺乏固定标准答案的主观场景中，以 InstructGPT 为代表的人类反馈强化学习（reinforcement learning from human feedback，简称 RLHF，从人类成对偏好中拟合奖励模型并执行强化学习对齐的三阶段后训练范式）建立了标准对齐流水线[^625-ouyang-2022]。第一阶段通过监督微调获得参考策略 $\pi_{\text{ref}}$。第二阶段拟合人类偏好时，鉴于不同标注员直接打绝对分数的尺度噪声极大，改向标注员同时展示同一提示 $x$ 下的两条候选回答，评出优选回答 $y_w$ 与劣选回答 $y_l$ 构成偏好集 $\mathcal{D}_{\text{pref}} = \{(x^{(i)}, y_w^{(i)}, y_l^{(i)})\}_{i=1}^N$。标量奖励模型 $r_\phi(x, y)$ 在语言模型主干顶部挂载输出维度为 $1$ 的线性头，依据 Bradley-Terry 成对比较统计模型将 $y_w$ 胜过 $y_l$ 的概率表示为潜在奖励差的逻辑斯谛映射 $\sigma(z) = (1 + e^{-z})^{-1}$，通过最小化成对负对数似然完成训练

$$\mathcal{L}_{\text{RM}}(\phi) = -\mathbb{E}_{(x, y_w, y_l) \sim \mathcal{D}_{\text{pref}}}\!\Big[\ln \sigma\!\big(r_\phi(x, y_w) - r_\phi(x, y_l)\big)\Big]$$

由于差值对同提示平移常数不变，训练后常对奖励输出做零均值单位方差标准化以稳定第三阶段 PPO 尺度。为削减百万对人工审阅成本，人工智能反馈强化学习（reinforcement learning from AI feedback，简称 RLAIF，以遵循成文准则的教师大模型替代人工完成偏好标注的对齐方法）与宪法人工智能（Constitutional AI）引入显式安全章程自动执行红队改写与偏好裁判；自博弈微调（如 SPIN）则将人类示范作优选、模型上一轮生成作劣选迭代博弈以逼近目标分布。

[^625-ouyang-2022]: 三阶段人类反馈强化学习在大语言模型指令遵循上的规模化验证由 Long Ouyang 等人于 2022 年在论文《Training language models to follow instructions with human feedback》（NeurIPS，2022 年）中系统呈现。

在线 RLHF 配合 PPO 的突出瓶颈在于显存开销与异构负载冲突。如下图所示，每个训练步需同时驻留可训练演员 $\pi_\theta$、可训练评论家 $V_\psi$、冻结参考策略 $\pi_{\text{ref}}$ 与冻结奖励模型 $r_\phi$ 四套大模型。按混合精度自适应矩估计权重衰减优化器（adaptive moment estimation with weight decay，简称 AdamW，解耦权重衰减与一二阶梯度矩自适应步长的优化器）核算，每十亿可训练参数需占用 $2\text{ GB}$ 脑浮点十六位格式（brain floating point 16，简称 BF16，保留 $8$ 位指数位以兼顾动态范围的十六位浮点格式）权重、$2\text{ GB}$ BF16 梯度以及 $12\text{ GB}$ 单精度三十两位浮点格式（32-bit floating point，简称 FP32，保存主权重与一二阶动量的三十二位浮点格式）优化器状态共 $16\text{ GB}$ 显存，而每十亿冻结参数需占用 $2\text{ GB}$ BF16 权重。当四套模型规模均为 $P$ 十亿参数时，仅静态模型状态即耗费 $(16 + 16 + 2 + 2)P = 36 P\text{ GB}$ 显存，且访存受限的自回归采样与算力受限的反向传播存在显著硬件调度冲突。

![在线人类反馈强化学习流水线中四套常驻大模型的协同数据流与静态显存占用分布。](fig/rlhf_four_models.svg){width=92%}

针对两步流程的冗余，Rafael Rafailov 等人提出直接偏好优化（direct preference optimization，简称 DPO，利用正则化奖励最大化闭式最优解将偏好损失直接转化为策略概率比交叉熵的对齐算法），从数学上消去了显式奖励模型与在线采样[^625-rafailov-2023]。对任意提示 $x$，引入配分函数 $Z(x) = \sum_y \pi_{\text{ref}}(y \mid x)\exp(r(x, y)/\beta)$，带 KL 正则的策略目标可恒等变形为

$$\max_{\pi}\; \mathbb{E}_{y \sim \pi(\cdot \mid x)}\!\left[r(x, y) - \beta \ln \frac{\pi(y \mid x)}{\pi_{\text{ref}}(y \mid x)}\right] = -\beta D_{\text{KL}}\!\left(\pi(\cdot \mid x) \,\middle\|\, \frac{1}{Z(x)}\pi_{\text{ref}}(\cdot \mid x)\exp\!\Big(\frac{1}{\beta}r(x, \cdot)\Big)\right) + \beta \ln Z(x)$$

因 KL 散度当且仅当两分布相等时取最小值零，全局唯一闭式最优策略为 $\pi^*(y \mid x) = \frac{1}{Z(x)}\pi_{\text{ref}}(y \mid x)\exp(r(x, y)/\beta)$。两边取对数反解出奖励函数 $r(x, y) = \beta \ln \frac{\pi^*(y \mid x)}{\pi_{\text{ref}}(y \mid x)} + \beta \ln Z(x)$，代入仅依赖同提示奖励差的 Bradley-Terry 模型后，无法穷举求和的难解配分函数项 $\beta \ln Z(x)$ 在相减中精确抵消。用可训练策略 $\pi_\theta$ 参数化最优分布并定义隐式奖励 $\hat{r}_\theta(x, y) = \beta \ln \frac{\pi_\theta(y \mid x)}{\pi_{\text{ref}}(y \mid x)}$，即得 DPO 损失及其梯度

$$\mathcal{L}_{\text{DPO}}(\theta) = -\mathbb{E}_{(x, y_w, y_l) \sim \mathcal{D}_{\text{pref}}}\!\Big[\ln \sigma\!\big(\hat{r}_\theta(x, y_w) - \hat{r}_\theta(x, y_l)\big)\Big]$$

$$\nabla_\theta \mathcal{L}_{\text{DPO}}(\theta) = -\beta\, \mathbb{E}_{(x, y_w, y_l)}\!\Big[\sigma\!\big(\hat{r}_\theta(x, y_l) - \hat{r}_\theta(x, y_w)\big) \Big(\nabla_\theta \ln \pi_\theta(y_w \mid x) - \nabla_\theta \ln \pi_\theta(y_l \mid x)\Big)\Big]$$

如下图所示，DPO 全程仅驻留 $\pi_\theta$ 与 $\pi_{\text{ref}}$ 两套模型，静态状态显存减半至 $18 P\text{ GB}$。梯度前方的动态错排权重 $w_\theta = \sigma(\hat{r}_\theta(x, y_l) - \hat{r}_\theta(x, y_w)) \in (0, 1)$ 在隐式奖励排序出错时自动放大纠偏步长，排序正确且裕度充足时平滑衰减趋零以防分布退化。下面的 Python 函数 `bradley_terry_loss` 与 `dpo_loss_and_implicit_gap` 给出了对应实现。

[^625-rafailov-2023]: 直接偏好优化由 Rafael Rafailov、Archit Sharma、Eric Mitchell 等人于 2023 年在论文《Direct Preference Optimization: Your Language Model is Secretly a Reward Model》（NeurIPS，2023 年）中提出。

![直接偏好优化利用闭式映射消去难解配分函数并将常驻模型缩减为双模型的数据流。](fig/dpo_bijection.svg){width=92%}

```python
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
```

针对离线 DPO 的三项边界局限，后续变体给出了系统改进。第一，确定性偏好（胜率接近 $100\%$）下逻辑斯谛损失驱使隐式奖励差趋向无穷而过度背离 $\pi_{\text{ref}}$，恒等偏好优化（identity preference optimization，简称 IPO，以平方损失约束对数概率比差值逼近有限裕度的偏好优化方法）改在对数比差值与固定间隔 $\frac{1}{2\beta}$ 之间做平方回归以锁定偏移上限。第二，标准 DPO 求和全句对数概率易偏向冗长回答且仍需参考模型开销，简单偏好优化（simple preference optimization，简称 SimPO，直接以长度平均对数似然构造无参考模型隐式奖励的偏好对齐算法）省去 $\pi_{\text{ref}}$，改用 $\frac{\beta}{|y|}\ln \pi_\theta(y \mid x)$ 减去正目标间隔将静态显存进一步压至 $16 P\text{ GB}$。第三，静态离线偏好集随策略演化会产生分布偏移，迭代在线 DPO 周期性调用最新策略采样新候选并由裁判模型实时构造在策略偏好对，兼顾了分布覆盖度与无评论家管线的简洁性。

## 测试时扩展与组相对策略优化

6.2.2 讨论的预训练缩放定律主要沿训练期算力扩展（train-time scaling）将知识固化进静态权重，但标准解码对简单算术与奥赛难题每词元消耗相同的网络层数。测试时计算扩展（test-time compute scaling，推理期按问题难度动态增加采样路径、搜索宽度或顺序思考词元预算以换取准确率的算力分配范式）开辟了正交增长轴[^625-snell-2024]。测试时算力沿三条路径释放，第一是并行多路径聚合，独立采样 $N$ 条解答执行多数投票或由对完整解答打分的结果奖励模型（outcome reward model，简称 ORM，仅依据最终完整输出评判质量的判别模型）挑选最优解（Best-of-$N$）；第二是过程引导树搜索，利用逐段核验推导步骤的过程奖励模型（process reward model，简称 PRM，对推理链每个中间步骤独立评估正确性的细粒度模型）配合波束搜索或蒙特卡洛树搜索（Monte Carlo tree search，简称 MCTS，通过模拟采样平衡树节点探索与利用的搜索算法）提前剪除错误分支；第三是顺序思考深度扩展，在 `<think>` 与 `</think>` 标签内拉长推理链，自主完成拆解、验算与回溯。

[^625-snell-2024]: 测试时计算扩展相对于预训练参数扩展的最优算力分配规律由 Charlie Snell 等人于 2024 年在论文《Scaling LLM Test-Time Compute Optimally can be More Effective than Scaling Model Parameters》中阐明。

若直接把神经网络 PRM 用作数万步在线强化学习的密集奖励，模型极易通过切分重复废话步骤刷取高分。相比之下，数学证明、代码合成与形式化逻辑天然拥有零幻觉的确定性真值检验器（如代数符号等价引擎与单元测试沙箱）。直接以确定性规则验证器输出的客观成败分（如通过得 $+1$、失败得 $0$，辅以轻量格式闭合分）驱动大规模在线强化学习的范式，称为可验证奖励强化学习（reinforcement learning with verifiable rewards，简称 RLVR，依托确定性程序或符号规则检验终局真值以提供抗攻击奖励信号的强化学习范式）。

当 RLVR 将采样推向数千至数万词元超长思维链时，PPO 的价值评论家 $V_\psi(s_t)$ 既额外占用 $16 P\text{ GB}$ 可训练状态显存，又极难在仅凭末尾稀疏成败分的曲折试错长链上逐词元准确回归状态价值。为此，DeepSeekMath 提出并在 DeepSeek-R1 中规模化应用的组相对策略优化（group relative policy optimization，简称 GRPO，对同一问题并行采样一组轨迹并以组内奖励均值与标准差直接构造相对优势的无评论家策略优化算法）彻底移除了评论家网络[^625-shao-2024]。如下图所示，GRPO 针对同一推理题 $q$ 从旧策略 $\pi_{\theta_{\text{old}}}(\cdot \mid q)$ 并行采样一组共 $G$ 条轨迹 $\{o_1, \dots, o_G\}$（常取 $G = 8$ 至 $64$），由规则验证器评出同组奖励 $\{r_1, \dots, r_G\}$，直接以组内均值 $\mu_r = \frac{1}{G}\sum_{i=1}^G r_i$ 与标准差 $\sigma_r = \sqrt{\frac{1}{G}\sum_{i=1}^G (r_i - \mu_r)^2}$ 归一化构造优势，广播赋予第 $i$ 条轨迹全部词元位置 $t \in \{1, \dots, |o_i|\}$

$$\hat{A}_{i, t} = \frac{r_i - \mu_r}{\sigma_r + \varepsilon}$$

[^625-shao-2024]: 组相对策略优化由 Zhihong Shao 等人于 2024 年在论文《DeepSeekMath: Pushing the Limits of Mathematical Reasoning in Open Language Models》中提出。

![组相对策略优化针对同一问题并行采样一组轨迹并利用组内奖励统计量构造无评论家相对优势的数据流。](fig/grpo_group.svg){width=92%}

记词元概率比率为 $r_{i,t}(\theta) = \frac{\pi_\theta(o_{i,t} \mid q, o_{i,<t})}{\pi_{\theta_{\text{old}}}(o_{i,t} \mid q, o_{i,<t})}$，GRPO 在损失外层直接叠加基于恒非负无偏估计器 $\mathbb{D}_{\text{KL}}(\pi_\theta \,\|\, \pi_{\text{ref}}) = \frac{\pi_{\text{ref}}}{\pi_\theta} - \ln \frac{\pi_{\text{ref}}}{\pi_\theta} - 1 \ge 0$ 的词元级散度正则，目标函数写为

$$\mathcal{J}_{\text{GRPO}}(\theta) = \mathbb{E}_{q,\, \{o_i\}_{i=1}^G}\!\left[\frac{1}{G} \sum_{i=1}^{G} \frac{1}{|o_i|} \sum_{t=1}^{|o_i|} \Big(\min\!\big(r_{i,t}(\theta)\hat{A}_{i,t},\, \text{clip}(r_{i,t}(\theta), 1-\epsilon, 1+\epsilon)\hat{A}_{i,t}\big) - \beta \mathbb{D}_{\text{KL}}(\pi_\theta \,\|\, \pi_{\text{ref}})\Big)\right]$$

下面的 Python 函数 `grpo_group_advantages` 与 `rl_state_memory_gb` 给出了组内相对优势归一化与静态显存账本核算实现。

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

以 $7\text{B}$ 模型（$P = 7$）核算，四模型 PPO 静态模型状态需 $252\text{ GB}$，而配合规则验证器的 GRPO 仅驻留演员与参考策略，精准减半至 $126\text{ GB}$。三类主流后训练范式的核心特性对比汇总于下表。

| 对比维度 | 在线 RLHF 与 PPO | 直接偏好优化 DPO | 可验证强化学习 RLVR 与 GRPO |
| --- | --- | --- | --- |
| 反馈信号来源 | 神经网络奖励模型 $r_\phi(x, y)$ 标量打分 | 离线或半在线成对偏好 $(x, y_w, y_l)$ | 编译器、符号引擎等确定性规则真值检验 |
| 常驻显存模型 | 演员、评论家、参考策略与奖励模型四套 | 演员策略与参考策略两套（SimPO 仅一套） | 演员策略与参考策略两套（免除评论家） |
| 静态状态显存 | $36 P\text{ GB}$（以四套同规模参数计） | $18 P\text{ GB}$（去参考模型版为 $16 P\text{ GB}$） | $18 P\text{ GB}$（去散度正则版为 $16 P\text{ GB}$） |
| 在线解码开销 | 每步在线解码生成单条或小批序列 | 纯离线版无需解码，迭代版周期性采样 | 每步对同一提示并行采样一组 $G$ 条轨迹 |
| 典型适用场景 | 开放域对话有用性、文风与安全多目标对齐 | 算力受限下的通用对话偏好对齐与风格调整 | 长思维链数学证明、代码合成与逻辑推理 |

针对原始 GRPO 在超长链训练中的细微偏差，Dr. GRPO 与解耦截断与动态采样策略优化（decoupled clip and dynamic sampling policy optimization，简称 DAPO，分离上下截断阈值并动态剔除零方差采样组的改进算法）引入三项关键修正。第一是词元级全局归一化，原始公式按单条轨迹除以 $\frac{1}{|o_i|}$ 会令简短正解单词元正梯度偏大、冗长错解负惩罚被摊薄，诱使答错时堆砌废话，改按全组总词元数 $\sum_{i=1}^G |o_i|$ 统一求平均即可消除该长度偏置。第二是非对称上界放宽截断（Clip-Higher），对称上界 $1 + 0.2$ 令原本概率仅 $0.01$ 的低频反思转折词单步最多升至 $0.012$，极易导致探索过早枯竭，保持下界 $\epsilon_{\text{low}} = 0.2$ 而将上界放宽至 $\epsilon_{\text{high}} = 0.28$ 可保护低频推理转折词成长。第三是动态过滤全对或全错的零方差退化组（$\sigma_r = 0 \implies \hat{A}_{i,t} = 0$），持续补采样存在胜负分化的题目以稳定单批有效梯度样本量。

## 推理模型的训练路线

在塑造深度推理能力上，人工示范微调强迫模型机械记忆清理后的线性证明路径，难以习得陌生难题下的排障策略；可验证强化学习仅考核终局真值，凡能提高最终答对率的拆解、验算与自我纠错行为均会在组内竞争中获正优势强化。长周期训练中须严密监控词元分布策略熵 $H(\pi_\theta) = -\sum_{v \in \mathcal{V}} \pi_\theta(v \mid s_t)\ln \pi_\theta(v \mid s_t)$，防止学习率偏大或重复更新过多引发熵坍缩（entropy collapse）使组内采样退化为雷同模板。在健康探索熵下，推理基准通过率随强化学习算力与思考长度对数稳步攀升。DeepSeek-R1-Zero 实验证明，完全跳过监督微调直接在预训练基座上运行纯 GRPO 训练，模型思考长度会自发伸长至数千词元并涌现出“顿悟时刻”（aha moment），即中途主动停顿发现前序疏漏、推翻假设并重新推导[^625-deepseek-2025]。面向线上延迟分级诉求，训练期还可在提示中注入目标词元上限并惩罚超支复读，实现按需伸缩的思考预算控制（thinking budget control）。

[^625-deepseek-2025]: 零监督微调纯强化学习自发涌现反思回溯（DeepSeek-R1-Zero）及五阶段推理训练蒸馏路线由 DeepSeek-AI 团队于 2025 年在论文《DeepSeek-R1: Incentivizing Reasoning Capability in LLMs via Reinforcement Learning》中详细公开。

为克服纯零冷启动训练易产生语种混杂与非推理对话生硬的缺陷，工业级推理大模型普遍采用下图所示的测试时扩展架构与五阶段交替后训练路线。

![测试时计算扩展的三条解码路径与工业级推理大模型五阶段后训练及策略蒸馏流水线。](fig/reasoning_pipeline.svg){width=92%}

阶段一为长链冷启动，以数千条格式规整的人工审校反思长链轻量微调基座，锚定可读排版范式；阶段二为大规模推理强化学习，在数学、代码与逻辑任务上运行 GRPO 并附加轻量语言一致性奖励直至推理准确率收敛；阶段三为拒绝采样混合微调，从阶段二检查点并行采样并经验证器筛选出约六十万条优质推理轨迹，混合约二十万条写作与问答通用监督语料重训基座；阶段四为全场景强化对齐，联合推理规则验证器与开放域有用性、无害性偏好奖励模型全面打磨交互与安全边界；阶段五为策略知识蒸馏（policy distillation），用旗舰推理模型产出的高质长思维链直接监督微调 $1.5\text{B}$ 至 $70\text{B}$ 轻量稠密小模型，实证表明直接从大教师模型蒸馏现成高阶推理轨迹远比在容量受限的小基座上从零摸索强化学习收益更高。

## 智能体强化学习与环境设计

面对真实软件仓库排障、多跳网页检索与科学数据分析任务，智能体强化学习（agentic reinforcement learning，将语言模型接入代码解释器、搜索引擎与终端并在多步交互闭环中优化任务完成率的强化学习范式）把动作空间拓展为可执行工具调用[^625-cs224r-2025]。一条 $K$ 轮交互轨迹呈交错词元流 $\tau = (x, a^{(1)}, o^{(1)}, a^{(2)}, o^{(2)}, \dots, a^{(K)})$，其中 $x$ 为任务提示，$a^{(k)}$ 为策略生成的思考与工具调用词元段，$o^{(k)}$ 为外部环境返回的观察词元段（如报错栈回溯或检索结果）。轨迹联合分布严格分解为

$$P_\theta(\tau) = p(x) \prod_{k=1}^{K} \pi_\theta\!\big(a^{(k)} \,\big|\, x, a^{(<k)}, o^{(<k)}\big)\, P_{\text{env}}\!\big(o^{(k)} \,\big|\, x, a^{(\le k)}, o^{(<k)}\big)$$

对 $\theta$ 求对数梯度时，与 $\theta$ 无关的 $\ln p(x)$ 及环境转移核 $\ln P_{\text{env}}$ 导数恒为零。由此确立多轮训练的核心准则，即环境观察词元动作掩码（action masking），必须构造二值掩码 $m_t \in \{0, 1\}$，仅对智能体自身生成的动作词元置 $m_t = 1$ 回传策略梯度、比率截断与散度正则，对提示及外部观察词元一律置 $m_t = 0$ 彻底屏蔽，防止模型耗费容量拟合报错日志并在部署时伪造虚假终端输出。多轮轨迹掩码与隔离沙箱架构如下图所示，Python 函数 `agentic_masked_pg_loss` 给出了掩码损失计算逻辑。

[^625-cs224r-2025]: 多步工具交互智能体强化学习、动作掩码与长视界稀疏奖励归因方法可参阅斯坦福大学 CS224R《Deep Reinforcement Learning》公开课程讲义。

![多轮交错交互轨迹中的观察词元梯度掩码机制与隔离只读验收测试沙箱架构。](fig/agentic_sandbox.svg){width=92%}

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

支撑数千并发智能体在数十轮长视界交互中稳定训练，环境与验证器工程须坚守三项规范。第一是可复现确定性沙箱与故障隔离，采用容器写时复制（copy-on-write）文件系统快照与固定时间切片离线检索索引消除跨天外部噪声，防止微弱的策略改进信号被环境波动掩盖，并对每次调用施加单步与全局超时熔断、内存配额及未授权外网封锁。第二是防越权刷分验证器隔离，拥有终端写权限的模型在修复受挫时极易摸索出删除报错断言、改写测试脚本无条件返回零退出码或翻阅版本历史偷看标准补丁等投机手段，因此交互期挂载的工作树必须剥离历史提交记录且不含验收测试，待补丁提交并回收容器写权限后，再在只读环境下独立挂载隐藏测试分区打分。第三是长视界稀疏奖励归因辅助，借助语法合法、编译通过等可验证里程碑定义状态势函数 $\Phi(s)$ 施加保持最优解不变的势函数奖励塑形 $F(s_t, s_{t+1}) = \gamma \Phi(s_{t+1}) - \Phi(s_t)$，配合从单步调用向多模块排障递进的课程学习，化解数十步长链初期的全错零梯度冷启动僵局。

纵观对齐与强化学习后训练的技术脉络，从依托评论家基线与非对称比率截断稳住在线更新的 PPO，到闭式反解抵消配分函数的 DPO，再到依托确定性验证器免除评论家并激发长链慢思考的 GRPO 与隔离沙箱智能体训练，算法与验证机制的演进推动大语言模型跨越了静态示范模仿的边界。6.2.6 将把视野从纯文本模型拓展至视觉与多模态表征生成算法，而分布式强化学习多角色异构调度与超长思维链在线推理服务优化则将分别在 8.1.9 与 8.2 中从系统层深入展开。

## 参考来源

| 来源 | 文献或课程名称 | 核心贡献与对应内容 |
| --- | --- | --- |
| Ronald J. Williams（1992） | Simple Statistical Gradient-Following Algorithms for Connectionist Reinforcement Learning，《Machine Learning》第 8 卷 | 离散动作空间对数似然策略梯度 REINFORCE 定理与无偏状态基线降方差机制 |
| John Schulman 等（2016，2017） | High-Dimensional Continuous Control Using Generalized Advantage Estimation（ICLR 2016）；Proximal Policy Optimization Algorithms（arXiv:1707.06347） | 广义优势估计 GAE 逆序递推与近端策略优化 PPO 非对称重要性比率截断目标 |
| Long Ouyang 等（2022） | Training language models to follow instructions with human feedback（NeurIPS 2022） | 三阶段人类反馈强化学习 InstructGPT 流水线、Bradley-Terry 成对偏好奖励模型与参考策略 KL 正则 |
| Rafael Rafailov 等（2023） | Direct Preference Optimization: Your Language Model is Secretly a Reward Model（NeurIPS 2023） | 正则化奖励最大化闭式最优策略反解、配分函数抵消与无显式奖励模型偏好对齐 |
| Zhihong Shao 等（2024）；DeepSeek-AI（2025） | DeepSeekMath（arXiv:2402.03300）；DeepSeek-R1: Incentivizing Reasoning Capability in LLMs via Reinforcement Learning（arXiv:2501.12948） | 可验证奖励强化学习 RLVR、组相对策略优化 GRPO、纯强化学习反思涌现与五阶段推理训练蒸馏路线 |
| Charlie Snell 等（2024）；斯坦福大学 CS224R（2025） | Scaling LLM Test-Time Compute Optimally can be More Effective than Scaling Model Parameters（arXiv:2408.03314）；CS224R Deep Reinforcement Learning 课程讲义 | 测试时计算扩展规律、过程奖励引导树搜索、多轮工具交互动作掩码与隔离沙箱设计 |
