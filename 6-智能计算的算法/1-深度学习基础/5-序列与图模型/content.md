# 序列与图模型

多层感知机（multilayer perceptron，简称 MLP）要求输入张量的特征维数在建图时静态固定，权重矩阵 $W \in \mathbb{R}^{d_{\text{out}} \times d_{\text{in}}}$ 的列数严格绑定于输入宽度 $d_{\text{in}}$；二维卷积神经网络（convolutional neural network，简称 CNN）则依赖像素点在欧几里得规则网格上的固定八邻域方位与空间平移结构，才能把同一个 $3 \times 3$ 卷积核滑过整幅图像。面对现实世界中的自然语言文本、连续语音波形或非欧几里得关系拓扑，这两套固定维度的结构假设双双失效。英语句子短则 5 个词元、长则 800 个词元，若强行截断或填充为定长平坦向量送入多层感知机，参数量不仅随最大长度线性膨胀，同一个短语出现在句首与句中时还会落入互不相干的权重列而丧失时间平移泛化性；一维局部滑动卷积虽能沿时间轴共享核权重，却受困于有限窗口感受野，难以捕捉跨越数十步的主谓一致与代词指代。维度失配在图结构数据（graph-structured data）上更为彻底：苯环中的碳原子连接 3 个化学键邻居，社交网中的普通用户仅有十余名好友而热门账号连接数百万关注者，程序依赖图中的基本块更不存在“左上”或“右下”的几何方位，既无法套用定长全连接矩阵，也无法定义固定方位的网格卷积核。

化解这两类维度失配的核心思路，是把按固定坐标绑定权重改造成按状态转移或拓扑连边共享算子。针对动态变长的时间序列，模型在内部维护固定维度的隐藏状态向量，沿时间步反复调用同一组转移矩阵吸纳新输入并更新历史摘要，使参数规模独立于序列长度；针对任意度数与无序邻域的非欧几里得图拓扑，模型在每条边上共享局部消息函数，并通过对邻居次序不敏感的对称集合算子汇聚任意数量的邻域特征，进而衍生出支撑现代互联网检索与商品分发的高基数稀疏嵌入深度推荐架构。

## 序列自回归分解、词嵌入与循环状态递推

设包含 $T$ 个离散时间步的观测序列为 $(x_1, x_2, \dots, x_T)$，不同样本的 $T$ 可自由变化。利用条件概率乘法链式法则，任意长度序列的联合概率分布可严格分解为各时间步给定历史前缀下的条件概率连乘积

$$P(x_1, x_2, \dots, x_T) = \prod_{t=1}^{T} P(x_t \mid x_1, x_2, \dots, x_{t-1})$$

这种按时间因果次序依据既有上文预测下一观测的建模范式称为自回归序列建模（autoregressive sequence modeling）。在词表为 $\mathcal{V}$ 的语言建模任务中，通常采用困惑度（perplexity，简称 PPL）衡量模型对真实序列分布的拟合精度，其定义为测试序列平均每步交叉熵损失的指数值

$$\operatorname{PPL}(x_1, \dots, x_T) = \exp\!\left(-\frac{1}{T} \sum_{t=1}^{T} \ln P_\theta(x_t \mid x_1, \dots, x_{t-1})\right)$$

困惑度在直观上对应每个位置预测下一词元（token，文本切分出的最小离散符号单元）时面临的平均等概率有效分支数。对大小为 $|\mathcal{V}| = 50000$ 的词表做均匀盲猜时，单步概率恒为 $1 / |\mathcal{V}|$，困惑度等于 50000；条件预测越精准，正确词元概率越逼近 1，困惑度便越接近理论下界 1。

离散词元编号送入可微神经网络前须先转化为连续实数向量。若将编号为 $w \in \{0, \dots, |\mathcal{V}|-1\}$ 的词元表示为维度等于 $|\mathcal{V}|$ 的独热向量（one-hot vector，仅第 $w$ 维为 1、其余全为 0 的二值指示向量）$e_w \in \{0, 1\}^{|\mathcal{V}|}$，不仅输入极端高维稀疏，而且任意两异词独热向量彼此正交、内积恒为零，无法刻画词义亲疏。现代序列模型统一在输入端设置可学习的词嵌入矩阵（word embedding matrix）$E \in \mathbb{R}^{|\mathcal{V}| \times d_x}$（$d_x \ll |\mathcal{V}|$，常取 128 至 4096）。形式上的矩阵乘 $x_t = E^\top e_{w_t}$ 在底层执行时直接退化为按整数下标读取矩阵 $E$ 的第 $w_t$ 行稠密浮点数；反向传播中出现在相似语境里的近义词收到相近梯度，在低维连续嵌入空间内自发聚拢[^615-mikolov-2013]。

[^615-mikolov-2013]: Tomas Mikolov 等人于 2013 年提出的 Word2Vec 与 Jeffrey Pennington 等人于 2014 年提出的 GloVe 证实，基于局部窗口共现自监督目标学习的稠密词嵌入不仅令近义词余弦相似度贴近，还在向量空间呈现出近似线性的语义类比平移关系。

面对变长嵌入序列 $(x_1, \dots, x_T)$（$x_t \in \mathbb{R}^{d_x}$），传统马尔可夫 $n$ 元语法假定当前词仅依赖前 $n - 1$ 个词，无法跨越窗口且条件概率表按 $|\mathcal{V}|^n$ 指数膨胀。Jeffrey Elman 于 1990 年确立的简单循环神经网络（recurrent neural network，简称 RNN）在内部维护固定维度的隐藏状态（hidden state）$h_t \in \mathbb{R}^{d_h}$，每一步融合上一时刻状态 $h_{t-1}$ 与当步输入 $x_t$，经全序列共享的转移矩阵更新并输出预测对数几率 $o_t \in \mathbb{R}^{d_o}$

