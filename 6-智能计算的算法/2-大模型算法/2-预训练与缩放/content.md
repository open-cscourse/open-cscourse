# 预训练与缩放

在 6.1 的神经网络训练基础与 6.2.1 的 Transformer 结构中，我们已经掌握了反向传播、自适应矩估计优化器以及多头自注意力、旋转位置编码与分词解码等核心组件。然而，拥有高并行度的序列网络架构仅仅奠定了现代大语言模型的骨架。深度学习早期，自然语言处理长期沿用“面向单一特定任务从头监督训练”的路线，即针对情感分类、命名实体识别或机器翻译分别收集人工标注样本并训练独立网络。这种单任务范式受制于人工标注数据的规模上限与狭窄分布，训练出的模型缺乏跨领域常识，面对微小的表述变化极易失效。将自监督预训练扩展至数万亿词元的无标注文本与代码语料之上，使单一基础模型内化世界知识、形式逻辑与多语言表达，构成了大模型智能跃升的核心引擎。

将 Transformer 架构推向百亿至数千亿参数、十余万亿训练词元时，算法设计者必须依次回答三个核心问题。第一个问题是预训练目标与架构范式的选择，即如何从无标注原始文本中提取高密度的监督信号，并让预训练目标与下游开放式任务无缝衔接；第二个问题是算力预算的定量分配规律，即在给定浮点运算总预算或给定线上推理服务负载的前提下，模型参数量与训练词元数应当按怎样的数学比例协同扩张；第三个问题是超大规模预训练的数据课程与数值稳定机制，即如何通过多源数据配比、多文档序列打包、弹性学习率调度以及对数几率正则化防止千亿级混合精度训练中途崩溃。至于如何将超大模型切分到成百上千张加速卡上实施三维并行与故障容错，将在 8.1 大模型训练系统中专门展开；海量原始网页抓取、清洗与近似去重的数据系统流水线则见 8.3.2 预训练数据工程。本小节聚焦预训练与缩放的算法机理，整体脉络如下图所示。

![本小节的逻辑结构导图。从单任务监督学习受限于标注稀缺的矛盾出发，依次阐述自监督预训练范式向自回归基座的演进、神经缩放定律与推理感知算力分配，以及现代开源大模型的预训练配方与数值稳定机制。](fig/roadmap.svg){width=94%}

全节第一部分将梳理自然语言预训练从静态词向量、双向上下文掩码编码与序列去噪到大规模因果自回归生成的三代演进路线，从监督密度与信息论压缩视角阐明“下一词元预测”为何能够把无标注文本与代码转化为通用多任务学习信号，并结合少样本上下文学习与思维链提示，定量辨析连续交叉熵损失平滑下降与离散精确匹配指标陡峭跃迁之间的度量关系。

确立因果自回归基础模型的统一范式之后，第二部分将建立模型性能与计算资源之间的定量神经缩放定律。该部分将逐项推导稠密自回归 Transformer 单词元训练浮点运算量的近似公式 $C \approx 6 N D$ 并界定其序列长度边界，对比早期偏重放大参数的幂律结论与联合拟合参数量、词元数的 Chinchilla 计算最优缩放定律，解析导出固定训练算力下参数与数据等比同步扩张的黄金配比，最后引入计入线上累计推理成本的推理感知过度训练权衡与稀疏混合专家缩放特征。

掌握参数规模与训练词元数的宏观配置规律后，第三部分将深入现代百亿至千亿级开源基座模型的预训练工程与稳定性实践。该部分将解析多源语料配比、训练末期课程式退火上采样与分阶段长上下文扩展，推导无填充浪费的多文档拼接序列打包与块对角因果注意力隔离掩码，对比支持随时分叉续训的预热—稳定—快速衰减学习率调度器与固定终点余弦退火，并剖析混合精度损失尖峰的成因及查询—键均方根归一化、配分函数 `z-loss` 正则化等抑制手段。

读完本小节，读者应当能够对比双向掩码预训练与因果自回归预训练在监督信号密度及下游迁移方式上的差异，并解释平滑下降的交叉熵损失为何会在多步离散评价指标上诱发阈值跃迁；能够逐项推导稠密 Transformer 训练算力近似式 $C \approx 6 N D$，求解固定训练算力最优参数与词元配比，并阐明线上推理成本如何驱动小尺寸模型的深度过度训练；能够为拼接打包的多文档序列构造文档内位置编码与块对角因果掩码，说明预热—稳定—快速衰减学习率调度器的分支续训优势，并解释查询—键归一化与 `z-loss` 消除混合精度损失尖峰的数学机理（正文末尾附有简明参考解答，供学完对照自检）。

## 从特定任务监督学习到自监督预训练基座

现代大语言模型（large language model，简称 LLM）的全流程训练通常划分为三个职责分明的阶段。第一阶段是大规模自监督预训练（self-supervised pretraining），模型在数万亿词元的无标注网页、书籍、学术文献与程序源码上优化词元预测目标，耗费全流程 $95\%$ 以上的算力预算，由此习得通用语言表征、世界知识与基础推理结构，产出预训练基座模型（base model）。第二阶段是 6.2.4 介绍的监督微调（supervised fine-tuning，简称 SFT），利用高质量指令问答样本激活基座遵循人类意图作答的交互格式。第三阶段是 6.2.5 展开的对齐与强化学习后训练（alignment and reinforcement learning post-training），通过人类偏好反馈或可验证过程奖励塑造模型的安全性与长链条复杂推理表现。后两个阶段之所以能凭少量样本在广泛任务上奏效，根基在于第一阶段预训练早已把知识与推理回路编码进了参数空间。

