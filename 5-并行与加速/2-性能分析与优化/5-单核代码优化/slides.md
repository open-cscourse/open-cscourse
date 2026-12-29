# 单核代码优化

## 指针别名与跨单元调用的保守优化阻断

<!-- 大纲 保守语义阻断与双界标尺 -->

![](fig/aliasing_side_effects.svg){width=64%}

潜在指针重叠与跨编译单元黑盒函数调用迫使编译器放弃寄存器提升，每轮往返读写内存并承受约 6 拍的存储到加载转发停顿。引入局部标量累加器、C99 `restrict` 无别名契约与入口边界提纯后，累加状态得以常驻 `%xmm0` 寄存器。

## 单核归约六阶每元素周期数跌落阶梯

![](fig/cpe_optimization_ladder.svg){width=64%}

解除过程调用与指针别名仅将每元素周期数降至标量延迟界 4.00（1.50 GFLOP/s）。依次叠加八路独立标量累加器与八车道宽向量打包乘加后，吞吐率跨越两个数量级直达 96.0 GFLOP/s 单核物理屋顶。

## 最小二乘提取每元素周期数与微结构双界

::: {.并排 left=55%}
```python
    nm = sum(lengths) / len(lengths)
    tm = sum(cycles) / len(cycles)
    num = sum((n - nm) * (t - tm)
              for n, t in zip(lengths, cycles))
    cpe = num / sum((n - nm) ** 2 for n in lengths)
    vw = issue_rate * simd_lanes
    return {
        "t0_cycles": tm - cpe * nm, "cpe": cpe,
        "gflops": (2.0 / cpe) * freq_ghz,
        "scalar_latency_cpe": float(op_latency),
        "scalar_throughput_cpe": 1.0 / issue_rate,
        "vector_throughput_cpe": 1.0 / vw,
    }
```

- 依线性方程 $T(n) = T_0 + c \cdot n$ 做最小二乘回归
- 剥离固定启动开销 $T_0$，稳态斜率 $c$ 即每元素周期数 CPE
- 双精度乘加标量延迟界为 $L_{\text{op}} = 4.00$ 拍
- 双发射标量吞吐率界为 $1 / R_{\text{issue}} = 0.50$ 拍
- 八路向量吞吐率界降至 $1 / (R_{\text{issue}} W_{\text{SIMD}}) = 0.0625$ 拍
:::

单次短向量计时易混入固定开销 $T_0 / n$，在缓存容量内取多组长度拟合斜率才能精确对标硬件延迟界与吞吐率界。

## 多路独立累加器重结合拆解串行关键路径

<!-- 大纲 多路累加并行与宽向量归约 -->

![](fig/critical_path_reassociation.svg){width=64%}

IEEE 754 浮点数加法存在舍入截断而不满足结合律，编译器在 `-O3` 下不敢擅自重排单累加器写后读串行链。手工改写为多路独立累加器或显式括号重新结合后，单条长链拆解为并发短链，关键路径按累加路数成比例缩短。

## 利特尔饱和临界点与架构寄存器溢出回落

![](fig/register_spill_curve.svg){width=64%}

依利特尔定律，填满延迟 4 拍、双发射流水线至少需要 $k_{\min} = 4 \times 2 = 8$ 路独立累加器。一旦并行路数越过架构可用寄存器配额 12 个，超额变量溢出至 `%rsp` 栈帧引发额外访存，实测算力从 96.0 GFLOP/s 反转跌落至 64.0 GFLOP/s。

## 超标量关键路径与栈帧溢出周期模拟

::: {.并排 left=55%}
```python
    spilled = max(0, accumulators - avail_acc_regs)
    chain = unroll_ops / accumulators
    sp_lat = (spilled / accumulators) * chain
    crit = (chain * op_latency
            + sp_lat * spill_penalty * 2.0)
    fma_c = (unroll_ops / issue_rate
             + spilled * chain * 0.5)
    uops = (2.0 * unroll_ops + 4.0
            + 2.0 * spilled * chain)
    elems = unroll_ops * simd_lanes
    cpe = max(crit, fma_c, uops / retire_width) / elems
```

