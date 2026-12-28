"""验证 3.6.4 逻辑综合与物理设计配套代码与正文一致性 python3 test.py"""
import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import synth_phys_design as spd

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 有向无环图（DAG）静态时序分析正反向传播及 WNS / TNS 核算验证
dag_nodes = {
    "A": 0.0, "B": 0.0,
    "G1": 120.0, "G2": 160.0, "G3": 180.0,
    "OUT1": 140.0, "OUT2": 280.0, "OUT3": 60.0,
}
dag_edges = [
    ("A", "G1"), ("B", "G2"),
    ("G1", "G3"), ("G2", "G3"),
    ("G3", "OUT1"), ("G2", "OUT2"), ("G1", "OUT3"),
]
sta_res = spd.analyze_dag_sta(dag_nodes, dag_edges, clk_period_ps=500.0, t_cq_ps=50.0, t_setup_ps=40.0)
report(
    "dag_sta_wns_tns",
    sta_res["endpoint_slacks"] == {"OUT1": -70.0, "OUT2": -30.0, "OUT3": 230.0}
    and sta_res["wns_ps"] == -70.0
    and sta_res["tns_ps"] == -100.0
    and sta_res["slack"]["G2"] == -70.0,
    f"ep={sta_res['endpoint_slacks']} WNS={sta_res['wns_ps']}ps TNS={sta_res['tns_ps']}ps",
)

# 2. 跨组合逻辑寄存器重定时（Register Retiming）压缩最慢流水级周期验证
blocks = [140.0, 160.0, 150.0, 90.0, 80.0, 110.0, 110.0]
ret_res = spd.retime_pipeline_stages(blocks, init_cuts=[3, 5], t_cq_ps=50.0, t_setup_ps=50.0)
report(
    "register_retiming_critical_path",
    ret_res["init_stages_ps"] == [450.0, 170.0, 220.0]
    and ret_res["init_period_ps"] == 550.0
    and ret_res["opt_cuts"] == [2, 4]
    and ret_res["opt_stages_ps"] == [300.0, 240.0, 300.0]
    and ret_res["opt_period_ps"] == 400.0,
    f"init={ret_res['init_stages_ps']}({ret_res['init_period_ps']}ps) -> "
    f"opt={ret_res['opt_stages_ps']}({ret_res['opt_period_ps']}ps)",
)

# 3. 多引脚超图半周长线长（HPWL）计算与详细布局站点成对交换优化验证
init_coords = {
    "C0": (0.0, 0.0), "C1": (8.0, 2.4), "C2": (8.0, 0.0),
    "C3": (0.0, 2.4), "C4": (4.0, 2.4), "C5": (4.0, 0.0),
}
hyper_nets = [
    ["C0", "C1", "C5"],
    ["C2", "C3", "C4"],
    ["C0", "C5"],
    ["C1", "C2"],
]
hpwl_before = spd.compute_total_hpwl(init_coords, hyper_nets)
swap_res = spd.refine_placement_swaps(init_coords, hyper_nets)
hpwl_after = swap_res["hpwl_um"]
report(
    "hpwl_and_detailed_placement_swap",
    abs(hpwl_before - 27.2) < 1e-9
    and abs(hpwl_after - 17.6) < 1e-9
    and swap_res["swaps"] == 3,
    f"hpwl_before={hpwl_before}um -> hpwl_after={hpwl_after}um (swaps={swap_res['swaps']})",
)

# 4. 时钟偏斜（Clock Skew）对建立/保持裕量的双向作用及插入延迟缓冲器修复 Hold 违例验证
timing_paths = [
    {"name": "P_crit",   "t_cq": 50.0, "t_comb_max": 430.0, "t_comb_min": 190.0,
     "t_setup": 40.0, "t_hold": 25.0, "skew_ps": 30.0},
    {"name": "P_short1", "t_cq": 35.0, "t_comb_max": 90.0,  "t_comb_min": 20.0,
     "t_setup": 35.0, "t_hold": 40.0, "skew_ps": 20.0},
    {"name": "P_short2", "t_cq": 35.0, "t_comb_max": 55.0,  "t_comb_min": 12.0,
     "t_setup": 35.0, "t_hold": 40.0, "skew_ps": 45.0},
]
closure = spd.close_timing_with_hold_buffers(timing_paths, clk_period_ps=500.0, buf_min_ps=22.0, buf_max_ps=38.0)
report(
    "cts_skew_and_hold_buffer_closure",
    closure[0]["n_buf"] == 0 and closure[0]["setup_post_ps"] == 10.0 and closure[0]["closed"]
    and closure[1]["n_buf"] == 1 and closure[1]["hold_pre_ps"] == -5.0 and closure[1]["hold_post_ps"] == 17.0 and closure[1]["closed"]
    and closure[2]["n_buf"] == 2 and closure[2]["hold_pre_ps"] == -38.0 and closure[2]["hold_post_ps"] == 6.0 and closure[2]["closed"],
    f"closure={[(r['name'], r['n_buf'], r['setup_post_ps'], r['hold_post_ps']) for r in closure]}",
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
