"""7.4.7 稀疏与混合专家核函数教学示意实现（纯 Python 标准库）。

涵盖四个核心模块
1. CSR / BSR 稀疏格式转换、存储开销核算与按非零元均衡划分的 SpMM 核函数
2. 硬件 2 比 4 半结构化稀疏权重打包与两位索引多路选择矩阵乘核函数
3. 三维点云子流形稀疏卷积的空间哈希规则映射表与收集-矩阵乘-散射流水
4. 无丢弃混合专家的前缀和块对齐重排派发、持久化分组矩阵乘与加权还原合并
"""
import bisect
import math


def dense_to_csr(mat, rows, cols):
    """将行优先展平的稠密矩阵转换为压缩稀疏行格式 (row_ptr, col_idx, vals)。"""
    row_ptr = [0]
    col_idx = []
    vals = []
    for r in range(rows):
        for c in range(cols):
            v = mat[r * cols + c]
            if v != 0.0:
                col_idx.append(c)
                vals.append(v)
        row_ptr.append(len(vals))
    return row_ptr, col_idx, vals


def dense_to_bsr(mat, rows, cols, br, bc):
    """将稠密矩阵按 br x bc 稠密微块转换为块压缩稀疏行格式。"""
    assert rows % br == 0 and cols % bc == 0
    mb, kb = rows // br, cols // bc
    b_row_ptr = [0]
    b_col_idx = []
    b_vals = []
    for rb in range(mb):
        for cb in range(kb):
            tile = [
                mat[(rb * br + i) * cols + (cb * bc + j)]
                for i in range(br)
                for j in range(bc)
            ]
            if any(v != 0.0 for v in tile):
                b_col_idx.append(cb)
                b_vals.append(tile)
        b_row_ptr.append(len(b_vals))
    return b_row_ptr, b_col_idx, b_vals


def sparse_storage_bytes(rows, row_ptr, nnz_items, tile_elems=1, val_bytes=2, idx_bytes=4):
    """核算 CSR (tile_elems=1) 或 BSR (tile_elems=br*bc) 的索引与数值总字节数。"""
    ptr_bytes = (len(row_ptr)) * idx_bytes
    col_bytes = nnz_items * idx_bytes
    data_bytes = nnz_items * tile_elems * val_bytes
    return ptr_bytes + col_bytes + data_bytes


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


def spmm_csr_balanced(row_ptr, col_idx, vals, b_dense, m, n, num_blocks):
    """基于非零元均衡划分执行稀疏矩阵乘稠密矩阵 C = A_csr * B_dense。"""
    c_out = [0.0] * (m * n)
    for nz_start, nz_end, r_start, r_end in partition_csr_by_nnz(row_ptr, num_blocks):
        for r in range(r_start, r_end + 1):
            seg_lo = max(row_ptr[r], nz_start)
            seg_hi = min(row_ptr[r + 1], nz_end)
            for nz in range(seg_lo, seg_hi):
                k = col_idx[nz]
                a_val = vals[nz]
                for j in range(n):
                    c_out[r * n + j] += a_val * b_dense[k * n + j]
    return c_out


def spmm_bsr(b_row_ptr, b_col_idx, b_vals, b_dense, m, n, br, bc):
    """按 br x bc 稠密微块执行块稀疏矩阵乘法，直接复用规整微块乘加。"""
    c_out = [0.0] * (m * n)
    mb = m // br
    for rb in range(mb):
        for blk_id in range(b_row_ptr[rb], b_row_ptr[rb + 1]):
            cb = b_col_idx[blk_id]
            tile = b_vals[blk_id]
            for i in range(br):
                r = rb * br + i
                for p in range(bc):
                    a_val = tile[i * bc + p]
                    k = cb * bc + p
                    for j in range(n):
                        c_out[r * n + j] += a_val * b_dense[k * n + j]
    return c_out


def compress_2to4(w_dense, m, k):
    """将满足 2 比 4 约束的权重压缩为半宽数值数组与 4 比特两位索引元数据。"""
    assert k % 4 == 0
    w_comp = []
    meta_nibbles = []
    for r in range(m):
        for g in range(0, k, 4):
            quad = w_dense[r * k + g : r * k + g + 4]
            nz_pairs = [(idx, val) for idx, val in enumerate(quad) if val != 0.0]
            if len(nz_pairs) > 2:
                raise ValueError("违反 2 比 4 结构化稀疏约束")
            while len(nz_pairs) < 2:
                used = {p[0] for p in nz_pairs}
                pad_idx = next(i for i in range(4) if i not in used)
                nz_pairs.append((pad_idx, 0.0))
            nz_pairs.sort(key=lambda item: item[0])
            (idx0, val0), (idx1, val1) = nz_pairs
            w_comp.extend([val0, val1])
            meta_nibbles.append((idx0 & 0x3) | ((idx1 & 0x3) << 2))
    return w_comp, meta_nibbles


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


def build_submanifold_rulebook(coords, kernel_size=3):
    """利用三维活跃体素坐标哈希表生成子流形稀疏卷积的偏移规则映射表。"""
    radius = kernel_size // 2
    coord_to_id = {pt: idx for idx, pt in enumerate(coords)}
    rulebook = {}
    offsets = [
        (dx, dy, dz)
        for dx in range(-radius, radius + 1)
        for dy in range(-radius, radius + 1)
        for dz in range(-radius, radius + 1)
    ]
    for k_idx, (dx, dy, dz) in enumerate(offsets):
        pairs = []
        for out_id, (x, y, z) in enumerate(coords):
            in_id = coord_to_id.get((x + dx, y + dy, z + dz))
            if in_id is not None:
                pairs.append((in_id, out_id))
        if pairs:
            rulebook[(k_idx, (dx, dy, dz))] = pairs
    return rulebook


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


def grouped_gemm_persistent(permuted_x, expert_weights, expert_offsets, block_m, block_n, num_sms):
    """持久化线程块通过设备端虚拟分块偏移表连续消费各专家不等长分块，零主机同步。"""
    hidden = len(permuted_x[0]) if permuted_x else 0
    out_dim = len(expert_weights[0][0])
    total_rows = expert_offsets[-1]
    permuted_y = [[0.0] * out_dim for _ in range(total_rows)]
    tile_offsets = [0]
    active_experts = []
    for e in range(len(expert_weights)):
        rows_e = expert_offsets[e + 1] - expert_offsets[e]
        if rows_e > 0:
            active_experts.append(e)
            tile_offsets.append(tile_offsets[-1] + rows_e // block_m)
    total_m_tiles = tile_offsets[-1]
    n_tiles = math.ceil(out_dim / block_n)
    total_tiles = total_m_tiles * n_tiles
    for sm_id in range(num_sms):
        for linear_tile in range(sm_id, total_tiles, num_sms):
            m_tile_global = linear_tile // n_tiles
            n_tile = linear_tile % n_tiles
            idx = bisect.bisect_right(tile_offsets, m_tile_global) - 1
            e = active_experts[idx]
            local_m_tile = m_tile_global - tile_offsets[idx]
            row_base = expert_offsets[e] + local_m_tile * block_m
            col_base = n_tile * block_n
            col_end = min(col_base + block_n, out_dim)
            w_e = expert_weights[e]
            for r in range(row_base, row_base + block_m):
                for c in range(col_base, col_end):
                    permuted_y[r][c] = sum(permuted_x[r][h] * w_e[h][c] for h in range(hidden))
    return permuted_y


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
