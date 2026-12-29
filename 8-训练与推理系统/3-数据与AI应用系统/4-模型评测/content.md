# 模型评测

在大语言模型从预训练走向复杂生产应用的全链路中，判断生成结果优劣的评测标尺同时面临统计失耦、语料污染与裁判偏置三重困境。千亿参数预训练阶段，保留验证集上的交叉熵损失与词元困惑度虽能平滑追踪算力缩放趋势，却常在能力涌现阈值附近同下游指令遵循、代码执行与多步推理准确率脱钩，跨异构词表横向比对时甚至会因分词压缩率差异给出完全颠倒的优劣排序。静态公开题库一经发布，网络博客中的同构改写与题解拆解极易混入海量预训练语料，使榜单得分在刷榜过拟合中迅速饱和。进入无唯一标准答案的开放式生成场景后，双盲真人盲测耗资高昂且周期漫长，改用前沿大模型充当自动裁判又自带位置偏置、冗长偏置与自恋偏置。即便候选模型闯过全部离线关卡，部署到千万级并发生产环境后仍可能因长尾口语噪声、多轮错误累积、尾延迟截断与低比特量化数值偏差而滑坡。唯有沿跨词表概率归一化、沙箱动态抗污染、配对显著性推断、反事实裁判消偏直至渐进灰度漂移回流逐层铸造客观标尺，研发迭代与线上服务才能获得可靠的决策锚点。

## 跨词表概率归一化与封闭基准协议

最底层的离线基准测试（benchmark evaluation，在受控输入与固定协议下可重复测量模型能力边界的离线定量评估机制）直接度量自回归模型对保留语料的概率预测紧致度。设一段洁净保留文本被子词分词器（tokenizer，按预训练词表将原始文本切分为离散编号序列的前处理模块）切分为长度为 $T$ 的词元序列 $w_{1:T}$，参数为 $\theta$ 的模型在图形处理器（graphics processing unit，简称 GPU，拥有数千并行计算核心与高带宽显存的加速芯片）上按链式法则算出联合对数似然 $\sum_{t=1}^T \ln P_\theta(w_t \mid w_{<t})$。平均每词元交叉熵损失（cross-entropy loss，度量预测分布相对真实文本分布的平均信息编码代价，单位为奈特 nats）与困惑度（perplexity，简称 PPL，表征模型每步预测下一词元时面临的等效均匀候选分支数）定义为

$$H_{\text{tok}} = -\frac{1}{T} \sum_{t=1}^{T} \ln P_\theta(w_t \mid w_{<t}), \qquad \text{PPL} = \exp(H_{\text{tok}})$$

若测得 $\text{PPL} = 8.0$，意味着模型每一步的平均不确定度等价于在 8 个等概率候选词元中均匀猜测。在同一预训练家族内部固定词表对比不同参数规模或训练步数的检查点时，交叉熵与 PPL 严格单调对应，是追踪收敛效率的灵敏仪表。

一旦跨不同模型家族横向对比，直接比较每词元 PPL 就会落入分母失配陷阱。分母 $T$ 由分词器词表规模决定，早期基座多采用 32000 词表的字节对编码（byte-pair encoding，简称 BPE，按高频相邻字节或字符对迭代合并构造词表的分词算法），而现代多语种与代码基座普遍扩容至 128000 至 256000 词表。大词表将常见长单词、中文词组与代码缩进打包为单词元，使同一文档切出的总词元数 $T$ 显著缩短，同时令每步分类空间成倍扩大、单步预测熵升高，导致对整篇文档赋予更高真实联合概率的强模型在每词元 PPL 上反而高于小词表弱模型。

消除词表压缩率假象的标准做法，是将文档总负对数似然 $\mathcal{L}_{\text{nats}} = T \ln \text{PPL}$ 改用与分词器无关的原始文本物理字节数 $B$ 归一化并换底为香农信息比特，得到每字节比特数（bits-per-byte，简称 BPB，衡量模型对原始字节流做理想算术编码时平均每字节所需的理论比特数）

$$\text{BPB} = \frac{\mathcal{L}_{\text{nats}}}{B \ln 2} = \frac{T}{B} \cdot \frac{\ln \text{PPL}}{\ln 2}$$

式中 $B$ 为原始 UTF-8 字节总数，$B / T$ 为每词元字节承载率。由于同一测试文件的 $B$ 对所有模型恒定，BPB 实现了跨任意词表乃至跨无分词架构的公平对比，如下图所示。

![同一份保留语料在异构词表模型下因词元分母不同引发困惑度倒挂并由恒定原始字节分母恢复真实压缩率排序的机理。](fig/bpb_tokenizer_norm.svg){width=94%}

下列函数由总负对数似然、词元数与原始 UTF-8 字节数同步算出 PPL 与 BPB。

