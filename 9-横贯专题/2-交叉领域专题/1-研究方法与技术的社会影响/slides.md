# 研究方法与技术的社会影响

## 跨层定量设计与多保真度建模谱系
<!-- 大纲 跨层设计与实证研究 -->

![](fig/sim_modeling_tradeoff.svg){width=54%}

非瓶颈层局部优化受阿姆达尔定律封顶；跨层协同联动算法、存储与硬件，并依托五级建模谱系与物理综合闭合核算面积、功耗与尾延迟代价。

## SimPoint 基本块频次向量相位采样实现

::: {.并排 left=56%}
```python
    simpoints: list[int] = []
    est_cpi = 0.0
    for c in range(k_clusters):
        member_ids = [i for i in range(m) if labels[i] == c]
        if not member_ids:
            continue
        rep_id = min(member_ids, key=lambda i: _l1_dist(norm_bbvs[i], centers[c]))
        weight = len(member_ids) / m
        simpoints.append(rep_id)
        est_cpi += weight * interval_cpis[rep_id]

    true_cpi = sum(interval_cpis) / m
    rel_error = abs(est_cpi - true_cpi) / true_cpi
    sim_speedup = m / (len(simpoints) * (1.0 + warmup_factor))
```

- 按每段 $10^8$ 指令统计归一化 BBV 做 $\ell_1$ 聚类
- 仅对 4 个代表性采样点配预热区间做周期级模拟
- 千亿指令模拟耗时从 5.79 天降至 1.11 小时（125 倍提速），CPI 相对误差仅 0.011%
:::

## 实证研究闭环与效度威胁核验

![](fig/research_method_loop.svg){width=54%}

严谨实证研究始于实测瓶颈提出可证伪假设，借同等调优强基线、正交消融、失效拐点扫描与锁频绑核制品排查效度威胁，并接受同行评审五道关口核验。

## 稻草人基线拆解与正交因子消融归因

::: {.并排 left=56%}
```python
    tuned_ms = factorial_ms[zero_cfg]
    full_ms = factorial_ms[full_cfg]
    apparent_speedup = strawman_ms / full_ms
    strawman_inflation = strawman_ms / tuned_ms
    true_speedup = tuned_ms / full_ms

    single_on_speedups: list[float] = []
    leave_one_out_speedups: list[float] = []
    prod_single = 1.0
    for j in range(k):
        only_j = tuple(1 if idx == j else 0 for idx in range(k))
        drop_j = tuple(0 if idx == j else 1 for idx in range(k))
        s_on = tuned_ms / factorial_ms[only_j]
        s_loo = factorial_ms[drop_j] / full_ms
        single_on_speedups.append(s_on)
        leave_one_out_speedups.append(s_loo)
        prod_single *= s_on
```

- 未调优单线程对照组（960 ms）制造 96 倍表观加速，其中 12 倍为基线泡沫
- 相对同等调优公平基线（80 ms）真实加速 8.0 倍
- 完整 $2^3$ 因子消融分离出 1.60 倍跨层正向协同增益
:::

## 数据中心能效水效与全生命周期碳账
<!-- 大纲 算力碳账与杰文斯反弹 -->

![](fig/carbon_footprint_pue.svg){width=54%}

机房以 PUE、WUE 与 CUE 衡量电水碳效率；高绿电下晶圆与 HBM 隐含制造碳占比超四成，延寿至 5 年可降年均碳排 16.4%，提前换代须跨过碳回收期。

## 算力扩张中的杰文斯悖论与弹性反弹

![](fig/jevons_rebound_curve.svg){width=54%}

单任务能效提升 $\gamma$ 倍压低边际成本并触发需求扩张 $\gamma^{\varepsilon}$ 倍，当 $\varepsilon > 1$ 时稳态总能耗按 $\gamma^{\varepsilon - 1}$ 净增长，能效优化须协同绿电直供与负载治理。

## 碳回收期与杰文斯反弹联合核算实现

