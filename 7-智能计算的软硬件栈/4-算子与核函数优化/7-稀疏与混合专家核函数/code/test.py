"""验证 7.4.7 稀疏与混合专家核函数配套代码与正文一致性 python3 test.py"""
import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import sparse_moe as sm

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 幂律行长分布下按非零元均衡划分的 CSR SpMM 与 BSR SpMM 数值及存储开销对比
M, K, N = 16, 16, 6
A_dense = [0.0] * (M * K)
# 构造块稀疏同时行长度极度不均的矩阵（第 0..3 行满块 16 个非零元，其余大多为空，仅第 12..15 行有 1 个 4x4 块）
for r in range(4):
    for c in range(16):
        A_dense[r * K + c] = float((r * 3 + c) % 7 + 1) * 0.25
for r in range(12, 16):
    for c in range(8, 12):
        A_dense[r * K + c] = float((r + c) % 5 + 1) * 0.5
B_dense = [float((k * 5 + j * 3) % 9 - 4) * 0.5 for k in range(K) for j in range(N)]
C_ref = [
    sum(A_dense[r * K + k] * B_dense[k * N + j] for k in range(K))
    for r in range(M)
    for j in range(N)
]

r_ptr, c_idx, vals = sm.dense_to_csr(A_dense, M, K)
tasks = sm.partition_csr_by_nnz(r_ptr, num_blocks=4)
C_csr = sm.spmm_csr_balanced(r_ptr, c_idx, vals, B_dense, M, N, num_blocks=4)
b_ptr, b_col, b_vals = sm.dense_to_bsr(A_dense, M, K, br=4, bc=4)
C_bsr = sm.spmm_bsr(b_ptr, b_col, b_vals, B_dense, M, N, br=4, bc=4)