$$h_t = \tanh(W_{hh} h_{t-1} + W_{xh} x_t + b_h), \qquad o_t = W_{ho} h_t + b_o$$

其中初态一般置零 $h_0 = \mathbf{0}$，$W_{xh} \in \mathbb{R}^{d_h \times d_x}$、$W_{hh} \in \mathbb{R}^{d_h \times d_h}$ 与 $W_{ho} \in \mathbb{R}^{d_o \times d_h}$ 分别为输入投影、跨步状态转移与输出读出矩阵，有界双曲正切 $\tanh \in (-1, 1)$ 防止激活值在多步递推后发散。跨时间步权重共享令总参数量恒定为 $d_h d_x + d_h^2 + d_o d_h + d_h + d_o$，彻底脱离序列长度 $T$ 并赋予特征提取时间位置平移泛化力。

结合具体任务的可见性约束，基础单向循环层可拓展为双向与多层堆叠形态。实时流式识别与自回归生成严禁窥探未来输入，须保持从左向右的单向因果递推；而在命名实体识别或整句分类等全序列已知的离线任务中，双向循环神经网络（bidirectional recurrent neural network，简称 BiRNN）并行维护前向状态链 $\overrightarrow{h}_t$（$1 \to T$）与独立权重的后向状态链 $\overleftarrow{h}_t$（$T \to 1$），逐位置拼接 $h_t = [\overrightarrow{h}_t; \overleftarrow{h}_t] \in \mathbb{R}^{2 d_h}$ 融合双向上下文。沿深度方向继续堆叠 $L$ 层则构成深层循环网络，令第 $l$ 层状态 $h_t^{(l)}$ 同时吸纳同层历史状态 $h_{t-1}^{(l)}$ 与下层当步输出 $h_t^{(l-1)}$。

## 随时间反向传播、长程梯度病态与串行瓶颈

沿着离散时间步 $t = 1, 2, \dots, T$ 将带自环的循环单元逐拍展开（unroll），即可得到一张深度等于 $T$、各层共享相同权重 $(W_{xh}, W_{hh}, b_h)$ 的前馈有向无环计算图。沿展开图逆时间方向应用链式法则求导并累加各时间步支路对共享权重的局部偏导，即为随时间反向传播（backpropagation through time，简称 BPTT）[^615-werbos-1990]，其展开结构如下图所示。

[^615-werbos-1990]: Paul Werbos 于 1990 年系统规范了随时间反向传播（BPTT）算法，将共享权重在各时间步的重复调用视作多元复合函数的并行参数支路，严格按全导数法则对全体时间步累加梯度。

![折叠循环单元展开为时间步前向串行状态链与反向雅可比矩阵连乘梯度链的结构示意图。](fig/rnn_bptt.svg){width=92%}

设全序列总损失为 $\mathcal{L} = \sum_{t=1}^{T} \mathcal{L}_t(o_t, y_t)$，记预激活项 $a_k = W_{hh} h_{k-1} + W_{xh} x_k + b_h$。由于第 $k$ 步经 $W_{hh}$ 更新出的状态 $h_k = \tanh(a_k)$ 会沿前向链依次影响后续所有时刻 $t \ge k$ 的损失 $\mathcal{L}_t$，按全导数法则，总损失关于 $W_{hh}$ 的梯度等于所有目标步 $t$ 回溯至各历史发生步 $k \le t$ 的链式项之和

$$\frac{\partial \mathcal{L}}{\partial W_{hh}} = \sum_{t=1}^{T} \sum_{k=1}^{t} \left(\frac{\partial \mathcal{L}_t}{\partial h_t} \frac{\partial h_t}{\partial h_k}\right)^\top \operatorname{diag}(1 - h_k^2) \, h_{k-1}^\top$$

其中目标时刻状态对历史状态的跨步雅可比矩阵（Jacobian matrix，向量函数对输入向量的一阶偏导矩阵）$\frac{\partial h_t}{\partial h_k}$ 等于中间 $t - k$ 个单步状态转移雅可比矩阵 $J_\tau = \frac{\partial h_\tau}{\partial h_{\tau-1}}$ 的顺序连乘

$$\frac{\partial h_t}{\partial h_k} = \prod_{\tau = k + 1}^{t} \frac{\partial h_\tau}{\partial h_{\tau - 1}} = \prod_{\tau = k + 1}^{t} \operatorname{diag}(1 - h_\tau^2) \, W_{hh}$$

因激活导数满足 $1 - h_{\tau, i}^2 \in (0, 1]$，对角阵谱范数恒不超过 1。这串长度为 $t - k$ 的矩阵连乘引发了两极分化的数值病态[^615-bengio-1994]。第一类病态是梯度消失（vanishing gradients）：当最大奇异值 $\sigma_{\max}(W_{hh}) < 1$ 或神经元滑入 $\tanh$ 饱和区使 $\|J_\tau\|_2 \le \gamma < 1$ 时，跨步梯度受控于 $\gamma^{t - k}$ 呈指数衰减（例如 $\gamma = 0.5$ 回传 30 步即萎缩至 $0.5^{29} \approx 1.86 \times 10^{-9}$）。此时总参数梯度几乎完全被 $t - k \le 3$ 的近期项占据，远距误差信号跌破浮点尾数精度而被舍入抹零，模型无法习得长跨度语法关联。第二类病态是梯度爆炸（exploding gradients）：在线性非饱和区（$\operatorname{diag}(1 - h_\tau^2) \approx I$）连乘退化为矩阵幂 $W_{hh}^{t - k}$，一旦 $W_{hh}$ 的谱半径（spectral radius，最大特征值模）$\rho(W_{hh}) > 1$（如 1.32），回传 30 步梯度即放大逾两千倍，跨百步时直接上溢为 `NaN` 或引发参数越过损失曲面悬崖剧烈跳变。

