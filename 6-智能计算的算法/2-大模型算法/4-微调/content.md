# 微调

在 6.2.1 至 6.2.3 中，我们已经梳理了因果自回归 Transformer 的基础组件、数万亿无标注词元上的预训练缩放规律，以及分组查询注意力与混合专家等高效架构。经历大规模自监督预训练后，基座模型虽已内化丰富的百科常识、多语言语法与代码结构，但直接向其输入祈使指令（如“请将下面这段摘要译为英文”），模型高概率会接着续写“第二题，请将下面这段译为中文”。这一落差源于预训练优化的是原始网页文档的续写似然，缺乏对话角色边界与指令响应意识。倘若直接沿用 6.1.3 的全参数混合精度自适应矩估计（AdamW）优化器在下游小样本上更新全部权重，不仅每十亿参数需约 16 GB 静态显存，而且狭窄分布上的剧烈更新极易破坏预训练通用表征，引发灾难性遗忘。本小节聚焦从预训练基座迈向领域专家与交互助手的微调（fine-tuning）算法体系（多机分布式切分见 8.1，多租户在线调度见 8.2），按“激发交互格式—压缩更新空间—解耦与无梯度融合”三步推进，整体脉络如下图所示。

![本小节的逻辑结构导图。从预训练基座缺乏指令交互意识以及全参数微调显存高昂、易引发灾难性遗忘的矛盾出发，依次剖析指令监督微调与响应掩码、低秩适配与 4 比特双重量化参数高效微调，以及权重幅度方向解耦、长窗口高效扩展与参数空间无梯度模型合并。](fig/roadmap.svg){width=94%}

全节第一部分将对比预训练续写分布与指令遵循分布的差异，阐述结构化多轮对话模板与工具调用协议如何标定角色边界，推导前向全局可见而反向仅对助手输出段计损的响应掩码机制，并探讨超表面对齐假说、长短序列打包加权偏差与全参数微调灾难性遗忘的成因。

针对全参数微调在显存容量、多租户存储与知识保持上的掣肘，第二部分将转向冻结绝大部分主干权重的参数高效微调范式。该部分将对比串联适配器、软提示前缀调优与偏置微调的推理代价，重点推导低秩适配的低维更新子空间假说、非对称零扰动初始化与原位合并零推理延迟特性，并定量核算 4 比特分块正态浮点结合双重量化与分页优化器如何让单张显卡微调数百亿参数模型。

第三部分将拓展至微调前沿结构变体与参数空间模型融合。该部分将推导把权重显式拆解为幅度向量与方向矩阵的权重分解低秩适配、主奇异值初始化与动态秩剪枝，解析面向长上下文窗口的移位稀疏局部注意力微调，阐述无需梯度训练即可融合同源多专家权重的任务算术、符号冲突修剪合并与随机丢弃重缩放算法，最后指明纯模仿微调在抑制幻觉与偏好权衡上的固有边界以衔接 6.2.5。

读完本小节，读者应当能够解释基座模型无法直接遵循对话指令的原因，并编写带忽略索引的响应掩码损失与梯度流程；能够依据超表面对齐假说归纳微调数据筛选准则、辨析长短序列打包的加权偏差并说明灾难性遗忘的机理；能够对比主流参数高效微调路线的部署开销，推导低秩适配的非对称初始化与原位合并等价性，并核算全参数微调、半精度低秩适配与 4 比特双重量化微调的静态显存账本；能够阐述权重幅度方向解耦、移位稀疏长窗口微调及三步去冲突模型合并的核心步骤，并说明监督微调衔接强化学习后训练的必要性（正文末尾附有简明参考解答，供学完对照自检）。

## 指令遵循监督微调、对话模板与响应掩码

大规模自回归预训练最小化的是原始网页与书籍语料上的下一词元负对数似然，基座模型拟合的条件分布 $p_{\text{pre}}(x_{t+1} \mid x_{1:t})$ 忠实反映了互联网自然文档的接续统计规律。由于原始网页中的疑问句后面常跟着并列试题列表或论坛杂谈，基座模型面对单句指令时无从判断应当续写试卷题干还是直接给出解答。监督微调（supervised fine-tuning，简称 SFT，亦称指令微调 instruction tuning）在精选的“指令—期望回复”示范集上开展有监督最大似然训练，引导模型将预训练阶段习得的隐式知识投射到遵循人类意图作答的交互子分布之上[^instruct-sft-ref]。

[^instruct-sft-ref]: 多任务指令微调早期由 Jason Wei 等人的 FLAN（ICLR 2022）与 Victor Sanh 等人的 T0 系统验证；Long Ouyang 等人于 2022 年发表的 InstructGPT（NeurIPS 2022）确立了“监督微调加强化学习后训练”的现代对齐路线。

为了让一维自回归解码器准确识别发言角色、多轮边界与外部环境反馈，现代大模型普遍采用聊天标记语言（Chat Markup Language，简称 ChatML）等结构化对话模板。ChatML 在分词器中注册不可拆分的专用特殊词元（special tokens），如消息起点 `<|im_start|>` 与终点 `<|im_end|>`。一条涵盖系统设定、用户提问与外部函数工具调用（tool calling）的交互轨迹会被序列化为如下交替角色块。

