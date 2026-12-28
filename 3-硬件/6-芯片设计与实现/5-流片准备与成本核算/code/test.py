"""验证 3.6.5 流片准备与成本核算配套代码与正文一致性 python3 test.py"""
import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import tapeout_economics as te

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 扫描链（Scan Chain）串行移位与 ATPG 固定型粘连故障（Stuck-at Fault）100% 检出验证
def sample_comb(reg, fault=None):
    def wire(name, val):
        return fault[1] if (fault is not None and fault[0] == name) else val

    q0 = wire("q0", reg[0])
    q1 = wire("q1", reg[1])
    q2 = wire("q2", reg[2])
    n_and = wire("n_and", q0 & q1)
    d0 = wire("d0", n_and | q2)
    d1 = wire("d1", q1 ^ q2)
    d2 = wire("d2", 1 - q0)
    return [d0, d1, d2]


all_faults = [
    ("q0", 0), ("q0", 1), ("q1", 0), ("q1", 1), ("q2", 0), ("q2", 1),
    ("n_and", 0), ("n_and", 1), ("d0", 0), ("d0", 1),
    ("d1", 0), ("d1", 1), ("d2", 0), ("d2", 1),
]
atpg_vecs = [(1, 1, 0), (1, 0, 0), (0, 1, 1), (0, 0, 0)]
scan_res = te.simulate_scan_atpg(sample_comb, n_ff=3, test_vectors=atpg_vecs, faults=all_faults)
report(
    "dft_scan_chain_atpg_coverage",
    scan_res["fault_coverage"] == 1.0
    and scan_res["detected_count"] == 14
    and scan_res["ate_cycles"] == 19,
    f"cov={scan_res['fault_coverage']} ({scan_res['detected_count']}/{scan_res['total_faults']}) "
    f"cycles={scan_res['ate_cycles']}",
)

# 2. 300 mm 晶圆 DPW、负二项式聚类良率及 600 mm^2 单芯片对比 4 芯粒（Chiplet）成本优势验证
wafer_res = te.evaluate_wafer_and_chiplet_cost(
    mono_area_mm2=600.0, wafer_d_mm=300.0, edge_excl_mm=3.0, wafer_cost_usd=16000.0,
    d0_per_cm2=0.10, alpha=3.0, n_chiplets=4, d2d_overhead=0.08, pkg_extra_usd=28.0,
)
mono, chip = wafer_res["monolithic"], wafer_res["chiplet"]
report(
    "wafer_yield_and_chiplet_economics",
    mono["dpw"] == 86 and mono["yield_nb"] == 0.5787 and mono["good_die_usd"] == 321.49
    and chip["area_mm2"] == 162.0 and chip["dpw"] == 367 and chip["yield_nb"] == 0.854
    and wafer_res["chiplet_assembled_usd"] == 232.2 and wafer_res["cost_saving_ratio"] == 0.2777,
    f"mono={mono} chiplet={chip} assembled=${wafer_res['chiplet_assembled_usd']} "
    f"save={wafer_res['cost_saving_ratio']*100:.2f}%",
)

# 3. 多项目晶圆拼车（MPW）与专用全掩膜（Full-Mask）NRE 摊薄盈亏平衡点验证
nre_res = te.compute_nre_breakeven(
    mpw_nre_usd=35000.0, mpw_unit_usd=420.0,
    mask_nre_usd=3200000.0, mask_unit_usd=25.0,
)
report(
    "mpw_vs_fullmask_nre_breakeven",
    nre_res["breakeven_volume"] == 8013
    and nre_res["unit_at_1k_mask_usd"] == 3225.0
    and nre_res["unit_at_1m_mask_usd"] == 28.2,
    f"breakeven={nre_res['breakeven_volume']} 1k=${nre_res['unit_at_1k_mask_usd']} "
    f"1M=${nre_res['unit_at_1m_mask_usd']}",
)

# 4. 芯片面积预算，微控制器焊盘受限（Pad-limited）对比 AI 加速器核心受限（Core-limited 且 SRAM 占优）验证
mcu_area = te.budget_die_area(
    kge=120.0, nand2_um2=0.80, util=0.72, sram_mib=0.0625, bitcell_um2=0.12, sram_eff=0.70,
    io_pads=144, pad_pitch_um=55.0, pad_ring_h_um=150.0, phy_hard_mm2=0.05,
)
npu_area = te.budget_die_area(
    kge=25000.0, nand2_um2=0.20, util=0.72, sram_mib=32.0, bitcell_um2=0.038, sram_eff=0.72,
    io_pads=160, pad_pitch_um=50.0, pad_ring_h_um=150.0, phy_hard_mm2=2.80,
)
report(
    "die_area_pad_vs_core_limited_and_sram_share",
    mcu_area["regime"] == "Pad-limited" and mcu_area["die_area_mm2"] == 5.198
    and npu_area["regime"] == "Core-limited" and 0.55 < npu_area["sram_share_of_core"] < 0.65,
    f"MCU={mcu_area} NPU={npu_area}",
)

# 5. 芯片 PPA 与综合品质因数（FoM）诚实单工作点核算及跨角拼接虚高倍率审计验证
ppa_res = te.audit_ppa_fom(
    n_mac=16384, clk_ghz=1.25, arch_eff=0.64, full_die_mm2=25.0, power_w=16.0,
    array_only_mm2=6.25, lowv_clk_ghz=0.40, lowv_power_w=1.60, sparsity_claim=2.0,
)
report(
    "honest_ppa_fom_vs_inflated_claims",
    ppa_res["peak_tops"] == 40.96 and ppa_res["sustained_tops"] == 26.21
    and ppa_res["honest_tops_per_mm2"] == 1.638 and ppa_res["honest_tops_per_w"] == 2.56
    and ppa_res["area_eff_inflation_x"] == 8.0 and ppa_res["energy_eff_inflation_x"] == 6.4,
    f"ppa={ppa_res}",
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
