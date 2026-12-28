"""验证 5.2.1 性能指标与定律配套代码与正文一致性，运行方式为 python3 test.py。"""
import glob
import math
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import perf_laws as pl

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 聚合均值与归一化基准机悖论检验（几何平均恒为 1.0，算术平均给出矛盾的 5.05 倍）
times_a = [10.0, 100.0]
times_b = [100.0, 10.0]
times_c = [20.0, 50.0]
b_vs_a = pl.summarize_metrics(times_b, times_a, work_units=[1.0, 1.0])
a_vs_b = pl.summarize_metrics(times_a, times_b, work_units=[1.0, 1.0])
a_vs_c = pl.summarize_metrics(times_a, times_c)
b_vs_c = pl.summarize_metrics(times_b, times_c)
# 校验等工作量下的真实速率等于调和平均 2.0 / 110.0
rate_check = pl.summarize_metrics([0.01, 0.10], [0.01, 0.10], work_units=[1.0, 1.0])
paradox_ok = (
    abs(b_vs_a["arith_speedup"] - 5.05) < 1e-12
    and abs(a_vs_b["arith_speedup"] - 5.05) < 1e-12
    and abs(b_vs_a["geom_speedup"] - 1.0) < 1e-12
    and abs(b_vs_c["geom_speedup"] / a_vs_c["geom_speedup"] - 1.0) < 1e-12
    and abs(rate_check["harm_rate"] - 200.0 / 11.0) < 1e-12
)
report(
    "aggregation_and_reference_paradox",
    paradox_ok,
    f"arith_paradox={b_vs_a['arith_speedup']} geom={b_vs_a['geom_speedup']:.2f} harm={rate_check['harm_rate']:.2f}",
)

# 2. 阿姆达尔固定负载、希尔-马蒂异构多核与古斯塔夫森放大负载对比
s_amd64 = pl.amdahl_speedup(64, 0.95)
s_gus64 = pl.gustafson_speedup(64, 0.95)
s_sym_small = pl.hill_marty_asymmetric_speedup(0.90, 16, 1)
s_asym_big = pl.hill_marty_asymmetric_speedup(0.90, 16, 4)
scaling_ok = (
    abs(s_amd64 - 1.0 / (0.05 + 0.95 / 64.0)) < 1e-12
    and abs(s_gus64 - 60.85) < 1e-12
    and abs(s_sym_small - 6.40) < 1e-12
    and abs(s_asym_big - 8.75) < 1e-12
)
report(
    "amdahl_hillmarty_gustafson",
    scaling_ok,
    f"amd64={s_amd64:.2f} gus64={s_gus64:.2f} sym16={s_sym_small:.2f} asym={s_asym_big:.2f}",
)

# 3. 冈瑟通用扩展性定律（beta=0 退化为阿姆达尔定律，beta>0 在 P*=16 见顶 6.40 后回落）
alpha = 0.04
beta = 0.00375
p_opt = pl.usl_peak_concurrency(alpha, beta)
c_15 = pl.usl_capacity(15, alpha, beta)
c_16 = pl.usl_capacity(16, alpha, beta)
c_17 = pl.usl_capacity(17, alpha, beta)
c_64 = pl.usl_capacity(64, alpha, beta)
c_beta0 = pl.usl_capacity(16, alpha, 0.0)
amd_16 = pl.amdahl_speedup(16, 1.0 - alpha)
usl_ok = (
    abs(p_opt - 16.0) < 1e-12
    and abs(c_16 - 6.40) < 1e-12
    and c_16 > c_15
    and c_16 > c_17
    and c_64 < c_16
    and abs(c_beta0 - amd_16) < 1e-12
)
report(
    "gunther_usl_retrograde",
    usl_ok,
    f"P_opt={p_opt:.1f} C(16)={c_16:.2f} C(64)={c_64:.2f}",
)