```text
<|im_start|>system
你是一位气象与出行助手，可按需调用 get_weather(city) 工具查询实时天气。<|im_end|>
<|im_start|>user
请帮我查一下北京今天的气温，并给出穿衣建议。<|im_end|>
<|im_start|>assistant
<tool_call>{"name": "get_weather", "arguments": {"city": "北京"}}</tool_call><|im_end|>
<|im_start|>user
<tool_response>{"city": "北京", "temp_c": 22, "condition": "晴微风"}</tool_response><|im_end|>
<|im_start|>assistant
北京今日晴朗微风，实时气温为 22℃，建议穿着长袖衬衫或薄外套出行。<|im_end|>
```

工具调用与多轮对话在底层共享同一套序列协议。当模型判定需借助外部工具时，在首个助手段输出 `<tool_call>` 包裹的结构化 JSON 参数并生成 `<|im_end|>`；宿主引擎捕获结束符后暂停解码并执行外部函数，将返回值封装进 `<tool_response>` 块拼回序列末尾，触发模型在后续助手段结合真实结果生成答复。

对上述序列执行监督微调时，若无差别地对全部 $T$ 个词元计算预测损失，模型不仅会耗费容量去背诵固定系统提示、猜测用户随机提问乃至死记某次工具偶然返回的气温数字，还可能在推理错位时替用户伪造追问。因此，标准监督微调严格实施响应掩码（response masking，亦称提示损失屏蔽）机制。记完整序列为 $x_{1:T}$，令集合 $\mathcal{I}_{\text{ans}} \subset \{1, \dots, T\}$ 仅包含助手实际生成的正文位置（含 `<tool_call>` 指令、助手文本回复及各助手段末尾的 `<|im_end|>` 结束符，不含预先拼入的 `<|im_start|>assistant\n` 角色引导头），单条序列的微调损失写为

$$\mathcal{L}_{\text{SFT}}(\theta) = -\frac{1}{|\mathcal{I}_{\text{ans}}|} \sum_{t \in \mathcal{I}_{\text{ans}}} \log p_\theta(x_t \mid x_1, x_2, \dots, x_{t-1})$$

前向传播时，因果自注意力覆盖整条序列 $x_{1:T}$，使助手位置无阻碍地读取前序系统规范、用户问题与工具返回值；反向传播时，所有非助手生成位置 $t \notin \mathcal{I}_{\text{ans}}$ 的目标标签均设为忽略索引 `-100`，对损失与该处对数几率（logits）的梯度严格为零。把助手段末尾的 `<|im_end|>` 纳入 $\mathcal{I}_{\text{ans}}$ 同样关键，唯有对结束符施加正监督，模型才能学会答完即停。该机制的数据流如下图所示。

![预训练基座续写分布与指令监督微调分布的对比，以及多轮对话与工具调用序列的前向因果可见性及反向响应掩码机制。系统提示、用户提问、外部工具返回与角色引导前缀的目标标签均置为 `-100` 以屏蔽损失梯度，仅助手生成内容与结束符 `<|im_end|>` 回传有效监督梯度。](fig/sft_masking.svg){width=94%}

本小节配套代码 `code/finetune.py`（测试见 `code/test.py`）用纯 Python 标准库给出了响应掩码损失与对数几率梯度的示意实现 `masked_sft_loss_and_grad`，如下所示。

```python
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
```

无论被屏蔽位置（`y == -100`）的对数几率 `z` 如何变化，其输出梯度 `grads[t]` 恒为全零向量；有效助手位置则按 $(p_{t,i} - \mathbb{I}[i = y_t]) / |\mathcal{I}_{\text{ans}}|$ 回传梯度，驱动网络学习从前序上下文提取线索并按规范作答。

## 超表面对齐假说、序列打包偏差与灾难性遗忘

围绕监督微调究竟需要多少标注数据，周川（Chunting Zhou）等人在 LIMA 研究中提出了超表面对齐假说（Superficial Alignment Hypothesis）[^lima-ref]，指出大模型的世界知识与推理结构主要在数万亿词元预训练阶段习得，监督微调旨在用少量示范教会模型在交互时调用何种子分布与输出格式。实验证实，仅用 1000 条人工严选、高纯净度且任务多样化的指令示范微调 650 亿参数基座，其开放域对话表现便能超越数万条粗放众包噪声数据训练出的模型。现代微调数据工程据此确立了三条准则，第一是严苛去重并剔除逻辑含糊或套话连篇的低质回复，第二是均衡覆盖编程、数学、写作、多轮追问与工具调用等多元意图，第三是在垂直领域微调中混入一定比例通用高质量指令以维持交互泛化性。

[^lima-ref]: Chunting Zhou 等人于 2023 年发表《LIMA, Less Is More for Alignment》（NeurIPS 2023），确立了微调数据“质量与多样性重于数量”的核心原则。

