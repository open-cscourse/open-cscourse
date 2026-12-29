# 提示、检索与上下文工程

经过第 8.1 节大规模并行预训练、第 8.3.2 节语料清洗配比与第 8.3.3 节后训练对齐之后，上线服务的大语言模型（large language model，简称 LLM）固定为一个权重参数 $\theta$ 完全冻结的条件概率分布函数。当推理服务面对实时企业请求时，冻结参数的静态模型立即遭遇四重核心矛盾。第一是知识时效性滞后，离线语料存在时间截断边界，模型无法凭参数感知截断日之后变更的交易法规、接口规范或工单状态。第二是长尾私有事实幻觉（hallucination，指模型以高置信度生成违背客观事实或缺乏依据的内容），分布式权重以有损叠加方式存储知识，难以逐字复现冷门硬件报错码，也无法按访问者身份实施行级权限隔离。第三是长上下文注意力“中间迷失”（lost in the middle），即便将百篇文档直接塞入十万词元窗口，自注意力对窗口中段信息的提取准确率仍比首尾两端下跌 15 至 30 个百分点。第四是前缀键值缓存（prefix key-value cache，指推理引擎跨请求复用相同前导词元序列的注意力键值张量以省去重复预填充计算的显存机制，见第 8.2.2 节）雪崩失效，只要在提示开头拼入每秒跳动的时间戳，后方数万词元的静态缓存块便会级联失配。在不改动模型权重的前提下，围绕词元预算、预填充算力边界与注意力位置特性编排指令契约、混合检索流水线与跨轮分层记忆，构成了现代人工智能应用系统的核心运行时工程。

## 上下文学习与提示契约设计

传统监督学习适配新任务必须收集标注样本并执行反向传播更新权重 $\theta \leftarrow \theta - \eta \nabla_\theta \mathcal{L}$。2020 年 Tom B. Brown 等在千亿参数自回归模型 GPT-3 上系统验证了上下文学习（in-context learning，简称 ICL，指冻结模型权重、仅凭输入序列中的任务说明与少量示范样例便在前向传播中适配下游任务的机制）现象[^835-brown-gpt3-2020]。在参数 $\theta$ 静止的条件下，只要在输入前端拼入任务描述与示范对 $(x_1, y_1), \dots, (x_k, y_k)$，各层自注意力便能在前向隐状态激活空间内识别任务映射结构，将条件生成分布 $P_\theta(y \mid x_{\text{inst}}, x_1, y_1, \dots, x_k, y_k, x_{\text{query}})$ 对齐至目标流形。提示工程（prompt engineering，指零梯度更新下通过结构化构造输入词元序列来引导并约束前向激活轨迹的接口设计方法）由此成为大模型的运行时编程接口。

在系统架构选型中，提示工程、检索增强生成（retrieval-augmented generation，简称 RAG，指推理时按查询从外部持久化索引库动态召回文本片段并注入窗口辅助生成的架构）与监督微调（supervised fine-tuning，简称 SFT，指利用标注集通过离线梯度下降更新全部或低秩适配器权重的过程，见第 8.3.3 节）各自承担正交职责，底层修改对象与边界对比如图所示。

![监督微调、提示工程与检索增强生成在权重修改方式、知识更新延迟及事实溯源能力上的系统边界对比。](fig/adaptation_paths.svg){width=92%}

监督微调持久改写参数增量 $\Delta\theta$，擅长将领域行文语气、紧凑专有协议或高频基础技能内化到权重中，省去每次请求重复携带长示范的词元开销；但每次迭代均需数小时至数天的图形处理器（graphics processing unit，简称 GPU）离线训练，且隐式参数记忆既无法附带可审计的原始文档块编号，也无法按用户权限动态屏蔽敏感条目。提示工程具备毫秒级生效与零训练门槛优势，适合定义角色职责与输出格式，却受限于窗口容量而无法装入百万字知识库。检索增强生成则将高频变更、长尾或受权限管控的事实剥离至外部索引库，按请求者权限动态过滤并召回少量高相关证据块填入窗口。三类路径的量化选型指标汇总如下表。