# 4. 利特尔定律在途字节核算（DDR5 100 GB/s x 80 ns = 8000 B；HBM3 3350 GB/s x 100 ns = 335000 B）
bif_ddr = pl.required_bytes_in_flight(100.0, 80.0)
bif_hbm = pl.required_bytes_in_flight(3350.0, 100.0)
report(
    "littles_law_bytes_in_flight",
    abs(bif_ddr - 8000.0) < 1e-9 and abs(bif_hbm - 335000.0) < 1e-9,
    f"DDR={bif_ddr:.0f}B ({bif_ddr / 64:.0f} lines) HBM={bif_hbm:.0f}B",
)

# 5. M/M/1 与金曼 G/G/1 排队尾延迟非线性拐点（曲棍球棒效应）
q_50 = pl.mm1_queue_latency(500.0, 1000.0, quantile=0.99)
q_95 = pl.mm1_queue_latency(950.0, 1000.0, quantile=0.99)
q_99 = pl.mm1_queue_latency(990.0, 1000.0, quantile=0.99)
wq_mm1 = pl.kingman_wait_time(800.0, 1000.0, ca=1.0, cs=1.0)
wq_det = pl.kingman_wait_time(800.0, 1000.0, ca=0.0, cs=0.0)
wq_burst = pl.kingman_wait_time(800.0, 1000.0, ca=2.0, cs=3.0)
queue_ok = (
    abs(q_50["mean_w"] * 1000.0 - 2.0) < 1e-9
    and abs(q_95["mean_w"] * 1000.0 - 20.0) < 1e-9
    and abs(q_99["mean_w"] * 1000.0 - 100.0) < 1e-9
    and abs(q_95["quantile_w"] / q_95["mean_w"] - math.log(100.0)) < 1e-12
    and abs(wq_mm1 * 1000.0 - 4.0) < 1e-9
    and abs(wq_det) < 1e-12
    and abs(wq_burst / wq_mm1 - 6.5) < 1e-12
)
report(
    "mm1_and_kingman_hockey_stick",
    queue_ok,
    f"W50={q_50['mean_w']*1e3:.1f}ms W95_p99={q_95['quantile_w']*1e3:.1f}ms burst_ratio={wq_burst/wq_mm1:.1f}x",
)

# 6. 系统瓶颈渐近界与半带宽消息长度 B_1/2 及缓存行粒度放大
b_low = pl.bottleneck_asymptotes([0.002, 0.008, 0.002], concurrency=1)
b_high = pl.bottleneck_asymptotes([0.002, 0.008, 0.002], concurrency=4)
b_half = pl.half_bandwidth_bytes(2000.0, 64.0)
bw_4k = pl.effective_bandwidth_gbps(4096, 2000.0, 64.0)
bw_half = pl.effective_bandwidth_gbps(b_half, 2000.0, 64.0)
bw_9x = pl.effective_bandwidth_gbps(9.0 * b_half, 2000.0, 64.0)
bw_sparse = pl.effective_bandwidth_gbps(8, 0.0, 100.0, granularity_bytes=64)
bw_ok = (
    abs(b_low["n_star"] - 1.5) < 1e-12
    and abs(b_high["x_upper"] - 125.0) < 1e-9
    and abs(b_high["r_lower"] - 0.032) < 1e-12
    and abs(b_half - 128000.0) < 1e-9
    and abs(bw_half - 32.0) < 1e-9
    and abs(bw_9x - 57.6) < 1e-9
    and abs(bw_sparse - 12.5) < 1e-9
    and bw_4k < 2.0
)
report(
    "bottleneck_and_effective_bandwidth",
    bw_ok,
    f"N*={b_low['n_star']:.1f} B_half={b_half:.0f}B bw_4k={bw_4k:.2f}GB/s sparse={bw_sparse:.1f}GB/s",
)

# 7. 正文和幻灯片中的多行 Python 代码必须逐字出现在 code/*.py 中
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
