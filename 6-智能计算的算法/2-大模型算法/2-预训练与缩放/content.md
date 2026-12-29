# 预训练与缩放

训练一个百亿至千亿参数的现代基础语言模型，往往需要在数千张加速卡上连续运行数月，累计消耗 $10^{23}$ 至 $10^{25}$ 次浮点运算次数（floating-point operations，简称 FLOPs，即处理器执行基本浮点算术运算的累计次数）。在给定的算力总预算下，算法设计者首先面对模型体积与语料规模之间的分配矛盾。按照后文导出的训练算力近似式 $C \approx 6 N D$，非嵌入参数量 $N$ 与训练词元总数 $D$ 的乘积受总预算 $C$ 严格约束。盲目将参数量放大三倍，模型所能遍历的训练词元便被迫缩减至三分之一，验证集交叉熵损失反而因数据欠拟合而劣于更紧凑的模型。即便选定了恰当的词参配比，当十余万亿异构网页、文献与源码词元持续流入低精度算术流水线时，变长文档拼接引发的跨文档上下文污染与深层注意力对数几率的无界增长，又会在短短数十步内诱发剧烈的损失尖峰并冲毁优化器状态。围绕目标演进、规模分配与数值稳定这三重挑战，本小节建立大语言模型预训练与缩放的核心原理。至于多机多卡三维并行与容错归入 8.1 大模型训练系统，海量原始语料清洗与近似去重则见 8.3.2 预训练数据工程。

## 自监督预训练演进与因果自回归基座

现代大语言模型（large language model，简称 LLM，通过超大规模语料训练习得通用语言理解与生成能力的深度神经网络）通常采用三阶段训练管线。第一阶段是自监督预训练（self-supervised pretraining，不依赖人工标注标签、直接从无标注序列自身构造预测目标的表征学习过程），模型在数万亿词元上拟合条件概率分布，耗费全流程 $95\%$ 以上的算力，产出内化了语法、百科事实与基础推理回路的预训练基座。第二阶段是 6.2.4 的监督微调（supervised fine-tuning，简称 SFT，用精选指令问答对规范模型交互格式的有监督训练）。第三阶段是 6.2.5 的对齐与强化学习后训练（alignment and reinforcement learning post-training，借助人类偏好或可验证奖励优化模型生成策略的后训练过程）。后两阶段仅凭少量样本即可奏效，根基在于第一阶段预训练已将知识与逻辑结构编码进连续参数空间。

自然语言预训练范式经历了三次关键跨越。2013 年前后兴起的词嵌入（word embedding，将词表中每个离散词映射为固定低维实数向量的表示方法），如 Word2Vec 与 GloVe，利用滑动窗口词共现统计消除了独热编码（one-hot encoding，仅在对应词编号维取 $1$ 而其余维全取 $0$ 的高维稀疏表示）的维度灾难。但静态词嵌入为每个词仅分配单一固定向量，无法随上下文区分一词多义，下游任务仍须从头训练完整主干网络。

2018 至 2019 年，多层 Transformer 被引入自监督学习，形成了双向上下文编码加任务微调的第二代范式[^622-bert-t5]。仅编码器代表工作是基于 Transformer 的双向编码器表示（Bidirectional Encoder Representations from Transformers，简称 BERT，用无掩码双向自注意力同时聚合左右两侧上下文的预训练编码器），它通过掩码语言建模（masked language modeling，简称 MLM，随机遮盖输入中部分词元并依据双向上下文还原被遮盖词元的训练目标）每次遮盖约 $15\%$ 的词元，大幅刷新了分类与抽取基准。编码器加解码器代表工作是文本到文本迁移 Transformer（Text-to-Text Transfer Transformer，简称 T5，将各类任务统一为输入文本到输出文本转换的双栈模型），通过随机挖除连续词元跨度并令解码器依次恢复缺失片段完成预训练。

[^622-bert-t5]: Jacob Devlin 等人于 2018 年提出 BERT（NAACL 2019），确立双向掩码预训练与微调范式；Colin Raffel 等人于 2019 年提出 T5（JMLR 2020），系统比较了编码器加解码器跨度去噪目标与多任务文本转换方案。

当规模继续向百亿参数扩张时，双向掩码与跨度去噪暴露出两处瓶颈。其一是监督密度偏低，长 $S$ 的序列执行完整前向与反向计算，却仅有约 $15\%$ 的遮盖位置回传交叉熵梯度，且预训练高频出现的特殊掩码词元在下游真实文本中完全缺失，造成预训练与微调分布偏移。其二是任务接口割裂，仅编码器网络缺乏原生多步生成能力，迁移新任务需挂载专属输出头微调；双栈架构则将约一半参数固定分给双向编码器，在超长对话与代码续写中参数复用不及均质单栈结构。

预训练主流由此汇入以生成式预训练 Transformer（Generative Pre-trained Transformer，简称 GPT，施加下三角掩码逐词预测后继词元的仅解码器模型）为代表的因果语言建模（causal language modeling，简称 CLM，每个位置仅依赖历史前序词元预测紧邻下一词元的自回归范式）[^622-gpt3]。给定序列 $(x_1, \dots, x_T)$，模型最小化平均负对数似然