```python
def compute_bpb_and_ppl(
    total_nll_nats: float, num_tokens: int, num_utf8_bytes: int
) -> dict[str, float]:
    """由总负对数似然（奈特）计算每词元困惑度 PPL 与跨词表可比的每字节比特数 BPB。"""
    if num_tokens <= 0 or num_utf8_bytes <= 0 or total_nll_nats < 0.0:
        raise ValueError("词元数与字节数必须为正整数且负对数似然非负")
    nll_per_token = total_nll_nats / num_tokens
    ppl = math.exp(nll_per_token)
    bpb = total_nll_nats / (num_utf8_bytes * math.log(2.0))
    return {
        "nll_per_token": nll_per_token,
        "ppl": ppl,
        "bytes_per_token": num_utf8_bytes / num_tokens,
        "bpb": bpb,
    }
```

取一段 $B = 400000\text{ B}$ 的多语种保留语料核算，32000 词表的模型 A 切出 $T_A = 125000$ 个词元（$3.20\text{ B}$ 每词元），总负对数似然 $\mathcal{L}_A = 237500$ 奈特，每词元交叉熵 $1.900$ 奈特，$\text{PPL}_A = e^{1.900} \approx 6.69$；128000 词表的模型 B 切出 $T_B = 100000$ 个词元（$4.00\text{ B}$ 每词元），总负对数似然降至 $\mathcal{L}_B = 215000$ 奈特，每词元交叉熵 $2.150$ 奈特，$\text{PPL}_B = e^{2.150} \approx 8.58$。按 PPL 评判会误判模型 B 退化；换算为 BPB 后，模型 A 为 $0.8566\text{ bit/B}$，模型 B 降至 $0.7754\text{ bit/B}$，准确反映出模型 B 对整段文本赋予了高出 $e^{22500}$ 倍的联合似然。

在连续概率之上，评测学科知识广度普遍采用封闭式多选题基准，代表如涵盖 57 个学科的大规模多任务语言理解基准（Massive Multitask Language Understanding，简称 MMLU，横跨人文理工医法的四选一知识推理题集）。多选题在实现上分为两套协议，同一模型在两套协议下的得分常相差 5 至 10 个百分点。第一套是对数似然打分（log-probability scoring，跳过采样解码而直接比对各候选选项条件对数概率高低的协议），常用于纯预训练基座，但受表面形式竞争（surface form competition，同一答案的概率质量被 `" A"`、`"A"` 与 `"(A)"` 等多个词面变体分流的效应）及选项长度偏差制约，工程上衍生出按词元平均、按 UTF-8 字节平均与扣除空上下文先验 $\ln P_\theta(\text{option} \mid \text{empty})$ 等归一化变体。第二套是自由生成抽取打分（generative extraction，允许模型按对话模板生成完整推演文本再由规则提取最终选项的协议），广泛用于指令与推理模型。模型可展开思维链（chain-of-thought，简称 CoT，在给出结论前显式生成多步中间推理步骤的生成模式）动用测试时算力，但对提示措辞、少样本示例（few-shot examples，前置在测试题中供模仿格式的示范问答对）顺序以及下游抽取正则表达式（regular expression，按字符模式规则提取目标子串的匹配式）高度敏感。Leo Gao 等为此开发了统一评测框架 `lm-evaluation-harness`[^834-gao-harness-2023]，用版本化声明式配置严格锁定提示模板哈希、随机种子、归一化口径与抽取正则，确立了封闭基准横向可复现比对的标准。

## 沙箱执行验证与动态时间窗抗污染

进入竞赛数学与程序合成领域（如 HumanEval、MBPP、MATH 与 AIME）后，同一题目存在无数种控制流或代数变形等价的合法解答，静态字符串匹配不再适用，评测升级为执行验证（execution-based verification，将生成结果送入编译器、单元测试引擎或符号代数器检验功能等价性的验证机制）。生成代码被投递至网络隔离、只读挂载且限制系统调用与内存配额的中央处理器（central processing unit，简称 CPU，负责通用逻辑控制与沙箱进程隔离的主处理器）容器沙箱内编译运行隐藏单元测试集，数学解答则经符号代数解析器校验等价闭式解。

解码计分上，单次贪心解码（greedy decoding，在温度 $T = 0$ 下每步固定取最大概率词元的解码策略）在关键分支面临对数概率仅差 $10^{-4}$ 的候选词元时，极易因不同显卡归约次序的微小浮点差异引发千字推理链分叉抖动。Mark Chen 等在 Codex 研究中确立了正温度多次独立采样配合超几何无偏估计的规范[^834-chen-codex-2021]。对单题独立采样 $n$ 条候选解（$n \ge k$）并测得 $c$ 条通过全部单测，若直接将经验通过率 $\hat{p} = c / n$ 代入 $1 - (1 - \hat{p})^k$，因函数严格凹，由詹森不等式（Jensen's inequality，凹函数在随机变量期望处的取值不小于函数取值的期望）知有限样本下会产生系统性向下低估。不放回抽取 $k$ 条全落入 $n - c$ 条错误解的超几何概率为 $\binom{n - c}{k} / \binom{n}{k}$，故单题至少命中一次正确解的无偏估计指标 $\text{pass@}k$ 为

