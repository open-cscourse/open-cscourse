# 微调

经历数万亿词元自监督预训练的 700 亿参数因果自回归基座模型，已内化丰富的百科事实、多语言句法与代码结构，但直接向其输入祈使指令“请将下面这段摘要译为英文”，模型极易顺着网页试卷排版续写出“第二题，请将下面这段译为中文”。这一落差源于预训练始终在最大化原始互联网文档的下一词元条件似然，从未建立对话发言角色边界与遵循指令作答的交互契约。倘若直接在下游示范集上开展全参数微调（fine-tuning，在预训练基座权重之上利用目标领域或交互示范数据继续更新模型参数的过程），系统会立刻遭遇三重壁垒。沿用自适应矩估计权重衰减优化器（adaptive moment estimation with decoupled weight decay，简称 AdamW，独立维护一阶动量、二阶梯度平方均值与解耦比例权重收缩的自适应优化器）做混合精度训练时，每参数需常驻 16 字节静态显存，700 亿参数模型未计动态激活值便需 1120 GB 显存，超出单机 8 卡 80 GB 物理上限。在线上多租户部署时，为上百个行业客户各自保存并切换 140 GB 半精度全量权重同样带来高昂存储与带宽开销。此外，数千条窄域样本在缺乏通用语料约束时会剧烈扭曲预训练共享表征流形，诱发灾难性遗忘（catastrophic forgetting，模型在狭窄下游分布上大幅更新权重后丧失预训练通用常识与跨任务泛化能力的退化现象）。围绕如何以极低数据、显存与部署代价将续写基座转化为交互助手与领域专家，大模型微调沿精确界定监督信号、压缩低维更新子空间与无梯度参数融合三条脉络演进。

## 指令遵循监督微调、对话模板与响应掩码

自回归基座拟合的条件分布 $p_{\text{pre}}(x_{t+1} \mid x_{1:t})$ 忠实反映了网页与书籍的自然接续统计规律。由于原始网页中疑问句后面常跟着并列考题或论坛评论，基座模型缺少何时停止铺垫、何时直接作答的边界锚点。监督微调（supervised fine-tuning，简称 SFT，亦称指令微调 instruction tuning，在人工示范的指令与期望回复配对样本上最大化目标回复条件似然的有监督训练阶段）通过高质量交互轨迹施加意图响应监督，引导模型将预训练隐式知识投射到遵循人类指令作答的子分布之上[^624-instruct-sft]。

[^624-instruct-sft]: 多任务指令微调早期由 Jason Wei 等人的 FLAN（ICLR 2022）与 Victor Sanh 等人的 T0（ICLR 2022）验证；Long Ouyang 等人发表的 InstructGPT（NeurIPS 2022）确立了指令监督微调衔接强化学习后训练的现代对齐路线。

为了让一维自回归解码器准确区分系统规范、用户提问、助手回复与外部环境反馈，现代大模型普遍采用聊天标记语言（Chat Markup Language，简称 ChatML，在分词器词表中注册不可拆分的专用起止控制词元以界定发言角色与消息边界的序列封装协议）等结构化模板。每段消息以特殊词元 `<|im_start|>` 紧接角色名开启，以 `<|im_end|>` 收尾。工具调用（tool calling，模型按约定结构化语法输出外部函数名与参数并由宿主环境执行后回填结果的交互机制）与多轮对话共享同一套序列协议，如下所示。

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

模型判定需查询实时信息时，在首个助手段输出 `<tool_call>` 包裹的结构化参数并生成 `<|im_end|>` 暂停解码；宿主引擎捕获结束符后执行外部函数，将返回值封入 `<tool_response>` 块拼回序列末尾，再写入 `<|im_start|>assistant\n` 触发模型生成最终建议。

对上述序列执行监督微调时，若对全部 $T$ 个词元无差别计算交叉熵损失，模型会耗费容量去背诵固定系统设定、拟合用户随机提问措辞乃至死记某次接口偶然返回的气温数字，还易在推理错位时替用户伪造追问。因此指令微调严格实施响应掩码（response masking，亦称提示损失屏蔽 prompt loss masking，在前向传播保留完整上下文可见性而反向传播仅对助手输出词元计算损失与梯度的选择性监督机制）。记完整序列为 $x_{1:T}$，令有效计损集合 $\mathcal{I}_{\text{ans}} \subset \{1, \dots, T\}$ 仅收纳各轮助手实际生成的正文位置，包含 `<tool_call>` 指令、助手文本答复及各助手段末尾的结束符 `<|im_end|>`，而将系统提示、用户输入、工具返回值及预先拼入的 `<|im_start|>assistant\n` 引导头全部排除在外。单条序列损失写为

