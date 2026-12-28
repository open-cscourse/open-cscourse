# 流片准备与成本核算

## 本节逻辑脉络与流片核心追问

<!-- 大纲 物理签核与可测性 -->

![](fig/roadmap.svg){width=74%}

版图移交制版前须清零物理、逻辑、电学与可测试性盲区，并定量核算晶圆良率成本、面积构成与同口径诚实能效指标。

## 流片前零违例签核与可测试性设计

![](fig/signoff_and_dft.svg){width=66%}

`DRC / LVS / LEC / ERC` 确保版图可制造且等价于黄金 `RTL`，扫描链 `SDFF` 与 `MBIST` 赋能晶圆探针台筛除物理缺陷裸片。

## 扫描链串行移位与粘连故障覆盖模拟

::: {.并排 left=50%}
```python
def simulate_scan_atpg(comb_net, n_ff, test_vectors, faults):
    """模拟扫描链串行移入、单拍捕获与移出流程，统计 ATE 周期数并核算固定型粘连故障覆盖率。"""
    def run_vector(vec, fault=None):
        reg = list(vec)  # SE=1 经过 n_ff 拍串行移入后的内部触发器状态
        return list(comb_net(reg, fault))  # SE=0 施加 1 拍功能时钟捕获组合逻辑输出

    golden_outs = [run_vector(v, None) for v in test_vectors]
    detected = []
```

```python
    for flt in faults:
        if any(run_vector(v, flt) != g for v, g in zip(test_vectors, golden_outs)):
            detected.append(flt)
    # 流水化移出与下一向量移入重叠，首向量移入 n_ff 拍，每向量捕获 1 拍加移出 n_ff 拍
    ate_cycles = n_ff + len(test_vectors) * (1 + n_ff)
    cov = round(len(detected) / len(faults), 4) if faults else 1.0
    return {"ate_cycles": ate_cycles, "detected_count": len(detected),
            "total_faults": len(faults), "fault_coverage": cov}
```
:::

`3` 级扫描链通过 `4` 组 `ATPG` 向量流水化运行 `19` 拍时钟，即可 `100%` 检出全部 `14` 处内部固定型粘连故障。

## 晶圆切割几何、良率定律与流片经济

<!-- 大纲 晶圆良率与流片经济 -->

![](fig/wafer_yield_economics.svg){width=66%}

`MPW` 拼车分摊昂贵光刻掩膜 `NRE`；大芯片面积翻倍同时遭遇切出数减半与负二项式良率滑坡双重惩罚，驱动多芯粒解耦。

## 大芯片超线性成本与四芯粒解耦核算

::: {.并排 left=51%}
```python
    def die_metrics(area_mm2):
        dpw = int(math.pi * (d_eff / 2.0) ** 2 / area_mm2 - math.pi * d_eff / math.sqrt(2.0 * area_mm2))
        a_cm2 = area_mm2 / 100.0
        y_nb = (1.0 + d0_per_cm2 * a_cm2 / alpha) ** (-alpha)
        y_pois = math.exp(-d0_per_cm2 * a_cm2)
        gdpw = dpw * y_nb
        return {"area_mm2": round(area_mm2, 2), "dpw": dpw, "yield_nb": round(y_nb, 4),
                "yield_poisson": round(y_pois, 4), "gdpw": round(gdpw, 2),
                "good_die_usd": round(wafer_cost_usd / gdpw, 2)}
```

```python
    mono = die_metrics(mono_area_mm2)
    chiplet_area = (mono_area_mm2 / n_chiplets) * (1.0 + d2d_overhead)
    chip = die_metrics(chiplet_area)
    chiplet_total_usd = round(n_chiplets * chip["good_die_usd"] + pkg_extra_usd, 2)
    saving_ratio = round(1.0 - chiplet_total_usd / mono["good_die_usd"], 4)
    return {"monolithic": mono, "chiplet": chip,
            "chiplet_assembled_usd": chiplet_total_usd, "cost_saving_ratio": saving_ratio}
```
:::

