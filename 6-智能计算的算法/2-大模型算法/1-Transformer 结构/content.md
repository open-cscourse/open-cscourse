# Transformer 结构

在 6.1.5 中，我们分析了循环神经网络（recurrent neural network，简称 RNN）、长短期记忆网络（long short-term memory，简称 LSTM）与门控循环单元（gated recurrent unit，简称 GRU）如何利用随时间步演化的隐状态处理变长序列。尽管门控机制缓解了梯度消失，循环架构依然受制于两项固有瓶颈。第一项瓶颈是时间维度的串行依赖，第 $t$ 步隐状态 $h_t$ 必须等待 $h_{t-1}$ 算完，长度为 $T$ 的序列在图形处理器（graphics processing unit，简称 GPU）加速器上仍须经历 $O(T)$ 次顺序步进，难以释放训练期大规模矩阵单元的并行吞吐。第二项瓶颈是长距离路径衰减，相距 $|i - j|$ 步的词元（token）只能通过固定维度的单一隐状态向量接力传递语义，反向传播需连乘 $|i - j|$ 步雅可比矩阵，跨越数百至数千词元的指代与句法线索极易在途中耗散。2017 年，Ashish Vaswani 等人提出的 Transformer 架构摒弃了循环递推与局部卷积，仅凭自注意力（self-attention）与位置前馈网络（position-wise feed-forward network，简称 FFN）便实现了任意两位置间的 $O(1)$ 步直连交互与训练期整句并行矩阵计算，奠定了当代大语言模型（large language model，简称 LLM）与多模态基础模型的统一算法骨架[^vaswani-2017]。

[^vaswani-2017]: Transformer 架构由 Ashish Vaswani、Noam Shazeer、Niki Parmar 等人于 2017 年在奠基论文《Attention Is All You Need》中提出，最初面向序列到序列机器翻译任务设计，随后迅速演进为自然语言处理、计算机视觉、代码生成与科学计算领域的通用骨干网络。

为避免跨层术语混淆，本小节在行文中约定，提及“词元”时指文本经分词器切分后输入模型的离散最小符号单元，提及“加速器”时指执行大规模稠密矩阵运算的 GPU 或专用人工智能加速芯片，提及“主机”时则专指负责调度与运行纯 Python 教学验证程序的中央处理器（central processing unit，简称 CPU）主机。本小节围绕“打破串行—组装骨干—注入顺序—衔接文本”的四步脉络推进，整体逻辑结构如下图所示。

![本小节的逻辑结构导图。从循环网络串行步进与长距离信息衰减的双重痛点出发，依次剖析缩放点积与多头自注意力、现代前置归一化残差块与三类宏观架构、旋转位置编码与长上下文扩展机制，以及子词分词、自回归语言建模目标与采样解码闭环。](fig/roadmap.svg){width=94%}

全节第一部分将从循环网络的线性步进瓶颈切入，推导查询、键、值投影与缩放点积自注意力，从概率统计角度证明高维点积为何必须除以 $\sqrt{d_k}$ 才能阻止 Softmax 滑入梯度饱和区，并阐明多头子空间投影与下三角因果掩码如何兼顾多维语义捕获与自回归训练无泄漏。

第二部分将深入单个 Transformer 层的内部组装与宏观架构演化，对比后置层归一化与前置均方根层归一化在超深层残差梯度传播上的差异，解析门控前馈层 SwiGLU 并核算单层 $12 d_{\text{model}}^2$ 参数账本，随后横向对比仅编码器、编码器—解码器与仅解码器三类架构的注意力可见性矩阵。

由于纯自注意力具备置换等变性而无法区分词元次序，第三部分将探讨位置编码演进与长上下文扩展原理，重点推导旋转位置编码如何利用二维复平面正交旋转使内积退化为相对距离的函数，并剖析突破预训练窗口时的线性位置内插与分频波长缩放机制。

第四部分将补齐模型首尾两端的离散文本接口、训练目标与生成策略，串联字节级字节对编码分词及词表规模权衡，给出自回归下一词元交叉熵损失与困惑度指标，并对比贪心搜索、束搜索以及串联温度缩放、Top-$k$ 与 Top-$p$ 核采样的解码流程。

读完本小节，读者应当能够推导缩放点积多头自注意力的矩阵表达，定量证明 $\sqrt{d_k}$ 温度缩放因子抑制 Softmax 梯度饱和的方差机理并实现因果掩码；能够写出结合均方根归一化与 SwiGLU 门控前馈的现代 Pre-Norm 解码器层前向过程、核算单层参数账本并辨析三类宏观架构的可见性掩码；能够证明旋转位置编码的相对距离内积不变性并解释分频波长外推相对线性内插的优势；能够阐述字节对编码分词流程、自回归交叉熵与困惑度的数学关系以及温度配合核采样的截断重归一化机制（正文末尾附有简明参考解答，供学完对照自检）。

## 从循环网络串行瓶颈到缩放点积自注意力

在 6.1.5 讨论的循环序列模型中，设输入词元序列经过词嵌入查表后排成矩阵 $X = [x_1, x_2, \dots, x_T]^\top \in \mathbb{R}^{T \times d_{\text{model}}}$，其中 $T$ 为序列词元长度，$d_{\text{model}}$ 为模型隐藏层宽度。循环层通过递推公式 $h_t = f(h_{t-1}, x_t)$ 逐步更新状态，这意味着任意两个时间步 $i$ 与 $j$ 之间的最短计算路径长度随距离线性增长为 $O(|i - j|)$，且序列维度上的顺序依赖步数恒为 $O(T)$。要想在训练阶段把整段长度为 $T$ 的句子一次性喂入加速器并化作高吞吐的矩阵乘法，同时让序列内相隔任意远的两个词元一步直接交换信息，就必须用一种全局全连接式的动态加权聚合机制替代逐步递推。

自注意力机制借鉴了信息检索与关联存储器中的内容寻址思想。对于序列中的每一个位置 $i$，模型通过三组独立的可学习线性投影矩阵 $W_Q \in \mathbb{R}^{d_{\text{model}} \times d_k}$、$W_K \in \mathbb{R}^{d_{\text{model}} \times d_k}$ 与 $W_V \in \mathbb{R}^{d_{\text{model}} \times d_v}$，将整句输入矩阵 $X$ 同步映射为三组角色分明的表示矩阵，分别是用于主动发起检索诉求的查询矩阵（query）$Q = X W_Q \in \mathbb{R}^{T \times d_k}$、用于供其他位置匹配比对的键矩阵（key）$K = X W_K \in \mathbb{R}^{T \times d_k}$，以及承载实际待提取语义特征的值矩阵（value）$V = X W_V \in \mathbb{R}^{T \times d_v}$。在计算第 $i$ 个词元的上下文融合输出时，模型拿第 $i$ 行的查询向量 $q_i \in \mathbb{R}^{d_k}$ 与序列中所有位置 $j \in \{1, \dots, T\}$ 的键向量 $k_j \in \mathbb{R}^{d_k}$ 逐一做向量内积以衡量语义相关性，经缩放与指数归一化转化为非负且和为 $1$ 的注意力权重分布后，对全体值向量 $v_j \in \mathbb{R}^{d_v}$ 求加权平均。写成紧凑的整句矩阵运算形式，缩放点积注意力（scaled dot-product attention）定义为

