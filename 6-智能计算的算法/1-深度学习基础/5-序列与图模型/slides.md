# 序列与图模型

## 变长序列与非欧拓扑对定长网格假设的突破

<!-- 大纲 循环状态递推与时间反向传播 -->

$$P(x_1, \dots, x_T) = \prod_{t=1}^{T} P(x_t \mid x_1, \dots, x_{t-1}), \qquad x_t = E^\top e_{w_t} \in \mathbb{R}^{d_x}$$

| 数据与模型形态 | 局部结构特征 | 核心权重共享算子 |
| --- | --- | --- |
| 平坦向量与规则图像 | 维度固定或规则网格方位固定 | 全连接矩阵或空间平移卷积核 |
| 动态变长时间序列 | 长度可变且存在跨数十步因果依赖 | 沿时间步复用的循环状态转移矩阵 |
| 非欧几里得关系图 | 节点度数任意且邻居集合无几何次序 | 边共享消息函数与置换不变集合聚合 |

多层感知机受困于静态输入列宽，局部滑动卷积受限于有限窗口感受野且无法在无序邻域上定义空间方位。序列与图模型分别沿时间轴共享状态转移权重、沿拓扑连边共享对称聚合算子，同时借助词嵌入查表将离散符号映射至稠密语义空间。

## 循环状态递推与随时间反向传播连乘病态

![](fig/rnn_bptt.svg){width=64%}

简单循环网络跨时间步复用权重递推 $h_t = \tanh(W_{hh} h_{t-1} + W_{xh} x_t + b_h)$，令模型参数总量彻底独立于序列长度 $T$。展开执行随时间反向传播时，跨步偏导含单步雅可比矩阵连乘，引发长程梯度指数衰减或发散，且 $h_t$ 对 $h_{t-1}$ 的串行依赖阻碍了训练期在序列维并行计算。

## 全局梯度二范数裁剪与下降方向保持

::: {.并排 left=55%}

```python
def clip_grad_l2_norm(grads, max_norm, eps=1e-12):
    """按全局二范数上限 max_norm 等比例缩放梯度向量，抑制梯度爆炸且保持下降方向不变。"""
    total_norm = math.sqrt(sum(g * g for g in grads))
    scale = min(1.0, max_norm / (total_norm + eps))
    clipped = [g * scale for g in grads]
    return clipped, total_norm
```

$$\frac{\partial h_t}{\partial h_k} = \prod_{\tau = k + 1}^{t} \operatorname{diag}(1 - h_\tau^2) \, W_{hh}$$

$$g \leftarrow \min\!\left(1, \frac{\tau}{\|g\|_2 + \epsilon}\right) g$$

当循环转移矩阵谱半径 $\rho(W_{hh}) > 1$ 时，跨步回传梯度随时间距离呈指数级发散并易触发数值上溢。按全局二范数上限统一缩放可在严格保持参数下降余弦方向不变的前提下截断悬崖异常步长，而梯度消失则须重构前向加性通路加以根治。

:::

## LSTM 细胞状态加法传送带与门控矩阵乘融合

<!-- 大纲 门控记忆通路与动态软注意力 -->

![](fig/lstm_cell.svg){width=64%}

长短期记忆网络单独开辟线性累加细胞状态 $c_t = f_t \odot c_{t-1} + i_t \odot \tilde{c}_t$，直接主干偏导退化为对角阵 $\operatorname{diag}(f_t)$，在遗忘门接近 1 的关键记忆维上可跨百步无损传导梯度。门控循环单元以双门合并将参数由 4 组精简为 3 组，底层实现均将多门权重纵向拼成单次通用矩阵乘法以抬升算术强度。

## 编码解码器定长瓶颈转向动态软对齐注意力

![](fig/seq2seq_attn.svg){width=64%}

早期编码解码器把任意长度源句强行压缩进单一定长末态向量 $c = h_{T_x}^{\text{enc}}$，导致长句句首早期语义在多步递推覆写中严重丢失。软对齐注意力保留源序列全部编码状态构成显存记忆库，令解码步按相关性分数动态提取任意远距位置特征，将跨序列梯度路径缩短至 $\mathcal{O}(1)$。

## 乘性点积软对齐注意力的数值稳定实现

::: {.并排 left=55%}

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