$$\widehat{\text{pass@}k} = 1 - \frac{\binom{n - c}{k}}{\binom{n}{k}}$$

当 $k = 1$ 时，$\widehat{\text{pass@}1} = c / n$ 以 $n$ 次采样均值将单题解码方差压至 $1 / n$。连乘防溢出实现如下。

```python
def estimate_pass_at_k(n: int, c: int, k: int) -> float:
    """基于单题 n 次独立采样命中 c 次正确解，计算 pass@k 的无偏组合估计值。"""
    if n < k or k <= 0 or c < 0 or c > n:
        raise ValueError("参数必须满足 n >= k >= 1 且 0 <= c <= n")
    if n - c < k:
        return 1.0
    prod = 1.0
    for i in range(n - c + 1, n + 1):
        prod *= 1.0 - (k / i)
    return 1.0 - prod
```

当单题采样 $n = 20$ 次命中 $c = 4$ 次（$\hat{p} = 0.200$）评估 $k = 5$ 时，直接代入 $1 - (1 - 0.200)^5$ 得 $0.6723$，而无偏公式给出 $0.7183$，精确消除了 $4.60$ 个百分点的向下偏差。

即便依托沙箱执行，静态公开题库发布数月后仍会遵循古德哈特定律（Goodhart's law，当统计指标被直接当作竞相追逐的考核目标时便丧失客观度量效力的规律）走向饱和。尽管训练入口部署了去污染过滤，公开旧题在全网早已衍生出大量跨语言改写与思路拆解，模型接触同构变体后评测便退化为近似背诵。现代评测为此转向动态抗污染基准（contamination-resistant dynamic benchmark，持续采集带时间戳的新创赛题并仅截取晚于待测模型训练截止期的子集计分的基准）与私有闭卷集。以 LiveCodeBench 为代表[^834-jain-livecodebench-2024]，系统每周抓取编程竞赛平台新结束的原创赛题并标记发布时间戳 $t_{\text{pub}}$，评测截止期为 $t_{\text{model}}$ 的模型时严格只取 $t_{\text{pub}} > t_{\text{model}}$ 的未来新题送入沙箱验证，从物理时间因果上根绝语料泄漏，如下图所示。

![利用题目发布时间戳与模型训练截止期的因果顺序剔除潜在污染旧题并在隔离容器沙箱中执行无偏多采样验证的流程。](fig/sandbox_dynamic_cutoff.svg){width=94%}

## 题目簇级自助法与配对显著性检验

包含 $N$ 道题（常在 $164$ 至 $5000$ 题之间）的基准是从潜在问题总体中抽取的有限随机样本。设单题得分为 $s_q \in \{0, 1\}$、均值为 $\hat{p}$，二项抽样标准误（standard error，简称 SE，刻画样本统计量围绕总体期望随机抽样波动的标准差）为 $\text{SE}(\hat{p}) = \sqrt{\hat{p}(1 - \hat{p}) / N}$，对应的渐近 95% 置信区间（confidence interval，简称 CI，重复抽样下按设定概率覆盖总体真实参数的区间）为 $\hat{p} \pm 1.96\,\text{SE}(\hat{p})$。在仅含 $N = 164$ 题的 HumanEval 上，$\hat{p} = 80.0\%$ 的标准误高达 $3.12\%$，95% 置信区间半宽达 $\pm 6.12$ 个百分点，两三个百分点的单次排名波动完全处于抽样噪声带内。

当每道题重复温度采样 $m$ 次（共 $N \times m$ 条轨迹）时，切忌将 $N \times m$ 当作独立样本数代入分母。增大 $m$ 仅削减固定题集上的解码方差，却不减少抽中哪 $N$ 道题的抽样方差；同一简单题的 $m$ 次采样往往全对，同一超纲题往往全错，簇内高度正相关。Evan Miller 指出多采样基准必须以单题为抽样单元执行簇级自助法（clustered bootstrap，保持单题内全部采样结果整体捆绑、在题目簇层级有放回重采样以估计置信区间的非参数方法）[^834-miller-evalstats-2024]。在 200 题各采样 8 次的高相关实测（150 题全对、50 题全错）中，天真独立公式将标准误低估至 $1.08\%$，而 2000 次簇级自助重采样测得真实标准误为 $3.07\%$。