| 配置 | 向量 CPE | 算力 | 溢出数 |
| --- | --- | --- | --- |
| 1x1 | 0.5000 | 12.0 G/s | 0 |
| 4x4 | 0.1250 | 48.0 G/s | 0 |
| 8x8 | 0.0625 | 96.0 G/s | 0 |
| 16x16 | 0.0781 | 76.8 G/s | 4 |
| 24x24 | 0.0938 | 64.0 G/s | 12 |
:::

稳态周期同时受关键路径延迟、算术发射端口与五宽微操作引退前端三者最大值制约，栈溢出会同时恶化这三项瓶颈。

## 缓存行对齐宽向量打包乘加与尾部收尾

![](fig/simd_lane_tail.svg){width=64%}

主循环按 64 B 缓存行对齐执行八车道 `vfmadd231pd` 打包乘加并维护 `vacc0` 至 `vacc7` 八路向量累加器，避免跨缓存行拆分加载。高延迟跨车道水平归约必须移出主循环，在尾声经二分树折叠后与尾部标量余数合并。

## 随机数据分支冲刷与无分支掩码谓词化

<!-- 大纲 无分支谓词化与经验式自动调优 -->

![](fig/branch_vs_predication.svg){width=64%}

随机输入下的中位数阈值分支使硬件预测准确率退化至 50%，单次误判清空重排序缓冲区空耗约 16 拍并阻断自动向量化。标量条件传送 `cmovg` 与八路向量掩码混合 `vblendvpd` 将控制流转为连续数据流，将 CPE 从 10.00 压至 0.4375。

## 条件传送与向量谓词化的定量盈亏边界

::: {.并排 left=55%}
```python
    pf = 1.0 - prob_slow
    work = pf * fast_cycles + prob_slow * slow_cycles
    br_cpe = (work + 0.5
              + mispredict_rate * penalty_cycles)
    cmov_cpe = (fast_cycles + slow_cycles
                + select_overhead)
    waste = prob_slow * fast_cycles + pf * slow_cycles
    p_star = ((waste + select_overhead - 0.5)
              / penalty_cycles)
    best = "cmov" if cmov_cpe < br_cpe else "branch"
```

- 标量无分支胜出的临界预测错误率为 $p_{\text{mis}}^* = 9.375\%$
- 随机轻量分支（$p_{\text{mis}} = 50\%$）采用八路谓词化可提速 22.9 倍
- 有序规律输入（$p_{\text{mis}} = 0.5\%$）保留原生跳转 2.08 拍优于标量 `cmov` 3.50 拍
- 含 25 拍慢路且仅 5% 触发时无分支陪跑退化至 26.50 拍，且两路严禁空指针或除零异常
:::

无分支编程仅在未选中路径白算代价低于期望冲刷惩罚且两路表达式绝对异常安全时才可采用。

## 反汇编内层循环三要素审计与自动调优闭环

![](fig/asm_and_autotuning.svg){width=64%}

审计最内层循环 `.L3` 重点核对 `pd`/`ps` 打包向量后缀、`%ymm0` 至 `%ymm7` 独立目的寄存器环以及循环体内零 `(%rsp)` 栈帧溢出读写。ATLAS 与 FFTW 通过参数化代码生成与目标芯片实测计时闭环实现跨代微结构自适应。

## 跨代际微结构参数化微核网格自动寻优

::: {.并排 left=55%}
```python
    for w in (w for w in simd_options if w <= max_w):
        for u in unroll_candidates:
            ks = (k for k in acc_candidates
                  if k <= u and u % k == 0)
            for k in ks:
                res = simulate_unroll_ilp_cpe(
                    u, k, w, op_latency=lat,
                    issue_rate=rate,
                    avail_acc_regs=regs,
                )
                if res["cpe"] < float(best["cpe"]):
                    best = {
                        "simd_lanes": w,
                        "unroll_ops": u,
                        "accumulators": k,
                        **res,
                    }
```

- 一代 16 寄存器四拍核心自动淘汰 $k \ge 12$ 溢出变体，锁定 $W=4, k=8$ 跑满 48.0 GFLOP/s
- 二代 32 寄存器五拍深流水核心自动上调并行路数，选定 $W=8, k=10$ 跑满 96.0 GFLOP/s
:::

计算定义与硬件调度参数解耦并辅以目标硬件实测搜索，直接奠定了现代深度学习张量编译器自动调优器的工程范式。
