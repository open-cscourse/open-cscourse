# 高效注意力与模型结构

在 6.2.1 与 6.2.2 中，我们确立了以多头自注意力、旋转位置编码、前置均方根层归一化与 SwiGLU 前馈层为骨干的现代稠密解码器架构，并通过缩放定律看到扩大参数规模与训练词元总量能够持续降低语言建模损失。然而，当上下文窗口迈向十万乃至百万词元、总参数量跨越数千亿量级时，标准稠密 Transformer 遭遇了两重物理瓶颈。第一重瓶颈在于自注意力子层，预填充阶段对长度 $N$ 的序列计算全对全注意力需消耗 $O(N^2 d)$ 浮点运算，而自回归解码阶段每生成一词元都必须从片外高带宽显存（high bandwidth memory，简称 HBM）完整读取全部历史词元的键值缓存（key-value cache，简称 KV 缓存），使并发吞吐受困于显存容量与带宽。第二重瓶颈在于前馈子层，稠密架构强制每个词元激活全模型参数，将总知识容量与单词元激活计算量刚性线性绑定。本小节围绕算法结构与底层硬件的交叉口，系统剖析当代大语言模型如何从键值缓存压缩、亚二次序列建模与稀疏条件计算三条主线重塑基础模型结构。

沿用 6.2.1 约定，本小节提及“词元”时指输入模型的离散最小符号单元，提及“加速器”时指图形处理器（GPU）或专用人工智能加速芯片，提及“主机”时专指运行调度与 Python 教学验证程序的中央处理器（CPU）主机；记序列长度为 $N$，隐藏维度为 $d$，查询头数为 $n_h$，单头维度为 $d_h = d / n_h$，解码器层数为 $L$。本小节按照“压缩键值缓存—突破二次序列—演化状态记忆—解耦参数算力”的四步脉络推进，整体逻辑结构如下图所示。

![本小节的逻辑结构导图。从标准自注意力的二次算力与键值缓存带宽瓶颈以及稠密前馈层的参数算力刚性绑定出发，依次剖析键值共享与多头潜注意力、稀疏与核化线性注意力、门控增量法则与选择性状态空间混合骨干，以及细粒度混合专家与软硬件协同设计。](fig/roadmap.svg){width=94%}

全节第一部分将核算标准多头注意力在预填充与解码两阶段的算力与访存账本，依次推导多查询注意力、分组查询注意力以及低秩联合压缩的多头潜注意力，阐明推理期矩阵吸收机理与解耦旋转位置编码的必要性。

第二部分将转向突破序列长度 $O(N^2)$ 计算复杂度的注意力结构，介绍局部滑动窗口加首部全局汇聚词元的静态稀疏模式与硬件块对齐的动态原生稀疏注意力，推导利用核特征映射结合律改写计算顺序的线性注意力，并辨析定长状态矩阵在精确检索上的信息损耗。

第三部分将深入现代循环状态空间与混合骨干，从擦写旧记忆的门控增量法则切入，推导连续状态空间经零阶保持离散化得到的结构化模型 S4 与输入依赖选择性状态空间 Mamba，验证片上并行关联前缀扫描的结合律等价性，并解析线性层与全注意力层交错堆叠及门控注意力抑制激活离群值的设计。

第四部分将聚焦占据稠密层三分之二参数的前馈子层与宏观协同设计，推导稀疏混合专家架构、无辅助损失动态偏置负载均衡、细粒度加常驻共享专家、潜空间专家与哈希条件记忆层，最后总结多词元预测、流形约束超连接、扩散语言模型及软硬件对齐准则。

读完本小节，读者应当能够核算 MHA、GQA 与 MLA 的每词元键值缓存体积并推导矩阵吸收与解耦旋转位置编码；能够阐明窗口汇聚稀疏、块级原生稀疏与核化线性注意力的复杂度收益与检索权衡；能够写出门控增量法则与选择性状态空间离散方程、验证并行前缀扫描结合律并解释交错混合骨干优势；能够剖析细粒度共享专家与无损动态偏置均衡机制，并说明现代模型结构的软硬件协同原则（正文末尾附有简明参考解答，供学完对照自检）。

## 注意力的二次复杂度账本与键值缓存墙

大语言模型在线推理分为特征迥异的两个阶段，分别是并行处理完整提示词的预填充阶段（prefill phase）与逐词生成回复的自回归解码阶段（decoding phase）。设批处理大小为 $b$，总层数为 $L$，隐藏宽度为 $d = n_h d_h$，单个浮点数字节数为 $s$（`fp16` 或 `bf16` 下 $s = 2$，`fp8` 下 $s = 1$）。

在预填充阶段，输入张量 $X \in \mathbb{R}^{b \times N \times d}$ 一次性就位。单层多头自注意力包含四张 $d \times d$ 投影矩阵乘法（合计 $8 b N d^2$ 次浮点运算）以及 $n_h$ 个头的缩放点积与加权聚合（因果掩码下有效运算约 $2 b N^2 d$，无掩码全矩阵口径为 $4 b N^2 d$）。当 $N$ 较短（如 $N = 2048, d = 4096$）时，$O(N d^2)$ 的稠密投影占主导，硬件处于高计算访存比的算力受限区；一旦 $N$ 增至十万词元以上，$O(N^2 d)$ 项迅速反超所有线性层而主导首词元延迟。即便采用 7.4.6 即将讲解的 FlashAttention 片上分块核函数省去 $N \times N$ 得分矩阵的显存落盘，$O(N^2 d)$ 次浮点乘加本身依然存在。

进入自回归解码阶段后，每步仅输入长度为 $1$ 的新词元 $x_t \in \mathbb{R}^{1 \times d}$。为避免重复计算前文，引擎将全部层与历史位置的键值张量常驻显存构成键值缓存。标准多头注意力（MHA）每层保存 $n_h$ 对宽高为 $d_h$ 的键值头，上下文达 $N$ 时全模型键值缓存总字节数为

$$M_{\text{KV}}^{\text{MHA}} = 2 \cdot b \cdot s \cdot L \cdot n_h \cdot d_h \cdot N$$