在研发消融中对比同一套 $N$ 题试卷上作答的基线模型 A 与候选模型 B 时，若按独立双样本合成标准误 $\text{SE}_{\text{ind}} = \sqrt{\text{SE}_A^2 + \text{SE}_B^2}$，误差条常大幅重叠而掩盖微幅改进。配对麦克尼马尔检验（paired McNemar's test，利用同批样本上的成对二元结果抵消共同一致项、仅靠分歧项检验比例差异显著性的配对统计检验）专门剥离共性题目噪声[^834-mcnemar-paired-1947]。统计两模型同对题数 $n_{11}$、同错题数 $n_{00}$、A 错 B 对题数 $n_{01}$ 与 A 对 B 错题数 $n_{10}$，准确率差值恒满足 $\hat{p}_B - \hat{p}_A = (n_{01} - n_{10}) / N$。占绝大多数的共性项 $n_{11}$ 与 $n_{00}$ 在作差中精确抵消，配对差值标准误与带连续性校正的卡方统计量收缩为

$$\text{SE}_{\text{paired}} = \frac{1}{N}\sqrt{n_{01} + n_{10} - \frac{(n_{01} - n_{10})^2}{N}}, \qquad \chi^2 = \frac{(|n_{01} - n_{10}| - 1)^2}{n_{01} + n_{10}}$$

当 $n_{01} + n_{10} \ge 25$ 时，$\chi^2$ 渐近服从自由度为 1 的卡方分布（$\chi^2 > 10.828$ 对应 $p < 0.001$），方差剥离机理如下图所示。

![在两千五百道题配对基准上通过抵消两模型同对与同错共性题目方差将比较标准误压缩近四倍并检出微幅真实性能增益的机理。](fig/paired_mcnemar_variance.svg){width=94%}

下列代码片段同步核算独立标准误、配对标准误与麦克尼马尔检验 $p$ 值。

```python
    n = len(outcomes_a)
    acc_a = sum(outcomes_a) / n
    acc_b = sum(outcomes_b) / n
    n01 = sum(1 for a, b in zip(outcomes_a, outcomes_b) if a == 0 and b == 1)
    n10 = sum(1 for a, b in zip(outcomes_a, outcomes_b) if a == 1 and b == 0)

    se_ind = math.sqrt(acc_a * (1.0 - acc_a) / n + acc_b * (1.0 - acc_b) / n)
    se_paired = math.sqrt(max(0.0, n01 + n10 - ((n01 - n10) ** 2) / n)) / n

    discordant = n01 + n10
    if discordant == 0:
        chi2 = 0.0
        p_value = 1.0
    else:
        chi2 = (max(0.0, abs(n01 - n10) - 1.0) ** 2) / discordant
        p_value = math.erfc(math.sqrt(chi2 / 2.0))
```

在 $N = 2500$ 题实测中，模型 A 答对 $1875$ 题（$75.00\%$），模型 B 答对 $1905$ 题（$76.20\%$，净增 $+1.20\%$）。未配对独立标准误达 $1.215\%$（$p \approx 0.323$），无法识别提升；展开配对四格表可见 $n_{11} = 1860$、$n_{00} = 580$，分歧题仅 $60$ 道（$n_{10} = 15$，$n_{01} = 45$），配对标准误骤降至 $0.309\%$，$\chi^2 \approx 14.02$，双侧 $p = 0.00018 < 0.001$，确证了 $+1.20\%$ 的真实增益。

## 双盲成对竞技场与自动裁判统计消偏

迈向技术方案设计、长文撰写与多轮咨询等开放式生成任务（open-ended generation，不存在唯一标准参考答案的自由文本生成任务）后，传统机器翻译的双语互译评估指标（bilingual evaluation understudy，简称 BLEU，统计生成文本与参考译文词元 $n$-gram 精确率的词面指标）与面向召回的摘要评估指标（recall-oriented understudy for gisting evaluation，简称 ROUGE，统计参考词元片段召回覆盖率的词面指标）仅机械核对字词重合，无法衡量深层语义与逻辑质量。心理测量学改用成对相对偏好比较（pairwise comparison，向评审员匿名并排展示同一提问的两份回答并裁定胜负平的相对评估法）消除个体打分宽严漂移，并由布拉德利-特里成对比较模型（Bradley-Terry model，简称 BT 模型，以参赛主体潜在实数实力差经逻辑斯谛函数映射成对胜率的统计排序模型）汇聚全局榜单。设 $K$ 款模型的实力参数为 $\beta_i$（均值归零 $\sum_i \beta_i = 0$），施加国际象棋等级分（Elo rating，以对数几率差标定相对竞技实力的积分制）线性变换 $R_i = 1000 + \frac{400}{\ln 10}\beta_i$ 后，模型 $i$ 击败 $j$ 的概率为

$$P(i \succ j) = \sigma(\beta_i - \beta_j) = \frac{1}{1 + 10^{(R_j - R_i) / 400}}$$