$$\mathcal{L}_{\text{CLM}}(\theta) = -\frac{1}{T} \sum_{t=1}^{T} \log p_\theta(x_t \mid x_1, \dots, x_{t-1})$$

借助教师强制（teacher forcing，训练时将真实历史序列并行送入解码器各位置、结合下三角掩码同步计算所有位置下一词元损失的并行训练机制），单次前向与反向传播中全部 $100\%$ 的词元位置同时充当预测目标并回传稠密梯度。两类范式的监督密度与下游接口对比如图所示。

![双向掩码预训练仅在约百分之十五遮盖位置回传损失梯度，因果自回归预训练使全序列位置同步回传梯度并统一了前缀续写接口。](fig/supervision_density.svg){width=92%}

[^622-gpt3]: Alec Radford 等人于 2018 至 2019 年提出 GPT-1 与 GPT-2；Tom Brown 等人于 2020 年发表 1750 亿参数的 GPT-3（NeurIPS 2020），证明大规模自回归基座无需更新权重即可凭少样本提示解决广泛下游任务。

从香农信息论看，最小化语料交叉熵严格等价于算术编码无损压缩语料时的平均码长逼近真实熵下界。当上文是一道物理题干与推导提示时，压低后续公式词元交叉熵迫使隐状态建立物理量守恒约束；当上文是缺陷代码与报错信息时，准确预测修复代码迫使网络在隐空间模拟控制流与变量转移。极致压缩把自然文本与代码蕴含的事实与逻辑悉数转化为自监督梯度。

当自回归基座跨越百亿参数门槛后，任意文本任务均可直接表述为提示前缀续写。使用者冻结全部参数，仅在待解问题前拼接若干输入输出示范并自回归采样，模型凭注意力读取前缀即可识别任务映射规律，这一现象称为上下文学习（in-context learning，简称 ICL，不更新权重、仅靠注意力读取上下文指令或示例完成测试时任务适配的机制）。对于复杂算术与逻辑任务，若要求模型在题干后紧邻的单一词元直接给出最终答案，单次预测可调动的串行非线性深度便受限于网络总层数 $L$。思维链（chain-of-thought，简称 CoT，引导模型先逐词输出中间推导步骤再给出最终答案的生成机制）将已生成的中间推理词元追加进上下文充当外部工作记忆，把复杂复合映射拆解为一连串单步易解步骤，使测试时有效计算深度随思考词元数动态延展[^622-cot-emergent]。

[^622-cot-emergent]: 思维链提示参见 Jason Wei 等（NeurIPS 2022）；涌现现象与离散评价指标高次幂放大的辨析参见 Rylan Schaeffer 等《Are Emergent Abilities of Large Language Models a Mirage?》（NeurIPS 2023）。

上下文学习与思维链常伴随宏观评测上的涌现现象（emergent abilities，多步任务准确率在小模型区间长期接近零、跨过临界规模后陡峭跃升的观察）。若追踪底层连续交叉熵损失 $\ell(C)$，损失在临界点前后始终随 $\log_{10} C$ 平滑幂律下降，毫无相变。宏观跳变主要源于多步离散精确匹配指标（exact-match accuracy，要求连续生成的 $k$ 个关键词元全部正确才计 $1$ 分的评测函数）施加的高次幂变换。设单步词元平均损失为 $\ell$，单步正确概率 $p = \exp(-\ell)$，则 $k$ 步全对概率近似为 $P_{\text{exact}} \approx p^k = \exp(-k \ell)$。当单步损失 $\ell$ 从 $0.69$ 平滑降至 $0.16$ 与 $0.05$ 时，单步概率 $p$ 仅从 $0.50$ 连续升至 $0.85$ 与 $0.95$，而 $k = 10$ 步整题准确率 $p^{10}$ 却从 $0.1\%$ 跃升至 $19.7\%$ 与 $59.9\%$。底层交叉熵平滑可预测的幂律衰减，正是用小规模实验外推大模型性能的理论基石。

## 稠密解码器训练算力账本与序列长度边界

建立定量缩放定律的前提是以统一算术口径核算预训练浮点运算量。全书采用体系结构标准口径，一次乘加运算（multiply-accumulate，简称 MAC，执行 $c \leftarrow c + a \times b$ 的基本内积操作）含一次乘法与一次加法，计为 $2$ 次浮点运算。形状 $(M, K)$ 与 $(K, N_{\text{col}})$ 的矩阵乘法共执行 $M K N_{\text{col}}$ 次乘加，计 $2 M K N_{\text{col}}$ 次浮点运算。由此可知，含 $N_{\text{linear}} = d_{\text{in}} d_{\text{out}}$ 个权重的无偏置线性层 $Y = X W$ 处理 $B S$ 个词元共耗费 $2 B S d_{\text{in}} d_{\text{out}}$ 次运算，平摊到单个词元上的前向浮点运算量恰好是该层参数量的两倍，即 $2 N_{\text{linear}}$。