$$\text{Attention}(Q, K, V) = \text{Softmax}\!\left(\frac{Q K^\top}{\sqrt{d_k}}\right) V$$

上式中的算子 $\text{Softmax}(\cdot)$ 沿矩阵 $Q K^\top / \sqrt{d_k} \in \mathbb{R}^{T \times T}$ 的每一行独立执行指数归一化。在这一机制下，无论两个词元在原文中紧挨在一起还是横跨数千词元，它们之间的信息交互路径长度都缩短为常数级 $O(1)$，而且整句所有位置之间的两两相关性只需一次通用矩阵乘法（general matrix multiplication，简称 GEMM）$Q K^\top$ 与一次加权聚合矩阵乘法 $P V$ 即可全部算完，极其契合现代加速器的高并发张量计算阵列。

初学者常追问上式分母中的常数缩放因子 $\sqrt{d_k}$ 究竟起何作用。表面上看除以正常数仅调节输入幅度，但在高维空间中若省略 $\sqrt{d_k}$，深层注意力网络的梯度下降会迅速停滞。假设在初始化或归一化稳态下，查询向量 $q \in \mathbb{R}^{d_k}$ 与键向量 $k \in \mathbb{R}^{d_k}$ 的各分量相互独立，且满足零均值 $\mathbb{E}[q_c] = \mathbb{E}[k_c] = 0$ 与单位方差 $\text{Var}(q_c) = \text{Var}(k_c) = 1$（$c = 1, \dots, d_k$）。单个乘积项 $q_c k_c$ 的期望为 $\mathbb{E}[q_c k_c] = \mathbb{E}[q_c]\mathbb{E}[k_c] = 0$，方差为

$$\text{Var}(q_c k_c) = \mathbb{E}[q_c^2 k_c^2] - (\mathbb{E}[q_c k_c])^2 = \mathbb{E}[q_c^2]\mathbb{E}[k_c^2] - 0 = 1 \times 1 = 1$$

将 $d_k$ 个相互独立的分量乘积相加构成未缩放的原始点积得分 $u = q^\top k = \sum_{c=1}^{d_k} q_c k_c$，根据独立随机变量之和的期望与方差可加性，原始点积的均值与方差分别为

$$\mathbb{E}[u] = \sum_{c=1}^{d_k} \mathbb{E}[q_c k_c] = 0, \qquad \text{Var}(u) = \sum_{c=1}^{d_k} \text{Var}(q_c k_c) = d_k$$

可见未缩放内积的标准差 $\sqrt{d_k}$ 随维数 $d_k$ 持续膨胀。在大模型典型配置（$d_k = 64$ 或 $128$）下，未缩放点积标准差达 $8$ 至 $11.3$，同行最大得分与次大得分常拉开 $15$ 至 $25$ 以上的落差。经指数放大送入行 Softmax $p_m = \exp(s_m) / \sum_{r=1}^T \exp(s_r)$ 后，最大分量概率 $p_{m^*}$ 逼近 $1$，其余概率坍缩至 $0$，退化为近乎独热（one-hot）分布。审视 Softmax 概率 $p_m$ 对得分 $s_n$ 的雅可比偏导数

$$\frac{\partial p_m}{\partial s_n} = p_m (\delta_{mn} - p_n)$$

其中当 $m = n$ 时克罗内克符号 $\delta_{mn} = 1$，当 $m \neq n$ 时 $\delta_{mn} = 0$。一旦分布退化为 $p_{m^*} \approx 1$ 且其余 $p_n \approx 0$，无论是主对角项 $p_{m^*}(1 - p_{m^*})$、次对角项 $p_n(1 - p_n)$ 还是全部非对角交叉项 $-p_m p_n$，其数值都会同时趋近于零！这意味着反向传播经过 Softmax 时梯度几乎被彻底截断，查询投影矩阵 $W_Q$ 与键投影矩阵 $W_K$ 无法获得有效的更新信号。而在内积之后显式乘以缩放系数 $1 / \sqrt{d_k}$，令缩放后得分 $s = u / \sqrt{d_k}$，其方差便精确恢复为 $\text{Var}(s) = \text{Var}(u) / d_k = d_k / d_k = 1$，使无论多宽的特征维度都能让 Softmax 始终工作在梯度充沛的温和线性敏感区内。

## 多头子空间并行与因果下三角掩码

即便引入了 $\sqrt{d_k}$ 缩放，如果整层只使用单一组全维度的查询、键、值投影（即单头自注意力），每个词元在单层内只能生成唯一的一组归一化概率权重。然而在自然语言句子中，同一个词往往同时承载多种上下文关联诉求。例如在句子“那台新服务器因固件冲突而重启了”中，“重启了”既要在句法上对齐主语“服务器”，又要在语义上绑定原因“冲突”。若仅靠单一注意力分布折中表达，多路异构关联就会在单次加权求和中相互稀释。

为了在不显著增加计算开销的前提下突破单分布瓶颈，Transformer 引入了多头注意力（multi-head attention，简称 MHA）机制。设模型总隐藏维度为 $d_{\text{model}}$，选定并行注意力头数为 $h$（满足 $d_{\text{model}}$ 可被 $h$ 整除），系统将特征空间均匀切分为 $h$ 个维度均为 $d_k = d_v = d_{\text{model}} / h$ 的低维投影子空间。第 $r \in \{1, \dots, h\}$ 号注意力头拥有专属投影矩阵 $W_Q^{(r)}, W_K^{(r)}, W_V^{(r)} \in \mathbb{R}^{d_{\text{model}} \times d_k}$，独立算出单头输出 $\text{head}_r \in \mathbb{R}^{T \times d_k}$ 后，将 $h$ 个头沿特征维拼接还原为 $T \times d_{\text{model}}$，最后右乘输出融合矩阵 $W_O \in \mathbb{R}^{d_{\text{model}} \times d_{\text{model}}}$ 交叉混合各子空间线索，完整定义为

$$\text{MHA}(X) = \text{Concat}(\text{head}_1, \text{head}_2, \dots, \text{head}_h) W_O, \qquad \text{head}_r = \text{Attention}\!\left(X W_Q^{(r)}, X W_K^{(r)}, X W_V^{(r)}\right)$$

在工程实现中，框架会将 $h$ 个头的瘦长投影矩阵横向拼合为三张形状均为 $d_{\text{model}} \times d_{\text{model}}$ 的完整权重矩阵 $W_Q, W_K, W_V$，通过单次大矩阵乘法算出全部头的查询、键、值后再按张量步长重塑（reshape）为四维张量并发计算。统计浮点运算量可以发现，由于每个头的维度缩小为 $d_{\text{model}} / h$，$h$ 个头合计的投影与点积乘加运算量同维度为 $d_{\text{model}}$ 的单头注意力完全相等，却赋予了模型在 $h$ 个正交或互补表征子空间中同步追踪句法依存、指代消解与局部短语搭配的结构自由度。

