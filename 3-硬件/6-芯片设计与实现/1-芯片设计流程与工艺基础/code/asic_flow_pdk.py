"""3.6.1 芯片设计流程与工艺基础配套教学示意模型。

涵盖后登纳德时代暗硅功耗预算核算、Liberty (.lib) 非线性延迟模型（NLDM）二维双线性插值、
多阈值电压（HVT/SVT/LVT）零面积扰动时序漏电权衡优化，以及多工艺角（PVT）建立/保持时间签核。
"""

# 标准单元多阈值电压（Multi-Vt）归一化特征目录，每项为 (延迟缩放系数, 亚阈值漏电倍数)
DEFAULT_VT_CATALOG = {
    "HVT": (1.00, 1.0),
    "SVT": (0.82, 5.5),
    "LVT": (0.66, 28.0),
}


def analyze_scaling_budget(area_mm2, base_density_mtr_mm2, area_scale,
                           freq_ghz, vdd, c_eff_pf_per_mtr, i_leak_ma_per_mtr, tdp_w):
    """核算芯片封装热设计功耗（TDP）约束下的静态漏电、满载动态功耗与暗硅（Dark Silicon）比例。"""
    total_mtr = area_mm2 * base_density_mtr_mm2 * area_scale
    p_leak_w = total_mtr * i_leak_ma_per_mtr * 1e-3 * vdd
    p_dyn_full_w = total_mtr * (c_eff_pf_per_mtr * 1e-3 * (vdd ** 2) * freq_ghz)
    dyn_headroom_w = max(0.0, tdp_w - p_leak_w)
    active_ratio = min(1.0, dyn_headroom_w / p_dyn_full_w)
    return {
        "total_mtr": round(total_mtr, 1), "p_leak_w": round(p_leak_w, 2),
        "p_dyn_full_w": round(p_dyn_full_w, 2), "active_ratio": round(active_ratio, 4),
        "dark_ratio": round(1.0 - active_ratio, 4),
    }


def _find_bracket(axis, val):
    """在单调递增坐标轴上定位插值区间下标与归一化权重。"""
    if val <= axis[0]:
        return 0, 0.0
    if val >= axis[-1]:
        return len(axis) - 2, 1.0
    for idx in range(len(axis) - 1):
        if axis[idx] <= val <= axis[idx + 1]:
            weight = (val - axis[idx]) / (axis[idx + 1] - axis[idx])
            return idx, weight
    return len(axis) - 2, 1.0


def nldm_lookup_2d(slew_axis, load_axis, table, in_slew, out_load):
    """按 Liberty (.lib) NLDM 二维查找表对输入转换时间与输出负载电容执行双线性插值。"""
    i, u = _find_bracket(slew_axis, in_slew)
    j, v = _find_bracket(load_axis, out_load)
    v00, v01 = table[i][j], table[i][j + 1]
    v10, v11 = table[i + 1][j], table[i + 1][j + 1]
    return (1.0 - u) * (1.0 - v) * v00 + u * (1.0 - v) * v10 + (1.0 - u) * v * v01 + u * v * v11


def propagate_nldm_chain(slew_axis, load_axis, stages, init_slew_ps):
    """沿多级标准单元链路逐级传播输出转换时间（Output Slew）并累加单元传播延迟。"""
    cur_slew = init_slew_ps
    total_delay = 0.0
    stage_trace = []
    for delay_tbl, slew_tbl, c_load_ff in stages:
        d_ps = nldm_lookup_2d(slew_axis, load_axis, delay_tbl, cur_slew, c_load_ff)
        cur_slew = nldm_lookup_2d(slew_axis, load_axis, slew_tbl, cur_slew, c_load_ff)
        total_delay += d_ps
        stage_trace.append((round(d_ps, 2), round(cur_slew, 2)))
    return round(total_delay, 2), round(cur_slew, 2), stage_trace


def optimize_path_multivt(base_delays_ps, base_leak_uw, target_delay_ps,
                          vt_catalog=None):
    """以全 HVT 为低漏电基线，按单位新增漏电换取的最大延迟收益贪心替换为 SVT/LVT。"""
    cat = vt_catalog or DEFAULT_VT_CATALOG
    order = ["HVT", "SVT", "LVT"]
    tiers = [0] * len(base_delays_ps)

    def cur_delay():
        return sum(d * cat[order[t]][0] for d, t in zip(base_delays_ps, tiers))

    while cur_delay() > target_delay_ps:
        best_idx, best_eff = -1, -1.0
        for idx, t in enumerate(tiers):
            if t + 1 >= len(order):
                continue
            d_cur, l_cur = cat[order[t]]
            d_nxt, l_nxt = cat[order[t + 1]]
            saved_ps = base_delays_ps[idx] * (d_cur - d_nxt)
            extra_uw = base_leak_uw[idx] * (l_nxt - l_cur)
            eff = saved_ps / extra_uw
            if eff > best_eff:
                best_idx, best_eff = idx, eff
        if best_idx < 0:
            break
        tiers[best_idx] += 1

    choices = [order[t] for t in tiers]
    total_leak = sum(l * cat[c][1] for l, c in zip(base_leak_uw, choices))
    return {
        "choices": choices, "delay_ps": round(cur_delay(), 2),
        "leak_uw": round(total_leak, 2), "met": cur_delay() <= target_delay_ps,
    }


def verify_pvt_corners(t_cq_nom, t_comb_max_nom, t_comb_min_nom,
                       t_setup_nom, t_hold_nom, clk_period_ps, clk_skew_ps, corners):
    """在多工艺、电压与温度（PVT）角下并行核算建立时间裕量与保持时间裕量。"""
    report_map = {}
    for name, (k_max, k_min, k_pin) in corners.items():
        t_arrival_max = (t_cq_nom + t_comb_max_nom) * k_max
        t_arrival_min = (t_cq_nom + t_comb_min_nom) * k_min
        setup_slack = (clk_period_ps + clk_skew_ps) - (t_arrival_max + t_setup_nom * k_pin)
        hold_slack = t_arrival_min - (t_hold_nom * k_pin + clk_skew_ps)
        report_map[name] = {
            "setup_slack_ps": round(setup_slack, 2),
            "hold_slack_ps": round(hold_slack, 2),
            "setup_ok": setup_slack >= 0.0,
            "hold_ok": hold_slack >= 0.0,
        }
    return report_map