按此规则清点含 $L$ 层解码器块、隐藏维 $d$、前馈中间维 $d_{\text{ff}}$、窗口长 $S$ 的稠密自回归 Transformer。每层等宽多头注意力含查询、键、值与输出四组投影矩阵 $W_Q, W_K, W_V, W_O \in \mathbb{R}^{d \times d}$，共 $4 d^2$ 个参数。前馈神经网络（feed-forward network，简称 FFN，注意力子层后逐词元独立施加非线性变换的全连接子网）在传统两矩阵结构下含 $2 d d_{\text{ff}}$ 个参数；在现代开源基座通用的门控线性单元激活前馈层（Swish-gated linear unit，简称 SwiGLU，通过门控投影与上投影逐元素相乘增强表达力的三矩阵前馈结构）下含 $3 d d_{\text{ff}}$ 个参数（常取 $d_{\text{ff}} \approx \frac{8}{3} d$，约为 $8 d^2$）。略去 $O(d)$ 归一化参数，$L$ 层非嵌入主干参数总量为

$$N = L \left(4 d^2 + m_{\text{ffn}} d d_{\text{ff}}\right)$$

其中两矩阵前馈取 $m_{\text{ffn}} = 2$，SwiGLU 取 $m_{\text{ffn}} = 3$。输入词表嵌入矩阵 $V \times d$ 在前向仅做索引查表而不执行矩阵乘法，将其从 $N$ 中扣除后，不同深宽比模型的损失曲线才能严格对齐到同一幂律线上[^622-non-emb]。

[^622-non-emb]: Jared Kaplan 等（2020）证实计入词表查表参数会使浅层小模型偏离幂律直线，扣除后跨数个数量级均收敛于统一幂律；若需额外计入顶层非共享输出投影头 $V d$，将线性参数换为 $N + V d$ 即可，单词元前向 $2$ 倍、训练 $6$ 倍系数的关系不变。

再核算单次前向传播的单词元运算量。全部主干线性层直接贡献 $2 N$。序列自注意力中，设共 $H$ 个头、单头维 $d_h = d / H$，单层所有头计算相关性 $Q_h K_h^\top$ 与加权聚合 $P_h V_h$ 各需 $2 H S^2 d_h = 2 S^2 d$ 次运算，跨 $L$ 层共 $4 L S^2 d$ 次，平摊到单个词元为 $4 L S d$（按完整稠密张量乘标准口径计；若核函数跳过上三角因果屏蔽块则有效项减半为 $2 L S d$），故单词元前向算力为 $2 N + 4 L S d$。

进入反向传播时，线性算子 $Y = X W$ 既要求输入激活梯度 $\nabla_X = \nabla_Y W^\top$（单词元 $2 N_{\text{linear}}$），又要求权重梯度 $\nabla_W = X^\top \nabla_Y$（单词元 $2 N_{\text{linear}}$）；注意力中两个双输入矩阵乘对左右输入分别求导同样耗费前向两倍算力。因此反向运算量恒为前向的 $2$ 倍，即 $4 N + 8 L S d$。合并一前两反，单词元训练总算力为

$$C_{\text{train, token}} \approx 6 N + 12 L S d$$

单词元一前两反的运算分解与不同窗口长度下的占比反转如下图所示。

![稠密解码器单词元训练算力由一倍前向与两倍反向构成，常规窗口下线性层占主导，长窗口下自注意力项反超线性层。](fig/flops_breakdown.svg){width=92%}

取典型近似 $N \approx 12 L d^2$，注意力项与线性参数项之比为 $\frac{12 L S d}{72 L d^2} = \frac{S}{6 d}$。常规预训练主体阶段隐藏维 $d$ 高达 $4096$ 至 $12288$ 而窗口长度 $S$ 多取 $2048$ 至 $8192$，$\frac{S}{6 d} \ll 1$，线性层占九成以上主导地位。略去注意力项并乘以总训练词元数 $D$，即得经典稠密训练总算力公式

$$C \approx 6 N D$$

应用该近似须注意两处边界。当长上下文训练将窗口拉长至 $S = 32768$ 以上时，$12 L S d$ 随 $S$ 急剧膨胀并反超 $6 N$，催生了 6.2.3 的高效注意力架构；若分布式系统开启全层激活重计算以节省显存（见 8.1），反向前重跑前向会使实际硬件运算升至约 $8 N D$，而算法缩放分析横轴仍统一取有效算力 $6 N D$。函数 `transformer_train_flops_per_token` 定量核算了上述参数量、单词元运算分解及近似误差。

```python
def transformer_train_flops_per_token(num_layers, d_model, d_ff, seq_len, swiglu=True):
    """计算稠密自回归 Transformer 非嵌入主干参数量与单词元训练浮点运算量。"""
    ffn_matrices = 3 if swiglu else 2
    n_params = num_layers * (4 * d_model * d_model + ffn_matrices * d_model * d_ff)
    linear_flops = 6 * n_params
    attn_flops = 12 * num_layers * seq_len * d_model
    total_flops = linear_flops + attn_flops
    approx_err = abs(total_flops - linear_flops) / total_flops
    return {"n_params": n_params, "linear_flops": linear_flops,
            "attn_flops": attn_flops, "total_flops": total_flops, "approx_rel_err": approx_err}
```