`600 mm²` 单芯片拆为 `4` 颗 `162 mm²` 芯粒后良率由 `57.87%` 升至 `85.40%`，含封装费仍净省 `27.77%`。

## 焊盘受限边界、等效门数与存储主导

<!-- 大纲 面积预算与诚实能效 -->

![](fig/die_area_budget.svg){width=66%}

逻辑面积以 `NAND2_X1` 折算 `kGE` 并除以 `65%` 至 `80%` 利用率；`6T SRAM` 微缩放缓令片上缓存常占核心面积过半。

## 裸片面积预算与受限形态自动判定

::: {.并排 left=50%}
```python
    logic_raw_mm2 = (kge * 1000.0 * nand2_um2) / 1e6
    logic_placed_mm2 = logic_raw_mm2 / util
    sram_bits = sram_mib * 1024.0 * 1024.0 * 8.0
    sram_macro_mm2 = (sram_bits * bitcell_um2 / sram_eff) / 1e6
    core_req_mm2 = logic_placed_mm2 + sram_macro_mm2 + phy_hard_mm2
    core_edge_from_logic_mm = math.sqrt(core_req_mm2)
    pads_per_side = math.ceil(io_pads / 4.0)
    core_edge_from_pads_mm = (pads_per_side * pad_pitch_um) / 1000.0
```

```python
    regime = "Pad-limited" if core_edge_from_pads_mm > core_edge_from_logic_mm else "Core-limited"
    die_edge_mm = max(core_edge_from_logic_mm, core_edge_from_pads_mm) + 2.0 * (pad_ring_h_um / 1000.0)
    die_area_mm2 = die_edge_mm ** 2
    return {"logic_placed_mm2": round(logic_placed_mm2, 3), "sram_macro_mm2": round(sram_macro_mm2, 3),
            "sram_share_of_core": round(sram_macro_mm2 / core_req_mm2, 4), "regime": regime,
            "die_edge_mm": round(die_edge_mm, 3), "die_area_mm2": round(die_area_mm2, 3)}
```
:::

`144` 焊盘微控制器受引脚周长制约呈焊盘受限（`5.198 mm²`），`AI NPU` 则呈核心受限且 `SRAM` 占核心 `59.25%`。

## 拆解宣传陷阱与同口径诚实评估规范

![](fig/ppa_fom_audit.svg){width=65%}

混报稀疏低位宽、仅除裸乘加阵列面积与跨高低压角拼接令指标虚高 `6` 至 `8` 倍，工程评估须锁定同工艺全片面积单工作点。

## 单工作点品质因数核算与虚高倍率审计

::: {.并排 left=48%}
```python
    peak_tops = (2.0 * n_mac * clk_ghz) / 1000.0
    sustained_tops = peak_tops * arch_eff
    honest_tops_per_mm2 = peak_tops / full_die_mm2
    honest_tops_per_w = peak_tops / power_w
    honest_pj_per_op = 1.0 / honest_tops_per_w
    inflated_tops = peak_tops * sparsity_claim
    inflated_tops_per_mm2 = inflated_tops / array_only_mm2
    lowv_peak_tops = (2.0 * n_mac * lowv_clk_ghz) / 1000.0
    inflated_tops_per_w = (lowv_peak_tops * sparsity_claim) / lowv_power_w
```

```python
    return {"peak_tops": round(peak_tops, 2), "sustained_tops": round(sustained_tops, 2),
            "honest_tops_per_mm2": round(honest_tops_per_mm2, 3),
            "honest_tops_per_w": round(honest_tops_per_w, 3),
            "honest_pj_per_op": round(honest_pj_per_op, 4),
            "area_eff_inflation_x": round(inflated_tops_per_mm2 / honest_tops_per_mm2, 2),
            "energy_eff_inflation_x": round(inflated_tops_per_w / honest_tops_per_w, 2)}
```
:::

单工作点稠密 `INT8` 真实能效 `2.56 TOPS/W`（`0.3906 pJ/op`），审计揭穿裁剪面积 `8.0` 倍与跨角拼接 `6.4` 倍水分。
