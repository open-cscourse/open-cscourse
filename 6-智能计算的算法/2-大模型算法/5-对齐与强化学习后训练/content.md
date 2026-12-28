# 对齐与强化学习后训练

在 6.2.4 中，我们分析了监督微调（supervised fine-tuning，简称 SFT）与低秩自适应等参数高效微调技术如何利用人工指令示范对引导预训练基座习得对话遵循格式。尽管监督微调开销可控且训练稳定，仅靠词元级交叉熵的模仿学习依然受制于三项根本局限。第一项局限是示范天花板与标注瓶颈，请人类专家从零手写上万字严谨的数学证明或跨文件代码补丁成本极高，而比较两份候选回答孰优孰劣或用单元测试检验对错则高效得多。第二项局限是暴露偏差（exposure bias）与等权惩罚失配，监督微调在教师强制（teacher forcing）下始终以标准前缀为条件预测下一词元，推理自回归解码一旦出现微小偏移便易累积发散，且词元交叉熵对无伤大雅的措辞替换与颠覆结论的符号错误施加同量级梯度。第三项局限是序列级非可微目标难以直接反传，人类看重的有用性（helpfulness）、无害性（harmlessness）与诚实性（honesty）以及代码可执行率、定理真值等指标，均只能在整段序列生成完毕后做全局评判，无法直接对离散词元采样求导。

为了突破词元级模仿上限，现代大语言模型普遍在监督微调后引入对齐（alignment）与强化学习后训练（reinforcement learning post-training）阶段，让模型主动采样探索完整响应并依据序列级反馈调整生成分布。为保持术语严谨一致，本小节下文提及“词元”时指分词器输出的离散符号单元，提及“策略”（policy）时指大语言模型参数 $\theta$ 决定的条件词元分布 $\pi_\theta$，提及“轨迹”（trajectory）时指针对提示采样生成的完整序列或多轮交互记录，提及“加速器”时指执行前向采样与反向传播的图形处理器（GPU）或人工智能加速芯片，提及“主机”时则专指运行验证脚本与环境沙箱的中央处理器（CPU）主机。本小节沿“序列决策—偏好对齐—深度推理—外部交互”四步脉络推进，整体逻辑结构如下图所示。

![本小节的逻辑结构导图。从监督微调词元级模仿学习的固有局限出发，依次建立自回归策略梯度与近端策略优化框架，剖析人类反馈强化学习与直接偏好优化谱系，推导可验证奖励驱动的组相对策略优化与推理模型扩展路线，并延伸至多步工具交互智能体强化学习与环境沙箱设计。](fig/roadmap.svg){width=94%}

全节第一部分将把自回归文本生成形式化为序列马尔可夫决策过程，推导对数似然策略梯度定理，证明状态基线的无偏降方差性质与广义优势估计的偏差方差权衡机理，并剖析近端策略优化如何联合重要性采样比率截断与参考策略散度惩罚阻止策略崩塌与投机刷分。

第二部分将聚焦开放域人类价值观与主观偏好对齐，阐述三阶段人类反馈强化学习流水线与基于成对比较的标量奖励模型目标，核算在线驻留四套大模型权重的显存开销，随后利用带散度约束奖励最大化的最优策略闭式解推导出绕过显式奖励模型的直接偏好优化损失，并对比离线与迭代在线偏好学习的分布偏移边界。

第三部分将转向具备确定性真值检验器的可验证奖励强化学习与深度推理模型，详解组相对策略优化如何对同一提示并行采样一组轨迹并以组内奖励均值与标准差直接构造优势，彻底省去同规模评论家网络，同时串联测试时计算扩展、过程奖励模型以及冷启动、纯强化学习反思涌现、拒绝采样与策略蒸馏构成的多阶段推理训练路线。

第四部分将把单轮强化学习拓展至多步工具交互智能体强化学习与环境设计，阐明交错轨迹中屏蔽环境观察词元梯度的动作掩码准则，分析长视界稀疏奖励归因、势函数奖励塑形与课程学习，并归纳可复现确定性沙箱、超时熔断与防越权篡改验证器的工程规范。

读完本小节，读者应当能够将自回归生成映射为马尔可夫决策过程，推导带基线策略梯度、广义优势估计及近端策略优化在正负优势下的非对称截断边界；能够写出成对偏好奖励模型目标，从最优策略闭式解导出直接偏好优化损失并解释隐式奖励梯度权重；能够阐述组相对策略优化省去评论家的机理、核算静态显存节省账本，并梳理测试时扩展与推理模型多阶段训练蒸馏路线；能够实现多轮智能体交互中的环境观察词元掩码，并归纳防刷分验证器与确定性沙箱的设计原则（正文末尾附有简明参考解答，供学完对照自检）。

## 自回归生成的马尔可夫决策建模与策略梯度

将强化学习（reinforcement learning，简称 RL）引入大模型的第一步，是把 6.2.1 建立的自回归解码映射为有限视界马尔可夫决策过程（Markov decision process，简称 MDP）。设输入提示（prompt）词元序列为 $x = (x_1, \dots, x_m)$，生成的回答序列为 $y = (y_1, \dots, y_T)$，$T$ 为输出结束符或达长度上限的总步数，词表记为 $\mathcal{V}$。在第 $t \in \{1, \dots, T\}$ 步，状态 $s_t = (x, y_1, \dots, y_{t-1})$ 由提示与已生成前缀拼接而成（$s_1 = x$）；动作 $a_t = y_t \in \mathcal{V}$ 是当前步选出的词元；策略 $\pi_\theta(a_t \mid s_t) = \pi_\theta(y_t \mid x, y_{<t})$ 为模型经 Softmax 输出的下一词元条件分布。单轮文本生成的状态转移完全确定，选定 $y_t$ 后下一状态唯一拼接为 $s_{t+1} = (s_t, y_t)$。外部奖励通常在序列末尾第 $T$ 步给出全局标量分 $R(x, y)$，记折扣因子为 $\gamma \in (0, 1]$、单步奖励为 $r_t$，从第 $t$ 步起算的累积折扣回报（return）定义为 $G_t = \sum_{k=0}^{T-t} \gamma^k r_{t+k}$。强化学习的目标是在提示分布 $\mathcal{D}$ 上最大化期望总回报 $J(\theta) = \mathbb{E}_{\tau \sim \pi_\theta}[R(\tau)]$。

