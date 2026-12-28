# 矩阵乘优化

## 本节逻辑脉络与核心问题

<!-- 大纲 复杂度与多级分块原理 -->

![](fig/roadmap.svg){width=74%}

朴素矩阵乘每次乘加重复访问片外显存，现代张量核心高算力屋顶迫使核函数联合多级外积分块、集群级异步多播流水与严密的满空屏障同步协议。

## 算术强度瓶颈与共享内存加寄存器双层分块

<!-- 大纲 共享内存与寄存器协同 -->

![](fig/hierarchical_tiling.svg){width=72%}

单靠私有寄存器容量不足以提供足够高的算术强度，单靠共享内存又受限于片上端口带宽；双层嵌套分块将片外显存读取缩减 $B$ 倍并将共享内存读取再缩减 $T$ 倍。

## 不等长分组矩阵乘的统一虚拟分块网格

```python
def grouped_gemm_unified_grid(problems, BM, BN):
    """将多组尺寸不等的矩阵乘展平为单次启动的统一虚拟分块网格并完成计算。"""
    tile_table, outputs = [], []
    for g_idx, (a_g, b_g, m_g, n_g, k_g) in enumerate(problems):
        outputs.append([0.0] * (m_g * n_g))
        for pm in range(math.ceil(m_g / BM)):
            for pn in range(math.ceil(n_g / BN)):
                tile_table.append((g_idx, pm, pn))
    for g_idx, pm, pn in tile_table:
        a_g, b_g, m_g, n_g, k_g = problems[g_idx]
        for r in range(pm * BM, min((pm + 1) * BM, m_g)):
            for c in range(pn * BN, min((pn + 1) * BN, n_g)):
                outputs[g_idx][r * n_g + c] = sum(a_g[r * k_g + k] * b_g[k * n_g + c] for k in range(k_g))
    return outputs, len(tile_table)
```

面向混合专家等词元行数 $M_g$ 动态悬殊的负载，分组矩阵乘将所有子问题的输出分块展平进单次持久化网格，消除多轮启动气泡与零填充浪费。

## 二级缓存分组派发与瘦长矩阵归约维切分

![](fig/l2_and_splitk.svg){width=72%}

按 `group_m` 将并发波次重排为近似正方形块组可成倍减少重复拉取的输入带数；外维较小时则沿归约维实施 Split-K 切分或 Stream-K 流式均摊以填满核心。

## 二级缓存分组坐标重排与流式工作单元均摊

<!-- 大纲 瘦长切分与集群异步流水 -->

::: {.并排 left=48%}
```python
def l2_grouped_tile_schedule(grid_m, grid_n, group_m):
    """将一维线程块编号重排为按 group_m 行分组的二维输出分块坐标序列。"""
    coords = []
    num_pid_in_group = group_m * grid_n
    for pid in range(grid_m * grid_n):
        group_id = pid // num_pid_in_group
        first_pid_m = group_id * group_m
        group_size_m = min(grid_m - first_pid_m, group_m)
        in_group = pid % num_pid_in_group
        pid_m = first_pid_m + (in_group % group_size_m)
        pid_n = in_group // group_size_m
        coords.append((pid_m, pid_n))
    return coords
```

```python
def stream_k_partition(grid_m, grid_n, k_tiles, num_sms):
    """将全局所有乘加迭代步均匀摊派给常驻处理器，并统计跨处理器共享的边界输出块数。"""
    total_iters = grid_m * grid_n * k_tiles
    base = total_iters // num_sms
    rem = total_iters % num_sms
    assignments = []
    cursor = 0
    tile_owners = {}
    for sm in range(num_sms):
        span = base + (1 if sm < rem else 0)
        start, end = cursor, cursor + span
        assignments.append((start, end))
        for it in range(start, end):
            out_tile = it // k_tiles
            tile_owners.setdefault(out_tile, set()).add(sm)
        cursor = end
    shared_tiles = sum(1 for owners in tile_owners.values() if len(owners) > 1)
    return assignments, shared_tiles
```
:::

分组调度将 $16$ 块并发波次读取的输入带从 $17$ 条降至 $8$ 条；Stream-K 将乘加步均摊给常驻核心且跨核归约块数不超过 $N_{\text{SM}} - 1$。

