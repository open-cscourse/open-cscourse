# 图级算子融合与内存规划

## 逐算子片外往返瓶颈与纵向尾声融合
<!-- 大纲 访存瓶颈与四类融合模式 -->

![](fig/vertical_epilogue.svg){width=64%}

- 逐算子独立发射核函数迫使中间张量反复写回并重读片外 HBM，在 4096 阶半精度残差线性块上产生约 320 MiB 流量与 4 次主机启动开销。
- 纵向生产者消费者尾声融合在分块累加器 `acc` 写回出口就地内联偏置、激活与残差运算，将片外总流量压降至约 128 MiB，单步省去 192 MiB 往返。

## 横向同源输入合并与批归一化编译期折叠

![](fig/horizontal_bn_fold.svg){width=64%}

- 横向同源输入合并将共享输入 $X$ 的查询、键、值三路并列投影拼为单次宽矩阵乘核函数，消除两次输入重读并摊薄启动延迟。
- 推理期批归一化的均值与方差已冻结为常量，按 $\tilde{w}_{c,k} = s_c w_{c,k}$ 与 $\tilde{b}_c = s_c(b_c - \mu_c) + \beta_c$ 折入前驱层后运行期开销彻底归零。

## 尾声流量核算与批归一化代数折叠实现

::: {.并排 left=55%}
```python
def estimate_epilogue_chain_bytes(M, N, K, elem_bytes=2, fused=False):
    """计算 Y = GELU(A @ B + bias) + residual 在融合前后的片外显存总读写字节数。"""
    # 矩阵乘基础读取 A(M*K) 与 B(K*N)
    matmul_read = (M * K + K * N) * elem_bytes
    bias_bytes = N * elem_bytes
    res_bytes = M * N * elem_bytes
    if fused:
        # 尾声融合在同一核函数内读取偏置与残差，最终仅写出一次结果 Y(M*N)
        return matmul_read + bias_bytes + res_bytes + (M * N * elem_bytes)
    # 未融合依次发射 MatMul、BiasAdd、GELU、ResidualAdd 四个独立核函数
    t_matmul = matmul_read + (M * N * elem_bytes)
    t_bias = (M * N * elem_bytes) + bias_bytes + (M * N * elem_bytes)
    t_gelu = 2 * (M * N * elem_bytes)
    t_res = 2 * (M * N * elem_bytes) + res_bytes
    return t_matmul + t_bias + t_gelu + t_res
```

```python
def fold_linear_bn_params(weight, bias, gamma, beta, mean, var, eps=1e-5):
    """将推理期冻结的批归一化参数代数折叠进前驱线性层或展平卷积层的权重与偏置。"""
    folded_w = []
    folded_b = []
    for c in range(len(weight)):
        scale = gamma[c] / math.sqrt(var[c] + eps)
        folded_w.append([w_ck * scale for w_ck in weight[c]])
        folded_b.append((bias[c] - mean[c]) * scale + beta[c])
    return folded_w, folded_b
```
:::

编译期代数折叠直接在建图期消去线性仿射归一化节点，运行期尾声融合则把非线性逐元素链收拢进矩阵乘的最后一次寄存器写出。

## 算子下层循环形态分类与融合合法边界
<!-- 大纲 循环判据与后支配树无环融合 -->

![](fig/loop_fusion_taxonomy.svg){width=64%}

- 图算子按底层线程块循环映射分为单射逐元素类（`injective`）、归约类（`reduction`）与密集核心类（`opaque`），构成逐元素、归约、横向与流水四类融合模式。
- 常规单核执行模型缺乏跨全体线程块的低开销全局屏障，通用图编译器严格限制单一常规融合核至多在入口容纳一个 `opaque` 密集核心算子。

## 多分支商图死锁反例与后支配树菱形融合

![](fig/dominator_fusion.svg){width=64%}

- 跨越外部密集核心算子强行合并上下游单射节点会在收缩商图中制造循环等待的死锁有向环，使拓扑调度器无法下发。
- 后支配树精准定位分叉路径首次必经的直接后支配汇合点 $\text{ipdom}(u)$，当中间支路全为单射算子且无外逃旁路时即可将整块菱形安全合入同一核函数。

## 后支配树求解与子图循环兼容检验实现

::: {.并排 left=55%}
```python
def compute_post_dominators(num_nodes, users):
    """在拓扑有序的有向无环图上逆序迭代求解各节点的后支配集合与直接后支配节点。"""
    exit_id = num_nodes
    succs = [list(users[u]) if users[u] else [exit_id] for u in range(num_nodes)]
    all_set = set(range(num_nodes + 1))
    pdom = [set(all_set) for _ in range(num_nodes)] + [{exit_id}]
    changed = True
    while changed:
        changed = False
        for u in range(num_nodes - 1, -1, -1):
            common = set.intersection(*(pdom[s] for s in succs[u]))
            new_set = {u} | common
            if new_set != pdom[u]:
                pdom[u] = new_set
                changed = True
    ipdom = [exit_id] * num_nodes
    for u in range(num_nodes):
        strict = pdom[u] - {u}
        # 直接后支配节点的后支配集合恰好等于 u 的全体严格后支配节点集合
        for cand in strict:
            if pdom[cand] == strict:
                ipdom[u] = cand
                break
    return pdom, ipdom
```