::: {.并排 left=58%}
```python
    annual_op_kg = it_power_kw * pue * hours_per_year * grid_kg_per_kwh
    total_op_kg = annual_op_kg * lifetime_years
    total_lifecycle_kg = embodied_kg + total_op_kg
    annualized_kg = total_lifecycle_kg / lifetime_years
    embodied_share = embodied_kg / total_lifecycle_kg

    payback_years = math.inf
    if eff_gain > 1.0 and new_embodied_kg > 0.0:
        annual_saved_op_kg = annual_op_kg * (1.0 - 1.0 / eff_gain)
        if annual_saved_op_kg > 0.0:
            payback_years = new_embodied_kg / annual_saved_op_kg

    demand_ratio = math.pow(eff_gain, demand_elasticity)
    rebound_energy_ratio = math.pow(eff_gain, demand_elasticity - 1.0)
```

- 万卡高绿电集群（$I_{\text{grid}} = 0.08$）单机 3 年隐含碳占 41.1%
- 10 倍能效新卡强行换代需 2.45 年才抵消制造碳债务
- 若需求弹性 $\varepsilon = 1.35$，需求增 22.39 倍、总电耗反增 2.24 倍
:::

## 算法公平性判据与不可兼得定理
<!-- 大纲 算法公平与模型治理 -->

![](fig/fairness_impossibility.svg){width=54%}

当两群体基础阳性率 $\pi_A \ne \pi_B$ 且分类器非完美时，Chouldechova 恒等式决定了预测校准性（PPV 相等）与均等赔率（FPR、FNR 相等）无法同时成立。

## Chouldechova 恒等式混淆率审计实现

::: {.并排 left=58%}
```python
def _group_rates(counts: tuple[int, int, int, int]) -> dict[str, float]:
    tp, fp, tn, fn = counts
    total = tp + fp + tn + fn
    if min(counts) < 0 or total == 0 or (tp + fn) == 0 or (fp + tn) == 0 or (tp + fp) == 0:
        raise ValueError("混淆矩阵计数须非负且正负样本与预测正例均非空")
    pi = (tp + fn) / total
    ppv = tp / (tp + fp)
    fpr = fp / (fp + tn)
    fnr = fn / (tp + fn)
    chouldechova_rhs = (pi / (1.0 - pi)) * ((1.0 - ppv) / ppv) * (1.0 - fnr)
    return {
        "base_rate": pi,
        "ppv": ppv,
        "fpr": fpr,
        "fnr": fnr,
        "identity_residual": abs(fpr - chouldechova_rhs),
    }
```

- 群体 A（$\pi_A = 0.50$）与 B（$\pi_B = 0.25$）保持 PPV 均为 0.75、FNR 均为 0.28
- 群体 A 无辜者误报率 0.24 为群体 B（0.08）的三倍
- 工程上须通过模型卡透明披露完整子群体混淆率
:::

## 大模型双用途风险与分级许可治理

![](fig/ai_governance_dualuse.svg){width=54%}

开放权重利于白盒审计、科研复现与防垄断普惠，但发布后不可撤回且易被微调剥离护栏；分级风险治理对常规模型鼓励开放，对高危前沿基座强制独立红队压测与溯源许可。

## 从需求设计到部署追责的工程生命周期
<!-- 大纲 负责任系统工程实践 -->

![](fig/responsible_lifecycle.svg){width=54%}

遵循 ACM 职业伦理准则，将隐私最小收集、无障碍可及、数据偏差审计、公平碳账实证、红队门禁与上线人工复核追责贯通为持续迭代的工程闭环。

## 系统方法论与技术社会影响核心标尺总览

| 核心维度 | 常见误区与盲点 | 定量规律与数学约束 | 工程与科研行动准则 |
|---|---|---|---|
| 跨层与模拟 | 非瓶颈单层优化、仅跑冷启动片段 | 阿姆达尔封顶、SimPoint 相位加权 | 跨层消解搬运、综合核定面积与功耗 |
| 实证与评审 | 稻草人未调优基线、挑樱桃选规模 | $2^k$ 因子主效应与超可加交互增益 | 公平强基线、扫失效拐点、交付制品 |
| 碳账与反弹 | 忽视制造碳、线性外推能效减排 | 年均碳含 $C_{\text{emb}}/L$、能耗比 $\gamma^{\varepsilon-1}$ | 延寿分层调度、配合绿电直供与治理 |
| 公平与治理 | 单一损失兼顾全公平、黑盒推责 | 基础率不等时校准与均等赔率互斥 | 模型卡披露子群率、分级红队与追责 |

掌握跨层定量设计、诚实实证归因与生态社会核算后，后续小节将深入量子计算底层重构与大规模基因组跨层加速实践。