等级分每拉开 100 分、200 分与 400 分，高分方预期胜率依次约为 $64.0\%$、$76.0\%$ 与 $90.9\%$。

Wei-Lin Chiang 等在众包盲测平台 Chatbot Arena 中采用 BT 模型全局极大似然估计（maximum likelihood estimation，简称 MLE，寻找令全体观测对局联合概率最大的参数估计法）替代传统电竞的增量在线 Elo 更新[^834-chiang-chatbotarena-2024]，两者差异如下图所示。

![静态模型权重快照下传统增量在线更新对日志到达顺序的高度敏感性与布拉德利-特里全局凹对数似然拟合顺序不变性的对比。](fig/arena_bt_vs_elo.svg){width=94%}

人类棋手状态随时间波动，增量在线 Elo 按对局到达次序逐步局部更新，赋予近期对局更高隐式权重而对输入顺序高度敏感；参评大模型则是静态冻结的权重快照，竞技场联立全部 $M$ 场双盲投票日志 $\{(i_m, j_m, s_m)\}_{m=1}^M$ 一次性最大化严格凹的全局对数似然函数

$$\mathcal{L}(\boldsymbol{\beta}) = \sum_{m=1}^{M} \Big[ s_m \ln \sigma(\beta_{i_m} - \beta_{j_m}) + (1 - s_m) \ln \big(1 - \sigma(\beta_{i_m} - \beta_{j_m})\big) \Big]$$

如下列牛顿迭代求解所示，全局极大似然等级分拥有严格顺序不变的唯一最优解（在 120 场循环赛日志逆序重放测试中，增量在线 Elo 剧烈漂移 $228.6$ 分，而 BT 全局解差异小于 $10^{-12}$ 分），配合对局日志自助重采样即可给出 95% 置信区间。

```python
        for ma, mb, score_a in matches:
            ia, ib = idx[ma], idx[mb]
            p_ab = _sigmoid(beta[ia] - beta[ib])
            w = max(p_ab * (1.0 - p_ab), 1e-9)
            diff = score_a - p_ab
            grad[ia] += diff
            grad[ib] -= diff
            hess_diag[ia] -= w
            hess_diag[ib] -= w
        max_step = 0.0
        for i in range(k):
            step = grad[i] / hess_diag[i]
            beta[i] -= 0.5 * step
            max_step = max(max_step, abs(0.5 * step))
        mean_b = sum(beta) / k
        beta = [b - mean_b for b in beta]
```

为支撑企业内网与日常研发对数十个检查点的高频自动筛选，Lianmin Zheng 等建立了大模型充当裁判（LLM-as-a-Judge，调用前沿强模型按评分准则对候选回答自动化打分或成对裁决的范式）[^834-zheng-llmjudge-2023]。前沿自动裁判虽与人类专家具备约 $80\%$ 的单轮一致率，却普遍携带三大系统性偏见，必须经由统计校准闭环净化，如下图所示。

![通过正反双向位置交换、反事实等长逻辑回归、结构化证据量表与双盲人类专家金标锚点集逐层剥离自动裁判三大偏见的校准闭环。](fig/judge_debias_pipeline.svg){width=94%}

第一类位置偏见（position bias，自动裁判对率先展示或特定槽位候选表现出非对称偏爱的偏差）通过正反双向位置交换消除，每题独立执行 $(A, B)$ 与 $(B, A)$ 两次无记忆评判并取对称均值 $y_i = 0.5\,(s_{\text{fwd}, i} + s_{\text{rev}, i})$，令顺位翻转的自相矛盾裁决自动折算为平局。第二类冗长偏见（verbosity bias，自动裁判易被排版花哨、重复套话的长篇回答迷惑而虚增评分的倾向）通过 Yann Dubois 等在 AlpacaEval 2.0 中提出的长度控制胜率（length-controlled win rate，简称 LC-WinRate，用回归分离篇幅差协变量并预测两模型在假想等长输出下净胜率的反事实消偏指标）剥离[^834-dubois-lengthcontrol-2024]。以归一化长度差 $z_i = (L_{A, i} - L_{B, i}) / S$ 拟合逻辑回归 $\hat{y}_i = \sigma(\theta_0 + \theta_L z_i)$，再施加反事实等长干预置 $\Delta L_i = 0$ 提取净实力胜率 $\text{LC-WinRate} = \sigma(\theta_0)$，使自动榜单与真人竞技场的斯皮尔曼秩相关系数由 $0.94$ 以下跃升至 $0.98$，核心实现如下。

