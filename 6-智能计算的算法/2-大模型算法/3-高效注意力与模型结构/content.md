# 高效注意力与模型结构

当大语言模型的上下文窗口从数千词元扩展至 $131072$（$128\text{K}$）乃至百万词元、总参数规模迈向数千亿量级时，由标准多头自注意力与稠密前馈网络堆叠而成的解码器架构同时撞上了两堵物理高墙。第一堵高墙位于自注意力子层，输入提示词并行求值的预填充阶段（prefill phase）需要对长度为 $N$ 的序列计算全对全词元相关性，其 $O(N^2 d)$ 浮点运算量随序列拉长迅速反超线性投影层并主导首词元延迟（time to first token，简称 TTFT，即接收请求到生成首个回复词元的等待时间）；逐词生成的自回归解码阶段（autoregressive decoding phase）每推进一步，都必须从片外高带宽内存（high bandwidth memory，简称 HBM，封装在加速芯片旁的大容量片外显存）流式读取全部历史词元的键值缓存（key-value cache，简称 KV 缓存），使并发批大小与词元间生成延迟（time per output token，简称 TPOT，即连续输出相邻词元的时间间隔）受困于显存容量与带宽。第二堵高墙位于前馈神经网络（feed-forward network，简称 FFN）子层，稠密连接强制每个词元激活全模型参数，将总知识容量与单词元激活算力刚性绑定。围绕算法与硬件的交叉口，现代大模型沿着压缩键值缓存体积、构建亚二次状态演化与引入稀疏条件路由三条主线重塑了骨干结构。

## 注意力的复杂度账本与键值头压缩

预填充阶段与自回归解码阶段具有截然不同的算力访存特征。设并发批处理大小为 $b$，解码器层数为 $L$，隐藏层总维度为 $d = n_h d_h$（查询头数为 $n_h$，单头维度为 $d_h$），上下文长度为 $N$，单个数值占用字节数为 $s$。在半精度浮点数（16-bit floating point，简称 FP16）或脑浮点数（brain floating point，简称 BF16，保留 8 位指数以兼顾宽动态范围）格式下 $s = 2$；在 8 位浮点数（8-bit floating point，简称 FP8）格式下 $s = 1$。

在预填充阶段，形状为 $b \times N \times d$ 的输入张量一次性就位。单层多头注意力（multi-head attention，简称 MHA）包含查询、键、值与输出四次 $d \times d$ 矩阵乘法（按一次乘加计两次浮点运算，共 $8 b N d^2$ 次浮点运算），以及 $n_h$ 个头在因果掩码下的缩放点积与加权聚合（下三角有效运算约 $2 b N^2 d$，无掩码全矩阵口径为 $4 b N^2 d$）。取 $d = 4096$，当 $N = 2048$ 时稠密投影（$1.37 \times 10^{11} b$）是注意力核（$3.44 \times 10^{10} b$）的 $4$ 倍；一旦 $N$ 增至 $131072$，注意力核（$1.41 \times 10^{14} b$）反超稠密投影（$8.79 \times 10^{12} b$）达 $16$ 倍。即便借助片上静态随机存取存储器（static random-access memory，简称 SRAM，核心内低延迟高带宽的小容量高速缓存）执行分块融合核函数免去 $N \times N$ 得分矩阵落盘，$O(N^2 d)$ 次浮点乘加依然随长度平方增长。

进入自回归解码阶段后，每步仅输入单个新词元 $x_t \in \mathbb{R}^{b \times 1 \times d}$，引擎将全部 $L$ 层历史键值常驻 HBM 构成键值缓存。标准 MHA 每层保存 $n_h$ 对宽为 $d_h$ 的键值向量，上下文达 $N$ 时全模型键值缓存总字节数为

$$M_{\text{KV}}^{\text{MHA}} = 2 \cdot b \cdot s \cdot L \cdot n_h \cdot d_h \cdot N$$

以 $L = 60$、$n_h = 128$、$d_h = 128$、$s = 2$ 核算，单请求每词元键值缓存达 $3932160$ 字节（$3.75\text{ MiB}$），单条 $N = 131072$ 长会话即需占用 $480\text{ GiB}$ 显存。更核心的矛盾在于跨请求复用差异，模型权重对同批次全部 $b$ 条请求共享，增大 $b$ 可线性抬升权重读取的计算访存比（arithmetic intensity，即每从 HBM 读取 1 字节数据所执行的浮点运算次数）；而不同用户的私有对话历史无法跨请求共享，增大 $b$ 会令键值缓存读取字节数同步膨胀 $b$ 倍。单层解码注意力执行约 $4 b N n_h d_h$ 次浮点运算并读取 $2 b s N n_h d_h$ 字节缓存，计算访存比恒为 $2 / s$（BF16 下仅 $1\text{ FLOP/Byte}$，远低于现代加速器 $150$ 至 $300\text{ FLOP/Byte}$ 的算力带宽拐点）。从结构源头成倍压缩每词元键值缓存体积，即可按相同比例同步释放并发容量与解码吞吐。

