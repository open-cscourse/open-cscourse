# 性能优化方法

## 本节逻辑脉络与核心问题

<!-- 大纲 科学性能优化方法论 -->

![](fig/roadmap.svg){width=74%}

性能定律与剖析工具解决瓶颈诊断问题，本节进一步建立五步受控改造闭环、跨层通用的四大优化原则以及距离矩阵逾十一万倍提速实战。

## 科学性能优化五步闭环与停止准则

![](fig/opt_cycle.svg){width=74%}

在非关键路径上避免过早微调，对实测热点按目标基线、稳态剖析、定律上界假设、单变量改造与瓶颈迁移复测推进，达标或触顶即停。

## 五步闭环收益核算与输出等价门禁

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

每次受控变更须先通过数值误差容限门禁，再依据阿姆达尔定律核算全局加速比并识别接力浮现的下一主导瓶颈。

## 跨层通用的四大性能优化原则

<!-- 大纲 跨层通用的四大优化原则 -->

![](fig/four_principles.svg){width=72%}

按改造的资源维度划分为减少总工作量、降低单步操作代价、用空间与预计算换时间以及批处理分摊固定启动开销四个正交方向。

## 批处理开销分摊与半峰值临界批量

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

固定启动开销 $T_0$ 被批量 $B$ 均摊为 $T_0 / B$，在临界批量 $B_{1/2} = T_0 / t_{\text{item}}$ 处达五成峰值，达 $9 B_{1/2}$ 方获九成渐近吞吐。

## 朴素三重循环与代数恒等展开对比

<!-- 大纲 成对距离矩阵阶梯优化案例 -->

::: {.并排 left=48%}
```python
def sqdist_v0_naive(mat_x, mat_y):
    """基线 V0 朴素三重循环与通用浮点幂运算求解成对平方欧氏距离矩阵。"""
    m, k, n = len(mat_x), len(mat_x[0]), len(mat_y)
    dist = [[0.0] * n for _ in range(m)]
    for i in range(m):
        for j in range(n):
            acc = 0.0
            for d in range(k):
                acc += pow(mat_x[i][d] - mat_y[j][d], 2.0)
            dist[i][j] = acc
    return dist
```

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
:::

数组批处理先消解字节码开销获百倍加速，预存范数与代数展开再削减三分之一运算量并彻底消除 `320 GB` 临时大数组流量。

## 双对数屋顶线上的四阶跃迁轨迹

![](fig/case_roofline_trajectory.svg){width=74%}

二级缓存分块将主存流量压缩 `87` 倍以向右越过 `15 FLOP/B` 平衡点，八累加器微核与十六核并行再垂直向上逼近 `1500 GFLOP/s` 整机平顶。

## 四阶工作量、主存流量与屋顶线上界核算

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

分块后计算强度由 `0.25` 跃升至 `21.8 FLOP/B`，单核先触及 `12 GFLOP/s` 依赖链上限，破除依赖并扩展多核方解锁整机峰值。

## 五阶段耗时瀑布、瓶颈迁移与优化收官

![](fig/case_waterfall.svg){width=74%}

历经四次瓶颈迁移耗时由 `1,600,000 ms` 降至 `14.5 ms`（提速逾十一万倍），达整机峰值 `73.7%` 且优于 `20 ms` 目标后合理停止优化。