在批处理训练中，不同指令回复的长度差异悬殊（简短工具调用仅约 20 词元，长文综述可达数千词元）。为避免填充浪费，微调框架普遍沿用 6.2.2 的多样本拼接序列打包（sequence packing）与块对角注意力隔离掩码，但在响应掩码下需格外警惕批次损失的加权偏差。设打包批次含 $M$ 条样本，第 $m$ 条含 $n_m$ 个有效助手词元，各词元负对数似然为 $\ell_{m,t}$，常见归约口径有词元级平均与样本级平均两种

$$\mathcal{L}_{\text{tok}} = \frac{\sum_{m=1}^{M} \sum_{t=1}^{n_m} \ell_{m,t}}{\sum_{m=1}^{M} n_m}, \qquad \mathcal{L}_{\text{seq}} = \frac{1}{M} \sum_{m=1}^{M} \left(\frac{1}{n_m} \sum_{t=1}^{n_m} \ell_{m,t}\right)$$

假设批次内拼入 1 条 2000 词元的长回复与 10 条各 20 词元的短工具调用。在词元级平均 $\mathcal{L}_{\text{tok}}$ 下，单条长样本独占 $2000 / 2200 \approx 90.9\%$ 的梯度权重，严重稀释简短格式指令；而在样本级平均 $\mathcal{L}_{\text{seq}}$ 下，长样本内单词元权重仅为短样本单词元的百分之一，又会削弱长文后半段的局部监督并放大跨卡梯度方差。工程实践常采用全局固定窗口的期望有效词元常数做跨卡统一归一化，或引入长度幂次折中加权 $n_m^{-\gamma}$（$\gamma \in [0.5, 0.7]$）来平衡长短指令。

即便解决了数据与打包偏差，直接在百亿级基座上开展全参数微调（full-parameter fine-tuning）仍受困于两重壁垒。第一重壁垒是静态显存与多租户存储开销。衔接 6.1.3 的混合精度 AdamW 账本，每个可训练参数需常驻 16 字节静态显存（2 字节 BF16 工作权重、2 字节 BF16 梯度，以及优化器维护的 4 字节 FP32 主权重副本、4 字节一阶动量与 4 字节二阶方差）。尚未计入动态激活值，700 亿参数模型的全参静态显存即高达 $7 \times 10^{10} \times 16\text{ B} = 1120\text{ GB}$，超出单机 8 卡 80 GB 物理上限；70 亿参数模型亦需 $112\text{ GB}$。若线上还需为上百个行业租户分别保存一份 140 GB 的 700 亿参数半精度检查点，存储与切换开销同样难以承受。

第二重壁垒是灾难性遗忘（catastrophic forgetting）。预训练参数流形在广泛语料上高度耦合，若在仅有数千条样本的窄域任务（如专病病历摘要）上放开全部参数做多轮更新，缺乏通用语料约束的梯度会扭曲共享表征空间，导致模型在目标窄域刷高分的同时，通用常识、数学与代码得分断崖式下跌（俗称对齐税或微调遗忘）。调小学习率、限制在 1 至 3 个训练轮次内或附加二范数锚定正则 $\frac{\mu}{2}\|\theta - \theta_{\text{pre}}\|_2^2$ 虽可缓和退化，却无法卸下全参优化器显存与多副本存储的沉重包袱。

## 参数高效微调谱系与低秩适配原理

冻结 $99\%$ 以上的预训练主干参数 $W_0$、仅引入或解冻极少量可插拔增量参数参与反向传播与优化器状态维护，能够一举突破显存墙、多租户存储瓶颈并锚定预训练通用知识流形，这一路线统称为参数高效微调（parameter-efficient fine-tuning，简称 PEFT）。

早期参数高效微调主要包含三类经典结构[^early-peft-ref]。第一类是串联瓶颈适配器（Adapter Tuning），在注意力与前馈子层之后串联插入“降维投影 $W_{\text{down}}$—非线性激活 $\sigma$—升维投影 $W_{\text{up}}$ 加残差跳跃”模块 $h \leftarrow h + W_{\text{up}}\sigma(W_{\text{down}} h)$；由于中间夹有非线性激活而无法合并回原线性层，它增加了网络串行深度，在线上小批量解码时引入不可消除的额外核函数延迟。第二类是软提示与前缀调优（Prompt Tuning 与 Prefix-Tuning），在输入层或每层注意力键值序列前端拼接 $L_p$ 个可训练连续虚拟词元向量；该方案虽不改动内部权重，却挤占了有效上下文窗口长度，每步解码均需额外读取前缀键值缓存，且非凸优化收敛较慢。第三类是偏置微调（BitFit），仅解冻网络原有的偏置向量，虽无推理开销，但参数占比不足 $0.1\%$ 导致复杂任务表达受限，加之现代开源大模型（如 Llama 系列）普遍去除了线性层与归一化层偏置，适用面大幅收窄。

