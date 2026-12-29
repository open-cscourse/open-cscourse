# 稀疏与混合专家核函数

## 稀疏矩阵存储格式与访存粒度演进
<!-- 大纲 稀疏存储格式与负载均衡 -->

![](fig/sparse_formats.svg){width=64%}

- 无结构随机稀疏同时破坏全局内存合并访存、线程束控制流一致性与张量核心规整微块调度门槛。
- 压缩稀疏行格式 CSR 用行偏移指针省去重复行号，但在半精度数值配 32 位列索引下稀疏度需超过 66.7% 才开始节省显存。
- 块压缩稀疏行格式 BSR 以二维稠密微块为单位共享块列号，大幅摊薄索引开销并直接以连续内存驱动张量核心。

## 幂律长尾行分布与非零元均衡划分

![](fig/spmm_nnz_balance.svg){width=64%}

- 真实图谱与剪枝矩阵的行长普遍呈幂律分布，朴素按行均分会让独占上万非零元的超长重行阻塞单个流式多处理器。
- 按非零元总数均分工作量可将扁平非零元数组等长切分给各线程块，使所有流式多处理器的乘加与访存耗时严格齐平。
- 线程块在单调非递减的 `row_ptr` 上做两次二分查找即可定位起止行，自动合并连续短行并跨块协同归约超长重行。

## 基于行指针二分查找的均衡稀疏矩阵乘

::: {.并排 left=55%}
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

- 每个线程块认领固定长度的非零元区间 `[nz_start, nz_end)`，将计算复杂度从行长方差中彻底解耦。
- 对长度为 $M + 1$ 的 `row_ptr` 执行 $O(\log M)$ 二分查找，可在核函数入口迅速反解出当前切片横跨的行号范围。
- 结合稠密右矩阵列维的线程束并行读取，间接寻址的每一行特征依然能够凑满 128 字节合并内存事务。
:::

## 硬件二比四半结构化稀疏与多路选择通路
<!-- 大纲 硬件二比四半结构化稀疏 -->

![](fig/semi_structured_2to4.svg){width=64%}

- 权重沿归约维每连续 4 个元素至多保留 2 个非零值，物理形状规整压缩为 $M \times (K / 2)$，彻底消除线程束分支发散。
- 每组 4 个半精度权重压缩为 32 比特数值与 4 比特两位相对列索引，计入索引开销后仍净省 43.75% 的权重显存与带宽。
- 两位索引直接门控硬件四选二多路选择器单拍挑出匹配激活，使稀疏张量核心的等效峰值算力翻升至稠密模式的 2 倍。

## 稀疏张量核心的两位索引多路选通计算

::: {.并排 left=55%}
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

- 稠密输入激活 `x_dense` 保持原始连续布局合并加载，无需任何运行期动态剪枝或在线格式转换。
- 每个 4 比特半字节 `nib` 拆出两个 2 比特槽位偏移，在寄存器与多路选择器层直接跳过零权重对应的激活元素。
- 厂商库在离线打包阶段按 `mma.sp.sync.aligned` 指令拓扑预重排 `meta_nibbles`，省去运行期线程间索引洗牌。
:::

## 三维点云子流形稀疏卷积与规则映射表
<!-- 大纲 三维点云子流形稀疏卷积 -->

![](fig/submanifold_rulebook.svg){width=64%}

- 三维激光雷达点云体素占用率常不足 5%，直接套用稠密展开会引发立方级显存膨胀与逐层外扩的子流形边界膨胀。
- 子流形稀疏卷积强制输出活跃站点集合与输入活跃站点严格一致，同分辨率多层卷积可全程共享同一张规则映射表。
- 空间坐标哈希表找出各卷积核偏移下双端均活跃的配对表 $R_k$，把零散三维邻域运算化归为无零行的紧凑稠密矩阵乘。

## 空间哈希规则映射表与收集矩阵乘散射流水