代入 70 亿级模型典型配置（$L = 32, d = 4096, d_{\text{ff}} = 11008$），非嵌入主干参数 $N \approx 6.48 \times 10^9$；在 $S = 2048$ 时 $6 N$ 近似误差仅为 $7.66\%$，而拉长至 $S = 32768$ 时注意力运算占比升至 $57.0\%$，反超全部主干线性层。

## 计算最优缩放定律与推理感知过度训练

依托 $C \approx 6 N D$，预训练规模规划可形式化为固定训练算力预算 $C$ 下求解最小化验证损失 $L(N, D)$ 的最优配比 $(N_{\text{opt}}, D_{\text{opt}})$。2020 年 Kaplan 等人首次揭示验证损失随 $N, D, C$ 跨数量级服从幂律衰减，但因对不同步数的实验复用了同一固定终点学习率周期，短步数实验未充分退火而低估了数据收益（导出 $N_{\text{opt}} \propto C^{0.73}, D_{\text{opt}} \propto C^{0.27}$），致使 GPT-3（175B 参数）与 Gopher（280B 参数）均仅训练约 300B 词元，陷入参数过剩而数据严重欠拟合的区间。

2022 年 Hoffmann 等人在 Chinchilla 工作中为每个目标步数独立对齐余弦退火终点，通过测绘等算力曲线（iso-FLOP profiles，简称 IsoFLOP，固定算力预算 $C$ 下改变 $N$ 与 $D = C / (6 N)$ 测得的验证损失 U 形曲线簇）确立了计算最优缩放定律[^622-chinchilla]，给出加性幂律损失模型

$$L(N, D) = E + \frac{A}{N^\alpha} + \frac{B}{D^\beta}$$

式中 $E$ 为自然语言不可约香农熵，$A / N^\alpha$ 为有限网络容量的近似误差，$B / D^\beta$ 为有限训练词元的优化欠拟合误差。代入 $D = \frac{C}{6 N}$ 对 $N$ 求导令 $\frac{\mathrm{d}L}{\mathrm{d}N} = 0$，得极值平衡条件 $\alpha A N^{-\alpha} = \beta B D^{-\beta}$，解出闭式最优分配律

$$N_{\text{opt}}(C) = G \left(\frac{C}{6}\right)^{a}, \quad D_{\text{opt}}(C) = G^{-1} \left(\frac{C}{6}\right)^{b}, \quad a = \frac{\beta}{\alpha + \beta},\; b = \frac{\alpha}{\alpha + \beta},\; G = \left(\frac{\alpha A}{\beta B}\right)^{\frac{1}{\alpha + \beta}}$$

实测幂指数 $\alpha \approx 0.3478$ 与 $\beta \approx 0.3658$ 高度接近，故 $a \approx 0.513 \approx 0.5$ 且 $b \approx 0.487 \approx 0.5$。这意味着训练算力预算每扩大 $K$ 倍，最优参数量与最优词元数应同步各扩大约 $\sqrt{K}$ 倍，计算最优词参比 $D_{\text{opt}} / N_{\text{opt}}$ 稳定在每参数约 $20$ 个词元附近。等算力 U 形曲线簇与谷底最优轨迹如下图所示。

![固定训练算力预算下参数过大或过小都会抬高验证损失，谷底计算最优点要求参数量与训练词元数按算力平方根同步扩张。](fig/isoflop_chinchilla.svg){width=92%}

[^622-chinchilla]: Jordan Hoffmann 等《Training Compute-Optimal Large Language Models》（NeurIPS 2022）确立了 $a \approx 0.5, b \approx 0.5$ 与约 20 倍词参比准则；因原文方法三打印参数有两位小数舍入，Tamay Besiroglu 等（2024）对原始数据重拟合给出自洽高精度常数 $E = 1.8172, A = 482.01, B = 2085.43, \alpha = 0.3478, \beta = 0.3658$，在 $5.76 \times 10^{23}$ FLOPs 下算得 $N_{\text{opt}} \approx 72.3\text{B}, D_{\text{opt}} \approx 1.33\text{T}$。

沿用 Gopher 的同一笔算力预算 $5.76 \times 10^{23}$ FLOPs，Chinchilla 将参数缩减至 70B 并将语料扩充至 1.4T 词元，在下游理解、推理与代码基准上全面反超体积大四倍的 Gopher。

然而 Chinchilla 准则仅最小化一次性离线训练算力 $6 N D_{\text{train}}$，忽略了模型上线后响应海量请求的累计在线推理算力 $2 N D_{\text{infer}}$（每自回归生成 $1$ 个词元前向约需 $2 N$ 次运算）。当目标质量给定为 $L(N, D_{\text{train}}) = L_{\text{target}}$ 时，工业部署真正需要最小化的是训练加服务全生命周期总算力

$$C_{\text{total}}(N) = 6 N D_{\text{train}}(N) + 2 N D_{\text{infer}}, \quad D_{\text{train}}(N) = \left(\frac{B}{L_{\text{target}} - E - A N^{-\alpha}}\right)^{\frac{1}{\beta}}$$