[^early-peft-ref]: 串联 Adapter 由 Neil Houlsby 等人提出（ICML 2019）；Prefix-Tuning 由 Xiang Lisa Li 与 Percy Liang 提出（ACL 2021），Prompt Tuning 由 Brian Lester 等人提出（EMNLP 2021）；BitFit 由 Elad Ben Zaken 等人提出（ACL 2022）。

为兼顾训练显存精简、表征自由度充足与线上推理严格零额外开销，胡智杰（Edward J. Hu）等人基于预训练模型下游适配增量具有极低“内在秩”（intrinsic rank）的发现，提出了低秩适配（Low-Rank Adaptation，简称 LoRA）[^lora-ref]。三类主流高效微调结构与部署特性的对比如下图所示。

[^lora-ref]: 下游微调的内在低维子空间假说由 Armen Aghajanyan 等人通过随机投影实验证实（ACL 2021）；Edward J. Hu 等人据此提出 LoRA（《LoRA, Low-Rank Adaptation of Large Language Models》，ICLR 2022）。

![串联瓶颈 Adapter、软提示前缀调优与并联低秩适配 LoRA 的结构及部署代价对比。串联 Adapter 因含非线性激活无法合并而增加串行延迟，前缀调优挤占上下文窗口，而并联线性旁路 LoRA 可在部署前原位相加合并回主干矩阵，达成零额外推理开销。](fig/lora_peft.svg){width=94%}

针对任意预训练线性层权重 $W_0 \in \mathbb{R}^{d_{\text{out}} \times d_{\text{in}}}$，LoRA 彻底冻结 $W_0$，在其旁并联由降维矩阵 $A \in \mathbb{R}^{r \times d_{\text{in}}}$ 与升维矩阵 $B \in \mathbb{R}^{d_{\text{out}} \times r}$ 组成的低秩线性旁路，其中秩 $r \ll \min(d_{\text{in}}, d_{\text{out}})$（典型值 $r \in \{8, 16, 64\}$），训练期前向传播为

$$y = W' x = W_0 x + \frac{\alpha}{r} B (A x)$$

式中 $\alpha > 0$ 为常数缩放因子。该设计包含三项关键机理。第一是非对称零扰动初始化与破鞍点机制。若为保证初始增量 $\Delta W = 0$ 而将 $A, B$ 同时置零，设上游输出梯度为 $g_y = \frac{\partial \mathcal{L}}{\partial y}$，由链式法则

$$\frac{\partial \mathcal{L}}{\partial B} = \frac{\alpha}{r} g_y (A x)^\top, \qquad \frac{\partial \mathcal{L}}{\partial A} = \frac{\alpha}{r} (B^\top g_y) x^\top$$

可知两项梯度在第 0 步将全部死锁为零！LoRA 因此令 $A$ 按零均值高斯分布随机初始化、令 $B$ 全零初始化（$B = 0$）。第 0 步前向时因 $B = 0$ 故输出与基座 $W_0 x$ 严格等价，避免随机噪声冲击深层激活；第 0 步反向时因 $A x \neq 0$，矩阵 $B$ 立即获得非零梯度并在第 1 步脱离零点，自第 2 步起 $A$ 与 $B$ 协同更新。

第二是缩放因子 $\frac{\alpha}{r}$ 与挂载层覆盖策略。除以 $r$ 抵消了更改秩 $r$ 时内积求和项数变动带来的输出尺度漂移，使调整 $r$ 时无需重新搜索学习率（在大秩 $r \ge 64$ 场景下，秩稳定变体 rsLoRA 改用 $\frac{\alpha}{\sqrt{r}}$ 以保持随机内积方差恒定并防止梯度衰减）。大量消融实验还表明，在总可训参数量相同时，把较小的秩全面挂载到全部线性投影层（注意力 $W_q, W_k, W_v, W_o$ 及前馈网络门控、升维与降维矩阵）显著优于仅在 $W_q, W_v$ 上堆砌大秩。

第三是部署期原位线性合并。因旁路不含非线性激活，微调结束后只需离线执行矩阵加法 $W_{\text{merged}} = W_0 + \frac{\alpha}{r} B A$ 原位替换原权重，线上推理计算图与基座完全一致，达成严格零额外延迟与零额外显存占用；多租户并发服务时亦可只驻留一份共享基座 $W_0$，按请求动态叠加仅数十 MB 的 $(B_i, A_i)$ 插件。配套代码 `code/finetune.py` 演示了旁路前向、原位合并与第 0 步梯度计算，如下所示。

```python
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
```

## 分块正态浮点与双重量化低秩适配

标准 LoRA 虽把优化器状态压缩了百倍以上，但冻结主干 $W_0$ 若以 16 比特半精度（每参数 2 字节）常驻显存，700 亿参数模型光存放只读主干仍需 $140.0\text{ GB}$（加上 1.6 亿 LoRA 参数的 `2.56 GB` 全套状态，合计 `142.56 GB`），依然超出一张 80 GB 数据中心加速卡或 48 GB 工作站显卡的物理容量。

