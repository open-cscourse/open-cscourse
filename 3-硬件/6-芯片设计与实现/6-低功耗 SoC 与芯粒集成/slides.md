# 低功耗 SoC 与芯粒集成

## 异构 SoC 集群互连与专用加速能效
<!-- 大纲 异构加速与近阈值电路 -->

![](fig/hetero_soc_dsa.svg){width=64%}

大小核按线程特征分工，CHI 与 AXI 互连汇入共享系统级缓存 SLC。以数皮焦片上交接替代片外访存，可削减四至六成 DRAM 功耗。

## 通用乱序核与专用加速器能量账本

::: {.并排 left=55%}
```python
    e_ooo = mac_pj + ooo_ctrl_pj + ooo_mem_pj
    e_dsa = mac_pj + dsa_ctrl_pj + dsa_sram_pj
    return {
        "ooo_total_pj": round(e_ooo, 2),
        "dsa_total_pj": round(e_dsa, 2),
        "ooo_compute_ratio": round(mac_pj / e_ooo, 4),
        "dsa_compute_ratio": round(mac_pj / e_dsa, 4),
```

| 指标 | 通用乱序核 | 专用加速器 |
|---|---|---|
| 单次总能耗 | 92.0 pJ | 2.30 pJ |
| 算术有效比 | 0.87% | 34.78% |
| 每瓦算力 | 10.87 | 434.78 |
:::

单次 16 位乘加算术仅耗 0.8 pJ，通用核却需付 91.2 pJ 控制缓存税。专用加速器靠宽阵列摊销与脉动直连压至 2.3 pJ，能效提升 40 倍。

## 多级门控时钟、DVFS 与近阈值最低能量点

![](fig/dvfs_ntc_mep.svg){width=64%}

多级门控时钟截断空闲翻转，动态调频调压令动态能耗按电压平方律下降。跌破阈值后周期剧增致漏电反超，最低能量点落在近阈值区间。

## 电压扫描定位近阈值最低每操作能量点

::: {.并排 left=55%}
```python
    for vdd in vdd_list:
        v_ov = u_t * math.log1p(math.exp((vdd - v_th) / u_t))
        f_ghz = k_freq_ghz * (v_ov ** alpha_exp) / vdd
        t_op_ns = n_cycles / f_ghz
        e_dyn_pj = c_eff_pf * (vdd ** 2)
        i_leak_ma = (i_leak0_ua * 1e-3) * math.exp(vdd / v_dibl)
        e_leak_pj = vdd * i_leak_ma * t_op_ns
```

| 电压档位 | 动态项 | 漏电项 | 总能量 |
|---|---|---|---|
| 0.90 V | 97.20 | 5.58 | 102.78 pJ |
| 0.40 V | 19.20 | 6.75 | 25.95 pJ |
| 0.30 V | 10.80 | 39.88 | 50.68 pJ |
:::

电压降至 0.40 V 近阈值点时总能量达 25.95 pJ，较标称态省能 74.8%。再降至 0.30 V 会令漏电积分升至 39.88 pJ 并引发总能量反弹。

## 电源门控头开关管、保持与边界隔离
<!-- 大纲 多电源域与系统功耗闭环 -->

![](fig/power_gating_cells.svg){width=64%}

高阈值 PMOS 头开关菊花链切断虚拟轨，消除休眠域逾 95% 静态漏电。保持触发器原地锁存关键状态，常开隔离单元钳位输出防直通电流。

## 多电压域电平转换与软硬件休眠状态机

![](fig/upf_sleep_fsm.svg){width=64%}

跨压边界依 UPF 状态表插入电平转换器，防止低压驱高压 PMOS 漏电。空闲逾盈亏平衡阈值时，系统经四步安全握手递进至深度断电态。

## 跨电源域边界规则与断电盈亏平衡核算

::: {.并排 left=55%}
```python
    for src, dst in crossings:
        ds, dd = domains[src], domains[dst]
        need_iso = not set(dd["on_states"]).issubset(set(ds["on_states"]))
        if ds["vdd"] < dd["vdd"]:
            shifter = "L2H"
        elif ds["vdd"] > dd["vdd"]:
            shifter = "H2L"
```

| 跨域路径 | 隔离 | 电平转换 |
|---|---|---|
| 0.90 V → 0.75 V | 必插 | 降压 |
| 0.50 V → 0.75 V | 必插 | 升压 |
| 0.75 V → 0.50 V | 免插 | 降压 |
:::

大核域与近阈值域空闲须分别逾 1.6 ms 与 2.0 ms 方抵消唤醒耗能。宿域活跃集合非源域子集时必插隔离单元，常开控制线仅需降压转换。

## 光刻视场上限与多芯粒切分良率曲线
<!-- 大纲 芯粒封装与开放互连栈 -->

![](fig/reticle_chiplet_yield.svg){width=64%}

光刻视场将单片连续面积封顶于约 858 平方毫米，大裸片遇缺陷即全损。拆分为多颗小芯粒可局部隔离随机缺陷，使单粒良率维持七成以上。

## 2D、2.5D 硅中介层与 3D 混合键合谱系

![](fig/packaging_2d_25d_3d.svg){width=64%}

2.5D CoWoS 借亚微米重布线硅中介层高密连接计算芯粒与 HBM 堆栈。3D 铜对铜混合键合将间距推至 9 微米，能耗低至 0.04 pJ/bit。

## 异构工艺解耦集成与开放 UCIe 协议栈

![](fig/ucie_hetero_stack.svg){width=64%}

异构工艺解耦把核心数字逻辑留在先进节点，将 I/O 与大缓存剥离至成熟节点。开放 UCIe 经带车道修复的物理层与 CXL 协议层实现跨厂互联。

## 三维键合面密度与叠层热阻温升核算

::: {.并排 left=55%}
```python
    bumps_per_mm2 = round(1e6 / (pitch_um ** 2), 1)
    link_power_w = round(bw_tbps * 1000.0 * e_bit_pj * 1e-3, 2)
    n = len(layers_bottom_to_top)
    total_p = sum(layer["power_w"] for layer in layers_bottom_to_top)
    temps = [0.0] * n
    temps[n - 1] = t_amb_c + r_sink_kw * total_p
```

| 叠层方案 | 面密度 | 互连功耗 | 峰值结温 |
|---|---|---|---|
| 45 um（核置底） | 493.8 | 2.80 W | 75.1 ℃ |
| 9 um（核置顶） | 12345.7 | 0.32 W | 59.0 ℃ |
:::

9 微米混合键合使密度增 25 倍，8 Tbps 跨层互连功耗压降至 0.32 W。将 110 W 计算芯粒置顶直贴散热盖，可使峰值结温降至 59.0 ℃。