$$\mathcal{L}_{\text{SFT}}(\theta) = -\frac{1}{|\mathcal{I}_{\text{ans}}|} \sum_{t \in \mathcal{I}_{\text{ans}}} \log p_\theta(x_t \mid x_1, x_2, \dots, x_{t-1})$$

前向传播时，因果自注意力覆盖整条序列 $x_{1:T}$，确保助手位置无阻碍地读取前序设定、用户诉求与工具返回值；反向传播时，所有非助手生成位置 $t \notin \mathcal{I}_{\text{ans}}$ 的监督标签均置为忽略索引 $-100$，使其损失贡献及该处对数几率（logits，输出投影层在进入归一化指数函数 softmax 之前产生的未归一化词表得分向量）的反向梯度严格为零。把助手段末尾的 `<|im_end|>` 纳入 $\mathcal{I}_{\text{ans}}$ 同样关键，唯有对结束词元施加正监督，模型才能习得答完即停的终止边界，其数据流如下图所示。

![多轮对话与工具调用序列的前向因果自注意力全局读取路径，以及将非助手段标签置为 -100 以清零梯度的反向响应掩码机制。](fig/sft_masking.svg){width=92%}

下面的 `masked_sft_loss_and_grad` 函数展示了响应掩码下交叉熵损失与对数几率梯度的计算过程。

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

无论被屏蔽提示位置（`y == ignore_index`）的对数几率 `z` 如何波动，其输出梯度 `grads[t]` 恒为全零向量；落入 $\mathcal{I}_{\text{ans}}$ 的有效助手位置则按归一化残差 $(p_{t,i} - \mathbb{I}[i = y_t]) / |\mathcal{I}_{\text{ans}}|$ 回传梯度，驱动网络专一优化条件作答质量。

## 超表面对齐假说、序列打包偏差与全参微调壁垒

围绕监督微调所需的数据规模与分布特征，周川（Chunting Zhou）等人在 LIMA 研究中提出了超表面对齐假说（Superficial Alignment Hypothesis，认为大模型的世界知识与推理能力主要在预训练阶段习得，监督微调仅需少量高纯净度示范即可对齐输出格式与交互子分布的理论假说）[^624-lima]。实验在 650 亿参数基座上仅用 1000 条人工精选、行文严谨且覆盖多元任务的示范做微调，其开放域对话胜率便超越了数万条粗放众包带噪数据训练的模型。现代指令数据工程据此确立了三条准则，第一是严苛去重并剔除逻辑含糊或充斥套话的低质回复，第二是均衡覆盖编程、数学、结构化抽取、多轮追问与工具调用等多元意图，第三是在垂直领域微调中混入一定比例通用高质量指令以维持基础交互泛化性。

[^624-lima]: Chunting Zhou 等人于 2023 年发表《LIMA: Less Is More for Alignment》（NeurIPS 2023），论证了微调示范数据的纯净度与任务多样性远比单纯堆砌样本数量更为关键。

在批处理训练中，不同指令回复的长度跨度悬殊（简短工具调用仅约 20 词元，深度综述或长代码生成可达 2000 词元）。为消除填充浪费，训练框架普遍采用序列打包（sequence packing，将多条长短不一的样本首尾拼接进同一固定长度窗口并用块对角因果注意力掩码隔离跨样本注意力的批处理技术）。然而在响应掩码下，损失归约口径会显著扭曲长短任务的梯度比重。设单个打包批次拼入 $M$ 条样本，第 $m$ 条含 $n_m$ 个有效助手词元，各有效词元负对数似然为 $\ell_{m,t}$，词元级平均 $\mathcal{L}_{\text{tok}}$ 与样本级平均 $\mathcal{L}_{\text{seq}}$ 分别写为

$$\mathcal{L}_{\text{tok}} = \frac{\sum_{m=1}^{M} \sum_{t=1}^{n_m} \ell_{m,t}}{\sum_{m=1}^{M} n_m}, \qquad \mathcal{L}_{\text{seq}} = \frac{1}{M} \sum_{m=1}^{M} \left(\frac{1}{n_m} \sum_{t=1}^{n_m} \ell_{m,t}\right)$$