回顾预训练方法本身的演进，自然语言表示学习经历了三次关键跨越。第一次跨越发生在 2013 年前后，以 Word2Vec 与 GloVe 为代表的词嵌入（word embedding）利用滑动窗口内的词共现统计规律，为词表中的每个词学习固定维度的稠密向量。静态词向量虽然消除了独热编码（one-hot encoding）的维度灾难并捕捉了线性语义类比，但每个词在任何语境下都只能共享同一个上下文无关的静态向量，无法区分一词多义，下游任务依然必须从随机初始化开始训练完整的分类或序列主干网络。

第二次跨越发生在 2018 至 2019 年，研究者将多层 Transformer 引入自监督预训练，形成了“预训练加特定任务微调”的上下文动态表示范式，代表路线是仅编码器（encoder-only）架构的 BERT 与编码器—解码器（encoder-decoder）架构的 T5[^bert-t5-ref]。BERT（Bidirectional Encoder Representations from Transformers，基于 Transformer 的双向编码器表示）提出掩码语言建模（masked language modeling，简称 MLM）目标，随机将输入序列中约 $15\%$ 的词元替换为特殊掩码标记 `[MASK]`，令多层双向自注意力编码器同时读取左右两侧上下文来还原被遮盖词元。双向上下文赋予了 BERT 出色的句子理解与抽取表现，只需附加轻量线性输出头并在数千条标注样本上微调，就能大幅刷新分类与阅读理解基准。T5（Text-to-Text Transfer Transformer）则将各类任务统一为文本到文本转换，采用跨度损毁去噪（span corruption）目标，把原文连续词元片段替换为哨兵标记送入双向编码器，再由解码器依次还原被挖除的片段。

[^bert-t5-ref]: BERT 由 Jacob Devlin 等人于 2018 年提出（NAACL 2019），确立了双向掩码语言建模与下游微调范式；T5 由 Colin Raffel 等人于 2019 年提出（JMLR 2020），系统比较了编码器—解码器架构下的跨度去噪目标与多任务文本转换方案。

当参数与语料向百亿、千亿级继续扩张时，双向掩码与跨度去噪的结构性掣肘逐渐显现。首先在监督效率上，BERT 处理长度为 $S$ 的序列时，前向与反向计算覆盖全部 $S$ 个位置，却只有被遮盖的约 $15\%$ 位置产生交叉熵损失并回传有效监督信号；同时预训练高频出现的 `[MASK]` 标记在下游真实文本中完全缺失，造成预训练与微调的分布错位。其次在任务接口上，仅编码器模型缺乏直接的自回归多步生成机制，每次迁移新任务仍需挂载专属输出头微调；编码器—解码器架构则将约一半参数固定分配给双向编码器，在超长对话与代码生成中不如单一均质结构高效。

第三次跨越由此汇入以 GPT（Generative Pre-trained Transformer，生成式预训练 Transformer）系列为代表的仅解码器（decoder-only）因果自回归预训练范式[^gpt-ref]。如 6.2.1 所述，仅解码器架构施加严格的下三角因果掩码，令每个位置仅聚合前序上下文来预测紧邻的下一词元（next-token prediction），最小化序列平均负对数似然

$$\mathcal{L}_{\text{CLM}}(\theta) = -\frac{1}{T} \sum_{t=1}^{T} \log p_\theta(x_t \mid x_1, \dots, x_{t-1})$$

借助教师强制（teacher forcing）并行训练，一条长 $T$ 的序列在单次前向与反向传播中，全部 $100\%$ 的词元位置同时充当预测目标并回传稠密梯度。两类预训练范式的监督密度及下游接口对比如图所示。

[^gpt-ref]: Alec Radford 等人于 2018 至 2019 年提出 GPT-1 与 GPT-2；Tom Brown 等人于 2020 年发表 1750 亿参数的 GPT-3（《Language Models are Few-Shot Learners》，NeurIPS 2020），证明大规模自回归语言模型无需梯度更新即可通过少样本提示解决广泛下游任务。

![双向掩码去噪预训练与因果自回归预训练的监督密度对比，以及连续交叉熵损失平滑下降映射为多步离散评价指标陡峭跃迁的机理示意。](fig/pretrain_evolution.svg){width=94%}

从信息论（information theory）视角审视，最小化真实语料分布与模型分布之间的期望交叉熵，严格等价于利用算术编码（arithmetic coding）无损压缩该语料时的平均码长逼近香农熵（Shannon entropy）下界。自然文本与程序源码蕴含着深层的因果生成机制，当上文是一道物理题干与“由动量守恒可得”时，压低后续公式词元的交叉熵迫使隐状态建立物理量间的代数约束；当上文是一段缺陷代码、报错信息与“修复后代码为”时，准确预测后续语句迫使网络在隐空间模拟控制流与变量状态转移。预测下一词元把人类书写在文本与代码中的语法、百科事实与演绎推理悉数转化为高密度自监督信号，体现了“极致压缩即预测与理解”的基本原理。

