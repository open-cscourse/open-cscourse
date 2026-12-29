# 注意力核函数

## 二次方显存墙与 FlashAttention 片上分块
<!-- 大纲 在线归约与分块注意力 -->

![](fig/flash_dataflow.svg){width=64%}

标准三步实现在片外 HBM 中显式实例化 $N \times N$ 规模的中间矩阵 $S$ 与 $P$，序列长度 32768 时单头单张矩阵即占用 2 GiB 并产生 $4 N^2$ 往返流量。FlashAttention 将查询块 $Q_i$ 与统计量常驻片上存储，流式扫描键值块同步重缩放累加器，将空间复杂度降至 $O(N d)$ 且片外访存量压缩至 $\Theta(N^2 d^2 / M)$。

## 单遍分块在线 Softmax 与输出累加器同步重缩放

::: {.并排 left=55%}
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

每扫过一个键值分块，核函数先更新局部上界 $m_{\text{new}} = \max(m_{\text{old}}, m_{\text{tile}})$，使所有指数自变量恒不大于零，从根源上杜绝浮点上溢。历史指数分母 $\ell_{\text{old}}$ 与未归一化输出分子 $O_{\text{old}}$ 同步乘以公因子 $\alpha = e^{m_{\text{old}} - m_{\text{new}}}$，循环结束后仅需一次向量除法即可得到精确输出。
:::

## 预填充因果掩码三区剪枝与解码并行切分

![](fig/causal_flash_decoding.svg){width=64%}

预填充阶段依据二维分块坐标直接跳过满足 `k_start > q_end - 1` 的严格上三角块，严格下三角块免去比较指令满速运行矩阵乘，长序列下省去近半数计算。单查询解码阶段 $N_q = 1$ 并发度不足，Flash-Decoding 将历史键值缓存切分为 $S$ 段交由不同线程块并发扫描以铺满全卡流式多处理器。

## Flash-Decoding 对数指数和无损状态归约

::: {.并排 left=55%}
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

第 $k$ 个键值切分段独立算出局部归一化输出 $O_k$ 与对数指数和标量 $\text{lse}_k = m_k + \ln \ell_k$。合并阶段利用对数指数和的结合律算出全局 $\text{lse}_{\text{all}}$，按精确权重 $w_k = e^{\text{lse}_k - \text{lse}_{\text{all}}}$ 加权求和即可抵消局部分母，实现零误差并行归约。
:::

## FlashAttention 三代核函数的微架构演进对比
<!-- 大纲 新一代异步微架构与头组打包 -->

| 对比维度 | FlashAttention-1 | FlashAttention-2 | FlashAttention-3 |
| --- | --- | --- | --- |
| 循环内外层顺序 | 外层键值块、内层查询块 | 外层查询块、内层键值块 | 外层查询块配合持久化队列 |
| 块内线程束分工 | 切分键矩阵，经共享内存归约 | 切分查询矩阵，寄存器零通信 | 生产者 TMA 束与双消费者组 |
| 非矩阵乘控制 | 每步除以 $\ell_{\text{new}}$ | 推迟除法至循环尾声执行一次 | 双组乒乓掩盖指数与分块量化 |
| 峰值算力利用率 | A100 达 25% 至 40% | A100 达 50% 至 73% | H100 支持 FP8 达约 75% |

FA-2 翻转内外层循环使输出累加器全程驻留寄存器，并推迟标量除法以压低慢速向量与特殊函数指令占比。FA-3 针对异步张量硬件分离数据搬运与算术执行角色，充分重叠异构执行管线。

## 线程束角色分化与双消费者组异步乒乓重叠

![](fig/fa3_pingpong.svg){width=64%}

专职生产者线程束让出多余寄存器配额，通过硬件满空事务屏障驱动 TMA 引擎后台环形预取后续键值分块。两组消费者线程束组错开半拍运行，令张量核心 `WGMMA` 矩阵乘与特殊函数单元指数重缩放并发重叠，并借阿达玛正交旋转摊平离群通道以保障 FP8 量化精度。

## 分组查询注意力头组打包与矩阵化折叠

![](fig/gqa_packing.svg){width=64%}

单步解码按单个查询头划分线程块时，计算退化为单行向量乘矩阵，既无法填满张量核心指令宽度，又重复读取共享键值块 $G$ 次。头组打包在内存视图上将同属一个键值组的 $G$ 个查询头折叠为 $G \times d$ 矩阵块，单次加载键值块至片上 SRAM 即可驱动张量核心矩阵乘。

