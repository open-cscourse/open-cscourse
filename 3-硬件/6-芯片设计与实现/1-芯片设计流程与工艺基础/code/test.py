"""验证 3.6.1 芯片设计流程与工艺基础配套代码与正文一致性 python3 test.py"""
import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import asic_flow_pdk as afp

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 登纳德缩放理想恒定功率密度 vs 后登纳德时代功耗墙与暗硅比例核算
base_45nm = afp.analyze_scaling_budget(
    area_mm2=100.0, base_density_mtr_mm2=4.0, area_scale=1.0,
    freq_ghz=2.0, vdd=1.00, c_eff_pf_per_mtr=120.0, i_leak_ma_per_mtr=8.0, tdp_w=100.0,
)
post_dennard = afp.analyze_scaling_budget(
    area_mm2=100.0, base_density_mtr_mm2=4.0, area_scale=8.0,
    freq_ghz=3.2, vdd=0.78, c_eff_pf_per_mtr=45.0, i_leak_ma_per_mtr=14.0, tdp_w=100.0,
)
report(
    "post_dennard_dark_silicon",
    base_45nm["dark_ratio"] == 0.0
    and post_dennard["total_mtr"] == 3200.0
    and post_dennard["p_leak_w"] == 34.94
    and post_dennard["p_dyn_full_w"] == 280.35
    and 0.76 < post_dennard["dark_ratio"] < 0.78,
    f"base_dark={base_45nm['dark_ratio']} post_leak={post_dennard['p_leak_w']}W "
    f"post_dyn={post_dennard['p_dyn_full_w']}W dark={post_dennard['dark_ratio']}",
)

# 2. Liberty (.lib) NLDM 二维双线性插值与多级标准单元 Slew 退化传播验证
slew_ax = [10.0, 30.0, 70.0]   # 输入转换时间轴 (ps)
load_ax = [4.0, 12.0, 28.0]    # 输出负载电容轴 (fF)
# X1 反相器/缓冲单元延迟表 (ps) 与输出 Slew 表 (ps)
x1_delay_tbl = [
    [14.0, 24.0, 44.0],
    [18.0, 30.0, 52.0],
    [26.0, 40.0, 68.0],
]
x1_slew_tbl = [
    [12.0, 28.0, 60.0],
    [16.0, 34.0, 68.0],
    [24.0, 44.0, 82.0],
]
# X4 高驱动单元延迟表 (ps) 与输出 Slew 表 (ps)
x4_delay_tbl = [
    [11.0, 14.0, 20.0],
    [14.0, 18.0, 25.0],
    [20.0, 25.0, 34.0],
]
x4_slew_tbl = [
    [9.0, 13.0, 21.0],
    [11.0, 16.0, 25.0],
    [15.0, 21.0, 31.0],
]
# 测试中心点 in_slew=20 ps (u=0.5), out_load=8 fF (v=0.5) 的精确双线性插值及越界夹紧
d_mid = afp.nldm_lookup_2d(slew_ax, load_ax, x1_delay_tbl, in_slew=20.0, out_load=8.0)
d_clamp_lo = afp.nldm_lookup_2d(slew_ax, load_ax, x1_delay_tbl, in_slew=5.0, out_load=2.0)
d_clamp_hi = afp.nldm_lookup_2d(slew_ax, load_ax, x1_delay_tbl, in_slew=90.0, out_load=40.0)
report(
    "nldm_2d_bilinear_interp",
    abs(d_mid - 21.5) < 1e-9 and d_clamp_lo == 14.0 and d_clamp_hi == 68.0,
    f"d_mid={d_mid}ps clamp_lo={d_clamp_lo}ps clamp_hi={d_clamp_hi}ps",
)

# 3. 驱动强度分档（X1 vs X4）对重扇出转换时间（Slew）退化与次级延迟的改善验证
tot_x1, slew_x1, trace_x1 = afp.propagate_nldm_chain(
    slew_ax, load_ax, [(x1_delay_tbl, x1_slew_tbl, 24.0), (x1_delay_tbl, x1_slew_tbl, 8.0)], 15.0
)
tot_x4, slew_x4, trace_x4 = afp.propagate_nldm_chain(
    slew_ax, load_ax, [(x4_delay_tbl, x4_slew_tbl, 24.0), (x1_delay_tbl, x1_slew_tbl, 8.0)], 15.0
)
report(
    "drive_strength_slew_chain",
    tot_x4 < tot_x1 and trace_x4[0][1] < trace_x1[0][1] and trace_x4[1][0] < trace_x1[1][0],
    f"two_stage_X1={tot_x1}ps(trace={trace_x1}) two_stage_X4={tot_x4}ps(trace={trace_x4})",
)