```python
def can_merge_groups(src_nodes, mid_nodes, dst_id, op_kinds):
    """依据下层循环形态检查候选子图合并为单一核函数是否满足迭代空间与同步约束。"""
    union_nodes = set(src_nodes) | set(mid_nodes) | {dst_id}
    opaque_cnt = sum(1 for x in union_nodes if op_kinds[x] == "opaque")
    red_cnt = sum(1 for x in union_nodes if op_kinds[x] == "reduction")
    if opaque_cnt > 1 or red_cnt > 1 or (opaque_cnt == 1 and red_cnt == 1):
        return False
    if any(op_kinds[m] != "injective" for m in mid_nodes) or op_kinds[dst_id] == "opaque":
        return False
    return not (op_kinds[dst_id] == "reduction" and mid_nodes)
```
:::

逆序不动点迭代求出各节点的直接后支配汇合点后，融合器联合检验中间路径不外逃、循环形态兼容与商图无间接回环三项条件。

## 过度融合寄存器溢出与低比特图算融合

![](fig/w4a16_graph_kernel.svg){width=64%}

- 盲目合并过宽分支会耗尽线程物理寄存器预算并触发寄存器溢出回落片外局部内存，或迫使高代价公共前驱被重复读取重算。
- 在 W4A16 低比特推理中，独立反量化核会使每参数片外流量倒挂至 4.5 字节，图算融合将解包下沉为加载循环前奏即可把流量压至约 0.5 字节。

## 低比特权重片上即时反量化与尾声同核执行

::: {.并排 left=55%}
```python
def fused_w4a16_matmul_epilogue(x_mat, q4_weight, scales, zeros, bias, residual, group_size):
    """在累加循环内即时反量化 4 比特权重并在写回尾声完成偏置、ReLU 激活与残差相加。"""
    M, K, N = len(x_mat), len(x_mat[0]), len(q4_weight[0])
    out = [[0.0] * N for _ in range(M)]
    for m in range(M):
        for n in range(N):
            acc = 0.0
            for k in range(K):
                # 仅在片上寄存器内将 4 比特整数还原为浮点数，不向片外写出反量化权重矩阵
                w_fp = scales[k // group_size][n] * (q4_weight[k][n] - zeros[k // group_size][n])
                acc += x_mat[m][k] * w_fp
            out[m][n] = max(0.0, acc + bias[n]) + residual[m][n]
    return out
```

- 图级划分器识别反量化流入矩阵乘再到激活残差的复合子图，交由下层代码生成器即时合成单一核函数。
- 收缩维内层循环每次仅在寄存器内还原当前元素的浮点数权重，全精度权重矩阵全程不向片外 HBM 落地。
- 累加器出口衔接偏置、激活与残差尾声融合，打通前奏解包、核心乘加与尾声写回的完整片上流水。
:::

## 拓扑执行序、闭区间生命周期与原地覆盖
<!-- 大纲 生命周期分析与静态工作区装箱 -->

![](fig/liveness_inplace.svg){width=64%}

- 瞬态激活张量在创建步至最晚消费者步构成的闭区间 $[t_{\text{born}}, t_{\text{die}}]$ 内保持活跃，深度优先导向的拓扑序与训练期激活重计算均可压低并发活跃峰值。
- 单射逐元素算子仅在输入输出字节尺寸排布完全相等、且当前步确系输入张量最末次消费步时，方可安全突破单点重叠执行原地覆盖。

## 二维时间地址静态工作区按体积降序装箱

![](fig/static_arena_packing.svg){width=64%}

- 静态显存规划将各瞬态张量映射为时间步与字节偏移二维平面上的矩形，要求时间闭区间相交的张量在物理地址段上严格互不重叠。
- 在 6 步残差子图上，按体积降序贪心装箱让最大张量率先贴底对齐，避开时间序最佳适配的 12 MiB 窄洞碎片（48 MiB），精准命中 36 MiB 理论下界。

## 静态偏移装箱实现与动静态显存协同边界

::: {.并排 left=55%}
```python
def plan_static_memory_by_size(intervals):
    """按张量字节体积降序扫描，为生命周期互不重叠的张量复用最低可用字节偏移。"""
    # 每个元素为 (name, born, die, size_bytes)
    ordered = sorted(intervals, key=lambda item: (-item[3], item[1], item[0]))
    placed = []
    offsets = {}
    for name, born, die, size_bytes in ordered:
        occupied = []
        for p_born, p_die, p_off, p_size in placed:
            # 两个闭区间 [born, die] 与 [p_born, p_die] 存在时间交集时不可共享物理地址
            if not (p_die < born or die < p_born):
                occupied.append((p_off, p_off + p_size))
        occupied.sort()
        cand_offset = 0
        for seg_start, seg_end in occupied:
            if cand_offset + size_bytes <= seg_start:
                break
            if cand_offset < seg_end:
                cand_offset = seg_end
        offsets[name] = cand_offset
        placed.append((born, die, cand_offset, size_bytes))
    peak_bytes = max((off + sz for (_, _, off, sz) in placed), default=0)
    return offsets, peak_bytes
```

```python
def can_inplace_overwrite(src_id, consumer_step, intervals, op_is_elementwise=True):
    """判断单射逐元素算子在 consumer_step 是否可安全原地覆盖输入张量 src_id 的显存。"""
    _, _, src_die, src_bytes = intervals[src_id]
    _, _, _, dst_bytes = intervals[consumer_step]
    return op_is_elementwise and (src_bytes == dst_bytes) and (src_die == consumer_step)
```
:::

静态分桶编译子图内部依靠零运行期开销的统一静态工作区紧凑复用瞬态激活，跨请求动态路由与变长键值缓存则交由外层运行时内存池弹性管理。