鉴于冻结主干 $W_0$ 全程不接受梯度写入，蒂姆·德特默斯（Tim Dettmers）等人提出量化低秩适配（Quantized LoRA，简称 QLoRA）[^qlora-ref]，将只读主干压缩至 4 比特信息论最优浮点格式，同时保持可训练 LoRA 旁路与算子计算为 16 比特半精度，在不损失微调质量的前提下将静态显存再削减近四分之三。其架构数据流与 700 亿参数显存账本对比如下图所示。

[^qlora-ref]: QLoRA 由 Tim Dettmers 等人于 2023 年提出（《QLoRA, Efficient Finetuning of Quantized LLMs》，NeurIPS 2023），首次在单张 48 GB 显卡上实现了 650 亿参数大模型的无损指令微调。

![QLoRA 的存储与计算精度分离架构及 700 亿参数模型静态训练显存账本对比。冻结主干以 4 比特分块正态浮点（NF4）配双重量化缩放常数驻留显存，计算时在片上即时反量化为 BF16，全部梯度专一更新 BF16 LoRA 旁路并由统一虚拟内存分页优化器兜底峰值显存。](fig/qlora_memory.svg){width=94%}

QLoRA 依托三项协同设计。第一项是 4 比特分块正态浮点（4-bit NormalFloat，简称 NF4）。预训练神经网络权重天然近似服从零均值正态分布，零值附近极度稠密而两端尾部稀疏，传统均匀 INT4 量化会在零值附近损失大量分辨率。NF4 利用分位数量化（quantile quantization）将标准正态分布累积分布函数划分为等概率的 16 个分位区间（并显式对齐精确零值），构造出对正态分布信息论最优的 16 个非均匀码本值；为防止极端离群值撑大全局量程，每连续 $B_q = 64$ 个权重划分为独立小块，提取块内最大绝对值 $c_1$ 归一化至 $[-1, 1]$ 后映射为 4 比特码字。

第二项是双重量化（Double Quantization，简称 DQ）。若每 64 个权重存一个 32 比特 FP32 缩放常数 $c_1$，元数据开销达 $32 / 64 = 0.5\text{ bit}$/参数。双重量化以每 $G_q = 256$ 个一级缩放常数为一组提取二级 FP32 缩放因子 $c_2^{\text{FP32}}$，将一级常数量化存为 8 比特浮点数 $c_1^{\text{FP8}}$，使每参数总静态比特数压低至

$$b_{\text{NF4+DQ}} = 4 + \frac{8}{64} + \frac{32}{64 \times 256} \approx 4.127\text{ bit}$$

即每参数仅占约 $0.516$ 字节，缩放常数开销锐减约 $75\%$。

第三项是存储计算精度分离与分页优化器（Paged Optimizers）。前向与反向算子执行时，核函数在片上高速缓存中将 4 比特 NF4 权重分块即时反量化为 BF16 完成矩阵乘，算完立即释放临时副本，反向梯度全部汇入原生 BF16 精度的 $(A, B)$ 旁路（导出合并权重时亦须先将主干反量化回 16 比特再加 $\frac{\alpha}{r} B A$，或采用 LoftQ 在初始化阶段用奇异值分解令低秩初值主动补偿主干量化残差）。面对长序列瞬时激活尖峰，分页优化器借助统一虚拟内存将优化器状态自动透明换出至 CPU 主机内存并在更新步按需换回，杜绝显存溢出崩溃。配套代码 `code/finetune.py` 中的 `estimate_finetune_memory_bytes` 给出了三种微调模式的精确字节核算，如下所示。

```python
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
```

下表对比了 70 亿（7B，设 LoRA 可训参数 1600 万）与 700 亿（70B，设 LoRA 可训参数 1.6 亿）模型在三种方案下的静态训练态显存（按 $1\text{ GB} = 10^9\text{ B}$ 计）。QLoRA 将 70B 静态显存压至 `38.67 GB`、7B 压至 `3.87 GB`，使单张工作站或消费级显卡足以胜任百亿级大模型微调。

| 微调方案 | 主干存储格式与每参数开销 | 可训练参数与优化器开销 | 70 亿（7B）静态显存 | 700 亿（70B）静态显存 | 典型所需硬件规模 |
|---|---|---|---|---|---|
| 全参数混合精度微调 | 全部主干可训（2 B 工作权重） | 100% 参数 $\times$（2 B 梯度 + 12 B AdamW） | `112.00 GB` | `1120.00 GB` | 多机多卡高速互联集群 |
| 半精度主干 LoRA | 冻结 BF16 主干（2.00 B/参数） | 约 0.23% 旁路参数 $\times$ 16 B | `14.26 GB` | `142.56 GB` | 7B 单张 24 GB 卡；70B 需双 80 GB 卡 |
| NF4 双重量化 QLoRA | 冻结 NF4+DQ 主干（约 0.516 B/参数） | 约 0.23% BF16 旁路参数 $\times$ 16 B | `3.87 GB` | `38.67 GB` | 7B 消费级单卡；70B 单张 48/80 GB 卡 |

## 权重幅度方向解耦、奇异值初始化与长窗口微调

