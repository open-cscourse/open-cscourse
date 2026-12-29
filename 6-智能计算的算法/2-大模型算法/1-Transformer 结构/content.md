# Transformer 结构

在 6.1.5 讨论的循环神经网络（recurrent neural network，简称 RNN）、长短期记忆网络（long short-term memory，简称 LSTM）与门控循环单元（gated recurrent unit，简称 GRU）中，序列隐状态必须沿时间步按 $h_t = f(h_{t-1}, x_t)$ 一步等一步顺序递推。第 $t$ 步计算必须等待第 $t-1$ 步完成，导致长度为 $T$ 的训练序列无法在时间维度上并行展开，难以填满现代图形处理器（graphics processing unit，简称 GPU）等矩阵加速器的高并发计算阵列。与此同时，首尾相距 $|i - j|$ 个词元（token，即文本经分词器切分后送入模型的最小离散符号单元）的两个位置只能靠单一固定维度的隐状态向量接力传话，信号传递最短路径长达 $O(T)$ 跳，反向传播连乘 $|i - j|$ 步雅可比矩阵后，跨百步以上的句法依存与指代线索极易在途中耗散。2017 年，Ashish Vaswani 等人提出的 Transformer 架构彻底舍弃了时间维循环递推，以自注意力（self-attention，让序列内任意两位置直接按内容相关性动态加权汇聚信息的机制）配合逐位置前馈网络（position-wise feed-forward network，简称 FFN，对每个词元位置独立施加相同多层非线性映射的子网络），主动用 $O(T^2)$ 次成对词元交互的计算代价，换取任意两位置间 $O(1)$ 跳的最短直连信号路径与训练期全序列矩阵乘并发，由此奠定了当代大语言模型（large language model，简称 LLM）与多模态基础模型的统一算法骨架[^621-vaswani-2017]。

[^621-vaswani-2017]: Transformer 架构由 Ashish Vaswani、Noam Shazeer、Niki Parmar 等人于 2017 年在奠基论文《Attention Is All You Need》中提出，最初面向序列到序列机器翻译任务设计，随后演进为自然语言处理、代码生成、视觉理解与科学计算领域的通用骨干网络。

## 缩放点积自注意力与下三角因果掩码

设长度为 $T$ 的输入词元序列经嵌入查表后排成二维矩阵 $X = [x_1, x_2, \dots, x_T]^\top \in \mathbb{R}^{T \times d_{\text{model}}}$，其中 $d_{\text{model}}$ 为模型隐藏层特征宽度。为了在单次算子调用中让序列内任意位置直接检索全局上下文，自注意力机制借鉴了关联存储器中的内容寻址原理，引入三组可学习线性投影矩阵 $W_Q \in \mathbb{R}^{d_{\text{model}} \times d_k}$、$W_K \in \mathbb{R}^{d_{\text{model}} \times d_k}$ 与 $W_V \in \mathbb{R}^{d_{\text{model}} \times d_v}$，将输入矩阵 $X$ 同步映射为三组职责分明的表征：主动发起上下文检索诉求的查询矩阵（query）$Q = X W_Q \in \mathbb{R}^{T \times d_k}$、供各位置匹配比对特征标签的键矩阵（key）$K = X W_K \in \mathbb{R}^{T \times d_k}$，以及承载实际待提取语义内容的值矩阵（value）$V = X W_V \in \mathbb{R}^{T \times d_v}$。

在计算第 $i$ 号位置融合上下文后的输出时，模型取第 $i$ 行查询向量 $q_i \in \mathbb{R}^{d_k}$ 与全序列所有位置 $j \in \{1, \dots, T\}$ 的键向量 $k_j \in \mathbb{R}^{d_k}$ 逐一求向量内积以度量相关性，除以缩放常数 $\sqrt{d_k}$ 并沿行执行指数归一化（Softmax）转化为非负且行和为 1 的概率权重后，对全体值向量 $v_j \in \mathbb{R}^{d_v}$ 求加权平均。写成整句并发矩阵形式，缩放点积注意力（scaled dot-product attention）定义为

$$\text{Attention}(Q, K, V) = \text{Softmax}\!\left(\frac{Q K^\top}{\sqrt{d_k}}\right) V$$

上式中，无论两个词元紧邻还是横跨数千词元，它们之间的信号交互跳数均恒为 $O(1)$；全序列两两相关性与特征聚合仅需一次通用矩阵乘法（general matrix multiplication，简称 GEMM）$Q K^\top$ 与一次矩阵乘法 $P V$ 即可同步算完，能够充分释放现代加速器的张量流水线吞吐。

分母中的缩放因子 $\sqrt{d_k}$ 直接决定了高维注意力网络在反向传播时能否维持有效梯度。设在参数初始化或层归一化稳态下，查询向量 $q \in \mathbb{R}^{d_k}$ 与键向量 $k \in \mathbb{R}^{d_k}$ 的各维分量相互独立，且均满足零均值 $\mathbb{E}[q_c] = \mathbb{E}[k_c] = 0$ 与单位方差 $\text{Var}(q_c) = \text{Var}(k_c) = 1$（$c = 1, \dots, d_k$）。单个维度乘积项 $q_c k_c$ 的期望为 $\mathbb{E}[q_c]\mathbb{E}[k_c] = 0$，方差为

$$\text{Var}(q_c k_c) = \mathbb{E}[q_c^2 k_c^2] - (\mathbb{E}[q_c k_c])^2 = \mathbb{E}[q_c^2]\mathbb{E}[k_c^2] - 0 = 1 \times 1 = 1$$

将 $d_k$ 个相互独立的分量乘积求和得到未缩放原始点积 $u = q^\top k = \sum_{c=1}^{d_k} q_c k_c$，由独立随机变量之和的方差可加性可知

