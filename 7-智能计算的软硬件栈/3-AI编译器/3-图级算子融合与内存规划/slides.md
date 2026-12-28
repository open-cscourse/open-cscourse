# 图级算子融合与内存规划

## 本节逻辑脉络与核心问题

<!-- 大纲 访存动因与基本融合模式 -->

![](fig/roadmap.svg){width=74%}

逐算子独立发射核函数受困于片外显存反复读写与微秒级启动开销，跨子图落地张量又易耗尽显存容量。本节依次剖析基本融合模式、后支配树无环判据及静态显存偏移复用规划。

## 逐算子访存瓶颈、纵向融合与横向融合

![](fig/fusion_patterns.svg){width=73%}

纵向流水融合让上下游算子在片上寄存器与高速缓存内直接交接分块，在 4096 阶半精度尾声链上省去 192 MiB 冗余读写；横向并行融合则合并共享输入的兄弟分支以消除重复读取并摊薄启动延迟。

## 推理期批归一化参数代数折叠与矩阵乘尾声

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

推理期批归一化均值与方差已冻结为常量，按 $\tilde{w}_{c,k} = s_c w_{c,k}$ 与 $\tilde{b}_c = s_c(b_c - \mu_c) + \beta_c$ 折入前驱层后运行期开销归零；非线性激活与动态残差则编排进矩阵乘累加器写回尾声阶段就地完成。

## 多分支成环死锁反例与后支配树菱形融合

<!-- 大纲 循环判据、支配树与图算融合 -->

![](fig/dominator_fusion.svg){width=74%}

跨越外部密集核心算子强行合并上下游单射节点会在商图中构造互等死锁有向环；编译器依托后支配树检验分叉源点至直接后支配汇合点的全部中间路径，全路径兼容且无外逃旁路时方可安全合并。

## 算子下层循环形态分类与子图合并判据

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

图节点按底层循环迭代空间划分为单射逐元素（`injective`）、归约（`reduction`）与密集核心（`opaque`）三类；常规单一融合核至多在入口容纳一个密集核心算子以避免跨块同步。

## 过度融合性能退化陷阱与低比特即时反量化

![](fig/overfusion_tradeoff.svg){width=72%}

盲目扩大融合边界会使并发活跃变量突破硬件寄存器预算并溢出回落片外显存，或令高代价公共前驱被重复计算；图算融合架构结合片上代价模型动态合成子图，将 W4A16 权重每参数片外流量压至约 0.5 字节。

## 低比特权重片上即时反量化与尾声同核执行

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

反量化逻辑下沉嵌入矩阵乘 $K$ 维加载循环前奏，片上还原全精度片段后直送乘累加并在尾声叠加偏置激活与残差，省去独立反量化核写读全精度权重矩阵的显存往返。

## 瞬态张量生命周期与二维地址静态偏移装箱

<!-- 大纲 生命周期分析与静态显存规划 -->

![](fig/memory_planning.svg){width=74%}

瞬态激活张量仅在创建步至末次消费步闭区间内活跃；相比无复用独立分配（64 MiB）与易遇窄洞碎片的时间序最佳适配（48 MiB），按体积降序贪心装箱可精准压至理论物理下界（36 MiB）。

## 原地覆盖安全判定与动静态显存协同边界

::: {.并排 left=52%}
```python
def compute_liveness_intervals(sizes, inputs, output_ids):
    """在给定拓扑执行序下推导每个瞬态张量从创建步到最后消费步的闭区间生命周期。"""
    n, output_set = len(sizes), set(output_ids)
    users = [[] for _ in range(n)]
    for step, in_list in enumerate(inputs):
        for src in in_list:
            users[src].append(step)
    return [
        (f"T{i}", i, (n - 1 if i in output_set else max(users[i], default=i)), sizes[i])
        for i in range(n)
    ]
```

```python
def can_inplace_overwrite(src_id, consumer_step, intervals, op_is_elementwise=True):
    """判断单射逐元素算子在 consumer_step 是否可安全原地覆盖输入张量 src_id 的显存。"""
    _, _, src_die, src_bytes = intervals[src_id]
    _, _, _, dst_bytes = intervals[consumer_step]
    return op_is_elementwise and (src_bytes == dst_bytes) and (src_die == consumer_step)
```
:::

单射算子仅在等尺寸同排布且处于末次消费步时方可安全原地覆盖；编译子图内采用零开销静态工作区偏移装箱，外层变长请求与键值缓存则由运行时内存池协同管理。
