# 局部性与通信优化

## 本节逻辑脉络与核心问题

<!-- 大纲 缓存友好的代码 -->

![](fig/roadmap.svg){width=73%}

围绕垂直存储层次数据搬运与水平多核跨节点通信争用两条主线，依次建立循环级局部性变换、数据结构与理想缓存渐近下界，以及伪共享消除与避免通信的并行算法。

## 跨步带宽坍塌与三大循环级局部性变换

![](fig/gemm_loop_tiling.svg){width=72%}

循环交换把 `i-j-k` 跨行跳跃改为 `i-k-j` 步长 $1$ 连续扫描；循环融合省去中间数组主存往返；满足 $3 b^2 \times 8 \le M$ 的缓存分块将算子推过平衡点。

## 跨步访问空间利用率与有效带宽核算

```python
def stride_bandwidth_efficiency(
    stride_elems: int, elem_bytes: int = 8, line_bytes: int = 64, peak_bw_gbps: float = 100.0,
) -> dict[str, float]:
    """核算跨步访问下每条缓存行的有效载荷利用率与可持续有效带宽。"""
    elems_per_line = line_bytes // elem_bytes
    utilization = 1.0 / float(min(stride_elems, elems_per_line))
    return {"elems_per_line": float(elems_per_line),
            "useful_bytes_per_line": line_bytes * utilization,
            "utilization": utilization, "effective_bw_gbps": peak_bw_gbps * utilization}
```

每条 `64 B` 缓存行容纳 $8$ 个双精度元素，步长 $k$ 访问的有效带宽按 $1 / \min(k, 8)$ 坍塌至最低 `12.5 GB/s`，大步长跨页还会使硬件流式预取失效。

## 内存数据结构布局与莫顿 Z 阶空间填充曲线

<!-- 大纲 数据布局与缓存复杂度 -->

![](fig/data_layout_aos_soa.svg){width=72%}

结构体数组 AoS 在单字段扫描时冷字段陪跑浪费带宽；数组结构体 SoA 与按 SIMD 宽度分块的 AoSoA 实现满载连续向量读取；莫顿 Z 曲线保持二维象限连续。

## AoS 与 SoA 流量对比及莫顿位交织映射

::: {.并排 left=58%}
```python
def aos_vs_soa_traffic(
    num_records: int, field_bytes: list[int], active_fields: list[int], line_bytes: int = 64,
) -> dict[str, float]:
    """对比结构体数组 AoS 与数组结构体 SoA 在扫描部分热字段时的主存缓存行传输量。"""
    max_align = max(field_bytes)
    struct_stride = ((sum(field_bytes) + max_align - 1) // max_align) * max_align
    useful_total = float(num_records * sum(field_bytes[idx] for idx in active_fields))
    aos_bytes = float(math.ceil((num_records * struct_stride) / line_bytes) * line_bytes)
    soa_lines = sum(math.ceil((num_records * field_bytes[idx]) / line_bytes) for idx in active_fields)
    soa_bytes = float(soa_lines * line_bytes)
    return {"struct_stride": float(struct_stride), "useful_bytes": useful_total,
            "aos_bytes": aos_bytes, "soa_bytes": soa_bytes,
            "aos_utilization": useful_total / aos_bytes,
            "soa_utilization": useful_total / soa_bytes, "traffic_reduction": aos_bytes / soa_bytes}
```

```python
def morton2d_encode(x: int, y: int, bits: int = 16) -> int:
    """通过位交织将二维网格坐标 (x, y) 映射为一维莫顿 Z 阶曲线线性索引。"""
    z = 0
    for bit in range(bits):
        z |= ((x >> bit) & 1) << (2 * bit)
        z |= ((y >> bit) & 1) << (2 * bit + 1)
    return z
```
:::

扫描八字段 `64 B` 结构体中单热字段时 SoA 缩减八倍流量；奇偶位交织令任意 $2^m \times 2^m$ 二维网格子块映射为连续线性地址。

## 理想缓存模型、红蓝卵石下界与缓存无关分治

![](fig/ideal_cache_oblivious.svg){width=65%}

红蓝卵石博弈证明经典矩阵乘访存下界为 $\Omega(N^3 / (B \sqrt{M}))$；不含硬件容量参数的递归二分分治在 L1、L2、L3 各层级同时达到该渐近最优阶。

## 无硬件容量参数的递归二分缓存无关矩阵乘