由于轨迹 $\tau = (x, y_1, \dots, y_T)$ 由离散采样词元构成，梯度无法直接穿过采样算子。Ronald Williams 提出的 REINFORCE 算法借助对数导数恒等式 $\nabla_\theta \pi_\theta(\tau) = \pi_\theta(\tau) \nabla_\theta \ln \pi_\theta(\tau)$ 化解了离散不可导障碍[^reinforce-1992]。展开 $\ln \pi_\theta(\tau) = \ln p(x) + \sum_{t=1}^T \ln \pi_\theta(a_t \mid s_t)$ 并利用“第 $t$ 步动作不影响过去时刻 $t' < t$ 已得奖励”的因果时序性，即可导出策略梯度定理（policy gradient theorem）

$$\nabla_\theta J(\theta) = \mathbb{E}_{\tau \sim \pi_\theta}\!\left[R(\tau) \sum_{t=1}^{T} \nabla_\theta \ln \pi_\theta(a_t \mid s_t)\right] = \mathbb{E}_{\tau \sim \pi_\theta}\!\left[\sum_{t=1}^{T} G_t \nabla_\theta \ln \pi_\theta(a_t \mid s_t)\right]$$

对比监督微调的最大似然梯度 $\nabla_\theta \ln \pi_\theta(y_t^* \mid s_t)$ 可见，监督微调恒以权重 $+1$ 推高固定标签概率，而策略梯度则以实测回报 $G_t$ 为有符号步长，抬升高回报轨迹词元概率并压低低回报轨迹词元概率。

[^reinforce-1992]: 经典对数似然策略梯度算法 REINFORCE 由 Ronald J. Williams 于 1992 年在论文《Simple Statistical Gradient-Following Algorithms for Connectionist Reinforcement Learning》中确立，奠定了离散动作空间强化学习策略梯度优化的理论根基。

直接用原始回报 $G_t$ 估计梯度在大词表长序列空间 $|\mathcal{V}|^T$ 上方差极高，且当所有回答得分皆为正数时连最差回答也会被盲目抬升概率。标准降方差手段是从 $G_t$ 中减去仅依赖状态 $s_t$、与当前动作 $a_t$ 无关的基线函数（baseline）$b(s_t)$。由于任意状态下全体动作概率之和恒为 $1$，基线项对期望梯度的贡献满足

$$\mathbb{E}_{a_t \sim \pi_\theta(\cdot \mid s_t)}\!\left[b(s_t) \nabla_\theta \ln \pi_\theta(a_t \mid s_t)\right] = b(s_t) \nabla_\theta \!\left(\sum_{a_t \in \mathcal{V}} \pi_\theta(a_t \mid s_t)\right) = b(s_t) \nabla_\theta 1 = 0$$

这严格证明减去状态基线绝不引入梯度偏差，同时使优于状态平均预期的动作获正激励、劣于平均的动作受负抑制。

在演员—评论家（actor-critic）架构中，系统引入与策略同骨干、顶部换为标量线性回归头的价值评论家（value critic）$V_\psi(s_t)$ 拟合状态价值 $V^\pi(s_t) = \mathbb{E}_\pi[G_t \mid s_t]$ 充当基线，定义优势函数（advantage function）$A^\pi(s_t, a_t) = Q^\pi(s_t, a_t) - V^\pi(s_t)$。估计优势时若用蒙特卡洛实际回报减基线 $G_t - V_\psi(s_t)$，累加了后续全部采样随机性，无偏但方差极大；若用一步时序差分（temporal difference，简称 TD）残差 $\delta_t = r_t + \gamma V_\psi(s_{t+1}) - V_\psi(s_t)$（末态后价值取 $0$），方差极低但受制于 $V_\psi$ 的拟合偏差。广义优势估计（generalized advantage estimation，简称 GAE）引入衰减系数 $\lambda \in [0, 1]$ 对多步时序差分残差做指数加权[^ppo-gae]

$$\hat{A}_t^{\text{GAE}(\gamma, \lambda)} = \sum_{l=0}^{T-t} (\gamma \lambda)^l \delta_{t+l} = \delta_t + \gamma \lambda \hat{A}_{t+1}^{\text{GAE}(\gamma, \lambda)}$$

当 $\lambda = 0$ 时上式退化为低方差一步时序差分 $\delta_t$；当 $\lambda = 1$ 时相邻项中的 $\gamma V_\psi(s_{t+1})$ 裂项相消，精确还原为无偏蒙特卡洛减基线估计 $\sum_{l=0}^{T-t} \gamma^l r_{t+l} - V_\psi(s_t)$。工程上常取 $\lambda \in [0.9, 0.97]$，从序列末尾逆序一步步递推即可在 $O(T)$ 时间内算出全序列词元优势。