当我们将多头自注意力用于按从左到右顺序逐词生成的自回归语言模型时，还会遇到一个训练并行化与因果律之间的矛盾。在训练阶段，我们希望一次性输入整段真实文本 $x_1, x_2, \dots, x_T$，同时预测每一个位置 $i$ 的下一个词元 $x_{i+1}$；但如果使用无约束的全矩阵点积 $Q K^\top$，第 $i$ 行的查询向量 $q_i$ 就会与第 $j > i$ 列的未来键向量 $k_j$ 产生非零相关性并直接读取未来值向量 $v_j$，导致模型发生“偷看标准答案”的信息泄漏，到了推理阶段面对真正未知的未来文本时便彻底失效。解决办法是在执行 Softmax 之前，向缩放得分矩阵加上一张尺寸为 $T \times T$ 的下三角因果掩码矩阵（causal mask）$M$，其元素在满足 $j \le i$ 的对角线及左下方区域取 $0$，在满足 $j > i$ 的严格上三角区域取负无穷大 $-\infty$。加上掩码后，所有未来位置的得分变为 $-\infty$，经指数函数 $\exp(-\infty) = 0$ 变换后其注意力权重严格归零，而历史前缀位置 $1 \dots i$ 的得分则在行内正常完成归一化。

为了直观检验缩放点积注意力、因果下三角掩码以及高维未缩放点积引发的梯度坍缩效应，下面给出采用纯 Python 标准库编写的教学示意实现（完整代码与六项定量断言测试见配套仓库本小节目录下的 `code/transformer_core.py` 与 `code/test.py`）。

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

在上方示意代码中，为保证任意大得分输入下的浮点数安全，每行 Softmax 都先减去了该行最大值 `row_max` 再求指数，并将 `-float("inf")` 掩码项直接映射为 `0.0` 以规避无穷大相减产生非数（NaN）。在配套测试 `code/test.py` 中，我们将第 $3$ 号未来词元的输入向量剧烈篡改为极端大数，开启 `causal=True` 时前三个位置的多头输出误差严格为 `0.0`，验证了未来信息的零泄漏；而在 $d_k = 256$ 的随机正交分布测试中，关闭 `scale=False` 会使最大概率饱和至 `0.99999` 以上、主通道梯度系数 $p_{\max}(1 - p_{\max})$ 暴跌至 $6.14 \times 10^{-6}$，开启 `scale=True` 后该梯度系数立即恢复至健康的 `0.205`，相差超过三万倍。需要说明的是，上方代码按行显式构造了长度为 `seq_k` 的中间分数列表以便清晰展示数学定义；在真实超长序列大模型训练中，显式在片外高带宽显存（high bandwidth memory，简称 HBM）上读写尺寸为 $T \times T$ 的注意力矩阵会遭遇严重的显存容量与带宽瓶颈，6.2.3 将从算法结构层面分析注意力复杂度与键值头共享优化，而 7.4.6 则将专门讲解在不落盘 $T \times T$ 矩阵的前提下利用片上高速缓存分块融合完成精确注意力计算的 FlashAttention 核函数。

## 标准 Transformer 块演进与单层参数账本

单靠多头自注意力子层还不足以构成深度表征网络，原因在于剔除 Softmax 权重计算之后，值向量的投影与多头输出融合本质上仍是针对特征向量的线性组合。为了让网络获得逐位置的强大非线性特征变换与知识存储容量，标准 Transformer 将每一个基本网络层（称为 Transformer 块，Transformer block）设计为两类职责正交的子层交替串联，第一子层是多头自注意力，专门负责在序列长度维度 $T$ 上跨词元路由和汇聚上下文信息（token mixing）；第二子层是逐位置前馈网络（FFN），它对序列中每一个位置 $t \in \{1, \dots, T\}$ 的 $d_{\text{model}}$ 维隐向量独立施加完全相同的多层非线性映射（channel mixing），两个位置之间在前馈子层内部没有任何数据耦合。缩放点积多头自注意力的数据流与现代大模型标准 Transformer 块的层内拓扑结构如下图所示。

![缩放点积多头自注意力内部数据流与现代 Pre-Norm 加 SwiGLU 解码器层拓扑及单层参数账本。（a）展示查询、键、值投影经温度缩放、因果掩码与行归一化后加权聚合多头特征的过程；（b）展示前置均方根归一化护航畅通残差恒等主干的结构及 $12 d_{\text{model}}^2$ 参数构成。](fig/mha_prenorm_block.svg){width=94%}

在堆叠数十至上百个 Transformer 块时，层归一化（layer normalization，简称 LayerNorm，见 6.1.2）与残差连接（residual connection）的相对位置直接决定训练能否收敛。原始 Transformer 采用后置归一化（Post-Norm），写作 $x_{l+1} = \text{LayerNorm}(x_l + F_l(x_l))$。当层数加深时，每层的归一化算子都横亘在残差主干上，反向传播从顶层第 $L$ 层回传至第 $l$ 层时，主干分支每过一层都要乘一次归一化缩放雅可比因子，导致底层梯度呈指数衰减，若缺乏漫长精细的学习率预热（learning rate warmup）极易发散。

为打通深层梯度通道，自 GPT-2 以来的现代大模型（包括 GPT-3、PaLM、Llama、Qwen 与 DeepSeek 系列）全面转向前置归一化（Pre-Norm），仅在全部 $L$ 层出口补加一层最终归一化。Pre-Norm 将归一化移入残差旁路入口，递推式为

$$h_l = x_l + \text{MHA}\!\left(\text{Norm}(x_l)\right), \qquad x_{l+1} = h_l + \text{FFN}\!\left(\text{Norm}(h_l)\right)$$

对上式从第 $l$ 层一路展开至顶层第 $L$ 层可得 $x_L = x_l + \sum_{k=l}^{L-1} G_k(x_k)$（其中 $G_k$ 代表第 $k$ 层两个残差支路的合成变换），对其求关于底层状态 $x_l$ 的雅可比偏导数立即得到

$$\frac{\partial x_L}{\partial x_l} = I + \sum_{k=l}^{L-1} \frac{\partial G_k(x_k)}{\partial x_l}$$

式中的单位矩阵 $I$ 清晰表明，Pre-Norm 构造了一条从顶层损失函数无损直达任意底层残差节点的恒等梯度主干（identity highway），无论网络堆叠至 80 层还是 120 层，顶层梯度信号都能畅通无阻地直传到底层，大幅提升了大规模混合精度预训练的数值稳定性。与此同时，Biao Zhang 与 Rico Sennrich 研究指出传统 LayerNorm 中的减均值中心化操作对改善深层表征贡献甚微，反而增加了片上归约同步开销，由此提出的均方根层归一化（root mean square layer normalization，简称 RMSNorm）省去了均值计算与偏置参数，仅用向量分量的均方根做尺度缩放并乘以逐维可学习增益向量 $\gamma \in \mathbb{R}^{d_{\text{model}}}$，在保持同等收敛质量的同时将归一化核函数提速约 10% 至 30%[^rmsnorm-swiglu]，计算公式为

$$\text{RMSNorm}(x) = \frac{x}{\sqrt{\frac{1}{d_{\text{model}}} \sum_{c=1}^{d_{\text{model}}} x_c^2 + \varepsilon}} \odot \gamma$$

