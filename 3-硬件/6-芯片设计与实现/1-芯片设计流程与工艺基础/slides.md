# 芯片设计流程与工艺基础

## 本节逻辑脉络与核心工程问题

<!-- 大纲 设计流程与暗硅定律 -->

![](fig/roadmap.svg){width=74%}

十亿晶体管芯片依托前后端签核流水线与晶圆厂工艺契约落地。本节依次剖析暗硅定律、标准单元时序库、多阈值选型与多工艺角签核。

## 芯片前后端闭环与后登纳德暗硅效应

![](fig/flow_and_scaling.svg){width=67%}

前端锁定布尔功能与约束，后端完成物理布局布线与签核；亚阈值漏电钳制供电电压下探，令百瓦热预算下逾七成硅片被迫暗硅化。

## 封装热预算与暗硅比例定量核算

```python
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
```

集成度增至 `32 亿` 晶体管且供电停于 `0.78 V` 时，静态漏电占去 `34.94 W`，`100 W` 热预算仅够点亮 `23.21%` 有源区。

## 等高共轨标准单元与 NLDM 二维时序表

<!-- 大纲 工艺包与标准单元库 -->

![](fig/pdk_stdcell_nldm.svg){width=68%}

固定行高与连续电源地轨支撑百万逻辑门无缝成行拼接；`.lib` 二维表以输入转换时间和输出负载电容双线性插值替代晶体管微分仿真。

## NLDM 二维双线性插值与转换时间传播

::: {.并排 left=50%}
```python
def nldm_lookup_2d(slew_axis, load_axis, table, in_slew, out_load):
    """按 Liberty (.lib) NLDM 二维查找表对输入转换时间与输出负载电容执行双线性插值。"""
    i, u = _find_bracket(slew_axis, in_slew)
    j, v = _find_bracket(load_axis, out_load)
    v00, v01 = table[i][j], table[i][j + 1]
    v10, v11 = table[i + 1][j], table[i + 1][j + 1]
    return (1.0 - u) * (1.0 - v) * v00 + u * (1.0 - v) * v10 + (1.0 - u) * v * v01 + u * v * v11
```

```python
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
```
:::

重扇出负载不仅拉长本级延迟，还会恶化输出转换时间并传导放大下一级单元的传播延迟。

## 驱动强度权衡与同外框多阈值选型

<!-- 大纲 驱动分档与多阈值选型 -->

![](fig/multivt_ppa.svg){width=68%}

并联沟道指提升扇出驱动同时成倍放大输入栅电容；同外框 `HVT`、`SVT` 与 `LVT` 单元支持布线后零扰动原位替换以兼顾高频与低漏电。

## 多阈值电压关键路径零面积扰动优化

::: {.并排 left=46%}
```python
def optimize_path_multivt(base_delays_ps, base_leak_uw, target_delay_ps,
                          vt_catalog=None):
    """以全 HVT 为低漏电基线，按单位新增漏电换取的最大延迟收益贪心替换为 SVT/LVT。"""
    cat = vt_catalog or DEFAULT_VT_CATALOG
    order = ["HVT", "SVT", "LVT"]
    tiers = [0] * len(base_delays_ps)

    def cur_delay():
        return sum(d * cat[order[t]][0] for d, t in zip(base_delays_ps, tiers))
```

```python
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
```
:::

仅将窄沟道高敏感慢级升级为 `LVT` 即可将 `640 ps` 路径收敛至 `487.8 ps`，比全 `LVT` 节省 `77.52%` 静态漏电。

## PVT 多工艺角双端签核与立体栅器件

<!-- 大纲 工艺角签核与立体器件 -->

![](fig/pvt_and_devices.svg){width=67%}

建立时间查慢速低压角（含低温温度反转角），保持时间查快速高压角且降频不可救；器件从平面单栅演进至三面栅 FinFET 与四面栅 GAA。

## 多工艺角建立与保持时间裕量核算

```python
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
```

周期从 `800 ps` 放宽至 `1000 ps` 可消除 `-40°C` 慢角建立违例，但 `FF` 快角 `-9.0 ps` 保持违例恒定不变，须插延迟缓冲修复。
