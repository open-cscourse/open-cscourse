"""验证 9.1.7 RowHammer 与内存读干扰配套代码与正文及幻灯片一致性 python3 test.py"""
import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import rowhammer_sim as rh

ok = True


def report(name: str, cond: bool, detail: str = "") -> None:
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. DDR4 / DDR5 单存储体刷新窗口有效激活预算与数百倍敲击余量核算
ddr4_budget = rh.window_activation_budget(t_refw_ms=64.0, t_rc_ns=46.0, ref_cmds=8192, t_rfc_ns=350.0)
ddr5_budget = rh.window_activation_budget(t_refw_ms=32.0, t_rc_ns=46.0, ref_cmds=8192, t_rfc_ns=295.0)
report(
    "window_activation_budget",
    ddr4_budget == 1_328_973 and ddr5_budget == 643_116 and ddr4_budget // 4800 == 276,
    f"ddr4_acts={ddr4_budget} ddr5_acts={ddr5_budget} margin_4800={ddr4_budget // 4800}x",
)

# 2. 双侧夹击真反相单元位翻转、RowPress 长开降阶攻击与 Half-Double 距离 2 接力
ds_below = rh.simulate_disturbance_flip([(-1, 35.0), (1, 35.0)] * 4500, n_rh=10_000, anti_cell=False)
ds_true = rh.simulate_disturbance_flip([(-1, 35.0), (1, 35.0)] * 5200, n_rh=10_000, anti_cell=False)
ds_anti = rh.simulate_disturbance_flip([(-1, 35.0), (1, 35.0)] * 5200, n_rh=10_000, anti_cell=True)
rowpress_low_act = rh.simulate_disturbance_flip([(1, 4235.0)] * 960, n_rh=10_000, t_ras_ns=35.0, alpha_press=0.08)
hd_no_relay = rh.simulate_disturbance_flip([(2, 35.0)] * 90_000, n_rh=10_000, relay_d2=0.12)
hd_with_relay = rh.simulate_disturbance_flip([(2, 35.0)] * 85_000 + [(1, 35.0)] * 50, n_rh=10_000, relay_d2=0.12)
report(
    "disturbance_physics_and_rowpress",
    (not bool(ds_below["flipped"]))
    and bool(ds_true["flipped"])
    and ds_true["bit"] == (1, 0)
    and bool(ds_anti["flipped"])
    and ds_anti["bit"] == (0, 1)
    and bool(rowpress_low_act["flipped"])
    and (not bool(hd_no_relay["flipped"]))
    and bool(hd_with_relay["flipped"]),
    f"true_flip={ds_true['bit']} anti_flip={ds_anti['bit']} rowpress_960={rowpress_low_act['flipped']}",
)

# 3. 芯片内定长表黑盒 TRR 在双行攻击下有效，但在 TRRespass 多行诱饵攻击下被挤出击穿
two_sided_seq = [100, 102] * 6000
trr_safe = rh.trr_fixed_table_audit(two_sided_seq, table_slots=16, ref_period=160)
decoy_round = [100, 102] + list(range(500, 518))  # 2 条真实攻击行 + 18 条诱饵行 > 16 槽位
trrespass_seq = decoy_round * 5500
trr_broken = rh.trr_fixed_table_audit(trrespass_seq, table_slots=16, ref_period=160)
report(
    "trr_fixed_table_bypass",
    trr_safe["peak_unmitigated"] < 400 and trr_broken["peak_unmitigated"] >= 5000,
    f"2row_peak={trr_safe['peak_unmitigated']} 20row_trrespass_peak={trr_broken['peak_unmitigated']}",
)

# 4. Graphene 基于 Misra-Gries 溢出保底计数器在含海量诱饵噪声流下实现严格零漏报与 >70x SRAM 压缩
noisy_adv_seq = trrespass_seq[:80_000] + list(range(1000, 1400)) * 75
g_guard = rh.graphene_misra_gries_guard(noisy_adv_seq, t=2400, w_max=110_000)
sram = rh.graphene_sram_compare(banks=16, rows_per_bank=131_072, max_acts_window=1_328_973, threshold_t=2400)
compression = sram["full_bytes"] / sram["graphene_bytes"]
report(
    "graphene_deterministic_zero_miss",
    g_guard["max_gap"] < 2400
    and 0 < g_guard["spill"] < 2400
    and g_guard["refreshes"] >= 20
    and compression > 70.0,
    f"slots={g_guard['num_slots']} spill={g_guard['spill']} max_gap={g_guard['max_gap']} sram_ratio={compression:.1f}x",
)

# 5. PARA 无状态概率防护随阈值微缩的带宽开销攀升与 BlockHammer 融合导通时长主动节流
para_ddr3 = rh.para_required_prob(n_rh=139_000, target_fail_prob=1e-15, years=5.0, blast_neighbors=2)
para_adv = rh.para_required_prob(n_rh=4_800, target_fail_prob=1e-15, years=5.0, blast_neighbors=4)
bh_events = [(7, 35.0)] * 3000 + [(9, 4235.0)] * 400 + [(12, 35.0)] * 300
throttled = rh.blockhammer_time_throttle(bh_events, throttle_limit=2500.0, t_ras_ns=35.0, alpha_press=0.08)
report(
    "para_overhead_and_blockhammer",
    para_ddr3["extra_act_ratio"] < 0.001
    and para_adv["extra_act_ratio"] > 0.045
    and throttled == {7, 9},
    f"para_139k={para_ddr3['extra_act_ratio']:.3%} para_4800_br2={para_adv['extra_act_ratio']:.2%} throttled={sorted(throttled)}",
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
