# 稀疏与混合专家核函数

## 本节逻辑脉络与核心挑战

<!-- 大纲 稀疏格式与硬件结构化稀疏 -->

![](fig/roadmap.svg){width=74%}

稀疏剪枝、三维点云与混合专家路由打破了稠密张量的规整访存假设。本节围绕“把不规则稀疏重组为紧凑分块矩阵乘”主线，依次剖析结构化稀疏、子流形点云卷积与无丢弃混合专家核函数。

## 稀疏存储格式演进与幂律负载均衡

![](fig/sparse_formats_spmm.svg){width=75%}

从 COO 到 CSR 再到块压缩 BSR，单位非零元分摊的索引开销逐级降低且恢复张量核心连续微块访存；面对幂律长尾行分布，按非零元总数均分工作量可消除超长重行的单核拖尾。

## 按非零元总数均分的二分定位核函数

```python
def partition_csr_by_nnz(row_ptr, num_blocks):
    """按非零元总数均分工作量，用二分查找定位每个线程块的起止非零元与行号。"""
    total_nnz = row_ptr[-1]
    chunk = math.ceil(total_nnz / num_blocks) if total_nnz > 0 else 0
    tasks = []
    for bid in range(num_blocks):
        nz_start = min(bid * chunk, total_nnz)
        nz_end = min((bid + 1) * chunk, total_nnz)
        if nz_start >= nz_end:
            continue
        r_start = bisect.bisect_right(row_ptr, nz_start) - 1
        r_end = bisect.bisect_right(row_ptr, nz_end - 1) - 1
        tasks.append((nz_start, nz_end, r_start, r_end))
    return tasks
```

每个线程块认领等量非零元区间并在单调的 `row_ptr` 上执行 $O(\log M)$ 二分查找，既能把连续短行合并进单块，又能把独占上万非零元的超长重行拆给多块并发归约。

## 硬件原生二比四结构化稀疏数据通路

![](fig/semi_structured_2to4.svg){width=74%}

每连续 4 个权重保留至多 2 个非零元并附带两个 2 比特相对列索引（半精度下净省 $43.75\%$ 权重显存），运行期直接门控四选二硬件多路选择器挑出匹配激活，使稀疏张量核心算力翻倍。

## 稀疏张量核心的两位索引多路选通计算

```python
def sparse_gemm_2to4(x_dense, w_comp, meta_nibbles, n_tokens, m_out, k_in):
    """模拟稀疏张量核心的两位索引多路选择器计算 Y = X * W^T。"""
    y_out, groups = [0.0] * (n_tokens * m_out), k_in // 4
    for t in range(n_tokens):
        for r in range(m_out):
            acc = 0.0
            for g in range(groups):
                nib = meta_nibbles[r * groups + g]
                i0, i1 = nib & 0x3, (nib >> 2) & 0x3
                w0, w1 = w_comp[(r * groups + g) * 2 : (r * groups + g) * 2 + 2]
                acc += x_dense[t * k_in + g * 4 + i0] * w0 + x_dense[t * k_in + g * 4 + i1] * w1
            y_out[t * m_out + r] = acc
    return y_out
```

稠密激活保持规整合并读取，4 比特元数据拆出两个 2 比特偏移选通匹配激活项，内层归约步数减半且彻底消除线程束控制流发散。

## 三维点云子流形稀疏卷积与规则映射表

<!-- 大纲 三维点云子流形稀疏卷积 -->

![](fig/submanifold_spconv.svg){width=76%}

面向空间占用率不足 $5\%$ 的三维点云，子流形稀疏卷积通过空间坐标哈希表找出各偏移下双端均活跃的配对列表 $R_k$，解耦为无空算的邻域收集、紧凑稠密矩阵乘与散射累加流水。

## 无丢弃混合专家的三步协同核函数链

<!-- 大纲 无丢弃混合专家核函数链 -->

![](fig/dropless_moe_pipeline.svg){width=76%}

动态 Top-K 路由下各专家词元数实时波动且高度偏斜；无丢弃三步核函数链依次通过块对齐前缀和派发、设备端二分寻址的持久化分组矩阵乘与反向加权合并，兼顾零丢弃与零主机同步。

## 混合专家的块对齐前缀和重排派发

```python
def moe_permute_align(tokens, topk_ids, num_experts, block_m):
    """统计各专家词元数，按 block_m 向上取整求前缀和，重排词元并记录反向索引。"""
    num_tokens, hidden, top_k = len(tokens), len(tokens[0]), len(topk_ids[0])
    counts = [sum(e == idx for row in topk_ids for e in row) for idx in range(num_experts)]
    expert_offsets = [0]
    for c in counts:
        expert_offsets.append(expert_offsets[-1] + (((c + block_m - 1) // block_m) * block_m if c else 0))
    permuted_x = [[0.0] * hidden for _ in range(expert_offsets[-1])]
    inv_map = [[0] * top_k for _ in range(num_tokens)]
    cursors = list(expert_offsets[:-1])
    for t, row in enumerate(topk_ids):
        for slot, e in enumerate(row):
            permuted_x[cursors[e]], inv_map[t][slot] = list(tokens[t]), cursors[e]
            cursors[e] += 1
    return permuted_x, expert_offsets, inv_map, counts
```

仅将非空专家的尾块向上补齐为 $B_M$ 倍数（空专家占 `0` 行），既保证持久化分组矩阵乘的分块地址对齐，又把总填充严格限制在 $E(B_M - 1)$ 行以内。

## 反向索引表驱动的零争用门控加权合并

```python
def moe_unpermute_combine(permuted_y, inv_map, topk_weights):
    """按反向索引读取每个词元激活的多个专家输出，乘以门控概率权重原位归约还原。"""
    num_tokens = len(inv_map)
    top_k = len(inv_map[0])
    out_dim = len(permuted_y[0])
    combined = [[0.0] * out_dim for _ in range(num_tokens)]
    for t in range(num_tokens):
        for slot in range(top_k):
            src_row = inv_map[t][slot]
            gate_w = topk_weights[t][slot]
            for c in range(out_dim):
                combined[t][c] += gate_w * permuted_y[src_row][c]
    return combined
```

合并核函数以原始词元 $t$ 为并行网格维度，按 `inv_map` 收集 $K$ 份专家结果并在片上寄存器内完成门控概率加权求和，彻底避免多线程争写同一输出行的全局原子冲突。
