# 合成数据与后训练数据

经过第 8.3.2 节的正文抽取、质量打分、近似去重与安全脱敏，公开互联网上的自然人类文本被提炼为基座预训练的洁净词元流。然而当模型参数与训练预算迈入十万亿词元量级时，单纯依赖存量自然语料的路线撞上了两道刚性边界。Pablo Villalobos 等人的测算显示，扣除机器垃圾页、导航模板与跨站副本后，公开互联网沉淀的高质量人类自然语言词元总量处在十万亿至数十万亿量级，前沿训练消耗速率已逼近自然增量上限[^833-villalobos-data-2024]。与此同时，论文、教材与代码仓库大多只记录最终定理或成品函数，极少完整保留试错排查与分步构造的思维链（chain-of-thought，简称 CoT，把复杂问题拆解为显式中间推理步骤与演算草稿的序列表示），医疗与金融等高价值交互日志又受隐私法规限制无法直接入库。若试图用大模型自产的无校验文本直接填补缺口，在多代递归回喂训练中便会触发尾部罕见知识灭绝与分布方差急剧萎缩的退化悬崖。如何在突破人类语料存量上限的同时阻断自指退化，并将只会续写网页的基座雕琢为严密推理、遵循工具契约且对齐安全价值的智能助手，构成了合成数据（synthetic data，由参数化模型、规则引擎或仿真环境按受控策略自动产出的文本、代码与交互轨迹）与后训练（post-training，基座预训练完成后为激发指令遵循、对齐人类偏好与强化多步推理而依次开展的微调与强化学习阶段）数据工程的核心命题。

## 递归模型坍塌机理与合成扩增范式

如果将合成数据生产简化为“让上一代大模型自由生成海量文本，再直接拿去训练下一代大模型”的闭环流水线，系统将在短短数代迭代内遭遇模型坍塌（model collapse，后代模型在缺乏外部真值校验与人类语料锚定的闭环中递归拟合前代合成输出，导致分布方差逐代收缩且罕见长尾模式永久灭绝的退化现象）。Ilia Shumailov 等人在《Nature》发表的理论与实验研究表明，这一退化根植于有限样本重采样方差与解码近似截断偏差的双重累积[^833-shumailov-collapse-2024]。

考虑一个包含高频常规表达与若干发生概率为 $p_i$（如 $p_i = 0.008$）的罕见长尾知识的离散真实分布 $P_0$。在第 1 代合成中抽取有限规模为 $N$ 的样本集时，任一罕见模式一次也未被抽中的漏采概率为 $(1 - p_i)^N$。一旦某项长尾模式在第 $t$ 代抽样中频次归零，用该批样本拟合出的第 $t$ 代模型赋予它的概率便跌至零；由于零频次是离散多项重采样马尔可夫链的吸收态，后续世代即便成倍扩大采样量也无法复活已消失的知识。此外，文本生成常采用低于 1.0 的解码温度（如 $T = 0.80$）维持表面流畅度，低温重整会按 $p_i^{1/T}$ 放大主峰权重并二次削平尾部概率，迫使分布的香农熵（Shannon entropy，度量概率分布不确定性与模式覆盖宽度的信息论指标，单位为奈特 nat）和位置方差逐代单调衰减。

![无验证闭环递归重训练引发长尾逐代灭绝与外部验证加真实人类锚点混配守住分布熵值的对比。](fig/model_collapse_anchor.svg){width=92%}

要打破模型坍塌的吸收态陷阱，合成数据流水线必须在统计入口确立两条刚性准则。第一条准则是引入能够甄别稀缺正确轨迹的外部判据，避免按模型既有高频偏好盲目重采样；第二条准则是始终在每一代训练配比中保留固定最低比例 $\alpha$（例如 $\alpha = 0.25$）的洁净真实人类锚点语料 $P_{\text{true}}$，令下一代训练分布由 $(1 - \alpha)\hat{P}_{\text{synth}} + \alpha P_{\text{true}}$ 加权构成，同时在第 8.3.2 节网页抓取入口拦截互联网上泛滥的未校验机器生成页面回流污染锚点库。下方的核心演化循环定量对比了纯自指闭环与验证加锚点混配在多代重训练中的分布轨迹。

```python
        for _ in range(samples_per_gen):
            if not use_verifier:
                chosen = _sample_mode()
            else:
                # 外部验证器在 k 次候选中优先保留贴合真实长尾稀缺知识的有效轨迹
                cands = [_sample_mode() for _ in range(k_candidates)]
                chosen = min(cands, key=lambda m: counts[m] / max(true_probs[m], 1e-9))
            counts[chosen] += 1.0

        synth_emp = [c / samples_per_gen for c in counts]
        cur_probs = [
            (1.0 - anchor_alpha) * ps + anchor_alpha * pt
            for ps, pt in zip(synth_emp, true_probs)
        ]
```