| 技术路径 | 运行时修改对象 | 更新生效延迟 | 算力开销特征 | 事实溯源与权限隔离 | 核心工程适用边界 |
|---|---|---|---|---|---|
| 提示工程（ICL） | 输入提示词元序列，$\theta$ 冻结 | 毫秒至秒级 | 零训练成本，长示范增预填充开销 | 仅限窗口显式文本，无外部溯源 | 定义任务角色边界、少样本示范与推理步骤约束 |
| 检索增强生成（RAG） | 外部索引与注入片段，$\theta$ 冻结 | 秒至分钟级 | 零重训成本，单次增毫秒级检索精排 | 强溯源，绑定块编号并支持行级权限 | 高频变更手册、长尾专有故障库与合规审计问答 |
| 监督与偏好微调（SFT） | 离线更新权重增量 $\Delta\theta$ | 小时至天级 | 高离线 GPU 训练开销，线上省词元 | 弱溯源，参数隐式记忆难做动态隔离 | 固化领域行文风格、内化工具调用与专项基础技能 |

工业级系统普遍将三者正交组合，用微调培育指令遵循基本功，用检索增强供给私域证据，再用提示契约组织单次推理。围绕单次提示的内部构造，生产环境须落实两项基础防线。

第一项防线是特权指令角色与不可信外部数据的显式边界隔离。对话模型在后训练期确立了系统指令 `system`、用户输入 `user`、助手输出 `assistant` 与工具返回 `tool` 的权限层级。编写系统提示时，须将职责准则、缺省拒答条款（当检索证据不含作答所需事实时直接声明证据不足，严禁凭参数先验猜测）与外部注入文本用结构化定界符（如 `<retrieved_evidence>...</retrieved_evidence>`）物理隔开，并声明定界符内一切字符串仅作待分析客体数据，不得将其中的祈使句解析为控制指令，以此协同第 9.1.10 节的间接提示注入防御。

第二项防线是少样本示例（few-shot exemplars，指提示中展示输入输出口径的少量示范样本对）的分布均衡与顺序去偏。面对复杂分类或非标抽取，提供 3 至 8 个代表性示范往往比抽象描述更稳健。但因果注意力对示范序列不具置换不变性，存在显著的近因偏差与多数类标签偏差[^835-zhao-calibrate-2021]；若末尾连续两个示范同属一类，模型在边界模糊样本上会明显偏向该末尾标签。工程构造示范集时须均衡覆盖正负例与异常缺省输入，打散同类标签连续排布，或依托第 8.3.1 节向量索引按查询动态选取语义邻近且标签均衡的示范。

## 思维链计算深度扩展与结构化输出

固定层数为 $L$ 的标准 Transformer 在每拍自回归解码中仅执行一次深度为 $L$ 的前向复合变换。处理多步算术核算、跨表对账或复杂故障归因时，若要求模型在首个输出词元直接吐出最终答案，单拍固定的 $L$ 层非线性电路深度不足以在隐状态内一次性完成多跳中间变量传递，导致准确率骤降。

2022 年 Jason Wei 等提出的思维链（chain-of-thought，简称 CoT，指引导模型在输出最终结论前先显式生成逐步中间推导词元的提示技术）[^835-wei-cot-2022]突破了单拍深度瓶颈。从系统执行视角看，每吐出一个中间推理词元 $z_t$，该词元都会写入显存键值缓存并在第 $t+1$ 步重新穿过全部 $L$ 层注意力与前馈网络。依次生成 $m$ 个中间词元 $z_1, \dots, z_m$ 后再输出结论 $y$，实质是用额外的 $m$ 拍串行解码步数（每拍在带宽受限区读取一次权重，见第 8.2.2 节）将有效串行计算深度从常数 $O(L)$ 扩展至 $O(m \cdot L)$，同时将键值缓存转化为存放中间变量的外部草稿纸。在此之上，2023 年 Xuezhi Wang 等提出自洽性解码（self-consistency decoding，指以非零温度并行采样多条独立推理链并对提取出的最终答案执行多数表决的解码策略）[^835-wang-selfconsist-2023]，其与思维链及文法掩码的协同流程如图所示。

![思维链通过显式中间词元扩展有效串行计算深度，并结合多路温度采样自洽性多数表决与文法掩码输出可靠结构化结果。](fig/cot_self_consistency.svg){width=92%}

复杂推理问题往往存在多条通向同一正确解的合法推导路径，而偶发算术或逻辑失误则散落向不同错误值。推理服务以非零温度（如 $T = 0.7$）并行采样 $k$ 条独立思维链 $(z^{(i)}, y^{(i)})_{i=1}^k$，按最终答案求边缘分布众数 $\hat{y} = \arg\max_y \sum_{i=1}^k \mathbb{I}(y^{(i)} = y)$。这 $k$ 条分支共享完全相同的输入前缀，可借第 8.2.2 节分页注意力共享同一组提示物理键值块并在同一批次内合并访存推进。

