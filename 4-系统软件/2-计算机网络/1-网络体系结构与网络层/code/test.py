"""验证 4.2.1 网络体系结构与网络层配套代码与正文一致性：python3 test.py"""
import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import network_layer as nl

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 分组交换四维延迟分解、流量强度非线性排队发散与带宽延迟积（BDP）
# 1500 字节帧在 10 Gbps 链路、1000 km 光纤（2e8 m/s）上传输：传输延迟 1.2 us，单向传播 5 ms，往返 BDP = 12.5 MB
d_low, rho_low, bdp = nl.single_hop_delay_ms(
    pkt_bytes=1500, rate_bps=10e9, dist_m=1_000_000,
    speed_mps=2e8, proc_ms=0.002, arrival_pps=400_000,
)
d_high, rho_high, _ = nl.single_hop_delay_ms(
    pkt_bytes=1500, rate_bps=10e9, dist_m=1_000_000,
    speed_mps=2e8, proc_ms=0.002, arrival_pps=825_000,
)
report(
    "packet_delay_and_bdp",
    abs(rho_low - 0.48) < 1e-4
    and abs(rho_high - 0.99) < 1e-4
    and d_high > d_low + 0.10
    and bdp == 12_500_000,
    f"rho_low={rho_low} rho_high={rho_high} d_low={d_low}ms d_high={d_high}ms bdp={bdp}B",
)

# 2. 二层以太网交换机源 MAC 自学习、未知目的泛洪、VLAN 广播域隔离与超时老化
sw = nl.LearningSwitch({1: 10, 2: 10, 3: 10, 4: 20}, aging_sec=300)
# 主机 A(aa:11 在端口 1, VLAN 10) 寻主机 B(bb:22)，未知目的仅在 VLAN 10 内泛洪至 [2, 3]，不泄露到 VLAN 20 的端口 4
out1 = sw.forward_frame(1, "aa:11", "bb:22", now_sec=10)
# 主机 B 在端口 2 应答主机 A，已习得 aa:11 -> 1，直接单播送往 [1]，同时习得 bb:22 -> 2
out2 = sw.forward_frame(2, "bb:22", "aa:11", now_sec=11)
# 主机 A 再次发往主机 B，单播直达 [2]
out3 = sw.forward_frame(1, "aa:11", "bb:22", now_sec=12)
# 超过 300s 老化阈值后，bb:22 表项失效，重新触发 VLAN 10 内泛洪 [2, 3]
out4 = sw.forward_frame(1, "aa:11", "bb:22", now_sec=400)
report(
    "l2_switch_self_learning_vlan_aging",
    out1 == [2, 3] and out2 == [1] and out3 == [2] and out4 == [2, 3],
    f"flood={out1} reply_unicast={out2} hit_unicast={out3} aged_flood={out4}",
)

# 3. CIDR 前缀聚合与二进制前缀树最长前缀匹配（LPM）
router = nl.PrefixTrieRouter()
router.insert("0.0.0.0/0", "isp_default")
router.insert("203.0.0.0/16", "isp_a_agg")
router.insert("203.0.113.0/24", "isp_b_migrated")
router.insert("203.0.113.128/25", "campus_dc_subnet")
hop_agg, len_agg = router.lookup("203.0.42.9")
hop_mig, len_mig = router.lookup("203.0.113.45")
hop_sub, len_sub = router.lookup("203.0.113.200")
hop_def, len_def = router.lookup("8.8.8.8")
report(
    "cidr_trie_longest_prefix_match",
    (hop_agg, len_agg) == ("isp_a_agg", 16)
    and (hop_mig, len_mig) == ("isp_b_migrated", 24)
    and (hop_sub, len_sub) == ("campus_dc_subnet", 25)
    and (hop_def, len_def) == ("isp_default", 0),
    f"agg={hop_agg}/{len_agg} mig={hop_mig}/{len_mig} sub={hop_sub}/{len_sub}",
)

# 4. NAT 五元组地址端口映射、多主机同源端口消歧与未授权外部扫描拦截
nat = nl.NatGateway("198.51.100.7", start_port=40001)
pub_a = nat.translate_outbound("TCP", "192.168.1.10", 51234)
pub_b = nat.translate_outbound("TCP", "192.168.1.11", 51234)  # 另一内网主机使用相同本地源端口
back_a = nat.translate_inbound("TCP", "198.51.100.7", pub_a[1])
back_b = nat.translate_inbound("TCP", "198.51.100.7", pub_b[1])
unsolicited = nat.translate_inbound("TCP", "198.51.100.7", 49999)
report(
    "nat_port_translation_and_isolation",
    pub_a == ("198.51.100.7", 40001)
    and pub_b == ("198.51.100.7", 40002)
    and back_a == ("192.168.1.10", 51234)
    and back_b == ("192.168.1.11", 51234)
    and unsolicited is None,
    f"pub_a={pub_a} pub_b={pub_b} unsolicited={unsolicited}",
)

# 5. 域内链路状态 Dijkstra 最短路与等价多路径（ECMP）五元组哈希分流
spine_leaf = {
    "L1": {"S1": 1, "S2": 1, "S3": 4},
    "S1": {"L1": 1, "L2": 1},
    "S2": {"L1": 1, "L2": 1},
    "S3": {"L1": 4, "L2": 1},
    "L2": {"S1": 1, "S2": 1, "S3": 1},
}
dists, ecmp_hops = nl.dijkstra_ecmp_next_hops(spine_leaf, "L1")
hops_to_l2 = ecmp_hops["L2"]
flow_same_1 = nl.ecmp_pick_next_hop(hops_to_l2, ("10.0.0.1", "10.0.1.2", 6, 50000, 443))
flow_same_2 = nl.ecmp_pick_next_hop(hops_to_l2, ("10.0.0.1", "10.0.1.2", 6, 50000, 443))
chosen_set = {
    nl.ecmp_pick_next_hop(hops_to_l2, ("10.0.0.1", "10.0.1.2", 6, 50000 + p, 443))
    for p in range(32)
}
report(
    "ospf_dijkstra_and_ecmp_hashing",
    dists["L2"] == 2
    and hops_to_l2 == ["S1", "S2"]
    and flow_same_1 == flow_same_2
    and chosen_set == {"S1", "S2"},
    f"dist={dists['L2']} ecmp_hops={hops_to_l2} spread={sorted(chosen_set)}",
)

# 6. 域间 BGP-4 AS_PATH 防环与商业策略（LOCAL_PREF 高于单纯 AS 跳数）
bgp_candidates = [
    # 含本 AS 100 的环路通告，即使 LOCAL_PREF 极高也必须被 AS_PATH 防环直接剔除
    {"next_hop": "192.0.2.9", "local_pref": 999, "as_path": [200, 100, 400]},
    # 付费上游转接（Transit）：AS 跳数仅 2 跳，但商业偏好较低（LOCAL_PREF=100）
    {"next_hop": "192.0.2.1", "local_pref": 100, "as_path": [200, 400]},
    # 免费对等互联（Peering）：AS 跳数为 3 跳，但免费策略偏好更高（LOCAL_PREF=150）
    {"next_hop": "198.51.100.1", "local_pref": 150, "as_path": [300, 350, 400]},
]
best_bgp = nl.select_bgp_route(local_as=100, candidates=bgp_candidates)
report(
    "bgp_as_path_loop_free_and_policy",
    best_bgp is not None
    and best_bgp["next_hop"] == "198.51.100.1"
    and best_bgp["as_path"] == [300, 350, 400],
    f"chosen={best_bgp}",
)

# 7. 正文和幻灯片中的多行 Python 代码必须逐字出现在 code/*.py 中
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