假设窗口内拼入 1 条 2000 词元的长回复与 10 条各 20 词元的短工具调用，总有效词元为 $2200$。采用词元级平均 $\mathcal{L}_{\text{tok}}$ 时，单条长文独占 $2000 / 2200 \approx 90.9\%$ 的梯度权重，严重稀释简短格式指令；采用样本级平均 $\mathcal{L}_{\text{seq}}$ 时，长文内部单个词元的权重又被压低至短样本单词元的 $20 / 2000 = 1\%$，既削弱长文后半段局部监督，又因各数据并行卡每步随机拼入的条数 $M$ 波动而放大跨卡梯度方差。工业训练常改用全局固定窗口的期望有效词元常数做跨卡统一归一化，或按长度幂次 $n_m^{-\gamma}$（$\gamma \in [0.5, 0.7]$）折中加权。序列打包偏差与全参微调双重壁垒如下图所示。

![多样本序列打包在词元级与样本级归约下的长短任务梯度失衡对比，以及 700 亿参数模型全参数微调面临的 1120 GB 静态显存与灾难性遗忘双重壁垒。](fig/packing_forgetting.svg){width=92%}

即便校准了数据与归约偏差，百亿级基座上的全参数微调仍受制于显存与遗忘双重壁垒。在静态显存上，混合精度 AdamW 需为每参数常驻 2 字节脑浮点 16 位格式（brain floating point 16，简称 BF16，保留 8 位指数与 7 位尾数以兼顾宽动态范围与半精度带宽的浮点表示）工作权重、2 字节 BF16 梯度，以及防止微小更新舍入归零的 4 字节单精度浮点（single-precision floating-point，简称 FP32，占 4 字节的 32 位标准浮点数）主权重副本、4 字节 FP32 一阶动量与 4 字节 FP32 二阶矩，合计每参数固定消耗 16 字节。700 亿参数模型仅静态状态便达 $7 \times 10^{10} \times 16\text{ B} = 1120\text{ GB}$（70 亿参数模型亦需 $112\text{ GB}$），且每个下游租户还需单独存储 140 GB 半精度完整检查点。在知识保持上，预训练参数流形高度耦合，数千条窄域样本上的全参多轮更新会推离原始参数盆地，引发窄域指标上升而通用常识、数学与代码能力大幅退化的灾难性遗忘。调低学习率、限制 1 至 3 个训练轮次或附加二范数锚定项 $\frac{\mu}{2}\|\theta - \theta_{\text{pre}}\|_2^2$ 虽可缓和遗忘，却无法卸下每参数 16 字节的显存包袱与多副本存储负担。

## 参数高效微调谱系与低秩适配原理

冻结 $99\%$ 以上的预训练主干参数 $W_0$、不为其分配梯度与优化器状态，仅训练极少量可插拔增量参数，能够同时打破显存高墙、压缩多租户存储并锚定预训练通用流形，这一路线统称为参数高效微调（parameter-efficient fine-tuning，简称 PEFT，冻结绝大部分预训练权重而仅优化极小比例增量参数以兼顾低显存训练与轻量多租户部署的微调范式）。

早期参数高效微调包含三类代表结构[^624-early-peft]。第一类是串联瓶颈适配器（adapter tuning，简称 Adapter，在子层输出之后串联插入降维投影、非线性激活与升维残差跳跃连接的瓶颈模块），计算式为 $h \leftarrow h + W_{\text{up}}\sigma(W_{\text{down}} h)$；由于中间夹有非线性激活 $\sigma$ 而无法折叠回原线性矩阵，它加深了串行计算路径，在线上小批量解码时引入不可消除的额外核函数延迟。第二类涵盖前缀调优（prefix-tuning，在每层自注意力键值序列前端拼接 $L_p$ 个可训练连续虚拟词元向量的软提示方法）与提示调优（prompt tuning，仅在输入词嵌入前端拼接连续提示向量的简化方法）；虚拟前缀直接挤占有效上下文窗口，每步解码均需额外读取前缀键值缓存，且小样本收敛较慢。第三类是偏置微调（bias-term fine-tuning，简称 BitFit，仅解冻网络原有的一维偏置向量的极简方法），虽无推理开销，但参数占比不足 $0.1\%$ 导致复杂任务表征受限，且 Llama 等现代架构已普遍去除线性层与归一化层偏置。三类结构的推理路径对比如下图所示。

[^624-early-peft]: 串联 Adapter 由 Neil Houlsby 等人提出（ICML 2019）；Prefix-Tuning 由 Xiang Lisa Li 与 Percy Liang 提出（ACL 2021），Prompt Tuning 由 Brian Lester 等人提出（EMNLP 2021）；BitFit 由 Elad Ben Zaken 等人提出（ACL 2022）。