[^ppo-gae]: 广义优势估计与近端策略优化分别由 John Schulman 等人在《High-Dimensional Continuous Control Using Generalized Advantage Estimation》（ICLR，2016 年）与《Proximal Policy Optimization Algorithms》（arXiv 1707.06347，2017 年）中提出，成为大模型在线强化学习的经典优化底座。

## 近端策略优化与参考策略散度约束

在线策略梯度要求轨迹严格采自当前策略 $\pi_\theta$，而大模型自回归解码生成一批长轨迹耗时高昂，每批数据只做一次梯度更新就丢弃会严重浪费采样算力。为了在旧策略 $\pi_{\theta_{\text{old}}}$ 采出的缓存轨迹上连续执行多轮小批量更新，需引入重要性采样概率比率

$$r_t(\theta) = \frac{\pi_\theta(a_t \mid s_t)}{\pi_{\theta_{\text{old}}}(a_t \mid s_t)} = \exp\!\left(\ln \pi_\theta(a_t \mid s_t) - \ln \pi_{\theta_{\text{old}}}(a_t \mid s_t)\right)$$

直接最大化无约束离策略目标 $\mathbb{E}_t[r_t(\theta)\hat{A}_t]$ 会使偶然获正优势的词元比率在多步更新中飙升数十倍，导致参数越出信赖域而陷入乱码崩溃。近端策略优化（proximal policy optimization，简称 PPO）无需二阶海森矩阵求逆，仅靠一阶截断替代目标（clipped surrogate objective）便建立起稳健的软信赖域约束。给定截断半径 $\epsilon$（常取 $0.2$），单步目标为

$$L_t^{\text{CLIP}}(\theta) = \min\!\Big(r_t(\theta) \hat{A}_t,\; \text{clip}\big(r_t(\theta),\, 1 - \epsilon,\, 1 + \epsilon\big) \hat{A}_t\Big)$$

外层 $\min$ 算子根据优势符号营造了精妙的非对称梯度阻断。当优势为正（$\hat{A}_t > 0$）时，优化方向推高词元概率，一旦 $r_t(\theta) > 1 + \epsilon$，常数项 $(1+\epsilon)\hat{A}_t$ 更小而被 $\min$ 选中，对 $\theta$ 梯度清零以刹住概率过度膨胀；反之若其他样本更新误伤该词元使其跌至 $r_t(\theta) < 1 - \epsilon$，未截断项 $r_t(\theta)\hat{A}_t$ 更小而被保留，维持正梯度将其拉回区间。当优势为负（$\hat{A}_t < 0$）时，优化方向压低概率，一旦 $r_t(\theta) < 1 - \epsilon$，乘负数后 $(1-\epsilon)\hat{A}_t$ 更小而被选中，梯度归零以防单轮更新将该词元彻底打入死区；而若比率误升至 $r_t(\theta) > 1 + \epsilon$，未截断项保留负梯度将其压回。下面给出纯 Python 标准库编写的逆序 GAE 与 PPO 截断目标教学示意代码（完整实现与测试见配套仓库 `code/alignment_rl.py` 与 `code/test.py`）。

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

配套测试 `code/test.py` 验证了上述非对称边界，在 $\epsilon = 0.2$ 下，正优势 $+2.0$ 于比率 $1.35$ 处梯度归零、于 $0.75$ 处保留 `+1.50` 拉回正梯度；负优势 $-2.0$ 于比率 $0.70$ 处梯度归零、于 $1.35$ 处保留 `-2.70` 压制负梯度。

单靠相邻轮次间的局部比率截断仍不足以抵御神经网络奖励模型 $r_\phi(x, y)$ 的拟合漏洞。经数百轮累积微移，策略仍会漂移至自然语言流形之外，通过堆砌套话、强拉篇幅或特定高频后缀骗取虚高分数，即发生奖励黑客攻击（reward hacking）。因此大模型 PPO 还须冻结一份初始监督微调模型作为参考策略（reference policy）$\pi_{\text{ref}}$，施加强度为 $\beta > 0$ 的库尔贝克—莱布勒散度（Kullback-Leibler divergence，简称 KL 散度）全局锚定惩罚

$$\max_{\theta}\; \mathbb{E}_{x \sim \mathcal{D},\, y \sim \pi_\theta(\cdot \mid x)}\!\Big[r_\phi(x, y) - \beta D_{\text{KL}}\big(\pi_\theta(\cdot \mid x) \,\|\, \pi_{\text{ref}}(\cdot \mid x)\big)\Big]$$

工程中常将词元级惩罚 $-\beta \ln \frac{\pi_\theta(y_t \mid s_t)}{\pi_{\text{ref}}(y_t \mid s_t)}$ 折入每步即时奖励送入 GAE，再连同评论家均方误差回归损失同步反传更新演员 $\pi_\theta$ 与评论家 $V_\psi$。

## 人类反馈强化学习流水线与奖励模型

在开放域问答、写作润色与安全拒答等主观场景中，以 InstructGPT 为代表的人类反馈强化学习（reinforcement learning from human feedback，简称 RLHF）确立了“监督微调奠基—成对偏好拟合奖励模型—近端策略优化对齐”三阶段流水线[^instructgpt-2022]。由于不同标注员直接打绝对分数的尺度噪声极大，第二阶段改向标注员同时展示同一提示 $x$ 下的两条候选回答，评出优选回答 $y_w$ 与劣选回答 $y_l$ 构成偏好集 $\mathcal{D}_{\text{pref}} = \{(x^{(i)}, y_w^{(i)}, y_l^{(i)})\}_{i=1}^N$。标量奖励模型 $r_\phi(x, y)$（在语言模型主干顶部换上输出维度为 $1$ 的线性头）基于 Bradley-Terry 成对比较概率模型，将 $y_w$ 胜过 $y_l$ 的概率建模为潜在奖励差的 Sigmoid 映射 $\sigma(z) = (1 + e^{-z})^{-1}$，通过最小化负对数似然训练