## 上下文学习、思维链与涌现现象的度量辨析

当自回归预训练模型跨越百亿参数与数千亿词元门槛后，模型与下游任务的交互方式发生了质变。由于分类、问答、翻译或代码生成均可自然表述为文本前缀加待续写后缀，使用者无需修改网络结构或更新任何权重参数 $\theta$，只需在提示词（prompt）中写明指令（零样本提示），或在待解问题 $x_{\text{query}}$ 前拼接若干组输入输出示范 $(x^{(1)}, y^{(1)}), \dots, (x^{(k)}, y^{(k)})$ 并自回归采样条件续写，模型便能在单次前向推理中识别示范隐含的任务格式与映射规律。这种仅凭注意力读取上下文前缀完成测试时任务适配的现象称为上下文学习（in-context learning，简称 ICL）。

面对多位数算术或复杂逻辑推演任务，若要求模型读完题干后立刻在紧邻的下一词元直接输出最终答案，单个词元所能调动的串行非线性变换深度就被锁死在网络总层数 $L$ 以内。思维链（chain-of-thought，简称 CoT）提示通过引导模型先逐步写出中间推导步骤、最后给出结论，打破了单步固定深度的计算上限[^cot-emergent-ref]。每生成一个中间推理词元，该词元便追加进键值缓存充当后续可见的工作记忆，将一步难以跨越的复杂复合映射拆解为一连串单步高概率可解的初等步骤，使测试时序列算力随思考链长度动态延展（也为 6.2.5 强化学习推理模型奠定了基础）。

[^cot-emergent-ref]: 思维链提示参见 Jason Wei 等《Chain-of-Thought Prompting Elicits Reasoning in Large Language Models》（NeurIPS 2022）；涌现现象及其与离散评价指标非线性关系的辨析参见 Jason Wei 等（TMLR 2022）与 Rylan Schaeffer 等《Are Emergent Abilities of Large Language Models a Mirage?》（NeurIPS 2023）。

与上下文学习和思维链相伴的另一著名观察是涌现现象（emergent abilities），即在多步算术、音标转写与多跳推理等基准上，小模型准确率长期停留在随机猜测附近，一旦训练算力与参数规模跨过特定临界点，准确率便在双对数横轴上陡峭跃升。对照前图右栏即可看清底层连续学习与宏观跳变的数学联系。倘若直接追踪目标词元的连续交叉熵损失 $L(C)$，无论在临界点前后，损失始终随算力对数 $\log_{10} C$ 平滑幂律下降，毫无突变。宏观准确率的陡升主要源于下游离散精确匹配指标（exact-match accuracy）施加的高次幂非线性变换。设一道题要求连续输出 $k$ 个关键步骤词元且全对才计 $1$ 分，单步词元平均正确概率为 $p = \exp(-\ell)$。当单步损失 $\ell$ 随算力扩大从 $0.69$ 平滑降至 $0.16$ 与 $0.05$ 时，单步概率 $p$ 仅从 $0.50$ 连续升至 $0.85$ 与 $0.95$；但 $k = 10$ 步全对的整题准确率 $P_{\text{exact}} \approx p^k$ 却从 $0.50^{10} \approx 0.1\%$ 跃升至 $19.7\%$ 与 $59.9\%$。正是底层交叉熵随算力平滑可预测的幂律衰减，赋予了我们用小规模实验定量外推超大模型损失的理论依据。

## 稠密 Transformer 训练算力近似公式的逐项推导

定量建立神经缩放定律的前提是以统一口径核算预训练消耗的浮点运算量（floating-point operations，简称 FLOPs）。全书遵循系统与架构领域的统一算术口径，一次乘加运算 $c \leftarrow c + a \times b$（multiply-accumulate，简称 MAC）含一次乘法与一次加法，计为 $2$ 次浮点运算。由此可知形状 $(M, K)$ 与 $(K, N_{\text{col}})$ 的矩阵相乘共耗费 $2 M K N_{\text{col}}$ 次浮点运算。对于拥有 $N_{\text{linear}} = d_{\text{in}} d_{\text{out}}$ 个权重的无偏置线性层 $Y = X W$，处理 $B S$ 个词元的总运算量为 $2 B S d_{\text{in}} d_{\text{out}}$，平摊到**单个词元**上的前向浮点运算量恰好是该层参数量的两倍，即 $2 N_{\text{linear}}$。

按此法则逐项统计一个含 $L$ 层解码器块、隐藏维 $d$、前馈中间维 $d_{\text{ff}}$、序列长 $S$ 的稠密自回归 Transformer。先看非词嵌入主干参数量 $N$。每层多头注意力含查询、键、值与输出四组投影矩阵 $W_Q, W_K, W_V, W_O \in \mathbb{R}^{d \times d}$，共 $4 d^2$ 个参数；前馈网络（FFN）在早期两矩阵结构下含 $2 d d_{\text{ff}}$ 个参数（常取 $d_{\text{ff}} = 4 d$），在现代门控 SwiGLU 三矩阵结构下含 $3 d d_{\text{ff}}$ 个参数（常取 $d_{\text{ff}} \approx \frac{8}{3} d$，同样约为 $8 d^2$）；层内归一化仅含 $O(d)$ 参数可忽略。故 $L$ 层非嵌入主干参数总量为

