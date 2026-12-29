"""9.2.1 研究方法与技术的社会影响配套教学示意代码（纯 Python 标准库实现）。

包含四个核心定量分析模块
1. 基于基本块频次向量（BBV）聚类的 SimPoint 相位加权 CPI 采样估计器
2. 复合系统 2^k 因子正交消融归因与稻草人未调优基线虚高倍数拆解审计器
3. 数据中心全生命周期碳足迹（隐含制造碳 + PUE 运行碳）、换代回收期与杰文斯反弹核算器
4. 基础阳性率差异下二分类器预测校准性与均等赔率不可兼得残差核算器
"""
from __future__ import annotations

import math


def _l1_normalize(vec: list[float]) -> list[float]:
    total = sum(abs(x) for x in vec)
    if total <= 0.0:
        raise ValueError("基本块频次向量总和须为正数")
    return [abs(x) / total for x in vec]


def _l1_dist(u: list[float], v: list[float]) -> float:
    return sum(abs(a - b) for a, b in zip(u, v))


def estimate_simpoint_cpi(
    bbvs: list[list[float]],
    interval_cpis: list[float],
    k_clusters: int,
    max_iters: int = 20,
    warmup_factor: float = 1.0,
) -> dict[str, float | int | list[int]]:
    """对指令片段 BBV 执行确定性 L1 聚类，选取代表性 SimPoint 加权估计全程序 CPI。"""
    m = len(bbvs)
    if m == 0 or m != len(interval_cpis) or not (1 <= k_clusters <= m):
        raise ValueError("片段数量与聚类数参数不合法")
    norm_bbvs = [_l1_normalize(v) for v in bbvs]
    dim = len(norm_bbvs[0])

    # 采用确定性最远优先初始化 K 个相位中心，保证跨平台结果完全可复现
    centers = [norm_bbvs[0][:]]
    while len(centers) < k_clusters:
        best_idx = max(
            range(m),
            key=lambda idx: min(_l1_dist(norm_bbvs[idx], c) for c in centers),
        )
        centers.append(norm_bbvs[best_idx][:])

    labels = [0] * m
    for _ in range(max_iters):
        new_labels = [
            min(range(k_clusters), key=lambda c: _l1_dist(norm_bbvs[i], centers[c]))
            for i in range(m)
        ]
        if new_labels == labels:
            break
        labels = new_labels
        for c in range(k_clusters):
            members = [norm_bbvs[i] for i in range(m) if labels[i] == c]
            if members:
                centers[c] = [
                    sum(vec[d] for vec in members) / len(members) for d in range(dim)
                ]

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
    return {
        "true_cpi": true_cpi,
        "estimated_cpi": est_cpi,
        "relative_error": rel_error,
        "simpoints": simpoints,
        "sampled_intervals": len(simpoints),
        "simulation_speedup": sim_speedup,
    }


def audit_ablation_and_strawman(
    strawman_ms: float,
    factorial_ms: dict[tuple[int, ...], float],
) -> dict[str, float | list[float]]:
    """拆解稻草人未调优基线造成的虚高加速比，并计算 2^k 正交消融实验的单因子与协同增益。"""
    if not factorial_ms or strawman_ms <= 0.0:
        raise ValueError("实验耗时表非空且稻草人基线耗时须为正数")
    k = len(next(iter(factorial_ms)))
    zero_cfg = (0,) * k
    full_cfg = (1,) * k
    if zero_cfg not in factorial_ms or full_cfg not in factorial_ms:
        raise ValueError("消融表须包含全关公平基线与全开完整配置")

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

    return {
        "apparent_strawman_speedup": apparent_speedup,
        "strawman_inflation": strawman_inflation,
        "true_speedup": true_speedup,
        "single_on_speedups": single_on_speedups,
        "leave_one_out_speedups": leave_one_out_speedups,
        "synergy_ratio": true_speedup / prod_single,
    }


def evaluate_carbon_and_jevons(
    embodied_kg: float,
    it_power_kw: float,
    pue: float,
    grid_kg_per_kwh: float,
    hours_per_year: float,
    lifetime_years: float,
    eff_gain: float = 1.0,
    demand_elasticity: float = 0.0,
    new_embodied_kg: float = 0.0,
) -> dict[str, float | bool]:
    """核算服务器全生命周期碳足迹、绿电下硬件换代碳回收期以及杰文斯效率反弹净能耗比。"""
    if embodied_kg < 0.0 or it_power_kw <= 0.0 or pue < 1.0 or lifetime_years <= 0.0:
        raise ValueError("碳核算输入参数超出物理合法区间")
    if eff_gain <= 0.0:
        raise ValueError("能效提升倍数须为正数")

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
    return {
        "annual_op_kg": annual_op_kg,
        "total_op_kg": total_op_kg,
        "total_lifecycle_kg": total_lifecycle_kg,
        "annualized_kg": annualized_kg,
        "embodied_share": embodied_share,
        "payback_years": payback_years,
        "demand_ratio": demand_ratio,
        "rebound_energy_ratio": rebound_energy_ratio,
        "jevons_backfire": rebound_energy_ratio > 1.0,
    }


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


def audit_fairness_impossibility(
    group_a: tuple[int, int, int, int],
    group_b: tuple[int, int, int, int],
) -> dict[str, float]:
    """根据两组人群混淆矩阵验证 Chouldechova 恒等式，量化校准性与均等赔率之间的冲突残差。"""
    ra = _group_rates(group_a)
    rb = _group_rates(group_b)
    ppv_gap = abs(ra["ppv"] - rb["ppv"])
    fpr_gap = abs(ra["fpr"] - rb["fpr"])
    fnr_gap = abs(ra["fnr"] - rb["fnr"])
    return {
        "base_rate_a": ra["base_rate"],
        "base_rate_b": rb["base_rate"],
        "ppv_gap": ppv_gap,
        "fpr_gap": fpr_gap,
        "fnr_gap": fnr_gap,
        "equalized_odds_gap": max(fpr_gap, fnr_gap),
        "max_identity_residual": max(ra["identity_residual"], rb["identity_residual"]),
    }


def min_equalized_odds_under_calibration(
    pi_a: float,
    pi_b: float,
    calibrated_ppv: float,
    max_fnr: float = 0.50,
    grid_steps: int = 400,
) -> float:
    """在固定两组校准阳性预测值相等且漏报率不超上限时，搜索最小可能的均等赔率最大残差。"""
    if not (0.0 < pi_a < 1.0 and 0.0 < pi_b < 1.0 and 0.0 < calibrated_ppv < 1.0):
        raise ValueError("基础阳性率与校准阳性预测值均须严格位于开区间 (0, 1)")
    coef_a = (pi_a / (1.0 - pi_a)) * ((1.0 - calibrated_ppv) / calibrated_ppv)
    coef_b = (pi_b / (1.0 - pi_b)) * ((1.0 - calibrated_ppv) / calibrated_ppv)
    best_gap = math.inf
    for ia in range(grid_steps + 1):
        fnr_a = max_fnr * ia / grid_steps
        fpr_a = coef_a * (1.0 - fnr_a)
        if fpr_a > 1.0:
            continue
        for ib in range(grid_steps + 1):
            fnr_b = max_fnr * ib / grid_steps
            fpr_b = coef_b * (1.0 - fnr_b)
            if fpr_b > 1.0:
                continue
            gap = max(abs(fpr_a - fpr_b), abs(fnr_a - fnr_b))
            if gap < best_gap:
                best_gap = gap
    return best_gap