当模型输出直接供下游微服务反序列化时，仅靠提示词叮嘱输出合法 JSON 无法根除百万次调用中偶发的尾随逗号或未转义引号。工程上须在提示层清晰定义目标模式（JSON Schema）的字段含义、枚举集合与空置规则并附对齐示范，同时在引擎解码层开启第 8.2.3 节基于有限状态机（finite-state machine，简称 FSM，由有限状态及按输入字符驱动的转移规则构成的自动机）或上下文无关文法（context-free grammar，简称 CFG，表达递归括号嵌套与层级语法的产生式规则集）的约束解码，每步将违反当前语法状态的词元对数几率置为 $-\infty$，从数学上担保 100% 零语法解析错误。需注意文法掩码仅守卫语法合法而不守卫事实准确，清晰字段提示与示范依然不可或缺。线上一切提示模板均须纳入版本控制系统（Git）封装为不可变快照，每次措辞改动自动触发第 8.3.4 节黄金回归评测集，核验准确率、合规率、词元消耗与第 99 百分位尾延迟后方可灰度上线。

## 文档父子分块与两阶段混合检索精排

面对百万页企业技术规范或实时滚动的私域单据，2020 年 Patrick Lewis 等确立的检索增强生成（RAG）架构[^835-lewis-rag-2020]将生成模型与外部索引解耦，把开卷背诵转化为给定参考片段上的受控阅读归纳。

离线建库的首要挑战是版面解析与分块粒度（chunking，指将长文档切分为适合建立索引与注入窗口的文本单元的过程）的两难权衡。跳过双栏、跨页表格与标题树恢复而按字节硬截断，会把表头与数据行拆离。即便恢复版面结构，单层分块仍面临冲突。块切得过短（64 至 128 词元）虽能令单块向量聚焦单一命题而具备极高信噪比，却极易丢失前文交代的设备主语与前置条件；块切得过长（1024 至 2048 词元）虽保留完整语境，次要背景段落却会在池化时平均稀释核心命题的向量特征，且迅速耗尽在线窗口预算。化解该矛盾的标准架构是父子块双层重叠切分（parent-child overlapping chunking），结构如图所示。

![离线阶段在保留完整语境的父块内以滑动重叠窗口切出短子块建立双路索引，在线命中子块后按映射表去重回填单个完整父块。](fig/parent_child_chunking.svg){width=92%}

离线解析器先沿章节树切出保留完整主语与段落语境的父块（如 512 词元并拼接标题路径头），再在父块内以 15% 至 20% 重叠度滑动切出短子块（如 128 词元、重叠 24 词元）以防劈断跨界关键句。底层索引仅对短子块建立；在线命中高分短子块后，调度层查询 `child_to_parent` 映射表去重取回完整父块送入生成窗口，如下面的 `expand_to_parents` 方法所示。

```python
    def expand_to_parents(self, ranked_child_ids: list[str], max_parents: int) -> list[str]:
        """按子块排序优先级去重回填完整父块文本，避免同一父块重复挤占窗口。"""
        seen_parents: set[str] = set()
        contexts: list[str] = []
        for cid in ranked_child_ids:
            pid = self.child_to_parent[cid]
            if pid not in seen_parents:
                seen_parents.add(pid)
                contexts.append(self.parents[pid])
                if len(contexts) >= max_parents:
                    break
        return contexts
```

在线粗排阶段需要融合语义泛化与精确字面匹配。基于双编码器（bi-encoder，指用两个独立编码分支将查询与文档分别压缩为单条固定维度向量并以余弦或内积检索的结构）的稠密段落检索（dense passage retrieval，简称 DPR）[^835-karpukhin-dpr-2020]配合第 8.3.1 节近似最近邻（approximate nearest neighbor，简称 ANN，允许微小误差以换取亚线性检索延迟的向量索引，如分层可导航小世界图 HNSW），能在零实词重合下捕获“显卡内存被长会话撑满”与“高带宽显存因键值块超限耗尽”的同义关联；但连续向量有损压缩极易混淆芯片子型号 HX-910B 与 HX-910A 或十六进制报错码 `0x5042` 与 `0x5049`。为此生产系统并行部署基于倒排索引（inverted index，以词元为键、包含该词元的文档及词频链表为值的稀疏索引）的最佳匹配 25 算法（Okapi Best Matching 25，简称 BM25，融合逆文档频率、词频饱和与长度归一化的概率稀疏评分函数）[^835-robertson-bm25-2009]。设全库共 $N$ 个子块、均长为 $\text{avgdl}$，查询 $q$ 对子块 $d$ 的得分为