$$N = L \left(4 d^2 + m_{\text{ffn}} d d_{\text{ff}}\right)$$

其中两矩阵前馈取 $m_{\text{ffn}} = 2$，SwiGLU 取 $m_{\text{ffn}} = 3$。缩放定律文献之所以扣除输入词表嵌入表 $V \times d$，是因为嵌入层在前向仅按词元编号做查表而不执行矩阵乘法，扣除后不同深宽比模型的损失曲线才能严格对齐到同一幂律线上[^non-emb-note]。

[^non-emb-note]: Kaplan 等（2020）证实计入词表查表嵌入会使浅层小模型明显偏离幂律直线，扣除后从数百万至千亿参数均收敛于统一幂律；若工程核算需纳入顶层非共享输出词表投影头 $V d$，只需将线性参数替换为 $N + V d$，每个线性参数单词元前向 $2$ 次、训练 $6$ 次浮点运算的系数严格不变。

再统计单次**前向传播**分摊到每个词元的运算量。第一部分是全部主干线性投影层，由“单词元线性层前向算力等于参数量两倍”直接得 $2 N$。第二部分是序列词元间的自注意力矩阵乘，单层内全部注意力头计算得分 $Q_h K_h^\top$ 与加权聚合 $P_h V_h$ 各需 $2 S^2 d$ 次运算，跨 $L$ 层整序列共 $4 L S^2 d$ 次，平摊到单个词元为 $4 L S d$（若底层采用因果分块核函数跳过上三角屏蔽区则有效项减半为 $2 L S d$；此处沿用 Megatron-LM 评测完整稠密张量乘法的标准口径 $4 L S d$），故单词元前向算力为 $2 N + 4 L S d$。

进入**反向传播**时，任意线性算子 $Y = X W$ 既要计算输入激活梯度 $\nabla_X = \nabla_Y W^\top$（耗时 $2 N_{\text{linear}}$），又要计算权重参数梯度 $\nabla_W = X^\top \nabla_Y$（耗时 $2 N_{\text{linear}}$）；注意力中的两个双输入矩阵乘对左右输入分别求导同样耗费前向两倍的乘加次数。因此反向传播运算量恒为前向的 $2$ 倍，即 $4 N + 8 L S d$。合并一前两反，单词元训练浮点运算量为

$$C_{\text{train, token}} \approx 6 N + 12 L S d$$

以典型值 $N \approx 12 L d^2$ 衡量两项比重，注意力项与线性参数项之比为 $\frac{12 L S d}{72 L d^2} = \frac{S}{6 d}$。常规预训练中隐藏维 $d$ 高达 $4096$ 至 $12288$ 而序列长度 $S$ 多取 $2048$ 至 $8192$，$\frac{S}{6 d} \ll 1$，线性参数项占九成以上主导地位。略去次要注意力项并乘以总训练词元数 $D$，即得经典的稠密训练总算力近似公式

$$C \approx 6 N D$$

应用该式需注意两处边界，其一是当序列拉长至 $S = 32768$ 以上时，$12 L S d$ 项随 $S$ 急剧膨胀并反超 $6 N$，直接催生了 6.2.3 的高效注意力架构；其二是若显存优化开启全层激活重计算（见 8.1），反向前重跑一遍前向会使实际硬件执行算力升至约 $8 N D$（算法缩放横轴仍统一取有效算力 $6 N D$）。配套代码 `code/pretrain_scaling.py` 中的 `transformer_train_flops_per_token` 定量核验了上述近似精度与长序列反转（测试见 `code/test.py`）。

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

代入 70 亿级基座典型配置（$L = 32, d = 4096, d_{\text{ff}} = 11008$），算得主干参数 $N \approx 6.48 \times 10^9$；在 $S = 2048$ 时 $6 N$ 近似误差仅为 $7.66\%$，而扩展至 $S = 32768$ 时注意力运算占比跃升至 $57.0\%$，反超全部线性层。

## 神经缩放定律与推理感知最优资源分配

依托 $C \approx 6 N D$，预训练规模规划可形式化为固定算力预算 $C$ 下如何分配参数量 $N$ 与训练词元数 $D$ 以最小化测试交叉熵损失 $L(N, D)$。2020 年 Kaplan 等人首次发现测试损失随 $N$、$D$、$C$ 跨越多个数量级服从幂律（power law），但因早期实验对不同步数的截断运行沿用了同一固定终点学习率退火周期，高估了放大参数的收益（导出 $N_{\text{opt}} \propto C^{0.73}, D_{\text{opt}} \propto C^{0.27}$），致使 GPT-3（$175\text{B}$ 参数）与 Gopher（$280\text{B}$ 参数）均仅在约 $300\text{B}$ 词元上训练，数据严重欠拟合。

2022 年 Hoffmann 等人在 Chinchilla 工作中为每个训练步数独立对齐余弦退火终点，通过等算力U形曲线（IsoFLOP profiles）与联合曲面拟合确立了计算最优缩放定律（compute-optimal scaling laws）[^chinchilla-fit-ref]，给出加性幂律损失模型

$$L(N, D) = E + \frac{A}{N^\alpha} + \frac{B}{D^\beta}$$

