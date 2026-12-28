"""验证 5.2.6 局部性与通信优化配套代码与正文一致性，运行方式为 python3 test.py。"""
import glob
import math
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import locality_comm as lc

ok = True


def report(name: str, cond: bool, detail: str = "") -> None:
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 跨步访问有效带宽坍塌规律 1 / min(k, 8) 校验
s1 = lc.stride_bandwidth_efficiency(1, elem_bytes=8, line_bytes=64, peak_bw_gbps=100.0)
s2 = lc.stride_bandwidth_efficiency(2, elem_bytes=8, line_bytes=64, peak_bw_gbps=100.0)
s4 = lc.stride_bandwidth_efficiency(4, elem_bytes=8, line_bytes=64, peak_bw_gbps=100.0)
s8 = lc.stride_bandwidth_efficiency(8, elem_bytes=8, line_bytes=64, peak_bw_gbps=100.0)
s64 = lc.stride_bandwidth_efficiency(64, elem_bytes=8, line_bytes=64, peak_bw_gbps=100.0)
stride_ok = (
    abs(s1["effective_bw_gbps"] - 100.0) < 1e-9
    and abs(s2["effective_bw_gbps"] - 50.0) < 1e-9
    and abs(s4["effective_bw_gbps"] - 25.0) < 1e-9
    and abs(s8["effective_bw_gbps"] - 12.5) < 1e-9
    and abs(s64["effective_bw_gbps"] - 12.5) < 1e-9
    and abs(s8["utilization"] - 0.125) < 1e-9
)
report(
    "stride_bandwidth_collapse",
    stride_ok,
    f"k=1->{s1['effective_bw_gbps']:.1f}GB/s k=4->{s4['effective_bw_gbps']:.1f}GB/s "
    f"k=8->{s8['effective_bw_gbps']:.1f}GB/s k=64->{s64['effective_bw_gbps']:.1f}GB/s",
)

# 2. 矩阵乘 ijk -> ikj -> 显式分块 -> 递归缓存无关分治的缓存缺失阶梯下降与数值一致性
n_mat = 32
cache_cap = 2048  # 256 个 FP64 元素（32 条 64B 缓存行），稳态容纳 3 个 8x8 分块
mat_a = [float((idx * 7 + 3) % 19) * 0.1 for idx in range(n_mat * n_mat)]
mat_b = [float((idx * 5 + 11) % 17) * 0.1 for idx in range(n_mat * n_mat)]

r_ijk = lc.simulate_gemm_order(mat_a, mat_b, n_mat, "ijk", cache_bytes=cache_cap, tile_size=8)
r_ikj = lc.simulate_gemm_order(mat_a, mat_b, n_mat, "ikj", cache_bytes=cache_cap, tile_size=8)
r_til = lc.simulate_gemm_order(mat_a, mat_b, n_mat, "tiled", cache_bytes=cache_cap, tile_size=8)
r_obl = lc.simulate_gemm_order(mat_a, mat_b, n_mat, "oblivious", cache_bytes=cache_cap)

c_ref = r_ijk["c"]
max_diff_ikj = max(abs(x - y) for x, y in zip(c_ref, r_ikj["c"]))
max_diff_til = max(abs(x - y) for x, y in zip(c_ref, r_til["c"]))
max_diff_obl = max(abs(x - y) for x, y in zip(c_ref, r_obl["c"]))

# 同一递归缓存无关代码在 M 扩大 4 倍（1024B -> 4096B）时缺失数按 sqrt(M) 比例自动下降
r_obl_small = lc.simulate_gemm_order(mat_a, mat_b, n_mat, "oblivious", cache_bytes=1024)
r_obl_large = lc.simulate_gemm_order(mat_a, mat_b, n_mat, "oblivious", cache_bytes=4096)
obl_scale_ratio = r_obl_small["misses"] / r_obl_large["misses"]

# 对照分块理论估计 2*sqrt(3)*N^3 / (B*sqrt(M)) + N^2 / B
m_words = cache_cap / 8.0
theo_tiled = 2.0 * math.sqrt(3.0) * (n_mat ** 3) / (8.0 * math.sqrt(m_words)) + (n_mat ** 2) / 8.0

gemm_ok = (
    max_diff_ikj < 1e-10
    and max_diff_til < 1e-10
    and max_diff_obl < 1e-10
    and r_ijk["misses"] > 7.5 * r_ikj["misses"]
    and r_ikj["misses"] > 3.0 * r_til["misses"]
    and r_obl["misses"] < 1.25 * r_til["misses"]
    and 0.85 * theo_tiled < r_til["misses"] < 1.25 * theo_tiled
    and 1.65 < obl_scale_ratio < 2.35
)
report(
    "gemm_cache_miss_ladder_and_oblivious",
    gemm_ok,
    f"misses ijk={r_ijk['misses']:.0f} ikj={r_ikj['misses']:.0f} "
    f"tiled={r_til['misses']:.0f}(theo={theo_tiled:.0f}) oblivious={r_obl['misses']:.0f} "
    f"4xM_ratio={obl_scale_ratio:.2f}",
)