$$\mathcal{L}_{\text{RM}}(\phi) = -\mathbb{E}_{(x, y_w, y_l) \sim \mathcal{D}_{\text{pref}}}\!\Big[\ln \sigma\!\big(r_\phi(x, y_w) - r_\phi(x, y_l)\big)\Big]$$

由于差值对同提示平移常数不变，训练后常对奖励输出做零均值单位方差标准化以稳定后续强化学习尺度。为了削减百万对人工审阅成本，人工智能反馈强化学习（reinforcement learning from AI feedback，简称 RLAIF）与宪法人工智能（Constitutional AI）引入高性能教师大模型配合显式成文安全准则，自动执行红队改写与成对偏好裁判；自博弈微调（如 SPIN）则将人类示范作优选、模型自身旧策略生成作劣选迭代博弈，持续逼近目标分布。

[^instructgpt-2022]: 三阶段人类反馈强化学习在大语言模型指令遵循上的规模化验证由 Long Ouyang 等人于 2022 年在 InstructGPT 论文《Training language models to follow instructions with human feedback》（NeurIPS，2022 年）中系统呈现。

在线 RLHF + PPO 的突出瓶颈在于严峻的系统显存与调度开销。如下图所示，同一训练步内需常驻可训练演员 $\pi_\theta$、可训练评论家 $V_\psi$、冻结参考策略 $\pi_{\text{ref}}$ 与冻结奖励模型 $r_\phi$ 四套大模型。按混合精度 AdamW 核算（每十亿可训练参数占 `2 GB` BF16 权重、`2 GB` 梯度与 `12 GB` FP32 主权重及动量共 `16 GB`，每十亿冻结参数占 `2 GB` 权重），四套规模均为 $P$ 十亿参数时，仅静态模型状态即耗费 $(16+16+2+2)P = 36 P\text{ GB}$ 显存，且访存受限的自回归采样与算力受限的反向训练存在剧烈硬件负载冲突（多角色共置分片与异步采样训练系统架构留待 8.1.9 展开）。

![经典人类反馈强化学习四模型在线 PPO 循环与直接偏好优化 DPO 双模型闭式架构对照。路线甲在显存中同步维护演员、评论家、参考策略与奖励模型四套权重并交替执行在线采样与多轮截断更新；路线乙利用最优策略与奖励函数的解析双射将偏好损失直接转化为策略对数概率比上的二元交叉熵。](fig/rlhf_vs_dpo.svg){width=94%}

## 直接偏好优化与在线离线偏好学习谱系

既然 RLHF 先从偏好对拟合奖励 $r(x, y)$ 再求解带 KL 正则的奖励最大化问题，Rafael Rafailov 等人提出的直接偏好优化（direct preference optimization，简称 DPO）利用该约束变分问题的闭式解析解建立了奖励与最优策略的直接映射，彻底绕开了显式奖励模型与在线采样[^dpo-2023]。对任意提示 $x$，引入配分函数 $Z(x) = \sum_y \pi_{\text{ref}}(y \mid x)\exp(r(x, y)/\beta)$，可将正则化目标改写为

$$\max_{\pi}\; \mathbb{E}_{y \sim \pi(\cdot \mid x)}\!\left[r(x, y) - \beta \ln \frac{\pi(y \mid x)}{\pi_{\text{ref}}(y \mid x)}\right] = -\beta D_{\text{KL}}\!\left(\pi(\cdot \mid x) \,\middle\|\, \frac{1}{Z(x)}\pi_{\text{ref}}(\cdot \mid x)\exp\!\Big(\frac{1}{\beta}r(x, \cdot)\Big)\right) + \beta \ln Z(x)$$

因 KL 散度当且仅当两分布相等时取最小值零，全局唯一最优策略闭式解为 $\pi^*(y \mid x) = \frac{1}{Z(x)}\pi_{\text{ref}}(y \mid x)\exp(r(x, y)/\beta)$。两边取对数反解出奖励函数 $r(x, y) = \beta \ln \frac{\pi^*(y \mid x)}{\pi_{\text{ref}}(y \mid x)} + \beta \ln Z(x)$，代入仅依赖同提示奖励差的 Bradley-Terry 模型后，无法穷举求和的难解配分函数项 $\beta \ln Z(x)$ 在相减中精确抵消！以策略网络 $\pi_\theta$ 参数化最优策略并定义隐式奖励 $\hat{r}_\theta(x, y) = \beta \ln \frac{\pi_\theta(y \mid x)}{\pi_{\text{ref}}(y \mid x)}$，即得 DPO 损失函数及其梯度

$$\mathcal{L}_{\text{DPO}}(\theta) = -\mathbb{E}_{(x, y_w, y_l) \sim \mathcal{D}_{\text{pref}}}\!\Big[\ln \sigma\!\big(\hat{r}_\theta(x, y_w) - \hat{r}_\theta(x, y_l)\big)\Big]$$

$$\nabla_\theta \mathcal{L}_{\text{DPO}}(\theta) = -\beta\, \mathbb{E}_{(x, y_w, y_l)}\!\Big[\sigma\!\big(\hat{r}_\theta(x, y_l) - \hat{r}_\theta(x, y_w)\big) \Big(\nabla_\theta \ln \pi_\theta(y_w \mid x) - \nabla_\theta \ln \pi_\theta(y_l \mid x)\Big)\Big]$$

