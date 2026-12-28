"""验证 5.2.5 单核代码优化配套代码与正文一致性，运行方式为 python3 test.py。"""
import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import single_core_opt as sco

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. CS:APP 线性回归 T(n) = T0 + c * n 提取 CPE 与延迟界、吞吐率界校验
ns = [256, 512, 1024, 2048, 4096]
t0_ref = 36.0
cyc_alias = [t0_ref + 10.0 * n for n in ns]
cyc_scalar = [t0_ref + 4.0 * n for n in ns]
fit_alias = sco.fit_cpe_and_bounds(ns, cyc_alias)
fit_scalar = sco.fit_cpe_and_bounds(ns, cyc_scalar)
fit_ok = (
    abs(fit_alias["t0_cycles"] - 36.0) < 1e-9
    and abs(fit_alias["cpe"] - 10.0) < 1e-9
    and abs(fit_alias["gflops"] - 0.60) < 1e-9
    and abs(fit_scalar["cpe"] - 4.0) < 1e-9
    and abs(fit_scalar["gflops"] - 1.50) < 1e-9
    and abs(fit_scalar["scalar_latency_cpe"] - 4.0) < 1e-9
    and abs(fit_scalar["scalar_throughput_cpe"] - 0.50) < 1e-9
    and abs(fit_scalar["vector_throughput_cpe"] - 0.0625) < 1e-9
)
report(
    "cpe_linear_fit_and_bounds",
    fit_ok,
    f"alias_CPE={fit_alias['cpe']:.2f}({fit_alias['gflops']:.2f}G) "
    f"scalar_CPE={fit_scalar['cpe']:.2f}({fit_scalar['gflops']:.2f}G) "
    f"vec_bound={fit_scalar['vector_throughput_cpe']:.4f}",
)

# 2. 单累加器 k x 1 展开在整数与浮点归约上的差异（浮点非结合律锁住延迟界 4.00 CPE）
int_1x1 = sco.simulate_unroll_ilp_cpe(1, 1, op_latency=1, issue_rate=2.0)
int_4x1 = sco.simulate_unroll_ilp_cpe(4, 1, op_latency=1, issue_rate=2.0)
fp_1x1 = sco.simulate_unroll_ilp_cpe(1, 1, op_latency=4, issue_rate=2.0)
fp_4x1 = sco.simulate_unroll_ilp_cpe(4, 1, op_latency=4, issue_rate=2.0)
fp_8x1 = sco.simulate_unroll_ilp_cpe(8, 1, op_latency=4, issue_rate=2.0)
unroll_1_ok = (
    abs(int_1x1["cpe"] - 1.20) < 1e-9
    and abs(int_4x1["cpe"] - 1.00) < 1e-9
    and abs(fp_1x1["cpe"] - 4.00) < 1e-9
    and abs(fp_4x1["cpe"] - 4.00) < 1e-9
    and abs(fp_8x1["cpe"] - 4.00) < 1e-9
)
report(
    "kx1_unrolling_latency_wall",
    unroll_1_ok,
    f"int_1x1={int_1x1['cpe']:.2f}->int_4x1={int_4x1['cpe']:.2f} "
    f"fp_1x1={fp_1x1['cpe']:.2f}->fp_8x1={fp_8x1['cpe']:.2f}",
)

# 3. k x k 多累加器利特尔定律饱和拐点 k_min = L * R = 8 与 8 路 SIMD 96 GFLOP/s 阶梯
sc_2x2 = sco.simulate_unroll_ilp_cpe(2, 2, simd_lanes=1)
sc_4x4 = sco.simulate_unroll_ilp_cpe(4, 4, simd_lanes=1)
sc_8x8 = sco.simulate_unroll_ilp_cpe(8, 8, simd_lanes=1)
vec_1x1 = sco.simulate_unroll_ilp_cpe(1, 1, simd_lanes=8)
vec_8x8 = sco.simulate_unroll_ilp_cpe(8, 8, simd_lanes=8)
ilp_ok = (
    abs(sc_2x2["cpe"] - 2.00) < 1e-9
    and abs(sc_4x4["cpe"] - 1.00) < 1e-9
    and abs(sc_8x8["cpe"] - 0.50) < 1e-9
    and abs(sc_8x8["gflops"] - 12.0) < 1e-9
    and abs(vec_1x1["cpe"] - 0.50) < 1e-9
    and abs(vec_1x1["gflops"] - 12.0) < 1e-9
    and abs(vec_8x8["cpe"] - 0.0625) < 1e-9
    and abs(vec_8x8["gflops"] - 96.0) < 1e-9
)
report(
    "littles_law_ilp_and_simd_ladder",
    ilp_ok,
    f"scalar_8x8={sc_8x8['cpe']:.2f}({sc_8x8['gflops']:.1f}G) "
    f"vec_1x1={vec_1x1['cpe']:.2f}({vec_1x1['gflops']:.1f}G) "
    f"vec_8x8={vec_8x8['cpe']:.4f}({vec_8x8['gflops']:.1f}G)",
)