[^615-bengio-1994]: Yoshua Bengio 等人于 1994 年从非线性动力系统吸引子稳定性严格证明，标准循环网络若要抵抗输入微扰而稳健锁存离散历史状态，其跨时间步雅可比连乘范数必然随跨度呈指数衰减。

抑制梯度爆炸标配低开销的全局梯度范数裁剪（gradient norm clipping）。设全体参数总梯度向量为 $g$，给定二范数上限 $\tau > 0$，一旦 $\|g\|_2 > \tau$ 便将总梯度按比例缩放回半径为 $\tau$ 的球面

$$g \leftarrow \min\!\left(1, \frac{\tau}{\|g\|_2 + \epsilon}\right) g$$

按全局二范数统一缩放严格保持梯度向量的余弦下降方向不变，仅截断越过损失悬崖的异常步长；而梯度消失因远距信号已在浮点加法中丢失，唯有改造前向结构引入加性记忆通路才能根治。下面的函数定量对比了 30 步跨度下简单循环单元的梯度衰减（比值 $1.03 \times 10^{-9}$）、指数发散（放大比 $2.10 \times 10^3$）与带遗忘门加性记忆单元的稳健保持（$0.98^{29} \approx 0.5566$），并实现了全局范数裁剪。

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

在图形处理器（graphics processing unit，简称 GPU）上批量训练循环网络还受制于三项系统机制。第一是变长填充与掩码：同批不同长度样本需按批内最大长度 $T_{\max}$ 补齐 `<pad>` 拼成 $B \times T_{\max} \times d_x$ 规整张量，并用二值掩码冻结填充步状态、屏蔽虚假损失，辅以按长度分桶采样减少填充浪费。第二是截断随时间反向传播（truncated backpropagation through time，简称 TBPTT）：因完整 BPTT 须驻留全部 $T$ 步激活值，面对万步长流时需切成定长窗口 $K$，前向跨窗口延续隐藏状态，反向在窗口边界截断计算图以将激活显存封顶在 $\mathcal{O}(K d_h)$。第三是时间维串行依赖瓶颈：由于 $h_t$ 严格依赖 $h_{t-1}$ 的输出，训练期必须顺序串行执行 $T$ 拍，无法将整条序列同时铺展到数千个张量核心上并行处理；采用因果一维卷积加指数空洞率的时间卷积网络（temporal convolutional network，简称 TCN）虽能解除时间串行锁链并将感受野扩至 $\mathcal{O}(2^L)$，但其卷积核静态固定，缺乏按语义内容动态寻址远距上下文的能力。

## 门控循环网络的长程加性记忆通路

要从结构上消除多步稠密矩阵连乘引发的指数遗忘，关键是在时间步之间开辟一条仅做逐元素线性缩放与加法累加的受控恒等记忆干线。Sepp Hochreiter 与 Jürgen Schmidhuber 于 1997 年提出、Felix Gers 等人于 2000 年引入遗忘门完善的长短期记忆网络（long short-term memory，简称 LSTM），在短期隐藏状态 $h_t$ 之外单独设立记忆细胞状态（cell state）$c_t \in \mathbb{R}^{d_h}$ 充当线性加法传送带[^615-hochreiter-1997]，其数据通路如下图所示。

[^615-hochreiter-1997]: 1997 年原始 LSTM 论文将线性累加通道称为恒定误差旋转木马（CEC），自环系数固定为 1；2000 年引入可微遗忘门 $f_t$ 后，网络才获得在无界连续流中主动擦除过期状态并释放记忆容量的能力。

![长短期记忆网络顶部线性加法细胞状态传送带、底部三组软门控通路以及门控循环单元精简与单次矩阵乘融合示意图。](fig/lstm_cell.svg){width=92%}

在时刻 $t$，LSTM 以拼接向量 $[h_{t-1}; x_t]$ 为输入，通过值域为 $(0, 1)$ 的 Sigmoid 函数 $\sigma$ 并发计算遗忘门 $f_t$、输入门 $i_t$ 与输出门 $o_t$ 三组连续软开关，并用 $\tanh$ 提取候选记忆 $\tilde{c}_t$

$$\begin{aligned}
f_t &= \sigma(W_{xf} x_t + W_{hf} h_{t-1} + b_f), \qquad i_t = \sigma(W_{xi} x_t + W_{hi} h_{t-1} + b_i) \\
o_t &= \sigma(W_{xo} x_t + W_{ho} h_{t-1} + b_o), \qquad \tilde{c}_t = \tanh(W_{xc} x_t + W_{hc} h_{t-1} + b_c) \\
c_t &= f_t \odot c_{t-1} + i_t \odot \tilde{c}_t, \qquad\qquad h_t = o_t \odot \tanh(c_t)
\end{aligned}$$

