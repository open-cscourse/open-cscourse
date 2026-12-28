# 注意力核函数

## 本节逻辑脉络与核心问题

<!-- 大纲 在线归约与分块注意力 -->

![](fig/roadmap.svg){width=74%}

标准注意力实例化 $N \times N$ 分数矩阵受困于片外显存墙，长上下文与小批次解码又面临并行度与启动间隙瓶颈。本节依次剖析在线分块归约、异步微架构演进、稀疏动态调度与持久化超优化。

## 标准注意力的显存墙与 FlashAttention 片上分块

![](fig/flash_dataflow.svg){width=72%}

标准三步实现往返读写 $4 N^2$ 规模的中间矩阵；FlashAttention 在片上流式扫描键值分块并同步重缩放历史指数和与部分输出累加器，将片外显存访存量压缩至 $\Theta(N^2 d^2 / M)$。

## 单遍分块在线 Softmax 与部分输出同步重缩放

```python
def online_softmax_tile_step(m_old, l_old, o_old, scores, v_tile):
    """在单个查询行上结合当前键值分块分数执行一步在线 Softmax 与部分输出重缩放。"""
    m_tile = max(scores)
    if m_tile == -float("inf"):
        return m_old, l_old, o_old
    m_new = max(m_old, m_tile)
    alpha = math.exp(m_old - m_new) if m_old > -float("inf") else 0.0
    p_row = [math.exp(s - m_new) for s in scores]
    l_new = alpha * l_old + sum(p_row)
    o_new = [
        alpha * o_old[p] + sum(p_row[c] * v_tile[c][p] for c in range(len(scores)))
        for p in range(len(o_old))
    ]
    return m_new, l_new, o_new
```

每扫过一个键值块，核函数以重缩放因子 $\alpha = e^{m_{\text{old}} - m_{\text{new}}}$ 同步修正历史指数和 $\ell$ 与未归一化输出分子 $O$，全部键值块结束后再统一除以最终 $\ell$。

## 因果掩码三区剪枝与 Flash-Decoding 切分归约

![](fig/causal_flash_decoding.svg){width=74%}

预填充阶段直接跳过列块起点大于行块终点的严格上三角分块，省去近半数计算；解码阶段沿长键值序列轴切分并行扫描，再借对数指数和状态可结合性无损归约。

## FlashAttention-2/3 异步乒乓流水与 GQA 头组打包

<!-- 大纲 新一代注意力微架构演进 -->

![](fig/fa3_gqa_pipeline.svg){width=74%}

FA-2 翻转外循环至查询块并推迟非矩阵乘除法；FA-3 借 TMA 异步预取与双消费者组乒乓调度隐藏指数开销；GQA 头组打包将同组 $G$ 个查询头拼成矩阵块共享键值读取。

## Flash-Decoding 状态合并与 GQA 算术强度核算

::: {.并排 left=50%}
```python
def merge_flash_decoding_splits(partials):
    """按对数指数和状态精确合并多个键值段算出的 (O_k, m_k, l_k)。"""
    d = len(partials[0][0])
    lses = [m_k + math.log(l_k) for _, m_k, l_k in partials]
    m_all = max(lses)
    lse_all = m_all + math.log(sum(math.exp(v - m_all) for v in lses))
    out = [0.0] * d
    for (o_k, _, _), lse_k in zip(partials, lses):
        w = math.exp(lse_k - lse_all)
        for p in range(d):
            out[p] += w * o_k[p]
    return out
```

```python
def gqa_packed_arithmetic_intensity(n_qh, n_kvh, bc, d, elem_bytes=2):
    """对比解码阶段单个键值块上逐头计算与 GQA 头组打包的算术强度。"""
    g = n_qh // n_kvh
    flops = 2 * (2 * g * bc * d)
    unpacked_b = g * (2 * d + 2 * bc * d) * elem_bytes
    packed_b = (2 * g * d + 2 * bc * d) * elem_bytes
    return {
        "group_size": g,
        "unpacked_ai": round(flops / unpacked_b, 3),
        "packed_ai": round(flops / packed_b, 3),
    }
```
:::

对数指数和归约保证多段并行键值切分数值零损失；当 $G=8$ 时头组打包将解码算术强度由约 `0.99` 抬升至 `7.53` FLOP/Byte。

## 变长因果负载均衡、块稀疏键值跳块与分块线性注意

<!-- 大纲 动态调度、稀疏缓存与变体 -->

![](fig/sparse_linear_schedule.svg){width=75%}

按有效键值块数降序派发消除变长与因果三角尾块失衡；块稀疏键值缓存对齐分块粒度整页跳过低重要度区间；分块线性注意力兼顾跨块状态递推与块内张量核心并行。

## 持久化巨型核函数与三层分层图空间超优化

<!-- 大纲 持久化巨型核函数与超优化 -->

![](fig/megakernel_superopt.svg){width=74%}

常驻持久化巨型核函数依托片上原子依赖图将整层算子与跨卡通信融为一体；Mirage 在内核、线程块与线程三层图空间联合搜索代数等价的分块重排。

## 跨归约边界延迟归一化融合与概率指纹校验

```python
def fused_rmsnorm_linear_tiled(x_vec, weight_mat, tile_k, eps=1e-6):
    """在单遍分块循环内同步累加平方和与未归一化点积，延迟至循环末尾统一除以均方根。"""
    d_in, d_out = len(x_vec), len(weight_mat[0])
    sq_sum = 0.0
    raw_out = [0.0] * d_out
    for k0 in range(0, d_in, tile_k):
        k1 = min(k0 + tile_k, d_in)
        x_tile = x_vec[k0:k1]
        sq_sum += sum(v * v for v in x_tile)
        for j in range(d_out):
            raw_out[j] += sum(x_tile[t] * weight_mat[k0 + t][j] for t in range(k1 - k0))
    inv_rms = 1.0 / math.sqrt(sq_sum / d_in + eps)
    return [v * inv_rms for v in raw_out]
```

超优化器利用乘法对加法的分配律将均方根除数推迟至分块内积归约之后，省去归一化激活的片外显存落地，并在有限域 $\mathbb{Z}_p$ 上借随机整数指纹微秒级核验等价性。