以 $L = 60, n_h = 128, d_h = 128, s = 2$ 为例，单样本每词元键值缓存即达 $3932160$ 字节（约 $3.75\text{ MiB}$），单条 $131072$ 长度请求便需吞噬 $480\text{ GiB}$ 显存。更关键的差异在于跨请求复用特性，模型权重矩阵对并发批次内的全部 $b$ 条用户请求完全共享，增大批大小 $b$ 即可把权重读取的计算访存比线性抬升 $b$ 倍；相比之下，不同用户请求各自拥有完全私有的历史对话上下文（除共享系统提示词前缀外无法跨请求共享），增大并发批大小 $b$ 会令键值缓存总读取字节数同步膨胀 $b$ 倍，导致解码阶段键值注意力核函数的计算访存比被死死钉在约 $2 / s$（`bf16` 下仅约 $1\text{ FLOP/Byte}$，远低于现代加速器 $150$ 至 $300\text{ FLOP/Byte}$ 的屋脊线拐点，见 7.4.1）。解码速度由此彻底受制于片外显存带宽，从模型结构源头成倍压缩每词元键值缓存体积，便能按相同比例同时释放显存并发容量与单步生成吞吐。

## 键值头共享与多头潜注意力压缩

压缩键值缓存最直接的路径是在保留全部 $n_h$ 个查询头的前提下削减键值头数。Noam Shazeer 提出的多查询注意力（multi-query attention，简称 MQA）令整层所有查询头共享唯一一对键值头（$n_{kv} = 1$），将缓存压缩至 $1 / n_h$，但在超大模型上易带来表征容量损失。Joshua Ainslie 等人提出的分组查询注意力（grouped-query attention，简称 GQA）[^mqa-gqa-mla]将 $n_h$ 个查询头均分为 $n_{kv}$ 组（$1 < n_{kv} < n_h$），每组 $g = n_h / n_{kv}$ 个查询头共享一对键值头（Llama-3、Qwen3 等常取 $n_{kv} = 8$），在几乎零精度损失下将键值缓存降为标准 MHA 的 $n_{kv} / n_h$，单层注意力投影总参数量也由 $4 d^2$ 同步缩减为 $2 d^2 (1 + n_{kv} / n_h)$。此外，GQA 还支持低成本检查点升级续训（uptraining），只需把已预训练好的 MHA 模型同组内 $g$ 个键投影矩阵与值投影矩阵分别求算术平均作为共享键值头的初始权重，仅补充约 5% 原始预训练词元量的轻量续训，即可平滑恢复接近原生训练的语言建模精度。

[^mqa-gqa-mla]: 多查询注意力见 Noam Shazeer 的《Fast Transformer Decoding, One Write-Head is All You Need》（2019）；分组查询注意力见 Joshua Ainslie 等人的《GQA, Training Generalized Multi-Query Transformer Models from Multi-Head Checkpoints》（EMNLP 2023）；多头潜注意力见 DeepSeek-AI 的《DeepSeek-V2》（2024）与《DeepSeek-V3 Technical Report》（2024）。

为在保留全部 $n_h$ 个头独立键值表征的同时获得超越 GQA 的压缩率，DeepSeek-V2/V3 提出了多头潜注意力（multi-head latent attention，简称 MLA），三种结构的对比如图所示。

![标准多头注意力 MHA、分组查询注意力 GQA 与多头潜注意力 MLA 的键值缓存结构对比。（a）MHA 逐头独立缓存全部键值；（b）GQA 按组共享键值头；（c）MLA 将键值联合下投影为共享潜向量并配单头解耦旋转位置键，推理期经矩阵吸收免去显式解压。](fig/kv_compression.svg){width=94%}

暂略旋转位置编码时，MLA 先用下投影矩阵 $W^{DKV} \in \mathbb{R}^{d \times d_c}$（$d_c \ll n_h d_h$）将输入 $x_t$ 压入共享潜向量 $c_t^{KV} = x_t W^{DKV} \in \mathbb{R}^{1 \times d_c}$，训练期第 $r$ 头经独立上投影矩阵还原内容键 $k_t^{C,(r)} = c_t^{KV} W^{UK,(r)}$ 与值 $v_t^{C,(r)} = c_t^{KV} W^{UV,(r)}$（查询侧同样做低秩投影以节省训练激活显存，合成查询记为 $q_t^{C,(r)} = x_t W^{Q,(r)}$）。解码期利用矩阵结合律对内积与加权输出实施矩阵吸收（matrix absorption）

$$q_t^{C,(r)} \left(k_j^{C,(r)}\right)^\top = \underbrace{\left(x_t W^{Q,(r)} \left(W^{UK,(r)}\right)^\top\right)}_{\tilde{q}_t^{(r)} \in \mathbb{R}^{1 \times d_c}} \left(c_j^{KV}\right)^\top, \qquad o_t^{(r)} = \left(\sum_{j=1}^t \alpha_{t,j}^{(r)} c_j^{KV}\right) \underbrace{\left(W^{UV,(r)} W_O^{(r)}\right)}_{\widetilde{W}_O^{(r)}}$$

键上投影转置 $(W^{UK,(r)})^\top$ 被预先合并进查询侧生成 $\tilde{q}_t^{(r)}$，值上投影 $W^{UV,(r)}$ 被预先合并进输出矩阵 $W_O^{(r)}$，解码全程直接读取潜向量 $c_j^{KV}$ 而无需解压还原多头键值。

若直接在 $q_t^{C,(r)}$ 与 $k_j^{C,(r)}$ 上施加旋转位置编码（RoPE，见 6.2.1），两者之间会夹入随相对距离 $t - j$ 动态变化的旋转矩阵 $R_{t-j}$，阻断 $W^{Q,(r)}$ 与 $(W^{UK,(r)})^\top$ 的常数合并。MLA 因此采用解耦旋转位置编码（decoupled RoPE），在不旋转的潜空间内容通道旁增设低维位置通道（维度 $d_h^R$ 常取 $64$），查询侧各头生成位置查询 $q_t^{R,(r)}$，键侧则全头共享单一旋转位置键 $k_j^R = \text{RoPE}(x_j W^{KR}, j) \in \mathbb{R}^{1 \times d_h^R}$，总注意力得分为

