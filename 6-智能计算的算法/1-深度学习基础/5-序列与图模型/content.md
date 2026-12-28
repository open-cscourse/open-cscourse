# 序列与图模型

在 6.1.2 与 6.1.4 中，多层感知机适用于维度固定的平坦特征向量，卷积神经网络则依托二维规则网格的局部性与平移等变性提取视觉特征。然而现实智能计算中还有两大类核心数据无法直接装入定长向量或规则网格。第一大类是自然语言、语音波形与高频传感器读数等序列数据（sequential data），样本长度动态可变，且当前语义往往依赖数十乃至数百步之前的远距上下文，定长全连接层无法适配可变长度，局部滑动卷积又受制于有限感受野。第二大类是分子化学键、社交引文网及电商用户与商品交互网等非欧几里得图结构数据（non-Euclidean graph data），各节点邻居数量不等且无固定空间方位，无法定义平移卷积核。本小节系统阐述深度学习如何沿时间轴共享转移权重建立循环序列模型，又如何将局部聚合推广至任意拓扑邻域建立图神经网络与深度推荐模型。

在展开推导前，先明确本小节与后续章节的边界分工。本小节聚焦循环神经网络（recurrent neural network，简称 RNN）、门控循环机制、序列到序列（sequence-to-sequence，简称 Seq2Seq）早期软对齐注意力、消息传递图神经网络（graph neural network，简称 GNN）及稀疏嵌入推荐模型的算法机理与梯度特性；完全抛弃循环骨架、依靠全局自注意力实现序列并行训练的 Transformer 将在 6.2.1 专门介绍，而图形处理器（GPU）与分布式系统针对注意力分块核函数、稀疏图算子及大嵌入表随机访存的硬件加速则留待第 7 章与第 8 章剖析。本小节按“循环状态与时间反向传播—门控记忆与软对齐序列映射—消息传递图网络与稀疏嵌入推荐”三步推进，整体逻辑如下图所示。

![本小节的逻辑结构导图。从定长全连接与规则卷积难以建模变长因果序列与任意非欧拓扑图的问题起点出发，依次剖析循环网络与时间反向传播、门控记忆与软对齐序列到序列架构，以及消息传递图神经网络与稀疏嵌入深度推荐模型。](fig/roadmap.svg){width=94%}

全节第一部分将从变长序列的自回归概率分解与离散符号的稠密词嵌入出发，推导跨时间步共享权重的简单循环神经网络递推方程、双向与多层堆叠形态；随后展开随时间反向传播的时间链式求导、小批量填充掩码与截断反向传播策略，从雅可比矩阵连乘与循环权重谱半径严格解释长序列梯度消失和梯度爆炸的成因及全局梯度范数裁剪机制，并结合时间卷积网络对比指明时间步串行依赖阻碍加速器序列维并行计算的系统瓶颈。

第二部分将转向门控循环机制与变长序列映射架构。该部分将拆解长短期记忆网络如何利用线性累加细胞状态与遗忘门、输入门、输出门建立受控恒等梯度通路以维系长程记忆，对比门控循环单元的参数精简策略及多门融合单次矩阵乘法的系统优化；在此基础上介绍编码器—解码器架构、教师强制训练与束搜索解码，阐明单一定长上下文向量的信息瓶颈如何催生动态检索源序列记忆库的软对齐注意力机制。

第三部分将把深度学习推广至非欧几里得图结构与工业级推荐系统。该部分将界定图矩阵表示在节点重编号下的置换不变性与置换等变性约束，建立“聚合邻居—更新自身”的消息传递通用框架，推导加自环对称归一化图卷积网络、邻居采样归纳图网络与图注意力网络的传播方程，并从低通平滑算子幂次收敛解释深层图网络的过平滑难题；最后阐述现代推荐系统如何将用户与物品二部交互图映射为高基数稀疏嵌入表查找与双塔、特征交叉网络，揭示其受限于内存容量与随机访存带宽的计算特征。

读完本小节，读者应当能够写出循环神经网络递推方程与随时间反向传播的雅可比连乘表达式，解释循环权重谱半径引发梯度消失与爆炸的机理并运用全局梯度范数裁剪；能够说明门控循环单元凭借加性记忆通路缓解长程遗忘的原理，以及软对齐注意力破除定长上下文瓶颈并通向自注意力的演进逻辑；能够区分图神经网络的置换等变性与置换不变性，推导对称归一化图卷积公式并解释深层过平滑现象，同时归纳稀疏嵌入推荐模型在结构与访存上的核心特征（正文末尾附有简明参考解答，供学完对照自检）。

## 序列建模、词嵌入与循环神经网络

设长度为 $T$ 的观测序列为 $(x_1, x_2, \dots, x_T)$，不同样本的 $T$ 可自由变化。依据概率乘法链式法则，任意序列的联合概率分布可严格分解为各时间步给定历史前缀下的条件概率连乘积

$$P(x_1, x_2, \dots, x_T) = \prod_{t=1}^{T} P(x_t \mid x_1, x_2, \dots, x_{t-1})$$

这种依时间次序根据既有前文预测下一观测的范式称为自回归序列建模（autoregressive sequence modeling）。在词表为 $\mathcal{V}$ 的语言模型（language model）中，常用困惑度（perplexity，简称 PPL）衡量分布拟合质量，定义为测试序列平均每步交叉熵损失的指数

$$\operatorname{PPL}(x_1, \dots, x_T) = \exp\!\left(-\frac{1}{T} \sum_{t=1}^{T} \ln P_\theta(x_t \mid x_1, \dots, x_{t-1})\right)$$

困惑度对应每个位置预测下一词元（token）时的平均有效分支不确定数，在大小为 $|\mathcal{V}|$ 的词表上均匀盲猜时困惑度等于 $|\mathcal{V}|$，预测越精准则越逼近理想下界 $1$。