$$\mathbb{E}[u] = 0, \qquad \text{Var}(u) = \sum_{c=1}^{d_k} \text{Var}(q_c k_c) = d_k$$

原始点积的标准差 $\sqrt{d_k}$ 随特征维度增宽而持续增大。在大模型常见的 $d_k = 64$ 或 $128$ 配置下，原始点积标准差达 8 至 11.3，同一行内最大得分与次大得分极易拉开 15 至 25 以上的数值差距。送入行归一化函数 $p_m = \exp(s_m) / \sum_{r=1}^T \exp(s_r)$ 后，指数运算会将最大分量概率 $p_{m^*}$ 推向 1，其余位置概率压向 0，退化为近似独热（one-hot）分布。考察行归一化输出 $p_m$ 对输入得分 $s_n$ 的雅可比偏导数

$$\frac{\partial p_m}{\partial s_n} = p_m (\delta_{mn} - p_n)$$

其中克罗内克符号在 $m = n$ 时取 $\delta_{mn} = 1$，在 $m \neq n$ 时取 $\delta_{mn} = 0$。一旦概率分布滑入 $p_{m^*} \approx 1$ 且其余 $p_n \approx 0$ 的极端饱和区，主对角项 $p_{m^*}(1 - p_{m^*})$、其余对角项 $p_n(1 - p_n)$ 与所有非对角交叉项 $-p_m p_n$ 都会同时逼近 0，反向传播经过归一化层时梯度几乎归零，查询与键投影矩阵便失去更新动力。显式令缩放得分 $s = u / \sqrt{d_k}$，即可将方差精确修正为 $\text{Var}(s) = \text{Var}(u) / d_k = 1$，使注意力分布在任意子空间宽度下都驻留在梯度充沛的线性敏感区。

当自注意力用于从左向右逐词生成的自回归语言模型时，还必须解决整句并行训练与时间因果律之间的冲突。训练期一次性输入完整序列 $x_1, \dots, x_T$ 同步预测各位置的下一词元 $x_{i+1}$，若直接计算全矩阵 $Q K^\top$，第 $i$ 行的查询 $q_i$ 就会匹配第 $j > i$ 列的未来键 $k_j$ 并读取未来值 $v_j$，发生提前窥探答案的信息泄漏，导致推理期面对未知未来时彻底失效。为此，模型在行归一化之前向缩放得分矩阵加上一张尺寸为 $T \times T$ 的下三角因果掩码（causal mask）矩阵 $M$，对满足 $j \le i$ 的历史与当前位置赋值 0，对满足 $j > i$ 的严格上三角未来位置赋值负无穷 $-\infty$。经指数映射 $\exp(-\infty) = 0$ 后，所有未来位置的注意力权重严格清零，仅历史前缀 $1 \dots i$ 参与行内概率分配，其完整数据流如下图所示。

![缩放点积注意力通过除以 $\sqrt{d_k}$ 将内积方差还原为 1 以消除梯度饱和，并借助严格上三角置 $-\infty$ 的因果掩码阻断未来词元泄漏。](fig/scaled_dot_attention.svg){width=88%}

下面用纯 Python 标准库给出包含数值稳定行归一化与下三角因果掩码的缩放点积注意力可运行实现。

```python
def scaled_dot_product_attention(Q, K, V, causal=False, scale=True):
    """计算缩放点积注意力 Softmax(Q K^T / sqrt(d_k) + M) V，支持下三角因果掩码。"""
    seq_q, d_k, seq_k, d_v = len(Q), len(Q[0]), len(K), len(V[0])
    inv_s = (1.0 / math.sqrt(d_k)) if scale else 1.0
    out = []
    for i in range(seq_q):
        scores = [-float("inf") if (causal and j > i)
                  else sum(Q[i][c] * K[j][c] for c in range(d_k)) * inv_s for j in range(seq_k)]
        row_max = max(scores)
        exps = [0.0 if s == -float("inf") else math.exp(s - row_max) for s in scores]
        probs = [e / sum(exps) for e in exps]
        out.append([sum(probs[j] * V[j][c] for j in range(seq_k)) for c in range(d_v)])
    return out
```

实现中每行先减去该行最大得分 `row_max` 再求指数以防止浮点上溢，并将 `-float("inf")` 掩码位直接映射为浮点零以避免无穷大相减产生非数（not a number，简称 NaN）。定量实验表明，将第 3 号未来位置的输入特征篡改为极端大数 99.0 时，开启 `causal=True` 算出的前三个位置输出偏差严格为 0，证实未来信息零泄漏；而在 $d_k = 256$ 的正交随机分布实验中，关闭缩放 `scale=False` 会令最大注意力概率饱和至 0.99999 以上、主通道梯度系数 $p_{\max}(1 - p_{\max})$ 骤降至 $6.14 \times 10^{-6}$，开启 `scale=True` 后该梯度系数恢复至 0.205，有效梯度强度提升超过三万倍。同时应当看到，上方代码逐行显式构造了长度为 $T$ 的分数列表，在真实长序列训练中若将尺寸达 $T \times T$ 的注意力中间矩阵读写至片外高带宽显存（high bandwidth memory，简称 HBM），将引发沉重的显存容量与访存带宽瓶颈；6.2.3 将从算法结构上削减注意力复杂度与键值头开销，7.4.6 则将剖析利用片上高速缓存分块融合而不落盘 $T \times T$ 矩阵的 FlashAttention 算子。

## 多头子空间并行与现代解码器块演进

若单层仅配备一组全宽度的查询、键、值投影，每个词元只能生成唯一的一组归一化注意力分布。然而自然语言与程序代码中的同一个词元往往同时承担多重上下文关联，例如在句子“那台新服务器因固件冲突而重启了”里，“重启了”既要在句法上对齐主语“服务器”，又要在因果语义上绑定“冲突”，单一概率分布被迫在多路异构关系之间折中平均，削弱了细粒度特征提取能力。