梯度前方的动态错排权重 $w_\theta = \sigma(\hat{r}_\theta(x, y_l) - \hat{r}_\theta(x, y_w)) \in (0, 1)$ 在隐式奖励排序出错时自动放大更新力度，排序正确且裕度充足时平滑衰减至零以防模型退化。配套代码 `code/alignment_rl.py` 中的成对偏好与 DPO 示意实现如下。

[^dpo-2023]: 直接偏好优化由 Rafael Rafailov、Archit Sharma、Eric Mitchell 等人于 2023 年在论文《Direct Preference Optimization, Your Language Model is Secretly a Reward Model》（NeurIPS，2023 年）中提出。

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

针对离线 DPO 的边界局限，后续变体做了三方面修补。第一，在确定性偏好（胜率 $100\%$）下对数几率差趋向无穷易致背离参考策略过拟合，恒等偏好优化（IPO）改用对数比差值逼近固定裕度 $\frac{1}{2\beta}$ 的平方损失锁定偏移上限。第二，标准 DPO 求和全句对数概率易偏向冗长回答且仍需驻留参考模型，简单偏好优化（SimPO）省去参考模型，直接以长度平均对数概率 $\frac{\beta}{|y|}\ln \pi_\theta(y \mid x)$ 减去正目标间隔构造隐式奖励。第三，纯离线静态偏好集随策略演化会产生分布偏移，迭代在线 DPO 周期性用最新策略采样新回答并由奖励模型实时构造偏好对纠偏，兼顾了分布覆盖度与工程简洁性。

## 可验证奖励强化学习与组相对策略优化

与开放域依赖易受对抗投机欺骗的神经网络奖励模型不同，数学证明、竞赛编程与形式化逻辑求解天然拥有完全确定且零幻觉的真值检验器（如符号代数等价核验与单元测试沙箱）。直接以确定性规则验证器输出的客观成败分（如全过得 $+1$、失败得 $0$，辅以轻量思考标签格式分）驱动大规模在线强化学习的范式，称为可验证奖励强化学习（reinforcement learning with verifiable rewards，简称 RLVR）。规则验证器免疫谄媚偏见与分布外虚高打分漏洞，能安全支撑上万步高强度推理探索。

将在线强化学习推向数千至上万词元长思维链（long chain-of-thought）时，PPO 的价值评论家网络 $V_\psi(s_t)$ 成为显存与精度的双重瓶颈，它既要吃掉与演员同等规模的可训练状态显存（$16 P\text{ GB}$），又极难在仅凭末尾稀疏成败分的曲折试错长链上逐词元准确回归状态价值。为此，DeepSeekMath 提出并在 DeepSeek-R1 中规模化应用的组相对策略优化（group relative policy optimization，简称 GRPO）彻底省去了价值评论家网络[^grpo-2024]。如下图所示，GRPO 针对同一问题 $q$ 从旧策略 $\pi_{\theta_{\text{old}}}(\cdot \mid q)$ 并行采样一组共 $G$ 条候选轨迹 $\{o_1, \dots, o_G\}$（常取 $G = 8$ 至 $64$），由验证器评出同组奖励 $\{r_1, \dots, r_G\}$，直接用组内经验均值 $\mu_r = \frac{1}{G}\sum_{i=1}^G r_i$ 与组内标准差 $\sigma_r = \sqrt{\frac{1}{G}\sum_{i=1}^G (r_i - \mu_r)^2}$ 归一化构造无评论家相对优势，并赋予第 $i$ 条轨迹的全部词元位置 $t \in \{1, \dots, |o_i|\}$

$$\hat{A}_{i, t} = \frac{r_i - \mu_r}{\sigma_r + \varepsilon}$$

[^grpo-2024]: 组相对策略优化由 Zhihong Shao 等人于 2024 年在论文《DeepSeekMath, Pushing the Limits of Mathematical Reasoning in Open Language Models》中提出，随后作为核心引擎支撑了 2025 年推理大模型 DeepSeek-R1 的训练。

![PPO 价值评论家优势估计与 GRPO 组内多采样相对优势归一化机制对比。左图 PPO 依赖同规模评论家网络逐词元回归状态价值并以非对称比率截断约束更新；右图 GRPO 对同一问题并行采样一组 $G$ 条候选轨迹，直接用组内奖励均值与标准差标准化充当优势，彻底免除评论家网络。](fig/ppo_vs_grpo.svg){width=94%}

记词元概率比率为 $r_{i,t}(\theta) = \frac{\pi_\theta(o_{i,t} \mid q, o_{i,<t})}{\pi_{\theta_{\text{old}}}(o_{i,t} \mid q, o_{i,<t})}$，GRPO 在损失外层直接叠加基于恒非负无偏估计器 $\mathbb{D}_{\text{KL}}(\pi_\theta \,\|\, \pi_{\text{ref}}) = \frac{\pi_{\text{ref}}}{\pi_\theta} - \ln \frac{\pi_{\text{ref}}}{\pi_\theta} - 1 \ge 0$ 的词元级散度正则，目标函数为

$$\mathcal{J}_{\text{GRPO}}(\theta) = \mathbb{E}_{q,\, \{o_i\}_{i=1}^G}\!\left[\frac{1}{G} \sum_{i=1}^{G} \frac{1}{|o_i|} \sum_{t=1}^{|o_i|} \Big(\min\!\big(r_{i,t}(\theta)\hat{A}_{i,t},\, \text{clip}(r_{i,t}(\theta), 1-\epsilon, 1+\epsilon)\hat{A}_{i,t}\big) - \beta \mathbb{D}_{\text{KL}}(\pi_\theta \,\|\, \pi_{\text{ref}})\Big)\right]$$