压缩键值缓存的直接途径是在保留 $n_h$ 个查询头的前提下缩减键值头数。多查询注意力（multi-query attention，简称 MQA）令整层共享唯一一对键值头（$n_{kv} = 1$），将缓存压至 $1 / n_h$，但在超大模型上易损失表征质量。分组查询注意力（grouped-query attention，简称 GQA）[^623-mqa-gqa]将 $n_h$ 个查询头均分为 $n_{kv}$ 组（$1 < n_{kv} < n_h$），每组 $g = n_h / n_{kv}$ 个查询头共享一对键值头（主流开源模型常取 $n_{kv} = 8$），将缓存降为 MHA 的 $n_{kv} / n_h$，单层投影参数量也从 $4 d^2$ 缩减至 $2 d^2 (1 + n_{kv} / n_h)$。已有 MHA 模型还可通过检查点升级续训（checkpoint uptraining，即转换既有预训练权重初始化新结构并补充少量语料续训的方法）迁移至 GQA，只需对组内 $g$ 个原始键值投影矩阵求算术平均并补充约 5% 预训练词元量续训即可平滑恢复精度。

[^623-mqa-gqa]: 多查询注意力见 Noam Shazeer 的《Fast Transformer Decoding, One Write-Head is All You Need》（arXiv:1911.02150，2019）；分组查询注意力与检查点升级续训见 Joshua Ainslie 等人的《GQA, Training Generalized Multi-Query Transformer Models from Multi-Head Checkpoints》（EMNLP 2023）。

![多头注意力 MHA、分组查询注意力 GQA 与多头潜注意力 MLA 的键值缓存演进对比，底部数值按 60 层、128 头、单头 128 维的 BF16 配置核算。](fig/gqa_mla_cache.svg){width=92%}

为保留全部 $n_h$ 个头独立键值子空间并获得更高压缩比，DeepSeek-V2 与 DeepSeek-V3 提出了多头潜注意力（multi-head latent attention，简称 MLA）[^623-mla]。MLA 先用下投影矩阵 $W^{DKV} \in \mathbb{R}^{d \times d_c}$（$d_c \ll n_h d_h$，常取 $512$）将输入 $x_t$ 压入共享潜向量 $c_t^{KV} = x_t W^{DKV} \in \mathbb{R}^{1 \times d_c}$；训练期第 $r$ 头经上投影矩阵 $W^{UK,(r)}, W^{UV,(r)} \in \mathbb{R}^{d_c \times d_h}$ 还原内容键 $k_t^{C,(r)} = c_t^{KV} W^{UK,(r)}$ 与内容值 $v_t^{C,(r)} = c_t^{KV} W^{UV,(r)}$（查询侧同样做低秩压缩以节省训练激活显存，合成内容查询记为 $q_t^{C,(r)} = x_t W^{Q,(r)}$）。

[^623-mla]: 多头潜注意力、推理期矩阵吸收与解耦旋转位置编码见 DeepSeek-AI 的《DeepSeek-V2》（arXiv:2405.04434，2024）与《DeepSeek-V3 Technical Report》（arXiv:2412.19437，2024）。

推理期 MLA 利用矩阵乘法结合律实施矩阵吸收（matrix absorption，即预先将固定解压上投影矩阵合并入相邻查询与输出权重矩阵的恒等代数变换）。暂略位置编码时，内容内积与加权输出可重排为

$$q_t^{C,(r)} \left(k_j^{C,(r)}\right)^\top = \underbrace{\left(x_t W^{Q,(r)} \left(W^{UK,(r)}\right)^\top\right)}_{\tilde{q}_t^{(r)} \in \mathbb{R}^{1 \times d_c}} \left(c_j^{KV}\right)^\top, \qquad o_t^{(r)} = \left(\sum_{j=1}^t \alpha_{t,j}^{(r)} c_j^{KV}\right) \underbrace{\left(W^{UV,(r)} W_O^{(r)}\right)}_{\widetilde{W}_O^{(r)}}$$

合并后引擎直接读取共享潜向量 $c_j^{KV}$ 而免去显式解压，且全部 $n_h$ 个吸收查询头 $\tilde{q}_t^{(r)}$ 在片上 SRAM 共同复用同一条 $c_j^{KV}$，使注意力内积的计算形态转化为高复用的单键值组矩阵向量乘，将解码期注意力的计算访存比从 $1\text{ FLOP/Byte}$ 抬升至数十倍以上，得以充分调动张量核心算力。若直接在内容查询与键上施加旋转位置编码（rotary position embedding，简称 RoPE，对特征对施加位置成比例正交旋转以编码相对距离的机制），两者间会插入随相对距离 $t - j$ 动态变化的旋转阵 $R_{t-j}$，阻断 $W^{Q,(r)}$ 与 $(W^{UK,(r)})^\top$ 的常数合并。MLA 因此采用解耦旋转位置编码（decoupled rotary position embedding，简称解耦 RoPE），如下图所示。