多头注意力（multi-head attention，简称 MHA）通过子空间切分解决了单分布表达瓶颈。设总隐藏宽度 $d_{\text{model}}$ 可被并行头数 $h$ 整除，系统将特征空间均分为 $h$ 个宽度为 $d_k = d_v = d_{\text{model}} / h$ 的独立投影子空间。第 $r \in \{1, \dots, h\}$ 号注意力头拥有各自的投影矩阵 $W_Q^{(r)}, W_K^{(r)}, W_V^{(r)} \in \mathbb{R}^{d_{\text{model}} \times d_k}$，并行算出单头上下文表征 $\text{head}_r \in \mathbb{R}^{T \times d_k}$ 后沿特征维拼接还原为 $T \times d_{\text{model}}$，再右乘融合矩阵 $W_O \in \mathbb{R}^{d_{\text{model}} \times d_{\text{model}}}$ 汇总跨子空间线索，定义为

$$\text{MHA}(X) = \text{Concat}(\text{head}_1, \text{head}_2, \dots, \text{head}_h) W_O, \qquad \text{head}_r = \text{Attention}\!\left(X W_Q^{(r)}, X W_K^{(r)}, X W_V^{(r)}\right)$$

工程实现时，深度学习框架将 $h$ 个头的窄矩阵横向拼成三张 $d_{\text{model}} \times d_{\text{model}}$ 方阵 $W_Q, W_K, W_V$，单次大矩阵乘即可产出全部头的查询、键、值，随后重塑张量步长并发执行点积。核算参数与算力账本可知，四张无偏置方阵 $W_Q, W_K, W_V, W_O$ 的总参数量精确为 $4 d_{\text{model}}^2$；四次线性投影共需 $8 T d_{\text{model}}^2$ 次浮点乘加运算，$h$ 个头各自的 $Q_r K_r^\top$ 与 $P_r V_r$ 合计消耗 $h \times 4 T^2 (d_{\text{model}} / h) = 4 T^2 d_{\text{model}}$ 次浮点乘加运算，总运算量与单头全维度注意力完全一致，却换来了在 $h$ 个互补子空间同步追踪句法、指代与短语搭配的自由度，其结构与账本如下图所示。

![多头注意力将隐藏空间切分为 $h$ 个并行低维子空间分别投影与聚合，总参数量精确为 $4 d_{\text{model}}^2$ 且浮点乘加算力与单头全维相等。](fig/mha_subspace.svg){width=88%}

仅靠多头自注意力堆叠仍不足以构建深度网络，因为固定住注意力权重后，值投影与输出投影本质上只是特征向量的线性组合。标准 Transformer 块（Transformer block）因此采用两类职责正交的子层交替串联：多头自注意力子层沿序列维 $T$ 跨位置路由与混合上下文信息，逐位置前馈网络子层则对每个位置的 $d_{\text{model}}$ 维向量独立施加非线性通道变换，承担事实知识存储与高阶特征重组。

在堆叠数十至上百层时，层归一化（layer normalization，简称 LayerNorm，见 6.1.2）相对于残差连接（residual connection）的摆放位置直接决定了深层梯度能否顺畅回传。原始论文采用后置归一化（Post-Norm），写作 $x_{l+1} = \text{LayerNorm}(x_l + F_l(x_l))$，归一化算子直接串联在残差主干上，反向传播从顶层第 $L$ 层传向底层第 $l$ 层时，每经过一层都要乘上一次归一化缩放雅可比因子，导致底层梯度随深度指数衰减，训练初期稍有不慎便会发散。自 GPT-2 起，GPT-3、Llama、Qwen 与 DeepSeek 等现代大模型全面转向将归一化移入残差旁路入口的前置归一化（Pre-Norm），仅在全部 $L$ 层末尾补加一次顶层归一化，单层递推关系为

$$h_l = x_l + \text{MHA}\!\left(\text{Norm}(x_l)\right), \qquad x_{l+1} = h_l + \text{FFN}\!\left(\text{Norm}(h_l)\right)$$

将递推式从第 $l$ 层累加展开至第 $L$ 层可得 $x_L = x_l + \sum_{k=l}^{L-1} G_k(x_k)$（$G_k$ 表示第 $k$ 层两条旁路的合成映射），求顶层状态对底层状态 $x_l$ 的雅可比偏导数立即导出

$$\frac{\partial x_L}{\partial x_l} = I + \sum_{k=l}^{L-1} \frac{\partial G_k(x_k)}{\partial x_l}$$

式中的单位矩阵 $I$ 构筑了一条从顶层损失函数无损直通任意底层的恒等梯度主干，即便模型加深至 80 层乃至 120 层，梯度信号依然能稳定直达首层，显著改善了混合精度大规模预训练的收敛鲁棒性。

在此基础上，现代解码器块还对归一化算子与前馈子层完成了两项标准化革新[^621-rmsnorm-swiglu]。第一项革新是用均方根层归一化（root mean square layer normalization，简称 RMSNorm）替代传统 LayerNorm。Biao Zhang 与 Rico Sennrich 证明传统 LayerNorm 中的减均值中心化对深层表征精度几乎没有增益，却多消耗一次跨通道归约同步；RMSNorm 省去均值计算与偏置向量，仅按分量均方根缩放并逐元素乘以可学习增益向量 $\gamma \in \mathbb{R}^{d_{\text{model}}}$，核函数执行速度提升约 10% 至 30%，定义为