$$\alpha_{t, s} = \frac{\exp(e_{t, s} - m_t)}{\sum_{s'=1}^{T_x} \exp(e_{t, s'} - m_t)}$$

$$c_t = \sum_{s=1}^{T_x} \alpha_{t, s} h_s^{\text{enc}}$$

解码状态 `dec_h` 与全体源编码状态 `enc_states` 直接取向量内积打分，批量计算时可归约为高吞吐稠密矩阵乘法。减去打分行最大值消除指数上溢后加权合成动态上下文，若进一步抽除底部串行循环骨架即演进为 Transformer 自注意力架构。

:::

## 非规则图压缩稀疏行表示与置换等变消息传递

<!-- 大纲 图消息传递、过平滑与深度推荐 -->

![](fig/graph_csr_mpnn.svg){width=64%}

压缩稀疏行利用 `row_ptr` 与 `col_idx` 连续存放非零连边，将稀疏大图的拓扑存储开销由 $\mathcal{O}(N^2)$ 压缩至 $\mathcal{O}(|V| + |E|)$。消息传递框架对无序邻居集合施加求和、均值或注意力等对称聚合算子并在全图共享权重，严格保障节点重编号下的置换等变性 $F(P X, P A P^\top) = P F(X, A)$。

## 图卷积双侧度归一化与多层堆叠过平滑退化

![](fig/gcn_oversmoothing.svg){width=64%}

图卷积算子引入显式自环保留节点自身特征，并以双侧对称度归一化系数 $1 / \sqrt{\tilde{d}_i \tilde{d}_j}$ 平衡大度枢纽与小度边缘节点的激活幅值。由于该算子是谱半径为 1 的低通平滑滤波器，堆叠过深会使携带判别差异的非主谱分量指数归零，导致连通图节点表征趋于共线而丧失分类边界。

## 深层图网络节点特征离散度坍缩定量追踪

::: {.并排 left=55%}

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

$$H^{(l+1)} = \sigma\!\left(\tilde{D}^{-1/2} \tilde{A} \tilde{D}^{-1/2} H^{(l)} W^{(l)}\right)$$

$$\lim_{L \to \infty} \left(\tilde{D}^{-1/2}\tilde{A}\tilde{D}^{-1/2}\right)^L = u_1 u_1^\top$$

在 5 节点连通测试图上，全图节点特征围绕质心的平均平方离散度从初层 1.4696 经 4 层与 20 层传播后单调坍缩至 $3.52 \times 10^{-3}$ 与 $1.02 \times 10^{-3}$。构建深层图网络须显式混入初始输入特征残差 $H^{(0)}$ 或随机丢边以维系表征判别力。

:::

## 大图定长扇出邻居采样与跨分区随机访存挑战

![](fig/gnn_sampling_cache.svg){width=64%}

GraphSAGE 自顶向下逐跳随机采样固定扇出上限 $(s_1, s_2)$ 个邻居，抑制全图 $K$ 跳邻域 $\mathcal{O}(\bar{d}^K)$ 指数膨胀并支持十亿级动态图归纳小批量训练。然而顺着稀疏邻居索引跨远距内存分区搜集非连续特征行时空间局部性极差，频繁引发末级缓存缺失并使吞吐受限于随机访存带宽。

## 工业推荐稀疏嵌入查表、双塔召回与交叉精排

![](fig/recsys_twotower.svg){width=64%}

现代工业推荐将用户与物品二部交互图映射为数十个高基数稀疏类别特征域在百吉字节级嵌入表上的跨行随机查表。召回阶段借助用户塔与物品塔解耦内积支撑全库商品向量离线建近似最近邻索引毫秒粗筛，精排阶段则通过显式成对点积二阶交叉与顶层多层感知机输出精细点击率预估。

## 高基数稀疏嵌入查表池化与双塔内积推荐打分

::: {.并排 left=55%}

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

$$\hat{y}_{u, i} = \langle e_u, e_i \rangle$$

双塔解耦结构令线上服务只需实时计算一次用户塔输出 $e_u$，即可在离线构建的物品向量索引库中完成亚线性检索。底层巨型嵌入表的跨行随机读取每搬运一行内存不足一次浮点乘加，属于典型的内存容量与随机带宽受限负载。

:::
