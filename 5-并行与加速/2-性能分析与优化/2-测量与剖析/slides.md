# 测量与剖析

## 时钟源语义与墙钟核时背离
<!-- 大纲 稳态测量与分层基准 -->

![](fig/clock_divergence.svg){width=64%}

系统日历时钟易受网络校时回拨干扰，性能计时必须采用严格单调递增的 `CLOCK_MONOTONIC`（即 `time.perf_counter()`）或带串行化栅栏的恒定速率时间戳计数器。单线程输入输出休眠不计入进程 CPU 时间，多核并行则会按核心数倍增核时，评估响应延迟与系统加速比一律以单调墙钟时间为准。

## 异构异步流打点与预热稳态规程

![](fig/steady_warmup.svg){width=64%}

加速器依托异步硬件流解耦发射与执行，主机侧直接包裹算子仅测到微秒级命令入队开销，必须通过 `cudaEventRecord` 起止流事件记录设备端真实硬件时间戳。实测前需锁定调频策略并丢弃预热迭代以消除即时编译、首次缺页与冷缓存抖动，再于热稳态窗口汇报中位数与四分位距。

## 稳态分位数核算与基准防消除规范

::: {.并排 left=55%}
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

单向系统中断毛刺（如 3180.0 微秒）会将算术均值拉偏至 2530.33 微秒，而中位数稳定锚定在 2401.5 微秒、四分位距仅 5.5 微秒。

微基准测试须校验累加和或调用 `benchmark::DoNotOptimize` 阻止编译器死代码消除；SPEC CPU 以几何平均值消除参考机偏移，MLPerf 则考核目标精度收敛时间与第 99 百分位尾延迟约束下的有效吞吐率。
:::

## 编译插桩扰动与硬件计数器溢出采样
<!-- 大纲 CPU 采样与微架构归因 -->

![](fig/pmu_vs_inst.svg){width=64%}

编译代码插桩在每个函数首尾植入计时钩子，对高频短小函数会产生严重的观察者效应并扭曲热点次序。依托处理器性能监控单元的周期溢出统计采样在零插桩下全速运行，配合硬件精确事件采样机制可将运行时开销压至 2% 以下并消除乱序流水线采样滑移。

## 折叠调用栈火焰图与宽平顶热点判读

![](fig/flame_graph.svg){width=64%}

火焰图纵轴自底向上表示调用栈嵌套深度，横轴按字母序折叠归并相同祖先调用前缀，矩形水平宽度严格编码采样周期占比且与执行先后顺序无关。底层宽框仅反映包含全部子孙函数的总耗时，唯有顶层无子函数遮盖的宽平顶高原（如占 50% 宽度的 `gemm_pack`）才代表自身处理器热点。

## 调用栈前缀折叠与时间顺序无关性

::: {.并排 left=55%}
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

对采样调用栈集合按原始顺序或完全逆序执行前缀聚合，输出的各层框宽与栈顶热点占比恒定一致。

在 10 条训练步采样栈中，`train_step` 包含子孙占 90% 宽度，而真正驻留栈顶消耗核心周期的自身热点是占 50% 平顶宽度的 `gemm_pack`。
:::

## 自顶向下微架构槽位守恒分解

![](fig/tmam_tree.svg){width=64%}

自顶向下微架构分析方法将宽度 $W$ 超标量核心在 $C_{\text{total}}$ 周期内的全部发射槽位一级守恒划分为提交、错误推测、前端受限与后端受限四类互斥份额。当后端受限占主导时，二级进一步按停顿周期内是否存在未决访存阻塞拆分为访存受限与核心受限，指明局部性重排或算术流水优化方向。

## 超标量四发射槽位账本定量核算

::: {.并排 left=55%}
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

四发射核心运行 1000 周期共提供 4000 个槽位，其中有效提交占 25%、错误推测占 10%、前端受限占 10%、后端受限占 55%。

结合 550 个后端停顿周期中含 420 个访存阻塞周期，二级核算锁定占总槽位 42% 的访存受限为首要瓶颈，应优先改进缓存局部性。
:::

## 深度学习跨层多泳道异步时间线
<!-- 大纲 异构时间线与核内剖析 -->

![](fig/async_timeline.svg){width=64%}

跨层时间线在统一物理时间轴上对齐主机分派、锁页异步传输、设备计算与跨卡集合通信四条并发泳道。通过跨流发射连线可直观识别细粒度算子分派过慢引发的主机发射气泡、`loss.item()` 触发的隐式同步空窗、可分页同步拷贝阻塞以及尾部未被反向计算掩盖的暴露通信关键路径。

## 发射气泡与计算通信重叠率核算

::: {.并排 left=55%}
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

实测轨迹中朴素主机入队仅耗时 70.0 微秒便返回，而异构端到端真实完成跨度高达 360.0 微秒，计算流相邻核函数间累计暴露 33.0 微秒主机发射气泡。

总长 160.0 微秒的跨卡全归约通信中有 110.0 微秒与底层反向计算并发重叠，掩盖率达 68.75%，尾部余下 50.0 微秒计入关键路径。
:::

## 核函数级吞吐停顿与并发正确性卫士

![](fig/kernel_diagnosis.svg){width=64%}

核函数硬件剖析先由算力与显存峰值吞吐占比区分宏观受限形态，再借长短记分牌与屏障停顿结合 32 字节扇区合并效率定位带宽浪费与寄存器溢出。并发调试依托 `memcheck`、`racecheck` 与 `synccheck` 捕获越界、共享内存竞争与发散屏障，并借编译期源码映射归约锁定首条产生非数值异常的核内语句。

## 核内合并访存效率与瓶颈状态判定

::: {.并排 left=55%}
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

跨步分散访存核函数虽呈现 72.0% 的高显存峰值吞吐占比与 58.0% 的长记分牌停顿，但理想 4096 字节除以实传 32768 字节扇区得出合并效率仅 12.5%。

经片上分块转置并消除 64 字节局部存储寄存器溢出后，合并效率升至 100%、算力峰值占比达 81.0%，算子平滑转入高利用率计算受限区间。
:::