![多头潜注意力 MLA 在推理期的双通路数据流，内容通道将上投影矩阵吸收进查询与输出侧直读潜向量，解耦位置通道仅缓存单头旋转位置键。](fig/mla_absorption.svg){width=92%}

解耦 RoPE 在不旋转的潜空间内容通道旁增设低维位置通道（维度 $d_h^R$ 常取 $64$），各头生成旋转位置查询 $q_t^{R,(r)} \in \mathbb{R}^{1 \times d_h^R}$，键侧则全头共享单一旋转位置键 $k_j^R = \text{RoPE}(x_j W^{KR}, j) \in \mathbb{R}^{1 \times d_h^R}$，相加后得到总得分

$$s_{t,j}^{(r)} = \frac{\tilde{q}_t^{(r)} \left(c_j^{KV}\right)^\top + q_t^{R,(r)} \left(k_j^R\right)^\top}{\sqrt{d_h + d_h^R}}$$

单层每词元仅需缓存 $c_j^{KV}$ 与 $k_j^R$ 共 $d_c + d_h^R$ 个元素。下面的 Python 函数给出了单词元全层键值缓存字节核算以及 MLA 矩阵吸收与显式解压得分的等价对比。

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

在 $L = 60$、$n_h = 128$、$d_h = 128$、$s = 2$ 配置下，`kv_cache_bytes_per_token` 算得单词元缓存在 MHA、8 组 GQA 与 MLA（$d_c = 512, d_h^R = 64$）下分别为 $3932160$ 字节（$3.75\text{ MiB}$）、$245760$ 字节（$240\text{ KiB}$）与 $69120$ 字节（$67.5\text{ KiB}$），MLA 较 MHA 压缩达 $56.89$ 倍，使 $131072$ 词元会话缓存从 $480\text{ GiB}$ 降至 $8.44\text{ GiB}$；`mla_single_head_scores` 在 `absorb=True` 与 `absorb=False` 下的最大绝对误差仅为 $3.51 \times 10^{-17}$。

## 稀疏注意力与核化线性注意力

GQA 与 MLA 并未减少预填充阶段的 $O(N^2)$ 成对内积次数。为突破序列长度二次方开销，模型结构发展出剪裁连接图的稀疏注意力（sparse attention）与改写结合顺序的核化线性注意力（kernelized linear attention）两条路线。

在稀疏注意力路线中，滑动窗口注意力（sliding window attention，简称 SWA，如 Mistral 所用）限制位置 $i$ 仅关注最近 $w$ 个前驱词元，叠置 $L$ 层后感受野可接力扩张至 $L w$。但在长对话流式生成中，一旦将序列最开头的三四个起始词元滑出窗口，困惑度便急剧恶化。Guangxuan Xiao 等人揭示，由于 Softmax 强制可见位置概率和恒为 $1$，当查询无需提取上文信息时，模型在预训练中自发将富余概率质量集中投向全体位置可见的首部词元，称为注意力汇聚（attention sink）[^623-sink-nsa]。在窗口外永久保留首部 $g$ 个汇聚词元配合近邻 $w$ 个窗口词元，即可在 $O(N(w + g)d)$ 复杂度下保持流式生成稳定。

[^623-sink-nsa]: 注意力汇聚机理见 Guangxuan Xiao 等人的《Efficient Streaming Language Models with Attention Sinks》（ICLR 2024）；原生稀疏注意力见 Jingyang Yuan 等人的《Native Sparse Attention, Hardware-Aligned and Natively Trainable Sparse Attention》（arXiv:2502.11089，2025）。

固定窗口无法直接召回滑出窗口的远距冷僻事实，而单词元零散动态挑拣又会破坏 HBM 连续突发访存，难以送入张量核心（Tensor Core，加速器上专用于执行小矩阵块乘累加的硬件单元）。原生稀疏注意力（native sparse attention，简称 NSA）因此采用硬件连续块对齐的端到端可训练设计，如下图所示。

![汇聚词元加滑动窗口的静态因果稀疏掩码与原生稀疏注意力 NSA 按连续显存块并行融合粗筛、精选与局部窗口的三分支架构。](fig/sparse_attention_patterns.svg){width=92%}

NSA 将历史键值按固定连续块（如每块 $64$ 词元）切分，经门控融合三条并行分支，第一分支将各块池化压缩为块级摘要以扫描全局轮廓并生成粗筛分数；第二分支按粗筛分数动态选取前 $k$ 个关键原始块，并在同一 GQA 查询组内强制全部 $g$ 个查询头共享选中的块索引，使每次从 HBM 整块连续突发载入片上 SRAM 的键值块能被组内所有查询头一次性复用，从而契合张量核心的矩阵分块尺寸；第三分支用独立的小尺寸局部滑动窗口保障近邻语法连贯，防止局部强相关信号掩盖远距块选择梯度，最终将理论计算稀疏度转化为预填充与解码的双重实测墙钟加速。

