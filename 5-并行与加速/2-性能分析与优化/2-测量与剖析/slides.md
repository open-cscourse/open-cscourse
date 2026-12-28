# 测量与剖析

## 本节逻辑脉络与核心问题

<!-- 大纲 性能测量规程与基准测试 -->

![](fig/roadmap.svg){width=74%}

理论加速上界依赖准确的实测耗时输入。本节自外向内依次讲解稳态计时与基准测试、CPU 采样火焰图与槽位分解、深度学习时间线剖析以及核函数剖析与并发调试。

## 异构异步计时陷阱与预热稳态规程

![](fig/async_timing.svg){width=72%}

主机侧直接包裹异步算子仅测到微秒级命令入队耗时，必须使用起止设备流事件记录硬件时间戳，并在剔除即时编译、缺页、冷缓存与调频爬升后采集热稳态样本。

## 稳态分位数统计与分层基准测试规范

```python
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
```

中位数与四分位距能抵抗单向系统中断毛刺；微基准须用校验和或黑盒原语防死代码消除，MLPerf 则以目标精度收敛时间和尾延迟约束下的吞吐率为准。

## 统计采样火焰图与微结构槽位分解

<!-- 大纲 CPU 采样剖析与槽位归因 -->

![](fig/flame_tmam.svg){width=74%}

基于硬件性能监控计数器的周期采样兼具低开销与统计无偏性；火焰图定位顶层宽平顶热点函数，自顶向下微结构分析方法进一步将流水线槽位归因至具体硬件停顿。

## 调用栈前缀聚合与热点时间无关性

```python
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
```

火焰图在每一层按函数名字母序归并相同调用前缀，框宽严格对应采样周期份额而与执行先后无关，仅栈顶无子函数遮盖的宽平顶代表自身周期消耗。

## 自顶向下超标量流水线槽位守恒核算

```python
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
```

总发射槽位一级守恒划分为提交、错误推测、前端受限与后端受限，二级按阻塞访存周期比例将后端拆分为访存受限与核心受限。

## 深度学习跨层多泳道时间线剖析

<!-- 大纲 深度学习多泳道时间线剖析 -->

![](fig/dl_timeline.svg){width=74%}

多泳道时间线在统一物理时间轴上对齐主机分派、锁页 DMA 传输流、设备计算流与集合通信流，直观识别主机发射气泡、`.item()` 隐式同步空窗与通信暴露缺口。

## 发射气泡与计算通信重叠率定量核算

```python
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
```

合并设备流区间后即可精确量化计算流相邻核函数间的主机发射气泡，以及反向计算与跨卡集合通信的并行掩盖比例。

## 核函数级硬件剖析与并发正确性调试

<!-- 大纲 核函数级硬件剖析与并发调试 -->

![](fig/kernel_debug.svg){width=74%}

核函数硬件剖析联合峰值吞吐占比、记分牌停顿、扇区合并效率与寄存器溢出定位慢因；并发卫士 `memcheck`、`racecheck` 与源码映射状态归约定位越界、竞争及 `NaN` 首现语句。

## 核内吞吐停顿与合并访存联合诊断

```python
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
```

显存峰值占比高或长记分牌停顿突出时，进一步按理想字节与实传 32 字节扇区之比区分高合并带宽饱和与跨步未合并带宽浪费，并检查局部存储溢出。