$$s_{t,j}^{(r)} = \frac{\tilde{q}_t^{(r)} \left(c_j^{KV}\right)^\top + q_t^{R,(r)} \left(k_j^R\right)^\top}{\sqrt{d_h + d_h^R}}$$

单层每词元仅需缓存 $c_j^{KV}$ 与 $k_j^R$ 共 $d_c + d_h^R$ 个元素。下面给出键值缓存字节核算与 MLA 矩阵吸收等价验证的纯 Python 教学实现（完整代码见 `code/efficient_arch.py` 与 `code/test.py`）。

```python
def kv_cache_bytes_per_token(n_layers, d_head, variant, n_heads=32,
                             n_kv_heads=8, d_latent=512, d_rope=64, elem_bytes=2):
    """计算单个词元在全部层合计占用的键值缓存字节数（支持 MHA、GQA/MQA 与 MLA）。"""
    if variant == "mha":
        elems_per_layer = 2 * n_heads * d_head
    elif variant == "gqa":
        elems_per_layer = 2 * n_kv_heads * d_head
    elif variant == "mla":
        elems_per_layer = d_latent + d_rope
    else:
        raise ValueError("unknown variant")
    return n_layers * elems_per_layer * elem_bytes


def mla_single_head_scores(x_q, c_kv_seq, q_rope, k_rope_seq, W_q, W_uk, absorb=True):
    """对比 MLA 单头注意力显式解压键向量与矩阵吸收潜空间直算两种等价路径。"""
    d_head = len(W_q[0])
    inv_scale = 1.0 / math.sqrt(d_head + len(q_rope))
    q_nope = [sum(x_q[m] * W_q[m][r] for m in range(len(x_q))) for r in range(d_head)]
    scores = []
    if absorb:
        # 推理期将 W_uk^T 吸收进查询侧，q_abs = q_nope @ W_uk^T，直接与潜向量 c_kv 做内积
        d_c = len(c_kv_seq[0])
        q_abs = [sum(q_nope[r] * W_uk[c][r] for r in range(d_head)) for c in range(d_c)]
        for c_kv, k_r in zip(c_kv_seq, k_rope_seq):
            dot_c = sum(q_abs[c] * c_kv[c] for c in range(d_c))
            dot_r = sum(q_rope[p] * k_r[p] for p in range(len(q_rope)))
            scores.append((dot_c + dot_r) * inv_scale)
    else:
        # 训练期显式由潜向量还原键向量 k_nope = c_kv @ W_uk，再与 q_nope 做内积
        for c_kv, k_r in zip(c_kv_seq, k_rope_seq):
            k_nope = [sum(c_kv[c] * W_uk[c][r] for c in range(len(c_kv))) for r in range(d_head)]
            dot_c = sum(q_nope[r] * k_nope[r] for r in range(d_head))
            dot_r = sum(q_rope[p] * k_r[p] for p in range(len(q_rope)))
            scores.append((dot_c + dot_r) * inv_scale)
    return scores
```

在 `code/test.py` 中，按 $L = 60, n_h = 128, d_h = 128, s = 2$ 核算，每词元缓存在 MHA、8 组 GQA 与 MLA（$d_c = 512, d_h^R = 64$）下分别为 $3932160$、$245760$ 与 $69120$ 字节，MLA 较 MHA 压缩 $56.89$ 倍，且吸收路径与显式解压路径的最大绝对误差仅为 $3.51 \times 10^{-17}$。

## 稀疏注意力与核化线性注意力

GQA 与 MLA 并未削减预填充阶段的 $O(N^2)$ 成对内积次数。为突破序列长度二次方开销，研究演化出剪裁连接图的稀疏注意力与改写结合顺序的核化线性注意力两条路径，结构对比如图所示。

![标准因果全注意力、局部窗口加全局汇聚稀疏注意力与核特征映射结合律线性注意力的对比。（a）显式计算下三角 $N \times N$ 相关性；（b）仅保留首部全局汇聚词元与对角局部窗口；（c）经非负核映射后改写为右结合顺序，维护固定维度状态矩阵 $S_t$。](fig/sparse_linear_attn.svg){width=94%}

在稀疏注意力（sparse attention）方向，滑动窗口注意力（sliding window attention，如 Longformer、Mistral）限制每个位置 $i$ 仅关注最近 $w$ 个前驱词元，叠置 $L$ 层后顶层感受野可扩张至 $L w$。但在流式推理中，若将序列最开头的三四个起始词元滑出窗口，困惑度会骤然崩溃；Guangxuan Xiao 等人揭示这是因为 Softmax 强制概率和为 $1$，当查询无需提取上下文时，模型依赖全体位置可见的首部词元充当承接富余概率质量的“注意力汇聚槽”（attention sink）[^sparse-linear-ref]。永久保留首部 $g$ 个汇聚词元与近邻 $w$ 个窗口词元，即可在 $O(N(w+g)d)$ 线性复杂度下稳定流式生成。

[^sparse-linear-ref]: 注意力汇聚机理见 Guangxuan Xiao 等人的《Efficient Streaming Language Models with Attention Sinks》（ICLR 2024）；硬件对齐动态稀疏见 DeepSeek 团队的《Native Sparse Attention》（2025）；核化线性注意力见 Angelos Katharopoulos 等人的《Transformers are RNNs》（ICML 2020）。

固定窗口无法直接召回滑出窗口的远距冷僻字面信息，而零散单词元挑拣又因破坏显存连续访存而难以利用张量核心。以 DeepSeek 稀疏注意力系列中的原生稀疏注意力（Native Sparse Attention，简称 NSA）及闪电索引器动态稀疏为代表的现代方案采用硬件对齐的块级连续稀疏设计，将历史序列划分为连续词元块（如每块 $64$ 词元），通过门控融合三条并行分支，第一分支将各块池化压缩为粗粒度摘要扫描全局轮廓，第二分支按粗筛分数动态选取 Top-$k$ 个关键原始块整块载入片上缓存做精确注意力（并在 GQA 组内共享选中块索引），第三分支用局部滑动窗口保障近邻连贯性，从而把理论稀疏度真正转化为预填充与解码的双重实测加速。