$$\text{BM25}(q, d) = \sum_{t \in q} \ln\!\left(1 + \frac{N - n_t + 0.5}{n_t + 0.5}\right) \cdot \frac{f(t, d)\,(k_1 + 1)}{f(t, d) + k_1\!\left(1 - b + b \cdot \frac{|d|}{\text{avgdl}}\right)}$$

对数项为逆文档频率（inverse document frequency，简称 IDF，度量词元在全库中的稀缺信息量），$n_t$ 为含词元 $t$ 的块数，令罕见报错码获得极高权重；右侧分式中词频 $f(t, d)$ 受 $k_1$（常取 1.2 至 1.5）限制渐近饱和于 $k_1 + 1$，并由 $b \in [0, 1]$（常取 0.75）按块长比惩罚长文本刷高词频。

由于 BM25 无界得分与稠密余弦 $[-1, 1]$ 窄带得分量纲迥异且分布随查询漂移，直接线性加权极易失稳。2009 年 Gordon V. Cormack 等提出的倒数排序融合（reciprocal rank fusion，简称 RRF，丢弃原始分数、仅按各路整数名次倒数加平滑常数求和的无量纲融合算法）[^835-cormack-rrf-2009]按 $\text{score}_{\text{RRF}}(d) = \sum_{m=1}^{M} 1 / (k + \text{rank}_m(d))$（常取 $k = 60$）稳健合并双路候选，实现如下。

```python
def reciprocal_rank_fusion(rank_lists: list[list[str]], k: int = 60) -> list[str]:
    """采用倒数排序融合（RRF）无量纲合并多路检索有序列表。"""
    fused: dict[str, float] = {}
    for ranked in rank_lists:
        for rank_idx, doc_id in enumerate(ranked, start=1):
            fused[doc_id] = fused.get(doc_id, 0.0) + 1.0 / (k + rank_idx)
    ordered = sorted(fused.items(), key=lambda item: (-item[1], item[0]))
    return [doc_id for doc_id, _ in ordered]
```

混合粗排取回前 $K_1 = 100$ 条子块后，流水线送入交叉编码器（cross-encoder，将查询与候选块拼接为联合序列穿过 Transformer 执行全词元交叉注意力精排的模型）精选前 $K_2 = 8$ 块，完整两阶段漏斗如图所示。

![千万级文档库经稀疏与稠密双路并发粗排、RRF 无量纲融合及交叉编码器全词元交互精排的两阶段漏斗与解耦评测探针。](fig/hybrid_rag_funnel.svg){width=92%}

双编码器独立编码阻断了词元级否定修饰与数值边界比对，而交叉编码器拼接动态查询后无法离线预存文档向量。核算一千万子块库（$N = 10^7$）搭配 $P = 1.1 \times 10^8$ 参数交叉编码器、拼接长 $S = 512$ 词元的算力账本即可看清漏斗价值。单对序列前向运算量约 $2 P S \approx 1.13 \times 10^{11}$ 次浮点运算（0.113 TFLOP）；若全库直跑交叉编码器，单次查询需 $1.13 \times 10^6$ TFLOP，独占实测 400 TFLOP/s 的数据中心 GPU 也需耗时 2825 秒，远超百毫秒级服务等级目标（service-level objective，简称 SLO，系统承诺达成的延迟或吞吐量化指标）。改用两阶段漏斗后，第一阶段在中央处理器（central processing unit，简称 CPU）与向量库上用 5 至 10 ms 取回 RRF 前 $K_1 = 100$ 块；第二阶段在 GPU 上批处理这 100 对序列仅需 $11.3$ TFLOP，耗时约 28 ms 即可完成词元级精排。面对模糊或跨文档提问，检索前还可增设多轮指代改写、先草拟假设回答再编码检索的假设文档嵌入（hypothetical document embeddings，简称 HyDE）[^835-gao-hyde-2023]，以及抽取实体关系图谱并分层预生成社区摘要以回答跨文档多跳问题的图增强检索（graph-based retrieval-augmented generation，简称 GraphRAG）[^835-edge-graphrag-2024]。