# 4. 寄存器溢出拐点检验（超出 12 个可用累加寄存器后栈访存惩罚令 CPE 回升）
vec_12 = sco.simulate_unroll_ilp_cpe(12, 12, simd_lanes=8, avail_acc_regs=12)
vec_16 = sco.simulate_unroll_ilp_cpe(16, 16, simd_lanes=8, avail_acc_regs=12)
vec_24 = sco.simulate_unroll_ilp_cpe(24, 24, simd_lanes=8, avail_acc_regs=12)
spill_ok = (
    vec_12["spilled_regs"] == 0.0
    and abs(vec_12["cpe"] - 0.0625) < 1e-9
    and vec_16["spilled_regs"] == 4.0
    and vec_16["cpe"] > vec_12["cpe"]
    and vec_24["spilled_regs"] == 12.0
    and vec_24["cpe"] > vec_16["cpe"]
)
report(
    "register_spilling_rebound",
    spill_ok,
    f"k12={vec_12['cpe']:.4f}({vec_12['gflops']:.1f}G) "
    f"k16={vec_16['cpe']:.4f}({vec_16['gflops']:.1f}G) "
    f"k24={vec_24['cpe']:.4f}({vec_24['gflops']:.1f}G)",
)

# 5. 数据相关条件分支预测失败 vs 标量 cmov vs SIMD 掩码谓词化及高代价分支反例校验
br_sorted = sco.evaluate_branch_strategy(mispredict_rate=0.005)
br_random = sco.evaluate_branch_strategy(mispredict_rate=0.50)
br_heavy = sco.evaluate_branch_strategy(
    mispredict_rate=0.05, fast_cycles=1.0, slow_cycles=25.0, prob_slow=0.05
)
branch_ok = (
    br_sorted["best_scalar"] == "branch"
    and abs(float(br_sorted["branched_cpe"]) - 2.08) < 1e-9
    and br_random["best_scalar"] == "cmov"
    and abs(float(br_random["branched_cpe"]) - 10.0) < 1e-9
    and abs(float(br_random["cmov_cpe"]) - 3.50) < 1e-9
    and abs(float(br_random["simd_masked_cpe"]) - 0.4375) < 1e-9
    and abs(float(br_random["breakeven_mispredict"]) - 1.5 / 16.0) < 1e-9
    and br_heavy["best_scalar"] == "branch"
    and float(br_heavy["cmov_cpe"]) > 7.0 * float(br_heavy["branched_cpe"])
)
report(
    "branch_vs_cmov_and_simd_predication",
    branch_ok,
    f"sorted={br_sorted['branched_cpe']:.2f} random={br_random['branched_cpe']:.2f} "
    f"cmov={br_random['cmov_cpe']:.2f} simd={br_random['simd_masked_cpe']:.4f} "
    f"p*={br_random['breakeven_mispredict']:.4f}",
)

# 6. 跨代际微结构经验式网格自动调优（适配不同流水线延迟与寄存器容量上限）
gen1_avx2 = {"op_latency": 4.0, "issue_rate": 2.0, "max_simd_lanes": 4.0,
             "avail_acc_regs": 10.0, "freq_ghz": 3.0}
gen2_avx512 = {"op_latency": 5.0, "issue_rate": 2.0, "max_simd_lanes": 8.0,
               "avail_acc_regs": 24.0, "freq_ghz": 3.0}
u_grid = [1, 2, 4, 8, 10, 12, 16, 20]
k_grid = [1, 2, 4, 8, 10, 12, 16]
tune1 = sco.autotune_kernel_grid(gen1_avx2, u_grid, k_grid, [1, 4, 8])
tune2 = sco.autotune_kernel_grid(gen2_avx512, u_grid, k_grid, [1, 4, 8])
tune_ok = (
    tune1["simd_lanes"] == 4
    and tune1["accumulators"] == 8
    and abs(float(tune1["cpe"]) - 0.125) < 1e-9
    and abs(float(tune1["gflops"]) - 48.0) < 1e-9
    and tune2["simd_lanes"] == 8
    and tune2["accumulators"] >= 10
    and abs(float(tune2["cpe"]) - 0.0625) < 1e-9
    and abs(float(tune2["gflops"]) - 96.0) < 1e-9
)
report(
    "empirical_autotuning_cross_generation",
    tune_ok,
    f"gen1=(W={tune1['simd_lanes']},k={tune1['accumulators']},G={tune1['gflops']:.1f}) "
    f"gen2=(W={tune2['simd_lanes']},k={tune2['accumulators']},G={tune2['gflops']:.1f})",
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