核化线性注意力则通过可分解相似度核改写矩阵乘法结合律[^623-linear-delta]。标准注意力的指数项 $\exp(q_i^\top k_j / \sqrt{d_h})$ 将查询与键耦合在 $N \times N$ 矩阵内；改用逐分量非负特征映射 $\phi(\cdot) \colon \mathbb{R}^{d_h} \to \mathbb{R}_+^{d_h}$（如 $\phi(x) = \text{ELU}(x) + 1$）定义核函数 $K_\phi(q, k) = \phi(q)^\top \phi(k)$ 后，第 $i$ 步输出可提取公因子 $\phi(q_i)^\top$ 翻转为右结合形式

$$o_i = \frac{\sum_{j=1}^i \left(\phi(q_i)^\top \phi(k_j)\right) v_j^\top}{\sum_{j=1}^i \phi(q_i)^\top \phi(k_j)} = \frac{\phi(q_i)^\top \left(\sum_{j=1}^i \phi(k_j) v_j^\top\right)}{\phi(q_i)^\top \left(\sum_{j=1}^i \phi(k_j)\right)} = \frac{\phi(q_i)^\top S_i}{\phi(q_i)^\top z_i}$$

维护固定尺寸为 $d_h \times d_v$ 的状态矩阵 $S_i = S_{i-1} + \phi(k_i) v_i^\top$ 与归一化向量 $z_i = z_{i-1} + \phi(k_i)$，整层训练复杂度降为 $O(N d d_h)$，解码期则仅需常数 $O(1)$ 内存原地更新 $S_i$。下面的 Python 函数给出了非负特征映射与固定状态递推实现。

[^623-linear-delta]: 核化线性注意力见 Angelos Katharopoulos 等人的《Transformers are RNNs》（ICML 2020）；增量法则分块并行与门控增量网络见 Songlin Yang 等人的《Parallelizing Linear Transformers with the Delta Rule over Sequence Length》（NeurIPS 2024）与《Gated Delta Networks》（ICLR 2025）。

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

左结合二次求值与 `causal_linear_attn_recurrent` 的输出最大绝对误差仅为 $2.22 \times 10^{-16}$。不过在 $d_h$ 维空间内至多存在 $d_h$ 个相互正交的特征键向量，当 $N \gg d_h$ 时，无衰减叠加数万个外积必然引发子空间重叠串扰。为此，门控增量网络（gated delta network，简称 Gated DeltaNet）引入在线联想记忆的增量法则（delta rule），更新回路如下图所示。

![核化线性注意力的右结合固定状态递推与门控增量网络先沿当前键方向正交擦除旧冲突分量再写入新绑定残差的更新回路。](fig/linear_delta_state.svg){width=92%}

写入单位化键 $k_t$ 与新值 $v_t$ 前，模型可将状态矩阵 $S$ 视作从键空间映射到值空间的在线关联回归器，针对单步局部平方误差目标 $\mathcal{E}_t(S) = \frac{1}{2} \|S^\top k_t - v_t\|_2^2$ 执行一步学习率为 $\beta_t \in (0, 1)$ 的梯度下降修正，先读出旧预测 $k_t^\top S_{t-1}$ 并仅补充误差残差，再乘以标量衰减门 $\alpha_t \in (0, 1)$ 整体淡化过时记忆

$$S_t = \alpha_t S_{t-1} \left(I - \beta_t k_t k_t^\top\right) + \beta_t k_t v_t^\top$$

算子 $(I - \beta_t k_t k_t^\top)$ 在几何上构成沿当前键方向 $k_t$ 的定向正交收缩算子（$\beta_t = 1$ 时恰为正交投影擦除），每当同一个实体或代码变量被赋予新值时，它会先清空旧记忆矩阵在 $k_t$ 子空间上的陈旧绑定值再装入新值，因而在需要反复覆写变量状态的多查询关联召回（multi-query associative recall，简称 MQAR，检验长序列多组键值动态更新检索的基准任务）上大幅降低了检索串扰。训练期则采用分块并行（chunkwise parallelism）策略，将序列切为长度 $C = 64$ 的短块，在块内用紧凑 WY 低秩分解把逐步连乘积重组为张量核心分块矩阵乘并发求值，仅在跨块边界顺序传递状态矩阵。

## 状态空间模型与交错混合架构