![串联瓶颈 Adapter、软提示前缀调优与并联低秩适配 LoRA 三类参数高效微调结构的计算路径及线上推理开销对比。](fig/peft_comparison.svg){width=92%}

为兼顾低训练显存、充足表征容量与线上严格零额外延迟，阿门·阿加贾尼扬（Armen Aghajanyan）等人通过随机投影实验揭示，预训练模型在适配下游任务时具有极低的内在秩（intrinsic rank，高维参数空间中达到目标下游任务饱和性能所需的最低有效更新子空间维数）。胡智杰（Edward J. Hu）等人据此提出低秩适配（Low-Rank Adaptation，简称 LoRA，在冻结线性层旁并联一对纯线性降维与升维低秩矩阵参数化权重增量且支持部署前原位合并的微调方法）[^624-lora]。

[^624-lora]: 下游微调的内在低维子空间性质由 Armen Aghajanyan 等人证实（ACL 2021）；Edward J. Hu 等人据此提出 LoRA（《LoRA: Low-Rank Adaptation of Large Language Models》，ICLR 2022）。

针对任意预训练线性层权重 $W_0 \in \mathbb{R}^{d_{\text{out}} \times d_{\text{in}}}$，LoRA 彻底冻结 $W_0$，在其旁并联由降维矩阵 $A \in \mathbb{R}^{r \times d_{\text{in}}}$ 与升维矩阵 $B \in \mathbb{R}^{d_{\text{out}} \times r}$ 构成的纯线性旁路，其中秩 $r \ll \min(d_{\text{in}}, d_{\text{out}})$（典型值 $r \in \{8, 16, 64\}$），训练期前向计算为

$$y = W' x = W_0 x + \frac{\alpha}{r} B (A x)$$

式中 $\alpha > 0$ 为常数缩放超参数。其训练态与部署态的转换机理如下图所示。

![LoRA 训练期冻结主干并联非对称初始化低秩旁路的破鞍点梯度机制，以及部署期离线原位相加合并实现零额外推理延迟与多租户插件热切换的原理。](fig/lora_mechanics.svg){width=92%}

该设计依托三项核心机理。第一项是非对称零扰动初始化与破鞍点机制。微调第 0 步须满足 $\Delta W = \frac{\alpha}{r} B A = 0$ 以严格等价于原始基座 $W_0$，防止随机噪声冲击深层激活。但若将 $A, B$ 同时置零，记输出端上游梯度为 $g_y = \frac{\partial \mathcal{L}}{\partial y}$，由链式法则求得偏导数

$$\frac{\partial \mathcal{L}}{\partial B} = \frac{\alpha}{r} g_y (A x)^\top, \qquad \frac{\partial \mathcal{L}}{\partial A} = \frac{\alpha}{r} (B^\top g_y) x^\top$$

两项梯度将在第 0 步同时退化为零矩阵，参数恒为零而无法启动更新。LoRA 因此令 $A$ 按零均值高斯分布 $A_{k,j} \sim \mathcal{N}(0, \sigma^2)$ 随机初始化、令 $B$ 严格全零初始化（$B = 0$）。第 0 步前向因 $B = 0$ 故输出精确等于 $W_0 x$；第 0 步反向因瓶颈激活 $A x \neq 0$，矩阵 $B$ 立即获得非零梯度并在首步更新后脱离零点，自第 2 步起 $A$ 与 $B$ 全面协同更新。

第二项是缩放系数 $\frac{\alpha}{r}$ 与全线性层挂载策略。除以 $r$ 抵消了更改秩 $r$ 时内积求和项数变动引起的输出尺度漂移，使调整 $r$ 时无需重新搜索学习率；而在 $r \ge 64$ 的大秩场景下，$r$ 项随机内积之和的标准差按 $\sqrt{r}$ 增长，秩稳定低秩适配（rank-stabilized LoRA，简称 rsLoRA，将缩放系数改为 $\alpha / \sqrt{r}$ 以在大秩设定下维持激活与梯度方差稳定的改进方案）可避免大秩梯度衰减。消融实验同时表明，固定总可训参数量时，把较小的秩全面挂载到变换器全部线性投影层（注意力 $W_q, W_k, W_v, W_o$ 及前馈网络门控、升维与降维矩阵）显著优于仅在 $W_q, W_v$ 上堆砌大秩。