式中 $E$ 为自然语言固有的不可约熵，$A / N^\alpha$ 为有限网络容量的函数近似误差，$B / D^\beta$ 为有限训练词元数的优化欠拟合误差。将约束 $D = \frac{C}{6 N}$ 代入并对 $N$ 求导令 $\frac{\mathrm{d}L}{\mathrm{d}N} = 0$，立得极值平衡条件 $\alpha A N^{-\alpha} = \beta B D^{-\beta}$，解出解析最优分配律

$$N_{\text{opt}}(C) = G \left(\frac{C}{6}\right)^{a}, \quad D_{\text{opt}}(C) = G^{-1} \left(\frac{C}{6}\right)^{b}, \quad a = \frac{\beta}{\alpha + \beta},\; b = \frac{\alpha}{\alpha + \beta},\; G = \left(\frac{\alpha A}{\beta B}\right)^{\frac{1}{\alpha + \beta}}$$

由于实测幂指数 $\alpha \approx 0.3478$ 与 $\beta \approx 0.3658$ 高度接近，导出 $a \approx 0.513 \approx 0.5$ 且 $b \approx 0.487 \approx 0.5$。这意味着**算力预算每扩大 $K$ 倍，最优参数量与最优训练词元数应同步各扩大约 $\sqrt{K}$ 倍**，最优词参比 $D_{\text{opt}} / N_{\text{opt}}$ 稳定在 **$20$ 个词元每参数**附近。沿用 Gopher 的同一笔算力预算 $C \approx 5.76 \times 10^{23}$ FLOPs，Chinchilla 将模型缩减至 $70\text{B}$ 参数并在 $1.4\text{T}$ 词元上充分收敛，实现了下游基准的全面反超。

[^chinchilla-fit-ref]: Hoffmann 等《Training Compute-Optimal Large Language Models》（NeurIPS 2022）通过等算力曲线确立了 $a \approx 0.5, b \approx 0.5$ 及约 20 倍词参比准则；由于原文方法三表格打印参数存在两位小数舍入误差，Besiroglu 等《Chinchilla Scaling, A Replication Attempt》（2024）对原始数据重拟合给出高精度自洽常数 $E = 1.8172, A = 482.01, B = 2085.43, \alpha = 0.3478, \beta = 0.3658$，代入解析式在 $5.76 \times 10^{23}$ 预算下得 $N_{\text{opt}} \approx 72.3\text{B}, D_{\text{opt}} \approx 1.33\text{T}$（词参比 $18.4$），本小节代码统一采用该组自洽参数。

![固定训练算力预算下的等算力损失U形曲线与谷底最优分配轨迹（左），以及在相同目标验证损失约束下计入海量在线服务词元后从训练最优点向推理感知过度训练点的迁移（右）。](fig/scaling_isoflop.svg){width=94%}

然而 Chinchilla 最优仅最小化**一次性离线训练算力** $6 N D_{\text{train}}$，忽略了模型上线后服务海量用户请求的**累计在线推理算力** $2 N D_{\text{infer}}$（每生成 $1$ 个词元前向约耗费 $2 N$ 次运算）。当目标质量固定为 $L(N, D_{\text{train}}) = L_{\text{target}}$ 时，工业界真正需要最小化的是训练加部署全生命周期总算力

$$C_{\text{total}}(N) = 6 N D_{\text{train}}(N) + 2 N D_{\text{infer}}, \quad D_{\text{train}}(N) = \left(\frac{B}{L_{\text{target}} - E - A N^{-\alpha}}\right)^{\frac{1}{\beta}}$$

这便是推理感知缩放定律（inference-aware scaling law）与过度训练（overtraining）策略的数学根源[^overtrain-moe-ref]。多投入几万亿训练词元虽使单次预训练成本偏离谷底，却把达到同等质量所需的参数量 $N$ 压缩数倍，使后续数十万亿次在线生成的显存占用、首词延迟与推理账单成倍下降。配套代码定量对比了训练最优与推理感知最优的模型选择。

[^overtrain-moe-ref]: 推理感知缩放权衡参见 Niklas Sardana 等《Beyond Chinchilla-Optimal, Accounting for Inference in Language Model Scaling Laws》（ICML 2024）；稀疏混合专家双变量缩放规律参见 Aidan Clark 等（ICML 2022）及 DeepSeek-V3 技术报告。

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

在同为 $L_{\text{target}} = 1.9744$ 的质量要求下，零推理负载时最优解落在 $72\text{B}$ 参数、$1.33\text{T}$ 词元（词参比 $18.5$）；计入 $200\text{T}$ 累计服务词元后，全生命周期最优点移至 $18\text{B}$ 参数、$24.1\text{T}$ 训练词元（词参比 $1340$），单次推理降本 $75\%$。当 $D_{\text{train}}$ 极大时稠密小模型终将触及自身容量渐近线 $E + A / N^\alpha$；若要继续兼顾大容量与低推理开销，6.2.3 将介绍的混合专家模型（MoE）通过每步仅路由激活少数专家，将存储知识的总参数量与决定单步算力的激活参数量 $N_{\text{active}}$（训练算力近似 $6 N_{\text{active}} D$）解耦，移动了缩放效率前沿。各阶段代表性基座模型的参数与词元配比汇总如下表。