其中 $\odot$ 为逐元素乘积。遗忘门 $f_t$ 逐维决定旧细胞记忆 $c_{t-1}$ 的保留比例，输入门 $i_t$ 控制新候选特征 $\tilde{c}_t$ 的写入强度，输出门 $o_t$ 则筛选当前长期记忆中有哪些维度对外暴露给工作状态 $h_t$。考察沿细胞传送带回传的主干偏导，因 $c_{t-1}$ 未左乘稠密矩阵也未套入压缩激活函数，直接主干雅可比退化为对角阵 $\operatorname{diag}(f_t)$。只要承载远距关键信息的维度维持 $f_{t, j} \approx 1$（训练初常将偏置 $b_f$ 置为 $+1.0$ 以默认保留历史），即便回溯上百步，主干梯度因子 $\prod_{\tau=k+1}^t f_{\tau, j}$ 仍维持在 $\mathcal{O}(1)$ 量级；遇到话题切换时又能令 $f_{t, j} \to 0$ 即刻清空过期干扰。

四组独立仿射变换使 LSTM 循环层参数量达到简单循环层的 4 倍，即 $4 d_h (d_x + d_h + 1)$。Kyunghyun Cho 等人于 2014 年提出的门控循环单元（gated recurrent unit，简称 GRU）取消独立细胞状态 $c_t$ 与输出门，仅用更新门 $z_t$ 与重置门 $r_t$ 直接在 $h_t$ 上完成凸组合调控

$$\begin{aligned}
z_t &= \sigma(W_{xz} x_t + W_{hz} h_{t-1} + b_z), \qquad r_t = \sigma(W_{xr} x_t + W_{hr} h_{t-1} + b_r) \\
\tilde{h}_t &= \tanh\!\left(W_{xh} x_t + W_{hh} (r_t \odot h_{t-1}) + b_h\right), \qquad h_t = (1 - z_t) \odot h_{t-1} + z_t \odot \tilde{h}_t
\end{aligned}$$

更新门 $z_t$ 以 $(1 - z_t) \odot h_{t-1} + z_t \odot \tilde{h}_t$ 同时联动历史保留与候选覆写（$z_{t, j} \to 0$ 时实现恒等直通），将参数量削减四分之一至 $3 d_h (d_x + d_h + 1)$。在底层算子库中，因单步内四组门共享同一拼接输入 $[h_{t-1}; x_t]$，工程实现统一将多组权重拼成宽度为 $4 d_h$ 的大矩阵，每步仅发射单次通用矩阵乘法（general matrix multiplication，简称 GEMM）并融合片上激活核函数，显著抬升算术强度并削减四分之三的核启动开销。

## 序列到序列架构与动态软对齐注意力

在机器翻译、文本摘要与语音转写等任务中，源序列 $X = (x_1, \dots, x_{T_x})$ 与目标序列 $Y = (y_1, \dots, y_{T_y})$ 长度均动态可变且存在跨短语语序重排。Ilya Sutskever 等人与 Kyunghyun Cho 等人于 2014 年确立的编码解码器序列到序列（sequence-to-sequence，简称 Seq2Seq）架构串联两个门控循环网络：编码器读取源序列并将整句语义浓缩进最末拍隐藏状态 $c = h_{T_x}^{\text{enc}}$，解码器以 $c$ 为初态自回归地逐词展开目标分布

$$P(y_1, \dots, y_{T_y} \mid x_1, \dots, x_{T_x}) = \prod_{t=1}^{T_y} P(y_t \mid y_1, \dots, y_{t-1}, c)$$

直至输出结束标记 `<eos>`。训练期普遍采用教师强制（teacher forcing），每步固定将真实金标准前导词 $y_{t-1}^\star$ 送入解码器输入端以加速稳定收敛；而推理期只能将模型自身预测词 $\hat{y}_{t-1}$ 回填作输入，训练与推理前缀分布的失配称为曝光偏差（exposure bias）。推理解码时穷举 $|\mathcal{V}|^{T_y}$ 空间不可行，单步贪心挑选最大概率词又易陷入局部短视，因此标准方案是束搜索（beam search）：设定束宽 $B_{\text{beam}}$，每步仅保留经长度惩罚因子 $t^\alpha$ 归一后累计对数概率最高的前 $B_{\text{beam}}$ 条候选前缀，将搜索开销约束在 $\mathcal{O}(T_y B_{\text{beam}} |\mathcal{V}|)$。

然而把任意长度源句强行挤压进固定维度的单一末态向量 $c \in \mathbb{R}^{d_h}$ 构成了严重的信息容量瓶颈，当源句超过二十五词时，句首早期实体在递推覆写中大量遗失。Dzmitry Bahdanau 等人于 2015 年提出的软对齐注意力（soft-alignment attention）机制解开了这一束缚[^615-bahdanau-2015]：编码器保留全部 $T_x$ 个位置的编码状态 $(h_1^{\text{enc}}, \dots, h_{T_x}^{\text{enc}})$ 作为容量随句长线性扩展的源端记忆库；解码器在第 $t$ 步以当前状态 $h_t^{\text{dec}}$ 为查询向量，逐一与各源状态 $h_s^{\text{enc}}$ 计算相关性分数 $e_{t, s}$，经 Softmax 归一化后动态加权合成当步专属上下文向量 $c_t$

$$\alpha_{t, s} = \frac{\exp(e_{t, s})}{\sum_{s'=1}^{T_x} \exp(e_{t, s'})}, \qquad c_t = \sum_{s=1}^{T_x} \alpha_{t, s} h_s^{\text{enc}}$$

从定长末态瓶颈转向源端记忆库动态软对齐检索的架构演进如下图所示。