$$\text{RMSNorm}(x) = \frac{x}{\sqrt{\frac{1}{d_{\text{model}}} \sum_{c=1}^{d_{\text{model}}} x_c^2 + \varepsilon}} \odot \gamma$$

其中 $\varepsilon$（常取 $10^{-6}$）为防除零常数，$\odot$ 表示按对应位置逐元素相乘的哈达玛乘积（Hadamard product）。第二项革新是用门控线性单元变体（Swish-gated linear unit，简称 SwiGLU）替代原始双矩阵单路 ReLU 前馈层 $\max(0, x W_1 + b_1) W_2 + b_2$。SwiGLU 去掉全部线性偏置，设置门控投影 $W_{\text{gate}} \in \mathbb{R}^{d_{\text{model}} \times d_{\text{ff}}}$、上投影 $W_{\text{up}} \in \mathbb{R}^{d_{\text{model}} \times d_{\text{ff}}}$ 与下投影 $W_{\text{down}} \in \mathbb{R}^{d_{\text{ff}} \times d_{\text{model}}}$ 三张权重矩阵，门控支路经平滑激活函数 $\text{SiLU}(z) = z / (1 + e^{-z})$ 变换后作为连续软门控与上投影支路逐元素相乘，再投影回原维度：

$$\text{FFN}_{\text{SwiGLU}}(x) = \left(\text{SiLU}(x W_{\text{gate}}) \odot (x W_{\text{up}})\right) W_{\text{down}}$$

为了在引入第三张矩阵后维持单层参数量与计算量不变，工程上将原始双矩阵 $d_{\text{ff}} = 4 d_{\text{model}}$ 的中间扩展宽度缩减至三分之二，取 $d_{\text{ff}} = \frac{8}{3} d_{\text{model}}$（实际实现常向上对齐至 256 的整数倍以适配硬件张量核），三张前馈矩阵的总参数量便精确保持为 $3 \times d_{\text{model}} \times \frac{8}{3} d_{\text{model}} = 8 d_{\text{model}}^2$。加上注意力子层的 $4 d_{\text{model}}^2$（两处 RMSNorm 仅占 $2 d_{\text{model}}$，在隐藏宽度数千时占比低于万分之五），单个标准稠密 Transformer 块的主体线性参数量便收敛为简洁的核算基准 $12 d_{\text{model}}^2$，其中注意力占三分之一，前馈层占三分之二，演进对比如下图所示。

![现代解码器块将均方根归一化移入残差支路入口以维持畅通恒等梯度主干，并配三矩阵门控前馈 SwiGLU 使单层线性参数汇聚为 $12 d_{\text{model}}^2$。](fig/modern_decoder_block.svg){width=90%}

[^621-rmsnorm-swiglu]: 均方根层归一化由 Biao Zhang 与 Rico Sennrich 于 2019 年在 NeurIPS 论文《Root Mean Square Layer Normalization》中提出；结合 SiLU 激活与门控线性单元的 SwiGLU 前馈层由 Noam Shazeer 于 2020 年在论文《GLU Variants Improve Transformer》中系统验证。

下面给出均方根层归一化与 SwiGLU 门控前馈子层的纯 Python 实现。

```python
def rmsnorm(vec, gamma, eps=1e-6):
    """均方根层归一化 RMSNorm，省去均值中心化，仅按均方根缩放并乘可学习增益。"""
    ms = sum(v * v for v in vec) / len(vec)
    inv_rms = 1.0 / math.sqrt(ms + eps)
    return [v * inv_rms * g for v, g in zip(vec, gamma)]


def swiglu_ffn(x_rows, W_gate, W_up, W_down):
    """门控前馈网络 SwiGLU，计算 (SiLU(X W_gate) * (X W_up)) W_down。"""
    gate_proj = linear_map(x_rows, W_gate)
    up_proj = linear_map(x_rows, W_up)
    hidden = []
    for g_row, u_row in zip(gate_proj, up_proj):
        silu_g = [g / (1.0 + math.exp(-g)) for g in g_row]
        hidden.append([a * b for a, b in zip(silu_g, u_row)])
    return linear_map(hidden, W_down)
```

## 编码器与解码器三类形态谱系

围绕基本 Transformer 块内的注意力掩码形态以及是否引入跨序列交叉注意力（cross-attention，即以目标序列状态为查询、源序列编码状态为键和值的注意力子层），预训练基础模型在演进中形成了仅编码器（Encoder-only）、编码器加解码器（Encoder-Decoder）与仅解码器（Decoder-only）三类宏观架构谱系，其注意力可见性矩阵对比如下图所示。

![仅编码器、编码器加解码器双塔与仅解码器三类形态通过不同的注意力可见性掩码矩阵区分双向表征提取、条件序列转换与自回归统一生成。](fig/arch_spectrum.svg){width=88%}

三类宏观架构在可见性掩码、监督效率、缓存机制与适用任务上的系统取舍汇总如下表。

| 对比维度 | 仅编码器（Encoder-only） | 编码器加解码器（Encoder-Decoder） | 仅解码器（Decoder-only） |
| --- | --- | --- | --- |
| 代表模型 | BERT、RoBERTa、DeBERTa | 原始 Transformer、T5、BART | GPT 系列、Llama、Qwen、DeepSeek |
| 注意力可见掩码 | 全连通双向可见矩阵，无因果屏蔽 | 编码端双向全可见，解码端下三角加交叉注意力 | 全程统一施加严格下三角因果掩码 |
| 预训练监督目标 | 随机遮盖约 15% 词元做掩码填空 | 片段损坏重建或源到目标序列条件翻译 | 全序列 100% 位置同步预测下一词元 |
| 参数与缓存分布 | 单一编码骨干，单次前向无自回归缓存 | 参数拆分至编码、解码双塔与交叉子层 | 全部参数汇聚单一骨干，前缀与续写共享缓存 |
| 典型优势场景 | 文本分类、序列标注、重排序与稠密向量检索 | 输入输出边界固定的机器翻译与模态转换 | 通用对话续写、代码推理与少样本上下文学习 |