::: {.并排 left=55%}
```python
def submanifold_spconv3d(features, weights, rulebook, c_in, c_out):
    """按规则映射表执行收集-紧凑矩阵乘-散射累加，跳过全部空白空间与空偏移。"""
    num_sites = len(features)
    out_feats = [[0.0] * c_out for _ in range(num_sites)]
    for (k_idx, offset), pairs in rulebook.items():
        w_k = weights[k_idx]
        if offset == (0, 0, 0):
            for s in range(num_sites):
                for co in range(c_out):
                    out_feats[s][co] += sum(features[s][ci] * w_k[ci][co] for ci in range(c_in))
            continue
        gathered = [features[in_id] for in_id, _ in pairs]
        gemm_buf = [
            [sum(row[ci] * w_k[ci][co] for ci in range(c_in)) for co in range(c_out)]
            for row in gathered
        ]
        for pair_i, (_, out_id) in enumerate(pairs):
            for co in range(c_out):
                out_feats[out_id][co] += gemm_buf[pair_i][co]
    return out_feats
```

- 中心偏移 $(0, 0, 0)$ 下输入与输出站点一一重合，直接对整张紧凑特征表执行一次稠密矩阵乘即可初始化输出。
- 非空偏移按 `in_id` 收集连续特征块送入张量核心，再按互不重复的 `out_id` 无原子冲突地散射累加写回。
- 隐式矩阵乘融合核函数进一步将收集与散射寻址并入分块读写级，省去显式中间缓冲区的片外显存往返。
:::

## 混合专家动态路由偏斜与静态容量两难
<!-- 大纲 无丢弃混合专家核函数链 -->

![](fig/moe_routing_dilemma.svg){width=64%}

- 动态 Top-K 门控路由使各专家分到的词元计数在设备端实时波动且高度偏斜，拷回 CPU 主机逐一启动核函数会引入同步停顿气泡。
- 静态小容量上限拼装三维批量矩阵乘会直接截断丢弃热门专家的超载词元，损伤长上下文与复杂推理任务精度。
- 静态最大包络容量虽可避免丢弃，却迫使所有冷门专家与空专家对海量全零填充行执行无效乘加，浪费逾四成算力。

## 无丢弃混合专家的块对齐派发与反向合并

![](fig/dropless_moe_align.svg){width=64%}

- 派发核函数仅将非空专家尾块向上补齐为分块高度 $B_M$ 的整数倍，空专家严格占 0 行，总填充严格小于 $E(B_M - 1)$ 行。
- 在计数 $[15, 12, 0, 11]$ 且 $B_M = 4$ 的账本下，块对齐排布仅需 40 行（含 2 行填充），较静态包络的 64 行削减了 92.3% 填充浪费。
- 反向索引表 `inv_map` 记录各副本目标行号，驱动合并核函数按词元并行在寄存器内完成门控概率加权求和。

## 块对齐排他前缀和重排派发核函数

::: {.并排 left=55%}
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

- 设备端并行直方图与排他前缀和就地生成 `expert_offsets`，确保每个非空专家起始行严格对齐张量核心分块边界。
- 重排写入 `permuted_x` 的同时生成 `inv_map[t][slot]`，使双层专家前馈网络与 SwiGLU 激活全程驻留在紧凑空间内执行。
:::

## 持久化分组矩阵乘的零同步设备端调度

![](fig/persistent_grouped_gemm.svg){width=64%}

- 主机固定启动与流式多处理器数量一致的常驻线程块网格，彻底消除拷回动态分块总数的主机设备同步屏障。
- 核函数在设备端滤除空专家并求行分块数前缀和构造虚拟分块偏移表 `tile_offsets`，单次启动覆盖全部不等长专家矩阵。
- 常驻线程块跨步认领线性分块号，在短表 `tile_offsets` 上经纳秒级二分查找反解所属专家与局部行起点并连续切换权重。

## 反向索引表驱动的无争用门控加权合并

::: {.并排 left=55%}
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

- 合并核函数以原始词元 `t` 为并行维度查 `inv_map` 读取 $K$ 份专家输出，彻底避免正向散射争写同一行的全局原子锁。
- 尾部块对齐填充零行从未被记入 `inv_map`，在加权合并阶段无需额外掩码分支即可自然过滤丢弃。
- 跨卡专家并行在此单机三步链首尾接入全对全集合通信，并在持久化核函数内使跨网收发与分组矩阵乘重叠执行。
:::