源自连续控制论的状态空间模型（state space model，简称 SSM）从动力系统视角抵达了相通的选择性状态递推[^623-ssm-mamba]。单通道系统将连续输入 $x(\tau) \in \mathbb{R}$ 经 $M$ 维隐状态 $h(\tau) \in \mathbb{R}^M$ 至输出 $y(\tau) \in \mathbb{R}$ 建模为一阶常微分方程 $h'(\tau) = A h(\tau) + B x(\tau)$ 与 $y(\tau) = C h(\tau)$。引入正值采样步长 $\Delta > 0$ 并施加零阶保持（zero-order hold，简称 ZOH，假设输入在单步采样区间内保持恒定从而积分求得精确离散系数的方法），即得离散状态方程

$$h_t = \overline{A} h_{t-1} + \overline{B} x_t, \qquad y_t = C h_t, \qquad \overline{A} = \exp(\Delta A), \quad \overline{B} = (\Delta A)^{-1} \left(\exp(\Delta A) - I\right) \Delta B$$

早期结构化状态空间序列模型（structured state space sequence model，简称 S4）遵循线性时不变（linear time-invariant，简称 LTI）假设，令 $(A, B, C, \Delta)$ 与输入内容无关并用 HiPPO 多项式投影矩阵初始化 $A$；解码期以 $O(1)$ 步进，训练期展开为全局因果卷积核 $\overline{K} = (C \overline{B}, C \overline{A} \overline{B}, \dots)$ 借快速傅里叶变换（fast Fourier transform，简称 FFT）在 $O(N \log N)$ 内并行求值。然而静态时不变系数对所有词元施加均等衰减，无法按语义重要性筛选记忆。选择性状态空间模型（selective state space model，代表架构为 Mamba，又称 S6）因此将 $A$ 取为负对角阵，令步长 $\Delta_t = \text{Softplus}(W_\Delta x_t + b_\Delta)$、写入 $B_t = x_t W_B$ 与读取 $C_t = x_t W_C$ 全部动态依赖当前输入 $x_t$。遇到关键语义时大步长 $\Delta_t$ 令 $\overline{A}_t \to 0$ 清空旧状态并强力写入新词元；遇到无关填充词时小步长 $\Delta_t \to 0$ 令 $\overline{A}_t \to I$ 冻结隐状态长程透传。

[^623-ssm-mamba]: S4、Mamba 与状态空间对偶 SSD 见 Albert Gu 等人的《Efficiently Modeling Long Sequences with Structured State Spaces》（ICLR 2022）、Albert Gu 与 Tri Dao 的《Mamba》（arXiv:2312.00752，2023）及《Transformers are SSMs》（ICML 2024）。

打破时不变性后 FFT 卷积不再适用，Mamba 将扩展隐状态严格限制在片上 SRAM 内融合更新，并借助并行关联前缀扫描（parallel associative prefix scan，利用满足结合律的二元算子将串行前缀递推化为 $O(\log N)$ 深度并行树形规约的算法）实现高效并行训练，如下图所示。

![选择性状态空间 Mamba 的输入依赖零阶保持离散化流水线，以及跨度倍增的对数深度并行关联前缀扫描规约树。](fig/mamba_parallel_scan.svg){width=92%}

将单通道一阶时变仿射递推 $h_t = \bar{a}_t h_{t-1} + u_t$ 表示为二元组 $p_t = (\bar{a}_t, u_t)$，先后施加 $p_1 = (a_1, u_1)$ 与 $p_2 = (a_2, u_2)$ 的复合算子定义为

$$(a_2, u_2) \circ (a_1, u_1) = (a_2 a_1, \; a_2 u_1 + u_2)$$

展开即可验证 $((p_3 \circ p_2) \circ p_1)$ 与 $(p_3 \circ (p_2 \circ p_1))$ 恒等于 $(a_3 a_2 a_1, a_3 a_2 u_1 + a_3 u_2 + u_3)$，严格满足结合律，故按跨度倍增仅需 $\lceil \log_2 N \rceil$ 轮并行步即可算出全序列隐状态。Mamba-2 进一步证明了状态空间对偶（state space duality，简称 SSD），揭示标量衰减状态空间与结构化半可分线性注意力数学等价，可直接调用张量核心分块矩阵乘训练。下面的 Python 代码实现了单通道零阶保持离散化、结合算子与对数深度并行扫描。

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

在 19 步动态步长序列测试中，`ssm_associative_op` 结合律误差精确为 $0.0$，`ssm_scan_parallel` 与逐步串行递推的最大绝对偏差仅为 $1.39 \times 10^{-17}$。

定长状态层（Gated DeltaNet、Mamba）拥有零键值缓存与线性算力优势，但在跨数十万词元原字照抄任意随机串时受制于固定字节状态的信息容量上限；全注意力层（GQA、MLA）则拥有无损精确内容寻址能力。现代长上下文模型（如 Jamba 与采用 3 比 1 混排 Gated DeltaNet 和全注意力的 Qwen3-Next）因此采用交错混合架构（hybrid architecture）[^623-hybrid-gated]，如下图所示。