这正是现代模型普遍实施推理感知过度训练（overtraining，在远超计算最优词参比的十余万亿词元上训练紧凑模型以摊薄部署成本的策略）的数学依据[^622-overtrain]。刻意压缩参数 $N$ 虽需在预训练投入数倍词元、使单次训练偏离谷底，却让后续千亿次在线调用的运算量、访存带宽与单卡显存成倍下降。固定目标损失下的全周期总算力对比如下图所示。

![固定目标损失且计入两百万亿在线服务词元后，全周期最低总算力方案从七百二十亿参数迁移至深度过训练的一百八十亿参数模型。](fig/inference_overtrain.svg){width=92%}

[^622-overtrain]: 推理感知全生命周期缩放参见 Niklas Sardana 等（ICML 2024）；稀疏混合专家双变量缩放规律参见 Aidan Clark 等（ICML 2022）。

函数 `chinchilla_optimal_nd` 与 `select_inference_optimal_model` 分别求解固定训练预算最优配比与计入在线服务负载后的全周期最优模型规模。

```python
def chinchilla_optimal_nd(c_budget, A=482.01, B=2085.43, alpha=0.3478, beta=0.3658):
    """在固定训练算力 C = 6ND 下解析求解最小化幂律损失的最优参数量与词元数。"""
    a = beta / (alpha + beta)
    b = alpha / (alpha + beta)
    g_coeff = ((alpha * A) / (beta * B)) ** (1.0 / (alpha + beta))
    nd_budget = c_budget / 6.0
    return g_coeff * (nd_budget ** a), (nd_budget ** b) / g_coeff


def select_inference_optimal_model(target_loss, infer_tokens, candidates_n,
                                   E=1.8172, A=482.01, B=2085.43, alpha=0.3478, beta=0.3658):
    """给定目标验证损失与全生命周期累计推理词元数，求解总算力最低的模型规模。"""
    best = None
    for n in candidates_n:
        margin = target_loss - E - A / (n ** alpha)
        if margin <= 0.0:
            continue
        d_train = (B / margin) ** (1.0 / beta)
        c_total = 6.0 * n * d_train + 2.0 * n * infer_tokens
        rec = {"n_params": n, "d_train": d_train, "tokens_per_param": d_train / n, "c_total": c_total}
        if best is None or c_total < best["c_total"]:
            best = rec
    return best
```

同在目标损失 $L_{\text{target}} = 1.9744$ 下，零推理负载最优点为 72B 参数、1.33T 词元（词参比 $18.5$）；计入 $D_{\text{infer}} = 200\text{T}$ 在线服务词元后，最优解移至 18B 参数、24.1T 训练词元（词参比 $1340$），不仅单次推理降本 $75\%$，全周期总算力也从 $29.4 \times 10^{24}$ 降至 $9.8 \times 10^{24}$ FLOPs。当 $D \to \infty$ 时稠密小模型终将受限于容量渐近线 $E + A N^{-\alpha}$；为此 6.2.3 的混合专家模型（mixture of experts，简称 MoE，每层拆分多个专家子网、每个词元仅路由激活少数专家参与运算的稀疏条件计算架构）将存储知识的总参数量与决定单步算力的激活参数量 $N_{\text{active}}$（训练算力近似 $6 N_{\text{active}} D$）解耦，进一步拓展了缩放边界。代表性基座模型的词参比演进如下表所示。

| 代表性模型（年份） | 架构形态 | 总参数量 | 单词元激活参数 | 训练词元数 $D$ | 词元与激活参数比 | 缩放策略定位 |
| --- | --- | --- | --- | --- | --- | --- |
| GPT-3（2020） | 稠密解码器 | 175B | 175B | 0.30T | 1.7 | 早期偏向放大参数探索 |
| Gopher（2021） | 稠密解码器 | 280B | 280B | 0.30T | 1.1 | 参数容量过剩而数据欠拟合 |
| Chinchilla（2022） | 稠密解码器 | 70B | 70B | 1.40T | 20.0 | 一次性离线训练算力最优基准 |
| LLaMA-65B（2023） | 稠密解码器 | 65B | 65B | 1.40T | 21.5 | 首批对齐计算最优的开源基座 |
| Llama 3 8B（2024） | 稠密解码器 | 8.0B | 8.0B | 15.0T | 1875 | 面向低成本部署的深度过度训练 |
| Qwen2.5 7B（2024） | 稠密解码器 | 7.6B | 7.6B | 18.0T | 2368 | 融合合成语料的深度过度训练 |
| DeepSeek-V3（2024） | 稀疏混合专家 | 671B | 37.0B | 14.8T | 400 | 稀疏参数扩容结合激活级过训练 |

## 多源语料退火、序列打包与三阶段学习率调度

确定规模与十余万亿词元预算后，如何组织多源语料、消除文档拼接污染并调控学习率轨迹，构成了 Llama 3、Qwen2.5 与 DeepSeek-V3 等现代开源基座预训练工程的三大核心环节[^622-open-llm]。