| 代表性模型（年份） | 架构类型 | 总参数量 | 单词元激活参数 | 训练词元数 $D$ | 词元与激活参数比 | 缩放定位 |
| --- | --- | --- | --- | --- | --- | --- |
| GPT-3（2020） | 稠密解码器 | $175\text{B}$ | $175\text{B}$ | $0.30\text{T}$ | $\approx 1.7$ | 早期重参数轻数据探索 |
| Gopher（2021） | 稠密解码器 | $280\text{B}$ | $280\text{B}$ | $0.30\text{T}$ | $\approx 1.1$ | 参数过剩、数据欠拟合 |
| Chinchilla（2022） | 稠密解码器 | $70\text{B}$ | $70\text{B}$ | $1.40\text{T}$ | $20.0$ | 一次性训练算力最优基准 |
| LLaMA-65B（2023） | 稠密解码器 | $65\text{B}$ | $65\text{B}$ | $1.40\text{T}$ | $\approx 21.5$ | 首批开源对标计算最优基座 |
| Llama 3 8B（2024） | 稠密解码器 | $8.0\text{B}$ | $8.0\text{B}$ | $15.0\text{T}$ | $1875$ | 面向部署的深度过度训练 |
| Qwen2.5 7B（2024） | 稠密解码器 | $7.6\text{B}$ | $7.6\text{B}$ | $18.0\text{T}$ | $\approx 2368$ | 多领域与合成语料过度训练 |
| DeepSeek-V3（2024） | 稀疏混合专家 | $671\text{B}$ | $37.0\text{B}$ | $14.8\text{T}$ | $400$ | 稀疏扩容结合激活级过训练 |

## 现代开源基座的数据配比、序列打包与 WSD 调度

确定了规模与十余万亿词元预算后，如何组织多源语料并调控数十万步的参数更新轨迹，直接决定开源基座模型的上限。围绕 LLaMA、Llama 3、Qwen 与 DeepSeek 等百亿至数千亿级基座的研发实践，业界沉淀出了一套成熟的算法级预训练配方[^open-llm-ref]。

[^open-llm-ref]: 代表性开源基座技术报告参见 Hugo Touvron 等《LLaMA》（2023）、Aaron Grattafiori 等《The Llama 3 Herd of Models》（2024）、Qwen 团队《Qwen2.5 Technical Report》（2024）以及 DeepSeek-AI《DeepSeek-V3 Technical Report》（2024）。

第一环是多源语料领域配比（domain mixture）与课程式数据退火（curriculum data annealing）。经过 8.3.2 的清洗去重与质量分级后，团队通常在小规模代理模型上实验寻优各领域采样权重，压低模板广告等低信息密度网页占比，将程序源码与数学科学文献总占比上调至两至三成以强化长程符号逻辑。同时实施全周期动态数据课程，前八至九成词元遍历广覆盖多样化语料夯实知识广度；末尾 $10\%$ 至 $20\%$ 词元的退火冲刺段则切换至精选教科书、精校百科与高质量合成数学代码分布，引导参数精确收敛至高质流形。为避免全程使用超长序列让 $12 L S d$ 注意力项拖慢主体吞吐，主体阶段通常固定 $4096$ 或 $8192$ 窗口，进入末期再分阶段阶梯拉长至 $32768$ 与 $131072$ 并同步调高 6.2.1 的旋转位置编码基频（RoPE ABF），仅耗费总词元 $3\%$ 至 $5\%$ 即可平滑解锁十万级长上下文检索。

第二环是多文档序列打包（sequence packing）与跨文档注意力隔离。原始文档长短悬殊，若按定长窗口补齐无效填充符（padding），矩阵计算单元将损失大量有效算力。工程上普遍在每篇文档末尾追加结束符 `<eos>` 后首尾拼接并按窗口长度 $S$ 切块，使有效词元占空比逼近 $100\%$。为防止同一窗口内后一篇文档在注意力层读取前一篇无关文档的键值向量或继承失真的递增位置，打包时必须记录每个词元的文档编号 `doc_id` 并在新文档起始处将文档内相对位置 `pos_id` 归零，同时施加**块对角因果掩码**（block-diagonal causal mask），规定查询 $i$ 仅当键 $j$ 满足 `doc_id[i] == doc_id[j]` 且 $j \le i$ 时可见（配合变长分块注意力核函数传入子文档累计偏移数组可直接跳过跨文档空块）。打包掩码结构与学习率调度曲线如下图所示。

![多文档拼接序列打包下的文档内位置重置与块对角因果注意力隔离掩码（左），以及支持任意检查点分叉退火与无缝续训的预热—稳定—快速衰减（WSD）学习率调度曲线（右）。](fig/packing_and_wsd.svg){width=94%}

配套代码中的 `pack_documents_and_mask` 完整展示了多文档拼接、位置归零与块对角因果掩码构造。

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