```python
    raw_fwd_win = sum(float(d["fwd_a_score"]) for d in duels) / n
    y_swapped = [0.5 * (float(d["fwd_a_score"]) + float(d["rev_a_score"])) for d in duels]
    swapped_win = sum(y_swapped) / n
    z_len = [float(d["len_diff"]) / len_scale for d in duels]

    # 使用牛顿迭代拟合 P(A > B | len_diff) = sigmoid(theta0 + theta_len * z_len)
    theta0 = 0.0
    theta_len = 0.0
    for _ in range(25):
        g0 = 0.0
        g1 = -l2_reg * theta_len
        h00 = -1e-9
        h01 = 0.0
        h11 = -l2_reg
        for y, z in zip(y_swapped, z_len):
            p = _sigmoid(theta0 + theta_len * z)
            w = max(p * (1.0 - p), 1e-9)
            err = y - p
            g0 += err
            g1 += err * z
            h00 -= w
            h01 -= w * z
            h11 -= w * z * z
```

在 120 场评测账本中，一款靠占首位与每题多堆砌两百词元套话取得 $71.7\%$ 单向原始胜率的啰嗦模型，经双向交换后回落至 $59.2\%$，再经长度回归剥离 $1.02$ 的字数斜率后净胜率显露为 $31.5\%$。针对第三类自我偏好偏见（self-enhancement bias，自动裁判对同源家族模型句式风格赋予更高亲和度而系统性偏袒的现象），工程上组合异源多裁判委员会、要求先摘录证据再给分的结构化评分量表（rubric，按事实、约束与逻辑逐维锚定分档判据的评分细则），以及定期抽样双盲人类专家金标锚点集核算科恩卡帕系数（Cohen's kappa，扣除随机巧合一致率后度量评判一致性的统计信度指标），防止垂直领域静默失准。

## 渐进灰度发布防线与线上分布漂移闭环

离线夺冠的新模型直接全量上线仍常遭遇满意度滑坡，系统根源来自四方面。线上真实用户提问充斥残缺口语、错别字与私有业务隐含前提；二三十轮连续追问将早期微小误读逐轮放大为无效循环；线上延迟服务等级目标（service-level objective，简称 SLO，生产系统对响应尾延迟与可用性设定的可量化服务承诺阈值）在并发高峰期截断上万词元的慢速思维链；以及线上为降本启用的 FP8 或 INT4 权重量化与融合算子相对离线 BF16 环境存在数值截断差异，可能抬升复杂嵌套 JSON 工具调用的语法破损率。生产系统为此构筑四级渐进发布防线，如下图所示。

![从历史事故离线回归门禁、零用户暴露影子流量异步双写、带秒级熔断的金丝雀阶梯放量到隐式行为反馈在线对照实验的四级发布防线。](fig/progressive_rollout_gates.svg){width=94%}

第一级离线回归测试集（offline regression suite，由历史严重客诉、指令越界与格式解析崩溃坏例脱敏提炼而成的必过红线用例库）强制要求新模型与新推理引擎在红线用例上达成零退化。第二级影子流量回放（shadow traffic replay，网关按比例异步双写真实请求至后台隔离候选集群并行推理而不向用户返回结果的旁路压测机制）在零用户体验风险下实测生产量化引擎的 P99 尾延迟、显存水位与格式崩溃率。第三级金丝雀灰度发布（canary rollout，由 1% 起按 5%、20%、50% 阶梯放大真实切流比例并挂载异常秒级自动回退熔断器的渐进发布策略）严控线上爆炸半径。第四级在线 A/B 对照实验（online A/B testing，按用户唯一标识哈希随机一致分流对照组与实验组以因果核验真实业务指标的受控实验）针对显式点赞点踩率不足 1% 的稀疏瓶颈，重点追踪高覆盖率的用户隐式行为信号，涵盖立即重发提问的重新生成率、流式吐字未完即关停页面的中途打断率、下一轮开头直接否定纠错的紧邻追问纠正率以及代码块或文案被保留导出的端到端任务采纳率。

模型全量转正后，外部季节更替与新业务上线会令真实查询分布逐渐偏离离线基准，引发数据分布漂移（distribution drift，运行期输入特征或语义主题分布随时间推移偏离基准分布的现象）。监控管道将实时提问的稠密语义向量投影至基准划定的 $K$ 个业务语义簇分桶，计算基准分布 $p$ 与当前时间窗线上分布 $q$ 之间的群体稳定性指数（population stability index，简称 PSI，累加各分桶概率差与对数概率比乘积以量化整体分布偏移幅度的对称散度指标）

$$\text{PSI} = \sum_{b=1}^{K} (q_b - p_b) \ln \frac{q_b}{p_b}$$

单桶项恒非负；$\text{PSI} < 0.10$ 判定平稳，$0.10 \le \text{PSI} < 0.25$ 加密自动裁判抽检，$\text{PSI} \ge 0.25$ 立即告警并锁定最大贡献分桶，实现如下。

