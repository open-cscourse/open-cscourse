# 流片准备与成本核算

## 流片前零违例物理、形式与电学签核

<!-- 大纲 物理签核与可测性设计 -->

![](fig/physical_signoff.svg){width=64%}

DRC 根治天线击穿与抛光凹陷，LVS 与 LEC 锁定版图等价于黄金 RTL。ERC 与电源签核清零闩锁、压降与电迁移违例后放行制版。

## 扫描触发器替换与全芯片移位扫描链

![](fig/scan_chain_dft.svg){width=64%}

综合阶段将普通触发器替换为带多路器的 SDFF 并串联至测试引脚。扫描使能切换功能态与移位态，打通深层节点可控可观测性。

## 粘连故障敏化传播与三步扫描测试

![](fig/atpg_sensitization.svg){width=64%}

ATPG 用反相输入激活粘连节点，借非控制值将差异敏化传至触发器。机台按移入、捕获与流水移出三步节拍高效筛除缺陷裸片。

## 扫描链流水移位与故障覆盖率核算

::: {.并排 left=55%}
```python
    def run_vector(vec, fault=None):
        reg = list(vec)
        return list(comb_net(reg, fault))

    golden_outs = [run_vector(v, None) for v in test_vectors]
    detected = []
```

```python
    ate_cycles = n_ff + len(test_vectors) * (1 + n_ff)
    cov = round(len(detected) / len(faults), 4) if faults else 1.0
    return {"ate_cycles": ate_cycles, "detected_count": len(detected),
            "total_faults": len(faults), "fault_coverage": cov}
```
:::

流水化移出响应同时重叠移入下一向量，大幅压缩测试机台时长。三级扫描链用 4 组向量运行 19 拍，即可检出全部 14 处故障。

## 存储器内建自测试与电子熔丝自修复

![](fig/mbist_repair.svg){width=64%}

片上 MBIST 按全速时钟执行 March C- 读写遍历，定位粘连与耦合坏位。探针台烧写电子熔丝后，上电硬件透明启用冗余行列修复良率。

## 晶圆边缘切割损耗与负二项良率定律

<!-- 大纲 晶圆良率与流片经济学 -->

![](fig/wafer_dpw_yield.svg){width=64%}

300 mm 晶圆扣除边缘禁区与残缺废片后，面积翻倍直接令切出数减半。叠加负二项聚类良率衰减后，600 mm² 大芯片单晶圆良片不足 50 颗。

## 掩膜摊销平衡点与多芯粒解耦成本拐点

![](fig/nre_chiplet_cost.svg){width=64%}

MPW 拼车压低原型门槛，出货越过 8013 颗拐点后转全掩膜摊薄单价。600 mm² 芯片拆为 4 颗 162 mm² 芯粒后良率达 85.40%，净省 27.8%。

## 晶圆良率与四芯粒解耦成本定量核算

::: {.并排 left=55%}
```python
        a_cm2 = area_mm2 / 100.0
        y_nb = (1.0 + d0_per_cm2 * a_cm2 / alpha) ** (-alpha)
        y_pois = math.exp(-d0_per_cm2 * a_cm2)
        gdpw = dpw * y_nb
```

```python
    mono = die_metrics(mono_area_mm2)
    chiplet_area = (mono_area_mm2 / n_chiplets) * (1.0 + d2d_overhead)
    chip = die_metrics(chiplet_area)
    chiplet_total_usd = round(n_chiplets * chip["good_die_usd"] + pkg_extra_usd, 2)
```
:::

单颗良片成本随面积超线性陡增，面积放大 8 倍时硅成本跃升 15.47 倍。芯粒化以 8% 互连开销与封装增量为代价，突破单掩膜曝光极限。

## 焊盘受限边界与片上存储面积主导

<!-- 大纲 面积预算与诚实能效评估 -->

![](fig/die_area_budget.svg){width=64%}

逻辑按 NAND2_X1 折算等效门数并除以 72% 利用率，预留缓冲与绕线空间。先进节点 6T SRAM 微缩趋缓，令片上缓存常占核心过半面积。

## 裸片面积预算与几何受限边界判定

::: {.并排 left=55%}
```python
    logic_raw_mm2 = (kge * 1000.0 * nand2_um2) / 1e6
    logic_placed_mm2 = logic_raw_mm2 / util
    sram_bits = sram_mib * 1024.0 * 1024.0 * 8.0
    sram_macro_mm2 = (sram_bits * bitcell_um2 / sram_eff) / 1e6
    core_req_mm2 = logic_placed_mm2 + sram_macro_mm2 + phy_hard_mm2
```

```python
    pads_per_side = math.ceil(io_pads / 4.0)
    core_edge_from_pads_mm = (pads_per_side * pad_pitch_um) / 1000.0
    regime = "Pad-limited" if core_edge_from_pads_mm > core_edge_from_logic_mm else "Core-limited"
```
:::

裸片边长取焊盘周长与核心边长较大者，144 引脚微控制器呈焊盘受限。集成 32 MiB 缓存的张量加速器呈核心受限，存储占核心达 59.25%。

## 单工作点品质因数核算与虚高指标审计

::: {.并排 left=55%}
```python
    peak_tops = (2.0 * n_mac * clk_ghz) / 1000.0
    sustained_tops = peak_tops * arch_eff
    honest_tops_per_mm2 = peak_tops / full_die_mm2
    honest_tops_per_w = peak_tops / power_w
    honest_pj_per_op = 1.0 / honest_tops_per_w
```

```python
    inflated_tops = peak_tops * sparsity_claim
    inflated_tops_per_mm2 = inflated_tops / array_only_mm2
    lowv_peak_tops = (2.0 * n_mac * lowv_clk_ghz) / 1000.0
    inflated_tops_per_w = (lowv_peak_tops * sparsity_claim) / lowv_power_w
```
:::

标称工作点下稠密 INT8 真实面积效率 1.638 TOPS/mm²、整片能效 2.56 TOPS/W。工程审计须剔除裁剪面积的 8.0 倍虚高与跨角拼接的 6.4 倍水分。
