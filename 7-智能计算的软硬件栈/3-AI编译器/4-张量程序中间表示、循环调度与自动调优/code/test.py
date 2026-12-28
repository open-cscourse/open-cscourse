"""验证 7.3.4 张量程序中间表示、循环调度与自动调优配套代码与正文一致性。运行命令 python3 test.py"""
import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import tensor_ir_schedule as ts

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 非整除尺寸（M=13, N=11, K=15）下的 split 与 reorder 多级分块等价性检验
M, N, K = 13, 11, 15
A = [[((i * 7 + k * 3) % 11 - 5) * 0.25 for k in range(K)] for i in range(M)]
B = [[((k * 5 + j * 4) % 9 - 4) * 0.5 for j in range(N)] for k in range(K)]
bias = [(j - 5) * 0.3 for j in range(N)]

naive_sched = ts.split_and_reorder([("i", M), ("j", N), ("k", K)], {}, ["i", "j", "k"])
tiled_sched = ts.split_and_reorder(
    [("i", M), ("j", N), ("k", K)],
    {"i": 4, "j": 4, "k": 4},
    ["i_o", "j_o", "k_o", "i_i", "k_i", "j_i"],
)
y_naive, w_naive = ts.execute_scheduled_matmul_relu(A, B, bias, naive_sched, inline_epilogue=False)
y_tiled, w_tiled = ts.execute_scheduled_matmul_relu(A, B, bias, tiled_sched, inline_epilogue=False)
err_tile = max(abs(y_naive[i][j] - y_tiled[i][j]) for i in range(M) for j in range(N))
report(
    "split_reorder_equivalence",
    len(tiled_sched["loops"]) == 6 and err_tile < 1e-12,
    f"loops={len(tiled_sched['loops'])} max_err={err_tile:.2e}",
)

# 2. 算子内联（compute_inline）消除中间矩阵片外写回并保持数值严格一致
y_inlined, w_inlined = ts.execute_scheduled_matmul_relu(A, B, bias, tiled_sched, inline_epilogue=True)
err_inline = max(abs(y_naive[i][j] - y_inlined[i][j]) for i in range(M) for j in range(N))
saved_writes = w_naive - w_inlined
report(
    "compute_inline_fusion",
    err_inline < 1e-12 and saved_writes == M * N,
    f"saved_global_writes={saved_writes} max_err={err_inline:.2e}",
)

# 3. 循环依赖距离向量判定（无依赖、单轴依赖可交换、反斜向 (1, -1) 依赖禁止交换）
r_indep = ts.analyze_loop_legality(2, [])
r_row = ts.analyze_loop_legality(2, [(1, 0)])
r_anti = ts.analyze_loop_legality(2, [(1, -1)])
init_g = [[float(i * 10 + j) for j in range(5)] for i in range(5)]
g_legal = ts.run_antidiag_loop(init_g, swap_loops=False)
g_illegal = ts.run_antidiag_loop(init_g, swap_loops=True)
report(
    "loop_dependence_legality",
    r_indep["can_parallel"] == [True, True]
    and r_row["can_parallel"] == [False, True]
    and r_row["can_swap_adj"] == [True]
    and r_anti["can_parallel"] == [False, True]
    and r_anti["can_swap_adj"] == [False]
    and g_legal != g_illegal,
    f"anti_swap={r_anti['can_swap_adj'][0]} corrupt_detected={g_legal != g_illegal}",
)

# 4. 二维波前依赖 [(1, 0), (0, 1)] 与多面体仿射倾斜变换 t = i + j 数值精确性
r_wave = ts.analyze_loop_legality(2, [(1, 0), (0, 1)])
wave_init = [[float((i + 1) * 3 + (j + 1) * 2) for j in range(6)] for i in range(6)]
wave_seq = [list(r) for r in wave_init]
for i in range(1, 6):
    for j in range(1, 6):
        wave_seq[i][j] = 0.5 * (wave_seq[i - 1][j] + wave_seq[i][j - 1])
wave_skew = ts.run_wavefront_skewed_2d(wave_init)
err_wave = max(abs(wave_seq[i][j] - wave_skew[i][j]) for i in range(6) for j in range(6))
report(
    "polyhedral_wavefront_skew",
    r_wave["can_parallel"] == [False, False] and err_wave == 0.0,
    f"direct_parallel={r_wave['can_parallel']} skew_err={err_wave}",
)

# 5. 片上缓存硬约束代价模型（超限大块被拒为 0 分，均衡分块显著优于瘦窄分块）
s_tiny = ts.estimate_tiled_matmul_score(512, 512, 512, {"BM": 4, "BN": 4, "BK": 4, "unroll": 1})
s_good = ts.estimate_tiled_matmul_score(512, 512, 512, {"BM": 128, "BN": 128, "BK": 64, "unroll": 4})
s_over = ts.estimate_tiled_matmul_score(512, 512, 512, {"BM": 256, "BN": 256, "BK": 128, "unroll": 4})
report(
    "sram_constrained_cost_model",
    s_over == 0.0 and s_good > s_tiny * 15.0,
    f"tiny={s_tiny} good={s_good} oversize={s_over}",
)

# 6. 模拟退火自动调优器（在 256 组候选中仅评估 28 次即逼近全局最优配置）
candidates = [
    {"BM": bm, "BN": bn, "BK": bk, "unroll": ur}
    for bm in (8, 32, 64, 128)
    for bn in (8, 32, 64, 128)
    for bk in (16, 32, 64, 128)
    for ur in (1, 2, 4, 16)
]
score_fn = lambda c: ts.estimate_tiled_matmul_score(512, 512, 512, c, sram_limit_bytes=65536)
oracle_best = max(score_fn(c) for c in candidates)
sa_cfg, sa_score = ts.simulated_annealing_autotune(candidates, score_fn, budget=28, seed=42)
report(
    "simulated_annealing_search",
    len(candidates) == 256 and sa_score >= 0.95 * oracle_best and sa_score > s_tiny * 15.0,
    f"space={len(candidates)} budget=28 sa={sa_score} oracle={oracle_best}",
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
