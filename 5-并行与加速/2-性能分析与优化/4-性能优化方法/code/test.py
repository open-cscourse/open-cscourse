"""验证 5.2.4 性能优化方法配套代码与正文及幻灯片代码块逐字一致性，运行方式为 python3 test.py。"""
import glob
import math
import os
import re
import sys
import time

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import opt_methodology as om

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 过早优化阿姆达尔收益边界与五步闭环瓶颈接力迁移检验
cold_step = om.evaluate_opt_step(
    {"non_critical": 3.0, "main_pipeline": 97.0}, hotspot="non_critical", local_k=10.0, slo_ms=50.0
)
step1 = om.evaluate_opt_step(
    {"dist_kernel": 65.0, "post_filter": 25.0, "network_io": 10.0},
    hotspot="dist_kernel", local_k=5.0, slo_ms=30.0, max_err=2e-13, tol=1e-10,
)
step2 = om.evaluate_opt_step(
    {"dist_kernel": 13.0, "post_filter": 25.0, "network_io": 10.0},
    hotspot="post_filter", local_k=5.0, slo_ms=30.0, max_err=5e-12, tol=1e-10,
)
bad_err = om.evaluate_opt_step(
    {"dist_kernel": 13.0, "post_filter": 5.0, "network_io": 10.0},
    hotspot="dist_kernel", local_k=2.0, slo_ms=30.0, max_err=1e-3, tol=1e-10,
)
cycle_ok = (
    abs(cold_step["speedup"] - 1.0 / 0.973) < 1e-4
    and step1["next_bottleneck"] == "post_filter"
    and not step1["meets_slo"]
    and abs(step2["new_total_ms"] - 28.0) < 1e-9
    and step2["meets_slo"]
    and not bad_err["valid"]
    and not bad_err["meets_slo"]
)
report(
    "five_step_cycle_and_knuth_amdahl",
    cycle_ok,
    f"cold_10x={cold_step['speedup']:.4f}x step1_next={step1['next_bottleneck']} step2_ms={step2['new_total_ms']}",
)

# 2. 批处理与启动开销分摊定律检验（B = B_1/2 达五成峰值，B = 9 B_1/2 达九成峰值）
b1 = om.amortized_batch_metrics(batch_size=1, t0_us=16.0, item_us=0.5)
b_half = om.amortized_batch_metrics(batch_size=32, t0_us=16.0, item_us=0.5)
b_9x = om.amortized_batch_metrics(batch_size=288, t0_us=16.0, item_us=0.5)
batch_ok = (
    abs(b1["b_half"] - 32.0) < 1e-9
    and abs(b1["per_item_us"] - 16.5) < 1e-9
    and abs(b_half["peak_ratio"] - 0.5) < 1e-9
    and abs(b_9x["peak_ratio"] - 0.9) < 1e-9
    and b_9x["per_item_us"] < b1["per_item_us"] / 25.0
)
report(
    "batching_amortization_half_peak",
    batch_ok,
    f"B_half={b1['b_half']} item_B1={b1['per_item_us']}us item_B288={b_9x['per_item_us']:.4f}us",
)

# 3. 四阶成对平方欧氏距离矩阵输出数值等价性检验（含非整除尾块与自距离零值边界）
m_t, n_t, k_t = 37, 43, 29
mat_x = [[math.sin(0.17 * i + 0.31 * d) for d in range(k_t)] for i in range(m_t)]
mat_y = [[math.cos(0.23 * j - 0.19 * d) for d in range(k_t)] for j in range(n_t)]
mat_y[5] = list(mat_x[3])  # 注入完全相等向量，检验代数展开下舍入负噪截断为零

d0 = om.sqdist_v0_naive(mat_x, mat_y)
d1, dram_elems_v1 = om.sqdist_v1_rowbatch(mat_x, mat_y)
d2 = om.sqdist_v2_algebraic(mat_x, mat_y)
d3 = om.sqdist_v3_tiled(mat_x, mat_y, block_size=11)