# 4. 多阈值电压（HVT/SVT/LVT）零面积扰动关键路径替换与静态漏电节省验证
# 6 级组合路径（前两级为窄沟道高负载慢级，后三级为宽沟道低延迟级），HVT 基线总延迟 640 ps，目标约束 515 ps
base_d = [220.0, 180.0, 90.0, 50.0, 50.0, 50.0]
base_l = [1.5, 1.5, 2.0, 4.0, 4.0, 4.0]
opt_res = afp.optimize_path_multivt(base_d, base_l, target_delay_ps=515.0)
all_hvt_delay = sum(base_d)
all_hvt_leak = sum(base_l)
all_lvt_delay = round(sum(d * 0.66 for d in base_d), 2)
all_lvt_leak = round(sum(l * 28.0 for l in base_l), 2)
leak_saved_vs_all_lvt = 1.0 - opt_res["leak_uw"] / all_lvt_leak
report(
    "multivt_critical_path_tradeoff",
    opt_res["met"]
    and all_hvt_delay == 640.0
    and opt_res["delay_ps"] <= 515.0
    and leak_saved_vs_all_lvt > 0.68
    and "HVT" in opt_res["choices"]
    and "LVT" in opt_res["choices"],
    f"choices={opt_res['choices']} delay={opt_res['delay_ps']}ps "
    f"leak={opt_res['leak_uw']}uW vs all_LVT={all_lvt_leak}uW (saved={leak_saved_vs_all_lvt:.2%})",
)

# 4. 多工艺角（PVT）建立时间（含低温温度反转慢角）与保持时间（FF 快角频率无关违例）签核
pvt_corners = {
    "TT_0p80V_25C":  (1.00, 0.45, 1.00),
    "SS_0p72V_125C": (1.42, 0.64, 1.35),
    "SS_0p72V_m40C": (1.54, 0.69, 1.45),  # 先进低压节点温度反转导致 -40°C 比 125°C 更慢
    "FF_0p88V_125C": (0.68, 0.25, 0.75),  # 快速高压角触发最短路径穿透，引发保持时间违例
}
# 标称参数 t_cq=60 ps, t_comb_max=480 ps, t_comb_min=100 ps, t_setup=40 ps, t_hold=32 ps
# 在 1.25 GHz (T_clk=800 ps) 与捕获时钟偏斜 +25 ps 下检查各角
sta_800 = afp.verify_pvt_corners(60.0, 480.0, 100.0, 40.0, 32.0, clk_period_ps=800.0, clk_skew_ps=25.0, corners=pvt_corners)
# 降频至 1.0 GHz (T_clk=1000 ps) 后，验证建立时间恢复，但 FF 角保持时间违例丝毫不随降频改善
sta_1000 = afp.verify_pvt_corners(60.0, 480.0, 100.0, 40.0, 32.0, clk_period_ps=1000.0, clk_skew_ps=25.0, corners=pvt_corners)
report(
    "pvt_corners_setup_hold_signoff",
    sta_800["TT_0p80V_25C"]["setup_ok"]
    and sta_800["SS_0p72V_125C"]["setup_ok"]
    and not sta_800["SS_0p72V_m40C"]["setup_ok"]
    and sta_1000["SS_0p72V_m40C"]["setup_ok"]
    and not sta_800["FF_0p88V_125C"]["hold_ok"]
    and sta_800["FF_0p88V_125C"]["hold_slack_ps"] == sta_1000["FF_0p88V_125C"]["hold_slack_ps"],
    f"SS_m40_setup(800->1000)={sta_800['SS_0p72V_m40C']['setup_slack_ps']}->{sta_1000['SS_0p72V_m40C']['setup_slack_ps']}ps "
    f"FF_hold={sta_800['FF_0p88V_125C']['hold_slack_ps']}ps",
)

# 5. 正文和幻灯片中的多行 Python 代码必须逐字出现在 code/*.py 中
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