离散词元进入神经网络前须先转换为连续向量。若直接用维度等于 $|\mathcal{V}|$ 的独热向量（one-hot vector）$e_w \in \{0, 1\}^{|\mathcal{V}|}$ 表示编号为 $w$ 的词元，不仅输入极端高维稀疏，且任意两异词独热向量的内积恒为零，无法表达词义相似性。序列模型统一在输入端设置可学习的词嵌入矩阵（word embedding matrix）$E \in \mathbb{R}^{|\mathcal{V}| \times d_x}$（$d_x \ll |\mathcal{V}|$），令 $x_t = E^\top e_{w_t}$，在底层执行时直接退化为按整数下标读取矩阵 $E$ 的第 $w_t$ 行稠密向量。训练中语境相似的词元收到相近梯度，在低维连续嵌入空间内自发聚拢[^word2vec-note]。

[^word2vec-note]: Tomas Mikolov 等人于 2013 年提出的 Word2Vec 与 Jeffrey Pennington 等人提出的 GloVe 证实，基于局部窗口共现自监督目标学习的稠密词嵌入不仅使近义词余弦相似度高度接近，还在向量空间呈现出近似线性的语义类比平移关系。

面对变长输入向量序列 $(x_1, \dots, x_T)$（$x_t \in \mathbb{R}^{d_x}$），传统 $n$ 元语法（$n$-gram）假定当前词仅依赖前 $n - 1$ 个词，无法跨越固定窗口且条件概率表随 $n$ 指数膨胀。Jeffrey Elman 于 1990 年确立的简单循环神经网络（Elman RNN）在内部维护固定维度的连续隐藏状态（hidden state）$h_t \in \mathbb{R}^{d_h}$，在每个时间步 $t$ 融合上一时刻状态 $h_{t-1}$ 与当步输入 $x_t$，通过全序列共享的权重矩阵递推更新并输出对数几率 $o_t \in \mathbb{R}^{d_o}$

$$h_t = \tanh(W_{hh} h_{t-1} + W_{xh} x_t + b_h), \qquad o_t = W_{ho} h_t + b_o$$

其中初态一般置零 $h_0 = \mathbf{0}$，$W_{xh} \in \mathbb{R}^{d_h \times d_x}$、$W_{hh} \in \mathbb{R}^{d_h \times d_h}$ 与 $W_{ho} \in \mathbb{R}^{d_o \times d_h}$ 分别为输入投影、跨步状态转移与输出读出矩阵，有界激活 $\tanh \in (-1, 1)$ 防止隐藏激活在多步累加后无限发散。跨时间步权重共享使参数总量固定为 $d_h d_x + d_h^2 + d_o d_h + d_h + d_o$，彻底独立于序列长度 $T$，同时赋予特征提取时间位置平移泛化性。

围绕不同任务需求，基础循环层可拓展为双向与多层形态。自回归生成与实时流式识别不能偷看未来输入，须采用从左向右的单向因果递推；而在命名实体识别或整句分类等完整序列已知的离线任务中，双向循环神经网络（bidirectional RNN，简称 BiRNN）并行维护前向状态链 $\overrightarrow{h}_t$（$1 \to T$）与独立权重的后向状态链 $\overleftarrow{h}_t$（$T \to 1$），逐位置拼接 $h_t = [\overrightarrow{h}_t; \overleftarrow{h}_t] \in \mathbb{R}^{2 d_h}$ 以融合双向上下文。沿深度方向继续堆叠 $L$ 层则构成深层循环网络，令第 $l$ 层状态 $h_t^{(l)}$ 同时接收同层历史状态 $h_{t-1}^{(l)}$ 与下层当步输出 $h_t^{(l-1)}$。

## 随时间反向传播与长程梯度病态

将带自环的循环单元沿时间步 $t = 1, \dots, T$ 展开（unroll），便得到一张深度为 $T$、各层共享相同权重的前馈有向无环计算图。沿展开图反方向应用链式法则求取损失对初始状态与共享权重的偏导，即为随时间反向传播（backpropagation through time，简称 BPTT）[^bptt-origin]，其前向依赖与反向梯度连乘结构如下图所示。

[^bptt-origin]: Paul Werbos 于 1990 年系统整理了 BPTT 算法，将同一共享参数在各时间步的重复调用视作多元复合函数的并行支路，按全导数法则将所有时间步上的局部参数梯度累加求和。

![循环神经网络折叠图与按时间步展开的前向串行依赖链（蓝实线）及反向 BPTT 雅可比连乘梯度链（红虚线）。单步状态转移雅可比矩阵在长跨度上的连乘决定了梯度随时间距离呈指数级衰减或暴涨。](fig/rnn_bptt.svg){width=94%}

设整条序列总损失为 $\mathcal{L} = \sum_{t=1}^{T} \mathcal{L}_t(o_t, y_t)$，记激活前线性项 $a_k = W_{hh} h_{k-1} + W_{xh} x_k + b_h$。由于第 $k$ 步使用 $W_{hh}$ 更新出的状态 $h_k = \tanh(a_k)$ 会依次传导影响后续所有时刻 $t \ge k$ 的损失 $\mathcal{L}_t$，按全导数法则，总损失关于 $W_{hh}$ 的梯度等于全体目标时刻 $t$ 回溯至各历史发生步 $k \le t$ 的链式项总和

$$\frac{\partial \mathcal{L}}{\partial W_{hh}} = \sum_{t=1}^{T} \sum_{k=1}^{t} \left(\frac{\partial \mathcal{L}_t}{\partial h_t} \frac{\partial h_t}{\partial h_k}\right)^\top \operatorname{diag}(1 - h_k^2) \, h_{k-1}^\top$$

其中末端状态对历史状态的跨步雅可比矩阵（Jacobian matrix）$\frac{\partial h_t}{\partial h_k}$ 等于中间 $t - k$ 个单步状态转移雅可比矩阵 $J_\tau = \frac{\partial h_\tau}{\partial h_{\tau-1}}$ 的顺序连乘

