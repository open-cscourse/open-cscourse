# 芯片设计流程与工艺基础

## 前后端分层契约与流片签核闭环
<!-- 大纲 设计流程与暗硅账本 -->

![](fig/asic_signoff_flow.svg){width=64%}

百亿晶体管芯片单次光刻掩膜费用高达数千万美元且流片后无法热修补硬件连线。工程上通过前端冻结可综合 RTL 与 SDC 约束、后端完成布局布线与多角物理签核的分层契约严防物理失配。

## 登纳德缩放终结与后登纳德暗硅效应

![](fig/dennard_dark_silicon.svg){width=64%}

室温亚阈值摆幅热力学下限阻止阈值电压继续下调，迫使供电电压停滞在 0.70 V 至 0.85 V 平台。晶体管密度翻倍而电压停滞触发百瓦散热功耗墙，令逾七成硅片在任意时刻被迫处于暗硅休眠态。

## 封装热预算与暗硅比例定量核算

::: {.并排 left=55%}
```python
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

| 核算指标（100 mm², 100 W） | 45 nm 基线 | 微缩三代 |
|---|---|---|
| 晶体管总数 | 400 MTr | 3200 MTr |
| 供电电压与主频 | 1.00 V, 2.0 GHz | 0.78 V, 3.2 GHz |
| 全片静态漏电 | 3.20 W | 34.94 W |
| 全开满载动态功耗 | 96.00 W | 280.35 W |
| 瞬时可点亮占比 | 100.00% | 23.21% |
:::

微缩三代后仅静态漏电便占去 34.94 W，剩余 65.06 W 动态余量至多同时点亮 23.21% 有源区。暗硅约束直接推动处理器架构转向多核并行与按需唤醒的领域专用加速器。

## 等高共轨标准单元与 PDK 分层交付
<!-- 大纲 工艺套件与时序选型 -->

![](fig/pdk_stdcell_row.svg){width=64%}

固定轨道行高、站点整数倍宽度以及顶底连续电源地轨，使数百万逻辑门成行紧挨排布时自动贯通供电与底层阱区。晶圆厂通过 `.lib`、`.lef` 与 `.gds` 三层数据库实现电学时序、抽象布局与光刻多边形的解耦。

## 非线性延迟模型 NLDM 二维查表

![](fig/nldm_2d_lookup.svg){width=64%}

真实 CMOS 逻辑门延迟同时取决于前级输入波形的转换时间与本级挂载的连线加引脚总负载电容。`.lib` 库预先浓缩晶体管级仿真为二维网格，将亿门级路径时序分析加速至微秒级双线性插值。

## 二维双线性插值与转换时间级联传播

::: {.并排 left=55%}
```python
    i, u = _find_bracket(slew_axis, in_slew)
    j, v = _find_bracket(load_axis, out_load)
    v00, v01 = table[i][j], table[i][j + 1]
    v10, v11 = table[i + 1][j], table[i + 1][j + 1]
    return (1.0 - u) * (1.0 - v) * v00 + u * (1.0 - v) * v10 + (1.0 - u) * v * v01 + u * v * v11
```

| 链路指标（24 fF 接 8 fF） | 首级 X1 | 首级 X4 |
|---|---|---|
| 首级传播延迟 | 40.88 ps | 19.69 ps |
| 首级输出转换时间 | 53.88 ps | 19.94 ps |
| 次级 X1 延迟 | 29.37 ps | 21.48 ps |
| 两级累计延迟 | 70.25 ps | 41.17 ps |
:::

重扇出不仅拉长本级延迟，还会恶化输出转换时间并放大下一级延迟。高驱动单元同时增大自身输入栅电容，工程上须按逻辑努力逐级放大。

## 三项功耗机制与同外框多阈值选型

![](fig/power_multivt_tradeoff.svg){width=64%}

高阈值 HVT、标准阈值 SVT 与低阈值 LVT 单元仅相差掺杂或栅极功函数层，共享完全重合的 LEF 物理外框与引脚。后端以 HVT 铺设占主体的非关键路径压低静态漏电，仅在关键慢级原位替换为 LVT 收敛频率。

## 关键路径多阈值原位替换算法

::: {.并排 left=55%}
```python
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
```

| 6 级方案（515 ps） | 总延迟 | 静态漏电 |
|---|---|---|
| 全 HVT 基线 | 640.00 ps | 17.00 uW |
| 全 LVT 方案 | 422.40 ps | 476.00 uW |
| 混合阈值方案 | 487.80 ps | 107.00 uW |
:::

贪心升级前三级高敏感慢级后，路径从 640.00 ps 收敛至 487.80 ps。该同外框原位替换免重布线，且比全 LVT 方案节省 77.52% 静态漏电。

## PVT 五角包络与建立保持双端签核
<!-- 大纲 多角签核与立体器件 -->

![](fig/pvt_setup_hold_corners.svg){width=64%}

建立时间防范数据迟到，须在慢速低压角核验，且低压纳米节点因低温阈值电压升高诱发温度反转，必须同时覆盖 -40 °C 极寒慢角。保持时间防范同拍短路径穿透，须在快速高压角核验且与时钟周期完全无关。

## 多工艺角建立与保持裕量定量验证

::: {.并排 left=55%}
```python
    for name, (k_max, k_min, k_pin) in corners.items():
        t_arrival_max = (t_cq_nom + t_comb_max_nom) * k_max
        t_arrival_min = (t_cq_nom + t_comb_min_nom) * k_min
        setup_slack = (clk_period_ps + clk_skew_ps) - (t_arrival_max + t_setup_nom * k_pin)
        hold_slack = t_arrival_min - (t_hold_nom * k_pin + clk_skew_ps)
```

| 签核角 | 800 ps 建/保 | 1000 ps 建/保 |
|---|---|---|
| TT 25 °C | +245.0 / +15.0 | +445.0 / +15.0 |
| SS 125 °C | +4.2 / +67.6 | +204.2 / +67.6 |
| SS -40 °C | -64.6 / +86.2 | +135.4 / +86.2 |
| FF 125 °C | +407.8 / -9.0 | +607.8 / -9.0 |
:::

周期放宽至 1000 ps 后，极寒温度反转慢角的建立裕量由 -64.6 ps 恢复至 +135.4 ps。但高压快角 FF 的 -9.0 ps 保持违例恒定不变，流片前须插延迟缓冲清零。

## 抑制短沟道漏电的立体栅器件演进

![](fig/mosfet_finfet_gaa.svg){width=64%}

为压制 20 nm 以下短沟道漏致势垒降低效应，晶体管从平面单侧栅演进至三面包裹竖直硅鳍的 FinFET，但受整数根硅鳍宽度量子化约束。跨入 2 nm 世代后，四面全环绕叠层纳米片 GAA 恢复连续可变片宽，并配合背面供电网络解耦正面信号布线拥塞。