在包含 10 个离散知识类别（其中 6 个为发生概率低于 0.03 的罕见长尾类别）、每代采样 $N = 200$ 条且解码温度 $T = 0.80$ 的 10 代递归实验中，第 0 代真实分布的香农熵为 1.69 奈特。走无外部验证且 $\alpha = 0$ 的纯自产自销路径时，第 10 代的 6 个罕见长尾类别全部归零灭绝，分布香农熵跌至 0.03 奈特，与真实分布的总变差距离（total variation distance，度量两个离散概率分布在所有事件上最大概率偏差的统计距离，定义为 $\frac{1}{2}\sum_i |p_i - q_i|$）恶化至 0.685。反之，开启 $k = 4$ 候选外部验证筛选并保持 $\alpha = 0.25$ 的真实人类锚点混配后，第 10 代全部 6 个长尾类别完整存续，分布香农熵稳定在 1.70 奈特，总变差距离被压制在 0.009。

在守住锚点防线的前提下，工业界围绕知识密度提升、指令复杂度拓展与多轮交互建模发展出三类结构化扩增范式。原始网页充斥广告与碎片闲聊，单位词元知识密度偏低；Suriya Gunasekar 等人在 Phi 系列中提出教材化知识重写（textbook-style knowledge rewriting），从权威代码库与文献抽取概念种子，结合受众分级提示驱动强模型撰写概念清晰、推导连贯且附带例题的合成讲义[^833-gunasekar-phi-2023]，开源数据集 Cosmopedia 同样借主题树将散乱网页重构为数百亿词元的系统教材，显著提升了小参数模型的词元吸收效率。

![基于原始网页片段与人工种子指令开展教材化知识重写及指令深度、广度双轴演化的受控扩增闭环。](fig/evol_instruct_axes.svg){width=90%}

在指令扩增侧，Yizhong Wang 等人提出的自举指令生成（Self-Instruct）从 175 条人工种子任务出发，每轮随机抽取示范引导模型构思新指令，再计算最长公共子序列召回重合度（recall-oriented understudy for gisting evaluation based on longest common subsequence，简称 ROUGE-L，衡量两段文本最长公共子序列占参考文本比例的词面重合指标），滤除近似重复后回流种子池[^833-wang-selfinstruct-2023]。Can Xu 等人在 WizardLM 中进一步引入指令演化（Evol-Instruct），沿深度与广度双轴受控变异[^833-xu-wizardlm-2023]，深度演化通过追加多维约束、展开多步因果推演与引入边界条件拉高认知难度，广度演化在同难度层级跨学科迁移主题填补长尾空白，并淘汰无解退化指令。针对软件修复等长程交互任务，多智能体角色扮演与对抗自博弈（adversarial self-play，由出题智能体针对解题方薄弱环节动态构造带合法解的边界新题、双方经环境核验协同进阶的机制）则把单轮问答拓展为带真实工具返回观察的多轮状态轨迹。

## 外部验证器拒绝采样与有效良率

强教师模型重写与指令演化善于重组既有知识的表达形态，却受制于教师模型本身的能力边界；一旦教师模型在开放多步推导中混入细微逻辑谬误，下游学生模型便会把错误幻觉原样内化。若要让模型通过合成数据实现超越既有能力上限的自我提升，核心杠杆是利用计算复杂性中“生成难而验证易”的非对称结构，实施基于确定性外部验证器的拒绝采样（rejection sampling，对同一输入并行采样多条候选轨迹并借外部客观判据剔除错误样本、仅锁定合格样本入训的筛选机制）。

凭空写出一段无竞态缺陷的并发数据结构代码或构造出十步数论证明对模型而言搜索空间巨大，但调用编译器加完备单元测试集核验代码运行结果、调用符号代数引擎核验方程恒等变换、或调用 Lean 4 形式化证明助手核验每一步演绎推理合法性，却是毫秒至秒级即可给出零歧义真假判定的确定性过程。在执行引导合成（execution-guided synthesis）中，系统对输入难题 $x$ 将解码温度设为正值（如 $T \in [0.6, 1.0]$），独立并行采样 $k$ 条候选推理轨迹 $\{y_1, y_2, \dots, y_k\}$，逐一送入外部确定性验证器 $V(x, y_i) \in \{0, 1\}$ 检验，将全部 $V = 0$ 的幻觉或编译报错轨迹彻底丢弃，仅将 $V = 1$ 的正确长链轨迹收入下一轮监督微调或强化学习经验池。

![执行引导的多路并行拒绝采样数据流及单次成功率 0.05 难题随采样路数扩增的命中概率饱和曲线。](fig/rejection_sampling_passk.svg){width=92%}

拒绝采样将测试时搜索算力转化为模型参数能力的杠杆效率，由多采样通过率（pass at $k$，记作 $\text{pass@}k$，对同一题目独立采样 $k$ 次至少命中一条通过验证的正确轨迹的概率）定量刻画。设当前模型在单次独立采样下解出某道长尾难题的真实成功概率为 $p \in (0, 1)$，那么 $k$ 次独立探索全部失败的概率为 $(1 - p)^k$，至少命中一条完整正确解法的理论概率即为

$$\text{pass@}k = 1 - (1 - p)^k$$

