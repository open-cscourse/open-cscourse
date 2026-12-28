"""验证 3.4.1 DRAM 与内存控制器配套代码与正文一致性：python3 test.py"""
import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import dram_controller as dc

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 地址映射策略权衡：连续 16 个 64B 缓存行在行连续映射下仅落入 1 个存储体，在缓存行交错下均匀散列至 16 个存储体
seq_addrs = [i * 64 for i in range(17)]
banks_row_loc = {dc.map_dram_address(a, "row_locality")[1] for a in seq_addrs[:16]}
banks_interleave = {dc.map_dram_address(a, "cacheline_interleave")[1] for a in seq_addrs[:16]}
revisit_0 = dc.map_dram_address(seq_addrs[0], "cacheline_interleave")
revisit_16 = dc.map_dram_address(seq_addrs[16], "cacheline_interleave")
report(
    "address_mapping_parallelism",
    len(banks_row_loc) == 1
    and len(banks_interleave) == 16
    and revisit_0 == (0, 0, 0)
    and revisit_16 == (0, 0, 1),
    f"row_loc_banks={len(banks_row_loc)} interleave_banks={len(banks_interleave)} line16={revisit_16}",
)

# 2. 存储体命令与时序状态机：定量核验行关闭（CLOSED）、行命中（HIT）与受 tRAS 约束的行冲突（CONFLICT）延迟
bank = dc.DramBank(t_rcd=14, t_cl=14, t_rp=14, t_ras=32, t_burst=4)
s1, d1 = bank.access(0, target_row=5)     # CLOSED: ACT@0, RD@14 -> first data @28
s2, d2 = bank.access(20, target_row=5)    # HIT: RD@20 -> first data @34 (latency 14 = tCL)
s3, d3 = bank.access(25, target_row=8)    # CONFLICT before tRAS=32: PRE must wait until 32, ACT@46, RD@60 -> data@74
bank.precharge(100)                       # Explicitly precharge @100 -> pre_done @114
s4, d4 = bank.access(120, target_row=3)   # CLOSED after idle precharge: ACT@120, RD@134 -> data@148 (latency 28)
report(
    "bank_timing_state_machine",
    (s1, d1) == ("CLOSED", 28)
    and (s2, d2 - 20) == ("HIT", 14)
    and (s3, d3) == ("CONFLICT", 74)
    and (s4, d4 - 120) == ("CLOSED", 28),
    f"closed={d1} hit_lat={d2 - 20} conflict_tRAS_done={d3} reopened_lat={d4 - 120}",
)

# 3. 交替行访问吞吐对比：FR-FCFS 重排序消除行缓冲颠簸，相比严格 FCFS 显著缩短总完成周期
alt_reqs = [
    (0, "T0", 0),
    (1, "T1", 7),
    (2, "T0", 0),
    (3, "T1", 7),
    (4, "T0", 0),
    (5, "T1", 7),
]
_, done_fcfs = dc.simulate_scheduler(alt_reqs, policy="fcfs")
_, done_fr = dc.simulate_scheduler(alt_reqs, policy="fr_fcfs")
report(
    "fr_fcfs_eliminates_thrashing",
    done_fr < done_fcfs and (done_fcfs - done_fr) >= 100,
    f"fcfs_done={done_fcfs} fr_fcfs_done={done_fr}",
)

# 4. 多核内存干扰与公平封顶调度：高命中流式线程在 FR-FCFS 下持续插队饿死延迟敏感线程，fair_cap 显著压降尾延迟
mixed_reqs = [(0, "stream", 0), (1, "latency", 9)] + [(2 + i, "stream", 0) for i in range(20)]
lat_fr, _ = dc.simulate_scheduler(mixed_reqs, policy="fr_fcfs")
lat_fair, _ = dc.simulate_scheduler(mixed_reqs, policy="fair_cap", streak_cap=3)
report(
    "qos_fair_cap_mitigates_starvation",
    lat_fair["latency"] < lat_fr["latency"] * 0.55,
    f"latency_thread_fr={lat_fr['latency']} latency_thread_fair={lat_fair['latency']}",
)

# 5. 温度依赖刷新损耗与分级保持刷新（RAIDR）：高温翻倍损耗，1% 弱行分级刷新削减 74.25% 刷新开销
u_norm, t_norm, saved = dc.calc_refresh_overhead(trefi_ns=7800.0, trfc_ns=410.0, weak_row_ratio=0.01, slow_mult=4)
u_hot, t_hot, _ = dc.calc_refresh_overhead(trefi_ns=3900.0, trfc_ns=410.0, weak_row_ratio=0.01, slow_mult=4)
report(
    "refresh_temperature_and_raidr",
    abs(u_hot - 2 * u_norm) < 2e-4
    and abs(saved - 0.7425) < 1e-6
    and t_hot < 0.03,
    f"u_norm={u_norm} u_hot={u_hot} tiered_hot={t_hot} saved={saved}",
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