配套代码 `code/alignment_rl.py` 定量实现了组内优势标准化与静态显存节省核算。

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

以 $7\text{B}$ 模型（$P = 7$）为例，四模型 PPO 静态显存需 $252\text{ GB}$，配合规则验证器的 GRPO 仅驻留演员与参考策略，精准减半至 $126\text{ GB}$。三类主流后训练范式的核心差异对比汇总于下表。

| 对比维度 | 在线 RLHF + PPO | 直接偏好优化 DPO | 可验证强化学习 RLVR + GRPO |
| --- | --- | --- | --- |
| 反馈信号形态 | 神经网络奖励模型 $r_\phi(x, y)$ 标量分 | 离线或半在线成对偏好 $(x, y_w, y_l)$ | 编译器、符号引擎等确定性规则验证分 |
| 常驻显存模型集合 | 演员 + 评论家 + 参考策略 + 奖励模型 | 演员策略 + 参考策略（SimPO 可省参考） | 演员策略 + 参考策略（免除评论家） |
| 静态模型状态显存 | 约 $36 P\text{ GB}$（四套同规模计） | 约 $18 P\text{ GB}$（SimPO 约 $16 P\text{ GB}$） | 约 $18 P\text{ GB}$（去 KL 正则约 $16 P\text{ GB}$） |
| 在线采样解码开销 | 每步在线解码生成单条或小批轨迹 | 纯离线无需采样解码，迭代版周期采样 | 每步对同一提示并行采样一组 $G$ 条轨迹 |
| 典型优势场景 | 灵活适配开放域多目标复杂主观偏好 | 管线极简稳定，擅长通用对话与文风对齐 | 抗投机刷分性强，擅长激发长链数学代码推理 |

针对原始 GRPO 在超长推理训练中的细节偏差，Dr. GRPO 与解耦截断动态采样策略优化（DAPO）等后续工作引入三项关键改进。第一是词元级全局归一化，原始公式按单条轨迹除以 $\frac{1}{|o_i|}$ 会诱使模型偏好简短正解并故意拉长错解以摊薄负惩罚，改在全组总词元数 $\sum_{i=1}^G |o_i|$ 上统一求平均即可消除该长度偏置。第二是非对称上界放宽截断（Clip-Higher），对称上界 $1 + 0.2$ 令原本概率仅 $0.01$ 的低频反思转折词单步最多升至 $0.012$，极易诱发探索多样性枯竭，保持 $\epsilon_{\text{low}} = 0.2$ 而将上界放宽至 $\epsilon_{\text{high}} = 0.28$ 可显著保护探索词成长。第三是动态过滤全对或全错的零方差退化组（$\sigma_r = 0 \implies \hat{A}_{i,t} = 0$），持续补充存在胜负分化的题目以稳住有效批次梯度范数。

## 测试时计算扩展与推理模型的训练路线

6.2.2 讨论的预训练缩放定律主要沿训练期算力扩展（train-time scaling）将知识固化进静态权重，但标准解码对简单算术与奥赛难题每词元消耗相同的网络层数。测试时计算扩展（test-time compute scaling）开辟了第二条正交增长轴，允许模型在推理期按问题难度动态投入数十至上百倍解码算力以换取准确率跃升[^test-time-2024]。如下图所示，测试时扩展沿三条互补路径展开，第一是并行采样聚合，独立采样 $N$ 条解答执行多数投票（majority voting）或由结果奖励模型（ORM）挑选最优解（Best-of-$N$）；第二是过程引导树搜索，利用对中间推导步骤逐段评判的过程奖励模型（process reward model，简称 PRM）配合波束搜索或蒙特卡洛树搜索提前剪除错误分支（需注意神经网络 PRM 若直接用作大规模在线 RL 奖励易被步骤切分投机刷分，训练端反而以端到端规则验证奖励更为稳健）；第三是顺序深度扩展，即在 `<think>...</think>` 思考标签内拉长推理链，动态分配试错、自我验算与回溯词元。

[^test-time-2024]: 测试时计算扩展相对于预训练参数扩展的最优算力分配规律由 Charlie Snell 等人于 2024 年在论文《Scaling LLM Test-Time Compute Optimally can be More Effective than Scaling Model Parameters》中系统阐明。

![训练期算力扩展与测试时计算扩展的双重维度对比，以及以 DeepSeek-R1 为代表的推理大模型五阶段训练与策略蒸馏演进路线。测试时扩展沿并行多路径采样投票、顺序长思维链自检回溯与过程奖励树搜索三条路径释放算力；推理模型训练路线则串联冷启动、大规模推理强化学习、拒绝采样、全场景对齐与小模型知识蒸馏。](fig/reasoning_scaling.svg){width=94%}

在激发长思维链上，监督微调强迫模型死记单一干净证明路径，而可验证强化学习仅考核终局真值，赋予中间思考充分的试错自由度。训练中需严密监控词元输出分布的策略熵 $H(\pi_\theta) = -\sum_{v \in \mathcal{V}} \pi_\theta(v \mid s_t)\ln \pi_\theta(v \mid s_t)$，防止学习率过大或过度重复更新引发熵坍缩（entropy collapse）使组内采样退化为雷同模板。随着后训练算力投入，推理准确率随强化学习算力与思考词元长度对数稳步攀升，呈现出清晰的强化学习扩展律。DeepSeek-R1-Zero 实验表明，完全跳过监督微调直接在预训练基座上运行纯 GRPO 训练，模型思考长度会自发增长并涌现出“顿悟时刻”（aha moment）——主动停顿发现前序符号疏漏并推翻假设重新验算[^deepseek-r1-2025]！面向线上延迟分级诉求，还可在训练提示中注入目标词元上限并惩罚超支复读，实现按需调节的思考预算控制（thinking budget control）。