仅编码器路线以双向编码器表征模型（bidirectional encoder representations from transformers，简称 BERT）为代表，彻底移除因果掩码使每个词元在每层都能同时汇聚左右双向上下文，在句子嵌入检索、命名实体识别与重排序任务上具备极高的参数效率。由于双向全连接允许未来词元特征经多层传递直接抵达当前位置，它无法直接做自回归下一词预测，预训练只能随机遮盖约 15% 的输入词元执行掩码语言建模（masked language modeling，简称 MLM）填空重建，每次前向计算仅有 15% 的位置产生损失梯度，且无法直接用于开放式长文本逐词生成。

编码器加解码器双塔路线延续了原始机器翻译架构与文本到文本迁移模型（text-to-text transfer transformer，简称 T5）的设计，由双向编码器先将源序列压缩为静态上下文记忆，再由解码器在因果自注意力与前馈层之间插入交叉注意力层按需读取源端表征。双塔分工契合输入与输出界限分明的跨语种翻译或语音转写任务，但在向千亿参数规模扩展时，总参数预算被迫分散在两套网络骨干与交叉投影层上，难以在单一自回归推理链路上集中全部模型容量。

仅解码器路线（如 GPT、Llama、Qwen 与 DeepSeek 系列）裁撤了独立编码器与交叉注意力层，将系统提示、少样本示范前缀与待生成回答拼接成同一条词元序列，全程统一采用下三角因果掩码。这一精简结构成为当代通用大模型主流底座源于三方面系统合力：第一，预训练阶段整条序列 100% 的词元位置同步充当下一词预测监督样本，算力转化为监督信号的效率远高于 15% 掩码填空；第二，全部参数集中于完全同构的解码器层堆叠，极其契合第 8 章的张量并行与流水线并行切分；第三，提示前缀理解与后续文本生成共享同一套键值状态空间，令零样本问答、多轮对话与少样本上下文学习（见 6.2.2）统一化归为条件概率续写。

## 旋转位置编码与长上下文波长缩放

纯粹的缩放点积自注意力算子内部不含任何与词元顺序下标相关的运算。设 $\Pi \in \{0, 1\}^{T \times T}$ 为任意打乱行顺序的置换矩阵（满足正交性 $\Pi \Pi^\top = I$），将输入序列行次序重排为 $\tilde{X} = \Pi X$ 时，线性投影后的查询、键、值同步变为 $\Pi Q, \Pi K, \Pi V$。在无掩码条件下代入注意力公式，利用 $(\Pi Q)(\Pi K)^\top = \Pi Q K^\top \Pi^\top$ 以及逐行归一化对行列同步置换的保持性质，立即得到

$$\text{Attention}(\Pi Q, \Pi K, \Pi V) = \Pi\,\text{Softmax}\!\left(\frac{Q K^\top}{\sqrt{d_k}}\right) \Pi^\top (\Pi V) = \Pi\,\text{Attention}(Q, K, V)$$

这一代数性质称为置换等变性（permutation equivariance）。若不显式注入位置信号，无掩码自注意力仅将输入视作无序词袋集合，调换“猫追狗”与“狗追猫”的词序，模型为同一个词算出的输出向量丝毫不变；即便加上下三角因果掩码借由可见前缀长度打破了全局对称，处于同一历史前缀内部的各个早期词元对当前查询位置而言依然不可区分先后。

早期架构多在底层词嵌入入口一次性相加绝对位置向量，例如原始 Transformer 的固定正弦余弦位置编码或早期 GPT 尺寸为 $L_{\max} \times d_{\text{model}}$ 的可学习位置表。这类输入端加性方案将位置向量与语义向量在首层直接混叠，经过数十层非线性投影后高层注意力点积难以维持清晰的相对距离几何，且可学习位置表受最大行数 $L_{\max}$ 硬性限制无法外推。另一类加性相对偏置方案（如 T5 分桶偏置与 ALiBi 线性距离惩罚）在每层归一化前向点积得分直接加上 $-\alpha_h |m - n|$，虽强化了邻近聚焦，但固定的单调线性衰减削弱了跨长距离精准召回远端指代的能力。

为以绝对位置逐词独立运算的高效形式，精确实现注意力点积仅取决于词元间相对距离的代数性质，Jianlin Su 等人提出了旋转位置编码（rotary position embedding，简称 RoPE），现已成为 Llama、Qwen、Mistral、Gemma 与 DeepSeek 等主流架构的标准组件[^621-rope-su]。RoPE 立足于二维欧氏平面（等价于一维复平面）上的正交旋转几何。先考察二维向量 $q = [q_0, q_1]^\top$ 与 $k = [k_0, k_1]^\top$，当词元位于绝对下标 $m$ 时，不叠加加性偏置，改为左乘旋转角为 $m\theta$ 的二维正交旋转矩阵

$$R(m\theta) = \begin{bmatrix} \cos(m\theta) & -\sin(m\theta) \\ \sin(m\theta) & \cos(m\theta) \end{bmatrix}$$

二维正交旋转群满足两条关键恒等式，其一是转置等于反向旋转 $R(m\theta)^\top = R(-m\theta)$ 且严格保持向量模长 $\|R(m\theta) q\|_2 = \|q\|_2$，其二是连续旋转等价于角度相加 $R(a)^\top R(b) = R(b - a)$。将位置 $m$ 旋转后的查询 $R(m\theta) q$ 与位置 $n$ 旋转后的键 $R(n\theta) k$ 做欧氏内积，立即得到

