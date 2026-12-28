# 序列与图模型

## 本节逻辑脉络与核心问题

<!-- 大纲 循环神经网络与时间反向传播 -->

![](fig/roadmap.svg){width=74%}

定长全连接与规则网格卷积难以处理变长因果序列与任意非欧拓扑图。本节依次剖析循环递推与时间反向传播、门控记忆与软对齐序列映射，以及消息传递图网络与稀疏嵌入推荐模型。

## 循环状态递推与随时间反向传播（BPTT）

![](fig/rnn_bptt.svg){width=75%}

循环网络沿时间步共享转移权重 $h_t = \tanh(W_{hh} h_{t-1} + W_{xh} x_t + b_h)$；展开反向求导含单步雅可比连乘 $\prod_{\tau=k+1}^t \operatorname{diag}(1 - h_\tau^2) W_{hh}$，引发长程梯度消失或爆炸且阻碍序列维并行训练。

## 全局梯度范数裁剪与长程衰减治理

$$\frac{\partial h_t}{\partial h_k} = \prod_{\tau = k + 1}^{t} \operatorname{diag}(1 - h_\tau^2) \, W_{hh}, \qquad g \leftarrow \min\!\left(1, \frac{\tau}{\|g\|_2 + \epsilon}\right) g$$

```python
def clip_grad_l2_norm(grads, max_norm, eps=1e-12):
    """按全局二范数上限 max_norm 等比例缩放梯度向量，抑制梯度爆炸且保持下降方向不变。"""
    total_norm = math.sqrt(sum(g * g for g in grads))
    scale = min(1.0, max_norm / (total_norm + eps))
    clipped = [g * scale for g in grads]
    return clipped, total_norm
```

当循环权重谱半径显著大于 $1$ 时反向梯度呈指数暴涨，全局二范数裁剪在不改变下降余弦方向的前提下安全约束更新步长；梯度消失则须改造前向结构引入加性门控记忆通路加以化解。

## LSTM 加性记忆通路与 GRU 门控合并

<!-- 大纲 门控循环网络与序列到序列 -->

![](fig/lstm_cell.svg){width=75%}

LSTM 单独开辟细胞状态 $c_t = f_t \odot c_{t-1} + i_t \odot \tilde{c}_t$，主干偏导 $\operatorname{diag}(f_t)$ 避开稠密矩阵连乘损耗；GRU 以单门联动遗忘与写入将参数缩减至 $3$ 组，工程实现均将多门拼接为单次融合矩阵乘法。

## 从定长瓶颈 Seq2Seq 到软对齐注意力

![](fig/seq2seq_attn.svg){width=75%}

早期编码解码架构把任意长度源句挤压进单一定长末态向量 $c = h_{T_x}^{\text{enc}}$ 导致长句句首丢失；软对齐注意力保留全部源编码状态按相关性动态检索，将跨序列梯度路径缩短至 $\mathcal{O}(1)$ 并通向自注意力。

## 乘性点积软对齐注意力动态上下文计算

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

解码器以当前状态 `dec_h` 与全部源位置编码状态做内积打分（批量训练时可直接合并为高吞吐矩阵乘法），经最大值平移 Softmax 归一化后加权汇聚出当步专属上下文向量。

## 图置换对称约束与消息传递图神经网络

<!-- 大纲 图神经网络与深度推荐模型 -->

![](fig/gnn_recsys.svg){width=75%}

图算子须对无序邻居施加强对称聚合以满足节点重编号置换等变性 $F(P X, P A P^\top) = P F(X, A)$；GCN 采用 $\tilde{D}^{-1/2}\tilde{A}\tilde{D}^{-1/2}$ 双侧度归一化，GraphSAGE 与 GAT 则分别拓展了邻居采样归纳学习与动态边注意力。

## 深层图网络过平滑机理与特征离散度度量

$$H^{(l+1)} = \sigma\!\left(\tilde{D}^{-1/2} \tilde{A} \tilde{D}^{-1/2} H^{(l)} W^{(l)}\right), \qquad \lim_{L \to \infty} \left(\tilde{D}^{-1/2}\tilde{A}\tilde{D}^{-1/2}\right)^L = u_1 u_1^\top$$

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

对称归一化邻接算子本质是谱半径为 $1$ 的低通平滑滤波器；堆叠过深会使高频判别特征呈指数坍缩、连通图内节点特征趋同而难以分类，需结合初始残差跳跃或边随机丢弃加以抑制。

## 高基数稀疏嵌入查找与双塔推荐内积打分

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

双塔模型支持候选物品向量离线建近似最近邻索引以实现毫秒级召回，精排模型进一步引入显式二阶特征交叉；底层海量嵌入表跨行随机查表算术强度极低，受限于内存容量与随机访存带宽。