$$\frac{\partial h_t}{\partial h_k} = \prod_{\tau = k + 1}^{t} \frac{\partial h_\tau}{\partial h_{\tau - 1}} = \prod_{\tau = k + 1}^{t} \operatorname{diag}(1 - h_\tau^2) \, W_{hh}$$

因激活导数满足 $1 - h_{\tau, i}^2 \in (0, 1]$，对角阵谱范数恒不超过 $1$。由范数次乘性，长跨度连乘呈现出两极分化的指数病态[^bengio-1994]。第一种是梯度消失（vanishing gradients），若循环矩阵最大奇异值 $\sigma_{\max}(W_{hh}) < 1$ 或神经元落入 $\tanh$ 饱和区使单步雅可比范数上界 $\|J_\tau\|_2 \le \gamma < 1$，跨越 $t - k$ 步的远距梯度便以 $\gamma^{t - k}$ 指数衰减趋零（例如 $\gamma = 0.5$ 回传 $30$ 步即缩小至 $0.5^{29} \approx 1.86 \times 10^{-9}$）。此时总参数梯度虽非全零，却完全被 $t - k \le 3$ 的近期短距项主导，远距误差信号湮没于浮点舍入噪声，模型无法习得长程语法关联。第二种是梯度爆炸（exploding gradients），在线性非饱和区（$\operatorname{diag}(1 - h_\tau^2) \approx I$）连乘近似退化为矩阵幂 $W_{hh}^{t - k}$，若 $W_{hh}$ 的谱半径（最大特征值模）$\rho(W_{hh}) > 1$（如 $1.32$），仅回传 $30$ 步梯度便放大数千倍，跨百步时直接数值溢出为 `NaN` 或引发参数悬崖式剧烈跳变。

[^bengio-1994]: Yoshua Bengio 等人于 1994 年从动力系统吸引子稳定性严格证明，标准非线性循环网络要对输入微扰稳健地保持离散历史状态，其跨时间步雅可比连乘范数必然随跨度呈指数衰减。

针对梯度爆炸，工程上标配开销极低的全局梯度范数裁剪（gradient norm clipping）。设全体参数总梯度向量为 $g$，预设二范数上限为 $\tau > 0$，一旦检测到 $\|g\|_2 > \tau$，便按比例将整个梯度向量统一缩放回半径为 $\tau$ 的球面上

$$g \leftarrow \min\!\left(1, \frac{\tau}{\|g\|_2 + \epsilon}\right) g$$

按全局二范数缩放严格保持了梯度向量的余弦下降方向不变，仅截断越过陡峭损失悬崖时的过大步长；而梯度消失因远距信号已低于浮点噪声，事后放大无济于事，必须依靠门控加性结构改造前向通路。配套代码 `code/seq_graph_ops.py`（完整验证见 `code/test.py`）用纯 Python 标准库定量对比了 $30$ 步跨度下简单循环单元的梯度消失（衰减比 $1.03 \times 10^{-9}$）、爆炸（放大比 $2.10 \times 10^3$）与带遗忘门加性记忆单元的稳健保持（$0.98^{29} \approx 0.5566$），同时核验了范数裁剪，如下所示。

```python
def rnn_vs_gated_bptt_norm(xs, W_hh, w_xh, forget_gate=None):
    """对比普通 Elman 循环单元与带遗忘门加性记忆单元经 T 步反向传播后的首步状态梯度范数。"""
    dim = len(w_xh)
    h = [0.0] * dim
    states = []
    for x_t in xs:
        if forget_gate is None:
            h = [
                math.tanh(sum(W_hh[i][j] * h[j] for j in range(dim)) + w_xh[i] * x_t)
                for i in range(dim)
            ]
        else:
            cand = [math.tanh(w_xh[i] * x_t) for i in range(dim)]
            h = [forget_gate * h[i] + (1.0 - forget_gate) * cand[i] for i in range(dim)]
        states.append(h)
    # 设末端时刻损失为 L_T = 0.5 * ||h_T||_2^2，则末端梯度 dL_T / dh_T = h_T
    grad = list(states[-1])
    grad_hT_norm = math.sqrt(sum(g * g for g in grad)) + 1e-30
    for t in range(len(xs) - 1, 0, -1):
        if forget_gate is None:
            local = [(1.0 - states[t][i] ** 2) * grad[i] for i in range(dim)]
            grad = [sum(W_hh[i][j] * local[i] for i in range(dim)) for j in range(dim)]
        else:
            grad = [forget_gate * g for g in grad]
    grad_h1_norm = math.sqrt(sum(g * g for g in grad))
    return grad_h1_norm, grad_h1_norm / grad_hT_norm


def clip_grad_l2_norm(grads, max_norm, eps=1e-12):
    """按全局二范数上限 max_norm 等比例缩放梯度向量，抑制梯度爆炸且保持下降方向不变。"""
    total_norm = math.sqrt(sum(g * g for g in grads))
    scale = min(1.0, max_norm / (total_norm + eps))
    clipped = [g * scale for g in grads]
    return clipped, total_norm
```

在训练系统实现中还需关注三项关键机制。第一是变长小批量填充与掩码，同批不同长度句子需在尾部补齐 `<pad>` 拼成 $B \times T_{\max} \times d_x$ 规整张量，并乘以二值掩码屏蔽填充位的虚假损失与状态更新（配合按长度分桶采样减少填充浪费）。第二是截断随时间反向传播（truncated backpropagation through time，简称 TBPTT），因完整 BPTT 须在加速器显存中驻留全部 $T$ 步中间激活，面对万词长流时会将序列切为定长窗口 $K$，前向跨窗口延续隐藏状态，反向则在窗口边界切断计算图以限制显存与延迟。第三是时间维串行依赖瓶颈，由于 $h_t$ 严格依赖 $h_{t-1}$ 的输出，训练期必须在时间维顺序执行 $T$ 步，无法将整条序列同时铺展到数千个加速器核心上并行算完。虽然采用因果一维卷积加按层指数递增空洞率的时间卷积网络（temporal convolutional network，简称 TCN）可在训练期实现时间维全并行并将感受野扩至 $\mathcal{O}(2^L)$，但其滤波权重与感受野固定，无法根据内容动态寻址任意远距上下文。

