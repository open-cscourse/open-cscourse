"""验证 5.2.2 测量与剖析配套代码与正文及幻灯片代码逐字一致性。"""
import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import profiler_sim as ps

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 预热丢弃与稳态中位数统计（验证冷启动高耗时被剔除，单次中断毛刺不拉偏中位数）
raw_samples = [6800.0, 3500.0, 2600.0, 2405.0, 2398.0, 2402.0, 3180.0, 2396.0, 2401.0]
stats = ps.summarize_steady_timings(raw_samples, warmup_runs=3)
report(
    "steady_timing_robust_stats",
    stats["n"] == 6 and stats["median_us"] == 2401.5 and stats["iqr_us"] == 5.5 and stats["mean_us"] > 2520.0,
    f"median={stats['median_us']} iqr={stats['iqr_us']} skewed_mean={stats['mean_us']}",
)

# 2. 火焰图调用栈聚合的时间顺序无关性（逆序输入得到完全一致的栈帧宽度与平顶自身热点）
stacks_fwd = (
    [("main", "train_step", "decode", "memcpy")] * 2
    + [("main", "train_step", "gemm_pack")] * 5
    + [("main", "train_step", "clip", "norm")] * 2
    + [("main", "io")] * 1
)
stacks_rev = list(reversed(stacks_fwd))
fg_a = ps.aggregate_flame_stacks(stacks_fwd)
fg_b = ps.aggregate_flame_stacks(stacks_rev)
report(
    "flame_graph_order_invariance",
    fg_a == fg_b and fg_a["self_hotspots"]["gemm_pack"] == 0.5 and fg_a["widths"][("main", "train_step")] == 0.9,
    f"gemm_pack_self={fg_a['self_hotspots']['gemm_pack']} train_width={fg_a['widths'][('main', 'train_step')]}",
)

# 3. TMAM 四发射超标量槽位守恒分解（验证四项一级占比精确求和为 1.0 并识别访存受限）
tmam = ps.classify_tmam_slots(
    total_cycles=1000,
    issue_width=4,
    retired_uops=1000,
    recovery_bubbles=120,
    issued_uops=1280,
    frontend_stall_slots=400,
    mem_stall_cycles=420,
    backend_stall_cycles=550,
)
l1_sum = round(tmam["retiring"] + tmam["bad_speculation"] + tmam["frontend_bound"] + tmam["backend_bound"], 6)
report(
    "tmam_slot_conservation",
    l1_sum == 1.0 and tmam["retiring"] == 0.25 and tmam["bad_speculation"] == 0.1 and tmam["primary_bottleneck"] == "memory_bound",
    f"sum={l1_sum} backend={tmam['backend_bound']} mem={tmam['memory_bound']} primary={tmam['primary_bottleneck']}",
)

# 4. 异构多泳道异步时间线分析（对比主机入队虚假耗时与设备真实跨度，核算发射气泡与通信掩盖率）
host_enq = [(0.0, 10.0), (45.0, 55.0), (60.0, 70.0)]
comp_spans = [(12.0, 30.0), (58.0, 180.0), (185.0, 310.0)]
comm_spans = [(200.0, 360.0)]
tl = ps.analyze_async_timeline(host_enq, comp_spans, comm_spans)
report(
    "async_timeline_analysis",
    tl["naive_host_us"] == 70.0
    and tl["true_e2e_us"] == 360.0
    and tl["host_bubble_us"] == 33.0
    and tl["overlap_us"] == 110.0
    and tl["comm_overlap_ratio"] == 0.6875,
    f"naive={tl['naive_host_us']}us true={tl['true_e2e_us']}us bubble={tl['host_bubble_us']}us overlap={tl['comm_overlap_ratio']}",
)

# 5. 核函数硬件剖析瓶颈分类（区分跨步未合并访存受限、高吞吐计算受限与寄存器溢出）
diag_uncoal = ps.diagnose_kernel_profile(
    compute_sol_pct=14.0, mem_sol_pct=72.0, long_sb_pct=58.0, short_sb_pct=4.0,
    ideal_bytes=4096, sector_bytes=32768, spilled_bytes=64,
)
diag_comp = ps.diagnose_kernel_profile(
    compute_sol_pct=81.0, mem_sol_pct=38.0, long_sb_pct=9.0, short_sb_pct=12.0,
    ideal_bytes=16384, sector_bytes=16384, spilled_bytes=0,
)
report(
    "kernel_profiler_diagnosis",
    diag_uncoal["regime"] == "uncoalesced_memory_bound"
    and diag_uncoal["coalescing_eff"] == 0.125
    and diag_uncoal["has_register_spill"]
    and diag_comp["regime"] == "compute_bound"
    and not diag_comp["has_register_spill"],
    f"uncoal={diag_uncoal['regime']}({diag_uncoal['coalescing_eff']}) comp={diag_comp['regime']}",
)

# 6. 核函数片上短延迟受限与低占用率延迟受限分支覆盖检验
diag_short = ps.diagnose_kernel_profile(
    compute_sol_pct=28.0, mem_sol_pct=22.0, long_sb_pct=8.0, short_sb_pct=44.0,
    ideal_bytes=8192, sector_bytes=8192, spilled_bytes=0,
)
diag_lat = ps.diagnose_kernel_profile(
    compute_sol_pct=15.0, mem_sol_pct=18.0, long_sb_pct=10.0, short_sb_pct=12.0,
    ideal_bytes=4096, sector_bytes=4096, spilled_bytes=0,
)
report(
    "kernel_short_and_latency_regimes",
    diag_short["regime"] == "shared_or_short_latency_bound" and diag_lat["regime"] == "latency_or_occupancy_bound",
    f"short={diag_short['regime']} latency={diag_lat['regime']}",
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