第三项是部署期原位线性合并与多租户插件复用。因旁路无非线性激活，训练结束后离线执行矩阵加法 $W_{\text{merged}} = W_0 + \frac{\alpha}{r} B A$ 原位覆盖保存，线上单任务推理计算图与基座完全一致，达成严格零额外延迟与零额外显存；多租户并发服务时亦可只常驻单份共享基座 $W_0$，按请求动态叠加仅数十兆字节的 $(B_i, A_i)$ 插件。下面的 `lora_forward`、`lora_merge` 与 `lora_b_zero_step_grad` 函数展示了旁路前向、原位合并及首步破鞍点梯度计算。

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

半精度 LoRA 虽把 700 亿参数模型的梯度与优化器状态压至约 2.56 GB（按 1.6 亿可训参数乘 16 字节计），但冻结主干 $W_0$ 若以 16 比特 BF16（每参数 2 字节）常驻显存，光存放只读主干仍需 140.00 GB，合计 142.56 GB 静态显存依然超出单张 80 GB 或 48 GB 显卡容量。鉴于冻结主干 $W_0$ 全程只读、不接受微小梯度写入，蒂姆·德特默斯（Tim Dettmers）等人提出量化低秩适配（Quantized LoRA，简称 QLoRA，将只读主干压缩存储为 4 比特分位浮点并在算子执行时于片上即时反量化为 16 比特与半精度旁路协同训练的高效微调方法）[^624-qlora]，将静态显存再削减近四分之三，其架构与 700 亿参数显存账本如下图所示。

[^624-qlora]: QLoRA 由 Tim Dettmers 等人于 2023 年提出（《QLoRA: Efficient Finetuning of Quantized LLMs》，NeurIPS 2023），首次在单张 48 GB 显卡上实现了 650 亿参数大模型的无损指令微调。

![QLoRA 将只读主干以 4 比特 NF4 加双重量化驻留显存并在片上即时反量化为 BF16 计算的架构，以及 700 亿参数模型三类微调模式的静态显存对比。](fig/qlora_memory.svg){width=92%}

QLoRA 由三项协同设计支撑。第一项是 4 比特正态浮点（4-bit NormalFloat，简称 NF4，按标准正态分布等概率分位点划分 16 个非均匀量化码字以最小化正态权重重构误差的浮点格式）。预训练权重天然近似服从零均值正态分布，零点附近稠密而双尾稀疏，均匀 4 比特整数量化（INT4）会在零值密集区损失分辨率。NF4 将标准正态累积分布函数切分为等概率的 16 个分位区间并显式对齐精确零值，在 $[-1, 1]$ 内定出信息论最优的 16 个非均匀码本；为隔离极端离群值，每连续 $B_q = 64$ 个权重划为独立小块，提取块内最大绝对值 $c_1$ 归一化后再查表存为 4 比特索引。

第二项是双重量化（Double Quantization，简称 DQ，对分块量化产生的一级缩放常数再次分组执行 8 比特二级量化以摊薄元数据显存占用的压缩技术）。若每 64 个权重存一个 32 比特 FP32 缩放常数 $c_1$，元数据开销达 $32 / 64 = 0.5\text{ bit}$/参数。双重量化以每 $G_q = 256$ 个一级常数为一组提取二级 FP32 缩放因子 $c_2^{\text{FP32}}$，将一级常数压为 8 比特浮点 $c_1^{\text{FP8}}$，使每参数均摊静态位数降至

$$b_{\text{NF4+DQ}} = 4 + \frac{8}{64} + \frac{32}{64 \times 256} \approx 4.127\text{ bit}$$

折合每参数仅约 $0.516$ 字节，元数据开销锐减约 $75\%$。

第三项是存储计算精度分离与分页优化器（Paged Optimizers，利用统一虚拟内存在长序列激活峰值时将优化器状态页透明换出至主机内存并在更新步按需换回的内存管理机制）。核函数在前反向矩阵乘时于片上缓存将 NF4 权重块即时反量化为 BF16，算完即释放临时块，全部反向梯度汇入原生 BF16 精度的 $(A, B)$ 旁路（离线导出合并矩阵时须先将主干反量化回 16 比特再加 $\frac{\alpha}{r} B A$，或采用量化感知低秩初始化 LoftQ 在训练前通过交替奇异值分解令低秩初值主动补偿主干量化残差）。分页优化器则防止偶发长序列激活峰值引发显存溢出。下面的 `estimate_finetune_memory_bytes` 函数核算了三种微调模式的静态训练显存字节数。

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