在实际离线合成与基准评测（第 8.3.4 节）中，若对同一道题共采样了 $n$ 条候选轨迹（$n \ge k$）且其中恰好有 $c$ 条通过外部验证，直接把经验通过率 $\hat{p} = c / n$ 代入 $1 - (1 - \hat{p})^k$ 会因凹函数琴生不等式引入系统性偏差。Mark Chen 等人在 Codex 研究中确立了工业界通用的无偏组合估计量 $1 - \binom{n - c}{k} / \binom{n}{k}$，通过连乘形式在数值上规避大组合数阶乘溢出，具体实现如下所示。

```python
def estimate_pass_at_k(n: int, c: int, k: int) -> float:
    """基于 n 次独立采样命中 c 次正确解，计算 pass@k 的无偏估计值。"""
    if n < k or k <= 0:
        raise ValueError("必须满足 n >= k >= 1")
    if n - c < k:
        return 1.0
    prod = 1.0
    for i in range(n - c + 1, n + 1):
        prod *= 1.0 - (k / i)
    return 1.0 - prod
```

定量审视上式可以清晰洞察拒绝采样的能力跃迁效应与边际收益边界。对于单次采样成功率仅 $p = 0.05$ 的高难竞赛题目，单路贪心解码有 95% 的概率折戟；当并行采样路数扩展至 $k = 16$ 时，命中至少一条正确推理链的概率升至 $1 - 0.95^{16} \approx 55.99\%$；继续扩展至 $k = 64$ 时，命中概率跃升至 $1 - 0.95^{64} \approx 96.26\%$。模型在高温探索中偶然走通的正确长链经确定性验证器锁定留存后，在下一轮微调中被固化为高概率常规路径。与此同时，单条候选样本的平均词元验证良率依然等于 $p$；当采样路数 $k$ 远超 $1 / p$ 之后，继续翻倍追加采样预算所能解锁的新增题目比例急剧趋缓，工程系统必须依据题目预估难度分层动态调配采样路数 $k$。此外，针对长链数学推导中“最终数值侥幸凑对但中间步骤存在逻辑跳步”的隐患，流水线还可叠加过程奖励模型（process reward model，简称 PRM，对多步推理链中的每一个中间步骤逐一检验逻辑有效性的细粒度奖励机制），与只核验最终结论的结果奖励模型（outcome reward model，简称 ORM，仅针对整条推理链的最终答案赋予二元或标量评判信号的奖励机制）协同过滤伪正确推理链。

## 前缀复用与异构解耦的合成系统

离线批合成流水线与第 8.2 节在线交互式推理服务具有截然不同的负载画像。在线服务面对突发到达的真人请求，服务等级协议（service-level agreement，简称 SLA，服务提供方与调用方约定的刚性延迟与可用性指标）严格约束首词元延迟（time to first token，简称 TTFT，从请求到达至吐出首个输出词元的响应耗时，常限于数百毫秒内）和词元间延迟（time per output token，简称 TPOT，流式解码相邻两词元的平均间隔耗时，常要求 20 至 50 ms），迫使引擎限制并发批大小并在波谷承受算力闲置。离线合成则预先握有数千万条就绪种子提示词，免受毫秒级延迟束缚，优化焦点集中于图形处理器（graphics processing unit，简称 GPU）集群的有效词元总吞吐率与单条合格唯一样本的综合成本。

![前缀聚簇离线 GPU 大批推理集群经异步持久化队列与千核级隔离 CPU 沙箱验证池解耦的系统架构。](fig/disaggregated_synth_arch.svg){width=94%}

离线合成引擎的首要加速手段是前缀聚簇分桶与前缀键值缓存（prefix key-value caching，把多条请求共享的前缀注意力键值张量驻留在高带宽显存 high bandwidth memory 简称 HBM 中供多路分支零拷贝复用的机制）协同。无论围绕同一篇 3,000 词元文献改写多视角教材，还是携带 2,000 词元评分规范对同题并行采样 $k = 16$ 条代码，同组请求的前数千词元均逐字重合。编排器在派发前按共享前缀聚簇分桶并路由至同一推理实例，借第 8.2.2 节基数树缓存仅做单次预填充并跨 $k$ 条分支零拷贝共享物理键值页。省下的 HBM 空间允许将并发解码批大小 $B$ 推高至 256 至 1024；对照第 5.2.3 节屋顶线模型，单序列解码每读 1 B 的 BF16 权重仅做约 1 FLOP 运算，算术强度约 $1\ \text{FLOP/B}$，而数百并发序列共享单次权重读取可将解码算术强度线性抬升两个数量级，逼近张量核心算力拐点。

第二项核心架构是将 GPU 采样集群与中央处理器（central processing unit，简称 CPU）沙箱验证池异步解耦。模型生成的候选程序属于不可信外部代码，常混有 `while True` 死循环、数十 GiB 递归内存申请、探测内网的危险调用及数秒编译超时。若在 GPU 进程内同步等待单测，单条 5 s 超时死循环便会拖住整组 GPU 空等并暴露内网凭证。工业系统借持久化异步消息队列切分两端，上游 GPU 无状态连续批解码完即写入队列，维持近 100% 采样忙碌率；下游千核级弹性 CPU 池拉取代码送入轻量安全沙箱（第 4.1.13 节与第 9.1.3 节），通过独立命名空间禁网、只读挂载根文件系统、控制组 `cgroups` 限制单核时间片（如 2.0 s）与内存（如 512 MiB）及子进程数（防 `fork` 炸弹），配合 `seccomp-bpf` 白名单拦截越权系统调用。