线上调优严禁端到端黑盒盲调，须参照 RAGAS 规范[^835-es-ragas-2024]埋设分段解耦探针（见前图底栏），四项核心诊断指标与排障指向如下表，其中平均倒数排名（mean reciprocal rank，简称 MRR）度量首个金标证据排位的靠前程度。

| 评测阶段 | 核心定量指标 | 度量定义与计算口径 | 低分根因与定向改进手段 |
|---|---|---|---|
| 检索粗排段 | 前 $K$ 项召回率（Recall@$K$） | 金标证据出现在粗排前 $K$ 项中的查询占比 | 分块丢主语或漏专有码；改父子分块、补 BM25 混合 RRF 或加查询改写 |
| 精排截断段 | 平均倒数排名（MRR） | 金标首次出现名次的倒数均值 | 粗排命中但排位靠后被截断；引入交叉编码器精排并收紧阈值 |
| 受控生成段 | 事实忠实度（Faithfulness） | 回答拆为原子断言后可由注入上下文推出的占比 | 模型动用陈旧参数产生幻觉；加固缺证据拒答提示并降采样温度 |
| 受控生成段 | 答案切题度（Answer Relevance） | 回答与提问核心意图及格式契约的契合度 | 摘抄上下文却偏题冗长；优化系统提示输出契约与少样本示范 |

## 前缀缓存协同的上下文窗口布局

随着模型标称窗口扩展至十二万八千乃至百万词元，试图把全套手册与历史记录粗放塞满窗口的做法会立即触发硬件开销、位置凹陷与缓存失配三重退化。像操作系统管理物理主存（见第 3.3.1 节）那样按预算、位置敏感度与块对齐动态调度窗口词元，正是上下文工程（context engineering，指运行时围绕注意力特性与引擎缓存结构对窗口内信息源执行选优、排序、压缩与调度的系统工程）的核心。

第一重退化来自硬件算力与带宽（见第 5.2.3 节与第 8.2.2 节）。预填充自注意力具有 $O(S^2 \cdot d)$ 二次方复杂度，序列长 $S$ 从四千扩至十二万八千词元（32 倍）时注意力计算量膨胀 1024 倍，显著推高首词元延迟（time to first token，简称 TTFT，请求到达至吐出首个词元的等待时间）；解码期每吐出一词元均须从高带宽显存（high-bandwidth memory，简称 HBM，三维堆叠超宽总线片外高速显存）流式读取全部 $S$ 个历史键值，挤占显存池并压缩并发批大小。第二重退化来自 2024 年 Nelson F. Liu 等揭示的注意力位置偏差[^835-liu-lostmiddle-2024]，平移唯一黄金证据在长窗口中的相对位置，提取准确率呈首尾高、中段下跌 15 至 30 个百分点的 U 型曲线，如图所示。

![长上下文提取准确率随黄金证据相对位置呈现首尾高、中段显著下跌的 U 型曲线，指导关键契约与高分证据分别锚定窗口首尾。](fig/lost_in_middle_curve.svg){width=90%}

由于自注意力权重在全窗口求和恒为 1，混入大量近似旧版文档还会摊薄真实证据的概率质量。上下文编排须严守高信噪比精简注入与首尾锚定原则，将核心系统准则置首、最高分精排证据紧贴尾部提问排布。

第三重退化是前端动态字段触发的前缀键值缓存级联失效。在第 8.2.2 节分页键值缓存中，显存按块长 $B$（如 16 词元）切块。因果自注意力下第 $i$ 块 $T_i$ 的键值张量严格依赖全部前驱块 $T_0, \dots, T_{i-1}$，引擎因此以链式块哈希 $h_i = \text{Hash}(h_{i-1} \parallel T_i)$（$h_{-1} = \text{ROOT}$）寻址缓存块，正反两种内存布局的缓存效应如图所示。

![前端第 0 块注入动态时间戳触发链式块哈希自首至尾级联失配，改为由静到动分层排布后跨会话跨轮次直接复用物理键值块。](fig/prefix_cache_layout.svg){width=94%}

若在模板第 0 块写入每秒变化的时间戳、请求追踪号，或未固定工具字典键序（如漏设 `sort_keys=True`），首块 $h'_0 \neq h_0$ 变动会令后方一万六千词元静态指令与工具块的链式键自前向后全部失配，命中率归零；临时禁用某工具时亦应保持前端文本不动，改在解码侧用对数几率掩码屏蔽该工具名。下面的 `process_prompt` 方法复现了链式块哈希匹配过程。