[^623-hybrid-gated]: 交错混合骨干见 Lieber 等人的《Jamba》（2024）与 Qwen3-Next 架构实践；门控注意力抑制激活离群值见 Zihan Qiu 等人的《Gated Attention for Large Language Models》（NeurIPS 2025）。

![按 3 比 1 交错堆叠零缓存线性状态层与门控全注意力层的现代混合骨干，右侧展示抑制汇聚离群值的 QK-Norm 与逐元素门控支路。](fig/hybrid_gated_backbone.svg){width=92%}

按 3 比 1 周期穿插可直接免去全网四分之三层级的键值缓存，同时凭少数全注意力层保障大海捞针无损召回。此外，针对深层注意力常随汇聚词元出现的激活离群值（activation outliers，个别特征通道幅值超出均值百倍而破坏 FP8 低精度量化动态范围与高学习率稳定性的异常尖峰），现代全注意力层一方面在旋转编码前施加查询键均方根归一化（query-key root mean square normalization，简称 QK-Norm），另一方面在注意力输出后逐元素乘以输入依赖的门控支路 $Y_{\text{gated}} = \text{Attention}(Q, K, V) \odot \sigma(X W_G)$ 构成门控注意力（gated attention），允许无需提取上文的头直接输出零向量，从源头消除了汇聚词元上的极端激活尖峰。

## 细粒度混合专家与无损负载均衡

在前馈子层（占标准稠密块约三分之二参数），为解耦总知识容量与单词元激活算力，稀疏门控混合专家模型（mixture of experts，简称 MoE）[^623-moe-balance]用 $N_E$ 个独立并行专家前馈子网络 $\{E_1, \dots, E_{N_E}\}$ 替代单一稠密 FFN。轻量路由器计算第 $t$ 个词元隐向量 $u_t \in \mathbb{R}^d$ 对各专家的亲和度 $s_{i,t}$，仅激活得分前 $K$ 名集合 $\mathcal{K}_t = \text{Top-}K(\{s_{i,t}\})$（$K \ll N_E$）并加权求和

$$y_t^{\text{MoE}} = \sum_{i \in \mathcal{K}_t} g_{i,t} E_i(u_t), \qquad g_{i,t} = \frac{s_{i,t}}{\sum_{j \in \mathcal{K}_t} s_{j,t}}$$

由此 DeepSeek-V3 等模型可将总参数扩展至 $6710$ 亿，而每词元仅激活 $370$ 亿参数。

[^623-moe-balance]: 稀疏门控 MoE 与辅助损失见 Noam Shazeer 等人的《Outrageously Large Neural Networks》（ICLR 2017）与 William Fedus 等人的《Switch Transformers》（JMLR 2022）；细粒度共享专家与无辅助损失动态偏置均衡见 Damai Dai 等人的《DeepSeekMoE》（ACL 2024）与 Lean Wang 等人的《Auxiliary-Loss-Free Load Balancing Strategy for Mixture-of-Experts》（arXiv:2408.15664，2024）。

直接训练离散 Top-$K$ 门控极易诱发路由坍塌（routing collapse），初期偶然占优的少数专家垄断非零反向梯度而越发受偏爱，其余绝大多数专家彻底闲置。在分布式部署中，若按预设专家容量因子（capacity factor，单专家缓冲队列上限相对于均匀负载均值的倍率）截断超额流量，溢出词元只能跳过专家计算造成词元丢弃（token dropping）；若采用无丢弃核函数，热门专家所在加速卡则会造成严峻的多卡同步阻塞。传统方案在主损失上叠加辅助负载均衡损失 $\mathcal{L}_{\text{aux}} = \alpha N_E \sum_{i=1}^{N_E} f_i P_i$（$f_i$ 为专家 $i$ 获配词元比例，$P_i$ 为批次平均路由概率，完全均匀时取极小值 $\alpha$），但过大的系数 $\alpha$ 会注入非语义干扰梯度而损伤语言建模困惑度。

为此，现代架构将细粒度专家拆分（fine-grained expert segmentation）、常驻共享专家（shared experts）与无辅助损失负载均衡（auxiliary-loss-free load balancing）结合为统一闭环，如下图所示。

![细粒度拆分加常驻共享专家的混合专家数据通路，路由器按加偏置分数选路、按原始亲和度加权并由批次负载统计闭环微调偏置。](fig/moe_bias_free_routing.svg){width=92%}