核化线性注意力（linear attention）则通过替换相似度核函数来改写矩阵乘法结合顺序。标准注意力的指数项 $\exp(q_i^\top k_j / \sqrt{d_h})$ 将查询与键耦合在 $N \times N$ 矩阵内；若改用逐分量非负特征映射 $\phi(\cdot) \colon \mathbb{R}^{d_h} \to \mathbb{R}_+^{d_h}$（如 $\phi(x) = \text{ELU}(x) + 1$）构造可分解核 $K_\phi(q, k) = \phi(q)^\top \phi(k)$，第 $i$ 步因果输出即可提取公因子 $\phi(q_i)^\top$ 翻转为右结合形式

$$o_i = \frac{\sum_{j=1}^i \left(\phi(q_i)^\top \phi(k_j)\right) v_j^\top}{\sum_{j=1}^i \phi(q_i)^\top \phi(k_j)} = \frac{\phi(q_i)^\top \left(\sum_{j=1}^i \phi(k_j) v_j^\top\right)}{\phi(q_i)^\top \left(\sum_{j=1}^i \phi(k_j)\right)} = \frac{\phi(q_i)^\top S_i}{\phi(q_i)^\top z_i}$$

定义固定尺寸为 $d_h \times d_v$ 的二维状态矩阵 $S_i = S_{i-1} + \phi(k_i) v_i^\top$ 与归一化累加向量 $z_i = z_{i-1} + \phi(k_i)$，全层训练复杂度降至 $O(N d d_h)$，自回归解码则变为常数尺寸矩阵状态 $S_i$ 的 $O(1)$ 更新，彻底免去了随长度增长的键值缓存。其纯 Python 递推示意实现如下所示（选自 `code/efficient_arch.py`）。

```python
def positive_feature_map(vec):
    """核化线性注意力的非负特征映射 phi(x) = elu(x) + 1。"""
    return [(v + 1.0) if v >= 0.0 else math.exp(v) for v in vec]


def causal_linear_attn_recurrent(Q, K, V, eps=1e-6):
    """按右结合利用固定尺寸状态矩阵 S_i 递推因果线性注意力，单步复杂度 O(d^2)。"""
    d_h, d_v = len(Q[0]), len(V[0])
    S = [[0.0] * d_v for _ in range(d_h)]
    z = [0.0] * d_h
    out = []
    for q_raw, k_raw, v in zip(Q, K, V):
        phi_q, phi_k = positive_feature_map(q_raw), positive_feature_map(k_raw)
        for c in range(d_h):
            z[c] += phi_k[c]
            S[c] = [S[c][r] + phi_k[c] * v[r] for r in range(d_v)]
        den = sum(phi_q[c] * z[c] for c in range(d_h)) + eps
        out.append([sum(phi_q[c] * S[c][r] for c in range(d_h)) / den for r in range(d_v)])
    return out
```

`code/test.py` 验证了二次形式与上方递推形式的最大输出误差仅为 $2.22 \times 10^{-16}$。不过，从线性代数秩限制看，$d_h$ 维空间最多容纳 $d_h$ 个相互正交的特征键向量；当序列长度 $N \gg d_h$ 时，成千上万个历史外积 $\phi(k_j) v_j^\top$ 无衰减地叠加进同一张 $d_h \times d_v$ 矩阵必然引发子空间重叠串扰，使朴素线性注意力在大海捞针等精确字面检索任务上存在固有有损边界。

## 门控增量法则、选择性状态空间与混合架构

为克服朴素线性注意力“只累加不擦除”造成的记忆串扰，现代亚二次序列模型沿着带误差修正的门控增量线性注意力与源自连续控制论的选择性状态空间两条路线深度融合。

在线性注意力一侧，DeltaNet 与门控增量网络（Gated DeltaNet）引入在线联想记忆的增量法则（Delta rule）[^ssm-hybrid-ref]。写入新键值对 $(k_t, v_t)$ 前，模型先用单位化键 $k_t$ 读出旧状态矩阵当前的预测值 $k_t^\top S_{t-1}$，按输入依赖的学习率 $\beta_t \in (0, 1)$ 仅写入目标值与旧预测的残差，同时乘以衰减门 $\alpha_t \in (0, 1)$ 淡化过时上下文

$$S_t = \alpha_t S_{t-1} \left(I - \beta_t k_t k_t^\top\right) + \beta_t k_t v_t^\top$$

投影项 $(I - \beta_t k_t k_t^\top)$ 在几何上相当于正交擦除或豪斯霍尔德反射算子，它会先定向清空旧记忆矩阵在当前键方向 $k_t$ 上的陈旧值，腾出无冲突子空间后再装入新值 $v_t$，因而在需要反复更新同一变量绑定关系的多查询关联召回（multi-query associative recall，简称 MQAR）基准与代码状态追踪任务上大幅缩小了同全注意力的差距。工程训练中则将长序列切分为长度 $C$（如 $64$）的短块，在块内利用紧凑 WY 低秩矩阵分解把逐步矩阵连乘重组为高计算访存比的张量核心块矩阵乘并发执行，仅在跨块边界顺序传递 $d_h \times d_v$ 状态矩阵，该技术称为分块并行（chunkwise parallel）训练。

[^ssm-hybrid-ref]: 增量法则分块并行与门控增量网络见 Songlin Yang 等人的《Parallelizing Linear Transformers with the Delta Rule over Sequence Length》（NeurIPS 2024）与《Gated Delta Networks》（ICLR 2025）；S4、Mamba 与状态空间对偶见 Albert Gu 与 Tri Dao 的《Efficiently Modeling Long Sequences with Structured State Spaces》（ICLR 2022）、《Mamba》（2023）与《Transformers are SSMs》（ICML 2024）；门控注意力抑制激活离群值见 Zihan Qiu 等人的《Gated Attention for Large Language Models》（NeurIPS 2025）。