其中 $\varepsilon$（常取 $10^{-6}$ 或 $10^{-5}$）为防止除零的微小正数，$\odot$ 表示按元素哈达玛乘积（Hadamard product）。

[^rmsnorm-swiglu]: 均方根层归一化由 Biao Zhang 与 Rico Sennrich 于 2019 年在论文《Root Mean Square Layer Normalization》中提出；结合 Swish/SiLU 激活与门控线性单元的 SwiGLU 前馈结构则由 Noam Shazeer 于 2020 年在论文《GLU Variants Improve Transformer》中系统验证，两者与 Pre-Norm 及旋转位置编码共同构成了当今开源与闭源大模型的标准层内配方。

在前馈网络子层一侧，现代大模型同样完成了从双矩阵单路激活向三矩阵门控激活的演进。原始 Transformer 使用两层无门控全连接网络 $\text{FFN}_{\text{ReLU}}(x) = \max(0, x W_1 + b_1) W_2 + b_2$，其中中间扩展维数通常设为 $d_{\text{ff}} = 4 d_{\text{model}}$。现代主流大模型则普遍去掉全部线性层偏置项，改用门控线性单元变体 SwiGLU（Swish-gated linear unit）。SwiGLU 包含三张无偏置投影矩阵，分别是门控投影 $W_{\text{gate}} \in \mathbb{R}^{d_{\text{model}} \times d_{\text{ff}}}$、上投影 $W_{\text{up}} \in \mathbb{R}^{d_{\text{model}} \times d_{\text{ff}}}$ 以及下投影 $W_{\text{down}} \in \mathbb{R}^{d_{\text{ff}} \times d_{\text{model}}}$，其中门控支路经平滑非单调的激活函数 $\text{SiLU}(z) = z / (1 + e^{-z})$（即 $\beta = 1$ 时的 Swish 函数）变换后，作为连续软开关与线性上投影支路逐元素相乘，最后经下投影压回模型维度，表达式为

$$\text{FFN}_{\text{SwiGLU}}(x) = \left(\text{SiLU}(x W_{\text{gate}}) \odot (x W_{\text{up}})\right) W_{\text{down}}$$

这种双路乘性门控允许网络根据当前词元上下文动态放行或抑制特定隐藏特征通道，在相同计算预算下持续取得比 ReLU 和 GELU 更低的预训练语言建模损失。RMSNorm 与 SwiGLU 的纯 Python 教学实现如下所示（选自 `code/transformer_core.py`）。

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

围绕这一标准层结构，我们可以算清一笔贯穿后续缩放定律（6.2.2）与分布式显存规划（第 8 章）的核心参数账本。在单个标准解码器层内部，多头自注意力子层拥有 $W_Q, W_K, W_V, W_O$ 四张形状均为 $d_{\text{model}} \times d_{\text{model}}$ 的无偏置方阵，参数量精确为 $4 d_{\text{model}}^2$。在前馈网络子层中，传统双矩阵 FFN 取 $d_{\text{ff}} = 4 d_{\text{model}}$，两张矩阵合计参数量为 $2 \times d_{\text{model}} \times 4 d_{\text{model}} = 8 d_{\text{model}}^2$；改用拥有三张矩阵的 SwiGLU 时，为了保持单层总参数量与浮点计算量不变，工程上会将中间扩展宽度缩减至原来的三分之二，即取 $d_{\text{ff}} = \frac{8}{3} d_{\text{model}}$（实际工程中常向上取整到 $256$ 等硬件张量核对齐倍数），此时三张矩阵合计参数量依然精确保持为 $3 \times d_{\text{model}} \times \frac{8}{3} d_{\text{model}} = 8 d_{\text{model}}^2$。把注意力子层与前馈子层相加（两处 RMSNorm 仅含 $2 d_{\text{model}}$ 个一维标量参数，在 $d_{\text{model}} \ge 2048$ 时占比不足万分之五，估算主体规模时可忽略），单个标准稠密 Transformer 层的参数量便收敛为一个极为简洁的黄金公式 $N_{\text{layer}} \approx 12 d_{\text{model}}^2$，且其中三分之一驻留在自注意力投影层，三分之二驻留在逐位置前馈网络层。

## 编码器与解码器三类宏观架构对比

依据 Transformer 块内自注意力掩码形态以及是否保留独立的跨序列交叉注意力（cross-attention）模块，预训练语言模型在演化过程中分化出三条宏观架构路线，分别是仅编码器（Encoder-only）架构、编码器—解码器（Encoder-Decoder）架构以及仅解码器（Decoder-only）架构。三类宏观架构的注意力可见性矩阵与结构取舍如下图所示，其核心维度对比汇总于下表。

![三类 Transformer 宏观架构与注意力可见性矩阵对比。仅编码器采用全连通双向可见矩阵提取全局上下文表征；编码器—解码器以源端双向编码配合目标端因果自注意力与交叉注意力；仅解码器凭借统一的下三角因果掩码矩阵将全部参数汇聚于单一自回归骨干。](fig/three_architectures.svg){width=94%}

| 对比维度 | 仅编码器（Encoder-only） | 编码器—解码器（Encoder-Decoder） | 仅解码器（Decoder-only） |
| --- | --- | --- | --- |
| 代表性模型 | BERT、RoBERTa、DeBERTa | 原始 Transformer、T5、BART | GPT 系列、Llama 系列、Qwen、DeepSeek |
| 注意力可见性掩码 | 无因果屏蔽，全连通双向可见矩阵 | 编码端双向全可见，解码端下三角加交叉注意力 | 统一采用严格下三角因果可见矩阵 |
| 典型预训练目标 | 随机遮盖约 15% 词元做掩码语言建模填空 | 片段损坏重建或源序列到目标序列条件生成 | 序列全体位置并行计算自回归下一词元预测 |
| 参数与键值缓存结构 | 单一编码骨干，一次前向无需自回归缓存 | 参数拆分为编码与解码两套骨干及交叉层 | 全部参数集中于单一骨干，前缀与生成共享缓存 |
| 最适应用领域 | 文本分类、序列标注、重排序与稠密向量检索 | 输入输出边界固定的机器翻译与结构化转换 | 通用对话续写、代码推理与少样本上下文学习 |

第一类仅编码器架构以 BERT（bidirectional encoder representations from transformers）为代表，它完全移除因果掩码，令每位置同时观测左右全部上下文，在句向量提取、序列标注与语义检索上效率极高。但因后续词元可经多层双向连接直接到达当前位置，它无法直接做下一词预测，只能随机遮盖约 15% 词元做掩码语言建模（masked language modeling，简称 MLM）填空，每轮前向仅 15% 位置贡献损失梯度，且缺乏天然的自回归长文本生成机制。

第二类编码器—解码器架构延续了原始论文与 T5（text-to-text transfer transformer）的双塔设计。编码器双向融合源序列输出静态特征记忆；解码器在因果自注意力与前馈子层之间插入交叉注意力子层，以解码器隐状态为查询 $Q$、编码器输出为键 $K$ 与值 $V$。该结构契合源与目标界限分明的机器翻译任务，但在向千亿规模扩展时，参数被迫拆分至两套骨干与交叉层，难以凝聚于单一推理链路。