细粒度拆分将单专家中间维缩小至 $1 / m$ 并同步将专家总数与激活数放大 $m$ 倍，在总参数与激活算力不变的前提下，使组合数从 $\binom{N_E}{K}$ 跃升至 $\binom{m N_E}{m K}$（如 16 选 2 的 $120$ 种在 $m = 4$ 化为 64 选 8 后跃升至约 $4.43 \times 10^9$ 种）；同时划出 $N_s$ 个对全部词元确定性激活的常驻共享专家承载高频共性知识，促使路由专家向正交专长深度分化。无辅助损失均衡则为每个路由专家维护不参与反向传播的标量偏置 $b_i$，仅在选路排序时按 $\text{Top-}K(\{s_{i,t} + b_i\})$ 确定激活集合 $\mathcal{K}_t$，前向门控权重 $g_{i,t}$ 仍完全由原始无偏亲和度 $s_{i,t}$ 归一化算出。每训练步结束后统计各专家实际获配词元数 $c_i$ 并对比均值 $\bar{c}$，过载者下调 $b_i \leftarrow b_i - \gamma$，欠载者上调 $b_i \leftarrow b_i + \gamma$。下面的 Python 函数展示了这一无偏加权与闭环调偏逻辑。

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

在 8 专家 Top-2、64 词元显著偏向头两个热门专家的偏斜测试中，步长 $\gamma = 0.03$ 的偏置闭环在 15 步内便将最大专家负载与均值之比从 $4.00$ 收敛至完全均衡的 $1.00$，且全程零梯度干扰。

## 模型结构前沿与软硬件协同设计

围绕通信、记忆、监督目标、残差流与生成范式，前沿大模型结构还在五个方向持续拓展[^623-frontier-codesign]。

[^623-frontier-codesign]: 条件记忆层见 Guillaume Lample 等人的《Large Memory Layers with Product Keys》（NeurIPS 2019）与多元词组哈希查表条件记忆研究；多词元预测见 Fabian Gloeckle 等人的《Better & Faster Large Language Models via Multi-Token Prediction》（ICML 2024）；流形约束超连接见 Defa Zhu 等人的《mHC, Manifold-Constrained Hyper-Connections》（arXiv:2512.24880，2025）；掩码扩散语言模型见 Shen Nie 等人的《Large Language Diffusion Models》（arXiv:2502.09992，2025）。

针对高激活路数 $K$ 在分布式专家并行中引发的全对全通信（All-to-All communication，各加速卡按选路目标交叉收发词元向量的集合通信操作）带宽压力，潜空间混合专家（latent mixture of experts，简称 Latent MoE）先在本地卡用共享下投影把词元压至低维潜空间 $d_{\text{lat}} \ll d$ 再跨机分发计算，成倍削减了网络通信字节数。更进一步，条件记忆（conditional memory，如乘积键记忆层 product-key memory，简称 PKM，以及基于局部多元词组多头哈希查表的 Engram 模块）利用 $O(1)$ 稀疏索引将海量静态实体关联检索剥离至可卸载于主机内存的大容量嵌入表中，使加速器矩阵算力专注于动态逻辑推演。

在训练目标与残差拓扑上，多词元预测（multi-token prediction，简称 MTP）在主干顶部串联 $D$ 个共享嵌入与输出头的轻量因果预测模块，在位置 $t$ 同步监督未来连续词元 $x_{t+1 \dots t+1+D}$，既加密了预训练前瞻梯度，又能在推理期直接充当投机解码原生高接受率草稿头。流形约束超连接（manifold-constrained hyper-connections，简称 mHC）将单路残差拓宽为 $n$ 条并行残差流 $X_l \in \mathbb{R}^{n \times d}$，通过 Sinkhorn-Knopp 迭代把跨流混合矩阵投影至行列和恒为 $1$ 的非负双随机矩阵流形上，借助双随机矩阵乘法封闭且谱范数不超过 $1$ 的性质严格约束了百层网络的数值稳定性。而在生成范式上，扩散语言模型（diffusion language models，简称 DLM，如掩码扩散模型 LLaDA 与半自回归块扩散模型）通过前向随机掩码加噪与双向注意力迭代去噪，在远少于序列长度的步数内并行产出整段文本，在双向约束满足与全局结构规划上展现出独特潜力。

统观全节，现代大模型结构演进贯穿着算法结构与底层硬件系统的深度协同设计，核心对应关系总结如下表。

| 结构设计维度 | 代表性算法机制 | 对接的底层硬件与系统瓶颈 | 核心协同收益 |
| --- | --- | --- | --- |
| 矩阵维度规整对齐 | 单头维度 $d_h \in \{64, 128, 256\}$，前馈中间维对齐 $128$ 或 $256$ 倍数 | 张量核心矩阵分块尺寸与片上共享内存合并访存边界 | 消除尾块填充浪费，充分利用加速器峰值矩阵算力 |
| 键值与状态压缩 | GQA 头数取 $2$ 的幂次、MLA 矩阵吸收、3 比 1 线性与全注意力交错骨干 | HBM 容量上限、张量并行整除切分及解码低计算访存比带宽墙 | 数十倍削减每步显存读取字节数，同步放大并发批大小与生成吞吐 |
| 硬件连续块级稀疏 | 原生稀疏注意力 NSA 按 $64$ 词元连续块粗筛精选并在 GQA 组内共享块索引 | HBM 突发连续传输特性与片上 SRAM 分块融合核函数 | 规避零散随机访存带宽骤降，将理论稀疏度兑现为真实墙钟加速 |
| 互联拓扑与低比特友好 | 节点限制专家路由、Latent MoE 压缩、无损偏置均衡、QK-Norm 与门控注意力 | 机内高速互联同跨机网络带宽落差、多卡同步阻塞及 FP8 动态范围 | 限制跨机分发节点上限、消除慢卡等待并支撑全流程 FP8 训练与量化推理 |