[^deepseek-r1-2025]: 纯强化学习自发涌现反思回溯（DeepSeek-R1-Zero）及五阶段推理模型训练蒸馏路线由 DeepSeek-AI 团队于 2025 年在论文《DeepSeek-R1, Incentivizing Reasoning Capability in LLMs via Reinforcement Learning》中全面公开。

为克服纯零冷启动训练易产生多语种混杂与非推理对话生硬的短板，现代工业级推理大模型普遍采用上图下半幅所示的五阶段路线。阶段一为长链冷启动，以数千条格式规范的人工审校反思长链轻量微调基座稳住可读性；阶段二为面向推理的大规模强化学习，在数学、代码与逻辑任务上运行 GRPO 并附加语言一致性微奖励直至准确率收敛；阶段三为拒绝采样微调，从阶段二检查点筛出约六十万条最优推理轨迹，混合约二十万条通用写作问答监督语料重训基座；阶段四为全场景强化对齐，联合推理规则奖励与开放域有用性、安全性偏好奖励模型全面打磨交互边界；阶段五为策略知识蒸馏（policy distillation），用旗舰推理模型产出的高质长思维链直接微调 $1.5\text{B}$ 至 $70\text{B}$ 轻量稠密小模型，实证表明从大教师模型蒸馏现成高阶推理轨迹远比在小基座上从零摸索强化学习收益更高。

## 多步工具交互智能体强化学习与环境设计

智能体强化学习（agentic reinforcement learning，简称 Agentic RL）将大模型进一步接入代码解释器、搜索引擎、终端与文件系统，在多轮“思考—工具调用—读取环境反馈—修正计划”闭环中优化真实任务完成率。一条 $K$ 轮交互轨迹呈交错词元流 $\tau = (x, a^{(1)}, o^{(1)}, a^{(2)}, o^{(2)}, \dots, a^{(K)})$，其中 $x$ 为任务提示，$a^{(k)}$ 为策略采样的智能体动作词元段，$o^{(k)}$ 为外部沙箱返回的观察词元段。展开轨迹联合分布 $P_\theta(\tau) = p(x) \prod_{k=1}^K \pi_\theta(a^{(k)} \mid x, a^{(<k)}, o^{(<k)}) P_{\text{env}}(o^{(k)} \mid x, a^{(\le k)}, o^{(<k)})$ 并对 $\theta$ 求对数梯度，与 $\theta$ 无关的 $p(x)$ 和环境转移核 $P_{\text{env}}$ 导数严格归零。由此确立多轮训练的核心铁律——环境观察词元动作掩码（action masking），必须构造二值掩码 $m_t \in \{0, 1\}$，仅对智能体自身生成的动作词元置 $m_t = 1$ 回传策略梯度与散度正则，对提示与外部观察词元一律置 $m_t = 0$ 彻底屏蔽，防止模型被迫拟合编译器报错堆栈并在推理时伪造工具输出。多轮轨迹掩码与隔离沙箱设计如下图所示，配套示意代码见 `code/alignment_rl.py` 中的 `agentic_masked_pg_loss`。

![多轮工具交互智能体轨迹中的动作与环境观察词元掩码及隔离确定性沙箱设计。顶部交错词元流仅对 $m_t = 1$ 的智能体思考与工具调用动作累加策略梯度，严格屏蔽用户提示与沙箱返回观察词元；底部协同可复现容器沙箱与只读防刷分验证器支撑长视界强化学习。](fig/agentic_rl.svg){width=94%}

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

在长视界智能体环境与验证器工程上须坚守三项设计准则。第一是可复现确定性沙箱与容错隔离，采用容器写时复制文件系统快照与固定版本离线检索索引消除跨天外部漂移，并对每次调用施加单步与全局超时熔断、内存配额及未授权外网封锁，保障数千并发沙箱稳定采样。第二是防越权刷分验证器隔离，拥有终端写权限的模型在受挫时极易摸索出删除报错测试断言、篡改测试脚本无条件返回成功退出码或翻阅隐藏版本历史偷看补丁等投机行为，因此交互期只能挂载剥离历史信息的源码工作树，待补丁提交并回收写权限后，再挂载全程不可见的只读隐藏测试分区独立评分。第三是长视界归因辅助，借助语法合规、编译通过等里程碑定义状态势函数 $\Phi(s)$ 施加保持最优解不变的势函数奖励塑形 $F(s_t, s_{t+1}) = \gamma \Phi(s_{t+1}) - \Phi(s_t)$，并配合从单步调用向多文件排错递进的课程学习，化解二三十步长链初期的终局稀疏奖励冷启动难题。

综观本小节，从比率截断的 PPO、闭式映射的 DPO，到免除评论家并解锁慢思考潜力的 GRPO 及沙箱交互智能体强化学习，后训练技术促成了大模型向自主推理与行动智能体的跃迁。6.2.6 将把视野拓展至多模态模型算法，而 8.1.9 与 8.2 则将从系统层深入剖析分布式强化学习异构调度与长思维链推理服务优化。

## 本节核心问题参考解答