[^622-open-llm]: 现代开源基座的语料退火、序列打包与上下文扩展实践参见 Hugo Touvron 等《LLaMA》（2023）、Aaron Grattafiori 等《The Llama 3 Herd of Models》（2024）、Qwen 团队《Qwen2.5 Technical Report》（2024）及 DeepSeek-AI《DeepSeek-V3 Technical Report》（2024）。

第一环是多源语料领域配比与课程式数据退火。经清洗去重与质量分级后，团队通常在小型代理模型上寻优领域采样权重，压低低信息密度网页比例，将源码、数学与科学文献总占比上调至 $25\%$ 至 $35\%$ 以强化长程符号推理。同时实施全周期动态数据课程，前八至九成词元遍历广覆盖多样化语料夯实知识广度；末尾 $10\%$ 至 $20\%$ 词元的退火期则伴随学习率快速衰减，切换至精校教科书、权威百科与高质合成数学代码分布，引导参数收敛至高推理质量流形。上下文长度同样分阶段推进，主体阶段固定 $4096$ 或 $8192$ 窗口避开 $12 L S d$ 注意力膨胀，末期再阶梯拉长至 $32768$ 与 $131072$ 并同步调高 6.2.1 旋转位置编码（rotary position embedding，简称 RoPE，用复平面旋转角编码查询与键相对距离的位置表示机制）的基频参数，仅耗费总词元 $3\%$ 至 $5\%$ 即可平滑解锁十万词元长上下文检索。

第二环是多文档无填充序列打包与块对角因果注意力隔离。原始文档长短悬殊，若按定长窗口补齐无效填充符，矩阵乘单元将空转浪费大量算力。现代数据流水线在每篇文档末尾追加结束符后直接首尾拼接，再按固定长度 $S$ 切块，使有效词元占空比达 $100\%$。为防止同一窗口内后篇文档读取前篇无关文档的键值向量或继承失真的连续位置，打包时须同步记录所属文档编号 `doc_ids` 并在新文档首词元处将文档内相对位置 `pos_ids` 归零，同时施加块对角因果掩码，规定查询 $i$ 仅当键 $j$ 满足 `doc_ids[i] == doc_ids[j]` 且 $j \le i$ 时可见（配合底层变长分块注意力核函数可直接跳过跨文档零块）。打包位置归零与块对角掩码结构如下图所示。

![变长文档拼接打包通过边界位置归零与块对角因果掩码，在实现百分百有效算力占空比的同时彻底阻断跨文档注意力污染。](fig/sequence_packing_mask.svg){width=92%}

函数 `pack_documents_and_mask` 完整实现了变长文档追加结束符 `eos_id` 拼接、位置归零与块对角因果掩码构造。

```python
def pack_documents_and_mask(docs, seq_len, eos_id=0):
    """将多篇变长文档拼接打包为定长序列，重置文档内位置并返回块对角因果掩码。"""
    tokens, doc_ids, pos_ids = [], [], []
    for d_idx, doc in enumerate(docs):
        for p_idx, tok in enumerate(list(doc) + [eos_id]):
            if len(tokens) < seq_len:
                tokens.append(tok)
                doc_ids.append(d_idx)
                pos_ids.append(p_idx)
    n_tok = len(tokens)
    mask = [[(doc_ids[i] == doc_ids[j]) and (j <= i) for j in range(n_tok)] for i in range(n_tok)]
    return tokens, doc_ids, pos_ids, mask
```

第三环是批大小爬坡与预热、稳定与衰减调度（warmup-stable-decay，简称 WSD，将学习率划分为短程线性预热、长程恒定峰值稳定期与末段按需快速衰减三阶段的调度器）[^622-wsd]。训练初期小批次（如两百万词元）即可提供高信噪比梯度快速下降；随损失进入平缓区，单样本梯度噪声相对增大，分段将全局批大小翻倍至千万词元可在维持更新信噪比的同时发挥数千卡并行吞吐。传统余弦退火 $\cos(\pi t / T_{\max})$ 强迫在第 $0$ 步预设不可更改的总步数终点 $T_{\max}$，既不便中途低成本验收收敛上限，也难以在训完原预算后平滑并入新语料续训。WSD 调度器在预热升至峰值 $\eta_{\max}$ 后，在整个稳定期内保持恒定学习率且完全独立于总步数；需要交付模型时，可从任意稳定期检查点分叉出占总程 $10\%$ 至 $20\%$ 的快速衰减分支并切入高质退火语料使损失陡降收敛，同时主干仍可无缝向更长词元预算续训。WSD 轨迹与分叉续训机制如下图所示。

![三阶段学习率调度在恒定稳定期内独立于预设终点运行，支持从任意检查点分叉快速衰减并无缝延续主干预训练。](fig/wsd_schedule.svg){width=92%}

[^622-wsd]: WSD 调度器及分支退火特性参见 Shengding Hu 等《MiniCPM》（2024）与 Alexander Hägele 等（NeurIPS 2024）。

函数 `wsd_lr_schedule` 给出了预热、恒定稳定与分叉线性衰减三阶段学习率的计算过程。

