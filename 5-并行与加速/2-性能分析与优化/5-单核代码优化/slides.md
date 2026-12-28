# 单核代码优化

## 本节逻辑脉络与核心问题

<!-- 大纲 编译器优化障碍与循环性能度量 -->

![](fig/roadmap.svg){width=74%}

工作集驻留片上缓存越过平衡点后，需消除内存别名与过程调用保守假设，重塑关键路径与控制流，将单核吞吐从 $1.5$ 推向 $96\text{ GFLOP/s}$。

## 内存别名障碍解除与单核六阶 CPE 演进

![](fig/aliasing_and_cpe_ladder.svg){width=73%}

潜在指针重叠迫使每步往返读写内存并承受存储转发停顿；局部标量累加器或 `restrict` 无别名契约可将状态提升至寄存器触及延迟界。

## 循环每元素周期数线性拟合与微结构双界

```python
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
```

最小二乘回归剥离固定启动开销 $T_0$ 提取斜率 $c$；基准核双精度乘加标量延迟界为 $4.00$，标量与八路向量吞吐率界分别为 $0.50$ 与 $0.0625$。

## 多路累加器拆解关键路径与寄存器溢出边界

<!-- 大纲 循环展开与指令级并行 -->

![](fig/unroll_dependency_and_spill.svg){width=73%}

浮点加法不满足结合律使单累加展开困于延迟界；依利特尔定律需 $k_{\min} = L_{\text{op}} \times R_{\text{issue}} = 8$ 路并发链达满吞吐，超架构寄存器上限则溢出退化。

## 超标量关键路径、利特尔拐点与溢出模拟

```python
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
```

八路向量配八个独立累加器（每轮吞吐 $64$ 个双精度数）达到 `CPE = 0.0625`（$96\text{ GFLOP/s}$）；越过 $12$ 个可用寄存器后栈帧读写令吞吐回落。

## 随机分支冲刷惩罚与无分支掩码谓词化

<!-- 大纲 分支、汇编与自动调优 -->

![](fig/branch_vs_predication.svg){width=72%}

随机输入条件跳转预测准确率跌向五成并阻断向量化；条件传送 `cmov` 与八路向量掩码混合转为数据依赖，但须满足白算门槛与零异常前提。

## 无分支条件传送与向量谓词化盈亏核算

```python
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
```

随机轻量分支下八路掩码谓词化将 `CPE` 从 $10.00$ 压至 $0.4375$；若慢分支含昂贵超越函数且罕见触发，保留条件跳转远优于无分支全算。

## 反汇编内层循环核验与经验式自动调优闭环

![](fig/asm_and_autotuning_loop.svg){width=72%}

阅读内层循环反汇编重点核查打包向量后缀、多路独立目的寄存器环与零栈帧溢出访存；ATLAS 与 FFTW 以参数化生成加实测闭环跨代寻优。

## 跨代际微结构参数化核函数网格自动寻优

```python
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
```

自动调优器在 $16$ 寄存器四拍核心上锁定 $(W=4, k=8)$ 避开溢出，在 $32$ 寄存器五拍深流水核心上自动上调至 $(W=8, k=10)$ 跑满 $96\text{ GFLOP/s}$。