![多路最小哈希词面去重与稠密语义嵌入聚类限额串联并向上游种子编排器实时回传簇饱和度的双层去重架构。](fig/two_tier_dedup_feedback.svg){width=94%}

通过沙箱验证的正确样本在落盘前还需跨越双层多样性去重关卡。即便调高解码温度，语言模型固有的高频模式偏好仍会使其在百万次采样中反复产出骨架雷同的同质样本。流水线第一级采用最小哈希（MinHash，通过多路随机哈希置换提取 $n$-gram 集合最小哈希值以无偏估计杰卡德相似度的签名算法）配合局部敏感哈希（locality-sensitive hashing，简称 LSH，将高相似签名高概率映射至同一哈希桶以实现线性时间近似去重的索引机制），快速拦截词面微调克隆；第二级针对更换了变量名与故事外壳但考查同一细微知识点的语义同质样本，提取稠密语义嵌入向量并利用第 8.3.1 节的近似最近邻索引做在线聚类，严格限制单个高密语义簇的留存上限，同时将各簇饱和度实时回传给上游种子编排器以动态调低热门主题抽样权重，把宝贵算力导向稀疏长尾领域。

综合生成开销、异构核验与漏斗留存率，设单条候选样本在 GPU 侧分摊的算力成本为 $C_{\text{GPU}}$，在 CPU 沙箱侧分摊的核验成本为 $C_{\text{CPU}}$，外部验证通过率为 $p_{\text{pass}}$，双层去重保留率为 $r_{\text{dedup}}$，则产出单条合格且唯一入库样本的有效综合成本 $C_{\text{eff}}$ 满足

$$C_{\text{eff}} = \frac{C_{\text{GPU}} + C_{\text{CPU}}}{p_{\text{pass}} \cdot r_{\text{dedup}}}$$

下方的成本核算实现完整刻画了前缀键值缓存复用与异构沙箱解耦对总词元处理量及有效 GPU 卡时的决定性影响。

```python
    total_cands = num_prompts * k_samples
    if use_prefix_cache:
        prefill_tokens = num_prompts * (shared_prefix_tokens + k_samples * unique_prompt_tokens)
    else:
        prefill_tokens = total_cands * (shared_prefix_tokens + unique_prompt_tokens)
    decode_tokens = total_cands * gen_output_tokens
    total_gpu_tokens = prefill_tokens + decode_tokens

    pure_gpu_sec = total_gpu_tokens / gpu_tokens_per_sec
    total_cpu_sec = total_cands * cpu_verify_sec
    # 若未解耦而在 GPU 进程内同步等待慢速沙箱单测，GPU 空转时长将计入卡时账单
    effective_gpu_sec = pure_gpu_sec if decoupled_sandbox else (pure_gpu_sec + total_cpu_sec)
```

考察 10,000 道种子题、每题并行采样 $k = 16$ 路（共 160,000 条候选）的离线合成账本。设每组请求共享 2,000 词元系统规范，单题独立题干 250 词元，单条候选平均输出 750 词元；单卡 GPU 批处理速率 8,000 词元每秒（2.40 美元每小时），单核 CPU 沙箱单测耗时 0.50 s（0.03 美元每小时），验证通过率 $p_{\text{pass}} = 0.25$，去重保留率 $r_{\text{dedup}} = 0.80$，合格唯一样本共 32,000 条。无前缀缓存且在 GPU 进程内同步等待单测时，GPU 需处理 $4.8 \times 10^8$ 词元（16.67 卡时）并空等沙箱 22.22 卡时，耗费 38.89 卡时（93.33 美元）与 22.22 CPU 核时（0.67 美元），单条合格成本达 0.00294 美元。启用前缀缓存复用并异步解耦沙箱后，共享前缀每题仅预填充一次，GPU 处理词元降至 $1.8 \times 10^8$（6.25 卡时，15.00 美元），加上并发 22.22 CPU 核时，总账单降至 15.67 美元，单条合格有效成本压低至 0.00049 美元，较耦合方案下降逾 83%。

## 有监督微调与成对偏好去偏工程

预训练与中期合成教材赋予了基座模型深厚的领域知识储备，但基座模型的原生训练目标仅仅是无差别拟合自然文本的条件续写分布；面对用户提出的一句求助指令，基座模型完全可能顺着网页考卷格式接着续写出三道同类思考题。后训练前两阶段通过有监督微调（supervised fine-tuning，简称 SFT，在结构化多轮指令与标准示范回复上仅对助手输出词元计算最大似然损失以塑造对话格式与工具调用规范的训练阶段）和偏好对齐（preference alignment，利用同一提示下成对优劣回复的相对排序信号雕琢模型输出质量、有用性与安全边界的训练阶段），完成了从文本续写器向对齐智能助手的行为跃迁。