[^615-bahdanau-2015]: Dzmitry Bahdanau 等人于 2015 年率先引入基于单隐层前馈网络的加性软对齐注意力；同年 Minh-Thang Luong 等人提出硬件批量矩阵乘亲和性更高的乘性点积与双线性注意力打分机制。

![早期编码解码器将整句挤压进单一定长向量的信息瓶颈与软对齐注意力动态检索源序列记忆库的对比示意图。](fig/seq2seq_attn.svg){width=92%}

按打分函数划分，Bahdanau 加性注意力采用单隐层感知机 $e_{t, s} = v_a^\top \tanh(W_q h_t^{\text{dec}} + W_k h_s^{\text{enc}})$，需展开三维广播激活张量；Luong 乘性点积注意力直接取向量内积 $e_{t, s} = (h_t^{\text{dec}})^\top h_s^{\text{enc}}$，批量计算时可归约为高吞吐稠密矩阵乘法。下面的函数实现了乘性点积打分、减去最大值防上溢的数值稳定归一化及动态上下文汇聚逻辑。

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

软对齐注意力不仅突破了定长向量容量上限，还将解码步到源序列任意位置的梯度回传路径缩短为 $\mathcal{O}(1)$ 直连捷径。既然点积软寻址可在一步之内汇聚任意远距语义，进一步抽除底部阻碍并行训练的串行循环骨架、让同一序列内部词元直接彼此执行点积注意力交互并叠加位置编码，便水到渠成地演进为 6.2.1 的 Transformer 自注意力（self-attention）架构。

## 非规则图稀疏邻接表示与置换等变消息传递

与局部邻域大小和相对方位处处固定的文本序列、二维像素网格不同，分子化学键网、集成电路门级网表、城市道路网与社交引文网天然组织为非欧几里得图（graph）$G = (V, E)$，包含 $N = |V|$ 个顶点与 $|E|$ 条连接边。按任意选定的节点整数编号 $0, 1, \dots, N-1$，各节点的 $d$ 维属性向量逐行排列为节点特征矩阵 $X \in \mathbb{R}^{N \times d}$，拓扑连接关系写成邻接矩阵（adjacency matrix）$A \in \{0, 1\}^{N \times N}$（存在边 $(v_j, v_i) \in E$ 时 $A_{ij} = 1$，否则为 0），并记对角度矩阵为 $D = \operatorname{diag}(d_0, \dots, d_{N-1})$，其中度数 $d_i = \sum_{j=0}^{N-1} A_{ij}$ 统计节点 $v_i$ 的一跳邻居总数。现实世界的大规模图普遍具有极高的稀疏度：以包含 $N = 10^7$ 个节点、平均度数 $\bar{d} = 30$ 的社交关系图为例，全图实际有向边数仅为 $3 \times 10^8$ 条，若按稠密单精度浮点二维数组分配 $N \times N$ 邻接矩阵，仅拓扑表便需消耗 $4 \times 10^{14}$ 字节（约 400 TB）内存，其中高达 99.9997% 的存储单元全都是无效的零元。因此图计算框架底层从不实例化稠密邻接阵，而是采用压缩稀疏行（compressed sparse row，简称 CSR）紧凑布局：仅分配长度为 $N + 1$ 的行起始偏移数组 `row_ptr` 与长度为 $|E|$（无向图双向存放则为 $2|E|$）的连续邻居编号数组 `col_idx`，令第 $i$ 号节点的全体邻居下标紧密存放在连续切片 `col_idx[row_ptr[i] : row_ptr[i + 1]]` 内。采用 32 位整数索引时，上述千万节点社交图的 CSR 拓扑仅占 $(10^7 + 3 \times 10^8) \times 4 \approx 1.24$ GB 内存，将空间与单轮遍历复杂度同步由 $\mathcal{O}(N^2)$ 降至线性的 $\mathcal{O}(|V| + |E|)$。

将图表示送入神经网络时，必须严格遵守由节点无序性决定的代数对称公理。图像左上角与右下角像素具有明确的物理空间方位，而图节点的编号 $0, \dots, N-1$ 纯属数据加载时人为赋予的任意标号：将水分子中两个氢原子的数组下标对调，分子的偶极矩与自由能绝不能发生丝毫变化。设 $P \in \{0, 1\}^{N \times N}$ 为任意每行每列恰有一个 1 的置换矩阵（满足正交关系 $P^\top P = I$），按 $P$ 重新编号节点后，特征矩阵的行序重排为 $P X$，邻接矩阵的行列同步重排为 $P A P^\top$。任何合法的图神经网络（graph neural network，简称 GNN）算子都必须满足两条对称约束：针对整图分类或分子性质回归的图级映射 $f$，输出必须与节点重编号彻底无关，即满足置换不变性（permutation invariance）；针对逐节点更新特征的图层映射 $F$，输出矩阵的行排列必须与输入节点换位严格同步，即满足置换等变性（permutation equivariance）

$$f(P X, P A P^\top) = f(X, A), \qquad F(P X, P A P^\top) = P \, F(X, A)$$

只要先串联多层满足置换等变性的局部图层，最终在顶层施加全图节点求和、算术平均或逐维最大值等对称全局读出池化（global readout pooling），组合而成的端到端模型便自然具备严格的整图置换不变性。Justin Gilmer 等人于 2017 年将空间域与谱域图算子统一归纳为消息传递神经网络（message passing neural network，简称 MPNN）框架[^615-gilmer-2017]，令每个节点 $v_i$ 在第 $l$ 层按“汇聚邻域消息、更新自身表征”两步迭代

