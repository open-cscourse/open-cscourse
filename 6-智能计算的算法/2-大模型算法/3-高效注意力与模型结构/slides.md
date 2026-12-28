# 高效注意力与模型结构

## 本节逻辑脉络与核心问题

<!-- 大纲 注意力复杂度与键值压缩 -->

![](fig/roadmap.svg){width=73%}

标准稠密架构受困于长序列二次预填充算力、解码键值缓存带宽墙及前馈层参数算力刚性绑定。本节依次剖析键值潜压缩、稀疏与线性注意力、状态空间混合骨干及混合专家协同设计。

## 从多头注意力到分组共享与多头潜注意力

![](fig/kv_compression.svg){width=74%}

GQA 按组共享键值头将缓存压缩至 $n_{kv} / n_h$；MLA 将键值联合下投影为共享潜向量 $c_t^{KV}$ 并配单头解耦位置键 $k_t^R$，解码期经矩阵吸收免去显式解压以成倍释放带宽。

## 键值缓存体积核算与潜空间压缩收益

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

在 60 层、128 头、`bf16` 配置下，单词元键值缓存由标准 MHA 的 `3.93 MB` 降至 8 组 GQA 的 `245.8 KB`，采用 MLA 后仅需 `69.1 KB`，压缩达 `56.89` 倍。

## 滑动窗口汇聚稀疏与核化结合律线性注意力

<!-- 大纲 稀疏与核化线性注意力 -->

![](fig/sparse_linear_attn.svg){width=74%}

窗口稀疏保留首部全局汇聚词元稳住归一化分母，原生稀疏注意力以硬件连续块实现动态筛选；核化线性注意力借助非负映射 $\phi(\cdot)$ 将计算翻转为右结合 $\phi(Q)(\phi(K)^\top V)$。

## 右结合固定状态矩阵递推消除键值缓存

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

解码仅维护尺寸恒为 $d_h \times d_v$ 的状态矩阵 $S_i$，单步耗时 $O(1)$，但受限于 $d_h$ 维正交基上限，长序列无衰减叠加存在串扰损耗。

## 选择性状态空间与线性加全注意力交错骨干

<!-- 大纲 状态空间模型与混合架构 -->

![](fig/ssm_hybrid.svg){width=73%}

Gated DeltaNet 以正交擦除修正状态串扰，Mamba 令步长 $\Delta_t$ 与读写投影依赖输入以按内容重置或保持记忆；混合架构交错多数零缓存线性层与少数门控全注意力层以兼顾效率与精确检索。

## 结合律二元算子与对数深度并行关联扫描

::: {.并排 left=48%}
```python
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

二元仿射复合算子 $(a_2 a_1, a_2 u_1 + u_2)$ 严格满足结合律，使时变选择性状态空间可在片上缓存以 $O(\log N)$ 并行深度完成扫描。

## 细粒度加共享专家路由与无损偏置负载均衡

<!-- 大纲 混合专家与软硬件协同设计 -->

![](fig/moe_routing.svg){width=74%}

细粒度拆分成倍拓展专家组合空间，常驻共享专家剥离共性语法知识；路由器仅在选路排序时叠加动态偏置 $\text{Top-}K(s_{i,t} + b_i)$，加权仍用原始无偏亲和度，零梯度干扰即可消除路由坍塌。

## 无辅助损失动态偏置路由与软硬件协同准则

::: {.并排 left=50%}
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

结合维度对齐张量核心、节点限制专家路由、多词元预测与双随机流形约束超连接，现代结构实现了同底层算子与通信拓扑的深度协同。
