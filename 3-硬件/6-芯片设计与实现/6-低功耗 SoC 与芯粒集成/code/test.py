"""验证 3.6.6 低功耗 SoC 与芯粒集成配套代码与正文一致性 python3 test.py"""
import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import low_power_chiplet as lpc

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 通用乱序核与领域专用加速器（DSA）单次运算能量分解与每瓦算力对比验证
dsa_res = lpc.compare_core_vs_dsa_energy()
report(
    "ooo_vs_dsa_energy_efficiency",
    dsa_res["ooo_total_pj"] == 92.0
    and dsa_res["dsa_total_pj"] == 2.3
    and dsa_res["ooo_gops_per_w"] == 10.87
    and dsa_res["dsa_gops_per_w"] == 434.78
    and dsa_res["efficiency_gain_x"] == 40.0,
    f"OoO={dsa_res['ooo_total_pj']}pJ({dsa_res['ooo_gops_per_w']}GOPS/W) "
    f"DSA={dsa_res['dsa_total_pj']}pJ({dsa_res['dsa_gops_per_w']}GOPS/W) gain={dsa_res['efficiency_gain_x']}x",
)

# 2. CMOS 近阈值计算最低每操作能量点（MEP）与亚阈值漏电反超验证
vdds = [round(0.30 + 0.05 * i, 2) for i in range(13)]
mep_res = lpc.find_cmos_mep(vdds)
by_v = {pt["vdd"]: pt for pt in mep_res["curve"]}
report(
    "cmos_ntc_minimum_energy_point",
    mep_res["mep"]["vdd"] == 0.40
    and mep_res["mep"]["e_total_pj"] == 25.95
    and by_v[0.90]["e_total_pj"] == 102.78
    and by_v[0.90]["e_dyn_pj"] > by_v[0.90]["e_leak_pj"]
    and by_v[0.30]["e_leak_pj"] == 39.88
    and by_v[0.30]["e_leak_pj"] > by_v[0.30]["e_dyn_pj"],
    f"MEP={mep_res['mep']['vdd']}V({mep_res['mep']['e_total_pj']}pJ) "
    f"vs 0.90V({by_v[0.90]['e_total_pj']}pJ) & 0.30V(leak={by_v[0.30]['e_leak_pj']}pJ)",
)

# 3. UPF 多电源域隔离单元、电平转换器与电源门控盈亏平衡空闲时间验证
domains = {
    "CPU_BIG": {"vdd": 0.90, "switchable": True, "p_leak_on_mw": 42.0, "p_leak_off_mw": 2.0,
                "e_wakeup_uj": 64.0, "on_states": ["RUN_PERF"]},
    "NPU_NTC": {"vdd": 0.50, "switchable": True, "p_leak_on_mw": 18.0, "p_leak_off_mw": 0.8,
                "e_wakeup_uj": 34.4, "on_states": ["RUN_PERF", "RUN_AI"]},
    "AON_PMC": {"vdd": 0.75, "switchable": False, "p_leak_on_mw": 3.0, "p_leak_off_mw": 3.0,
                "e_wakeup_uj": 0.0, "on_states": ["RUN_PERF", "RUN_AI", "SLEEP"]},
}
crossings = [
    ("CPU_BIG", "AON_PMC"),
    ("NPU_NTC", "AON_PMC"),
    ("AON_PMC", "NPU_NTC"),
    ("CPU_BIG", "NPU_NTC"),
]
upf_res = lpc.analyze_upf_power_domains(domains, crossings)
report(
    "upf_isolation_shifter_and_breakeven",
    upf_res["breakeven_ms"] == {"CPU_BIG": 1.6, "NPU_NTC": 2.0}
    and upf_res["crossing_rules"][0] == {"src": "CPU_BIG", "dst": "AON_PMC", "isolation": True, "level_shifter": "H2L"}
    and upf_res["crossing_rules"][1] == {"src": "NPU_NTC", "dst": "AON_PMC", "isolation": True, "level_shifter": "L2H"}
    and upf_res["crossing_rules"][2] == {"src": "AON_PMC", "dst": "NPU_NTC", "isolation": False, "level_shifter": "H2L"}
    and upf_res["crossing_rules"][3] == {"src": "CPU_BIG", "dst": "NPU_NTC", "isolation": True, "level_shifter": "H2L"},
    f"breakeven={upf_res['breakeven_ms']} rules={upf_res['crossing_rules']}",
)

# 4. 微凸块与铜对铜混合键合面密度及互连功耗对比验证
ubump_res = lpc.evaluate_3d_chiplet_stack(
    pitch_um=45.0, e_bit_pj=0.35, bw_tbps=8.0,
    layers_bottom_to_top=[
        {"name": "Compute_Bottom", "power_w": 110.0, "r_to_upper_kw": 0.16},
        {"name": "SRAM_Top", "power_w": 15.0, "r_to_upper_kw": 0.0},
    ],
)
hybrid_res = lpc.evaluate_3d_chiplet_stack(
    pitch_um=9.0, e_bit_pj=0.04, bw_tbps=8.0,
    layers_bottom_to_top=[
        {"name": "SRAM_Bottom", "power_w": 15.0, "r_to_upper_kw": 0.10},
        {"name": "Compute_Top", "power_w": 110.0, "r_to_upper_kw": 0.0},
    ],
)
report(
    "microbump_vs_hybrid_bonding_density_power",
    ubump_res["bumps_per_mm2"] == 493.8
    and ubump_res["link_power_w"] == 2.8
    and hybrid_res["bumps_per_mm2"] == 12345.7
    and hybrid_res["link_power_w"] == 0.32,
    f"45um={ubump_res['bumps_per_mm2']}/mm2({ubump_res['link_power_w']}W) "
    f"vs 9um={hybrid_res['bumps_per_mm2']}/mm2({hybrid_res['link_power_w']}W)",
)

# 5. 三维堆叠层序热阻效应验证（高功耗计算裸片贴近顶部散热盖显著降低峰值结温）
report(
    "3d_stack_thermal_ordering",
    ubump_res["peak_temp_c"] == 75.1
    and hybrid_res["peak_temp_c"] == 59.0
    and round(ubump_res["temps_c"]["Compute_Bottom"] - hybrid_res["temps_c"]["Compute_Top"], 2) == 17.6,
    f"compute_bottom_peak={ubump_res['peak_temp_c']}C vs compute_top_peak={hybrid_res['peak_temp_c']}C",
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
