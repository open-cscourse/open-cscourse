"""验证 3.5.4 互连网络与片上网络配套代码与正文一致性 python3 test.py"""
import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import noc_sim as ns

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 互连网络拓扑四维指标与折叠环面最长连线消除验证（以 N=64 为例）
t_ring = ns.analyze_topology("ring", 64)
t_mesh = ns.analyze_topology("mesh2d", 64)
t_torus = ns.analyze_topology("torus2d", 64)
t_ftorus = ns.analyze_topology("folded_torus2d", 64)
t_hcube = ns.analyze_topology("hypercube", 64)
t_cmesh = ns.analyze_topology("cmesh2d_4x", 64)
report(
    "topology_metrics_and_folded_torus",
    t_ring["diameter"] == 32
    and t_mesh["diameter"] == 14
    and t_mesh["bisection_uni_channels"] == 16
    and t_torus["diameter"] == 8
    and t_torus["bisection_uni_channels"] == 32
    and t_torus["max_wire_span"] == 7
    and t_ftorus["max_wire_span"] == 2
    and t_hcube["degree"] == 6
    and t_cmesh["diameter"] == 6,
    f"64-node mesh_D={t_mesh['diameter']} torus_D={t_torus['diameter']} span={t_torus['max_wire_span']}->{t_ftorus['max_wire_span']} cmesh_D={t_cmesh['diameter']}",
)

# 2. 存储转发、虚切通与虫孔交换零负载延迟及信用流控周转缓冲深度核算
# 跨 6 跳传输 2048 bit（16 个 128-bit 微片），单跳路由 2 拍、链路 1 拍、信用往返 4 拍
lat = ns.zero_load_latency_and_credits(
    hops=6, packet_bits=2048, flit_bits=128, t_router=2, t_link=1, credit_rt_cycles=4
)
report(
    "switching_latency_and_credit_depth",
    lat["num_flits"] == 16
    and lat["saf_cycles"] == 108
    and lat["wormhole_cycles"] == 33
    and lat["vct_min_buf_flits"] == 16
    and lat["wormhole_min_buf_flits"] == 4,
    f"saf={lat['saf_cycles']}cy wh={lat['wormhole_cycles']}cy buf={lat['vct_min_buf_flits']}->{lat['wormhole_min_buf_flits']}flits",
)

# 3. 二维网格通道依赖图（CDG）环形死锁检测与 XY / West-First 禁转弯破环验证
all_8_turns = {
    ("E", "N"), ("E", "S"), ("W", "N"), ("W", "S"),
    ("N", "E"), ("N", "W"), ("S", "E"), ("S", "W"),
}
xy_4_turns = {("E", "N"), ("E", "S"), ("W", "N"), ("W", "S")}
west_first_6_turns = all_8_turns - {("N", "W"), ("S", "W")}
one_missing_7_turns = all_8_turns - {("N", "W")}  # 仅断顺时针单点，逆时针环仍在
cyc_all = ns.has_cdg_cycle(3, 3, all_8_turns)
cyc_7 = ns.has_cdg_cycle(3, 3, one_missing_7_turns)
cyc_xy = ns.has_cdg_cycle(3, 3, xy_4_turns)
cyc_wf = ns.has_cdg_cycle(3, 3, west_first_6_turns)
report(
    "cdg_deadlock_and_turn_models",
    cyc_all is True and cyc_7 is True and cyc_xy is False and cyc_wf is False,
    f"all8={cyc_all} drop1={cyc_7} xy4={cyc_xy} west_first6={cyc_wf}",
)

# 4. 单 FIFO 队头阻塞（HoL Blocking）与多虚通道解耦及一致性协议消息类死锁隔离
stream = ["E", "N", "N", "E", "N", "N"] * 8  # 东口每 6 拍仅收 1 微片，北口每拍畅通
hol_1vc = ns.simulate_hol_vs_vc(stream, num_vcs=1, east_period=6)
mux_2vc = ns.simulate_hol_vs_vc(stream, num_vcs=2, east_period=6)
vn_iso = ns.simulate_protocol_vn_isolation(num_pairs=4, buf_cap=2)
report(
    "hol_blocking_vc_and_protocol_vn",
    mux_2vc["throughput_flits_per_cycle"] > hol_1vc["throughput_flits_per_cycle"] * 1.4
    and mux_2vc["north_avg_latency"] < hol_1vc["north_avg_latency"] * 0.3
    and vn_iso["shared_queue_completed"] is False
    and vn_iso["isolated_vn_completed"] is True,
    f"1vc_tp={hol_1vc['throughput_flits_per_cycle']} 2vc_tp={mux_2vc['throughput_flits_per_cycle']} N_lat={hol_1vc['north_avg_latency']}->{mux_2vc['north_avg_latency']} vn={vn_iso}",
)

# 5. 无缓冲热土豆偏转路由零丢包送达及异构 SoC 源端令牌桶加优先级 QoS 验证
inj = [
    (0, 0, (0, 0), (3, 3)),
    (0, 1, (0, 1), (3, 1)),
    (0, 2, (1, 0), (1, 3)),
    (0, 3, (1, 1), (3, 3)),
    (1, 4, (0, 0), (3, 2)),
    (1, 5, (1, 1), (2, 3)),
]
defl = ns.simulate_bufferless_deflection(grid_k=4, injections=inj, use_golden=True, max_cycles=80)
qos_off = ns.simulate_hetero_qos(total_cycles=80, enable_qos=False)
qos_on = ns.simulate_hetero_qos(total_cycles=80, enable_qos=True)
report(
    "bufferless_deflection_and_hetero_qos",
    defl["delivered_count"] == len(inj)
    and defl["deflections"] > 0
    and defl["max_latency"] <= 20
    and qos_on["cpu_avg_lat"] == 1.0
    and qos_off["cpu_max_lat"] >= 5 * qos_on["cpu_max_lat"]
    and qos_on["gpu_flits_served"] >= 25,
    f"defl={defl} cpu_max_lat={qos_off['cpu_max_lat']}->{qos_on['cpu_max_lat']} gpu_served={qos_on['gpu_flits_served']}",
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