第三环是批大小爬坡与预热—稳定—快速衰减（Warmup-Stable-Decay，简称 WSD）学习率调度器[^wsd-ref]。训练初期损失陡峭、小批次（如两百万词元）即可提供高信噪比梯度快速下降；随损失进入平缓区，梯度噪声尺度增大，分段将全局批大小翻倍放大至上千万词元可在维持更新信噪比的同时吃满数千卡并行吞吐。传统余弦退火调度 $\cos(\pi t / T_{\max})$ 强迫在开训第 0 步预先锁死总步数 $T_{\max}$，既不便中途低成本验收完全收敛表现，也难以在训完预设预算后平滑追加新语料续训。WSD 调度器则拆分为三段，经数千步线性预热（Warmup）升至峰值 $\eta_{\max}$ 后，在占总程八至九成的稳定期（Stable）保持恒定学习率 $\eta_{\max}$ 且完全独立于终点 $T_{\max}$；当需要在任意词元里程碑交付模型时，只需从稳定平台检查点分叉出占总步数 $10\%$ 至 $20\%$ 的快速衰减期（Decay）并同步切入高质退火语料，损失随即陡降收敛至媲美甚至超越完整余弦退火的水平，同时主干仍可无缝继续向前续训。

[^wsd-ref]: WSD 学习率调度器及其分支退火特性参见 Shengding Hu 等《MiniCPM》（2024）与 Alexander Hägele 等《Scaling Laws and Compute-Optimal Training Beyond Fixed Training Durations》（NeurIPS 2024）。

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

## 大规模预训练动态、损失尖峰成因与数值稳定实践

在横跨数万亿词元的训练动态中，模型早期快速拟合高频词统计与基础句法，中后期逐步分化出负责上下文结构对齐的归纳头（induction heads）并沉淀百科与推理回路。对高价值代码与数学子集做适度上采样（一般控制在 $4$ 轮以内）可持续带来泛化收益，但若局部重复语料过多，庞大参数极易逐字死记硬背（memorization），造成泛化退化与隐私文本复现。

更大规模工程挑战来自百亿至千亿级混合精度（BF16 / FP8）预训练突发的**损失尖峰**（loss spike）。平稳下降的损失可能在数步内骤升数倍、伴随梯度暴涨乃至非数（`NaN`）污染优化器动量，迫使回滚历史检查点。损失尖峰轨迹与算法级根治防线如下图所示。

![大规模混合精度预训练中的损失尖峰发散轨迹（左），以及通过逐头均方根 QK-Norm、词表配分函数 z-loss 正则化与深度缩放初始化协同消除尖峰的算法稳定防线（右）。](fig/loss_spike_stability.svg){width=94%}

微观诊断表明尖峰主要源自两条数值失稳通道[^stability-ref]。第一条通道是深层自注意力的**对数几率膨胀**（attention logit growth），长时间高学习率驱动下部分头的 $W_Q, W_K$ 谱范数持续爬升，使缩放内积 $\langle q_i, k_j \rangle / \sqrt{d_h}$ 二次放大至数百以上，导致 Softmax 坍缩为单点饱和硬切换，一旦遭遇罕见异常样本即激发剧烈的雅可比梯度震荡。根治手段是在点积前对单头查询与键分别施加**查询—键均方根归一化**（QK-Norm），将 $\hat{q}, \hat{k}$ 约束在二范数不超过 $\sqrt{d_h}$ 的球面上；由柯西—施瓦茨不等式可知 $|\langle \hat{q}, \hat{k} \rangle / \sqrt{d_h}| < \sqrt{d_h}$（如 $d_h = 128$ 时恒小于 $11.32$），彻底封死了注意力得分失控与指数饱和。

[^stability-ref]: 注意力对数几率增长与 `QK-Norm` 稳定机理参见 Mostafa Dehghani 等（ICML 2023）与 Mitchell Wortsman 等《Small-scale Proxies for Large-scale Transformer Training Instabilities》（ICLR 2024）；输出层 `z-loss` 参见 Aakanksha Chowdhery 等《PaLM》（JMLR 2023）。

第二条通道位于顶层词表输出层。因 Softmax 具有平移不变性，给词表未归一化对数几率 $z \in \mathbb{R}^V$ 整体加上常数偏移不会产生任何交叉熵梯度，导致 $z$ 在数十万步混合精度舍入积累下易向正无穷整体漂移，直至对数配分函数 $\log Z = \log \sum_{v=1}^{V} \exp(z_v)$ 触碰半精度上界溢出。为此现代千亿基座普遍在交叉熵之上叠加微弱的 **`z-loss` 正则项** $\mathcal{L}_z = \lambda_z (\log Z)^2$（常取 $\lambda_z = 10^{-4}$）。对第 $v$ 维对数几率求偏导可得

$$\frac{\partial \mathcal{L}_z}{\partial z_v} = 2 \lambda_z \left(\log Z\right) p_v$$

当 $\log Z$ 偏离零点漂移时，该梯度沿预测概率分布 $p_v$ 温和拉回输出水位而不改变任何两个词元之间的概率比值。配套代码 `stabilize_qk_and_zloss` 定量演示了这两项机制。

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

此外，工程实现还需配合三项基础防护，即将汇入残差主干的 $2 L$ 个子层输出投影初始标准差按 $1/\sqrt{2 L}$ 缩放以保持深层初始激活单位方差，采用单精度 FP32 维护主权重与 AdamW 动量（常取 $\beta_1 = 0.9, \beta_2 = 0.95$ 并仅对二维矩阵施加权重衰减），以及开启阈值为 $1.0$ 的全局梯度二范数裁剪以拦截偶发脏样本脉冲。至此我们完成了稠密预训练与缩放的完整闭环；而前文揭示的超长序列注意力算力反超与全参数激活推理开销两大瓶颈，将直接引出下一小节 6.2.3 高效注意力与稀疏混合专家模型结构的设计演进。