## 门控循环单元的长程记忆通路

与 6.1.4 中 ResNet 利用恒等残差加法化解深层连乘退化异曲同工，Sepp Hochreiter 与 Jürgen Schmidhuber 于 1997 年提出、Felix Gers 等人于 2000 年引入遗忘门完善的长短期记忆网络（long short-term memory，简称 LSTM），在短期隐藏状态 $h_t$ 之外专门开辟了一条仅做逐元素线性缩放与加法累加的记忆细胞状态（cell state）$c_t \in \mathbb{R}^{d_h}$[^lstm-origin]，其内部结构如下图所示。

[^lstm-origin]: 原始 1997 年 LSTM 论文将线性自环记忆通道称为恒定误差旋转木马（CEC），自环系数固定为 $1$；2000 年引入可微遗忘门 $f_t$ 后，网络才获得在连续无界序列流中主动擦除过期状态的控制机制。

![长短期记忆网络（LSTM）内部加性记忆传送带与三门控数据通路（左），以及门控循环单元（GRU）的双门精简结构与多门单次稠密矩阵乘融合优化（右）。顶部绿色细胞状态通路免去了反复穿越非线性压缩函数与稠密矩阵乘法的连乘损耗。](fig/lstm_cell.svg){width=94%}

在时刻 $t$，LSTM 利用 Sigmoid 函数 $\sigma(z) \in (0, 1)$ 构造遗忘门 $f_t$、输入门 $i_t$ 与输出门 $o_t$ 三组连续软开关，并用 $\tanh$ 提取候选记忆 $\tilde{c}_t$，完整更新方程为

$$\begin{aligned}
f_t &= \sigma(W_{xf} x_t + W_{hf} h_{t-1} + b_f), \qquad i_t = \sigma(W_{xi} x_t + W_{hi} h_{t-1} + b_i) \\
o_t &= \sigma(W_{xo} x_t + W_{ho} h_{t-1} + b_o), \qquad \tilde{c}_t = \tanh(W_{xc} x_t + W_{hc} h_{t-1} + b_c) \\
c_t &= f_t \odot c_{t-1} + i_t \odot \tilde{c}_t, \qquad\qquad h_t = o_t \odot \tanh(c_t)
\end{aligned}$$

其中 $\odot$ 为逐元素乘积。遗忘门 $f_t$ 控制旧细胞记忆 $c_{t-1}$ 各维的保留比例，输入门 $i_t$ 控制新候选特征 $\tilde{c}_t$ 的写入强度，输出门 $o_t$ 则决定当前长期记忆中有哪些维度对外暴露给当步预测与下步门控控制器 $h_t$。分析沿细胞状态传送带直接回传的主干偏导，因 $c_{t-1}$ 未左乘稠密矩阵也未套入饱和非线性函数，主干雅可比即为对角阵 $\operatorname{diag}(f_t)$。只要关键记忆维上的 $f_{t, j}$ 打开至接近 $1$（训练初常将偏置 $b_f$ 初始化为 $1.0$ 以默认偏向保留），即便回传百步，主干梯度系数 $\prod_{\tau=k+1}^t f_{\tau, j}$ 依然维持在 $\mathcal{O}(1)$ 量级，遇到无关区段又能随时令 $f_{t, j} \to 0$ 清空陈旧干扰。

LSTM 的四组仿射变换使参数量达到简单循环层的 $4$ 倍，即 $4 d_h (d_x + d_h + 1)$。Kyunghyun Cho 等人于 2014 年提出的门控循环单元（gated recurrent unit，简称 GRU）取消独立细胞状态 $c_t$ 与输出门，仅保留更新门 $z_t$ 与重置门 $r_t$

$$\begin{aligned}
z_t &= \sigma(W_{xz} x_t + W_{hz} h_{t-1} + b_z), \qquad r_t = \sigma(W_{xr} x_t + W_{hr} h_{t-1} + b_r) \\
\tilde{h}_t &= \tanh\!\left(W_{xh} x_t + W_{hh} (r_t \odot h_{t-1}) + b_h\right), \qquad h_t = (1 - z_t) \odot h_{t-1} + z_t \odot \tilde{h}_t
\end{aligned}$$

更新门 $z_t$ 通过凸组合同时联动历史保留与新候选写入（$z_{t, j} \to 0$ 时实现恒等直通），将参数量缩减四分之一至 $3 d_h (d_x + d_h + 1)$。在底层算子实现上，由于 LSTM 的四组门（或 GRU 的前两组门）共享同一拼接输入 $[x_t; h_{t-1}]$，高性能算子库统一将多组权重纵向拼接为宽度 $4 d_h$ 的大矩阵，每步仅发射单次通用矩阵乘法（GEMM）配合片上融合逐元素激活核函数，显著提升算术强度并削减核启动次数。

## 序列到序列架构与早期软对齐注意力

在机器翻译、文本摘要与语音转写等任务中，源序列 $X = (x_1, \dots, x_{T_x})$ 与目标序列 $Y = (y_1, \dots, y_{T_y})$ 长度均动态可变且无固定逐位对应关系。Ilya Sutskever 等人与 Kyunghyun Cho 等人于 2014 年确立的编码器—解码器序列到序列（Seq2Seq）架构串联两个门控循环网络，编码器（encoder）依次读取源序列并将全句语义浓缩进最末步隐藏状态 $c = h_{T_x}^{\text{enc}}$，解码器（decoder）以 $c$ 为初态自回归地逐词建模条件概率

$$P(y_1, \dots, y_{T_y} \mid x_1, \dots, x_{T_x}) = \prod_{t=1}^{T_y} P(y_t \mid y_1, \dots, y_{t-1}, c)$$

