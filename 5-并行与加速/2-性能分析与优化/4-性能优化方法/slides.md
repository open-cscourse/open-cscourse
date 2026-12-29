# 性能优化方法

## 受控性能优化五步闭环与瓶颈迁移
<!-- 大纲 受控实验闭环与止损边界 -->

![](fig/opt_cycle.svg){width=64%}

克努特警句由阿姆达尔定律 $S = 1 / ((1 - f) + f / k)$ 严格界定，在占绝大多数的非关键路径上避免过早局部微调，对实测核心热点则须全力定量改造。

五步闭环依基准建账、稳态剖析、物理下界推算、单变量实验与回归守护推进，每消解一处瓶颈须重新剖析定位接力浮现的新瓶颈。

## 四层优化收益量级与工程推进次序

![](fig/opt_hierarchy.svg){width=64%}

解释器消解与算法复杂度降阶的硬件耦合度低且蕴含十倍至千倍提速空间，应作为系统性能改造的首要切入层级。

唯有在数据结构紧凑化与缓存分块大幅压缩片外访存流量之后，多核并行扩展与微架构向量调优才能真正触及整机算力平顶。

## 闭环收益核算与数值等价门禁

::: {.并排 left=55%}
```python
def evaluate_opt_step(segment_ms, hotspot, local_k, slo_ms, max_err=0.0, tol=1e-10):
    """按五步闭环核算局部提速后的阿姆达尔全局加速比、等价门禁、新瓶颈与达标状态。"""
    old_total = sum(segment_ms.values())
    f_hot = segment_ms[hotspot] / old_total
    global_speedup = 1.0 / ((1.0 - f_hot) + f_hot / local_k)
    updated = dict(segment_ms)
    updated[hotspot] = segment_ms[hotspot] / local_k
    new_total = sum(updated.values())
    next_bottleneck = max(updated, key=lambda name: updated[name])
    is_valid = max_err <= tol
    return {"f_hot": round(f_hot, 4), "speedup": round(global_speedup, 4),
            "new_total_ms": round(new_total, 3), "next_bottleneck": next_bottleneck,
            "valid": is_valid, "meets_slo": is_valid and (new_total <= slo_ms)}
```

每次单变量改造必须先通过黄金参考输出的误差容限门禁 `max_err <= tol`，违背等价性的方案有效吞吐一律归零。

距离核函数从 65 ms 提速 5 倍至 13 ms 后全局加速 2.08 倍，主导瓶颈随即接力转移至占新总耗时 52.1% 的后处理过滤。
:::

## 边际收益饱和与工程止损三重判据

![](fig/stop_boundary.svg){width=64%}

逼近屋顶线物理上限时吞吐增益趋平，继续激进微调极易诱发工作集膨胀、尾延迟抖动与内联汇编可读性退化。

当稳态耗时满足业务 SLO 并留有两至三成裕度、达硬件上限七成五以上或热点全局占比极低时，应立即止损并固化回归门禁。

## 减少总工作量与快慢路径分离
<!-- 大纲 跨层通用的四大优化手法 -->

![](fig/work_and_fastpath.svg){width=64%}

前置低开销高淘汰率谓词短路剪枝、代数恒等化简与写时复制惰性求值，可在保持语义不变的前提下直接削减总运算次数。

快慢路径分离将不足 1% 的锁冲突与非整除尾块剥离至慢路径，使 99% 常规请求在无分支定长快路径上全速执行向量指令。

## 分层缓存异步预取与批处理分摊

![](fig/cache_and_batch.svg){width=64%}

记忆化查表与扁平紧凑数组将活跃工作集收拢于片上缓存，配合分块流水异步预取可有效掩盖约 80 ns 的片外主存延迟。

聚批处理将单次固定启动开销 $T_0$ 均摊为 $T_0 / B$，跨越半峰值批量 $B_{1/2}$ 并扩至 $9 B_{1/2}$ 以上即可收获九成渐近峰值吞吐。

## 批处理分摊定律与半峰值临界批量

::: {.并排 left=55%}
```python
def amortized_batch_metrics(batch_size, t0_us, item_us):
    """核算批处理分摊固定启动开销后的单项均摊耗时、临界半峰值批量与峰值吞吐占比。"""
    b_half = t0_us / item_us
    total_us = t0_us + batch_size * item_us
    per_item_us = total_us / batch_size
    peak_ratio = batch_size / (batch_size + b_half)
    return {"b_half": round(b_half, 2), "total_us": round(total_us, 2),
            "per_item_us": round(per_item_us, 4), "peak_ratio": round(peak_ratio, 4)}
```

