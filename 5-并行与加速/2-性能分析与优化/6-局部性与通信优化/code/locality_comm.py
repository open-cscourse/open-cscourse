"""5.2.6 局部性与通信优化配套定量核算与缓存一致性教学模拟器。"""
from collections import OrderedDict
import math


def stride_bandwidth_efficiency(
    stride_elems: int, elem_bytes: int = 8, line_bytes: int = 64, peak_bw_gbps: float = 100.0,
) -> dict[str, float]:
    """核算跨步访问下每条缓存行的有效载荷利用率与可持续有效带宽。"""
    elems_per_line = line_bytes // elem_bytes
    utilization = 1.0 / float(min(stride_elems, elems_per_line))
    return {"elems_per_line": float(elems_per_line),
            "useful_bytes_per_line": line_bytes * utilization,
            "utilization": utilization, "effective_bw_gbps": peak_bw_gbps * utilization}


class IdealLRUCache:
    """按固定缓存行粒度传输的理想全相联 LRU 缓存模拟器。"""

    def __init__(self, cache_bytes: int, line_bytes: int = 64) -> None:
        self.line_bytes = line_bytes
        self.max_lines = cache_bytes // line_bytes
        self._lines: OrderedDict[int, None] = OrderedDict()
        self.hits = 0
        self.misses = 0

    def access(self, byte_addr: int) -> bool:
        line_id = byte_addr // self.line_bytes
        if line_id in self._lines:
            self._lines.move_to_end(line_id)
            self.hits += 1
            return True
        self.misses += 1
        if len(self._lines) >= self.max_lines:
            self._lines.popitem(last=False)
        self._lines[line_id] = None
        return False

    @property
    def traffic_bytes(self) -> int:
        return self.misses * self.line_bytes


def _addr_a(n: int, i: int, k: int, elem_bytes: int = 8) -> int:
    return (i * n + k) * elem_bytes


def _addr_b(n: int, k: int, j: int, elem_bytes: int = 8) -> int:
    return (n * n + k * n + j) * elem_bytes


def _addr_c(n: int, i: int, j: int, elem_bytes: int = 8) -> int:
    return (2 * n * n + i * n + j) * elem_bytes


def _gemm_leaf(
    a: list[float], b: list[float], c: list[float], n: int,
    i0: int, i1: int, j0: int, j1: int, k0: int, k1: int, cache: IdealLRUCache,
) -> None:
    for i in range(i0, i1):
        for k in range(k0, k1):
            cache.access(_addr_a(n, i, k))
            a_ik = a[i * n + k]
            for j in range(j0, j1):
                cache.access(_addr_b(n, k, j))
                cache.access(_addr_c(n, i, j))
                c[i * n + j] += a_ik * b[k * n + j]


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


def simulate_gemm_order(
    a: list[float], b: list[float], n: int, mode: str,
    cache_bytes: int, line_bytes: int = 64, tile_size: int = 8,
) -> dict[str, float | list[float]]:
    """在理想 LRU 缓存模拟器上运行不同循环次序或分块策略的矩阵乘法并统计缓存缺失。"""
    cache = IdealLRUCache(cache_bytes=cache_bytes, line_bytes=line_bytes)
    c = [0.0] * (n * n)
    if mode == "ijk":
        for i in range(n):
            for j in range(n):
                cache.access(_addr_c(n, i, j))
                acc = c[i * n + j]
                for k in range(n):
                    cache.access(_addr_a(n, i, k))
                    cache.access(_addr_b(n, k, j))
                    acc += a[i * n + k] * b[k * n + j]
                cache.access(_addr_c(n, i, j))
                c[i * n + j] = acc
    elif mode == "ikj":
        _gemm_leaf(a, b, c, n, 0, n, 0, n, 0, n, cache)
    elif mode == "tiled":
        for i0 in range(0, n, tile_size):
            for j0 in range(0, n, tile_size):
                for k0 in range(0, n, tile_size):
                    _gemm_leaf(a, b, c, n, i0, min(i0 + tile_size, n),
                               j0, min(j0 + tile_size, n), k0, min(k0 + tile_size, n), cache)
    elif mode == "oblivious":
        gemm_oblivious_rec(a, b, c, n, ((0, n), (0, n), (0, n)), cache, base_thr=4)
    else:
        raise ValueError(f"unsupported mode {mode}")
    traffic = float(cache.traffic_bytes)
    return {"misses": float(cache.misses), "hits": float(cache.hits),
            "traffic_bytes": traffic, "intensity_flop_per_b": (2.0 * n ** 3) / traffic, "c": c}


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


def morton2d_encode(x: int, y: int, bits: int = 16) -> int:
    """通过位交织将二维网格坐标 (x, y) 映射为一维莫顿 Z 阶曲线线性索引。"""
    z = 0
    for bit in range(bits):
        z |= ((x >> bit) & 1) << (2 * bit)
        z |= ((y >> bit) & 1) << (2 * bit + 1)
    return z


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