```python
def wsd_lr_schedule(step, warmup_steps, stable_end_step, decay_steps, peak_lr, min_lr=0.0):
    """计算预热—稳定—快速衰减（WSD）调度器在给定训练步的学习率。"""
    if step < warmup_steps:
        return peak_lr * (step / max(1, warmup_steps))
    if step < stable_end_step:
        return peak_lr
    progress = min(1.0, (step - stable_end_step) / max(1, decay_steps))
    return peak_lr - (peak_lr - min_lr) * progress
```

## 混合精度损失尖峰机理与数值稳定防线

在横跨数万亿词元的训练进程中，模型早期快速拟合词法句法，中后期逐步涌现负责上下文结构复制的归纳注意力头并沉淀百科推理回路。对高价值数学代码子集做适度上采样（通常不超过 $4$ 轮）可持续改善泛化；若局部语料重复过多，庞大参数便会逐字死记硬背，导致验证泛化退化与隐私语料复现。

更严峻的工程风险来自低精度混合算术下的突发损失尖峰。现代集群普遍采用脑浮点十六位格式（brain floating-point 16-bit，简称 BF16，保留 $8$ 位指数域、将尾数缩为 $7$ 位的半精度浮点格式）或八位浮点格式（8-bit floating-point，简称 FP8，用 $4$ 至 $5$ 位指数与 $2$ 至 $3$ 位尾数倍增张量核心吞吐的低位宽格式）执行矩阵乘。百亿至千亿级模型在高峰值学习率驱动下，平稳下降的损失可能在数步内骤升数倍并触发非数值异常 NaN 污染优化器动量，迫使丢弃算力回滚历史检查点。

微观张量诊断表明损失尖峰主要由两条失稳通道诱发[^622-stability]。第一条是深层注意力的对数几率膨胀。长期高学习率更新下部分头的 $W_Q, W_K$ 谱范数持续爬升，使缩放内积 $\langle q_i, k_j \rangle / \sqrt{d_h}$ 二次放大至数百以上，迫使指数归一化坍缩为单点概率为 $1$ 的硬切换饱和态，一旦遭遇异常样本即激发剧烈的反向雅可比脉冲梯度。根治手段是在点积前对单头查询与键分别施加查询键均方根归一化（query-key root-mean-square normalization，简称 QK-Norm，点积前按单头向量均方根值做尺度归一化的稳定层）。归一化后 $\|\hat{q}_i\|_2 < \sqrt{d_h}$ 且 $\|\hat{k}_j\|_2 < \sqrt{d_h}$，由柯西不等式立得缩放内积严格上界

$$\frac{|\langle \hat{q}_i, \hat{k}_j \rangle|}{\sqrt{d_h}} \le \frac{\|\hat{q}_i\|_2 \|\hat{k}_j\|_2}{\sqrt{d_h}} < \sqrt{d_h}$$

当 $d_h = 128$ 时注意力得分绝对值恒小于 $11.32$，彻底封死了注意力指数饱和与梯度震荡。

[^622-stability]: 注意力对数几率膨胀与 QK-Norm 稳定机理参见 Mostafa Dehghani 等（ICML 2023）及 Mitchell Wortsman 等（ICLR 2024）；输出层配分函数 z-loss 参见 Aakanksha Chowdhery 等《PaLM》（JMLR 2023）。

第二条通道位于顶层词表输出层。因归一化指数分布具有平移不变性，给词表未归一化对数几率 $z \in \mathbb{R}^V$ 整体加上常数偏移不产生任何交叉熵梯度，致使 $z$ 在数十万步半精度舍入积累下易向大数值漂移，直至对数配分函数 $\log Z = \log \sum_{v=1}^{V} \exp(z_v)$ 触碰低精度指数上界溢出。为此千亿级基座普遍在交叉熵上叠加微弱的配分函数正则项 z-loss，即 $\mathcal{L}_z = \lambda_z (\log Z)^2$（常取 $\lambda_z = 10^{-4}$），其对第 $v$ 维对数几率的偏导数为

$$\frac{\partial \mathcal{L}_z}{\partial z_v} = 2 \lambda_z (\log Z) p_v$$

当 $\log Z$ 正向漂移时，该梯度按预测概率 $p_v$ 的比例温和拉回输出水位至 $0$ 附近，且丝毫不改变任意两候选词元之间的概率比值。损失尖峰轨迹与双路算法稳定防线如下图所示。

![混合精度预训练中的损失尖峰源于注意力内积失控与输出对数几率漂移，逐头均方根归一化与配分函数正则项分别从源头封堵两路失稳通道。](fig/loss_spike_stability.svg){width=92%}

函数 `stabilize_qk_and_zloss` 定量演示了逐头 QK-Norm 对膨胀内积的严格封顶，以及 z-loss 在保持类别概率分布不变前提下产生的恢复梯度。