在 SFT 数据组织中，对话模板将系统设定、多轮用户提问、外部工具返回与标准助手回复拼成统一序列，插入 `<|user|>`、`<|assistant|>` 与 `<|endoftext|>` 等分界特殊词元，并对系统提示、用户输入及工具观察施加零权重损失掩码，仅在助手词元上反传交叉熵梯度。Chunting Zhou 等人在 LIMA 研究中提出的表层对齐假说指出，模型的知识储备绝大部分在预训练阶段便已成型，SFT 主要负责激发交互格式下的高质量知识子分布；实验仅用 1,000 条人工精选、文风统一且主题均衡的示范微调基座，在开放问答盲测中便超越了数万条粗糙抓取问答微调的对照模型[^833-zhou-lima-2023]。在十万至百万条规模的工业 SFT 数据集中，该原则落地为三道清洗工序，一是按约束复杂度与推理深度在语义近邻内择优留存高增益样本，二是均衡代码、数学、摘要、写作与礼貌精准安全拒答（防止对良性科普提问过度拒答）配比，三是对智能体（第 8.3.6 节）多轮工具调用轨迹逐条执行 JSON 模式语法核验，剥离参数类型不符、报错死循环或虚构工具返回值的脏轨迹。

![有监督微调序列的助手词元损失掩码机制及成对偏好对齐数据集的一致性门禁与长度分层配平去偏流程。](fig/preference_length_debias.svg){width=94%}

在开放式方案权衡、写作润色与价值观边界拿捏等不存在唯一标准答案的场景中，单条 SFT 示范的最大似然拟合难以教会模型甄别“精辟解答”与“平庸甚至暗藏误导的迎合回复”。后训练第二阶段为此构造形如 $(x, y_w, y_l)$ 的成对偏好三元组，针对同一上下文提示 $x$ 标明优选胜出回复 $y_w$ 与劣选落败回复 $y_l$，供 Bradley-Terry 成对胜率奖励模型训练或直接偏好优化（direct preference optimization，简称 DPO，无需独立训练奖励模型、直接利用成对优选与劣选回复的对数概率比值更新策略参数的对齐算法）消费。

偏好数据集的上限直接取决于标注信度与伪相关偏见治理。真人众包评判复杂专业问题时极易出现主观分歧，而在类别分布不均衡时直接统计表面一致百分比会被随机巧合掩盖真实噪声。数据工程普遍采用标注员间一致性（inter-annotator agreement，简称 IAA，扣除随机巧合一致期望后度量多名独立标注员评判信度的统计指标）实施准入质检。对于两名独立标注员在 $N$ 道样本上的离散评判序列，标准度量为 Jacob Cohen 提出的 Kappa 系数

$$\kappa = \frac{p_o - p_e}{1 - p_e}$$

其中 $p_o$ 为两人实际评判一致的观测比例，$p_e = \sum_c p_{A,c} \, p_{B,c}$ 为依据两人各自给出各类别边际频率独立相乘求和得到的随机巧合一致期望。$\kappa = 1$ 代表完全一致，$\kappa \le 0$ 表明标注质量退化至随机抛硬币水平；工业流水线通常要求黄金校准集与双盲抽检批次满足 $\kappa \ge 0.60$（多人轮换或存在漏标时推广为 Krippendorff's Alpha 系数），对低信度批次立即回溯排查提示词歧义或清退噪声标注员。为突破纯人工标注的成本瓶颈，Yuntao Bai 等人提出宪法人工智能（Constitutional AI）与基于人工智能反馈的强化学习（reinforcement learning from AI feedback，简称 RLAIF，用显式成文准则与细粒度评分量表驱动强裁判模型自动产出自我批评改写与成对偏好标签的对齐方法），让裁判模型先对照成文条款逐条写出优劣对比依据再给出胜负判定[^833-bai-constitutional-2022]。

无论偏好标签出自人类众包还是 AI 裁判，原始偏好集都会天然混入两类危害极大的统计捷径。第一类是长度偏见（length bias，又称冗长偏见 verbosity bias），人类与自动裁判在快速审阅时普遍倾向于将排版铺陈、字数更长但充满重复套话的回复判为胜出 $y_w$。若直接在 $\overline{|y_w|} \gg \overline{|y_l|}$ 的偏斜数据上运行 DPO，策略会迅速习得“无脑堆砌废话即可赚取高隐式奖励”的退化行为。工程去偏方案是在过滤单对相对长度差越界样本的基础上，贪心平衡优选更长与优选更短的正负样本配比，如下方核心算法所示。

```python
    bounded: list[tuple[int, dict[str, str]]] = []
    for item in pairs:
        lw, ll = len(item["chosen"]), len(item["rejected"])
        rel = abs(lw - ll) / max(lw, ll, 1)
        if rel <= max_rel_diff:
            bounded.append((lw - ll, item))

    selected: list[dict[str, str]] = []
    cum_diff = 0
    # 每次挑选令累计长度差绝对值最小的候选对，把批次整体长度偏差压向零
    remaining = list(bounded)
    while remaining:
        best_idx = min(
            range(len(remaining)),
            key=lambda i: abs(cum_diff + remaining[i][0]),
        )
        diff, chosen_pair = remaining.pop(best_idx)
        new_count = len(selected) + 1
        if abs(cum_diff + diff) / new_count <= max_mean_diff_chars:
            cum_diff += diff
            selected.append(chosen_pair)
```