在状态空间模型（state space model，简称 SSM）一侧，系统将一维连续信号 $x(\tau) \to y(\tau)$ 经 $M$ 维隐状态 $h(\tau) \in \mathbb{R}^M$ 的演化建模为一阶线性常微分方程 $h'(\tau) = A h(\tau) + B x(\tau), \; y(\tau) = C h(\tau)$。引入连续步长 $\Delta > 0$ 并施加零阶保持（zero-order hold，简称 ZOH）解析离散化，即得离散递推方程

$$h_t = \overline{A} h_{t-1} + \overline{B} x_t, \qquad y_t = C h_t, \qquad \overline{A} = \exp(\Delta A), \quad \overline{B} = (\Delta A)^{-1} \left(\exp(\Delta A) - I\right) \Delta B$$

早期结构化状态空间模型 S4 遵循线性时不变（linear time-invariant，简称 LTI）假设，令 $(A, B, C, \Delta)$ 与输入无关并用 HiPPO 多项式投影矩阵初始化 $A$；推理时以 $O(1)$ 状态循环步进，训练时则展开为定长全局卷积核 $\overline{K} = (C \overline{B}, C \overline{A} \overline{B}, \dots)$ 借快速傅里叶变换在 $O(N \log N)$ 内并行求解。然而静态时不变参数对所有词元施加均等衰减，无法按语义重要性主动筛选记忆。为此，Albert Gu 与 Tri Dao 提出选择性状态空间模型 Mamba（S6），将 $A$ 取为负对角阵，令步长 $\Delta_t = \text{Softplus}(W_\Delta x_t + b_\Delta)$、写入 $B_t = x_t W_B$ 与读取 $C_t = x_t W_C$ 全部动态依赖当前输入 $x_t$。遇到关键信息时大步长 $\Delta_t$ 令 $\overline{A}_t \to 0$ 重置旧状态并强力写入新词元，遇到无关噪声时小步长 $\Delta_t \to 0$ 令 $\overline{A}_t \to I$ 冻结隐状态长程透传。其数据流与交错混合骨干如下图所示。

![选择性状态空间模型 Mamba 的数据流与现代交错混合骨干架构。（a）输入动态生成步长 $\Delta_t$ 及读写投影 $B_t, C_t$，经零阶保持离散化后在训练期执行片上对数深度并行扫描、在解码期执行 $O(1)$ 状态递推；（b）按固定比例交错堆叠多数线性层与少数全注意力层。](fig/ssm_hybrid.svg){width=94%}

打破时不变性后全局卷积失效，Mamba 转而将扩展隐状态严格限制在片上高速缓存（SRAM）内融合计算，并利用一阶时变仿射递推 $h_t = \bar{a}_t h_{t-1} + u_t$（记为二元组 $p_t = (\bar{a}_t, u_t)$）的结合律实现并行前缀扫描。连续两步变换复合满足

$$(a_2, u_2) \circ (a_1, u_1) = (a_2 a_1, \; a_2 u_1 + u_2)$$

该二元算子严格满足结合律 $((p_3 \circ p_2) \circ p_1) = (p_3 \circ (p_2 \circ p_1))$，故可用对数深度树形扫描在 $O(\log N)$ 并行步内算出全部时刻隐状态；Mamba-2 进一步证明了状态空间对偶（SSD），将标量衰减状态空间统一为可直调张量核心的分块结构化半可分线性注意力。零阶保持离散化与并行扫描的纯 Python 教学实现如下所示（选自 `code/efficient_arch.py`）。

```python
def zoh_discretize_1d(x_seq, dt_seq, a_cont, b_seq):
    """对一维选择性状态空间通道执行零阶保持离散化，生成仿射递推对 (a_bar, u_bar)。"""
    pairs = []
    for x_t, dt, b_t in zip(x_seq, dt_seq, b_seq):
        a_bar = math.exp(dt * a_cont)
        b_bar = ((a_bar - 1.0) / a_cont) * b_t
        pairs.append((a_bar, b_bar * x_t))
    return pairs


def ssm_associative_op(left, right):
    """一阶线性递推的二元结合算子，先后施加 left=(a1, u1) 与 right=(a2, u2)。"""
    a1, u1 = left
    a2, u2 = right
    return (a2 * a1, a2 * u1 + u2)


def ssm_scan_parallel(pairs, c_seq):
    """用 Kogge-Stone 对数深度并行前缀扫描求解状态空间序列，摆脱逐步串行依赖。"""
    n = len(pairs)
    cur = list(pairs)
    stride = 1
    while stride < n:
        nxt = list(cur)
        for i in range(stride, n):
            nxt[i] = ssm_associative_op(cur[i - stride], cur[i])
        cur = nxt
        stride *= 2
    return [c_t * h_t for (_, h_t), c_t in zip(cur, c_seq)]
```

`code/test.py` 核验表明二元复合算子结合律误差精确为 $0.0$，并行扫描与串行递推的全序列最大误差仅为 $1.39 \times 10^{-17}$。

由于定长状态层（Mamba / Gated DeltaNet）具备零键值缓存增长与线性复杂度优势，而全注意力层（GQA / MLA）具备无损精确内容寻址优势，现代混合注意力架构（hybrid architecture，如 Jamba、Zamba 与采用 $3$ 比 $1$ 交错 Gated DeltaNet 和门控全注意力的 Qwen3-Next 等）按固定比例将多数线性层与少数全注意力层周期穿插，在削减四分之三以上键值缓存的同时完整保留了超长上下文大海捞针精度。此外，针对深层网络常与注意力汇聚相伴出现的极端激活离群值（activation outliers，个别通道幅值高出均值百倍而破坏低精度 `fp8` 量化与高学习率训练稳定），现代注意力层普遍对查询键施加逐头均方根归一化（QK-Norm），并在注意力输出后乘上输入依赖的逐元素门控支路 $Y_{\text{gated}} = \text{Attention}(Q, K, V) \odot \sigma(X W_G)$（门控注意力），赋予各头无需提取信息时直接输出零向量的自由度，从而消除了汇聚词元上的畸高激活尖峰。