```python
    norm_p = sum(expected_probs)
    p_list = [max(p / norm_p, eps) for p in expected_probs]
    q_list = [max(c / total_actual, eps) for c in actual_counts]

    bucket_contribs = [(q - p) * math.log(q / p) for p, q in zip(p_list, q_list)]
    psi_total = sum(bucket_contribs)
    top_bucket = max(range(len(bucket_contribs)), key=lambda i: bucket_contribs[i])

    if psi_total < 0.10:
        status = "stable"
    elif psi_total < 0.25:
        status = "moderate"
    else:
        status = "critical"
```

在企业合规助手 10000 条线上查询实例中，五个语义分桶基准占比为 $p = (0.35, 0.25, 0.20, 0.15, 0.05)$，新跨境接口上线当周实测计数 $(2200, 1800, 2100, 1900, 2000)$ 对应 $q = (0.22, 0.18, 0.21, 0.19, 0.20)$；第五号跨境合规分桶由 $5\%$ 跃至 $20\%$，单桶贡献 $0.2079$ 推高总指数至 $\text{PSI} \approx 0.3012 \ge 0.25$，精准触发 `"critical"` 告警锁靶。随后的脱敏与双路资产回流飞轮如下图所示。

![利用线上语义分桶群体稳定性指数捕获局部领域流量突变并将失利会话经隐私脱敏与根因归因后双路回流至回归集与后训练池的闭环。](fig/psi_drift_flywheel.svg){width=94%}

回流管道对高漂移分桶与隐式负反馈失利会话先行自动化擦除姓名、证件号、手机号、银行卡号及企业密钥等隐私凭据并校验租户授权，再结合分段日志剥离外部检索漏召回与上下文截断故障；确属模型能力盲区的坏例一路提炼为最小可复现用例永久扩充离线回归集，另一路附带血缘标签回流后训练对齐种子池。下表汇总了全链路六类评测层级的度量工具与工程防线。确立了出口评测标尺后，下一小节将转向推理运行期上下文入口，剖析提示工程、检索增强生成与上下文工程的架构设计。

| 评测层级或机制 | 核心评测对象与任务形态 | 关键度量指标与统计推断工具 | 主要失真风险与系统工程防线 |
|---|---|---|---|
| 跨词表概率与封闭多选 | 保留语料续写与多学科客观选择题 | 每字节比特数 BPB、似然与抽取准确率 | 恒定 UTF-8 字节分母消词表假象，统一框架固化提示与抽取正则 |
| 沙箱执行与无偏采样 | 竞赛数理推演与程序合成任务 | 隔离容器单元测试通过率、无偏 $\text{pass@}k$ | 正温度多采样抑贪心抖动，超几何无偏估计消有限样本向下偏差 |
| 时间窗动态抗污染集 | 按周采集的新近竞赛题与私有闭卷集 | 截取 $t_{\text{pub}} > t_{\text{model}}$ 未来新题泛化得分 | 依靠时间因果律阻断预训练改写污染与古德哈特靶向刷榜失真 |
| 有限样本统计显著性 | 多采样题库误差界与两模型同卷对比 | 题目簇级自助法 CI、配对麦克尼马尔检验 | 簇级重采样囊括题内正相关，逐题配对抵消同对同错将标准误压低数倍 |
| 双盲竞技场与去偏裁判 | 无唯一标准答案的开放问答与写作 | BT 全局极大似然等级分、双向交换与 LC-WinRate | 全局凹似然拟合消在线 Elo 顺序漂移，反事实等长回归与专家金标校准 |
| 渐进灰度与漂移回流 | 千万级并发真实用户多轮生产流量 | 影子尾延迟、隐式信号 A/B、语义分桶 PSI | 回归门禁守零退化，金丝雀熔断防量化异常，高漂移坏例脱敏双路回流 |

## 参考来源