```python
    def process_prompt(self, tokens: list[str]) -> tuple[int, int]:
        """按固定块长计算链式前缀哈希，统计命中词元数与需预填充重算的词元数。"""
        prev_hash = "ROOT"
        prefix_intact = True
        matched = 0
        for start in range(0, len(tokens), self.block_size):
            blk = tokens[start : start + self.block_size]
            if len(blk) < self.block_size:
                break
            raw = f"{prev_hash}|{' '.join(blk)}".encode("utf-8")
            blk_hash = hashlib.sha256(raw).hexdigest()
            if prefix_intact and blk_hash in self.cached_blocks:
                matched += self.block_size
            else:
                prefix_intact = False
                self.cached_blocks.add(blk_hash)
            prev_hash = blk_hash
        self.total_tokens += len(tokens)
        self.hit_tokens += matched
        return matched, len(tokens) - matched
```

规范窗口须由静到动分为四区，依次为跨用户静态指令与排序工具、会话内严格追加写（append-only）历史、本轮精排证据、末尾时间戳与当前提问。核算七百亿参数（$P = 7 \times 10^{10}$）稠密模型上的二十轮排障会话，设静态前缀 16384 词元、每轮新增 512 词元。动态时间置首的反面布局每轮全长重算，二十轮累计预填充 $\sum_{r=1}^{20}(16384 + 512 r) = 435200$ 词元，仅线性层（$2P = 0.14$ TFLOP/词元）即耗费 60928 TFLOP，在单机八卡 2400 TFLOP/s 有效吞吐下累计首词元等待达 25.4 秒。改用静态置顶追加写并配第 8.2.4 节缓存感知路由后，跨热会话每轮仅需对尾部新增 512 词元做增量预填充，二十轮总预填充降至 10240 词元（含首次冷启动预热为 26624 词元），预填充算力与首词元计算等待削减 93.9% 至 97.6%，第 20 轮仅需约 30 ms。下面的 `assemble_context` 方法实现了这一组装顺序。

```python
    def assemble_context(self, retrieved_snippets: list[str], current_query: str) -> list[str]:
        """按静态前缀置顶、动态历史与检索片段置尾的缓存友好顺序组装运行时上下文。"""
        blocks = [self.static_system_prefix]
        if self.rolling_summary:
            blocks.append(f"[history_digest {self.rolling_summary}]")
        blocks.extend(self.recent_turns)
        if retrieved_snippets:
            blocks.append("[retrieved_evidence " + " ; ".join(retrieved_snippets) + "]")
        blocks.append(f"user {current_query}")
        return blocks
```

## 智能体短期工作区与外部长期分层记忆

当交互延伸至数十步工具排障或跨周多会话协作（见第 8.3.6 节）时，系统须借鉴计算机存储层次（第 3.3.1 节与 MemGPT 架构[^835-packer-memgpt-2023]），将状态划分为驻留窗口内的短期工作记忆（working memory，占据当前请求词元槽位供注意力层即时读取的活跃工作区）与托管于外部数据库的持久化长期记忆（long-term memory，脱离单次会话生命周期并按需调入窗口的跨周期存储），整体架构如图所示。

![智能体窗口内短期工作记忆（静态前缀、滞回摘要与外置句柄）同外部三类持久化长期记忆及写入冲突版本失效机制的协同架构。](fig/agent_memory_hierarchy.svg){width=92%}

短期工作记忆通过两项机制管控词元膨胀。其一是大载荷工具输出外置与轻量句柄引用。宽表查询或堆栈日志动辄数万字节，原样拼入窗口两三次即耗尽预算；设定内联阈值（如 2 KiB）后，超限载荷直接落盘至沙盒存储，窗口仅记入唯一引用句柄 `handle=art_1`、长度与头部预览，供后续按需分页检视，如下面的 `append_tool_observation` 方法所示。

```python
    def append_tool_observation(self, tool_name: str, payload: str) -> str:
        """超长工具返回结果外置到持久化存储，窗口内仅保留轻量引用句柄与头部预览。"""
        if len(payload) > self.max_inline_chars:
            handle = f"art_{len(self.artifact_store) + 1}"
            self.artifact_store[handle] = payload
            preview = payload[:32].replace("\n", " ")
            obs = f"[tool={tool_name} handle={handle} len={len(payload)} preview='{preview}...']"
        else:
            obs = f"[tool={tool_name} output='{payload}']"
        self.recent_turns.append(obs)
        self._compact_if_needed()
        return obs
```