针对高难度推理、极低秩预算与超长上下文扩展中标准 LoRA 与全参数微调之间的精度差距，前沿研究从权重幅度方向解耦、谱分解与侧边旁路结构、以及移位稀疏长窗口微调三个方向深化了高效适配机制。

第一个方向是刘诗洋（Shih-Yang Liu）等人提出的权重分解低秩适配（Weight-Decomposed Low-Rank Adaptation，简称 DoRA）[^dora-pissa-ref]。追踪训练动态表明，全参数微调能灵活反向调节神经元权重的模长幅度与方向旋转（呈负斜率解耦），而标准 LoRA 将两者捆绑在 $\frac{\alpha}{r} B A$ 中导致幅度与方向呈僵硬正相关变动。DoRA 按输出通道将权重显式拆分为独立可训练的一维幅度向量 $m \in \mathbb{R}^{d_{\text{out}}}$ 与挂载低秩旁路的方向矩阵 $V = W_0 + \frac{\alpha}{r} B A$，合成权重定义为

$$W' = m \odot \frac{W_0 + \frac{\alpha}{r} B A}{\left\|W_0 + \frac{\alpha}{r} B A\right\|_c}$$

其中 $\|\cdot\|_c$ 计算各输出通道向量的欧几里得二范数。初始取 $B = 0$ 且 $m_i = \|(W_0)_{i,:}\|_2$ 即可精确还原 $W_0$；仅增不到 $0.01\%$ 参数量的幅度向量接管模长伸缩，释放低秩旁路专注单位球面方向旋转，训练完毕后同样可离线合并为单一矩阵 $W'$ 保持零推理延迟。配套代码 `code/finetune.py` 的 `dora_merge_and_forward` 演示了该解耦计算，如下所示。

[^dora-pissa-ref]: DoRA 由 Shih-Yang Liu 等人提出（ICML 2024 Oral）；AdaLoRA 由 Qingru Zhang 等人提出（ICLR 2023）；主奇异值初始化 PiSSA 由 Fanxu Meng 等人提出（NeurIPS 2024）；梯式旁路微调（Ladder Side-Tuning，简称 LST）由 Yi-Lin Sung 等人提出（NeurIPS 2022）。

```python
def dora_merge_and_forward(x, W0, A, B, m_vec, alpha, eps=1e-12):
    """按输出通道解耦可训练幅度向量 m_vec 与低秩方向矩阵 V = W0 + (alpha / r) * B * A。"""
    V = lora_merge(W0, A, B, alpha)
    W_dora = []
    for m_i, row_v in zip(m_vec, V):
        norm_i = math.sqrt(sum(v * v for v in row_v)) + eps
        W_dora.append([m_i * (v / norm_i) for v in row_v])
    return W_dora, matvec(W_dora, x)
```

第二个方向涵盖谱空间初始化、动态秩剪枝与免主干反向的纯旁路微调。主奇异值适配（PiSSA）对基座矩阵做奇异值分解 $W_0 = U \Sigma V^\top$，直接抽取前 $r$ 个最大主奇异分量初始化可训旁路 $B_{\text{init}} A_{\text{init}}$，并将动态范围更窄的次要奇异残差 $W_{\text{res}} = W_0 - B_{\text{init}} A_{\text{init}}$ 冻结（及 4 比特量化），使微调从第一步起便沿能量最集中的主方向加速收敛。自适应低秩适配（AdaLoRA）将增量参数化为奇异值三元组 $P \Lambda Q$，训练中按幅值与梯度敏感度动态剪枝次要奇异值，将有限总秩配额自动集中给中高层值投影与前馈层等关键模块。梯式旁路微调（LST）则在冻结主干外侧并行架设窄宽度的轻量梯式子网，仅单向读取主干中间激活；反向传播梯度完全绕开庞大主干，进一步省去了主干反向传播的激活显存与算力。

第三个方向攻克十万词元级长上下文窗口微调的 $\mathcal{O}(T^2)$ 注意力复杂度瓶颈。衔接 6.2.1 旋转位置编码频率内插后，陈玉康（Yukang Chen）等人提出的 LongLoRA 给出了两项关键设计[^longlora-ref]。其一是在训练期启用移位稀疏局部注意力（Shifted Sparse Attention，简称 $\text{S}^2$-Attn），把长序列切分为短窗口块（如块长 $w = 2048$），令一半注意力头在原分块内做局部注意力，另一半注意力头将分块边界整体平移半块 $w / 2$ 后做局部注意力；两组错位头在层间快速传递跨块全局信息，将注意力训练算力压至线性分块级 $\mathcal{O}(T \cdot w)$，且部署推理时可直接无缝切回标准全局稠密注意力。其二是在挂载线性层 LoRA 的同时，额外全量解冻参数占比极小的词嵌入层与均方根归一化层（RMSNorm），校准长序列尺度与位置分布漂移，低成本逼近全参长窗口微调困惑度。

[^longlora-ref]: LongLoRA 由 Yukang Chen 等人提出（《LongLoRA, Efficient Fine-tuning of Long-Context Large Language Models》，ICLR 2024）。

## 参数空间模型合并与监督微调的固有边界