例如 GQA 取 $8$ 个键值头可直接被 $8$ 卡张量并行无冗余整除切分；DeepSeek-V3 在 $256$ 选 $8$ 路由中施加节点限制路由，先按各服务器节点上得分最高的专家汇总节点级亲和度，强制每个词元至多只能发往 $M = 4$ 台物理服务器节点并在节点内通过高带宽机内互联分发给具体专家，直接顺应了机内互联带宽远高于跨机网络的物理层级；而 QK-Norm、门控注意力与双随机流形约束超连接对激活幅值及残差混合谱范数的代数约束，则直接护航了全流程 FP8 低比特计算。奠定了高效的预训练骨干架构之后，6.2.4 与 6.2.5 将进一步探讨监督微调、参数高效微调与强化学习后训练对齐，而本小节涉及的分块注意力核函数、键值缓存调度、专家并行与投机解码系统实现将在第 7 章与第 8 章深入展开。

## 参考来源

| 类别 | 来源文献或课程 | 对应核心机制 |
| --- | --- | --- |
| 键值头共享 | Noam Shazeer《Fast Transformer Decoding, One Write-Head is All You Need》（arXiv:1911.02150，2019）；Joshua Ainslie 等《GQA, Training Generalized Multi-Query Transformer Models from Multi-Head Checkpoints》（EMNLP 2023） | 解码键值缓存计算访存比瓶颈、多查询注意力 MQA、分组查询注意力 GQA 与检查点升级续训 |
| 潜注意力与专家协同 | DeepSeek-AI《DeepSeek-V2》（arXiv:2405.04434，2024）、《DeepSeek-V3 Technical Report》（arXiv:2412.19437，2024）；Damai Dai 等《DeepSeekMoE》（ACL 2024）；Lean Wang 等《Auxiliary-Loss-Free Load Balancing Strategy for Mixture-of-Experts》（arXiv:2408.15664，2024） | 多头潜注意力 MLA 矩阵吸收与解耦旋转位置编码、细粒度加常驻共享专家、无辅助损失动态偏置均衡、节点限制路由与多词元预测 MTP |
| 稀疏注意力 | Guangxuan Xiao 等《Efficient Streaming Language Models with Attention Sinks》（ICLR 2024）；Jingyang Yuan 等《Native Sparse Attention, Hardware-Aligned and Natively Trainable Sparse Attention》（arXiv:2502.11089，2025） | 注意力汇聚槽机理、流式滑动窗口生成与硬件连续块对齐的原生稀疏注意力 NSA |
| 线性注意力与增量法则 | Angelos Katharopoulos 等《Transformers are RNNs, Fast Autoregressive Transformers with Linear Attention》（ICML 2020）；Songlin Yang 等《Parallelizing Linear Transformers with the Delta Rule over Sequence Length》（NeurIPS 2024）、《Gated Delta Networks, Improving Mamba2 with Delta Rule》（ICLR 2025） | 核特征映射结合律改写、固定状态矩阵递推、门控增量正交擦写更新与分块并行 WY 分解训练 |
| 状态空间模型 | Albert Gu、Karan Goel、Christopher Ré《Efficiently Modeling Long Sequences with Structured State Spaces》（ICLR 2022）；Albert Gu、Tri Dao《Mamba, Linear-Time Sequence Modeling with Selective State Spaces》（arXiv:2312.00752，2023）；Tri Dao、Albert Gu《Transformers are SSMs》（ICML 2024） | 零阶保持离散化、结构化状态空间 S4、选择性状态空间 Mamba 片上并行关联前缀扫描与状态空间对偶 SSD |
| 门控与前沿结构 | 斯坦福大学 CS336《Language Modeling from Scratch》公开课程讲义；Zihan Qiu 等《Gated Attention for Large Language Models》（NeurIPS 2025）；Guillaume Lample 等《Large Memory Layers with Product Keys》（NeurIPS 2019）；Fabian Gloeckle 等《Better & Faster Large Language Models via Multi-Token Prediction》（ICML 2024）；Defa Zhu 等《mHC, Manifold-Constrained Hyper-Connections》（arXiv:2512.24880，2025）；Shen Nie 等《Large Language Diffusion Models》（arXiv:2502.09992，2025） | 预填充与解码硬件账本、门控注意力抑制激活离群值、条件记忆层、双随机流形约束超连接与掩码扩散语言模型 |