直至输出结束符 `<eos>`。训练期通常采用教师强制（teacher forcing），无论解码器上一步预测结果如何，下一步输入一律喂入真实标签词 $y_{t-1}^\star$ 以稳定并加速收敛；但推理期只能将模型自身预测词 $\hat{y}_{t-1}$ 回填作输入，训练与推理前缀分布的落差称为曝光偏差（exposure bias）。在解码搜索上，穷举 $|\mathcal{V}|^{T_y}$ 空间不可行，单步只取最大概率词的贪心解码又易陷入局部次优，因此普遍采用束搜索（beam search），每步仅保留累计对数概率（常除以长度惩罚因子 $T_y^\alpha$）最高的前 $B_{\text{beam}}$ 条候选前缀，将搜索复杂度控制在 $\mathcal{O}(T_y B_{\text{beam}} |\mathcal{V}|)$。

然而，将任意长度的源句强行挤压进固定维度的单一末态向量 $c \in \mathbb{R}^{d_h}$ 构成了严重的信息容量瓶颈，当源句超过二三十词时，句首早期信息被反复覆盖而导致长句翻译精度急剧跌落。Dzmitry Bahdanau 等人于 2015 年提出的软对齐注意力机制（soft-alignment attention）彻底解开了这一束缚[^attn-origin]，令编码器保留全部 $T_x$ 个位置的编码状态 $(h_1^{\text{enc}}, \dots, h_{T_x}^{\text{enc}})$ 作为显存记忆库；解码器在第 $t$ 步以当前状态 $h_t^{\text{dec}}$ 为查询信号，逐一与各源状态 $h_s^{\text{enc}}$ 计算相关性分数 $e_{t, s}$，经 Softmax 归一化后动态加权合成专属上下文向量 $c_t$

$$\alpha_{t, s} = \frac{\exp(e_{t, s})}{\sum_{s'=1}^{T_x} \exp(e_{t, s'})}, \qquad c_t = \sum_{s=1}^{T_x} \alpha_{t, s} h_s^{\text{enc}}$$

从定长瓶颈 Seq2Seq 到软对齐注意力动态检索的数据流演进如下图所示。

[^attn-origin]: Dzmitry Bahdanau 等人（2015 年）率先为 Seq2Seq 引入多层感知机加性软对齐注意力；同年 Minh-Thang Luong 等人提出硬件批量矩阵乘亲和性更高的乘性点积与双线性注意力打分机制。

![从定长上下文向量瓶颈 Seq2Seq（左）到软对齐注意力动态寻址（右）的演进对照。注意力机制保留全部源编码状态作为显存记忆库，使每个解码步都能以 $\mathcal{O}(1)$ 路径长度直接按相关性提取源句任意远距位置的特征。](fig/seq2seq_attn.svg){width=94%}

按打分函数形式划分，Bahdanau 加性注意力采用单隐层前馈网络 $e_{t, s} = v_a^\top \tanh(W_q h_t^{\text{dec}} + W_k h_s^{\text{enc}})$，Luong 乘性点积注意力则直接取向量内积 $e_{t, s} = (h_t^{\text{dec}})^\top h_s^{\text{enc}}$（批量计算时可归约为单次高吞吐矩阵乘法，省去逐对广播激活的显存开销）。配套代码 `code/seq_graph_ops.py` 中的 `luong_dot_attention` 函数演示了点积打分、数值稳定 Softmax 与动态上下文汇聚逻辑，如下所示。

```python
def luong_dot_attention(dec_h, enc_states):
    """使用解码状态查询全部源编码状态，经数值稳定 Softmax 加权生成动态上下文向量。"""
    scores = [sum(d * e for d, e in zip(dec_h, h_s)) for h_s in enc_states]
    m = max(scores)
    exps = [math.exp(s - m) for s in scores]
    denom = sum(exps)
    weights = [v / denom for v in exps]
    dim = len(dec_h)
    context = [
        sum(weights[s] * enc_states[s][k] for s in range(len(enc_states)))
        for k in range(dim)
    ]
    return context, weights
```

软对齐注意力不仅消除了定长向量容量瓶颈，还将源序列任意位置到解码步的梯度回传路径缩短为 $\mathcal{O}(1)$ 直连捷径。既然点积软寻址可在一步之内汇聚任意远距特征，进一步把编码器与解码器底部阻碍并行训练的串行循环骨架彻底抽掉、让序列内部各词元直接彼此做点积注意力交互并叠加位置编码，便自然演进为 6.2.1 即将介绍的 Transformer 自注意力（self-attention）架构。

## 图结构置换对称性与消息传递图神经网络

一维序列与二维图像均属于局部邻域大小和方位固定的欧几里得规则域数据，而分子结构、芯片网表、交通路网与知识图谱则天然组织为任意拓扑的图（graph）$G = (V, E)$，包含 $N = |V|$ 个节点与边集 $E \subseteq V \times V$，计算机中表示为节点特征矩阵 $X \in \mathbb{R}^{N \times d}$、邻接矩阵（adjacency matrix）$A \in \{0, 1\}^{N \times N}$ 以及对角度矩阵 $D = \operatorname{diag}(d_1, \dots, d_N)$（其中 $d_i = \sum_j A_{ij}$）。

图的矩阵表示依赖人为任意选定的节点编号顺序。设 $P \in \{0, 1\}^{N \times N}$ 为任意置换矩阵（$P^\top P = I$），将节点按 $P$ 重新编号后特征矩阵变为 $P X$，邻接矩阵同步重排为 $P A P^\top$，但图的物理拓扑毫无改变。合法的图学习算子必须严格遵循这一对称约束，对整图分类回归任务满足输出与编号无关的置换不变性（permutation invariance），对逐节点表征图层满足输出行随输入同步换位的置换等变性（permutation equivariance）