该配平算子首先剔除单对内部优选达 420 字符而劣选仅 80 字符的极端废话膨胀样本，随后在候选池中逐步挑选使累计长度偏差逼近零的样本对，将保留集的平均绝对长度差压制在 2 个字符以内，彻底切断字数与胜出标签之间的伪相关性。第二类常见捷径是阿谀奉承偏见（sycophancy bias），即当用户提问中暗含错误事实前提或强烈主观诱导时，顺从讨好用户错误观点的回复往往在朴素好感度评选中胜出；偏好集必须定向构造反事实纠偏样本，将基于客观事实礼貌指出并纠正用户前提错误的回复严格标为 $y_w$，而将附和错误前提的迎合回复标为 $y_l$。

## 可验证奖励题库筛选与数据血缘治理

以 DeepSeek-R1 等推理模型为代表的实践表明，在数学推导、竞赛编程与形式化逻辑等具备客观真值的领域，进入后训练第三阶段时绕开易被钻空子的神经网络奖励模型，直接采用可验证奖励强化学习（reinforcement learning with verifiable rewards，简称 RLVR，在具备客观真值的任务上直接用确定性答案核验器或沙箱测试集赋予零一规则奖励以驱动长思维链涌现的强化学习范式，系统架构详见第 8.1.9 节），并配合组相对策略优化（group relative policy optimization，简称 GRPO，对同一题目在线采样一组轨迹并以组内奖励均值与标准差归一化计算优势信号的无评论家策略梯度算法），能够自发激发出自我反思、回溯验算与长程演绎能力[^833-deepseek-r1-2025]。由于第 8.1.9 节已揭示在线长思维链采样占据强化学习单步迭代耗时的 63% 至 87%，离线构建的 RLVR 题目库 $(x, V)$ 是否完成了反奖励黑客加固与难度窗口精筛，直接决定了昂贵在线采样集群的有效算力利用率。

奖励黑客（reward hacking，强化学习策略在探索中利用验证规则或测试环境漏洞骗取满分奖励而未真正学会目标能力的现象）在 RLVR 题库中主要通过三类渠道滋生，须在入库前封堵。第一类是可随机蒙对的选择题与判断题，四选一题目即使推理过程胡言乱语仍有 25% 概率撞中正确选项字母并获正向梯度，故数学与科学题库须改写为开放式精确数值与符号求解题并做等价根式规范化。第二类是编程题的脆弱单测与环境篡改漏洞，若仅附一两个固定测试点，策略极易用 `if-else` 硬编码特判或调用 `sys.exit(0)` 绕过断言，入库编程题须配备高覆盖率随机化隐藏属性测试集并将测试脚本置于受保护独立上下文中。第三类是格式偷懒漏洞，需在规则奖励中叠加轻量格式校验。

![RLVR 离线试探按最近发展区难度窗口剔除零方差废题及底层 DAG 数据血缘与评测去污门禁架构。](fig/rlvr_zpd_provenance.svg){width=94%}

封堵漏洞之后，题库工程的核心增效杠杆是依据模型当前的最近发展区（zone of proximal development，简称 ZPD，题目难度恰好落在当前模型既非稳拿满分也非完全无解、能够通过组采样探索产出显著正负对比梯度的可学区间）实施在线前难度窗口筛题。在 GRPO 算法中，训练器对每道题 $x$ 在线并行采样 $G$ 条轨迹获得二元奖励 $\{r_1, \dots, r_G\} \in \{0, 1\}^G$，组内优势由奖励减去组均值再除以组标准差算出。倘若某道题过于简单导致组内全对（经验通过率 $\hat{p} = 1.0$），或过于超纲乃至标准答案本身残缺导致组内全错（$\hat{p} = 0.0$），组内全部 $G$ 条轨迹的奖励完全相等，伯努利奖励方差 $\hat{p}(1 - \hat{p}) = 0$，算出的相对优势与反向传播策略梯度恒等于零。为此，数据流水线在启动大规模在线强化学习前，会先用当前基座或 SFT 模型对候选大题库每题离线试探采样 $k$ 次，仅保留经验通过率落在中间窗口 $\hat{p} \in [p_{\min}, p_{\max}]$（如 $[0.125, 0.875]$）的高奖励方差题目，并随策略能力进阶分阶段轮换更高难度的课程题包，具体筛选逻辑如下所示。