## 分组查询注意力解码算术强度定量核算

::: {.并排 left=55%}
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

在 $H_q = 32, H_{kv} = 4$（组大小 $G = 8$）、$B_c = 128, d = 128$ 的主流半精度配置下，未打包逐头解码算术强度仅为 0.992 FLOP/Byte。实施头组打包共享单次键值读取后，算术强度跃升至 7.529 FLOP/Byte，提升达 7.59 倍。
:::

## 变长因果动态调度与分页块稀疏键值缓存
<!-- 大纲 动态调度、稀疏缓存与线性变体 -->

![](fig/varlen_sparse_kv.svg){width=64%}

变长序列拼接与因果三角工作量使首尾查询块耗时相差数十倍，采用首尾折叠或按有效键值块数降序动态认领可消除长尾等待。分页块稀疏键值缓存将稀疏筛选粒度对齐内循环分块宽度 $B_c$，借轻量页级摘要整页跳过无关区间，同时通过 `score_mod` 与 `mask_mod` 钩子内联定制变体。

## 变长因果分块按工作量降序动态派发

::: {.并排 left=55%}
```python
def schedule_causal_work_tiles(seq_lens, br, bc, num_sms):
    """对比变长因果注意力分块在顺序静态分配与按工作量降序动态派发下的负载峰值。"""
    work_costs = []
    for seq_len in seq_lens:
        num_q_tiles = math.ceil(seq_len / br)
        for q_blk in range(num_q_tiles):
            q_end = min((q_blk + 1) * br, seq_len)
            # 因果掩码下第 q_blk 个查询块仅需扫描列起点不超过 q_end - 1 的键值分块
            active_kv_tiles = math.ceil(q_end / bc)
            work_costs.append(active_kv_tiles)

    # 朴素顺序轮转分配容易使长序列底部重负载分块扎堆落在少数计算核心上
    naive_loads = [0] * num_sms
    for idx, cost in enumerate(work_costs):
        naive_loads[idx % num_sms] += cost

    # 按有效键值块数降序排列并动态派发给当前累计负载最轻的计算核心
    dynamic_loads = [0] * num_sms
    for cost in sorted(work_costs, reverse=True):
        lightest_sm = min(range(num_sms), key=lambda s: dynamic_loads[s])
        dynamic_loads[lightest_sm] += cost

    return {"naive_max": max(naive_loads), "dynamic_max": max(dynamic_loads), "ideal_avg": sum(work_costs) / num_sms}
```

静态轮转派发容易令多条长样本底部的重负载块集中落入同一流式多处理器。最长处理时间优先（LPT）策略让重负载块在核函数启动初期并发消化，利用零碎轻块在尾声自动填平各核心完工时间差。
:::

## 分块并行线性注意力与跨宏块状态传递

![](fig/chunk_linear_attn.svg){width=64%}

线性注意力与状态空间对偶模型去除行指数归一化后，纯自回归递推虽具 $O(N d^2)$ 复杂度，但串行依赖无法利用张量核心。分块并行前缀递推在宏块间仅传递 $d \times d$ 紧凑状态矩阵 $H_{[c]}$，在宏块内同时用张量核心并行计算跨块贡献 $Q_{[c]} H_{[c-1]}$ 与片上局部因果贡献。

## 持久化巨型核函数与多层图空间超优化
<!-- 大纲 持久化巨型核函数与超优化 -->

![](fig/megakernel_superopt.svg){width=64%}

常驻持久化巨型核函数按物理 SM 数启动唯一内核，借二级缓存原子到达计数器实现跨算子分块级接力，并用对称显存指针在核内重叠跨卡通信。Mirage 在内核、线程块与线程三层图空间联合枚举跨归约边界重排，避免单层固定边界规则局限于逐点融合。

## 跨归约边界延迟归一化融合与概率指纹校验

::: {.并排 left=55%}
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

超优化器利用乘法对加法的分配律，在单遍分块循环内同步累加平方和与未缩放矩阵内积，将均方根除法推迟至循环末尾统一执行。校验器在有限域 $\mathbb{Z}_p$ 整数环上抽样计算零舍入误差的概率指纹，在微秒级时间内精准剔除代数不等价的候选分块图。
:::