下表对比了 70 亿参数（设 LoRA 可训参数 1600 万）与 700 亿参数（设 LoRA 可训参数 1.6 亿）模型在十进制吉字节口径（$1\text{ GB} = 10^9\text{ B}$）下的静态训练显存。QLoRA 将 700 亿模型静态显存压至 38.67 GB、70 亿模型压至 3.87 GB，使单张专业卡或消费级显卡足以微调百亿级大模型。

| 微调模式 | 主干存储格式与每参数开销 | 可训练参数与优化器开销 | 70 亿参数静态显存 | 700 亿参数静态显存 | 典型硬件配置需求 |
|---|---|---|---|---|---|
| 全参数混合精度微调 | 全部主干可训（2 B 工作权重） | 100% 参数 $\times$（2 B 梯度 + 12 B AdamW） | 112.00 GB | 1120.00 GB | 多机多卡高速互联集群 |
| 半精度主干 LoRA | 冻结 BF16 主干（2.00 B/参数） | 约 0.23% 旁路参数 $\times$ 16 B | 14.26 GB | 142.56 GB | 7B 单张 24 GB 卡；70B 双 80 GB 卡 |
| NF4 双重量化 QLoRA | 冻结 NF4+DQ 主干（约 0.516 B/参数） | 约 0.23% BF16 旁路参数 $\times$ 16 B | 3.87 GB | 38.67 GB | 7B 消费级单卡；70B 单张 48/80 GB 卡 |

## 幅度方向解耦、长窗口扩展与参数空间模型合并

面向高难度推理、极低秩预算与十万词元级长上下文扩展，前沿研究沿参数结构解耦、移位稀疏长窗口微调与无梯度模型合并三个方向进一步弥合了高效微调与全参微调的差距。

在权重结构解耦上，全参数微调能够灵活让神经元权重的模长幅度增减与方向旋转呈负相关独立调节，而标准 LoRA 将两者捆绑在 $\frac{\alpha}{r} B A$ 内导致幅度与方向呈僵硬正相关变动。刘诗洋（Shih-Yang Liu）等人提出权重分解低秩适配（Weight-Decomposed Low-Rank Adaptation，简称 DoRA，按输出通道将权重显式拆解为独立可训的一维幅度向量与挂载低秩旁路的归一化方向矩阵的微调方法）[^624-dora-pissa]，定义合成权重为

$$W' = m \odot \frac{W_0 + \frac{\alpha}{r} B A}{\left\|W_0 + \frac{\alpha}{r} B A\right\|_c}$$

其中 $m \in \mathbb{R}^{d_{\text{out}}}$ 为一维可训幅度向量，$\|\cdot\|_c$ 计算各输出通道行向量的欧几里得二范数。初始取 $B = 0$ 且 $m_i = \|(W_0)_{i,:}\|_2$ 即可精确还原 $W_0$；开销不足 $0.01\%$ 的幅度向量独立接管模长伸缩，释放低秩旁路专注单位球面方向旋转，训练后离线合并为单一矩阵 $W'$ 仍保持零推理延迟。下面的 `dora_merge_and_forward` 函数展示了该解耦合成与前向过程。

[^624-dora-pissa]: DoRA 由 Shih-Yang Liu 等人提出（ICML 2024 Oral）；主奇异值初始化 PiSSA 由 Fanxu Meng 等人提出（NeurIPS 2024）；动态秩剪枝 AdaLoRA 由 Qingru Zhang 等人提出（ICLR 2023）；梯式旁路微调 LST 由 Yi-Lin Sung 等人提出（NeurIPS 2022）。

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

谱空间与侧边结构还衍生出三项互补机制。主奇异值与奇异向量适配（Principal Singular values and Singular vectors Adaptation，简称 PiSSA，提取预训练矩阵前 $r$ 个最大主奇异分量初始化可训旁路并冻结窄分布残差矩阵的方法）使微调从首步起沿主能量方向加速收敛。自适应低秩适配（Adaptive LoRA，简称 AdaLoRA，将增量参数化为奇异值三元组 $P \Lambda Q$ 并按重要性得分动态剪枝次要奇异值的方法）自动将有限秩预算集中给中高层值投影与前馈层。梯式旁路微调（Ladder Side-Tuning，简称 LST，在冻结主干外侧架设轻量并行子网单向读取中间激活的架构）则让反向梯度完全绕开庞大主干，免除了主干反向传播所需的中间激活显存。