## 稀疏混合专家模型与无损负载均衡

在前馈子层（占稠密层约 $8 d^2 / 12 d^2$ 参数），为打破总参数知识容量与单词元激活计算量的刚性线性绑定，稀疏门控混合专家模型（mixture of experts，简称 MoE）引入了条件计算机制[^moe-ref]。MoE 层用 $N_E$ 个并行独立前馈子网络 $\{E_1, \dots, E_{N_E}\}$ 替代单一稠密 FFN，由轻量级线性路由器算出第 $t$ 个词元隐向量 $u_t \in \mathbb{R}^d$ 对各专家的原始亲和度 $s_{i,t}$，仅激活得分前 $K$ 名集合 $\mathcal{K}_t = \text{Top-}K(\{s_{i,t}\})$（$K \ll N_E$）执行矩阵计算并加权汇总

$$y_t^{\text{MoE}} = \sum_{i \in \mathcal{K}_t} g_{i,t} E_i(u_t), \qquad g_{i,t} = \frac{s_{i,t}}{\sum_{j \in \mathcal{K}_t} s_{j,t}}$$

由此模型可将总参数量扩展至数千亿（如 DeepSeek-V3 总参数 $6710$ 亿），而单词元激活参数仅保持在 $370$ 亿级。

[^moe-ref]: 稀疏门控 MoE 与早期辅助损失见 Noam Shazeer 等人的《Outrageously Large Neural Networks》（ICLR 2017）及 William Fedus 等人的《Switch Transformers》（JMLR 2022）；细粒度加共享专家与无辅助损失动态偏置均衡见 Damai Dai 等人的《DeepSeekMoE》（ACL 2024）与 Lean Wang 等人的《Auxiliary-Loss-Free Load Balancing Strategy for Mixture-of-Experts》（2024）。

直接训练离散 Top-$K$ 门控极易引发路由坍塌（routing collapse），少数初期偶然占优的专家垄断非零反向梯度更新并越发受路由器偏爱，最终绝大多数专家饿死闲置。在分布式多卡部署中，为给静态分配的通信张量缓冲设上限，早期框架引入专家容量因子（capacity factor）截断超额流量，一旦负载严重偏斜，超出容量上限的词元只能直接跳过专家前馈计算（称为词元丢弃，token dropping）退化回残差直通，或者在无丢弃（dropless）动态块稀疏核函数中令持有热门专家的加速卡严重拥塞并拖慢全集群同步。传统方案（如 Switch Transformer）在主损失上叠加辅助负载均衡损失 $\mathcal{L}_{\text{aux}} = \alpha N_E \sum_{i=1}^{N_E} f_i P_i$（$f_i$ 为专家 $i$ 实际获配词元占比，$P_i$ 为全批次平均路由概率），在完全均匀分配 $f_i = P_i = 1 / N_E$ 时取得理论极小值 $\alpha$；但过大的惩罚系数 $\alpha$ 会产生强干扰梯度反向篡改门控加权乘数与底层语义表征，损伤语言建模困惑度。

为此，DeepSeek-V3 提出了无辅助损失动态偏置负载均衡策略（auxiliary-loss-free load balancing），其与细粒度共享专家结合的完整闭环如下图所示。

![细粒度加常驻共享专家架构与无辅助损失动态偏置负载均衡闭环。输入词元同时流经常驻共享专家组与按加偏置分数 $\text{Top-}K(s_{i,t} + b_i)$ 稀疏选路的细粒度路由专家组；门控加权仅使用原始无偏亲和度 $s_{i,t}$，偏置 $b_i$ 由批次词元计数闭环微调。](fig/moe_routing.svg){width=94%}

系统为每个路由专家维护不参与反向传播的标量偏置 $b_i$，仅在选路排序时按 $\text{Top-}K(\{s_{i,t} + b_i\})$ 决定入选集合 $\mathcal{K}_t$，而组合加权权重 $g_{i,t}$ 仍严格由原始无偏亲和度 $s_{i,t}$ 归一化算出。每训练步结束后统计各专家实际获配词元数 $c_i$ 并对比均值 $\bar{c}$，过载专家下调 $b_i \leftarrow b_i - \gamma$，欠载专家上调 $b_i \leftarrow b_i + \gamma$，在不引入任何梯度干扰的前提下实现了精准负载均衡。其纯 Python 教学实现如下所示（选自 `code/efficient_arch.py`）。

```python
def moe_route_bias_free(affinities, biases, top_k):
    """无辅助损失动态偏置 Top-K 路由，用加偏置分数选路，用原始亲和度归一化加权。"""
    ranked = sorted(
        range(len(affinities)),
        key=lambda idx: affinities[idx] + biases[idx],
        reverse=True,
    )
    chosen = ranked[:top_k]
    denom = sum(affinities[idx] for idx in chosen) + 1e-12
    weights = [affinities[idx] / denom for idx in chosen]
    return chosen, weights


def update_expert_biases(biases, token_counts, gamma=0.05):
    """依据各专家实际分配词元数与均值的偏差，按固定步长动态微调选路偏置。"""
    mean_load = sum(token_counts) / len(token_counts)
    new_biases = []
    for b, cnt in zip(biases, token_counts):
        if cnt > mean_load:
            new_biases.append(b - gamma)
        elif cnt < mean_load:
            new_biases.append(b + gamma)
        else:
            new_biases.append(b)
    return new_biases
```

在 `code/test.py` 的偏斜流量测试中，动态偏置在 $15$ 步内将最大专家与平均负载之比从 $4.00$ 收敛至完全均衡的 $1.00$，同时保持门控权重严格无偏归一化。

## 细粒度共享专家、潜空间路由与条件记忆

