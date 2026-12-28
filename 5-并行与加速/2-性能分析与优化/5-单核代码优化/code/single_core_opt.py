"""5.2.5 单核代码优化配套定量模型，涵盖循环 CPE 线性拟合、超标量关键路径与溢出模拟、无分支谓词化权衡及网格自动调优。"""


def fit_cpe_and_bounds(
    lengths: list[int], cycles: list[float], op_latency: int = 4,
    issue_rate: float = 2.0, simd_lanes: int = 8, freq_ghz: float = 3.0,
) -> dict[str, float]:
    """用最小二乘法拟合 T(n) = T0 + c * n 提取循环 CPE，并计算微结构延迟界与吞吐率界。"""
    mean_n, mean_t = sum(lengths) / len(lengths), sum(cycles) / len(cycles)
    num = sum((n - mean_n) * (t - mean_t) for n, t in zip(lengths, cycles))
    cpe = num / sum((n - mean_n) ** 2 for n in lengths)
    return {"t0_cycles": mean_t - cpe * mean_n, "cpe": cpe,
            "gflops": (2.0 / cpe) * freq_ghz,
            "scalar_latency_cpe": float(op_latency),
            "scalar_throughput_cpe": 1.0 / issue_rate,
            "vector_throughput_cpe": 1.0 / (issue_rate * simd_lanes)}


def simulate_unroll_ilp_cpe(
    unroll_ops: int, accumulators: int, simd_lanes: int = 1, aliasing: bool = False,
    op_latency: int = 4, issue_rate: float = 2.0, avail_acc_regs: int = 12,
    retire_width: float = 5.0, spill_penalty: float = 1.5, freq_ghz: float = 3.0,
) -> dict[str, float]:
    """模拟乱序超标量核心在内存别名、循环展开、多路累加、向量化与寄存器溢出下的 CPE。"""
    if aliasing:
        cpe = (op_latency + 6.0) / simd_lanes
        return {"cpe": cpe, "gflops": (2.0 / cpe) * freq_ghz, "spilled_regs": 0.0}
    spilled, chain = max(0, accumulators - avail_acc_regs), unroll_ops / accumulators
    crit = chain * op_latency + (spilled / accumulators) * chain * spill_penalty * 2.0
    fma_cyc = unroll_ops / issue_rate + spilled * chain * 0.5
    uops_cyc = (2.0 * unroll_ops + 4.0 + 2.0 * spilled * chain) / retire_width
    cpe = max(crit, fma_cyc, uops_cyc) / (unroll_ops * simd_lanes)
    return {"cpe": cpe, "gflops": (2.0 / cpe) * freq_ghz, "spilled_regs": float(spilled)}


def evaluate_branch_strategy(
    mispredict_rate: float, penalty_cycles: float = 16.0, fast_cycles: float = 1.0,
    slow_cycles: float = 2.0, prob_slow: float = 0.5, select_overhead: float = 0.5,
    simd_lanes: int = 8,
) -> dict[str, float | str]:
    """对比条件分支、标量条件传送与 SIMD 掩码谓词化的每元素周期数及无分支盈亏临界错误率。"""
    exp_work = (1.0 - prob_slow) * fast_cycles + prob_slow * slow_cycles
    branched_cpe = exp_work + 0.5 + mispredict_rate * penalty_cycles
    cmov_cpe = fast_cycles + slow_cycles + select_overhead
    wasted = prob_slow * fast_cycles + (1.0 - prob_slow) * slow_cycles
    p_star = (wasted + select_overhead - 0.5) / penalty_cycles
    return {"branched_cpe": branched_cpe, "cmov_cpe": cmov_cpe,
            "simd_masked_cpe": cmov_cpe / simd_lanes, "breakeven_mispredict": p_star,
            "best_scalar": "cmov" if cmov_cpe < branched_cpe else "branch"}


def autotune_kernel_grid(
    arch_profile: dict[str, float], unroll_candidates: list[int],
    acc_candidates: list[int], simd_options: list[int],
) -> dict[str, int | float]:
    """在目标微结构参数上对展开度数、累加器路数与向量宽度的合法组合执行网格寻优。"""
    best: dict[str, int | float] = {"cpe": float("inf")}
    lat, regs = int(arch_profile["op_latency"]), int(arch_profile["avail_acc_regs"])
    for w in (w for w in simd_options if w <= int(arch_profile["max_simd_lanes"])):
        for u in unroll_candidates:
            for k in (k for k in acc_candidates if k <= u and u % k == 0):
                res = simulate_unroll_ilp_cpe(
                    u, k, w, op_latency=lat, issue_rate=arch_profile["issue_rate"], avail_acc_regs=regs)
                if res["cpe"] < float(best["cpe"]):
                    best = {"simd_lanes": w, "unroll_ops": u, "accumulators": k, **res}
    return best