```python
def filter_rlvr_prompts_by_difficulty(
    problems: list[dict[str, Any]],
    p_min: float = 0.125,
    p_max: float = 0.875,
    min_unit_tests: int = 3,
) -> list[dict[str, Any]]:
    """剔除可猜中选择题与弱测试集漏洞，筛选处于基座最近发展区难度窗口的 RLVR 题目。"""
    curated: list[dict[str, Any]] = []
    for prob in problems:
        if prob.get("is_multiple_choice", False):
            continue
        if prob.get("kind") == "code" and prob.get("num_tests", 0) < min_unit_tests:
            continue
        k_rollouts = int(prob["k_rollouts"])
        c_pass = int(prob["c_pass"])
        p_hat = c_pass / k_rollouts
        if p_min <= p_hat <= p_max:
            reward_var = p_hat * (1.0 - p_hat)
            enriched = dict(prob)
            enriched["pass_rate"] = p_hat
            enriched["reward_variance"] = reward_var
            curated.append(enriched)
    curated.sort(key=lambda item: item["reward_variance"], reverse=True)
    return curated
```

以 50,000 道原始收集的数学与代码候选题目送入在线强化学习集群（组采样规模 $G = 16$，单条长思维链平均生成 4,000 词元）为例核算这一离线筛题的吞吐收益。假设离线 $k = 16$ 次试探测得其中 20,000 道为基础送分题（$\hat{p} = 1.0$）、15,000 道为超纲或题干残缺脏题（$\hat{p} = 0.0$），仅有 15,000 道落在 $0.125 \le \hat{p} \le 0.875$ 的最近发展区窗口内。若不做筛选直接全量上线训练一轮，集群需在线生成 $50,000 \times 16 \times 4,000 = 3.2 \times 10^9$ 个解码词元并执行 800,000 次沙箱核验，其中高达 70% 的组采样（合计 $2.24 \times 10^9$ 个长尾解码词元）产出的组内相对优势恒为零，对策略更新毫无贡献。执行最近发展区筛题后，单轮在线解码词元直接降至 $9.6 \times 10^8$ 个，每一组在线采样均稳定贡献高信噪比的正负对比梯度，在同等训练卡时预算下将有效参数更新步数与采样集群有效算力利用率同步提升了 3.33 倍。

贯穿合成扩增与后训练三阶段漏斗的底层基石，是全生命周期数据血缘（data provenance，以有向无环图 directed acyclic graph 简称 DAG 形式记录每条样本从源统一资源标识符 uniform resource identifier 简称 URI、许可证标签，到教师模型版本、提示词哈希与沙箱核验日志的不可篡改溯源清单）。完备的数据血缘账本（如 `build_provenance_record` 构建的链式摘要与准入核查）在生产系统中承担三项职责，一是商用许可证静态审计，在打包商用训练集前按许可证白名单一键拦截受限衍生分支；二是线上坏例精准回滚，当灰度模型出现特定工具调用漏填字段或刻板拒答时，直接按提示词模板 SHA-256 哈希或缺陷验证镜像版本剥离受污染子批次并增量重训；三是评测基准零泄漏防火墙，联合 13-gram 长片段匹配与语义向量近邻检索对公开及保留评测集执行双向去污扫描，检出疑似改写污染即连同派生树整体熔断隔离。

纵观全节，从阻断递归模型坍塌的外部验证拒绝采样，到前缀键值缓存复用与千核沙箱解耦的高吞吐合成流水线，再到后训练三阶段的质量精筛与全链路血缘治理，各环节的数据形态、质量准入判据与核心系统防线汇总如下表。当这套数据工程漏斗产出的洁净语料驱动基座完成预训练与后训练蜕变之后，系统工程的焦点随即转向模型出口一侧的客观把关；如何构建防污染的多维基准评测集、消除大模型自动裁判的位置与冗长偏见并在生产流量中持续监控生成质量漂移，正是下一小节“模型评测”即将展开的核心议题。

| 数据阶段或合成范式 | 核心输入与产出数据形态 | 质量准入与外部验证机制 | 关键系统与算法风险防线 |
| --- | --- | --- | --- |
| 教材化重写与指令演化 | 网页片段或种子指令转化为结构化教材及深广度指令集 | 质量分类器打分、ROUGE-L 去重与无解退化指令淘汰 | 保持真实人类锚点配比 $\alpha$，严防模型坍塌与评测改写泄漏 |
| 外部验证器拒绝采样 | 对难题高温并行采样 $k$ 路，留存通过确定性验证的轨迹 | 编译器加隐藏单元测试、符号代数引擎与形式化证明核验 | 前缀键值缓存复用加 GPU 与 CPU 隔离沙箱异步解耦，双层去重 |
| 有监督微调（SFT）数据 | 多轮结构化对话与工具调用序列，仅对助手词元计算损失 | LIMA 少而精复杂度分层、JSON 模式参数合法性严格校验 | 均衡技能领域与精准拒答边界，剥离工具报错死循环脏轨迹 |
| 人类与 AI 偏好对齐数据 | 同一上下文提示下的成对优选与劣选回复 $(x, y_w, y_l)$ | Cohen's Kappa 与 Alpha 信度门禁、宪法准则与量表评判 | 成对长度分层配平切断冗长捷径，注入反事实纠偏抑制阿谀奉承 |
| 可验证奖励（RLVR）题库 | 开放式可验证求解题与确定性规则核验器 $(x, V)$ | 离线 $k$ 次试探筛选 $\hat{p} \in [p_{\min}, p_{\max}]$ 最近发展区 | 剔除可猜中选择题，受保护隐藏单测防奖励黑客，消除零梯度采样 |