在专家内部组织上，早期“少而粗”的专家配置（如 Mixtral 8x7B 的 8 选 2）既受限于稀少的专家组合数（仅 $\binom{8}{2} = 28$ 种组合），又迫使各个隔离专家各自重复记忆通用语法与基础常识。DeepSeekMoE 与 Qwen3-MoE 等现代架构确立了细粒度专家拆分加常驻共享专家范式，一方面将单个专家中间维缩小至 $1 / m$ 并同步将总专家数与激活数放大 $m$ 倍，在总参数与激活算力完全不变的前提下，使组合表达空间从 $\binom{N_E}{K}$ 指数跃升至 $\binom{m N_E}{m K}$（例如从 $\binom{16}{2} = 120$ 种暴涨至 $m = 4$ 时的 $\binom{64}{8} \approx 4.42 \times 10^9$ 种）；另一方面从激活配额中剥离出 $N_s$（常取 $1$ 或 $2$）个无需路由竞争、对所有词元确定性全激活的常驻共享专家专职承载高频共性知识，让其余细粒度路由专家彻底卸下重复记忆包袱并向正交垂直专长充分分化。

针对细粒度高激活路数 $K$ 在分布式专家并行（第 8 章）中引发的全对全（All-to-All）跨节点通信压力，潜空间专家（Latent MoE）先在本地卡用共享下投影把 $d$ 维词元压入低维潜空间 $d_{\text{lat}} \ll d$，仅传输低维潜向量执行跨卡专家运算后再上投影还原，成倍压缩了跨机通信字节量。更进一步，条件记忆架构（conditional memory，如早期乘积键记忆层 PKM 及新近基于局部多元词组确定性多头哈希查表的 Engram 条件记忆模块）[^frontier-ref]把海量静态事实记忆从矩阵乘法专家中剥离出来，利用 $O(1)$ 哈希索引直接从可卸载至主机内存的亿级参数嵌入表中检索静态实体关联并经门控注入主干，让宝贵的加速器浮点算力专注于动态逻辑推演。

[^frontier-ref]: 乘积键记忆层见 Guillaume Lample 等人的《Large Memory Layers with Product Keys》（NeurIPS 2019），局部多元词组哈希查表条件记忆见新近 Engram 等可扩展查表架构工作；多词元预测、流形约束超连接与掩码扩散语言模型分别见 Fabian Gloeckle 等人的《Better & Faster Large Language Models via Multi-Token Prediction》（ICML 2024）、Defa Zhu 等人的《mHC, Manifold-Constrained Hyper-Connections》（2025）以及 Shen Nie 等人的《Large Language Diffusion Models》（2025）。

## 模型结构前沿与软硬件协同设计

在注意力与前馈子层之外，前沿架构还在监督目标、残差流拓扑、生成范式与硬件协同四个维度持续演进。

第一是多词元预测（multi-token prediction，简称 MTP）。针对传统单步下一词元预测易陷于局部短视的局限，现代因果顺序 MTP（如 DeepSeek-V3）在主干顶部串联 $D$ 个共享词嵌入与输出头的轻量预测模块，在每个位置 $t$ 同时监督未来连续词元 $x_{t+1 \dots t+1+D}$，既在预训练期加密了前瞻规划梯度，又能在推理期直接充当高接受率的投机解码（第 8 章）原生草稿头，使单次前向验证并行生成多个词元。

第二是流形约束超连接（manifold-constrained hyper-connections，简称 mHC）。为突破单通道残差主干的特征带宽瓶颈，超连接将残差拓宽为 $n$ 条（如 $n = 4$）并行残差流 $X_l \in \mathbb{R}^{n \times d}$ 并用 $n \times n$ 可学习矩阵跨流混合特征；为防止多层非恒等矩阵连乘破坏 Pre-Norm 恒等有界性而诱发深层信号爆炸，mHC 通过 Sinkhorn-Knopp 迭代投影将残差混合矩阵严格约束在行列和均为 $1$ 的非负双随机矩阵流形（伯克霍夫多面体）上，利用双随机矩阵谱范数不超 $1$ 且对乘法封闭的代数性质锁死了百层网络的数值稳定性。

第三是扩散语言模型（diffusion language models）。离散掩码扩散语言模型（如 MDLM、LLaDA）与半自回归块扩散模型摒弃严格从左到右逐词串行生成，通过前向随机掩码加噪与无因果掩码的双向 Transformer 迭代去噪，从全 `[MASK]` 序列出发在远少于序列长度的迭代步内全局并行生成整段文本，在双向约束满足与全局结构规划上展现出独特优势。

统观全节，现代大模型结构演进的核心主线正是算法结构与底层硬件系统的深度协同设计（algorithm-system co-design），关键协同映射归纳于下表。

| 结构设计维度 | 代表性算法机制 | 对接的底层硬件与系统瓶颈（第 7、8 章） | 核心协同收益 |
| --- | --- | --- | --- |
| 维度规整对齐 | $d_h \in \{64, 128, 256\}$，$d_{\text{ff}}$ 对齐 $128$ 或 $256$ 倍数 | 张量核心矩阵分块尺寸与片上共享内存合并对齐（7.4.2、7.4.5） | 消除尾块掩码浪费，持续跑满加速器峰值矩阵算力 |
| 键值与状态压缩 | GQA 头数整除张量并行度、MLA 矩阵吸收、线性与全注意力混合 | 高带宽显存（HBM）容量与极低计算访存比的解码带宽墙（7.4.6、第 8 章） | 成倍削减每步显存读取字节数，直接放大并发批大小与生成吞吐 |
| 块级稀疏对齐 | 64 词元连续分块动态筛选（NSA）且 GQA 组内共享块索引 | 片上高速缓存（SRAM）突发连续搬运与分块注意力融合核函数（7.4.6） | 规避零散随机访存带宽崩塌，将理论稀疏度兑现为真实墙钟加速 |
| 通信拓扑感知 | 节点限制专家路由、潜空间 MoE 压缩、无损偏置均衡、门控抑离群值 | 机内高速互联与跨机网络带宽落差、多卡同步等待及 `fp8` 量化动态范围（第 8 章） | 限制跨机分发节点上限、消除慢卡木桶等待并护航全流程低精度训练推理 |