csr_bytes = sm.sparse_storage_bytes(M, r_ptr, len(vals), tile_elems=1, val_bytes=2, idx_bytes=4)
bsr_bytes = sm.sparse_storage_bytes(M // 4, b_ptr, len(b_vals), tile_elems=16, val_bytes=2, idx_bytes=4)
err_csr = max(abs(u - v) for u, v in zip(C_csr, C_ref))
err_bsr = max(abs(u - v) for u, v in zip(C_bsr, C_ref))
max_chunk = max(hi - lo for lo, hi, _, _ in tasks)
report(
    "csr_bsr_spmm_and_storage",
    err_csr < 1e-12 and err_bsr < 1e-12 and max_chunk == 20 and bsr_bytes < csr_bytes,
    f"max_chunk={max_chunk} csr_bytes={csr_bytes} bsr_bytes={bsr_bytes}",
)

# 2. 极端单行长尾（单行跨多个线程块切分）下非零元均衡划分的正确性核验
M_skew, K_skew, N_skew = 8, 24, 4
A_skew = [0.0] * (M_skew * K_skew)
for c in range(K_skew):
    A_skew[2 * K_skew + c] = float(c + 1) * 0.125  # 第 2 行独占全部 24 个非零元
B_skew = [float((k + j) % 7 - 3) * 0.25 for k in range(K_skew) for j in range(N_skew)]
rp_s, ci_s, vl_s = sm.dense_to_csr(A_skew, M_skew, K_skew)
C_skew = sm.spmm_csr_balanced(rp_s, ci_s, vl_s, B_skew, M_skew, N_skew, num_blocks=6)
C_skew_ref = [
    sum(A_skew[r * K_skew + k] * B_skew[k * N_skew + j] for k in range(K_skew))
    for r in range(M_skew)
    for j in range(N_skew)
]
err_skew = max(abs(u - v) for u, v in zip(C_skew, C_skew_ref))
report("merge_split_heavy_row", err_skew < 1e-12, f"err={err_skew:.2e}")

# 3. 硬件 2 比 4 半结构化稀疏权重压缩、两位索引多路选择矩阵乘及违规模式拦截
M_24, K_24, T_24 = 6, 16, 5
W_24 = [0.0] * (M_24 * K_24)
patterns = [(0, 2), (1, 3), (0, 3), (1, 2)]
for r in range(M_24):
    for g in range(K_24 // 4):
        i0, i1 = patterns[(r + g) % 4]
        W_24[r * K_24 + g * 4 + i0] = float((r * 5 + g * 3) % 9 - 4) * 0.5
        if (r + g) % 3 != 0:  # 同时覆盖四元组内仅含 1 个非零元的补零槽位情形
            W_24[r * K_24 + g * 4 + i1] = float((r * 2 + g * 7) % 11 - 5) * 0.25
X_24 = [float((t * 7 + k * 3) % 13 - 6) * 0.25 for t in range(T_24) for k in range(K_24)]
w_comp, meta_nib = sm.compress_2to4(W_24, M_24, K_24)
Y_24 = sm.sparse_gemm_2to4(X_24, w_comp, meta_nib, T_24, M_24, K_24)
Y_24_ref = [
    sum(X_24[t * K_24 + k] * W_24[r * K_24 + k] for k in range(K_24))
    for t in range(T_24)
    for r in range(M_24)
]
err_24 = max(abs(u - v) for u, v in zip(Y_24, Y_24_ref))
bad_ok = False
try:
    sm.compress_2to4([1.0, 2.0, 3.0, 0.0], 1, 4)
except ValueError:
    bad_ok = True
report(
    "semi_structured_2to4_gemm",
    len(w_comp) == (M_24 * K_24) // 2 and err_24 < 1e-12 and bad_ok,
    f"comp_len={len(w_comp)}/{M_24 * K_24} err={err_24:.2e}",
)

# 4. 三维点云子流形稀疏卷积（空间占用率 2.5%）规则映射表与稠密掩码三维卷积精确对齐
GRID = 10  # 10x10x10 = 1000 个体素网格，仅激活 25 个体素（占用率 2.5%）
coords = [
    (1, 1, 1), (1, 1, 2), (1, 2, 2), (2, 2, 2), (2, 2, 3),
    (2, 3, 3), (3, 3, 3), (3, 3, 4), (3, 4, 4), (4, 4, 4),
    (5, 5, 5), (5, 5, 6), (5, 6, 5), (6, 5, 5), (6, 6, 6),
    (7, 2, 8), (7, 3, 8), (8, 3, 8), (8, 3, 7), (8, 4, 7),
    (0, 0, 0), (9, 9, 9), (9, 8, 9), (8, 9, 9), (4, 5, 4),
]
C_IN, C_OUT = 4, 5
feats = [
    [float((i * 3 + c * 5) % 11 - 5) * 0.25 for c in range(C_IN)]
    for i in range(len(coords))
]
weights_3d = [
    [[float((k * 7 + ci * 3 + co * 2) % 9 - 4) * 0.125 for co in range(C_OUT)] for ci in range(C_IN)]
    for k in range(27)
]
rulebook = sm.build_submanifold_rulebook(coords, kernel_size=3)
out_sp = sm.submanifold_spconv3d(feats, weights_3d, rulebook, C_IN, C_OUT)

# 构造三维稠密网格做掩码参考卷积（仅保留原始活跃站点输出）
dense_grid = {}
for idx, pt in enumerate(coords):
    dense_grid[pt] = feats[idx]
offsets_3d = [(dx, dy, dz) for dx in (-1, 0, 1) for dy in (-1, 0, 1) for dz in (-1, 0, 1)]
out_ref_3d = []
for (x, y, z) in coords:
    acc = [0.0] * C_OUT
    for k_idx, (dx, dy, dz) in enumerate(offsets_3d):
        nb = dense_grid.get((x + dx, y + dy, z + dz))
        if nb is not None:
            for co in range(C_OUT):
                acc[co] += sum(nb[ci] * weights_3d[k_idx][ci][co] for ci in range(C_IN))
    out_ref_3d.append(acc)
err_spconv = max(
    abs(out_sp[i][c] - out_ref_3d[i][c]) for i in range(len(coords)) for c in range(C_OUT)
)
report(
    "submanifold_spconv3d_rulebook",
    err_spconv < 1e-12 and len(rulebook) < 27,
    f"active_offsets={len(rulebook)}/27 err={err_spconv:.2e}",
)

# 5. 无丢弃 MoE 前缀和分块对齐派发 + 持久化不等长 Grouped GEMM + Top-K 加权合并端到端核验
T_moe, H_moe, N_moe, E_moe, TOP_K, BM_moe, BN_moe = 19, 8, 6, 4, 2, 4, 4
tokens = [
    [float((t * 5 + h * 3) % 13 - 6) * 0.25 for h in range(H_moe)]
    for t in range(T_moe)
]
# 故意制造高度偏斜的专家路由：专家 0 极热，专家 2 完全为 0 个词元（空专家），专家 1 和 3 不整除 BM
topk_ids = []
topk_weights = []
for t in range(T_moe):
    if t % 5 == 0:
        topk_ids.append([1, 3])
        topk_weights.append([0.35, 0.65])
    else:
        topk_ids.append([0, 1 if t % 2 == 0 else 3])
        topk_weights.append([0.75, 0.25])
expert_w = [
    [[float((e * 11 + h * 3 + c * 7) % 9 - 4) * 0.25 for c in range(N_moe)] for h in range(H_moe)]
    for e in range(E_moe)
]

perm_x, exp_offs, inv_map, raw_counts = sm.moe_permute_align(tokens, topk_ids, E_moe, BM_moe)
perm_y = sm.grouped_gemm_persistent(perm_x, expert_w, exp_offs, BM_moe, BN_moe, num_sms=3)
moe_out = sm.moe_unpermute_combine(perm_y, inv_map, topk_weights)

# 逐词元逐专家参考实现对比，并对比静态最大容量填充浪费的行数
moe_ref = []
for t in range(T_moe):
    acc = [0.0] * N_moe
    for slot in range(TOP_K):
        e = topk_ids[t][slot]
        gw = topk_weights[t][slot]
        for c in range(N_moe):
            acc[c] += gw * sum(tokens[t][h] * expert_w[e][h][c] for h in range(H_moe))
    moe_ref.append(acc)
err_moe = max(abs(moe_out[t][c] - moe_ref[t][c]) for t in range(T_moe) for c in range(N_moe))
static_pad_rows = E_moe * (((max(raw_counts) + BM_moe - 1) // BM_moe) * BM_moe)
dropless_rows = exp_offs[-1]
report(
    "dropless_moe_pipeline",
    raw_counts[2] == 0 and err_moe < 1e-12 and dropless_rows < static_pad_rows,
    f"counts={raw_counts} dropless_rows={dropless_rows} vs static_rows={static_pad_rows} err={err_moe:.2e}",
)

# 6. 正文和幻灯片中的多行 Python 代码必须逐字出现在 code/*.py 中
srcs = [open(f, encoding="utf-8").read() for f in glob.glob("*.py")]
srcs += [re.sub(r"(\S)[ \t]+#.*$", r"\1", s, flags=re.M) for s in srcs]
for md in ("../content.md", "../slides.md"):
    if not os.path.exists(md):
        continue
    for blk in re.findall(r"```python\n(.*?)\n```", open(md, encoding="utf-8").read(), re.S):
        if "\n" in blk and not any(blk in s for s in srcs):
            report("verbatim_" + os.path.basename(md), False, blk.split("\n")[0])
print("代码一致性检查完成")
sys.exit(0 if ok else 1)