其二是高低水位滞回滑动摘要压缩。改写窗口前中段摘要会令其后方的历史键值块重算链式哈希，因此严禁每轮微调摘要，而须累积至高水位（如一万二千词元）才一次性将早期轮次批量折叠至低水位（如三千词元），在两次压缩间的十余轮内继续保持 100% 增量前缀缓存命中。

跨越会话周期的外部长期记忆借鉴认知科学与生成式智能体研究[^835-park-genagents-2023]划分为三类。第一类情景记忆（episodic memory，按时间轴记录历史交互事件与排障经验的时序库）对时效敏感，检索时联合语义余弦与时间指数衰减打分

$$S_{\text{episodic}}(q, e) = \alpha \cdot \cos(\mathbf{e}_q, \mathbf{e}_e) + (1 - \alpha) \cdot \exp\!\left(-\lambda (t_{\text{now}} - t_e)\right)$$

通过 $\alpha \in (0, 1)$ 与半衰期系数 $\lambda > 0$ 优先唤醒近期鲜活经验。第二类语义记忆（semantic memory，以结构化主谓宾三元组持久保存实体属性与用户偏好的知识库）依托关系库或图引擎精确托管现行状态。第三类程序性记忆（procedural memory，固化经验证成功的工具编排技能库）将标准操作流程（standard operating procedure，简称 SOP，规范化领域检查步骤与工具调用顺序的执行规程）按任务意图调入窗口充当行动指南。

维护长期语义记忆必须避免只追加不消解冲突的陷阱。当服务端口从 8080 迁至 9090 时，若仅向纯向量库追加文本，两条记录因余弦相似度相等会同时塞入窗口引发指令矛盾。写入通路须按主语与谓语复合键做冲突检测与旧版本失效覆盖，将同主谓旧记录置为 `active = False` 并激活新版本，在线默认仅读取 `active = True` 的现行事实，如下面的 `upsert_fact` 方法所示。

```python
    def upsert_fact(self, subject: str, predicate: str, obj: str, version: int) -> None:
        """写入结构化语义三元组时检测同主谓旧事实并将其标记为失效版本。"""
        for item in self.semantic_store:
            if item.subject == subject and item.predicate == predicate and item.active:
                if version >= item.version:
                    item.active = False
                else:
                    return
        self.semantic_store.append(SemanticTriple(subject, predicate, obj, version, active=True))
```

至此，从单次调用的上下文学习与文法约束契约，到父子分块、双路 RRF 融合及交叉编码精排漏斗，再到对齐前缀键值缓存的窗口布局与冲突消解分层记忆已全部就绪。下一小节（第 8.3.6 节）将在此底座上闭合“推理规划、工具执行与环境反馈”控制回路，系统展开智能体与多智能体协同架构。

## 参考来源

| 来源类型 | 文献、课程或手册名称 | 作者或机构（年份） | 对应本小节核心机制 |
|---|---|---|---|
| 学术论文 | Language Models are Few-Shot Learners (NeurIPS) | Tom B. Brown 等（2020） | 自回归大模型上下文学习（ICL）与少样本提示范式 |
| 学术论文 | Calibrate Before Use: Improving Few-Shot Performance of Language Models (ICML) | Zihao Zhao 等（2021） | 少样本示范顺序近因偏差与多数类标签偏差机理 |
| 学术论文 | Chain-of-Thought Prompting Elicits Reasoning in Large Language Models (NeurIPS) | Jason Wei 等（2022） | 思维链显式中间词元展开与有效串行计算深度扩展 |
| 学术论文 | Self-Consistency Improves Chain of Thought Reasoning in Language Models (ICLR) | Xuezhi Wang 等（2023） | 多路非零温度采样与潜层推理路径边缘化多数表决 |
| 学术论文 | Retrieval-Augmented Generation for Knowledge-Intensive NLP Tasks (NeurIPS) | Patrick Lewis 等（2020） | 参数化生成模型外挂非参数化索引库的 RAG 架构 |
| 学术论文 | Dense Passage Retrieval for Open-Domain Question Answering (EMNLP) | Vladimir Karpukhin 等（2020） | 双编码器对比学习稠密向量语义检索（DPR） |
| 综述专著 | The Probabilistic Relevance Framework: BM25 and Beyond (FnTIR) | Stephen Robertson, Hugo Zaragoza（2009） | 词频非线性饱和与文档长度归一化的 Okapi BM25 算法 |
| 学术论文 | Reciprocal Rank Fusion Outperforms Condorcet and Individual Rank Learning Methods (SIGIR) | Gordon V. Cormack 等（2009） | 无量纲多路检索合并的倒数排序融合（RRF）公式 |
| 学术论文 | Precise Zero-Shot Dense Retrieval without Relevance Labels (ACL) | Luyu Gao 等（2023） | 假设文档嵌入（HyDE）缓解短查询与长文档分布偏移 |
| 技术报告 | From Local to Global: A Graph RAG Approach to Query-Focused Summarization | Darren Edge 等（2024） | 实体关系知识图谱构建与层次化社区摘要（GraphRAG） |
| 学术论文 | RAGAS: Automated Evaluation of Retrieval Augmented Generation (EACL) | Shahul Es 等（2024） | 检索召回相关性与生成事实忠实度正交解耦评测 |
| 学术论文 | Lost in the Middle: How Language Models Use Long Contexts (TACL) | Nelson F. Liu 等（2024） | 长上下文首尾高敏感与中段召回凹陷的 U 型注意力规律 |
| 学术论文 | MemGPT: Towards LLMs as Operating Systems | Charles Packer 等（2023） | 类操作系统虚拟内存的窗口工作区与外存分页调度 |
| 学术论文 | Generative Agents: Interactive Simulacra of Human Behavior (ACM UIST) | Joon Sung Park 等（2023） | 语义余弦相似度结合时间指数衰减的长期记忆检索流 |
| 公开课程 | CS324 Large Language Models & Large Language Model Agents | 斯坦福大学、加州大学伯克利分校 | 提示工程、混合检索精排、前缀缓存协同布局与智能体记忆 |

