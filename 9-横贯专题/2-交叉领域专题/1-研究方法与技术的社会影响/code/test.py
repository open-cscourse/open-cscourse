"""验证 9.2.1 研究方法与技术的社会影响配套代码功能与正文逐字一致性 python3 test.py"""
import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import research_society_sim as rss

ok = True


def report(name: str, cond: bool, detail: str = "") -> None:
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. SimPoint 基本块频次向量聚类采样（1000 个指令片段聚为 4 个执行相位，误差 < 1% 且模拟加速 125 倍）
bbvs: list[list[float]] = []
cpis: list[float] = []
# 构造四个真实典型相位（数据加载 300 段、密集矩阵核 450 段、稀疏图遍历 150 段、归约写出 100 段）
phases = [
    (300, [0.70, 0.15, 0.10, 0.05], 1.40),
    (450, [0.08, 0.78, 0.09, 0.05], 0.65),
    (150, [0.10, 0.10, 0.72, 0.08], 2.85),
    (100, [0.12, 0.13, 0.10, 0.65], 1.15),
]
for idx_p, (count, proto, base_cpi) in enumerate(phases):
    for t in range(count):
        drift = ((t % 11) - 5) * 0.002
        vec = [max(0.01, proto[d] + (drift if d == idx_p else -drift / 3.0)) for d in range(4)]
        bbvs.append(vec)
        cpis.append(base_cpi + drift * 2.0)

sp_res = rss.estimate_simpoint_cpi(bbvs, cpis, k_clusters=4, warmup_factor=1.0)
report(
    "simpoint_bbv_phase_sampling",
    int(sp_res["sampled_intervals"]) == 4
    and float(sp_res["relative_error"]) < 0.005
    and abs(float(sp_res["simulation_speedup"]) - 125.0) < 1e-9,
    f"true_cpi={sp_res['true_cpi']:.4f} est_cpi={sp_res['estimated_cpi']:.4f} "
    f"err={float(sp_res['relative_error'])*100:.3f}% speedup={sp_res['simulation_speedup']:.1f}x",
)

# 2. 稻草人基线虚高加速拆解与 2^3 正交消融实验跨层协同检验
# 单线程未调优稻草人基线 960 ms，同等调优多核 SIMD 基线 (0,0,0) 80 ms，三项机制全开 (1,1,1) 10 ms
factorial_table = {
    (0, 0, 0): 80.0,
    (1, 0, 0): 32.0,  # 算法廉价预过滤单独开启 2.5x
    (0, 1, 0): 64.0,  # 数据连续分块布局单独开启 1.25x
    (0, 0, 1): 50.0,  # 专用向量流水线单独开启 1.6x（受未对齐访存制约）
    (1, 1, 0): 25.0,
    (1, 0, 1): 20.0,
    (0, 1, 1): 25.0,  # 数据布局与专用流水线同时开启释放带宽潜力（3.2x > 1.25*1.6=2.0x）
    (1, 1, 1): 10.0,  # 全系统相对公平基线真实加速 8.0x（高于独立乘积 5.0x，跨层协同增益 1.6x）
}
abl_res = rss.audit_ablation_and_strawman(strawman_ms=960.0, factorial_ms=factorial_table)
report(
    "strawman_audit_and_factorial_ablation",
    abs(float(abl_res["apparent_strawman_speedup"]) - 96.0) < 1e-9
    and abs(float(abl_res["strawman_inflation"]) - 12.0) < 1e-9
    and abs(float(abl_res["true_speedup"]) - 8.0) < 1e-9
    and abs(float(abl_res["synergy_ratio"]) - 1.6) < 1e-9,
    f"apparent={abl_res['apparent_strawman_speedup']:.1f}x "
    f"inflation={abl_res['strawman_inflation']:.1f}x true={abl_res['true_speedup']:.1f}x "
    f"synergy={abl_res['synergy_ratio']:.2f}x",
)

