"""3.6.6 低功耗 SoC 与芯粒集成教学示意模型。"""
import math


def compare_core_vs_dsa_energy(mac_pj=0.8, ooo_ctrl_pj=64.0, ooo_mem_pj=27.2,
                               dsa_ctrl_pj=0.45, dsa_sram_pj=1.05):
    """对比通用乱序核与领域专用加速器完成单次乘加运算的能量分解与每瓦算力。"""
    e_ooo = mac_pj + ooo_ctrl_pj + ooo_mem_pj
    e_dsa = mac_pj + dsa_ctrl_pj + dsa_sram_pj
    return {
        "ooo_total_pj": round(e_ooo, 2),
        "dsa_total_pj": round(e_dsa, 2),
        "ooo_compute_ratio": round(mac_pj / e_ooo, 4),
        "dsa_compute_ratio": round(mac_pj / e_dsa, 4),
        "ooo_gops_per_w": round(1000.0 / e_ooo, 2),
        "dsa_gops_per_w": round(1000.0 / e_dsa, 2),
        "efficiency_gain_x": round(e_ooo / e_dsa, 2),
    }


def find_cmos_mep(vdd_list, v_th=0.35, c_eff_pf=120.0, n_cycles=40,
                  k_freq_ghz=4.2, alpha_exp=1.3, i_leak0_ua=45.0):
    """扫描供电电压并计算动态能量、漏电能量与近阈值最低每操作能量点（MEP）。"""
    u_t, v_dibl = 0.036, 0.45
    curve = []
    for vdd in vdd_list:
        v_ov = u_t * math.log1p(math.exp((vdd - v_th) / u_t))
        f_ghz = k_freq_ghz * (v_ov ** alpha_exp) / vdd
        t_op_ns = n_cycles / f_ghz
        e_dyn_pj = c_eff_pf * (vdd ** 2)
        i_leak_ma = (i_leak0_ua * 1e-3) * math.exp(vdd / v_dibl)
        e_leak_pj = vdd * i_leak_ma * t_op_ns
        curve.append({
            "vdd": round(vdd, 2),
            "f_ghz": round(f_ghz, 4),
            "e_dyn_pj": round(e_dyn_pj, 2),
            "e_leak_pj": round(e_leak_pj, 2),
            "e_total_pj": round(e_dyn_pj + e_leak_pj, 2),
        })
    mep = min(curve, key=lambda pt: pt["e_total_pj"])
    return {"curve": curve, "mep": mep}


def analyze_upf_power_domains(domains, crossings):
    """根据 UPF 电源状态集合推导边界隔离单元、电平转换器需求与断电盈亏平衡时间。"""
    breakeven_ms = {}
    for name, d in domains.items():
        if d["switchable"]:
            saved_mw = d["p_leak_on_mw"] - d["p_leak_off_mw"]
            breakeven_ms[name] = round(d["e_wakeup_uj"] / saved_mw, 2)
    rules = []
    for src, dst in crossings:
        ds, dd = domains[src], domains[dst]
        need_iso = not set(dd["on_states"]).issubset(set(ds["on_states"]))
        if ds["vdd"] < dd["vdd"]:
            shifter = "L2H"
        elif ds["vdd"] > dd["vdd"]:
            shifter = "H2L"
        else:
            shifter = "NONE"
        rules.append({"src": src, "dst": dst, "isolation": need_iso, "level_shifter": shifter})
    return {"breakeven_ms": breakeven_ms, "crossing_rules": rules}


def evaluate_3d_chiplet_stack(pitch_um, e_bit_pj, bw_tbps, layers_bottom_to_top,
                              r_sink_kw=0.18, t_amb_c=35.0):
    """核算三维键合面密度、互连总功耗以及自底向上叠层稳态结温分布。"""
    bumps_per_mm2 = round(1e6 / (pitch_um ** 2), 1)
    link_power_w = round(bw_tbps * 1000.0 * e_bit_pj * 1e-3, 2)
    n = len(layers_bottom_to_top)
    total_p = sum(layer["power_w"] for layer in layers_bottom_to_top)
    temps = [0.0] * n
    temps[n - 1] = t_amb_c + r_sink_kw * total_p
    for k in range(n - 2, -1, -1):
        upward_heat_w = sum(layers_bottom_to_top[i]["power_w"] for i in range(k + 1))
        temps[k] = temps[k + 1] + layers_bottom_to_top[k]["r_to_upper_kw"] * upward_heat_w
    named_temps = {layers_bottom_to_top[i]["name"]: round(temps[i], 2) for i in range(n)}
    return {
        "bumps_per_mm2": bumps_per_mm2,
        "link_power_w": link_power_w,
        "temps_c": named_temps,
        "peak_temp_c": round(max(temps), 2),
    }