当不同团队从同一预训练检查点 $\theta_{\text{pre}}$ 出发分别微调出数学专家 $\theta_{\text{math}}$、代码专家 $\theta_{\text{code}}$ 与对话专家 $\theta_{\text{chat}}$ 时，依托同源微调模型位于同一线性连通损失盆地的几何性质，参数空间模型合并（model merging）无需汇总私有语料或执行任何反向梯度更新，直接通过权重代数运算即可融合多项专长[^merging-ref]。DoRA 解耦结构与 TIES 三步去冲突合并的机理如下图所示。

[^merging-ref]: 线性任务算术（Task Arithmetic）由 Gabriel Ilharco 等人提出（ICLR 2023）；TIES-Merging 由 Prateek Yadav 等人提出（NeurIPS 2023）；随机丢弃重缩放 DARE 由 Le Yu 等人提出（ICML 2024）。

![权重分解低秩适配 DoRA 与 TIES 参数空间三步去冲突模型合并的原理示意。左侧 DoRA 将权重显式分解为可训幅度向量与归一化低秩方向矩阵以逼近全参更新轨迹；右侧 TIES 依次执行幅值修剪、共识主符号选举与同号不相交均值合并，无需梯度训练即可消除多专家参数叠加时的噪声与符号抵消。](fig/dora_merging.svg){width=94%}

加布里埃尔·伊利亚尔科（Gabriel Ilharco）等人的任务算术（Task Arithmetic）定义第 $k$ 个专家相对于共同基座的参数位移为任务向量 $\tau_k = \theta_k - \theta_{\text{pre}}$，通过线性组合 $\theta_{\text{merged}} = \theta_{\text{pre}} + \sum_{k=1}^{K} \lambda_k \tau_k$ 叠加多项技能（或对不良样本过拟合向量取负系数 $-\lambda \tau_{\text{neg}}$ 靶向抹除有害倾向）。然而当专家数 $K \ge 3$ 时，直接线性相加极易因两大干扰而退化，一是各模型超过 $80\%$ 的微小冗余扰动累加污染核心权重，二是不同专家在同一坐标出现正负符号相反的拉锯抵消（如 $[+0.8, +0.6, -0.5]$ 朴素算术平均被拉低至 $+0.30$）。

普拉蒂克·亚达夫（Prateek Yadav）等人的 TIES-Merging（Trim, Elect Sign, and Merge）通过三步净化消除干扰。第一步幅值修剪（Trim）仅保留各任务向量绝对值前 $p\%$（如 $20\%$）的核心增量，其余微小噪声置零得 $\hat{\tau}_k$；第二步共识主符号选举（Elect Sign）在每个坐标 $j$ 汇总代数和 $S_j = \sum_{k=1}^{K} \hat{\tau}_{k,j}$，取总幅度占优方的符号 $\gamma_j = \text{sgn}(S_j)$ 为主符号；第三步不相交均值合并（Disjoint Merge）仅对满足 $\gamma_j \cdot \hat{\tau}_{k,j} > 0$ 的同号非零项求平均（上述示例仅平均 $+0.8$ 与 $+0.6$ 得 $+0.70$），最后叠加回 $\theta_{\text{pre}} + \lambda \overline{\tau}$。配套代码 `code/finetune.py` 的 `ties_merge_task_vectors` 实现了该三步流程，如下所示。

```python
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
```

与之互补的随机丢弃重缩放算法 DARE（Drop And REscale）则利用微调增量的高度过参数化冗余性，以概率 $p \in [0.90, 0.99]$ 对 $\tau_k$ 各坐标独立执行伯努利随机置零，再乘以 $\frac{1}{1 - p}$ 无偏重缩放得 $\tilde{\tau}_k = \frac{m_k \odot \tau_k}{1 - p}$；期望不变性保证了单模型丢弃九成增量后表现无损，同时将多专家非零坐标碰撞率压低一个数量级以上（工业工具链常将 DARE 与 TIES 串联使用）。

最后需要指出，高质量监督微调依然只是大模型后训练的起点。纯模仿式的词元最大似然存在三道固有边界，第一是当微调集包含超出基座预训练知识储备的生僻事实时，强迫拟合标准答案会变相鼓励模型在面对未知领域时也用自信流畅的语气编造细节，放大幻觉（hallucination）；第二是训练期教师强制依赖完美真实前缀，线上长链条自回归生成则面临自身采样误差累积的曝光偏差（exposure bias），缺乏中途自我纠错机制；第三是交叉熵仅单向推高唯一参考文本的概率，缺乏对近似却有害或逻辑错误候选的负反馈抑制，也难以在诚实拒答、安全性与复杂多步推理路径间做全局优劣权衡。这自然引出了 6.2.5 对齐与强化学习后训练。

## 本节核心问题参考解答

对应开篇学习目标中的四组核心问题，下面给出简明参考解答，供学完本小节后对照自检。

