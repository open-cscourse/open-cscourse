# 局部性与通信优化

## 六种循环轴序与跨步带宽坍塌
<!-- 大纲 循环次序与分块复用 -->

![](fig/gemm_loop_orders.svg){width=64%}

单条 64 B 缓存行含 8 个 FP64 元素，步长 $k$ 跨步访问的有效带宽按 $1 / \min(k, 8)$ 折损至最低 12.5 GB/s。将行优先矩阵乘由 i-j-k 交换为 i-k-j 后，内层化为步长 1 连续扫描，计算强度提升 8 倍至 0.25 FLOP/B。

## 跨步带宽核算与矩阵乘演进账本

::: {.并排 left=55%}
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

步长 $k = 1, 2, 4, 8$ 时可持续带宽依次为 100.0 GB/s、50.0 GB/s、25.0 GB/s 与 12.5 GB/s，跨 4 KiB 页边界还会令硬件流式预取失效。

单靠循环交换仅能把空间利用率提至 100%，继续叠加二维缓存分块提高时间局部性，才能把计算强度从 0.25 FLOP/B 推升至 16.0 FLOP/B 并跨过平衡点。
:::

## 循环融合与二维缓存分块数据复用

![](fig/multilevel_tiling.svg){width=64%}

循环融合令上游中间值经标量寄存器直传下游，省去中间大数组写回主存再重读的往返流量。满足 $3 b^2 \times 8\text{ B} \le M$ 的二维缓存分块令子块在片上复用 $b$ 次，取 $b = 128$ 时跨过 15.36 FLOP/B 平衡点。

## 结构体数组 AoS 与数组结构体 SoA
<!-- 大纲 数据布局与渐近下界 -->

![](fig/aos_soa_layout.svg){width=64%}

结构体数组 AoS 在单字段扫描时夹带冷字段陪跑，且跨距阻碍连续读取而退回慢速收集指令 `VGATHERDPD`。数组结构体 SoA 与按 SIMD 宽度 $V = 8$ 分组的混合分块 AoSoA 均实现 100% 有效载荷与连续向量加载。

## 竞技场连续内存池与二维莫顿 Z 阶曲线

![](fig/morton_arena_layout.svg){width=64%}

离散 `malloc` 链表因跨页指针追逐使在途请求退化为 $L = 1$，改用竞技场连续池与 4 B 整数下标可减半指针开销并激活预取。二维莫顿 Z 阶曲线借坐标奇偶位交织，令任意 $2^k \times 2^k$ 子象限占据连续一维内存。

## 热字段流量核算与莫顿位交织实现

::: {.并排 left=55%}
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

百万条八字段 64 B 记录扫描单热字段时，SoA 将主存流量从 64.0 MB 压缩至 8.0 MB；莫顿编码令 $4 \times 4$ 子象限严格落入连续 16 个线性地址。
:::

## 理想缓存红蓝卵石下界与缓存无关分治

![](fig/cache_oblivious_tree.svg){width=64%}

红蓝卵石博弈与几何投影不等式证明单轮 $2 M$ 元素至多支撑 $O(M^{3/2})$ 次乘加，导出经典矩阵乘缺失下界 $\Omega(N^3 / (B \sqrt{M}))$。无参递归二分分治树在 $3 n_0^2 \le M_k$ 层自然收敛，在各级缓存同步达到渐近最优阶。

## 无容量参数的缓存无关矩阵乘核函数

::: {.并排 left=55%}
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

每步沿当前三维下标盒最长边中点折半递归，不写任何硬件容量参数即可在 $N = 32$ 模拟下将缺失数由 34048 次压至 1280 次，逼近显式分块的 1152 次。

源码一行不改、仅将模拟缓存容量从 1024 B 扩至 4096 B 时，缺失次数自动从 1840 次减半至 920 次，精确符合 $\sqrt{4} = 2.00$ 倍缩放律。
:::

## 多核 MESI 伪共享乒乓与填充解耦
<!-- 大纲 一致性争用与并行通信 -->

![](fig/mesi_false_sharing.svg){width=64%}

多线程高频改写共处同一 64 B 缓存行内的独立槽位会触发 RFO 乒乓失效风暴，令多核吞吐反慢于单核。利用 `alignas(64)` 填充隔离与线程私有寄存器累加可根除伪共享，分片锁与本地批缓冲则压低扩展性系数 $\alpha$ 与 $\beta$。

## 多核 MESI 伪共享总线事务模拟

::: {.并排 left=55%}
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

紧凑 8 B 步长下，8 线程各递增 1000 次共触发 7999 次跨核无效化与 8000 次总线行传输，产生 512.0 KB 一致性串扰流量。

将槽位步长按 64 B 对齐后跨核无效化降至 0 次；改用线程私有累加器并在末尾单次写回，同样将总线行传输压至 8 次。
:::

## 避免通信的多维划分与双缓冲重叠

![](fig/ca_parallel_overlap.svg){width=64%}

二维棋盘划分 SUMMA 利用正方形更小的表面积与体积比，将每核通信量由 1D 划分的 $\Theta(N^2)$ 压至 $\Theta(N^2 / \sqrt{P})$，持 $c$ 份副本的 2.5D 划分再降 $\sqrt{c}$ 倍。配合异步 `MPI_Irecv` 与乒乓双缓冲区，单步耗时压至 $\max(T_{\text{comp}}, T_{\text{comm}})$。

## 多维并行矩阵乘通信与重叠耗时核算

::: {.并排 left=55%}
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

在 64 核计算 $N = 8192$ 矩阵乘时，单核通信量由 1D 的 528.5 MB 经 2D 降至 117.4 MB，2.5D（$c = 4$）再降至 75.5 MB，双缓冲重叠将耗时压回纯计算下界 179.0 ms。

强扩展至 4096 核计算 $N = 16384$ 时，2D 与 2.5D（$c = 16$）划分将单核通信量由 2147.0 MB 逐级压缩至 66.1 MB 与 23.6 MB。
:::