max_err_v1 = max(abs(d0[i][j] - d1[i][j]) for i in range(m_t) for j in range(n_t))
max_err_v2 = max(abs(d0[i][j] - d2[i][j]) for i in range(m_t) for j in range(n_t))
max_err_v3 = max(abs(d0[i][j] - d3[i][j]) for i in range(m_t) for j in range(n_t))
equiv_ok = (
    max_err_v1 < 1e-12
    and max_err_v2 < 1e-11
    and max_err_v3 < 1e-11
    and d2[3][5] >= 0.0
    and d3[3][5] >= 0.0
    and d2[3][5] < 1e-12
    and dram_elems_v1 == 5 * m_t * n_t * k_t
)
report(
    "sqdist_numerical_equivalence_and_tail_tiles",
    equiv_ok,
    f"err_v1={max_err_v1:.2e} err_v2={max_err_v2:.2e} err_v3={max_err_v3:.2e} self_d={d3[3][5]:.1e}",
)

# 4. 纯 Python 下代数恒等展开与强度削减（V2）相对朴素三重循环（V0）真实加速检验
m_b, n_b, k_b = 56, 56, 48
xb = [[(i * 7 + d * 3) % 97 * 0.01 for d in range(k_b)] for i in range(m_b)]
yb = [[(j * 5 + d * 11) % 89 * 0.01 for d in range(k_b)] for j in range(n_b)]
# 预热一轮
om.sqdist_v0_naive(xb[:8], yb[:8])
om.sqdist_v2_algebraic(xb[:8], yb[:8])
t0_s = time.perf_counter()
res0 = om.sqdist_v0_naive(xb, yb)
dt_v0 = time.perf_counter() - t0_s
t1_s = time.perf_counter()
res2 = om.sqdist_v2_algebraic(xb, yb)
dt_v2 = time.perf_counter() - t1_s
bench_err = max(abs(res0[i][j] - res2[i][j]) for i in range(m_b) for j in range(n_b))
report(
    "real_execution_algebraic_speedup",
    dt_v2 < dt_v0 and bench_err < 1e-11,
    f"v0={dt_v0*1e3:.2f}ms v2={dt_v2*1e3:.2f}ms speedup={dt_v0/max(dt_v2,1e-9):.2f}x",
)

# 5. 案例研究（M=N=K=2000, b=200, FP64）四阶工作量、主存流量与屋顶线跨越平衡点核算
roof = om.account_sqdist_roofline(m=2000, n=2000, k=2000, tile_b=200, elem_bytes=8)
roof_ok = (
    abs(roof["V1"]["w_gflop"] - 24.0) < 1e-9
    and abs(roof["V1"]["q_gb"] - 320.0) < 1e-9
    and abs(roof["V1"]["intensity"] - 0.075) < 1e-9
    and abs(roof["V2"]["w_gflop"] - 16.028) < 1e-4
    and abs(roof["V2"]["q_gb"] - 64.128) < 1e-3
    and abs(roof["V2"]["intensity"] - 0.25) < 1e-3
    and abs(roof["V3"]["q_gb"] - 0.736) < 1e-6
    and abs(roof["V3"]["intensity"] - 21.777) < 1e-2
    and roof["V3"]["intensity"] > 15.0  # 向右跨越整机 15.0 FLOP/B 平衡点
    and abs(roof["V3"]["ceil_gflops"] - 12.0) < 1e-6  # 受限于单核单累加器 12 GFLOP/s
    and abs(roof["V4"]["ceil_gflops"] - 1500.0) < 1e-6  # 多累加器加十六核直达整机平顶
)
report(
    "case_study_roofline_accounting",
    roof_ok,
    f"I1={roof['V1']['intensity']} I2={roof['V2']['intensity']} I3={roof['V3']['intensity']} Q3={roof['V3']['q_gb']}GB",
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
