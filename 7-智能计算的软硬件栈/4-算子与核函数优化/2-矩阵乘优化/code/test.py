"""验证 7.4.2 矩阵乘优化配套代码与正文及幻灯片一致性。"""
import glob
import math
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import gemm_opt as go

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 共享内存加寄存器双层分块在规整尺寸下的访存缩减倍数与非整除尺寸下的精确等价性
M1, N1, K1 = 64, 64, 64
A1 = [((i * 7 + k * 3) % 13 - 6) * 0.25 for i in range(M1) for k in range(K1)]
B1 = [((k * 5 + j * 11) % 9 - 4) * 0.5 for k in range(K1) for j in range(N1)]
c_naive, st_naive = go.naive_gemm_with_stats(A1, B1, M1, N1, K1)
c_tiled, st_tiled = go.hierarchical_tiled_gemm(A1, B1, M1, N1, K1, BM=32, BN=32, BK=16, TM=4, TN=4)
err_t1 = max(abs(u - v) for u, v in zip(c_naive, c_tiled))
# 非整除边界尺寸 M=37, N=29, K=45
M2, N2, K2 = 37, 29, 45
A2 = [((i * 3 + k * 5) % 7 - 3) * 0.2 for i in range(M2) for k in range(K2)]
B2 = [((k * 2 + j * 9) % 11 - 5) * 0.1 for k in range(K2) for j in range(N2)]
c_ref2, _ = go.naive_gemm_with_stats(A2, B2, M2, N2, K2)
c_til2, _ = go.hierarchical_tiled_gemm(A2, B2, M2, N2, K2, BM=16, BN=16, BK=8, TM=4, TN=4)
err_t2 = max(abs(u - v) for u, v in zip(c_ref2, c_til2))
report(
    "hierarchical_tiling_reuse",
    err_t1 < 1e-12
    and err_t2 < 1e-12
    and st_naive["hbm_reads"] == 524288
    and st_tiled["hbm_reads"] == 16384
    and st_tiled["sram_reads"] == 131072,
    f"hbm={st_naive['hbm_reads']}->{st_tiled['hbm_reads']} sram={st_tiled['sram_reads']}",
)

# 2. 不等长分组矩阵乘（Grouped GEMM）统一虚拟分块网格正确性
probs = []
for m_g, n_g, k_g in ((19, 16, 24), (7, 20, 16), (33, 12, 20)):
    ag = [((r + k) % 5 - 2) * 0.5 for r in range(m_g) for k in range(k_g)]
    bg = [((k * 3 + c) % 7 - 3) * 0.25 for k in range(k_g) for c in range(n_g)]
    probs.append((ag, bg, m_g, n_g, k_g))
g_outs, total_tiles = go.grouped_gemm_unified_grid(probs, BM=16, BN=16)
g_ok = True
for (ag, bg, m_g, n_g, k_g), cg in zip(probs, g_outs):
    ref_g, _ = go.naive_gemm_with_stats(ag, bg, m_g, n_g, k_g)
    if max(abs(u - v) for u, v in zip(cg, ref_g)) > 1e-12:
        g_ok = False
report("grouped_gemm_grid", g_ok and total_tiles == (2 * 1 + 1 * 2 + 3 * 1), f"tiles={total_tiles}")

# 3. 二级缓存分组派发重排（16x16 网格，16 个并发块从 17 条输入带降至 8 条输入带）
row_major = [(m, n) for m in range(16) for n in range(16)]
grouped = go.l2_grouped_tile_schedule(16, 16, group_m=4)
strips_row = go.count_wave_unique_strips(row_major, wave_size=16)
strips_grp = go.count_wave_unique_strips(grouped, wave_size=16)
report(
    "l2_tile_swizzling",
    len(set(grouped)) == 256 and strips_row == 17 and strips_grp == 8,
    f"row_major_strips={strips_row} grouped_strips={strips_grp}",
)