第三类仅解码器架构（如 GPT、Llama 与 DeepSeek 系列）省去独立编码器与交叉注意力，将任务指令、示例提示前缀（prompt prefix）与待生成回答拼成单条词元序列，全程统一施加下三角因果掩码。该架构统一通用语言生成与上下文学习（in-context learning，见 6.2.2）源于三项优势，一是预训练期整句每个位置同步充当下一词预测样本，监督覆盖率达 100%；二是全部参数集中于单一同构层堆叠，利于第 8 章的张量与流水线并行切分；三是零样本问答、多轮对话与少样本模仿同构为条件概率续写，无需改动结构即可适配海量下游任务。

## 位置编码演进与旋转位置编码机理

审视纯粹的缩放点积自注意力公式 $\text{Softmax}(Q K^\top / \sqrt{d_k}) V$ 可以发现一个反直觉的代数性质，即该算子内部完全不含任何与词元下标顺序有关的运算。设 $\Pi \in \{0, 1\}^{T \times T}$ 为任意一张将行顺序打乱重排的置换矩阵（满足正交性 $\Pi \Pi^\top = I$），当输入序列矩阵的行次序被重排为 $\tilde{X} = \Pi X$ 时，投影后的查询、键、值同步变为 $\tilde{Q} = \Pi Q, \tilde{K} = \Pi K, \tilde{V} = \Pi V$。在无掩码情形下将其代入自注意力算子，由于 $(\Pi Q)(\Pi K)^\top = \Pi Q K^\top \Pi^\top$，且逐行 Softmax 对行与列的同步重排保持等变，最终输出精确满足

$$\text{Attention}(\Pi Q, \Pi K, \Pi V) = \Pi\,\text{Softmax}\!\left(\frac{Q K^\top}{\sqrt{d_k}}\right) \Pi^\top (\Pi V) = \Pi\,\text{Attention}(Q, K, V)$$

这一性质在数学上称为置换等变性（permutation equivariance）。它意味着在不显式注入位置线索时，纯自注意力层把整句话视作一个无序的“词袋集合”，打乱句子为“猫追狗”与“狗追猫”，模型为“猫”算出的输出特征向量竟然丝毫不变！即便加上下三角因果掩码借由可见集合大小间接暗示了先后，同处历史前缀内部的各个词元对于当前查询位置而言依然呈现无序对称状态。因此，向 Transformer 显式注入精准且具备长度泛化特性的位置编码（positional encoding），是模型理解自然语言语序与代码语法层级的必备前提。

早期模型多采用在底层词嵌入入口一次性相加的绝对位置编码（absolute positional encoding）。原始 Transformer 设计了固定正弦余弦位置编码，为位置 $m$ 的第 $2i$ 与 $2i+1$ 维分别赋值 $\sin(m / 10000^{2i / d_{\text{model}}})$ 与 $\cos(m / 10000^{2i / d_{\text{model}}})$；BERT 与早期 GPT 则声明尺寸为 $L_{\max} \times d_{\text{model}}$ 的可学习位置嵌入表。这两类输入端加性方案存在明显局限，一是位置信号仅在底层混入语义向量，经数十层变换后高层内积难以保持纯粹的相对距离感知；二是可学习位置表受行数上限 $L_{\max}$ 束缚，无法处理超长推理序列。随后的加性相对偏置方案（如 T5 分桶偏置与 ALiBi 线性偏置）改在每层 Softmax 前向点积得分直接加上距离惩罚项 $-\alpha_h |m - n|$，虽增强了短程聚焦，但死板的单调线性斜率限制了远距离跨层指代的灵活检索。

为了用绝对位置逐词独立运算的高效形式，精确达成注意力内积仅依赖词元间相对距离的代数目标，Jianlin Su（苏剑林）等人提出了旋转位置编码（rotary position embedding，简称 RoPE），现已成为 Llama、Qwen、Mistral、Gemma 与 DeepSeek 等当代主流大模型的标准位置编码组件[^rope-su]。RoPE 的核心洞见源自二维欧几里得平面（或等价的一维复平面）上的正交旋转几何。先看最简单的二维向量情形，把二维查询向量 $q = [q_0, q_1]^\top$ 与键向量 $k = [k_0, k_1]^\top$ 视作平面向量，当词元处于序列第 $m$ 号位置时，不向其添加任何偏置向量，改为对其左乘一张旋转角为 $m\theta$ 的二维正交旋转矩阵 $R(m\theta)$，定义为

$$R(m\theta) = \begin{bmatrix} \cos(m\theta) & -\sin(m\theta) \\ \sin(m\theta) & \cos(m\theta) \end{bmatrix}$$

正交旋转矩阵具有两条极其优美的群性质，第一条是转置等于逆旋转，即 $R(m\theta)^\top = R(-m\theta)$ 且严格保持向量欧氏模长不变 $\|R(m\theta) q\|_2 = \|q\|_2$；第二条是两次连续旋转等价于角度相加，即 $R(a)^\top R(b) = R(b - a)$。于是，将处于位置 $m$ 的旋转后查询向量 $R(m\theta) q$ 与处于位置 $n$ 的旋转后键向量 $R(n\theta) k$ 做标准欧氏内积，利用矩阵结合律与三角和差恒等式立即得到

$$\langle R(m\theta) q,\, R(n\theta) k \rangle = q^\top R(m\theta)^\top R(n\theta) k = q^\top R\!\left((n - m)\theta\right) k = \langle R\!\left((m - n)\theta\right) q,\, k \rangle$$

这一等式揭示了 RoPE 的精妙之处，我们在计算时完全只需按每个词元各自的绝对下标 $m$ 独立旋转 $q_m$、按绝对下标 $n$ 独立旋转 $k_n$（完美兼容键值缓存逐词追加，无需重算历史键向量），而它们相遇做点积的结果却自动消去了绝对起点，严格退化为仅依赖相对位置差 $m - n$ 的函数！

推广到一般的偶数单头维度 $d_k$，RoPE 将 $d_k$ 维特征空间切分为 $d_k / 2$ 个相互正交的二维子空间 $(2i, 2i+1)$（其中子空间下标 $i = 0, 1, \dots, d_k/2 - 1$），并为每个二维子空间分配按几何级数递减的基准角频率

$$\theta_i = B^{-2i / d_k}$$

其中旋转基底（base）$B$ 在经典配置中取 $10000$（现代长上下文模型常调大至 $500000$ 或 $1000000$）。作用于位置 $m$ 的全维度旋转矩阵 $R_m \in \mathbb{R}^{d_k \times d_k}$ 便是由这 $d_k / 2$ 个二维旋转块沿主对角线拼成的分块对角稀疏正交矩阵。在实际算子实现中，根本无需构造稠密矩阵做矩阵乘法，只需按奇偶坐标配对执行四次逐元素乘加即可在单次遍历中完成旋转（只对每层的查询 $Q$ 与键 $K$ 施加旋转，值向量 $V$ 不做旋转）。当 $d_k / 2$ 个频率从快到慢的二维子空间内积相加汇总为总注意力得分 $\sum_{i=0}^{d_k/2 - 1} \langle R((m-n)\theta_i) q_{[2i:2i+2]}, k_{[2i:2i+2]} \rangle$ 时，随着相对距离 $|m - n|$ 拉大，不同角频率的三角函数项相位逐渐错开并在求和中产生振荡抵消，从而赋予注意力分布一种平滑且可由权重自适应调节的远程衰减偏置——既倾向于优先关注邻近上下文，又保留了特定低频通道强匹配时跨越长距离精准召回关键历史词元的机制。