$$m_i^{(l)} = \operatorname{AGGREGATE}^{(l)}\!\left(\left\{\!\!\left\{ \psi^{(l)}(h_i^{(l)}, h_j^{(l)}, e_{ij}) \;\middle|\; v_j \in \mathcal{N}(v_i) \right\}\!\!\right\}\right), \qquad h_i^{(l+1)} = \operatorname{UPDATE}^{(l)}\!\left(h_i^{(l)}, m_i^{(l)}\right)$$

其中 $\{\!\{\cdot\}\!\}$ 表示允许特征重复的多重集，$\psi^{(l)}$ 为边消息函数。只要聚合算子 $\operatorname{AGGREGATE}$ 选用求和、均值、最大值或注意力加权和等与元素输入先后顺序无关的对称集合函数，且全图所有节点共享同一套变换权重，单层映射就能无缝兼容从度数为 1 到度数为十万的任意邻域规模，并严格满足置换等变性；连续堆叠 $K$ 层后，节点 $v_i$ 的感受野即覆盖其 $K$ 跳子图邻域。CSR 稀疏邻接存储与置换等变消息传递结构如下图所示。

[^615-gilmer-2017]: 谱图卷积局部化由 Michaël Defferrard 等人的切比雪夫谱滤波网络（ChebNet，2016 年）及 Thomas N. Kipf 与 Max Welling 的图卷积网络（GCN，2017 年）奠定，Justin Gilmer 等人同年将其归纳为消息传递神经网络（MPNN）通用范式。

![非规则拓扑图的压缩稀疏行存储结构以及基于对称集合聚合的置换等变消息传递更新范式示意图。](fig/graph_csr_mpnn.svg){width=92%}

最具代表性的基础图算子是 Thomas Kipf 与 Max Welling 提出的图卷积网络（graph convolutional network，简称 GCN）。设第 $l$ 层全图节点状态矩阵为 $H^{(l)} \in \mathbb{R}^{N \times d_l}$（输入层 $H^{(0)} = X$）。若直接采用朴素邻接乘积 $A H^{(l)} W^{(l)}$，一则无自环邻接矩阵 $A$ 的对角元全为 0，节点在聚合时会彻底丢弃自身原有特征，因此须先加单位阵引入显式自环 $\tilde{A} = A + I$（对应自环度矩阵 $\tilde{D} = D + I$，对角元 $\tilde{d}_i = d_i + 1$）；二则在度分布呈重尾幂律的现实图中，连接上万邻居的枢纽节点与仅有一条连边的边缘节点在求和后的特征幅值会相差四个数量级，诱发严重的前向数值膨胀与反向梯度失衡。若仅做单侧行均值归一化 $\tilde{D}^{-1}\tilde{A}$，虽能稳定接收端幅值，却赋予到处泛滥连接的超级枢纽邻居与高纯度专属小度邻居完全同等的投票权重。GCN 从对称归一化图拉普拉斯算子 $L_{\text{sym}} = I - D^{-1/2} A D^{-1/2}$ 上的一阶切比雪夫多项式谱滤波近似出发，确立了双侧对称度归一化传播矩阵 $\hat{A} = \tilde{D}^{-1/2}\tilde{A}\tilde{D}^{-1/2}$，令每条自环边 $(i, j)$ 的聚合权重取两端节点自环度几何平均的倒数 $1 / \sqrt{\tilde{d}_i \tilde{d}_j}$，兼顾接收端幅值稳定与大度广播源噪声抑制，矩阵传播方程写为

$$H^{(l+1)} = \sigma\!\left(\tilde{D}^{-1/2} \tilde{A} \tilde{D}^{-1/2} H^{(l)} W^{(l)}\right)$$

在底层执行顺序上，当输出维 $d_{l+1} \le d_l$ 时先做稠密通用矩阵乘 $Z = H^{(l)} W^{(l)}$，再调用基于 CSR 的稀疏乘稠密矩阵（SpMM）算子完成邻域加权汇聚 $\hat{A} Z$，可将单层算术开销收敛至 $\mathcal{O}(|V| d_l d_{l+1} + |E| d_{l+1})$。下面的函数实现了对称归一化图卷积前向传播，在任意节点重排置换下满足双精度浮点机器误差量级（$< 10^{-16}$）的严格置换等变性。为克服静态度权重无法区分同度数邻居语义重要性的局限，Petar Veličković 等人进一步提出图注意力网络（graph attention network，简称 GAT），在自环邻域 $\mathcal{N}(v_i) \cup \{v_i\}$ 内利用可学习向量 $a$ 动态计算归一化注意力系数 $\alpha_{ij} = \operatorname{softmax}_{j \in \mathcal{N}(v_i) \cup \{v_i\}}(\operatorname{LeakyReLU}(a^\top [W h_i \| W h_j]))$ 并并行拼接多组独立注意力头，在维持 $\mathcal{O}(|E|)$ 稀疏计算复杂度的前提下自适应强化关键同质连边、压制跨类噪声边。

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

## 深层过平滑退化、大图采样访存与稀疏嵌入推荐

