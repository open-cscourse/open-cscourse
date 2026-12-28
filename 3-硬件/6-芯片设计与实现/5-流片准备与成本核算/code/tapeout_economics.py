"""3.6.5 流片准备与成本核算教学示意代码，涵盖扫描链故障测试、晶圆良率经济学、面积预算与 PPA 审计。"""
import math


def simulate_scan_atpg(comb_net, n_ff, test_vectors, faults):
    """模拟扫描链串行移入、单拍捕获与移出流程，统计 ATE 周期数并核算固定型粘连故障覆盖率。"""
    def run_vector(vec, fault=None):
        reg = list(vec)  # SE=1 经过 n_ff 拍串行移入后的内部触发器状态
        return list(comb_net(reg, fault))  # SE=0 施加 1 拍功能时钟捕获组合逻辑输出

    golden_outs = [run_vector(v, None) for v in test_vectors]
    detected = []
    for flt in faults:
        if any(run_vector(v, flt) != g for v, g in zip(test_vectors, golden_outs)):
            detected.append(flt)
    # 流水化移出与下一向量移入重叠，首向量移入 n_ff 拍，每向量捕获 1 拍加移出 n_ff 拍
    ate_cycles = n_ff + len(test_vectors) * (1 + n_ff)
    cov = round(len(detected) / len(faults), 4) if faults else 1.0
    return {"ate_cycles": ate_cycles, "detected_count": len(detected),
            "total_faults": len(faults), "fault_coverage": cov}


def evaluate_wafer_and_chiplet_cost(
    mono_area_mm2, wafer_d_mm=300.0, edge_excl_mm=3.0, wafer_cost_usd=16000.0,
    d0_per_cm2=0.10, alpha=3.0, n_chiplets=4, d2d_overhead=0.08, pkg_extra_usd=28.0,
):
    """核算 300 mm 晶圆总裸片数、负二项式聚类良率，并对比单颗大芯片与多芯粒解耦制造成本。"""
    d_eff = wafer_d_mm - 2.0 * edge_excl_mm

    def die_metrics(area_mm2):
        dpw = int(math.pi * (d_eff / 2.0) ** 2 / area_mm2 - math.pi * d_eff / math.sqrt(2.0 * area_mm2))
        a_cm2 = area_mm2 / 100.0
        y_nb = (1.0 + d0_per_cm2 * a_cm2 / alpha) ** (-alpha)
        y_pois = math.exp(-d0_per_cm2 * a_cm2)
        gdpw = dpw * y_nb
        return {"area_mm2": round(area_mm2, 2), "dpw": dpw, "yield_nb": round(y_nb, 4),
                "yield_poisson": round(y_pois, 4), "gdpw": round(gdpw, 2),
                "good_die_usd": round(wafer_cost_usd / gdpw, 2)}

    mono = die_metrics(mono_area_mm2)
    chiplet_area = (mono_area_mm2 / n_chiplets) * (1.0 + d2d_overhead)
    chip = die_metrics(chiplet_area)
    chiplet_total_usd = round(n_chiplets * chip["good_die_usd"] + pkg_extra_usd, 2)
    saving_ratio = round(1.0 - chiplet_total_usd / mono["good_die_usd"], 4)
    return {"monolithic": mono, "chiplet": chip,
            "chiplet_assembled_usd": chiplet_total_usd, "cost_saving_ratio": saving_ratio}


def compute_nre_breakeven(mpw_nre_usd, mpw_unit_usd, mask_nre_usd, mask_unit_usd):
    """核算多项目晶圆拼车（MPW）与专用全掩膜（Full-Mask）量产流片的盈亏平衡出货量。"""
    breakeven_vol = math.ceil((mask_nre_usd - mpw_nre_usd) / (mpw_unit_usd - mask_unit_usd))
    return {"breakeven_volume": breakeven_vol,
            "unit_at_1k_mask_usd": round(mask_nre_usd / 1000 + mask_unit_usd, 2),
            "unit_at_1m_mask_usd": round(mask_nre_usd / 1_000_000 + mask_unit_usd, 2)}


def budget_die_area(
    kge, nand2_um2, util, sram_mib, bitcell_um2, sram_eff,
    io_pads, pad_pitch_um, pad_ring_h_um, phy_hard_mm2=0.0,
):
    """由等效门数 kGE、SRAM 容量与外围焊盘数核算芯片总面积，并判定焊盘受限或核心受限边界。"""
    logic_raw_mm2 = (kge * 1000.0 * nand2_um2) / 1e6
    logic_placed_mm2 = logic_raw_mm2 / util
    sram_bits = sram_mib * 1024.0 * 1024.0 * 8.0
    sram_macro_mm2 = (sram_bits * bitcell_um2 / sram_eff) / 1e6
    core_req_mm2 = logic_placed_mm2 + sram_macro_mm2 + phy_hard_mm2
    core_edge_from_logic_mm = math.sqrt(core_req_mm2)
    pads_per_side = math.ceil(io_pads / 4.0)
    core_edge_from_pads_mm = (pads_per_side * pad_pitch_um) / 1000.0
    regime = "Pad-limited" if core_edge_from_pads_mm > core_edge_from_logic_mm else "Core-limited"
    die_edge_mm = max(core_edge_from_logic_mm, core_edge_from_pads_mm) + 2.0 * (pad_ring_h_um / 1000.0)
    die_area_mm2 = die_edge_mm ** 2
    return {"logic_placed_mm2": round(logic_placed_mm2, 3), "sram_macro_mm2": round(sram_macro_mm2, 3),
            "sram_share_of_core": round(sram_macro_mm2 / core_req_mm2, 4), "regime": regime,
            "die_edge_mm": round(die_edge_mm, 3), "die_area_mm2": round(die_area_mm2, 3)}


def audit_ppa_fom(
    n_mac, clk_ghz, arch_eff, full_die_mm2, power_w,
    array_only_mm2, lowv_clk_ghz, lowv_power_w, sparsity_claim=2.0,
):
    """按同口径单工作点核算诚实算力、面积效率与能效，并量化跨角拼接与裁剪面积导致的指标虚高倍率。"""
    peak_tops = (2.0 * n_mac * clk_ghz) / 1000.0
    sustained_tops = peak_tops * arch_eff
    honest_tops_per_mm2 = peak_tops / full_die_mm2
    honest_tops_per_w = peak_tops / power_w
    honest_pj_per_op = 1.0 / honest_tops_per_w
    inflated_tops = peak_tops * sparsity_claim
    inflated_tops_per_mm2 = inflated_tops / array_only_mm2
    lowv_peak_tops = (2.0 * n_mac * lowv_clk_ghz) / 1000.0
    inflated_tops_per_w = (lowv_peak_tops * sparsity_claim) / lowv_power_w
    return {"peak_tops": round(peak_tops, 2), "sustained_tops": round(sustained_tops, 2),
            "honest_tops_per_mm2": round(honest_tops_per_mm2, 3),
            "honest_tops_per_w": round(honest_tops_per_w, 3),
            "honest_pj_per_op": round(honest_pj_per_op, 4),
            "area_eff_inflation_x": round(inflated_tops_per_mm2 / honest_tops_per_mm2, 2),
            "energy_eff_inflation_x": round(inflated_tops_per_w / honest_tops_per_w, 2)}