[^rope-su]: 旋转位置编码由 Jianlin Su、Yu Lu、Shengfeng Pan 等人于 2021 年在论文《RoFormer, Enhanced Transformer with Rotary Position Embedding》（发表于《Neurocomputing》2024 年）中提出；后续长上下文扩展方法分别源自 Shouyuan Chen 等人的线性位置内插（PI，2023 年）、开源社区提出的神经切线核感知频率缩放（NTK-aware Scaling）以及 Bowen Peng 等人于 2024 年在 ICLR 发表的《YaRN, Efficient Context Window Extension of Large Language Models》。

## 长上下文窗口外推与分频内插扩展

尽管 RoPE 在预训练窗口长度 $L_0$（如 $4096$ 或 $8192$ 词元）内表现优异，但处理长篇代码库、技术文档或智能体轨迹时，推理长度常需扩展至 $L' = s L_0$（扩展倍数 $s > 1$，如达 $64\text{K}$ 至 $128\text{K}$）。若直接将大于 $L_0$ 的位置下标 $m \in (L_0, s L_0]$ 代入公式（直接位置外推），困惑度会在越过 $L_0$ 后断崖式飙升。究其根源，第 $i$ 个二维子空间的波长为 $\lambda_i = 2\pi / \theta_i = 2\pi B^{2i / d_k}$，高频子空间（$\lambda_i \ll L_0$）在训练期内已旋转数十圈、覆盖全部 $[0, 2\pi)$ 相位；而低频子空间（$\lambda_i \ge L_0$）在训练期内仅扫过 $[0, L_0 \theta_i]$ 一小段圆弧，直接外推会令低频维度转入未训练过的陌生相位区间，破坏多频段内积的振荡平衡。RoPE 旋转机理及三种长度扩展策略对比如下图所示。

![旋转位置编码二维复平面旋转机理与突破预训练长度 $L_0$ 的三种上下文扩展策略。（a）展示正交旋转使查询与键的内积仅取决于相对夹角差 $(m - n)\theta_i$；（b）对比直接外推相位越界、线性位置内插挤压高频邻近步长以及 NTK-aware 与 YaRN 分频波长缩放的差异。](fig/rope_extrapolation.svg){width=94%}

第一种改进思路是线性位置内插（Position Interpolation，简称 PI），即将扩展窗口 $[0, s L_0]$ 内的位置下标统一缩小为 $m' = m / s$，使所有频段相位角均落回预训练已拟合的 $[0, L_0]$ 安全区间，补充千余步轻量微调即可工作。但“一刀切”压缩使相邻词元的高频相位差从 $\theta_i$ 缩小至 $\theta_i / s$，当 $s$ 较大时相邻角度挤作一团，分辨局部字词次序的微观灵敏度明显变钝。

为兼顾“低频不越界”与“高频不挤压”，结合神经切线核（neural tangent kernel，简称 NTK）高频拟合性质的 NTK-aware 频率缩放与 YaRN（Yet another RoPE extensioN）提出了分频波长缩放机制。NTK-aware 通过放大旋转基底 $B \to B'$ 实现非均匀换挡，令最高频维度（$i = 0, \theta_0 = 1$）保持原步长不变，同时令最低频维度（$i = d_k / 2 - 1$）的新角频率等价于线性缩小 $s$ 倍，即满足