```python
def stabilize_qk_and_zloss(q_vec, k_vec, logits, target_id, use_qknorm=True, z_coeff=1e-4, eps=1e-6):
    """对比开启 QK-Norm 前后的注意力缩放内积，并计算叠加 z-loss 正则项的损失与梯度。"""
    d_head = len(q_vec)
    if use_qknorm:
        q_rms = math.sqrt(sum(v * v for v in q_vec) / d_head + eps)
        k_rms = math.sqrt(sum(v * v for v in k_vec) / d_head + eps)
        q_vec, k_vec = [v / q_rms for v in q_vec], [v / k_rms for v in k_vec]
    attn_logit = sum(a * b for a, b in zip(q_vec, k_vec)) / math.sqrt(d_head)
    m = max(logits)
    exps = [math.exp(z - m) for z in logits]
    log_z = m + math.log(sum(exps))
    probs = [e / sum(exps) for e in exps]
    z_grads = [2.0 * z_coeff * log_z * p for p in probs]
    return {"attn_logit": attn_logit, "log_z": log_z, "probs": probs,
            "total_loss": -logits[target_id] + log_z + z_coeff * (log_z ** 2), "z_grads": z_grads}
```

此外，底层参数更新还需三项基础防护协同配合。其一是将汇入残差主干的 $2 L$ 个子层输出投影初始标准差按 $1 / \sqrt{2 L}$ 缩放以维持深层初始激活单位方差；其二是采用单精度三十二位浮点格式（32-bit floating-point，简称 FP32，含 $8$ 位指数与 $23$ 位尾数的标准单精度格式）维护主权重与解耦权重衰减自适应矩估计优化器（adaptive moment estimation with decoupled weight decay，简称 AdamW，将自适应梯度矩步长与直接权重衰减解耦的优化器，常取 $\beta_1 = 0.9, \beta_2 = 0.95$ 并仅对二维矩阵施加衰减）动量；其三是开启阈值 $1.0$ 的全局梯度二范数裁剪拦截偶发脏样本脉冲。至此我们构建了稠密模型预训练与缩放的完整闭环；而算力账本揭示的超长窗口 $12 L S d$ 注意力反超与全参数激活推理开销两大结构瓶颈，将直接引出下一小节 6.2.3 高效注意力与稀疏混合专家架构的设计演进。

## 参考来源

| 来源类型 | 文献或技术报告 | 核心对应内容 |
| --- | --- | --- |
| 学术论文 | Jacob Devlin 等《BERT: Pre-training of Deep Bidirectional Transformers for Language Understanding》（NAACL，2019 年） | 双向掩码语言建模目标与微调迁移范式 |
| 学术论文 | Colin Raffel 等《Exploring the Limits of Transfer Learning with a Unified Text-to-Text Transformer》（JMLR，2020 年） | 编码器加解码器跨度去噪预训练与文本转换接口 |
| 学术论文 | Tom Brown 等《Language Models are Few-Shot Learners》（NeurIPS，2020 年） | 大规模因果自回归预训练基座与少样本上下文学习 |
| 学术论文 | Jason Wei 等《Chain-of-Thought Prompting Elicits Reasoning in Large Language Models》（NeurIPS，2022 年） | 思维链提示延展测试时串行计算深度的多步推理机制 |
| 学术论文 | Rylan Schaeffer 等《Are Emergent Abilities of Large Language Models a Mirage?》（NeurIPS，2023 年） | 连续交叉熵平滑下降与多步精确匹配离散跃迁的度量关系 |
| 学术论文 | Jared Kaplan 等《Scaling Laws for Neural Language Models》（arXiv:2001.08361，2020 年） | $C \approx 6 N D$ 训练算力账本推导与早期神经幂律缩放 |
| 学术论文 | Jordan Hoffmann 等《Training Compute-Optimal Large Language Models》（NeurIPS，2022 年） | 等算力损失曲线、Chinchilla 计算最优幂律与约 20 倍词参比 |
| 学术论文 | Tamay Besiroglu 等《Chinchilla Scaling: A Replication Attempt》（arXiv:2404.10102，2024 年） | Chinchilla 双变量幂律损失公式的高精度自洽重拟合常数 |
| 学术论文 | Niklas Sardana 等《Beyond Chinchilla-Optimal: Accounting for Inference in Language Model Scaling Laws》（ICML，2024 年） | 计入累计在线服务词元的推理感知缩放与过度训练权衡 |
| 技术报告 | Aaron Grattafiori 等《The Llama 3 Herd of Models》（2024 年）、Qwen 团队《Qwen2.5 Technical Report》（2024 年）、DeepSeek-AI《DeepSeek-V3 Technical Report》（2024 年） | 多源语料退火课程、多文档块对角序列打包与分阶段长上下文扩展 |
| 学术论文 | Shengding Hu 等《MiniCPM》（2024 年）、Alexander Hägele 等《Scaling Laws and Compute-Optimal Training Beyond Fixed Training Durations》（NeurIPS，2024 年） | 预热、稳定与衰减（WSD）三阶段学习率调度与任意检查点分叉续训 |
| 学术论文 | Aakanksha Chowdhery 等《PaLM: Scaling Language Modeling with Pathways》（JMLR，2023 年）、Mitchell Wortsman 等《Small-scale Proxies for Large-scale Transformer Training Instabilities》（ICLR，2024 年） | 混合精度损失尖峰诱因、逐头均方根 QK-Norm 与配分函数 z-loss 稳定机制 |