$$f(P X, P A P^\top) = f(X, A), \qquad F(P X, P A P^\top) = P \, F(X, A)$$

将多层置换等变图层与末端的对称全局读出汇聚（如全图节点特征求和或求均值）组合，即可自然得到整图置换不变模型。Justin Gilmer 等人将空间与谱域图算子统一提炼为消息传递神经网络（message passing neural network，简称 MPNN）框架[^mpnn-gcn]，令每个节点 $v_i$ 在第 $l$ 层依次执行对称邻居消息聚合与自身状态更新

$$m_i^{(l)} = \operatorname{AGGREGATE}^{(l)}\!\left(\left\{\!\!\left\{ \psi^{(l)}(h_i^{(l)}, h_j^{(l)}, e_{ij}) \;\middle|\; v_j \in \mathcal{N}(v_i) \right\}\!\!\right\}\right), \qquad h_i^{(l+1)} = \operatorname{UPDATE}^{(l)}\!\left(h_i^{(l)}, m_i^{(l)}\right)$$

只要 $\operatorname{AGGREGATE}$ 选用求和、均值、最大值或注意力加权和等与邻居输入顺序无关的集合函数，且全图共享更新参数，单层映射就严格满足置换等变性，堆叠 $K$ 层后每个节点的感受野即覆盖 $K$ 跳子图邻域。图消息传递计算树与稀疏嵌入推荐模型的对照如下图所示。

[^mpnn-gcn]: 谱图卷积局部化由 Michaël Defferrard 等人的切比雪夫网络（ChebNet，2016 年）及 Thomas N. Kipf 与 Max Welling 的图卷积网络（GCN，2017 年）奠定，Justin Gilmer 等人同年将其统一归纳为消息传递神经网络（MPNN）框架。

![非欧几里得拓扑图上的两跳置换等变消息传递聚合计算树（左），以及现代工业推荐系统中高基数稀疏嵌入表随机查表与双塔、特征交叉打分架构（右）。两类模型在底层执行时均表现出显著的不规则稀疏内存访问特征。](fig/gnn_recsys.svg){width=94%}

最具代表性的基础算子是 Thomas Kipf 与 Max Welling 提出的图卷积网络（graph convolutional network，简称 GCN）。若直接采用朴素邻接求和 $A H^{(l)} W^{(l)}$，一来对角无自环会丢失节点自身原有特征，须先加单位阵引入自环 $\tilde{A} = A + I$（对应自环度 $\tilde{D}_{ii} = \tilde{d}_i = d_i + 1$）；二来幂律图中大度枢纽节点与小度边缘节点的激活幅值会相差数个数量级。采用双侧对称度归一化 $\hat{A} = \tilde{D}^{-1/2}\tilde{A}\tilde{D}^{-1/2}$（等价于对称归一化图拉普拉斯 $L_{\text{sym}} = I - D^{-1/2} A D^{-1/2}$ 上一阶切比雪夫谱滤波器的重整化近似），使边 $(i, j)$ 的权重取 $1 / \sqrt{\tilde{d}_i \tilde{d}_j}$，既消除大度接收节点的数值爆炸，又压低超级大度公共邻居广播的泛化噪声，导出紧凑传播方程

$$H^{(l+1)} = \sigma\!\left(\tilde{D}^{-1/2} \tilde{A} \tilde{D}^{-1/2} H^{(l)} W^{(l)}\right)$$

配套代码 `code/seq_graph_ops.py` 中的 `gcn_layer_forward` 实现了该算子，并在 `code/test.py` 中验证任意节点重排下的置换等变误差小于 $10^{-16}$，如下所示。

```python
def gcn_layer_forward(adj, features, weights, use_relu=True):
    """执行加自环对称归一化图卷积前向传播 H_out = sigma(D_tilde^{-1/2} A_tilde D_tilde^{-1/2} H W)。"""
    n_nodes = len(adj)
    in_dim, out_dim = len(weights), len(weights[0])
    a_tilde = [
        [adj[i][j] + (1.0 if i == j else 0.0) for j in range(n_nodes)]
        for i in range(n_nodes)
    ]
    inv_sqrt_deg = [1.0 / math.sqrt(sum(row)) for row in a_tilde]
    agg = [[0.0] * in_dim for _ in range(n_nodes)]
    for i in range(n_nodes):
        for j in range(n_nodes):
            if a_tilde[i][j] != 0.0:
                norm_w = a_tilde[i][j] * inv_sqrt_deg[i] * inv_sqrt_deg[j]
                for k in range(in_dim):
                    agg[i][k] += norm_w * features[j][k]
    out = [[0.0] * out_dim for _ in range(n_nodes)]
    for i in range(n_nodes):
        for c in range(out_dim):
            val = sum(agg[i][k] * weights[k][c] for k in range(in_dim))
            out[i][c] = (val if val > 0.0 else 0.0) if use_relu else val
    return out
```

针对全图直推式 GCN 难以装入十亿节点动态图及静态边权无法区分邻居重要性的局限，后续演化出两类核心扩展。第一类是 William L. Hamilton 等人提出的采样归纳网络 GraphSAGE，逐跳随机均匀采样固定数量邻居控制计算树规模，并将自身特征与邻居聚合结果显式拼接投影 $h_i^{(l+1)} = \sigma(W^{(l)} [h_i^{(l)}; \operatorname{AGG}(\{h_j^{(l)}\})])$，支持超大图小批量训练及未见新节点的实时归纳推理；第二类是 Petar Veličković 等人提出的图注意力网络（graph attention network，简称 GAT），在局部自环邻域内按节点特征动态打分归一化 $\alpha_{ij} = \operatorname{softmax}_{j \in \mathcal{N}(v_i) \cup \{v_i\}}(\operatorname{LeakyReLU}(a^\top [W h_i \| W h_j]))$ 加权汇聚邻居，自适应强化关键语义边并抑制噪声连接。

## 过平滑瓶颈与稀疏嵌入深度推荐模型