$$\langle R(m\theta) q,\, R(n\theta) k \rangle = q^\top R(m\theta)^\top R(n\theta) k = q^\top R\!\left((n - m)\theta\right) k = \langle R\!\left((m - n)\theta\right) q,\, k \rangle$$

上式表明，前向计算时只需按各词元自身绝对下标 $m$ 独立旋转 $q_m$、按绝对下标 $n$ 独立旋转 $k_n$（历史键向量一旦旋转写入缓存便永不需随新词生成而重算），两者相遇求内积时却自动消去绝对位置起点，严格退化为仅依赖相对距离 $m - n$ 的函数。

推广至偶数单头宽度 $d_k$，RoPE 将特征空间划分为 $d_k / 2$ 个正交二维子空间 $(2i, 2i+1)$（$i = 0, 1, \dots, d_k/2 - 1$），并为各子空间分配按几何级数递减的角频率 $\theta_i = B^{-2i / d_k}$，经典旋转基底取 $B = 10000$（长上下文模型常取 $500000$ 至 $1000000$）。全维度旋转矩阵 $R_m \in \mathbb{R}^{d_k \times d_k}$ 由 $d_k / 2$ 个二维旋转块沿主对角线拼成，算子实现只需对查询 $Q$ 与键 $K$ 的奇偶坐标配对执行四次逐元素乘加（值向量 $V$ 不做旋转）。当 $d_k / 2$ 个快慢不一的频率通道内积求和时，随距离 $|m - n|$ 增大，各频率余弦相位逐渐错开并产生振荡抵消，自然形成随距离平缓衰减的远程注意力偏置，其分块旋转机理如下图所示。

![旋转位置编码将特征切分为二维正交子空间并按几何频率施加复平面旋转，使查询与键的内积消去绝对起点而严格仅依赖相对距离 $m - n$。](fig/rope_rotation.svg){width=88%}

[^621-rope-su]: 旋转位置编码由 Jianlin Su、Yu Lu、Shengfeng Pan 等人于 2021 年在论文《RoFormer: Enhanced Transformer with Rotary Position Embedding》（发表于《Neurocomputing》2024 年）中提出；长上下文扩展技术分别来自 Shouyuan Chen 等人的线性位置内插（2023 年）、社区提出的 NTK-aware 频率缩放以及 Bowen Peng 等人于 2024 年在 ICLR 发表的《YaRN: Efficient Context Window Extension of Large Language Models》。

当推理序列长度从预训练窗口 $L_0$（如 4096 或 8192）扩展 $s$ 倍至 $L' = s L_0$（如 64K 或 128K）时，直接代入超过 $L_0$ 的位置下标会触发困惑度断崖上升。原因在于第 $i$ 号子空间的旋转波长为 $\lambda_i = 2\pi / \theta_i = 2\pi B^{2i / d_k}$：高频短波长维度（$\lambda_i \ll L_0$）在预训练期内已完整旋转多圈、遍历了 $[0, 2\pi)$ 全部相位；低频长波长维度（$\lambda_i \ge L_0$）在预训练期内仅扫过 $[0, L_0 \theta_i]$ 一段局部圆弧，直接外推会令低频子空间转入从未拟合过的陌生相位区间，导致多频段内积求和严重失衡。