在超长上下文扩展上，为攻克十万词元级微调的 $\mathcal{O}(T^2)$ 自注意力算力瓶颈，陈玉康（Yukang Chen）等人提出长上下文低秩适配（LongLoRA，结合训练期移位稀疏局部注意力与词嵌入层及归一化层解冻以低成本扩展上下文窗口的微调方法）[^624-longlora]。训练期启用移位稀疏注意力（Shifted Sparse Attention，简称 $\text{S}^2$-Attn，将长序列切分为长度为 $w$ 的局部块，令半数注意力头在原位块内计算、另半数头将分块边界平移 $w / 2$ 跨界桥接的近似注意力机制），把注意力训练算力压至线性分块级 $\mathcal{O}(T \cdot w)$，推理时可直接无缝切回标准全局稠密注意力；同时额外全量解冻参数极少的词嵌入层与均方根层归一化（Root Mean Square Layer Normalization，简称 RMSNorm，仅按激活均方根缩放的轻量归一化层）以校准长序列分布漂移。DoRA 解耦与 LongLoRA 移位注意力的结构如下图所示。

[^624-longlora]: LongLoRA 由 Yukang Chen 等人提出（《LongLoRA: Efficient Fine-tuning of Long-Context Large Language Models》，ICLR 2024）。

![DoRA 将权重拆解为可训幅度向量与通道归一化低秩方向矩阵的结构，以及 LongLoRA 通过两组平移半块的局部注意力头跨界传递长序列信息的机制。](fig/dora_longlora.svg){width=92%}

当多个团队从同一预训练检查点 $\theta_{\text{pre}}$ 出发分别微调出数学专家 $\theta_{\text{math}}$、代码专家 $\theta_{\text{code}}$ 与对话专家 $\theta_{\text{chat}}$ 时，参数空间模型合并（model merging，依托同源微调模型位于同一线性连通低损失盆地的几何性质，无需训练数据与反向梯度更新，直接通过权重代数运算融合多项专长的技术）提供了零训练算力的聚合路径[^624-merging]。加布里埃尔·伊利亚尔科（Gabriel Ilharco）等人的任务算术（Task Arithmetic，将微调权重与共同基座之差定义为任务向量并通过线性加减合成或擦除特定能力的方法）记任务向量为 $\tau_k = \theta_k - \theta_{\text{pre}}$，按 $\theta_{\text{pre}} + \sum_{k=1}^{K} \lambda_k \tau_k$ 线性叠加技能。但当专家数 $K \ge 3$ 时，朴素相加会遭遇两重干扰，一是各向量逾 $80\%$ 的微小随机噪声累加掩盖有效增量，二是同坐标正负符号相反引发拉锯抵消（如 $+0.80, +0.60, -0.50$ 朴素平均被拉低至 $+0.30$）。普拉蒂克·亚达夫（Prateek Yadav）等人的修剪选符号合并（Trim, Elect Sign, and Merge，简称 TIES-Merging，依次执行幅值修剪、坐标主符号选举与同号不相交均值三步净化以消除参数冲突的合并算法）化解了这两类干扰，流程如下图所示。

[^624-merging]: 任务算术（Task Arithmetic）由 Gabriel Ilharco 等人提出（ICLR 2023）；TIES-Merging 由 Prateek Yadav 等人提出（NeurIPS 2023）；随机丢弃重缩放 DARE 由 Le Yu 等人提出（ICML 2024）。

![TIES 模型合并对同源任务向量依次执行幅值修剪去噪、按代数和选举共识主符号以及仅对同号分量求均值的三步无梯度融合流程。](fig/ties_merging.svg){width=92%}

TIES 第一步仅保留各任务向量绝对值前 $p\%$（常取 $20\%$）的显著增量并将微小噪声归零得 $\hat{\tau}_k$；第二步按各坐标代数和 $S_j = \sum_{k=1}^{K} \hat{\tau}_{k,j}$ 选出总幅值占优的共识主符号 $\gamma_j = \operatorname{sgn}(S_j)$；第三步剔除反向冲突项与零项，仅对满足 $\gamma_j \cdot \hat{\tau}_{k,j} > 0$ 的同号专家求平均（前述示例剔除 $-0.50$ 后平均 $+0.80$ 与 $+0.60$ 得 $+0.70$），再加回 $\theta_{\text{pre}} + \lambda \overline{\tau}$。下面的 `ties_merge_task_vectors` 函数实现了该流程。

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