[^833-villalobos-data-2024]: Pablo Villalobos 等在 ICML 2024 发表 *Will We Run Out of Data? Limits of LLM Scaling Based on Human-Generated Data*，系统测算了公开互联网高质量人类文本存量增长曲线与大模型训练词元需求的交叉窗口。
[^833-shumailov-collapse-2024]: Ilia Shumailov、Zakhar Shumaylov、Yiren Zhao、Yarin Gal、Ross Anderson 等在 *Nature*（2024）发表 *AI Models Collapse When Trained on Recursively Generated Data*，从有限样本抽样方差与函数近似误差两方面严格证明了无验证递归拟合合成数据导致长尾灭绝的机理。
[^833-gunasekar-phi-2023]: Suriya Gunasekar 等在 *Textbooks Are All You Need*（2023）中验证了利用结构化主题种子引导强模型合成高信息密度教材级代码与讲义对小参数模型学习效率的显著提升。
[^833-wang-selfinstruct-2023]: Yizhong Wang 等在 ACL 2023 发表 *Self-Instruct: Aligning Language Models with Self-Generated Instructions*，提出了从 175 条人工种子任务自举扩增指令集并经 ROUGE-L 去重的经典流程。
[^833-xu-wizardlm-2023]: Can Xu 等在 ICLR 2024 发表 *WizardLM: Empowering Large Pre-Trained Language Models to Follow Complex Instructions*，提出了沿深度与广度双轴受控变异复杂指令的 Evol-Instruct 框架。
[^833-zhou-lima-2023]: Chunting Zhou 等在 NeurIPS 2023 发表 *LIMA: Less Is More for Alignment*，提出表层对齐假说并证实 1,000 条高一致性精选示范在有监督微调中的高杠杆效应。
[^833-bai-constitutional-2022]: Yuntao Bai 等在 *Constitutional AI: Harmlessness from AI Feedback*（2022）中确立了以成文准则驱动自我批评改写与人工智能成对偏好反馈（RLAIF）的对齐路线。
[^833-deepseek-r1-2025]: DeepSeek-AI 在 *DeepSeek-R1: Incentivizing Reasoning Capability in LLMs via Reinforcement Learning*（2025）中大规模验证了在客观可核验题库上直接应用可验证奖励强化学习（RLVR）与 GRPO 激发长链推理的有效性；无偏 $\text{pass@}k$ 估计量源自 Mark Chen 等 *Evaluating Large Language Models Trained on Code*（2021）。

## 参考来源

| 来源类型 | 课程、论文或技术报告名称 | 核心核实内容与对应知识点 |
| --- | --- | --- |
| 大学课程 | UC Berkeley *Scalable AI: Bridging Theory, Understanding, and Practice*（2026 春 Lectures 12–15） | 有监督微调损失掩码与少而精原则、工具调用轨迹 JSON 清洗、偏好对齐去偏及可验证奖励强化学习题库与沙箱环境设计 |
| 大学课程 | UC San Diego CSE 234 *Data Systems for Machine Learning*（Hao Zhang 主讲，2025–2026 学年） | 大规模离线合成数据系统架构、前缀键值缓存批推理解码加速、双层近似与语义去重及后训练数据闭环成本核算 |
| 学术论文 | Pablo Villalobos et al., *Will We Run Out of Data? Limits of LLM Scaling Based on Human-Generated Data* (ICML 2024) | 公开互联网高质量人类生成文本有效存量上限与前沿大模型训练消耗速率测算 |
| 学术论文 | Ilia Shumailov et al., *AI Models Collapse When Trained on Recursively Generated Data* (*Nature*, 2024) | 无外部验证多代递归重训练引发分布方差收缩、香农熵衰减与罕见长尾模式永久灭绝的理论与实验分析 |
| 技术报告 | Suriya Gunasekar et al., *Textbooks Are All You Need* (Phi-1 Technical Report, 2023) | 教材化知识重写提升单位词元信息密度与小模型编程推理吸收效率的实证研究 |
| 学术论文 | Yizhong Wang et al., *Self-Instruct* (ACL 2023) & Can Xu et al., *WizardLM* (ICLR 2024) | 人工种子自举指令生成、ROUGE-L 相似度过滤及深度与广度双轴受控指令演化（Evol-Instruct） |
| 学术论文 | Chunting Zhou et al., *LIMA: Less Is More for Alignment* (NeurIPS 2023) | 表层对齐假说、有监督微调阶段指令质量与风格一致性相对粗糙数据规模的决定性优势 |
| 技术报告 | Yuntao Bai et al., *Constitutional AI: Harmlessness from AI Feedback* (Anthropic, 2022) | 基于成文宪法准则的自我批评改写与人工智能成对偏好反馈对齐（RLAIF） |
| 技术报告 | DeepSeek-AI, *DeepSeek-R1* (arXiv:2501.12948, 2025) & Mark Chen et al., *Codex* (arXiv:2107.03374, 2021) | 无偏组合 $\text{pass@}k$ 估计器、可验证奖励强化学习（RLVR）反奖励黑客与组相对策略优化最近发展区筛题 |
