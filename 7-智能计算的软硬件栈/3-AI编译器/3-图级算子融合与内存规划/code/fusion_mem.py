"""7.3.3 图级算子融合与内存规划教学示意实现（纯 Python 标准库）。

涵盖四个核心机制
1. 推理期线性层或卷积层吸收批归一化（BatchNorm）参数的精确代数折叠与显存流量估算。
2. 低比特权重量化（W4A16）片上即时反量化与矩阵乘尾声融合执行模型。
3. 基于算子循环形态分类与后支配树（Post-Dominator Tree）的有向无环图合法算子融合分组算法。
4. 基于张量活跃生命周期区间分析的原地覆盖判定与按体积降序贪心静态显存偏移规划算法。
"""
import math


# ---------------------------------------------------------------------------
# 1. 推理期批归一化参数折叠与逐算子显存流量估算
# ---------------------------------------------------------------------------

def fold_linear_bn_params(weight, bias, gamma, beta, mean, var, eps=1e-5):
    """将推理期冻结的批归一化参数代数折叠进前驱线性层或展平卷积层的权重与偏置。"""
    folded_w = []
    folded_b = []
    for c in range(len(weight)):
        scale = gamma[c] / math.sqrt(var[c] + eps)
        folded_w.append([w_ck * scale for w_ck in weight[c]])
        folded_b.append((bias[c] - mean[c]) * scale + beta[c])
    return folded_w, folded_b


def unfused_linear_bn_forward(x_batch, weight, bias, gamma, beta, mean, var, eps=1e-5):
    """未融合参考实现，依次执行线性变换与推理期批归一化两步计算。"""
    out = []
    for x in x_batch:
        z = [
            sum(weight[c][k] * x[k] for k in range(len(x))) + bias[c]
            for c in range(len(weight))
        ]
        y = [
            gamma[c] * (z[c] - mean[c]) / math.sqrt(var[c] + eps) + beta[c]
            for c in range(len(weight))
        ]
        out.append(y)
    return out


def folded_linear_forward(x_batch, folded_w, folded_b):
    """参数折叠后的单算子前向计算，运行期完全消除批归一化算子。"""
    return [
        [
            sum(folded_w[c][k] * x[k] for k in range(len(x))) + folded_b[c]
            for c in range(len(folded_w))
        ]
        for x in x_batch
    ]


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


# ---------------------------------------------------------------------------
# 2. 低比特权重量化（W4A16）即时反量化与矩阵乘尾声融合模型
# ---------------------------------------------------------------------------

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


# ---------------------------------------------------------------------------
# 3. 基于后支配树与循环形态判据的 DAG 合法算子融合算法
# ---------------------------------------------------------------------------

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


def collect_paths_between(src, dst, users):
    """收集有向无环图中从起点 src 到汇合点 dst 的所有中间节点集合。"""
    memo = {}

    def dfs(curr):
        if curr == dst:
            return True, set()
        if curr in memo:
            return memo[curr]
        reaches_any = False
        mid_nodes = set()
        for nxt in users[curr]:
            ok, sub = dfs(nxt)
            if ok:
                reaches_any = True
                if nxt != dst:
                    mid_nodes.add(nxt)
                mid_nodes |= sub
        memo[curr] = (reaches_any, mid_nodes)
        return memo[curr]

    _, mids = dfs(src)
    return mids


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


def fuse_dag_operators(op_kinds, inputs):
    """结合后支配树汇合检查与算子循环分类，对拓扑有序计算图执行合法无环融合分组。"""
    n = len(op_kinds)
    users = [[] for _ in range(n)]
    for v in range(n):
        for u in inputs[v]:
            users[u].append(v)
    _, ipdom = compute_post_dominators(n, users)
    parent = list(range(n))

    def find(x):
        while parent[x] != x:
            parent[x] = parent[parent[x]]
            x = parent[x]
        return x

    for u in range(n):
        dst = ipdom[u]
        if dst >= n:
            continue
        mids = collect_paths_between(u, dst, users)
        # 确保中间节点的所有出边均不逃逸到汇合点 dst 之外的旁路
        if any(ipdom[m] not in (mids | {dst}) for m in mids):
            continue
        involved_roots = {find(x) for x in ({u, dst} | mids)}
        group_members = [i for i in range(n) if find(i) in involved_roots]
        if not can_merge_groups(group_members, mids, dst, op_kinds):
            continue
        # 检查合并后商图是否会产生经过外部节点的有向环
        merged_set = set(group_members)
        ext_reach = set()
        stack = [nxt for x in merged_set for nxt in users[x] if nxt not in merged_set]
        while stack:
            cur = stack.pop()
            if cur in ext_reach:
                continue
            ext_reach.add(cur)
            stack.extend(users[cur])
        if ext_reach & merged_set:
            continue
        root_dst = find(dst)
        for r in involved_roots:
            parent[r] = root_dst

    groups = {}
    for i in range(n):
        groups.setdefault(find(i), []).append(i)
    return list(groups.values())


# ---------------------------------------------------------------------------
# 4. 张量活跃生命周期区间分析、原地覆盖判定与静态显存偏移规划
# ---------------------------------------------------------------------------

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


def can_inplace_overwrite(src_id, consumer_step, intervals, op_is_elementwise=True):
    """判断单射逐元素算子在 consumer_step 是否可安全原地覆盖输入张量 src_id 的显存。"""
    _, _, src_die, src_bytes = intervals[src_id]
    _, _, _, dst_bytes = intervals[consumer_step]
    return op_is_elementwise and (src_bytes == dst_bytes) and (src_die == consumer_step)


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


def plan_static_memory_chronological(intervals):
    """按张量创建时刻顺序依次采用最佳适配（最小足够空闲洞）分配字节偏移。"""
    ordered = sorted(intervals, key=lambda item: (item[1], item[0]))
    placed = []
    offsets = {}
    for name, born, die, size_bytes in ordered:
        occupied = sorted(
            (p_off, p_off + p_size)
            for p_born, p_die, p_off, p_size in placed
            if not (p_die < born or die < p_born)
        )
        merged = []
        for s, e in occupied:
            if merged and s <= merged[-1][1]:
                merged[-1] = (merged[-1][0], max(merged[-1][1], e))
            else:
                merged.append((s, e))
        best_off = None
        best_gap = None
        prev_end = 0
        for s, e in merged:
            gap = s - prev_end
            if gap >= size_bytes and (best_gap is None or gap < best_gap):
                best_gap = gap
                best_off = prev_end
            prev_end = e
        cand_offset = prev_end if best_off is None else best_off
        offsets[name] = cand_offset
        placed.append((born, die, cand_offset, size_bytes))
    peak_bytes = max((off + sz for (_, _, off, sz) in placed), default=0)
    return offsets, peak_bytes