# 4. 瘦长形状 Split-K 并行累加等价性与 Stream-K 流式工作单元均摊边界归约上界
Ms, Ns, Ks = 32, 32, 256
As = [((i * 11 + k) % 13 - 6) * 0.125 for i in range(Ms) for k in range(Ks)]
Bs = [((k * 3 + j * 7) % 11 - 5) * 0.25 for k in range(Ks) for j in range(Ns)]
c_sk_ref, _ = go.naive_gemm_with_stats(As, Bs, Ms, Ns, Ks)
c_sk_out, sk_blocks = go.split_k_gemm(As, Bs, Ms, Ns, Ks, BM=16, BN=16, split_k=8)
err_sk = max(abs(u - v) for u, v in zip(c_sk_ref, c_sk_out))
assigns, shared_tiles = go.stream_k_partition(grid_m=5, grid_n=3, k_tiles=10, num_sms=8)
spans = [e - s for s, e in assigns]
report(
    "split_k_and_stream_k",
    err_sk < 1e-12 and sk_blocks == 32 and (max(spans) - min(spans) <= 1) and shared_tiles <= 7,
    f"split_k_blocks={sk_blocks} stream_k_shared={shared_tiles}",
)

# 5. 环形多缓冲满空双屏障与奇偶相位翻转状态机验证（放行合法序列，拦截三类典型并发缺陷）
tr_ok = go.verify_ring_trace(3, go.build_ring_trace(3, 10, bug=None))
tr_race_w = go.verify_ring_trace(3, go.build_ring_trace(3, 10, bug="skip_wait_empty"))
tr_race_r = go.verify_ring_trace(3, go.build_ring_trace(3, 10, bug="skip_wait_full"))
tr_phase = go.verify_ring_trace(3, go.build_ring_trace(3, 10, bug="no_phase_flip"))
report(
    "ring_barrier_verifier",
    tr_ok["ok"]
    and (not tr_race_w["ok"] and tr_race_w["error"] == "produce_arrive_full_violation")
    and (not tr_race_r["ok"] and tr_race_r["error"] == "consume_arrive_empty_violation")
    and (not tr_phase["ok"] and tr_phase["error"] == "wait_empty_violation"),
    f"ok={tr_ok['ok']} w_bug={tr_race_w['error']} r_bug={tr_race_r['error']} p_bug={tr_phase['error']}",
)

# 6. 混合精度大 K 维数值正确性校验（放行合理低精度舍入扰动，拦截 NaN 与超界偏差）
Mn, Nn, Kn = 16, 16, 128
An = [((i * 17 + k * 5) % 19 - 9) * (1.0 / math.sqrt(Kn)) for i in range(Mn) for k in range(Kn)]
Bn = [((k * 13 + j * 3) % 17 - 8) * (1.0 / math.sqrt(Kn)) for k in range(Kn) for j in range(Nn)]
c_exact, _ = go.naive_gemm_with_stats(An, Bn, Mn, Nn, Kn)
u_fp16 = 2.0 ** -11
c_fp16_like = [v * (1.0 + (((idx % 7) - 3) * 0.25) * u_fp16) for idx, v in enumerate(c_exact)]
c_corrupt = list(c_fp16_like)
c_corrupt[5] += 0.5
c_nan = list(c_fp16_like)
c_nan[0] = float("nan")
v_good = go.verify_gemm_numerical(c_fp16_like, An, Bn, Mn, Nn, Kn, unit_roundoff=u_fp16)
v_bad = go.verify_gemm_numerical(c_corrupt, An, Bn, Mn, Nn, Kn, unit_roundoff=u_fp16)
v_nan = go.verify_gemm_numerical(c_nan, An, Bn, Mn, Nn, Kn, unit_roundoff=u_fp16)
report(
    "mixed_precision_validation",
    v_good["ok"] and (not v_bad["ok"]) and (not v_nan["ok"]),
    f"rel_frob={v_good['rel_frob']:.2e} bad={v_bad['reason']} nan={v_nan['reason']}",
)

# 7. 正文和幻灯片中的多行 Python 代码必须逐字出现在 code/*.py 中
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