```python
def gemm_oblivious_rec(
    a: list[float], b: list[float], c: list[float], n: int,
    box: tuple[tuple[int, int], tuple[int, int], tuple[int, int]],
    cache: IdealLRUCache, base_thr: int = 4,
) -> None:
    """不编码任何硬件缓存容量参数的递归二分缓存无关矩阵乘核函数。"""
    (i0, i1), (j0, j1), (k0, k1) = box
    spans = (i1 - i0, j1 - j0, k1 - k0)
    if max(spans) <= base_thr:
        _gemm_leaf(a, b, c, n, i0, i1, j0, j1, k0, k1, cache)
        return
    axis = spans.index(max(spans))
    lo, hi = box[axis]
    for sub in ((lo, (lo + hi) // 2), ((lo + hi) // 2, hi)):
        gemm_oblivious_rec(a, b, c, n, box[:axis] + (sub,) + box[axis + 1:], cache, base_thr)
```

每步沿最长维度折半递归，子问题自然跨过 $3 n_0^2 \le M_k$ 时自动常驻缓存；模拟缓存容量扩大四倍时缺失数自动减半。

## 多核伪共享隔离与避免通信的并行矩阵划分

<!-- 大纲 并行程序的通信与争用 -->

![](fig/false_sharing_ca_parallel.svg){width=65%}

`alignas(64)` 对齐、线程私有累加器与分片锁消除 MESI 伪共享乒乓和串行争用；二维与 2.5D 划分降低表面积比并配合双缓冲隐藏通信耗时。

## MESI 伪共享模拟与多维并行通信开销核算

::: {.并排 left=48%}
```python
def simulate_mesi_false_sharing(
    num_threads: int, updates_per_thread: int, stride_bytes: int,
    line_bytes: int = 64, use_local_acc: bool = False,
) -> dict[str, int]:
    """模拟多核 MESI 协议下各线程更新各自独立计数器时的缓存行无效化与总线传输次数。"""
    states: list[dict[int, str]] = [{} for _ in range(num_threads)]
    invalidations, bus_transfers = 0, 0
    for _ in range(1 if use_local_acc else updates_per_thread):
        for tid in range(num_threads):
            line = (tid * stride_bytes) // line_bytes
            if states[tid].get(line, "I") != "M":
                bus_transfers += 1
                for ot in range(num_threads):
                    if ot != tid and states[ot].pop(line, "I") != "I":
                        invalidations += 1
                states[tid][line] = "M"
    return {"invalidations": invalidations, "bus_transfers": bus_transfers,
            "coherence_bytes": bus_transfers * line_bytes}
```

```python
def parallel_gemm_comm_cost(
    n: int, p: int, c_copies: int = 1, elem_bytes: int = 8,
    peak_per_proc_gflops: float = 96.0, alpha_us: float = 2.0, bw_gbps: float = 25.0,
) -> dict[str, dict[str, float]]:
    """对比 1D、2D 与 2.5D 并行矩阵乘每处理器通信字节量、消息轮数及双缓冲重叠耗时。"""
    t_comp_ms = (2.0 * (n ** 3) / p) / (peak_per_proc_gflops * 1e6)
    g2, g25 = math.sqrt(p), math.sqrt(p / c_copies)
    red_m = float(math.ceil(math.log2(c_copies))) if c_copies > 1 else 0.0
    specs = (("1d", float(p - 1), (p - 1.0) / p),
             ("2d", 2.0 * (g2 - 1.0), 2.0 * (g2 - 1.0) / p),
             ("2.5d", 2.0 * (g25 - 1.0) + red_m, (2.0 * (g25 - 1.0) + c_copies - 1.0) / p))
    out: dict[str, dict[str, float]] = {}
    for tag, msgs, frac in specs:
        b_vol = float(elem_bytes * (n ** 2) * frac)
        t_comm_ms = (msgs * (alpha_us * 1e-6) + b_vol / (bw_gbps * 1e9)) * 1e3
        out[tag] = {"messages": msgs, "comm_bytes": b_vol, "t_comp_ms": t_comp_ms,
                    "t_comm_ms": t_comm_ms, "t_blocking_ms": t_comp_ms + t_comm_ms,
                    "t_overlapped_ms": max(t_comp_ms, t_comm_ms)}
    return out
```
:::

`64 B` 对齐将八线程计数器的跨核无效化清零；二维与 2.5D 划分配合非阻塞双缓冲将单步耗时压至 $\max(T_{\text{comp}}, T_{\text{comm}})$。