例如 SwiGLU 中间维对齐 $256$ 倍数与 GQA 键值头数取二的幂次，直接确保了张量核心满载与多卡张量并行无冗余切分；DeepSeek-V3 限制每个词元最多路由至 $M = 4$ 台物理服务器节点，直接顺应了机内高速互联带宽远高于跨机网络的物理拓扑；而 QK-Norm 与门控注意力抹平激活离群值，则直接支撑了第 7 章与第 8 章中的全流程 `fp8` 低精度训练与量化推理服务。

## 本节核心问题参考解答

对应开篇学习目标中的四组核心问题，下面给出简明参考解答，供学完本小节后对照自检。

关于键值缓存核算、矩阵吸收与解耦旋转位置编码，批大小 $b$、长度 $N$、层数 $L$、元素字节数 $s$ 下，MHA 缓存为 $2 b s L n_h d_h N$，GQA 降至 $2 b s L n_{kv} d_h N$。MLA 将键值压入共享潜向量 $c_t^{KV} \in \mathbb{R}^{d_c}$，解码期把键上投影转置吸收进查询侧、把值上投影吸收进输出矩阵，直接在潜空间运算而免去显式解压；因标准 RoPE 会在查询与键投影间插入随相对距离变化的 $R_{t-j}$ 而阻断常数矩阵合并，MLA 拆分出不旋转的潜内容通道与全头共享的单头旋转位置键 $k_t^R \in \mathbb{R}^{d_h^R}$，将全模型缓存压缩至 $b s L (d_c + d_h^R) N$。

关于稀疏注意力与核化线性注意力，局部滑动窗口结合永久保留首部 $g$ 个汇聚词元稳住 Softmax 分母，以 $O(N(w+g)d)$ 复杂度支持流式推理但难以无损召回窗口外冷僻细节；原生稀疏注意力（NSA）按硬件对齐连续词元块融合粗粒度压缩、动态关键块选择与局部窗口以兑现实测加速。核化线性注意力利用非负映射 $\phi(\cdot)$ 将左结合改写为 $\phi(Q)(\phi(K)^\top V)$，训练降为 $O(N d d_h)$，解码化作固定 $d_h \times d_v$ 矩阵状态 $S_i = S_{i-1} + \phi(k_i)v_i^\top$ 的 $O(1)$ 更新，但因 $d_h$ 维空间正交基数量上限，在 $N \gg d_h$ 时无衰减叠加会产生串扰检索损耗。

关于门控增量法则、选择性状态空间与混合骨干，Gated DeltaNet 借 $S_t = \alpha_t S_{t-1}(I - \beta_t k_t k_t^\top) + \beta_t k_t v_t^\top$ 先定向擦除旧关联再写入新值，并用块内 WY 分解实现分块并行。Mamba 对连续方程实施零阶保持离散化，令 $\Delta_t, B_t, C_t$ 动态依赖输入 $x_t$ 以按内容重置或长程保持状态，训练时利用满足结合律的仿射复合算子 $(a_2, u_2) \circ (a_1, u_1) = (a_2 a_1, a_2 u_1 + u_2)$ 在片上缓存完成 $O(\log N)$ 并行前缀扫描。现代混合骨干按固定比例交错多数零键值缓存线性层与少数配门控及 QK-Norm 的全注意力层，兼顾低成本长程状态压缩与无损精确检索。

关于稀疏混合专家负载均衡与软硬件协同，细粒度专家拆分成倍扩大组合空间，常驻共享专家剥离共性知识；无辅助损失负载均衡仅在选路排序时用 $\text{Top-}K(s_{i,t} + b_i)$，加权仍用原始无偏 $s_{i,t}$，按批次负载偏差闭环微调 $b_i \mp \gamma$ 以消除梯度干扰。软硬件协同上，现代结构将维度对齐张量核心整数倍、以块连续稀疏与潜压缩提升计算访存比、用节点限制路由匹配机内与跨机带宽层级，并借多词元预测与双随机流形约束超连接兼顾投机解码加速与超深层训练稳定。

## 参考来源

- Noam Shazeer，Fast Transformer Decoding, One Write-Head is All You Need（arXiv 1911.02150，2019 年）与 Joshua Ainslie 等，GQA, Training Generalized Multi-Query Transformer Models from Multi-Head Checkpoints（EMNLP，2023 年），键值缓存带宽瓶颈、多查询与分组查询注意力机制
- DeepSeek-AI，DeepSeek-V2（arXiv 2405.04434，2024 年）与 DeepSeek-V3 Technical Report（arXiv 2412.19437，2024 年），多头潜注意力矩阵吸收与解耦旋转位置编码、细粒度共享专家 MoE、无辅助损失动态偏置均衡、节点限制路由与多词元预测
- Guangxuan Xiao 等，Efficient Streaming Language Models with Attention Sinks（ICLR，2024 年）与 Yuan 等，Native Sparse Attention, Hardware-Aligned and Natively Trainable Sparse Attention（arXiv 2502.11089，2025 年），注意力汇聚机理与硬件块对齐动态稀疏注意力
- Angelos Katharopoulos 等，Transformers are RNNs（ICML，2020 年）与 Songlin Yang 等，Gated Delta Networks, Improving Mamba2 with Delta Rule（ICLR，2025 年），核化线性注意力结合律改写、门控增量擦写规则与分块并行算法
- Albert Gu 与 Tri Dao，Mamba, Linear-Time Sequence Modeling with Selective State Spaces（arXiv 2312.00752，2023 年）与 Tri Dao、Albert Gu，Transformers are SSMs（ICML，2024 年），零阶保持离散化、选择性状态空间、片上并行关联扫描与状态空间对偶理论
- 斯坦福大学 CS336《Language Modeling from Scratch》公开课程讲义、Zihan Qiu 等，Gated Attention for Large Language Models（NeurIPS，2025 年）与 Defa Zhu 等，mHC, Manifold-Constrained Hyper-Connections（arXiv 2512.24880，2025 年），计算访存比核算、门控注意力抑制激活离群值与双随机流形约束超连接