与依靠残差连接即可稳健堆叠上百层的视觉卷积网络截然不同，朴素 GCN 或 GAT 通常在 2 至 4 层达到分类精度峰值，若继续堆叠至 16 层或 32 层，训练与测试准确率反而双双退化至近乎随机猜测，其症结在于深层邻域平均固有的过平滑（over-smoothing）现象[^615-li-2018]。从谱图滤波视角剖析，对称归一化自环传播矩阵 $\hat{A} = \tilde{D}^{-1/2}\tilde{A}\tilde{D}^{-1/2}$ 的全体特征值分布在区间 $(-1, 1]$ 内，本质是一枚低通空间平滑滤波器：在任意连通无向图上（加自环消除了二部图周期振荡），$\hat{A}$ 具有唯一的最大主特征值 $\lambda_1 = 1$（对应单位主特征向量 $u_1$ 的第 $i$ 维正比于 $\sqrt{\tilde{d}_i}$），而其余所有特征值均严格满足 $|\lambda_k| < 1$（$k = 2, \dots, N$）。每经过一层邻域平滑，刻画局部节点个体差异与类间边界的高频、中频图谱分量便按因子 $|\lambda_k|$ 收缩一次；连续堆叠 $L$ 层后，非主谱分量以 $\max_{k \ge 2}|\lambda_k|^L$ 的指数速率衰减归零，传播算子幂次极限退化为秩一投影阵 $\lim_{L \to \infty} \hat{A}^L = u_1 u_1^\top$。此时连通分量内全体节点的表示向量悉数坍缩到与 $u_1$ 共线的同一条一维射线上，除模长保留度数因子 $\sqrt{\tilde{d}_i}$ 外，原始语义判别差异被彻底抹平，分类决策边界随之瓦解，演化边界如下图所示。

[^615-li-2018]: Qimai Li 等人于 2018 年从对称归一化拉普拉斯低通滤波与马尔可夫随机游走平稳分布角度，严格证明了深层图卷积网络节点表征趋同的过平滑收敛性质。

![图卷积双侧度归一化低通平滑算子与多层堆叠后节点表征离散度指数坍缩的过平滑退化边界示意图。](fig/gcn_oversmoothing.svg){width=92%}

下面的函数通过计算全体节点表征围绕全图质心的平均平方二范数离散度来定量追踪过平滑退化：在 5 节点连通图上，初始输入特征（$L = 0$）的节点间方差为 $1.4696$，仅经 4 层对称归一化传播即收缩三个数量级至 $3.52 \times 10^{-3}$，堆叠至 20 层时进一步坍缩至 $1.02 \times 10^{-3}$。当面对大直径稀疏图确需加深感受野时，工程上必须在每层显式锚定一定比例的初始输入特征残差 $(1 - \alpha)\hat{A} H^{(l)} + \alpha H^{(0)}$（如 GCNII 与个性化传播网络 APPNP）、将各中间层表征跨层跳跃拼接至顶层（Jumping Knowledge），或在训练期按概率随机丢弃部分邻接边（DropEdge）减缓马尔可夫混合速率，从而在扩大感受野的同时守住节点表征多样性。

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

当图规模跃升至数亿节点、数十亿条边的工业社交或金融风控大图时，将整张邻接矩阵与全图节点激活同时载入单卡高带宽显存的直推式（transductive）训练彻底不可行；而若直接围绕小批量目标节点完整展开 $K$ 跳精确邻域，在平均度 $\bar{d} = 50$ 的幂律图上仅展开 3 跳就会按 $\mathcal{O}(\bar{d}^K)$ 牵连出逾十万邻居，单批子图瞬间膨胀回全图规模。William L. Hamilton 等人提出的图采样与聚合网络（graph sample and aggregate，简称 GraphSAGE）确立了超大图归纳式（inductive）小批量训练范式：自顶向下逐跳随机均匀采样固定扇出上限 $(s_1, s_2)$ 个邻居（如一跳采 25 个、二跳采 10 个，将单节点计算树严格封顶在 276 个节点以内），并显式将中心节点自身特征与采样邻居均值拼接投影 $h_i^{(l+1)} = \sigma(W^{(l)} [h_i^{(l)}; \operatorname{MEAN}(\{h_j^{(l)}\})])$，既让十亿级大图得以切分为固定显存预算的小批量迭代更新，又能对线上新增的未见节点即时采样局部邻域完成归纳推理。然而如下图所示，定长采样虽化解了显存容量墙，却在底层引发严峻的跨分区不规则访存挑战：采样器沿 `col_idx` 收集的非连续邻居编号（如 14、8092、53041）随机跨越数十吉字节主机动态随机存取存储器（DRAM）乃至多台分布式机器的不同图分区，每跳转读取一行稀疏特征仅执行寥寥数次浮点乘加，空间局部性极差，频繁引发处理器末级缓存（L3 cache）缺失与跨 PCIe 总线零碎传输，使端到端训练吞吐高度受限于随机访存延迟与有效内存带宽。

![大图定长扇出邻居采样抑制计算树指数膨胀以及跨内存分区随机特征读取引发末级缓存缺失的机制示意图。](fig/gnn_sampling_cache.svg){width=92%}

图协同结构与序列行为建模在互联网工业界汇合而成的最大算力负载，是支撑搜索、电商与信息流实时分发的深度推荐系统（deep recommender system）。数亿活跃用户与数千万商品之间的点击、收藏与购买事件天然构成一张超大规模用户与物品二部交互图（bipartite interaction graph），协同过滤（collaborative filtering）正是通过高阶图连通性预测潜在未知交互连边（例如经典图推荐模型 LightGCN 直接在该二部图上剥离非线性变换、执行多层对称度归一化邻域聚合以提纯协同信号）。与连续稠密像素截然不同，工业推荐请求携带数十至上百个高基数稀疏类别特征域，包括亿级用户标识 `user_id`、千万级商品标识 `item_id` 以及用户近期交互过的变长商品历史序列。模型在底部为每个类别域配置一张巨型嵌入表（embedding table）$E_m \in \mathbb{R}^{V_m \times d}$，整套嵌入表总参数常达数千亿、占用数百吉字节至数太字节内存；前向推理首步即按离散类别编号在各张巨型嵌入表中并发执行跨行随机查表（lookup），并将变长历史行为嵌入经求和或目标注意力池化为定长用户兴趣向量。