启动延迟 16.0 us、单项计算 0.5 us 的算子半峰值批量为 $B_{1/2} = 32$，逐笔调用时单项耗时 16.5 us，仅达峰值的 3.03%。

聚批至 288 项可将均摊耗时压至 0.5556 us（提速近三十倍），在线服务须配合有界超时窗防止凑批等待拉高 p99 尾延迟。
:::

## 代数恒等展开与范数预计算改造
<!-- 大纲 成对距离矩阵四阶提速实战 -->

::: {.并排 left=55%}
```python
def sqdist_v2_algebraic(mat_x, mat_y):
    """二阶 V2 预计算行平方范数并借代数恒等变换规约为流式内积，消除临时二维大数组。"""
    m, k, n = len(mat_x), len(mat_x[0]), len(mat_y)
    u_norm = [sum(v * v for v in row) for row in mat_x]
    v_norm = [sum(v * v for v in row) for row in mat_y]
    dist = [[0.0] * n for _ in range(m)]
    for i in range(m):
        xi, ui, row_out = mat_x[i], u_norm[i], dist[i]
        for j in range(n):
            yj = mat_y[j]
            dot_ij = 0.0
            for d in range(k):
                dot_ij += xi[d] * yj[d]
            val = ui + v_norm[j] - 2.0 * dot_ij
            row_out[j] = val if val > 0.0 else 0.0
    return dist
```

基线 V0 纯循环受困于字节码分发与装箱对象（1,600,000 ms）；一阶 V1 逐行批处理提速 120 倍，但物化 320 GB 临时数组占满单核带宽。

二阶 V2 预存 16 KB 行平方范数并展开为流式内积，削减三分之一运算量且消除临时数组，写回前截断灾难性相消负向舍入噪声。
:::

## 双对数屋顶线上的四阶跃迁轨迹

![](fig/case_roofline_trajectory.svg){width=64%}

V1 与 V2 计算强度仅 0.075 与 0.25 FLOP/B，沿单核 25 GB/s 带宽斜屋顶爬升，此刻盲目上 16 核也会被整机带宽封顶在 25 GFLOP/s。

V3 借助二级缓存分块将主存流量压缩 87 倍，水平向右越过 15.0 FLOP/B 平衡点，V4 再凭八累加器微核与十六核并行垂直冲顶。

## 四阶工作量与屋顶线上界定量核算

::: {.并排 left=55%}
```python
def account_sqdist_roofline(m, n, k, tile_b, elem_bytes=8):
    """核算成对距离矩阵在 V1 至 V4 各阶段的工作量、主存流量、计算强度与理论硬件上界。"""
    w_v1, q_v1 = 3.0 * m * n * k, float(m * 5 * n * k * elem_bytes)
    w_alg = 2.0 * m * n * k + 2.0 * (m + n) * k + 3.0 * m * n
    q_v2 = float((m * n * k + (m + n) * k + m * k + m * n) * elem_bytes)
    tiles, k_steps = (m // tile_b) * (n // tile_b), k // tile_b
    q_v3 = float((m + n) * k * elem_bytes + tiles * (2 * k_steps + 1) * tile_b * tile_b * elem_bytes)
    i1, i2, i3 = w_v1 / q_v1, w_alg / q_v2, w_alg / q_v3
    def pack(w, q, ii, ceil):
        return {"w_gflop": round(w / 1e9, 4), "q_gb": round(q / 1e9, 4),
                "intensity": round(ii, 3), "ceil_gflops": round(ceil, 3)}
    return {"V1": pack(w_v1, q_v1, i1, min(12.0, i1 * 25.0)),
            "V2": pack(w_alg, q_v2, i2, min(12.0, i2 * 25.0)),
            "V3": pack(w_alg, q_v3, i3, min(12.0, i3 * 25.0)),
            "V4": pack(w_alg, q_v3, i3, min(1500.0, i3 * 100.0))}
```

取 $b = 200$ 二维分块后，三块活跃子矩阵共占 960 KB 稳驻单核 1 MiB 二级缓存，主存流量由 64.13 GB 骤降至 0.736 GB。

计算强度升至 21.8 FLOP/B 后，单核先撞上单累加器四拍依赖链的 12 GFLOP/s 上限，破除依赖并扩展十六核方解锁 1,500 GFLOP/s 平顶。
:::

## 五阶段耗时瀑布跌落与止损收官

![](fig/case_waterfall.svg){width=64%}

历经四次单变量受控演进与瓶颈接力迁移，稳态耗时由 1,600,000 ms 阶梯跌落至 14.5 ms，累计提速 110,345 倍并稳定跨过 20 ms 红线。

V4 已达整机峰值算力的 73.7% 且在端到端请求中占比缩至 14.6%，满足三重止损判据，固化持续集成回归门禁后即可收官。