关于基座模型缺乏指令交互意识的原因及响应掩码机制，预训练基座拟合的是原始互联网文档续写分布，缺乏角色边界标识，遇到单句指令易沿网页试卷分布续写并列问题。监督微调借助 ChatML 等结构化模板（`<|im_start|>`、`<|im_end|>` 及 `<tool_call>`、`<tool_response>`）隔离角色；前向因果注意力覆盖全序列以读取上下文，反向传播将系统提示、用户输入、外部工具返回值与角色引导头统一置为 `-100` 使梯度严格为零，仅在助手生成正文与末尾结束符 `<|im_end|>` 上归一化求交叉熵梯度，兼顾准确作答与答完即停。

关于超表面对齐假说、序列打包偏差与灾难性遗忘，LIMA 超表面对齐假说指出知识与推理主要在预训练习得，监督微调重在以少量高纯净度、高多样性示范激活交互格式。多样本打包训练时，词元级平均会令超长回复垄断梯度而稀释短工具调用，样本级平均又会过度压低长文内部单词元权重并放大跨卡方差，需用固定窗口期望词元常数或长度幂次折中归一化。窄域小样本全参微调除了面临每参数 16 字节（70B 静态态达 1120 GB）的显存与多副本存储门槛，还会因缺乏通用语料约束而扭曲共享参数流形，导致跨领域常识、数学与代码表现退化的灾难性遗忘。

关于高效微调部署代价、LoRA 机理与 QLoRA 显存账本，串联 Adapter 含非线性激活无法合并而增加串行延迟，前缀调优挤占上下文窗口并增加键值读取，并联线性旁路 LoRA（$W' = W_0 + \frac{\alpha}{r} B A$）可在部署前原位合并为单一矩阵实现严格零额外推理延迟。LoRA 令 $A$ 随机初始化、$B = 0$，既确保第 0 步 $\Delta W = 0$ 等价基座，又使第 0 步对 $B$ 梯度非零而避开全零鞍点死锁。QLoRA 将只读主干按正态等概率分位点分块压为 4 比特 NF4，经双重量化将每参数存储压至约 4.127 比特（约 0.516 字节），计算时片上即时反量化为 BF16 而将梯度专一更新至 BF16 旁路并配分页优化器，使 70B 静态显存由全参 1120 GB、半精度 LoRA 142.56 GB 降至 38.67 GB（7B 降至 3.87 GB）。

关于前沿变体、模型合并与监督微调边界，DoRA 将权重拆分为可训幅度向量与归一化低秩方向矩阵以解除幅度方向强耦合，合并后仍保持零推理开销；LongLoRA 在训练期用半块平移的移位稀疏局部注意力将算力降至线性分块级，并额外解冻词嵌入层与归一化层以低成本扩展长窗口。参数空间无梯度合并中，TIES 对任务向量 $\tau_k = \theta_k - \theta_{\text{pre}}$ 依次执行保留前 $p\%$ 大幅值修剪、按代数和选举共识主符号、以及同号不相交均值三步操作（配合 DARE 高比例随机丢弃与 $1/(1-p)$ 重缩放），消除噪声累加与正负符号抵消。因纯模仿监督微调强迫拟合陌生事实易助长幻觉、存在曝光偏差且缺乏负样本抑制与全局偏好比较，后续必须衔接偏好对齐与强化学习后训练。

## 参考来源

- Long Ouyang 等，Training language models to follow instructions with human feedback，《Advances in Neural Information Processing Systems》（NeurIPS，2022 年），指令遵循监督微调与人类意图对齐三阶段后训练框架
- Chunting Zhou 等，LIMA, Less Is More for Alignment，《Advances in Neural Information Processing Systems》（NeurIPS，2023 年），超表面对齐假说以及指令微调数据质量与任务多样性实证分析
- Edward J. Hu 等，LoRA, Low-Rank Adaptation of Large Language Models，《International Conference on Learning Representations》（ICLR，2022 年），内在低维更新子空间、低秩线性旁路非对称初始化与零推理开销原位合并
- Tim Dettmers、Artidoro Pagnoni、Ari Holtzman 与 Luke Zettlemoyer，QLoRA, Efficient Finetuning of Quantized LLMs，《Advances in Neural Information Processing Systems》（NeurIPS，2023 年），4 比特分块正态浮点 NF4、双重量化与统一虚拟内存分页优化器
- Shih-Yang Liu 等，DoRA, Weight-Decomposed Low-Rank Adaptation，《Proceedings of the 41st International Conference on Machine Learning》（ICML，2024 年），权重幅度向量与低秩方向矩阵显式解耦微调
- Yukang Chen 等，LongLoRA, Efficient Fine-tuning of Long-Context Large Language Models，《International Conference on Learning Representations》（ICLR，2024 年），移位稀疏局部注意力与解冻词嵌入及归一化层的长上下文高效微调
- Prateek Yadav 等，TIES-Merging, Resolving Interference When Merging Models，《Advances in Neural Information Processing Systems》（NeurIPS，2023 年），与 Le Yu 等，Language Models are Super Mario, Absorbing Abilities from Homologous Models as a Free Lunch（ICML，2024 年，DARE），参数空间任务向量去符号冲突与随机稀疏重缩放模型合并
