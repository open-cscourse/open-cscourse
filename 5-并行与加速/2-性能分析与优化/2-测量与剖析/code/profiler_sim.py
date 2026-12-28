"""5.2.2 测量与剖析配套教学示意代码，涵盖稳态计时统计、火焰图聚合、TMAM 槽位分解、异构时间线与核函数诊断。"""
import math


def _percentile_sorted(sorted_vals, q):
    """在线性插值分位数定义下计算已排序样本序列的分位数值。"""
    pos = (len(sorted_vals) - 1) * q
    lo, hi = int(math.floor(pos)), int(math.ceil(pos))
    return sorted_vals[lo] * (1.0 - (pos - lo)) + sorted_vals[hi] * (pos - lo)


def summarize_steady_timings(samples_us, warmup_runs=3):
    """剔除前若干轮冷启动预热样本，计算稳态耗时的中位数、四分位距与置信区间半宽。"""
    steady = sorted(samples_us[warmup_runs:])
    n = len(steady)
    mean_val = sum(steady) / n
    median_val = _percentile_sorted(steady, 0.50)
    iqr_val = _percentile_sorted(steady, 0.75) - _percentile_sorted(steady, 0.25)
    variance = sum((x - mean_val) ** 2 for x in steady) / max(n - 1, 1)
    ci95_half = 1.96 * math.sqrt(variance / n)
    return {"n": n, "median_us": round(median_val, 2), "iqr_us": round(iqr_val, 2),
            "mean_us": round(mean_val, 2), "ci95_half_us": round(ci95_half, 2)}


def aggregate_flame_stacks(sampled_stacks):
    """将采样得到的调用栈序列聚合为前缀包含占比与栈顶自身热点占比。"""
    total = len(sampled_stacks)
    prefix_hits, self_hits = {}, {}
    for stack in sampled_stacks:
        for depth in range(1, len(stack) + 1):
            prefix = tuple(stack[:depth])
            prefix_hits[prefix] = prefix_hits.get(prefix, 0) + 1
        self_hits[stack[-1]] = self_hits.get(stack[-1], 0) + 1
    widths = {p: round(prefix_hits[p] / total, 4) for p in sorted(prefix_hits)}
    hotspots = {fn: round(cnt / total, 4) for fn, cnt in sorted(self_hits.items())}
    return {"widths": widths, "self_hotspots": hotspots}


def classify_tmam_slots(total_cycles, issue_width, retired_uops, recovery_bubbles,
                        issued_uops, frontend_stall_slots, mem_stall_cycles, backend_stall_cycles):
    """按自顶向下微结构分析方法将超标量总发射槽位分解为四类一级占比与两类后端子项。"""
    total_slots = float(total_cycles * issue_width)
    retiring = retired_uops / total_slots
    bad_spec = (issued_uops - retired_uops + recovery_bubbles) / total_slots
    frontend = frontend_stall_slots / total_slots
    backend = max(0.0, 1.0 - (retiring + bad_spec + frontend))
    memory_bound = backend * min(1.0, mem_stall_cycles / max(backend_stall_cycles, 1))
    core_bound = backend - memory_bound
    scores = [("retiring", retiring), ("bad_speculation", bad_spec),
              ("frontend_bound", frontend), ("memory_bound", memory_bound), ("core_bound", core_bound)]
    return {"retiring": round(retiring, 4), "bad_speculation": round(bad_spec, 4),
            "frontend_bound": round(frontend, 4), "backend_bound": round(backend, 4),
            "memory_bound": round(memory_bound, 4), "core_bound": round(core_bound, 4),
            "primary_bottleneck": max(scores, key=lambda x: x[1])[0]}


def _merge_intervals(spans):
    """将可能重叠的时间区间列表合并为互不相交的有序闭区间序列。"""
    if not spans:
        return []
    ordered = sorted(spans)
    merged = [list(ordered[0])]
    for s, e in ordered[1:]:
        if s <= merged[-1][1]:
            merged[-1][1] = max(merged[-1][1], e)
        else:
            merged.append([s, e])
    return [(a, b) for a, b in merged]


def analyze_async_timeline(host_enqueues, compute_kernels, comm_ops):
    """对比主机异步入队计时与真实异构端到端耗时，并核算发射气泡与计算通信重叠率。"""
    comp, comm = _merge_intervals(compute_kernels), _merge_intervals(comm_ops)
    t0 = min(s for s, _ in host_enqueues)
    naive_host_us = max(e for _, e in host_enqueues) - t0
    true_e2e_us = max([e for _, e in comp] + [e for _, e in comm] + [e for _, e in host_enqueues]) - t0
    host_bubble_us = sum(comp[i][0] - comp[i - 1][1] for i in range(1, len(comp)))
    overlap_us = sum(max(0.0, min(ke, ce) - max(ks, cs)) for ks, ke in comp for cs, ce in comm)
    comm_total_us = sum(e - s for s, e in comm)
    ratio = (overlap_us / comm_total_us) if comm_total_us > 0 else 0.0
    return {"naive_host_us": round(naive_host_us, 2), "true_e2e_us": round(true_e2e_us, 2),
            "host_bubble_us": round(host_bubble_us, 2), "overlap_us": round(overlap_us, 2),
            "comm_overlap_ratio": round(ratio, 4)}


def diagnose_kernel_profile(compute_sol_pct, mem_sol_pct, long_sb_pct, short_sb_pct,
                            ideal_bytes, sector_bytes, spilled_bytes=0):
    """结合峰值吞吐占比、线程束停顿分布、合并访存效率与寄存器溢出量诊断核函数瓶颈。"""
    coalescing_eff = ideal_bytes / max(sector_bytes, 1)
    if compute_sol_pct >= 65.0 and compute_sol_pct >= mem_sol_pct:
        regime = "compute_bound"
    elif mem_sol_pct >= 60.0 or long_sb_pct >= 35.0:
        regime = "uncoalesced_memory_bound" if coalescing_eff < 0.5 else "bandwidth_memory_bound"
    elif short_sb_pct >= 30.0:
        regime = "shared_or_short_latency_bound"
    else:
        regime = "latency_or_occupancy_bound"
    return {"regime": regime, "coalescing_eff": round(coalescing_eff, 4),
            "has_register_spill": spilled_bytes > 0}