为在 10 至 30 毫秒的严苛服务延迟上限内从千万级商品库筛选个性化结果，工业系统普遍构建如下图所示的“双塔粗筛召回与特征交叉精排”两级级联流水。第一级召回采用解耦的双塔模型（two-tower model），将用户侧特征与物品侧特征隔离送入各自独立的多层感知机编码为同维向量 $e_u, e_i \in \mathbb{R}^{d'}$，仅在塔顶计算向量内积 $\hat{y}_{u, i} = \langle e_u, e_i \rangle$。由于物品塔前向计算与当前请求用户彻底解耦，全库数千万件商品的向量 $e_i$ 可离线批量预计算并建入近似最近邻（approximate nearest neighbor，简称 ANN，基于分层导航小世界图或乘积量化的亚线性向量检索结构）内存索引；线上请求到达时仅需执行一次用户塔前向推理算出 $e_u$，即可在数毫秒内检索出内积最高的数百件候选商品。下面的函数演示了多域稀疏嵌入查表池化与双塔内积推荐打分的完整流程。

![高基数稀疏类别特征随机嵌入查表以及双塔离线向量索引粗筛召回与成对点积特征交叉精排两级流水示意图。](fig/recsys_twotower.svg){width=92%}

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

面对粗筛召回的数百件高潜候选，第二级精排模型（如结合线性记忆与深度泛化的 Wide & Deep、融合因子分解机的 DeepFM 以及工业基准深度学习推荐模型（deep learning recommendation model，简称 DLRM）[^615-naumov-2019]）在查出全部 $M$ 个稀疏域嵌入并把连续特征投影对齐至相同维度 $d$ 后，立即对各特征域向量两两计算显式成对点积二阶交叉（产出 $M(M-1)/2$ 个交叉标量），再拼接送入顶层多层感知机输出精细点击率预估。审视底层硬件行为，无论是大图采样中的跨分区邻居特征收集，还是深度推荐中太字节级嵌入表的跨行随机查表，每次从主存搬运 64 至 256 字节的一行嵌入向量往往只伴随不足一次浮点乘加，算术强度低于 0.5 FLOP/Byte，属于典型的内存容量与随机访存带宽受限负载，直接催生了第 7 章与第 8 章将深入剖析的主机与设备异构分级嵌入缓存、热点特征重排及分布式全互连（All-to-All）嵌入分片通信体系；而在序列建模主线上，彻底移除循环网络阻碍训练并行的串行递推链、将软对齐注意力推广为序列内部的全局并行交互，便自然跨入 6.2.1 的 Transformer 自注意力架构。

[^615-naumov-2019]: Maxim Naumov 等人于 2019 年提出深度学习推荐模型（DLRM），确立了底部巨型稀疏嵌入随机查表、中间成对点积交叉与顶部多层感知机的标准范式，成为硬件基准 MLPerf 评测内存容量、随机带宽与全互连通信的代表负载。

## 参考来源

| 来源 | 核心内容与对应知识点 |
| --- | --- |
| Ian Goodfellow, Yoshua Bengio, Aaron Courville, *Deep Learning* (MIT Press, 2016), Chapter 10 | 循环神经网络按时间展开计算图、随时间反向传播推导、双向与深层循环拓扑及门控序列建模体系 |
| Sepp Hochreiter, Jürgen Schmidhuber, "Long Short-Term Memory", *Neural Computation* (1997); Razvan Pascanu, Tomas Mikolov, Yoshua Bengio, "On the Difficulty of Training Recurrent Neural Networks" (ICML, 2013) | 恒定误差线性细胞记忆传送带、循环权重矩阵谱半径导致的梯度消失与爆炸机理以及全局梯度二范数裁剪准则 |
| Dzmitry Bahdanau, Kyunghyun Cho, Yoshua Bengio, "Neural Machine Translation by Jointly Learning to Align and Translate" (ICLR, 2015); Minh-Thang Luong et al., "Effective Approaches to Attention-based NMT" (EMNLP, 2015) | 编码解码器定长上下文向量信息瓶颈分析以及加性、乘性点积软对齐注意力动态上下文汇聚机制 |
| Thomas N. Kipf, Max Welling, "Semi-Supervised Classification with Graph Convolutional Networks" (ICLR, 2017); William L. Hamilton, Rex Ying, Jure Leskovec, "Inductive Representation Learning on Large Graphs" (NeurIPS, 2017); Petar Veličković et al., "Graph Attention Networks" (ICLR, 2018) | 双侧对称度归一化图卷积推导、GraphSAGE 定长扇出邻居采样归纳小批量训练以及局部邻域图注意力聚合 |
| Stanford CS224N *Natural Language Processing with Deep Learning* & CS224W *Machine Learning with Graphs* 课程讲义; Maxim Naumov et al., "Deep Learning Recommendation Model for Personalization and Recommendation Systems" (arXiv:1906.00091, 2019) | 图算子置换不变性与置换等变性公理、深层拉普拉斯低通平滑过平滑理论、DLRM 稀疏嵌入特征交叉架构及随机访存带宽瓶颈分析 |