# 3. 结构体数组 AoS 与数组结构体 SoA 单字段扫描缓存行有效载荷对比
layout = lc.aos_vs_soa_traffic(
    num_records=1_000_000,
    field_bytes=[8, 8, 8, 8, 8, 8, 8, 8],
    active_fields=[6],
    line_bytes=64,
)
layout_ok = (
    abs(layout["aos_utilization"] - 0.125) < 1e-9
    and abs(layout["soa_utilization"] - 1.0) < 1e-9
    and abs(layout["traffic_reduction"] - 8.0) < 1e-9
)
report(
    "aos_vs_soa_payload_utilization",
    layout_ok,
    f"AoS_util={layout['aos_utilization']:.3f} SoA_util={layout['soa_utilization']:.3f} "
    f"reduction={layout['traffic_reduction']:.1f}x",
)

# 4. 莫顿 Z 阶空间填充曲线二维子块连续性检验（任意 4x4 象限映射为连续 16 个线性地址）
quad_addrs = sorted(lc.morton2d_encode(x, y) for y in range(4, 8) for x in range(4, 8))
morton_ok = quad_addrs == list(range(48, 64))
report(
    "morton_z_order_2d_quadrant_contiguity",
    morton_ok,
    f"subtile_[4..7,4..7]_range=[{quad_addrs[0]}..{quad_addrs[-1]}]",
)

# 5. 多核 MESI 伪共享乒乓无效化风暴与 64B 缓存行对齐填充及线程私有累加器验证
fs_packed = lc.simulate_mesi_false_sharing(num_threads=8, updates_per_thread=1000, stride_bytes=8)
fs_padded = lc.simulate_mesi_false_sharing(num_threads=8, updates_per_thread=1000, stride_bytes=64)
fs_local = lc.simulate_mesi_false_sharing(
    num_threads=8, updates_per_thread=1000, stride_bytes=8, use_local_acc=True
)
mesi_ok = (
    fs_packed["invalidations"] == 7999
    and fs_padded["invalidations"] == 0
    and fs_padded["bus_transfers"] == 8
    and fs_local["invalidations"] == 7
    and fs_local["bus_transfers"] == 8
)
report(
    "mesi_false_sharing_elimination",
    mesi_ok,
    f"packed_inv={fs_packed['invalidations']} padded_inv={fs_padded['invalidations']} "
    f"local_inv={fs_local['invalidations']}",
)

# 5. 并行矩阵乘 1D / 2D / 2.5D 避免通信划分与非阻塞双缓冲流水线重叠核算
comm64 = lc.parallel_gemm_comm_cost(
    n=8192, p=64, c_copies=4, elem_bytes=8, peak_per_proc_gflops=96.0, alpha_us=2.0, bw_gbps=25.0
)
comm4k = lc.parallel_gemm_comm_cost(
    n=16384, p=4096, c_copies=16, elem_bytes=8, peak_per_proc_gflops=96.0, alpha_us=2.0, bw_gbps=25.0
)
comm_ok = (
    abs(comm64["1d"]["comm_bytes"] / comm64["2d"]["comm_bytes"] - 63.0 / 14.0) < 1e-9
    and abs(comm64["2d"]["comm_bytes"] / comm64["2.5d"]["comm_bytes"] - 14.0 / 9.0) < 1e-9
    and comm4k["1d"]["comm_bytes"] > 30.0 * comm4k["2d"]["comm_bytes"]
    and comm4k["2d"]["comm_bytes"] > 2.7 * comm4k["2.5d"]["comm_bytes"]
    and comm64["2d"]["t_overlapped_ms"] < comm64["2d"]["t_blocking_ms"]
)
report(
    "communication_avoiding_1d_2d_25d_overlap",
    comm_ok,
    f"P64(1D={comm64['1d']['comm_bytes']/1e6:.1f}MB 2D={comm64['2d']['comm_bytes']/1e6:.1f}MB "
    f"2.5D={comm64['2.5d']['comm_bytes']/1e6:.1f}MB) "
    f"P4096(2D/2.5D={comm4k['2d']['comm_bytes']/comm4k['2.5d']['comm_bytes']:.2f}x)",
)

# 6. 正文和幻灯片中的多行 Python 代码必须逐字出现在 code/*.py 中
srcs = [open(f, encoding="utf-8").read() for f in glob.glob("*.py")]
srcs += [re.sub(r"(\S)[ \t]+#.*$", r"\1", s, flags=re.M) for s in srcs]
for md in ("../content.md", "../slides.md"):
    if not os.path.exists(md):
        continue
    for blk in re.findall(r"```python\n(.*?)\n```", open(md, encoding="utf-8").read(), re.S):
        if "\n" in blk and not any(blk in s for s in srcs):
            report("verbatim_" + os.path.basename(md), False, blk.split("\n")[0])
print("代码一致性检查完成")
sys.exit(0 if ok else 1)