$$(B')^{-\frac{d_k - 2}{d_k}} = \frac{1}{s} B^{-\frac{d_k - 2}{d_k}} \implies B' = B \cdot s^{\frac{d_k}{d_k - 2}}$$

代入这一新基底 $B'$ 后，角频率 $\theta'_i = (B')^{-2i / d_k}$ 随维度下标 $i$ 从 $0$ 增大到 $d_k/2 - 1$ 时，缩放比例从 $1$（完全保留高频微观分辨力）平滑过渡至 $1 / s$（将最长波长维度安全内插回训练范围），甚至在零微调（zero-shot）条件下就能直接获得可观的长度扩展幅度。YaRN 在此基础上做了更精细的三段式波长切分与注意力熵修正，按预训练长度与各维波长的圈数比值 $r_i = L_0 / \lambda_i$，对旋转圈数远超一圈的高频维度完全不做内插，对不足一圈的低频维度执行完整线性内插，对处于中间过渡带的维度施加平滑线性斜坡混合，并同步在注意力点积上乘以一项随扩展倍数平缓增长的温度修正系数 $\sqrt{1/\tau} \approx 0.1 \ln s + 1$，用于抵消键向量数量成倍增加后 Softmax 分母变大所引发的注意力分布熵增发散。下面给出 RoPE 二维配对旋转、线性位置内插及 NTK-aware 基底换算的纯 Python 教学实现（选自 `code/transformer_core.py`）。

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

在配套测试 `code/test.py` 中，我们任取八维查询向量与键向量，分别在绝对位置 $m = 137$ 与 $n = 59$ 施加 `apply_rope` 后求内积，并与仅对查询向量旋转相对距离 $m - n = 78$ 后同原始键向量的内积比对，两者浮点误差严格低于 $10^{-12}$，旋转前后的向量模长平方误差同样低于 $10^{-12}$，从数值上印证了正交相对位置内积不变性。

## 子词分词、自回归语言建模与采样解码

在连续张量形态的 Transformer 骨干网络之外，一套完整的大语言模型还必须在输入端将人类书写的任意多语言文本与源代码转化为整数词元序列，并在输出端按照自回归概率分布解码生成连贯文本，其首尾全链路如下图所示。

![字节级 BPE 子词合并映射与自回归采样解码闭环。（a）展示从 UTF-8 基础字节出发迭代合并最高频相邻符号对、映射整数编号并查表获得输入嵌入的流程；（b）展示顶层输出词表对数几率后，经温度缩放、Top-$k$ 与 Top-$p$ 核截断重归一化采样下一词元的循环过程。](fig/bpe_sampling_pipeline.svg){width=94%}

分词器（tokenizer）的设计面临着颗粒度过粗与颗粒度过细的两难权衡。如果按空格或词典整词切分（word-level），面对英语派生词、多语种黏着语以及代码中的自定义变量名时，词表规模 $|V|$ 动辄膨胀至数百万，且推理期一旦遇到词表外生僻词就只能退化为统一未知符 `<unk>` 造成语义永久丢失。反过来，如果直接以单个 Unicode 字符或单个 UTF-8 字节（仅 $256$ 个基础符号）作为词元，虽然彻底消灭了未知词元且嵌入表极小，但同一段文章转换出的序列长度 $T$ 会暴增 $3$ 至 $5$ 倍，不仅令自注意力 $O(T^2)$ 的计算与键值缓存开销急剧恶化，还迫使底层网络耗费大量层数去死记硬背基础拼写组合。

现代大模型普遍采用子词分词（subword tokenization）路线，代表算法包括 GPT、Llama 与 Qwen 采用的字节级字节对编码（byte-level byte-pair encoding，简称 BBPE）、BERT 采用的似然增益合并算法 WordPiece 以及概率剪枝算法 Unigram[^bpe-nucleus]。字节级 BPE 以全部 $256$ 个 UTF-8 单字节作为零未知符基础词表，在预分词块内迭代执行“频次统计—贪心合并”循环，每轮扫描统计相邻词元对 $(a, b)$ 的共现频次，将最高频对合并注册为新子词 $ab$ 并更新序列，循环数万至十余万轮直至达到目标词表容量 $|V|$。高频词早期便凝练为整词词元，罕见复合词则拆为词根、词缀或单字节组合。工程上词表 $|V|$ 常取 $32000$ 至 $152000$，调大词表（如从 $32\text{K}$ 扩至 $128\text{K}$ 至 $152\text{K}$）可提升中文、多语种与代码压缩率以缩短序列长度 $T$，但会线性增加输入嵌入矩阵 $E_{\text{in}} \in \mathbb{R}^{|V| \times d_{\text{model}}}$ 与顶层输出头（LM head）矩阵 $W_{\text{head}} \in \mathbb{R}^{d_{\text{model}} \times |V|}$ 合计 $2 |V| d_{\text{model}}$ 的参数与带宽消耗。BPE 迭代合并的教学实现如下所示（选自 `code/transformer_core.py`）。

[^bpe-nucleus]: 字节对编码最早由 Philip Gage 于 1994 年作为数据压缩算法提出，Rico Sennrich、Barry Haddow 与 Alexandra Birch 于 2016 年在 ACL 论文《Neural Machine Translation of Rare Words with Subword Units》中将其引入神经语言处理，Alec Radford 等人在 GPT-2（2019 年）中确立了零未知词元的字节级 BPE 方案；输出端的核采样（Top-$p$ sampling）则由 Ari Holtzman 等人于 2020 年在 ICLR 论文《The Curious Case of Neural Text Degeneration》中提出。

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

经过分词器转换得到长度为 $T$ 的离散词元编号序列 $(x_1, x_2, \dots, x_T)$（每个 $x_t \in \{0, 1, \dots, |V|-1\}$）后，自回归语言建模（autoregressive language modeling）利用概率链式法则，将整段序列的联合出现概率严格无近似地分解为各步条件概率的连乘积

$$P_\theta(x_1, x_2, \dots, x_T) = \prod_{t=1}^{T} P_\theta(x_t \mid x_1, \dots, x_{t-1})$$

在第 $t - 1$ 个位置上，经过 $L$ 层因果解码器与顶层 RMSNorm 变换得到的隐向量 $h_{t-1}^{(L)} \in \mathbb{R}^{d_{\text{model}}}$ 右乘输出头矩阵 $W_{\text{head}}$，产出覆盖全词表的未归一化对数几率向量（logits）$z_{t-1} \in \mathbb{R}^{|V|}$，经 Softmax 映射即为模型预测下一位置取各候选词元的条件概率分布 $P_\theta(\cdot \mid x_{<t})$。预训练优化的极大似然目标等价于最小化序列在真实下一词元上的平均负对数似然（negative log-likelihood，即多分类交叉熵损失）

$$\mathcal{L}_{\text{CE}}(\theta) = -\frac{1}{T} \sum_{t=1}^{T} \ln P_\theta(x_t \mid x_1, \dots, x_{t-1})$$

为直观衡量语言模型对一段测试语料的预测紧致程度，文献普遍报告交叉熵损失的自然指数，称为困惑度（perplexity，简称 PPL），定义为

$$\text{PPL} = \exp\!\left(\mathcal{L}_{\text{CE}}(\theta)\right) = \exp\!\left(-\frac{1}{T} \sum_{t=1}^{T} \ln P_\theta(x_t \mid x_{<t})\right)$$

从信息论视角理解，困惑度代表模型在每一步预测下一个词元时的等效平均不确定分支数；若模型对每个位置都在 $k$ 个等概率选项间犹豫不决，其困惑度便恰好等于 $k$，预测越精准笃定，交叉熵越低，困惑度越趋近于理论下界 $1$（需要留意的是，不同分词器切出的总词元数 $T$ 不同，故直接横向比较两个模型的原始词元级困惑度必须建立在相同分词词表的前提之下）。

进入推理生成阶段后，给定提示词元序列，模型每完成一次前向计算得到末位对数几率向量 $z \in \mathbb{R}^{|V|}$，便依据解码策略选定下一词元 $x_{t+1}$ 追加回序列尾部，直至产出结束标记 `<eos>` 或抵达长度上限。确定性的贪心解码（greedy decoding）每步固定取最高概率词元 $\arg\max_v z_v$，束搜索（beam search）则每步维护累计对数概率排名前 $B$ 的候选路径。对于答案唯一的算术或短句翻译，贪心与小束宽搜索表现稳健；然而在开放式长文本续写或对话中，纯粹最大化似然极易陷入单调的短语复读死循环。

反过来，若直接按全词表 Softmax 概率做无截断随机抽样，成千上万个单点概率极低、但累积质量可观的长尾无关词元会在多步抽样中偶发命中，令后续自回归预测偏离正轨。为兼顾连贯性与多样性，现代大模型推理服务普遍串联温度缩放（temperature scaling）、Top-$k$ 截断与 Top-$p$ 核采样（nucleus sampling）。第一步用温度 $\tau > 0$ 重塑对数几率 $z_v / \tau$，$\tau \in (0, 1)$ 锐化峰值适合代码与逻辑推理（$\tau \to 0^+$ 退化为贪心解码），$\tau > 1$ 平坦分布鼓励发散创作。第二步将缩放后的概率降序排列，可选保留前 $k$ 项后从头累加直至累积和首次达到核阈值 $p \in (0, 1]$（如 $p = 0.9$），将该最小核心集合外的长尾词元概率清零并重归一化抽样。相比固定宽度的 Top-$k$，Top-$p$ 核采样的候选池能随上下文确定性动态伸缩——固定搭配或语法闭合处首位概率已超阈值，核集合自动收缩至单词严防出错；开放构思处分布平缓，核集合则自动放宽纳入十余个合理选项。串联温度缩放、Top-$k$ 与 Top-$p$ 核采样的教学实现如下所示（选自 `code/transformer_core.py`）。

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

最后从系统协同视角指出自回归解码的一个关键工程特征，即由于因果下三角掩码确保历史位置的键向量 $k_1 \dots k_t$ 与值向量 $v_1 \dots v_t$ 绝不依赖任何后生成的词元，推理期每往前吐出一个新词元 $x_{t+1}$ 时，完全无需把整个前缀重新送入网络计算，只需把前面各层已算出的历史键值张量驻留在显存中构成键值缓存（KV cache），每步仅针对最新的单个词元计算 $q_{t+1}, k_{t+1}, v_{t+1}$ 并与缓存做向量—矩阵相乘即可。至于键值缓存在高并发长上下文服务中引发的显存占用瓶颈，我们将在 6.2.3 从分组查询与潜在压缩的算法角度予以削减，并在 8.2 从分页显存管理（PagedAttention）与预填充—解码分离的推理系统角度全面展开。至此，我们已经完整搭建起现代 Transformer 大模型的单机算法骨架，紧接着的 6.2.2 将在此结构底座之上探讨模型参数规模、训练词元量与计算预算共同驱动性能跃迁的预训练演进与缩放定律。

## 本节核心问题参考解答

对应开篇学习目标中的四组核心问题，下面给出简明参考解答，供学完本小节后对照自检。

关于缩放点积多头自注意力、$\sqrt{d_k}$ 方差机理与因果掩码，自注意力通过 $Q = X W_Q, K = X W_K, V = X W_V$ 投影并计算 $\text{Softmax}(Q K^\top / \sqrt{d_k}) V$，将任意两词元交互路径降至 $O(1)$ 并支持训练期整句矩阵并行。当 $q, k$ 各分量独立且零均值单位方差时，原始内积 $q^\top k$ 的方差随维数线性膨胀为 $d_k$，高维下巨大的得分落差会把 Softmax 推入近乎独热分布，令雅可比偏导 $p_m(\delta_{mn} - p_n)$ 全部趋近于零造成梯度消失，除以 $\sqrt{d_k}$ 可将得分方差精确还原为 $1$。多头机制将特征切分为 $h$ 个 $d_k = d_{\text{model}}/h$ 维并行子空间分别聚焦句法、指代与局部搭配；因果掩码则将 $j > i$ 的上三角得分置为 $-\infty$，经指数映射归零以杜绝自回归训练时的未来信息泄漏。

关于现代 Pre-Norm 块演进、单层参数账本与三类宏观架构，原始 Post-Norm 将归一化置于残差主干上导致深层梯度衰减，现代 Pre-Norm 改写为 $x + F(\text{RMSNorm}(x))$，保留了雅可比含单位阵 $I$ 的畅通恒等梯度主干，并用省去均值中心化的 RMSNorm 与三矩阵门控激活 SwiGLU $\left(\text{SiLU}(x W_{\text{gate}}) \odot (x W_{\text{up}})\right) W_{\text{down}}$ 提升收敛效率。单层内多头注意力的四张方阵占 $4 d_{\text{model}}^2$，取 $d_{\text{ff}} = \frac{8}{3} d_{\text{model}}$ 的三张 SwiGLU 矩阵占 $8 d_{\text{model}}^2$，主体线性参数精确汇聚为 $12 d_{\text{model}}^2$。三类架构中，仅编码器采用全双向可见掩码擅长表征分类，编码器—解码器拆分两套骨干加交叉注意力契合条件翻译，而带下三角因果掩码的仅解码器凭借 100% 词元监督密度、单一集中骨干以及前缀与续写完全同构的特性统一了通用生成与上下文学习。

关于旋转位置编码相对内积不变性与长上下文分频扩展，纯自注意力满足置换等变性而天生丢失语序；RoPE 将特征按奇偶配对为 $d_k/2$ 个二维复平面子空间，在位置 $m$ 施加角频率为 $\theta_i = B^{-2i/d_k}$ 的正交旋转 $R_m$，利用正交旋转群性质 $R_m^\top R_n = R_{n-m}$ 使点积 $\langle R_m q, R_n k \rangle = \langle R_{m-n} q, k \rangle$ 仅取决于相对距离 $m - n$ 且模长守恒、远程自然衰减。当上下文越过预训练长度 $L_0$ 至 $s L_0$ 时，直接外推会令低频长波长子空间遭遇未训练相位角而崩溃；线性位置内插 $m / s$ 虽拉回相位却将相邻高频步长挤压 $s$ 倍致局部语序变钝；NTK-aware（放大基底为 $B \cdot s^{d_k/(d_k-2)}$）与 YaRN 按波长分段保持高频短波长原步长不动、仅对低频长波长拉伸周期并配温度修正，兼顾了超长跨度与局部分辨精度。

关于字节对编码分词、困惑度定义与核采样解码，字节级 BPE 以 256 个 UTF-8 字节为无未知符基础词表，迭代统计并合并最高频相邻符号对，词表扩大可提高多语种与代码压缩率、缩短序列长度 $T$，但会增加首尾嵌入与输出头 $2 |V| d_{\text{model}}$ 的参数开销。自回归建模最小化真实下一词元的平均负对数似然交叉熵 $\mathcal{L}_{\text{CE}}$，困惑度 $\text{PPL} = \exp(\mathcal{L}_{\text{CE}})$ 度量每步预测的等效不确定分支数。推理解码时，贪心与束搜索易在开放生成中陷入复读循环，串联温度缩放 $z / \tau$（调节分布锐度）与 Top-$p$ 核采样（按降序累加概率至阈值 $p$ 截除长尾低概率噪声后重归一化抽样）可根据上下文确定性动态伸缩候选集，平衡准确性与多样性。

## 参考来源

- Ashish Vaswani、Noam Shazeer、Niki Parmar、Jakob Uszkoreit 等，Attention Is All You Need，《Advances in Neural Information Processing Systems》（NeurIPS，2017 年），缩放点积注意力、多头子空间投影、位置前馈网络与原始 Transformer 架构奠基工作
- Biao Zhang 与 Rico Sennrich，Root Mean Square Layer Normalization，《Advances in Neural Information Processing Systems》（NeurIPS，2019 年），以及 Noam Shazeer，GLU Variants Improve Transformer（arXiv 2002.05202，2020 年），现代大模型标准层内的均方根层归一化 RMSNorm 与门控线性前馈层 SwiGLU
- Jianlin Su、Yu Lu、Shengfeng Pan、Ahmed Murtadha、Bo Wen 与 Yunfeng Liu，RoFormer, Enhanced Transformer with Rotary Position Embedding，《Neurocomputing》（2024 年，初版 arXiv 2104.09864，2021 年），旋转位置编码的复平面正交旋转推导、相对距离内积不变性与远程衰减分析
- Bowen Peng、Jeffrey Quesnelle、Honglu Fan 与 Enrico Shippole，YaRN, Efficient Context Window Extension of Large Language Models，《International Conference on Learning Representations》（ICLR，2024 年），结合线性位置内插、NTK-aware 基底缩放与波长分频斜坡加注意力温度修正的长上下文扩展方法
- Rico Sennrich、Barry Haddow 与 Alexandra Birch，Neural Machine Translation of Rare Words with Subword Units，《Proceedings of the 54th Annual Meeting of the Association for Computational Linguistics》（ACL，2016 年），以及 Ari Holtzman 等，The Curious Case of Neural Text Degeneration，《International Conference on Learning Representations》（ICLR，2020 年），BPE 子词分词算法与开放文本生成中的 Top-$p$ 核采样解码策略
- 斯坦福大学 CS224N《Natural Language Processing with Deep Learning》与 CS336《Language Modeling from Scratch》公开课程讲义，循环序列瓶颈对比、Pre-Norm 与 Post-Norm 深层梯度传播分析以及现代仅解码器大模型单层参数与计算量核算