# 3. 全生命周期碳足迹（隐含碳 vs PUE 运行碳）换代回收期与杰文斯悖论反弹核算
# 高绿电数据中心（I_grid = 0.08 kgCO2e/kWh, PUE = 1.12），单台 8 卡 AI 服务器隐含碳 9000 kg，IT 功耗 6.0 kW，年运行 8000 h，服役 3 年
c_green = rss.evaluate_carbon_and_jevons(
    embodied_kg=9000.0,
    it_power_kw=6.0,
    pue=1.12,
    grid_kg_per_kwh=0.08,
    hours_per_year=8000.0,
    lifetime_years=3.0,
    eff_gain=10.0,
    demand_elasticity=1.35,
    new_embodied_kg=9500.0,
)
# 煤电为主电网（I_grid = 0.55 kgCO2e/kWh, PUE = 1.30）对比
c_coal = rss.evaluate_carbon_and_jevons(
    embodied_kg=9000.0,
    it_power_kw=6.0,
    pue=1.30,
    grid_kg_per_kwh=0.55,
    hours_per_year=8000.0,
    lifetime_years=3.0,
    eff_gain=1.5,
    demand_elasticity=0.40,
    new_embodied_kg=9500.0,
)
report(
    "lifecycle_carbon_and_jevons_rebound",
    float(c_green["embodied_share"]) > 0.40
    and float(c_green["payback_years"]) > 2.4
    and c_green["jevons_backfire"] is True
    and abs(float(c_green["rebound_energy_ratio"]) - (10.0 ** 0.35)) < 1e-9
    and c_coal["jevons_backfire"] is False
    and float(c_coal["rebound_energy_ratio"]) < 1.0,
    f"green_emb_share={float(c_green['embodied_share'])*100:.1f}% "
    f"payback={c_green['payback_years']:.2f}yr "
    f"jevons_ratio={c_green['rebound_energy_ratio']:.3f}x",
)

# 4. 服务器服役年限延长对隐含制造碳年均摊销的降低效应（3 年对比 5 年服役期）
c_green_5yr = rss.evaluate_carbon_and_jevons(
    embodied_kg=9000.0,
    it_power_kw=6.0,
    pue=1.12,
    grid_kg_per_kwh=0.08,
    hours_per_year=8000.0,
    lifetime_years=5.0,
)
report(
    "server_lifetime_extension_carbon_amortization",
    abs(float(c_green["annualized_kg"]) - 7300.8) < 1e-6
    and abs(float(c_green_5yr["annualized_kg"]) - 6100.8) < 1e-6
    and float(c_green_5yr["annualized_kg"]) < float(c_green["annualized_kg"]),
    f"annual_3yr={c_green['annualized_kg']:.1f}kg annual_5yr={c_green_5yr['annualized_kg']:.1f}kg",
)

# 5. 基础阳性率不等时校准性（Calibration）与均等赔率（Equalized Odds）不可兼得数学检验
# 群体 A 基础阳性率 0.50 (TP=360, FP=120, TN=380, FN=140 -> N=1000, PPV=0.75, FPR=0.24, FNR=0.28)
# 群体 B 基础阳性率 0.25 (TP=180, FP=60,  TN=690, FN=70  -> N=1000, PPV=0.75, FPR=0.08, FNR=0.28)
fair_audit = rss.audit_fairness_impossibility(
    group_a=(360, 120, 380, 140),
    group_b=(180, 60, 690, 70),
)
min_eo_gap = rss.min_equalized_odds_under_calibration(
    pi_a=0.50, pi_b=0.25, calibrated_ppv=0.75, max_fnr=0.50
)
report(
    "chouldechova_fairness_impossibility",
    fair_audit["max_identity_residual"] < 1e-12
    and fair_audit["ppv_gap"] < 1e-12
    and abs(fair_audit["fpr_gap"] - 0.16) < 1e-12
    and min_eo_gap > 0.08,
    f"ppv_gap={fair_audit['ppv_gap']:.4f} fpr_gap={fair_audit['fpr_gap']:.3f} "
    f"min_possible_eo_gap={min_eo_gap:.3f}",
)

# 6. 正文和幻灯片中的多行 Python 代码必须逐字出现在 code/*.py 中
srcs = [open(f, encoding="utf-8").read() for f in glob.glob("*.py")]
srcs += [re.sub(r"(\S)[ \t]+#.*$", r"\1", s, flags=re.M) for s in srcs]
for md in ("../content.md", "../slides.md"):
    if not os.path.exists(md):
        continue
    for blk in re.findall(r"```python\n(.*?)\n```", open(md, encoding="utf-8").read(), re.S):
        if "\n" in blk and not any(blk in s for s in srcs):
            report("verbatim_" + os.path.basename(md), False, blk.split("\n")[0])
print("代码一致性检查完成")
sys.exit(0 if ok else 1)