| 来源类型 | 课程、论文或技术文档名称 | 关联核心知识点 |
|---|---|---|
| 大学公开课 | 斯坦福大学 CS336《Language Modeling from Scratch》（Percy Liang 与 Tatsunori Hashimoto 等主讲，2025 至 2026 学年评测讲次） | 跨分词器每字节比特数 BPB 归一化、多选题对数似然与生成抽取协议敏感性及预训练去污染分析 |
| 大学公开课 | 加州大学伯克利分校《Scalable AI: Bridging Theory, Understanding, and Practice》（Ion Stoica 等主讲，2026 年春模型评测与竞技场讲次） | Chatbot Arena 布拉德利-特里全局极大似然等级分求解、自动裁判统计消偏与生产服务质量监控 |
| 开源框架报告 | Leo Gao 等，A Framework for Few-Shot Language Model Evaluation（EleutherAI `lm-evaluation-harness` 技术文档，2023 年） | 声明式少样本提示模板固化、似然长度归一化与跨团队可复现离线评测工程规范 |
| 核心论文 | Mark Chen 等，Evaluating Large Language Models Trained on Code，《arXiv:2107.03374》，2021 年 | 基于隔离沙箱单元测试的 HumanEval 代码执行评测与超几何无偏 $\text{pass@}k$ 组合估计器推导 |
| 核心论文 | Naman Jain 等，LiveCodeBench: Holistic and Contamination Free Evaluation of Large Language Models for Code，《arXiv:2403.07974》，2024 年 | 基于在线编程竞赛题目发布时间戳滚动截取训练截止期后新题的抗污染动态基准架构 |
| 奠基与统计文献 | Quinn McNemar，Note on the Sampling Error of the Difference Between Correlated Proportions or Percentages，《Psychometrika》，1947 年；Evan Miller，《Adding Error Bars to Evals》，2024 年 | 配对麦克尼马尔检验剥离共性题目方差与大模型多采样评测的题目簇级自助法误差界推断 |
| 核心论文 | Wei-Lin Chiang 等，Chatbot Arena: An Open Platform for Evaluating LLMs by Human Preference，《ICML》，2024 年 | 大规模众包双盲成对偏好投票、布拉德利-特里全局极大似然等级分拟合与自助法置信区间估计 |
| 核心论文 | Lianmin Zheng 等，Judging LLM-as-a-Judge with MT-Bench and Chatbot Arena，《NeurIPS》，2023 年 | 系统揭示大模型自动裁判的位置偏见、冗长偏见与自我偏好偏见及正反双向位置交换校准协议 |
| 核心论文 | Yann Dubois 等，Length-Controlled AlpacaEval: A Simple Way to Debias Automatic Evaluators，《COLM》，2024 年 | 利用广义线性逻辑回归分离篇幅差协变量并在反事实等长条件下提取长度控制胜率 LC-WinRate |

[^834-gao-harness-2023]: Leo Gao 等主导的 EleutherAI 团队发布了开源评测框架 `lm-evaluation-harness`（《A Framework for Few-Shot Language Model Evaluation》，2023 年），通过固化提示模板版本、少样本随机种子、对数似然归一化规则与生成抽取正则表达式，解决了多任务大模型基准因脚本细节差异导致的分数不可比问题。

[^834-chen-codex-2021]: Mark Chen 等在 2021 年发表《Evaluating Large Language Models Trained on Code》，研制了 HumanEval 代码执行评测集，并推导了基于 $n$ 次独立采样命中 $c$ 次正确解的超几何无偏 $\text{pass@}k$ 组合估计器，消除了直接代入经验成功率所产生的有限样本向下偏差。

[^834-jain-livecodebench-2024]: Naman Jain 等在 2024 年发表《LiveCodeBench: Holistic and Contamination Free Evaluation of Large Language Models for Code》，通过持续采集附带精确发布时间戳的新近在线编程竞赛题目，仅用待测模型训练截止日期之后的赛题子集打分，从时间因果上阻断了预训练数据污染。

[^834-miller-evalstats-2024]: Evan Miller 在 2024 年发表技术报告《Adding Error Bars to Evals: A Statistical Approach to Language Model Evaluations》，阐明了大模型基准测试作为有限题目抽样的标准误核算规范，指出同一题目多次温度采样之间存在强簇内正相关，必须在单题簇层级估计方差与配对比较误差界。

[^834-mcnemar-paired-1947]: Quinn McNemar 于 1947 年在《Psychometrika》发表经典论文《Note on the Sampling Error of the Difference Between Correlated Proportions or Percentages》，提出针对同一受试样本上两项二元分类结果对比的配对检验统计量，通过抵消共同正确与共同错误项显著降低了成对比例差值的抽样标准误。

[^834-chiang-chatbotarena-2024]: Wei-Lin Chiang 等在 2024 年《ICML》发表《Chatbot Arena: An Open Platform for Evaluating LLMs by Human Preference》，建立了基于大规模真实用户双盲成对投票与布拉德利-特里全局极大似然拟合的开放式大模型等级分评测体系，消除了增量在线 Elo 对比赛输入顺序的敏感依赖。

[^834-zheng-llmjudge-2023]: Lianmin Zheng 等在 2023 年《NeurIPS》发表《Judging LLM-as-a-Judge with MT-Bench and Chatbot Arena》，定量剖析了大模型充当自动裁判时的位置偏见、冗长偏见与自我偏好偏见，提出了正反双向位置交换与人工偏好一致性校准基准。

[^834-dubois-lengthcontrol-2024]: Yann Dubois 等在 2024 年《COLM》发表《Length-Controlled AlpacaEval: A Simple Way to Debias Automatic Evaluators》，提出通过广义线性逻辑回归分离输出长度差效应并在反事实等长条件下预测净胜率 LC-WinRate，大幅提升了自动裁判与人类竞技场排名的秩相关性。