与之互补的随机丢弃重缩放（Drop And REscale，简称 DARE，对任务向量以高概率 $p \in [0.90, 0.99]$ 独立执行伯努利随机置零并乘以 $(1 - p)^{-1}$ 做无偏重缩放的稀疏预处理算法）利用期望不变性 $\mathbb{E}[\tilde{\tau}_k^\top h] = \tau_k^\top h$，在单模型随机舍弃九成增量坐标而保持性能无损的同时，将多专家非零坐标碰撞概率压低一个数量级以上，常与 TIES 串联使用。

从对话响应掩码到 LoRA、QLoRA、DoRA 与无梯度任务向量合并，微调技术高效完成了从续写基座到指令助手的格式激发与领域适配，但纯模仿式的词元最大似然仍留有三道固有边界。第一，当微调集包含超出预训练知识储备的陌生事实时，强迫拟合标准答案会训练模型在缺乏内部事实支撑时依然输出笃定陈述，加剧幻觉（hallucination，语言模型以流畅自信语气编造违背事实或缺乏依据内容的现象）。第二，训练期依赖教师强制（teacher forcing，每步始终将真实参考前缀送入解码器的监督方式），而线上长链条生成须自回归消费自身采样输出，微小偏差累积会引发曝光偏差（exposure bias，训练期以无误差真实前缀为条件而推理期暴露于自身累积误差之下的分布失配现象），缺乏中途自我纠错能力。第三，交叉熵仅单向推高唯一参考文本的概率，缺乏对近似却暗藏安全隐患或逻辑错误候选的负反馈抑制，也难以在诚实拒答、安全性与复杂多步推理探索间做序列级全局权衡，这直接引出了下一小节对齐与强化学习后训练。

## 参考来源

| 来源文献与报告 | 作者与年份 | 核心贡献与对应知识点 |
|---|---|---|
| Training Language Models to Follow Instructions with Human Feedback (*NeurIPS*) | Long Ouyang, Jeffrey Wu, Xu Jiang 等（2022） | 确立指令遵循监督微调衔接人类反馈强化学习的现代大模型后训练对齐路线 |
| LIMA, Less Is More for Alignment (*NeurIPS*) | Chunting Zhou, Pengfei Liu, Puxin Xu 等（2023） | 提出超表面对齐假说，实证少量高纯净度与高任务多样性示范优于大规模带噪众包数据 |
| Parameter-Efficient Transfer Learning for NLP (*ICML*)；Prefix-Tuning (*ACL*)；Intrinsic Dimensionality (*ACL*) | Neil Houlsby 等（2019）；Xiang Lisa Li, Percy Liang（2021）；Armen Aghajanyan 等（2021） | 提出串联瓶颈 Adapter 与前缀调优，并揭示预训练大模型下游适配的低维内在秩性质 |
| LoRA, Low-Rank Adaptation of Large Language Models (*ICLR*) | Edward J. Hu, Yelong Shen, Phillip Wallis 等（2022） | 提出并联线性低秩旁路、非对称零扰动破鞍点初始化以及部署期零额外延迟原位合并 |
| QLoRA, Efficient Finetuning of Quantized LLMs (*NeurIPS*) | Tim Dettmers, Artidoro Pagnoni, Ari Holtzman, Luke Zettlemoyer（2023） | 提出 4 比特分块正态浮点 NF4、双重量化缩放常数与统一虚拟内存分页优化器 |
| DoRA, Weight-Decomposed Low-Rank Adaptation (*ICML*)；PiSSA (*NeurIPS*)；AdaLoRA (*ICLR*) | Shih-Yang Liu 等（2024）；Fanxu Meng 等（2024）；Qingru Zhang 等（2023） | 提出权重幅度向量与低秩方向矩阵显式解耦、主奇异值初始化以及动态奇异值秩剪枝 |
| LongLoRA, Efficient Fine-tuning of Long-Context Large Language Models (*ICLR*) | Yukang Chen, Shengju Qian, Haotian Tang 等（2024） | 提出训练期半块平移的移位稀疏局部注意力与解冻词嵌入及归一化层的长窗口微调方案 |
| Editing Models with Task Arithmetic (*ICLR*)；TIES-Merging (*NeurIPS*)；DARE (*ICML*) | Gabriel Ilharco 等（2023）；Prateek Yadav 等（2023）；Le Yu 等（2024） | 建立参数空间任务向量代数框架，提出幅值修剪与共识主符号去冲突合并及随机丢弃重缩放 |