早期的线性位置内插（position interpolation，简称 PI）将扩展区间位置下标统一缩小为 $m' = m / s$，把全部频段相位拉回已训练的 $[0, L_0]$ 安全区，经千余步微调即可收敛；但全频段均匀压缩使相邻词元的高频相位步长缩小为 $\theta_i / s$，大倍数扩展下相邻相位挤作一团，削弱了模型分辨局部字词次序的微观精度。为此，借鉴神经切线核（neural tangent kernel，简称 NTK）高频学习特性的 NTK-aware 缩放与分频扩展方法（yet another RoPE extension，简称 YaRN）改走分频波长调节路线：保持高频短波长维度的原始步长不变以守护局部语序分辨力，仅对低频长波长维度拉伸周期。NTK-aware 通过放大旋转基底 $B \to B'$ 一步达成从高频不缩放到最低频缩小 $s$ 倍的平滑过渡，令最低频下标 $i = d_k / 2 - 1$ 满足 $(B')^{-(d_k - 2)/d_k} = \frac{1}{s} B^{-(d_k - 2)/d_k}$，解得新基底为

$$B' = B \cdot s^{\frac{d_k}{d_k - 2}}$$

YaRN 进一步按预训练窗口内旋转圈数 $r_i = L_0 / \lambda_i$ 划分为高频保持区、中频线性斜坡过渡区与低频完整内插区，并在注意力缩放得分上额外乘以随扩展倍数缓慢增长的温度修正因子 $\sqrt{1/\tau} \approx 0.1 \ln s + 1$，抵消候选键数量翻倍后归一化分母膨胀引发的注意力熵增发散，三种外推机制的对比如图所示。

![突破预训练窗口 $L_0$ 时，NTK 与 YaRN 分频波长缩放保持高频短波长原步长并拉伸低频长波长，兼顾超长跨度稳定性与邻近语序分辨精度。](fig/rope_extrapolation.svg){width=88%}

下面给出二维配对旋转位置编码与 NTK-aware 基底换算的可运行实现。

```python
def apply_rope(vec, pos, base=10000.0, pos_scale=1.0):
    """对偶数维向量施加二维复平面旋转位置编码 RoPE，支持线性位置内插缩放因子 pos_scale。"""
    dim = len(vec)
    eff_pos = pos / pos_scale
    out = [0.0] * dim
    for i in range(dim // 2):
        theta = base ** (-2.0 * i / dim)
        angle = eff_pos * theta
        cos_a, sin_a = math.cos(angle), math.sin(angle)
        x0, x1 = vec[2 * i], vec[2 * i + 1]
        out[2 * i] = x0 * cos_a - x1 * sin_a
        out[2 * i + 1] = x0 * sin_a + x1 * cos_a
    return out


def ntk_scaled_base(base, dim, scale_factor):
    """计算 NTK-aware 动态基底放大后的新旋转基底，保留高频邻近分辨力并拉伸低频波长。"""
    return base * (scale_factor ** (dim / (dim - 2.0)))
```

对任意八维查询向量与键向量分别在绝对位置 $m = 137$ 与 $n = 59$ 调用 `apply_rope` 后求内积，再同仅将查询向量旋转相对位移 $m - n = 78$ 后与原键向量所求内积相比，两者数值偏差低于 $10^{-12}$，旋转前后向量欧氏模长平方偏差同样低于 $10^{-12}$，精确印证了正交相对距离内积不变性。

## 子词字节对编码与自回归采样解码

在连续张量形态的解码器骨干首尾两端，大语言模型还需通过分词器（tokenizer）将自然语言与源代码文本无损映射为离散整数序列，并在输出端依据预测分布自回归采样生成文本，首尾完整闭环如下图所示。

![字节级 BPE 从 256 个基础字节迭代合并高频相邻符号对构建词表，并与词嵌入、输出投影及温度配合核采样的自回归解码构成首尾闭环。](fig/bpe_sampling.svg){width=88%}

分词粒度面临词表膨胀与序列拉长的双向制约：若按空格或词典整词切分，多语种派生词与代码标识符会使词表容量 $|V|$ 突破数百万，且推理期一遇生僻词只能坍缩为未知标记 `<unk>` 造成信息丢失；若直接把单个 UTF-8 字节作为词元，虽仅需 256 个基础符号且彻底消除未知词元，但同一文本切出的序列长度 $T$ 会拉长 3 至 5 倍，令自注意力 $O(T^2)$ 算力与缓存开销成倍恶化。现代大模型因此普遍采用字节级字节对编码（byte-level byte-pair encoding，简称字节级 BPE）等子词分词算法[^621-bpe-nucleus]。字节级 BPE 以全部 256 个 UTF-8 单字节为初始词表，在预切分语料块上循环执行频次统计与贪心合并：每轮找出共现频次最高的相邻符号对 $(a, b)$ 合并注册为新子词 $ab$，迭代数万至十余万轮直至抵达目标词表规模 $|V|$（主流模型常取 32000 至 152000）。高频常见词在早期即合并为独立整词词元，罕见词与新造变量名则自动拆解为词根、词缀或单字节组合。扩大词表规模可显著提升中文、多语种与代码文本的压缩率以缩短序列长度 $T$，代价是输入嵌入表 $E_{\text{in}} \in \mathbb{R}^{|V| \times d_{\text{model}}}$ 与顶层输出投影矩阵 $W_{\text{head}} \in \mathbb{R}^{d_{\text{model}} \times |V|}$ 需占用 $2 |V| d_{\text{model}}$ 的参数与访存带宽（小规模模型常令两者共享同一张权重矩阵以省去一半首尾参数，百亿以上大模型则多采用独立权重以解耦输入表征与输出分类空间）。BPE 词表迭代合并的纯 Python 实现如下。

[^621-bpe-nucleus]: 字节对编码由 Philip Gage 于 1994 年提出，Rico Sennrich 等人于 2016 年在 ACL 论文《Neural Machine Translation of Rare Words with Subword Units》中引入子词分词，Alec Radford 等人在 GPT-2（2019 年）中确立了零未知符字节级 BPE；核采样解码由 Ari Holtzman 等人于 2020 年在 ICLR 论文《The Curious Case of Neural Text Degeneration》中提出。

```python
def train_bpe(word_freqs, num_merges):
    """在词频字典上执行 num_merges 轮字节对编码 BPE 训练，返回按顺序记录的合并规则列表。"""
    splits = {w: list(w) + ["</w>"] for w in word_freqs}
    merges = []
    for _ in range(num_merges):
        pair_counts = {}
        for w, freq in word_freqs.items():
            syms = splits[w]
            for i in range(len(syms) - 1):
                pair = (syms[i], syms[i + 1])
                pair_counts[pair] = pair_counts.get(pair, 0) + freq
        if not pair_counts:
            break
        best = max(pair_counts.items(), key=lambda kv: (kv[1], kv[0]))[0]
        merges.append(best)
        for w in splits:
            syms, new_syms, i = splits[w], [], 0
            while i < len(syms):
                if i < len(syms) - 1 and (syms[i], syms[i + 1]) == best:
                    new_syms.append(best[0] + best[1])
                    i += 2
                else:
                    new_syms.append(syms[i])
                    i += 1
            splits[w] = new_syms
    return merges
```

文本映射为词元序列 $(x_1, x_2, \dots, x_T)$ 后，自回归语言建模依据概率链式法则将整句联合概率精确分解为逐步条件概率的乘积 $P_\theta(x_1, \dots, x_T) = \prod_{t=1}^{T} P_\theta(x_t \mid x_1, \dots, x_{t-1})$。第 $t-1$ 步顶层归一化隐状态 $h_{t-1}^{(L)}$ 右乘输出头矩阵 $W_{\text{head}}$ 得到全词表未归一化对数几率（logits）$z_{t-1} \in \mathbb{R}^{|V|}$，经归一化输出下一词条件分布。预训练通过极大似然估计最小化真实下一词元的平均负对数似然交叉熵损失 $\mathcal{L}_{\text{CE}}(\theta)$，评测时则常取其自然指数作为困惑度（perplexity，简称 PPL）：

$$\mathcal{L}_{\text{CE}}(\theta) = -\frac{1}{T} \sum_{t=1}^{T} \ln P_\theta(x_t \mid x_1, \dots, x_{t-1}), \qquad \text{PPL} = \exp\!\left(\mathcal{L}_{\text{CE}}(\theta)\right)$$

困惑度刻画了模型每步预测下一词元时的几何平均不确定分支数，若每步在 $k$ 个等概率候选间摇摆，困惑度即等于 $k$，预测越笃定准确，困惑度越逼近下界 1（因不同分词器切出的序列总长 $T$ 不同，原始词元级困惑度仅在同词表模型间具备直接可比性）。

推理生成阶段每步算出末位对数几率 $z \in \mathbb{R}^{|V|}$ 后，确定性的贪心解码固定选取最大分量 $\arg\max_v z_v$，束搜索保留累计对数概率最高的 $B$ 条路径，适合算术与封闭式问答，但在开放文本续写中易陷入机械复读循环；反之若直接在全词表上按原始概率无截断抽样，数万个单点概率极低但累计概率可观的长尾无关词元又会偶发命中，打断推理逻辑。现代推理引擎普遍串联温度缩放（temperature scaling）、Top-$k$ 过滤与核采样（nucleus sampling，又称 Top-$p$ 采样）：先除以温度系数 $\tau > 0$ 将对数几率重塑为 $z_v / \tau$（$\tau < 1$ 锐化分布峰值提升代码与推理确定性，$\tau > 1$ 平坦化分布增强创作多样性），再将归一化概率按降序排列，可选截取前 $k$ 项后从头累加，一旦累积概率首次达到阈值 $p \in (0, 1]$（如 $p = 0.9$）便立即截断，将核心集合外的长尾词元清零并重归一化抽样。语法或固定搭配明确时首位概率已越过 $p$，候选池自动收缩至单词严防失误；开放构思处分布平缓，候选池则自动拓宽吸纳十余个合理词元。串联温度缩放与核采样的实现如下所示。

```python
def sample_top_p(logits, temperature=1.0, top_k=0, top_p=1.0, u=0.5):
    """依次执行温度缩放、Top-k 与 Top-p 核截断重归一化，并用均匀随机数 u 抽取词元下标。"""
    if temperature <= 0.0:
        best_idx = max(range(len(logits)), key=lambda idx: logits[idx])
        return best_idx, {best_idx: 1.0}
    scaled = [z / temperature for z in logits]
    m = max(scaled)
    exps = [math.exp(z - m) for z in scaled]
    total = sum(exps)
    ranked = sorted(enumerate(e / total for e in exps), key=lambda kv: -kv[1])
    if top_k > 0:
        ranked = ranked[:top_k]
    kept, cum = [], 0.0
    for idx, prob in ranked:
        kept.append((idx, prob))
        cum += prob
        if cum >= top_p:
            break
    renorm_sum = sum(p for _, p in kept)
    dist = {idx: p / renorm_sum for idx, p in kept}
    acc = 0.0
    for idx, _ in kept:
        acc += dist[idx]
        if u <= acc:
            return idx, dist
    return kept[-1][0], dist
```

纵观整条自回归生成链路，由于下三角因果掩码与逐位置独立旋转的 RoPE 共同保证了历史位置 $1 \dots t$ 在各层的键向量与值向量绝不会随未来新词元的追加而改变，推理服务在逐词解码时无需重复计算历史前缀，只需将已算出的各层历史键值张量驻留在显存中构成键值缓存（key-value cache，简称 KV 缓存），每步仅对最新生成的单个词元执行向量与矩阵相乘即可完成增量解码。这一稠密 $12 d_{\text{model}}^2$ 单层骨架与因果键值缓存机制，一方面直接引出了 6.2.2 探讨参数规模、训练词元量与算力预算协同演进的预训练缩放定律，另一方面也将长序列高并发下的键值缓存容量瓶颈交棒给 6.2.3 的分组查询与潜在注意力压缩以及 8.2 的分页显存管理推理系统。

## 参考来源

| 来源文献与课程讲义 | 核心技术贡献与对应内容 |
| --- | --- |
| Ashish Vaswani et al., "Attention Is All You Need", NeurIPS 2017 | 提出缩放点积注意力、多头子空间并行投影、逐位置前馈网络与原始编码器加解码器架构 |
| Biao Zhang & Rico Sennrich, "Root Mean Square Layer Normalization", NeurIPS 2019; Noam Shazeer, "GLU Variants Improve Transformer", arXiv:2002.05202, 2020 | 提出省去均值中心化的均方根层归一化 RMSNorm 与三矩阵门控线性前馈层 SwiGLU |
| Jianlin Su et al., "RoFormer: Enhanced Transformer with Rotary Position Embedding", Neurocomputing 2024 (arXiv:2104.09864, 2021) | 推导二维复平面正交旋转位置编码 RoPE、相对距离内积不变性与多频振荡远程衰减特性 |
| Bowen Peng et al., "YaRN: Efficient Context Window Extension of Large Language Models", ICLR 2024 | 系统对比线性位置内插与 NTK-aware 基底放大，提出三段波长斜坡缩放与注意力温度修正 |
| Rico Sennrich et al., "Neural Machine Translation of Rare Words with Subword Units", ACL 2016; Ari Holtzman et al., "The Curious Case of Neural Text Degeneration", ICLR 2020 | 奠定神经语言模型 BPE 子词合并算法与开放式文本生成中的 Top-$p$ 核采样截断重归一化策略 |
| Stanford CS224N "Natural Language Processing with Deep Learning" & CS336 "Language Modeling from Scratch" 公开课程讲义 | 循环序列串行瓶颈对比、Pre-Norm 恒等梯度主干推导与现代仅解码器单层 $12 d_{\text{model}}^2$ 参数及算力核算 |