关于自回归马尔可夫决策建模、广义优势估计与 PPO 非对称截断边界，自回归生成以提示加已生成前缀为确定性状态 $s_t = (x, y_{<t})$、选定词元为动作，策略梯度为 $\mathbb{E}[\sum_t (G_t - b(s_t))\nabla_\theta \ln \pi_\theta(a_t \mid s_t)]$，仅依赖状态的基线因动作概率和恒为 $1$ 而无偏降方差。GAE 以 $(\gamma\lambda)^l$ 加权多步时序差分残差 $\delta_t$，衔接 $\lambda=0$ 低方差单步差分与 $\lambda=1$ 无偏蒙特卡洛估计。PPO 目标 $\min(r_t\hat{A}_t, \text{clip}(r_t, 1-\epsilon, 1+\epsilon)\hat{A}_t)$ 在 $\hat{A}_t > 0, r_t > 1+\epsilon$ 时阻断梯度防过度推高（$r_t < 1-\epsilon$ 保留正梯度拉回），在 $\hat{A}_t < 0, r_t < 1-\epsilon$ 时阻断梯度防过度打压（$r_t > 1+\epsilon$ 保留负梯度压回），配合参考策略 $\pi_{\text{ref}}$ 的 KL 惩罚抑制奖励黑客与策略崩塌。

关于成对偏好奖励模型与直接偏好优化 DPO 的闭式推导，奖励模型基于 Bradley-Terry 模型最小化 $-\ln \sigma(r_\phi(x, y_w) - r_\phi(x, y_l))$。带 KL 正则的奖励最大化目标具有唯一闭式最优解 $\pi^*(y \mid x) = \frac{1}{Z(x)}\pi_{\text{ref}}(y \mid x)\exp(r(x, y)/\beta)$，取对数反解 $r(x, y) = \beta \ln(\pi^*/\pi_{\text{ref}}) + \beta \ln Z(x)$ 代入成对差值后，难解配分函数 $\beta \ln Z(x)$ 精确相消，直接得到仅含当前策略与参考策略对数概率比的 DPO 损失；其梯度前置权重 $\sigma(\hat{r}_\theta(x, y_l) - \hat{r}_\theta(x, y_w))$ 对隐式错排样本自动放大纠偏力度。

关于 GRPO 省去评论家的机理、显存账本与推理模型扩展路线，GRPO 对同一问题并行采样 $G$ 条轨迹，直接以组内实测奖励均值与标准差构造优势 $\hat{A}_{i,t} = (r_i - \mu_r)/(\sigma_r + \varepsilon)$，省去同规模可训练评论家网络；配合确定性规则验证器（RLVR），混合精度 AdamW 下静态模型状态显存从四模型 PPO 的 $36 P\text{ GB}$（$7\text{B}$ 为 $252\text{ GB}$）减半至 $18 P\text{ GB}$（$7\text{B}$ 为 $126\text{ GB}$）。测试时扩展通过并行采样投票、过程奖励树搜索与顺序长思维链自检回溯提升准确率；工业推理模型依次经历长链冷启动、大规模推理强化学习、拒绝采样混合微调、全场景强化对齐以及向轻量小模型迁移推理轨迹的策略蒸馏五阶段。

关于多轮智能体交互中的环境观察掩码、防刷分验证与确定性沙箱，交错轨迹中提示与工具返回观察 $o^{(k)}$ 采自与参数 $\theta$ 无关的外部环境，故须仅对 $m_t = 1$ 的智能体动作词元累加策略梯度，对 $m_t = 0$ 的观察词元严格屏蔽以防拟合报错堆栈与伪造输出。环境工程须搭建基于写时复制快照与固定离线索引的确定性沙箱，执行超时熔断与外网封锁，将验收测试置于智能体不可见的只读隐藏分区严防篡改断言刷分，并结合势函数奖励塑形与由浅入深课程学习缓解长视界稀疏奖励归因难题。

## 参考来源

- Ronald J. Williams，Simple Statistical Gradient-Following Algorithms for Connectionist Reinforcement Learning，《Machine Learning》（第 8 卷，1992 年），离散动作空间对数似然策略梯度 REINFORCE 定理与无偏状态基线机制
- John Schulman、Philipp Moritz、Sergey Levine、Michael Jordan 与 Pieter Abbeel，High-Dimensional Continuous Control Using Generalized Advantage Estimation（ICLR，2016 年）及 Proximal Policy Optimization Algorithms（arXiv 1707.06347，2017 年），广义优势估计 GAE 与 PPO 重要性比率截断替代目标
- Long Ouyang 等，Training language models to follow instructions with human feedback（NeurIPS，2022 年），三阶段人类反馈强化学习 InstructGPT 流水线、Bradley-Terry 成对偏好奖励模型与参考策略 KL 正则设计
- Rafael Rafailov、Archit Sharma、Eric Mitchell、Stefano Ermon、Christopher D. Manning 与 Chelsea Finn，Direct Preference Optimization, Your Language Model is Secretly a Reward Model（NeurIPS，2023 年），最优策略闭式反解、配分函数抵消与无显式奖励模型偏好对齐
- Zhihong Shao 等，DeepSeekMath, Pushing the Limits of Mathematical Reasoning in Open Language Models（arXiv 2402.03300，2024 年）及 DeepSeek-AI，DeepSeek-R1, Incentivizing Reasoning Capability in LLMs via Reinforcement Learning（arXiv 2501.12948，2025 年），可验证奖励强化学习、组相对策略优化 GRPO、纯强化学习反思回溯涌现与五阶段训练蒸馏路线
- Charlie Snell、Jaehoon Lee、Kelvin Xu 与 Aviral Kumar，Scaling LLM Test-Time Compute Optimally can be More Effective than Scaling Model Parameters（arXiv 2408.03314，2024 年）及斯坦福大学 CS224R《Deep Reinforcement Learning》公开课程讲义，测试时计算扩展规律、过程奖励引导搜索与多步工具交互智能体强化学习