与可堆叠上百层的卷积残差网络不同，朴素 GCN 或 GAT 通常在 $2$ 至 $4$ 层取得最佳效果，继续堆叠至数十层反而导致分类精度严重退化，其根源在于过平滑（over-smoothing）现象[^oversmoothing-ref]。传播算子 $\hat{A} = \tilde{D}^{-1/2}\tilde{A}\tilde{D}^{-1/2}$ 本质是谱半径严格为 $1$ 的低通邻域平均滤波器；在连通非二部无向图上，除最大特征值 $\lambda_1 = 1$（对应特征向量 $u_1 \propto (\sqrt{\tilde{d}_1}, \dots, \sqrt{\tilde{d}_N})^\top$）外，其余特征值模均严格小于 $1$。连续堆叠 $L$ 层时，携带节点判别差异的高频与中频分量以 $\max_{k \ge 2}|\lambda_k|^L$ 的指数速率归零，$\hat{A}^L$ 收敛向秩一投影 $u_1 u_1^\top$，致使连通图内所有节点的表示向量趋于共线而丧失分类边界。配套代码中的 `node_feature_variance` 度量了全体节点特征围绕全图质心的平均平方离散度，测试中经 $4$ 层与 $20$ 层传播后离散度从 $1.4696$ 单调塌缩至 $3.52 \times 10^{-3}$ 与 $1.02 \times 10^{-3}$，如下所示。深层图网络需结合混入初始输入特征 $H^{(0)}$ 的跨层跳跃残差（如 GCNII、Jumping Knowledge）、随机丢边（DropEdge）或层间方差保持归一化来抑制过平滑。

[^oversmoothing-ref]: Qimai Li 等人（2018 年）首次从对称归一化拉普拉斯算子的低通滤波与马尔可夫平稳分布角度严格证明了深层图卷积网络的节点表征过平滑收敛性质。

```python
def node_feature_variance(features):
    """计算全图所有节点表示向量围绕全图质心的平均平方二范数离散度。"""
    n_nodes, dim = len(features), len(features[0])
    mean_vec = [sum(features[i][k] for i in range(n_nodes)) / n_nodes for k in range(dim)]
    return sum(
        sum((features[i][k] - mean_vec[k]) ** 2 for k in range(dim))
        for i in range(n_nodes)
    ) / n_nodes
```

图学习与序列建模交汇的最大工业负载是互联网搜索、电商与信息流背后的深度推荐系统（deep recommender system）。数亿用户与数千万物品间的点击购买行为天然构成一张庞大的用户—物品二部交互图，协同过滤（collaborative filtering）本质上便是预测该二部图上的潜在连接（如 LightGCN 直接在二部图上执行多层无非线性邻域聚合以强化协同信号）。与连续像素网格不同，工业推荐输入包含数十至上百个高基数稀疏类别特征域（如亿级 `user_id`、千万级 `item_id` 与历史行为序列）。模型为每个类别域配置一张巨型嵌入表（embedding table）$E_m \in \mathbb{R}^{V_m \times d}$，经按行查表（lookup）与序列池化把高维稀疏标识转换为低维稠密嵌入向量。