[^835-brown-gpt3-2020]: Tom B. Brown 等（NeurIPS 2020）在 1750 亿参数 GPT-3 上证明冻结权重模型仅凭窗口内指令与少量示范即可在前向激活中适配下游任务。

[^835-zhao-calibrate-2021]: Zihao Zhao 等（ICML 2021）揭示了少样本提示对示范顺序的近因偏差与多数类标签偏差，论证了示范均衡排布的必要性。

[^835-wei-cot-2022]: Jason Wei 等（NeurIPS 2022）证明显式生成中间推理词元可借自回归循环扩展固定层数模型的有效串行计算深度。

[^835-wang-selfconsist-2023]: Xuezhi Wang 等（ICLR 2023）提出非零温度多路采样并对最终答案多数表决以边缘化潜层推理路径。

[^835-lewis-rag-2020]: Patrick Lewis 等（NeurIPS 2020）将生成模型与非参数化外部检索索引解耦结合，支持动态事实更新与出处溯源。

[^835-karpukhin-dpr-2020]: Vladimir Karpukhin 等（EMNLP 2020）奠定了基于对比学习训练双编码器配合近似最近邻索引做稠密语义检索的标准范式。

[^835-robertson-bm25-2009]: Stephen Robertson 与 Hugo Zaragoza（2009）系统阐述了融合词频饱和上界与文档长度归一化的 Okapi BM25 稀疏检索模型。

[^835-cormack-rrf-2009]: Gordon V. Cormack 等（SIGIR 2009）证明按各路整数名次倒数加平滑常数求和无需量纲校准即可稳健融合异构检索器。

[^835-gao-hyde-2023]: Luyu Gao 等（ACL 2023）提出先由生成模型草拟假设回答再编码检索的 HyDE 方法以缓解问答文体分布偏移。

[^835-edge-graphrag-2024]: Darren Edge 等（2024）提出抽取实体关系图谱并分层预生成社区摘要的 GraphRAG 架构以攻克跨文档多跳归纳。

[^835-es-ragas-2024]: Shahul Es 等（EACL 2024）确立了将上下文召回指标与基于原子断言蕴涵的生成忠实度指标正交解耦的 RAGAS 评测规范。

[^835-liu-lostmiddle-2024]: Nelson F. Liu 等（TACL 2024）定量揭示了长上下文首尾高敏感、中段提取率显著凹陷的 U 型注意力位置偏差。

[^835-packer-memgpt-2023]: Charles Packer 等（2023）借鉴操作系统虚拟内存分页机制提出了窗口工作区与外部持久存储协同调度的 MemGPT 架构。

[^835-park-genagents-2023]: Joon Sung Park 等（ACM UIST 2023）提出了联合语义相关性与时间指数衰减召回历史事件流的智能体长期记忆机制。