## 本节核心问题参考解答

对应开篇学习目标中的三组核心问题，下面给出简明参考解答，供学完对照自检。

关于预训练范式差异与涌现度量关系，双向掩码预训练（BERT）每步仅约 $15\%$ 遮盖位置产生损失，存在 `[MASK]` 分布错位且不便直接自回归生成；仅解码器因果自回归预训练（GPT）使序列 $100\%$ 词元同步回传梯度，压缩文本与代码迫使隐状态内化知识推理，并使下游任务无需改结构即可通过少样本上下文示范与思维链提示统一转化为条件续写。底层连续交叉熵损失始终随算力对数平滑幂律下降，宏观涌现跳变源于连续 $k$ 步全对才得分的离散精确匹配指标 $p^k$ 对平滑上升的单步正确概率 $p = \exp(-\ell)$ 施加了高次幂非线性放大。

关于 $C \approx 6 N D$ 推导、Chinchilla 最优与推理感知过训练，按一次乘加计 $2$ 次浮点运算，含 $N$ 个非嵌入主干线性参数的稠密 Transformer 单词元前向线性运算为 $2 N$，反向求激活梯度与权重梯度各为 $2 N$（合 $4 N$），常规长度 $S \ll 6 d$ 时注意力项 $12 L S d$ 占比很小，故 $D$ 个词元总训练算力为 $C \approx 6 N D$。在 $L(N, D) = E + A N^{-\alpha} + B D^{-\beta}$ 与 $C = 6 N D$ 下求极值得 $\alpha A N^{-\alpha} = \beta B D^{-\beta}$，因 $\alpha \approx \beta$，导出 $N_{\text{opt}} \propto C^{0.5}, D_{\text{opt}} \propto C^{0.5}$（每参数约配 $20$ 个词元）。当计入累计在线服务词元 $D_{\text{infer}}$ 以最小化全生命周期总算力 $6 N D_{\text{train}} + 2 N D_{\text{infer}}$ 时，最优策略显著移向用十余万亿词元（上千倍词参比）深度过度训练紧凑小模型以大幅摊薄单次在线推理与显存成本。

关于多文档打包掩码、WSD 调度与损失尖峰抑制，多文档拼接填满定长窗口时须在每篇新文档开头将位置编号归零，并施加仅允许同文档编号且 $j \le i$ 的块对角因果注意力掩码以阻断跨文档污染。WSD 调度器在恒定稳定期独立于总步数终点运行，支持随时无缝续训并在任意检查点分叉出快速衰减段切入精选退火语料。针对混合精度损失尖峰，逐头均方根 `QK-Norm` 将注意力缩放内积严格封顶在 $\sqrt{d_h}$ 以内以消除饱和梯度震荡，词表输出层 `z-loss` 正则项 $\lambda_z (\log Z)^2$ 利用梯度 $2 \lambda_z (\log Z) p_v$ 在保持类别概率比值不变的前提下将对数配分函数拉回零点附近。

## 参考来源

- Jacob Devlin 等《BERT, Pre-training of Deep Bidirectional Transformers for Language Understanding》（NAACL，2019 年）、Colin Raffel 等《Exploring the Limits of Transfer Learning with a Unified Text-to-Text Transformer》（JMLR，2020 年）以及 Tom Brown 等《Language Models are Few-Shot Learners》（NeurIPS，2020 年），双向掩码建模、序列去噪与大规模自回归少样本上下文学习奠基工作
- Jason Wei 等《Chain-of-Thought Prompting Elicits Reasoning in Large Language Models》（NeurIPS，2022 年）与 Rylan Schaeffer 等《Are Emergent Abilities of Large Language Models a Mirage?》（NeurIPS，2023 年），思维链提示机制与涌现现象的连续损失对比离散指标度量辨析
- Jared Kaplan 等《Scaling Laws for Neural Language Models》（2020 年）、Jordan Hoffmann 等《Training Compute-Optimal Large Language Models》（NeurIPS，2022 年）、Tamay Besiroglu 等《Chinchilla Scaling, A Replication Attempt》（2024 年）以及 Niklas Sardana 等《Beyond Chinchilla-Optimal, Accounting for Inference in Language Model Scaling Laws》（ICML，2024 年），$C \approx 6 N D$ 算力推导、计算最优缩放定律与推理感知过度训练权衡
- Aaron Grattafiori 等《The Llama 3 Herd of Models》（2024 年）、Qwen 团队《Qwen2.5 Technical Report》（2024 年）、DeepSeek-AI《DeepSeek-V3 Technical Report》（2024 年）以及 Shengding Hu 等《MiniCPM》（2024 年），多源数据退火配比、多文档块对角序列打包与 WSD 学习率调度实践
- Aakanksha Chowdhery 等《PaLM, Scaling Language Modeling with Pathways》（JMLR，2023 年）与 Mitchell Wortsman 等《Small-scale Proxies for Large-scale Transformer Training Instabilities》（ICLR，2024 年），大规模混合精度训练损失尖峰成因、`QK-Norm` 与 `z-loss` 数值稳定机制