为在十毫秒延迟内从千万级商品库筛选推荐，工业系统普遍采用“双塔粗筛召回与特征交叉精排”两级流水。粗筛召回采用双塔模型（two-tower model），将用户侧与物品侧特征分别送入解耦的用户塔和物品塔多层感知机编码为 $e_u, e_i \in \mathbb{R}^{d'}$，以内积 $\hat{y}_{u, i} = \langle e_u, e_i \rangle$ 打分；因其双侧塔顶前无交叉，全库候选物品向量 $e_i$ 可离线预计算并建入近似最近邻（ANN）向量索引，线上仅需算一次用户塔即可毫秒级检索。配套代码中的 `two_tower_recommend_score` 演示了多域稀疏嵌入查表汇聚与双塔内积打分流程，如下所示。

```python
def two_tower_recommend_score(emb_tables, user_fields, item_fields, W_user, W_item):
    """对高基数稀疏类别特征执行嵌入表查找池化，经用户塔与物品塔映射后计算内积推荐得分。"""
    emb_dim = len(W_user)
    out_dim = len(W_user[0])
    u_raw = [0.0] * emb_dim
    for tbl_name, cat_id in user_fields:
        row = emb_tables[tbl_name][cat_id]
        u_raw = [a + b for a, b in zip(u_raw, row)]
    v_raw = [0.0] * emb_dim
    for tbl_name, cat_id in item_fields:
        row = emb_tables[tbl_name][cat_id]
        v_raw = [a + b for a, b in zip(v_raw, row)]
    e_u = [max(0.0, sum(u_raw[k] * W_user[k][c] for k in range(emb_dim))) for c in range(out_dim)]
    e_i = [max(0.0, sum(v_raw[k] * W_item[k][c] for k in range(emb_dim))) for c in range(out_dim)]
    score = sum(a * b for a, b in zip(e_u, e_i))
    return score, e_u, e_i
```

面对召回的数百件候选物品，精排模型（如结合线性记忆与深度泛化的 Wide & Deep、融入因子分解机的 DeepFM 及工业基准模型 DLRM[^dlrm-ref]）则在底层查出各域嵌入后立即执行成对点积等显式低阶特征交叉，再连同连续特征送入顶层多层感知机预估精细点击率。从计算机系统视角审视，图神经网络的稀疏邻接边聚合与推荐系统数百吉字节乃至太字节级嵌入表的跨行随机查表，算术强度均极低（每读一字节内存不足一次浮点乘加）且空间局部性极差，属于典型的内存容量与随机访存带宽受限负载，直接驱动了第 7 章与第 8 章中的异构分级嵌入缓存及分布式嵌入分片全互连通信技术；而在序列建模主线上，本小节引入的软对齐注意力即将在 6.2.1 演进为全并行 Transformer 自注意力架构。

[^dlrm-ref]: Maxim Naumov 等人（2019 年）提出的深度学习推荐模型（DLRM）确立了“底部巨型稀疏嵌入查表、中间成对点积特征交叉与顶部多层感知机”的工业标准范式，成为硬件基准 MLPerf 评测内存带宽与全互连通信的代表负载。

## 本节核心问题参考解答

对应开篇学习目标中的四组核心问题，下面给出简明参考解答，供学完本小节后对照自检。

关于循环网络递推、BPTT 梯度病态与范数裁剪，简单 Elman 循环网络跨时间步共享权重递推 $h_t = \tanh(W_{hh} h_{t-1} + W_{xh} x_t + b_h)$，参数量独立于序列长度 $T$。展开执行随时间反向传播时，跨步状态偏导等于单步雅可比连乘 $\prod_{\tau=k+1}^t \operatorname{diag}(1 - h_\tau^2) W_{hh}$；当单步最大奇异值持续小于 $1$ 时远距梯度随时间跨度指数衰减趋零即梯度消失，处于非饱和区且谱半径 $\rho(W_{hh}) > 1$ 时则随跨度指数暴涨即梯度爆炸。全局梯度范数裁剪在 $\|g\|_2 > \tau$ 时按 $\tau / \|g\|_2$ 等比例缩放梯度，在保持余弦下降方向不变的前提下抑制悬崖步长失稳；而 $h_t$ 对 $h_{t-1}$ 的顺序依赖阻碍了训练期在序列维并行计算。

关于门控长程记忆以及从定长 Seq2Seq 到软对齐注意力的演进，LSTM 单独维护加性细胞状态 $c_t = f_t \odot c_{t-1} + i_t \odot \tilde{c}_t$，直接主干偏导为对角阵 $\operatorname{diag}(f_t)$，当关键维度上遗忘门接近 $1$ 时可跨百步无衰减传导梯度；GRU 用单个更新门联动历史保留与候选写入，将参数由 $4$ 组精简为 $3$ 组。早期编码解码器把任意长度源句压缩进单一定长向量 $c = h_{T_x}^{\text{enc}}$ 造成长句信息丢失；软对齐注意力保留源序列全部编码状态作为记忆库，每步解码按查询相关性加权合成动态上下文 $c_t = \sum_s \alpha_{t, s} h_s^{\text{enc}}$，将跨序列梯度路径缩短至 $\mathcal{O}(1)$，移除底部循环骨架即演进为 Transformer 自注意力。

关于图置换对称性、GCN 归一化与过平滑，因节点编号顺序任意，整图预测须满足置换不变性 $f(P X, P A P^\top) = f(X, A)$，节点级图层须满足置换等变性 $F(P X, P A P^\top) = P F(X, A)$，由消息传递框架中的对称邻居集合聚合加全图权重共享予以保证。GCN 公式 $H^{(l+1)} = \sigma(\tilde{D}^{-1/2}\tilde{A}\tilde{D}^{-1/2} H^{(l)} W^{(l)})$ 以加自环保留自身特征，以双侧度归一化一阶谱近似兼顾抑制大度接收节点数值爆炸与大度邻居广播噪声。由于 $\tilde{D}^{-1/2}\tilde{A}\tilde{D}^{-1/2}$ 是谱半径为 $1$ 的低通平滑算子，堆叠过深会使高频判别特征指数坍缩、连通图节点表示趋同即过平滑，需用初始残差跳跃或随机丢边缓解。

关于稀疏嵌入推荐模型的结构与访存特征，现代推荐系统把用户与物品交互二部图转化为海量高基数稀疏类别标识的巨型嵌入表查表学习，召回阶段利用用户塔与物品塔解耦内积的双塔结构支持候选物品向量离线建近似最近邻索引，精排阶段利用显式二阶特征交叉与多层感知机精细预估点击率。其底层执行由巨型嵌入表上的跨行随机查表主导，浮点算术强度极低而内存容量需求极大，属于典型的内存容量与随机访存带宽受限负载。

## 参考来源

- Ian Goodfellow、Yoshua Bengio 与 Aaron Courville，《Deep Learning》（MIT Press，2016 年）第 10 章 Sequence Modeling, Recurrent and Recursive Nets，循环神经网络展开图、随时间反向传播、长程依赖梯度病态与门控循环单元体系
- Sepp Hochreiter 与 Jürgen Schmidhuber，Long Short-Term Memory，《Neural Computation》（1997 年），以及 Razvan Pascanu、Tomas Mikolov 与 Yoshua Bengio，On the Difficulty of Training Recurrent Neural Networks（ICML，2013 年），恒定误差线性记忆细胞通路、循环权重谱半径分析与全局梯度范数裁剪准则
- Dzmitry Bahdanau、Kyunghyun Cho 与 Yoshua Bengio，Neural Machine Translation by Jointly Learning to Align and Translate（ICLR，2015 年），以及 Minh-Thang Luong、Hieu Pham 与 Christopher D. Manning，Effective Approaches to Attention-based Neural Machine Translation（EMNLP，2015 年），编码器—解码器信息瓶颈分析与加性、乘性软对齐注意力机制
- Thomas N. Kipf 与 Max Welling，Semi-Supervised Classification with Graph Convolutional Networks（ICLR，2017 年），William L. Hamilton、Rex Ying 与 Jure Leskovec，Inductive Representation Learning on Large Graphs（NeurIPS，2017 年），以及 Petar Veličković 等，Graph Attention Networks（ICLR，2018 年），对称归一化谱图卷积、邻居采样归纳图网络与图注意力聚合
- 斯坦福大学 CS224N《Natural Language Processing with Deep Learning》与 CS224W《Machine Learning with Graphs》公开课程讲义，以及 Maxim Naumov 等，Deep Learning Recommendation Model for Personalization and Recommendation Systems（arXiv 1906.00091，2019 年），图神经网络置换对称性与过平滑理论、高基数稀疏嵌入推荐架构及访存特征分析