## 集群级异步多播与线程束角色分化流水

![](fig/async_cluster_gemm.svg){width=75%}

TMA 绕过寄存器异步搬运并在线程块簇内多播减半二级缓存流量；生产者线程束让出多余寄存器给双消费者线程束组，乒乓交替隐藏尾声写回延迟。

## 环形多缓冲满空双屏障与奇偶相位翻转协议

<!-- 大纲 异步屏障同步与数值验证 -->

![](fig/ring_barrier_phase.svg){width=75%}

满屏障按字节计数防未写先读，空屏障按消费者报到防未读先覆写，奇偶相位位每回绕一圈异或翻转免除清零竞态，配合命名屏障与代理栅栏保障可见性。

## 环形队列同步协议的有限状态机不变量校验

::: {.并排 left=50%}
```python
def step_ring_slot(st, op, phase):
    """校验单个环形槽位在一次满空屏障等待或到达事件下的状态与奇偶相位转移。"""
    if op == "wait_empty" and st["mode"] == "EMPTY" and st["empty_p"] != phase:
        st["p_ready"] = True
    elif op == "produce_arrive_full" and st["mode"] == "EMPTY" and st["p_ready"]:
        st.update(mode="FULL", full_p=st["full_p"] ^ 1, p_ready=False)
    elif op == "wait_full" and st["mode"] == "FULL" and st["full_p"] != phase:
        st["c_ready"] = True
    elif op == "consume_arrive_empty" and st["mode"] == "FULL" and st["c_ready"]:
        st.update(mode="EMPTY", empty_p=st["empty_p"] ^ 1, c_ready=False)
    else:
        return False
    return True
```

```python
def verify_ring_trace(num_stages, events):
    """用有限状态机校验环形多缓冲满空双屏障与奇偶相位翻转事件序列的并发安全性。"""
    slots = [{"mode": "EMPTY", "full_p": 0, "empty_p": 1, "p_ready": False, "c_ready": False}
             for _ in range(num_stages)]
    in_flight = 0
    for idx, (op, s, phase) in enumerate(events):
        if not step_ring_slot(slots[s], op, phase):
            return {"ok": False, "step": idx, "error": op + "_violation"}
        in_flight += (1 if op == "produce_arrive_full" else -1 if op == "consume_arrive_empty" else 0)
        if not (0 <= in_flight <= num_stages):
            return {"ok": False, "step": idx, "error": "bounded_lag_violation"}
    return {"ok": True, "in_flight": in_flight, "error": "none"}
```
:::

状态机逐拍核验互斥读写、有界在途槽位数与跨圈奇偶相位匹配三条不变量，自动捕获漏等屏障竞态与漏翻相位死锁。

## 混合精度大归约维累加的双精度参考核验

```python
def verify_gemm_numerical(c_cand, a_vals, b_vals, M, N, K, unit_roundoff, abs_floor=1e-5):
    """以双精度浮点参考积为基准，结合归约维长度 K 校验混合精度矩阵乘的数值误差上界。"""
    c_ref = [sum(float(a_vals[i * K + k]) * float(b_vals[k * N + j]) for k in range(K))
             for i in range(M) for j in range(N)]
    rel_bound = 4.0 * math.sqrt(K) * unit_roundoff
    diff_sq, ref_sq = 0.0, 0.0
    for cand_v, ref_v in zip(c_cand, c_ref):
        if math.isnan(cand_v) or math.isinf(cand_v):
            return {"ok": False, "reason": "nan_or_inf", "rel_frob": float("inf")}
        err = abs(cand_v - ref_v)
        if err > abs_floor + rel_bound * abs(ref_v):
            return {"ok": False, "reason": "elem_exceeded", "rel_frob": float("inf")}
        diff_sq, ref_sq = diff_sq + err * err, ref_sq + ref_v * ref_v
    rel_frob = math.sqrt(diff_sq) / max(math.sqrt(ref_sq), 1e-12)
    return {"ok": rel_frob <= rel_bound, "reason": "ok", "rel_frob": rel_frob}
```

将量化输入上转为双精度计算参考积，在零均值与非整除边角形状上联合校验无 `NaN/Inf`、逐元素混合容差及 $\mathcal{O}(\sqrt{K} u)$ 相对范数误差。
