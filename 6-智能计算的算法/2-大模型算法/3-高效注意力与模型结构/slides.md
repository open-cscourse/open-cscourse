# 高效注意力与模型结构

## 从多头注意力到分组共享与多头潜注意力
<!-- 大纲 注意力复杂度与键值潜压缩 -->

![](fig/gqa_mla_cache.svg){width=64%}

- 自回归解码的私有键值缓存无法跨请求复用，使 BF16 注意力核计算访存比固定在约 $1\text{ FLOP/Byte}$ 并受限于显存带宽。
- 分组查询注意力 GQA 按组共享键值头将缓存降至 $n_{kv}/n_h$，多头潜注意力 MLA 进一步将键值联合压缩为低维潜向量 $c_t^{KV}$ 与单头位置键 $k_t^R$。

## 多头潜注意力的推理矩阵吸收与解耦位置编码

![](fig/mla_absorption.svg){width=64%}

- 推理期利用矩阵结合律将 $(W^{UK,(r)})^\top$ 预先吸收进查询投影、将 $W^{UV,(r)}$ 吸收进输出投影，直接读取共享潜向量而免去显式解压。
- 解耦旋转位置编码把相对位置旋转隔离在单头共享位置键 $k_j^R$ 通道内，消除了动态旋转矩阵 $R_{t-j}$ 对常数矩阵合并的阻断。

## 键值缓存字节核算与潜空间矩阵吸收实现

::: {.并排 left=55%}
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
```

```python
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
:::

60 层 128 头 BF16 下，MLA 将单词元缓存从 3.75 MiB 压至 67.5 KiB（56.89 倍），吸收与解压得分误差仅 $3.51 \times 10^{-17}$。

## 汇聚滑动窗口与硬件块对齐原生稀疏注意力
<!-- 大纲 稀疏与核化线性注意力 -->

![](fig/sparse_attention_patterns.svg){width=64%}

- 永久保留首部汇聚词元配合近邻滑动窗口可承接 Softmax 富余概率质量，以 $O(N(w+g)d)$ 线性算力维持流式长文本困惑度稳定。
- 原生稀疏注意力 NSA 按 64 词元连续显存块并行融合块池化粗筛、Top-$k$ 连续块精选与局部窗口，将理论稀疏度转化为张量核心实测加速。

## 核化右结合状态递推与门控增量正交擦写

![](fig/linear_delta_state.svg){width=64%}

- 非负核特征映射将注意力改写为右结合 $\phi(Q)(\phi(K)^\top V)$，解码仅维护固定 $d_h \times d_v$ 状态矩阵 $S_t$，彻底消除随序列增长的键值缓存。
- 门控增量网络通过 $S_t = \alpha_t S_{t-1}(I - \beta_t k_t k_t^\top) + \beta_t k_t v_t^\top$ 先沿当前键方向正交擦除旧冲突绑定，显著缓解定长状态的子空间串扰。

## 因果核化线性注意力的固定状态递推实现

::: {.并排 left=55%}
```python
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

```python
def positive_feature_map(vec):
    """核化线性注意力的非负特征映射 phi(x) = elu(x) + 1。"""
    return [(v + 1.0) if v >= 0.0 else math.exp(v) for v in vec]
```
:::

右结合递推将预填充降至 $O(N d d_h)$、解码单步降至 $O(d_h d_v)$，与二次展开形式的最大绝对误差仅为 $2.22 \times 10^{-16}$。

## 选择性状态空间离散化与对数深度并行扫描
<!-- 大纲 状态空间与交错混合架构 -->

![](fig/mamba_parallel_scan.svg){width=64%}

- Mamba 令步长 $\Delta_t$ 与读写投影 $B_t, C_t$ 动态依赖当前输入，大步长重置旧状态以锁存关键语义，小步长冻结隐状态以跨越无关噪声。
- 零阶保持离散化后的一阶时变仿射递推满足二元复合结合律，可在片上 SRAM 内以 $O(\log N)$ 并行深度完成前缀扫描。

## 零阶保持离散化与并行关联前缀扫描实现

::: {.并排 left=55%}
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
```

```python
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
:::

二元复合算子 $(a_2 a_1, a_2 u_1 + u_2)$ 严格满足结合律，使并行前缀扫描与串行时间步递推的全序列最大误差仅为 $1.39 \times 10^{-17}$。

## 线性与全注意力交错混合骨干及门控抑离群值

![](fig/hybrid_gated_backbone.svg){width=64%}

- 按 3 比 1 周期穿插零键值缓存线性层与全注意力层，可在削减四分之三键值缓存的同时完整保留超长上下文精确内容检索能力。
- 查询键均方根归一化 QK-Norm 配合逐元素门控支路 $\odot \sigma(X W_G)$ 赋予注意力头输出零向量的自由度，从源头消除汇聚词元上的极端激活尖峰。

## 细粒度共享专家架构与无辅助损失偏置均衡
<!-- 大纲 混合专家与软硬件协同设计 -->

![](fig/moe_bias_free_routing.svg){width=64%}

- 细粒度专家拆分在不增加激活算力的前提下指数拓展专家组合空间，常驻共享专家确定性承载高频共性知识以促进路由专家正交分化。
- 无辅助损失策略仅在离散选路时使用加偏置分数 $\text{Top-}K(s_{i,t} + b_i)$，门控加权仍用原始无偏亲和度 $s_{i,t}$，彻底避免均衡惩罚梯度干扰语义学习。

## 无辅助损失动态偏置路由与闭环更新实现

::: {.并排 left=55%}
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
```

```python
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
:::

偏斜流量下，批次计数闭环在 15 步内将最大专家与均值负载比从 4.00 收敛至 1.00，门控权重保持无偏归一化。

## 前沿结构创新与软硬件系统协同设计准则

| 协同维度 | 代表算法结构 | 解决的系统瓶颈与协同收益 |
| --- | --- | --- |
| 矩阵与并行对齐 | $d_h \in \{64, 128, 256\}$，GQA 头数取 2 的幂次 | 对齐张量核心分块与多卡张量并行整除切分，消除尾块填充浪费 |
| 通信与查表解耦 | 节点限制路由、Latent MoE 潜压缩、条件记忆哈希表 | 顺应机内与跨机带宽层级，将静态事实检索剥离出浮点矩阵算力 |
| 前瞻监督与生成 | 多词元预测 MTP、掩码与块扩散语言模型 DLM | 加密预训练长程规划梯度，原生提供投机解码草稿头或并行去噪生成 |
| 多流稳定与低比特 | 双随机流形约束超连接 mHC、QK-Norm 与门控注意力 | 约束百层残差混合谱范数上界并消除激活离群值，支撑全流程 FP8 训练推理 |

现代基础架构将矩阵维度、稀疏粒度、路由拓扑与数值动态范围同底层硬件紧密对齐，为后续高效微调对齐与分布式训练推理系统奠定了结构基石。
