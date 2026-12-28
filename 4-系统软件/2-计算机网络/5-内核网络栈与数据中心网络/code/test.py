"""验证 4.2.5 内核网络栈与数据中心网络配套代码与正文一致性 python3 test.py"""
import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import dcn_rdma as dr

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 100 Gbps 线速 64B 小包（含前导码与帧间距共 84B）CPU 周期预算与内核栈、DPDK、XDP 吞吐对比
# 100 Gbps 下包率达 148.81 Mpps，每包到达间隔仅 6.72 ns；3.0 GHz 核上内核栈(2400周期)仅 1.25 Mpps/核(需120核)，DPDK(150周期)达 20 Mpps/核(需8核)，XDP_DROP(90周期)达 33.33 Mpps/核(需5核)
mpps_k, ns_k, core_k, cores_k = dr.per_packet_cpu_budget(100.0, 64, 3.0, 2400)
_, _, core_dpdk, cores_dpdk = dr.per_packet_cpu_budget(100.0, 64, 3.0, 150)
_, _, core_xdp, cores_xdp = dr.per_packet_cpu_budget(100.0, 64, 3.0, 90)
report(
    "line_rate_cpu_budget_kernel_dpdk_xdp",
    mpps_k == 148.81
    and ns_k == 6.72
    and (core_k, cores_k) == (1.25, 120)
    and (core_dpdk, cores_dpdk) == (20.0, 8)
    and (core_xdp, cores_xdp) == (33.33, 5),
    f"line={mpps_k}Mpps/{ns_k}ns kernel={core_k}Mpps({cores_k}c) dpdk={core_dpdk}Mpps({cores_dpdk}c) xdp={core_xdp}Mpps({cores_xdp}c)",
)

# 2. Linux NAPI 硬中断屏蔽与软中断 budget=64 批量轮询防止高负载中断活锁
napi = dr.NapiPollSimulator(budget=64)
for _ in range(10):
    napi.on_dma_arrival(50)  # 突发到达 10 批共 500 个包，仅首包触发 1 次硬中断，其余 9 批期间硬中断均处于屏蔽态
polls = 0
while napi.rx_ring > 0:
    napi.poll_step()
    polls += 1
report(
    "napi_irq_masking_and_budget_polling",
    napi.hard_irqs == 1
    and polls == 8
    and napi.polled_pkts == 500
    and napi.irq_enabled is True,
    f"hard_irqs={napi.hard_irqs} polls={polls} polled={napi.polled_pkts} reenabled={napi.irq_enabled}",
)

# 3. Clos 胖树（k-ary Fat-Tree）无阻塞全对分带宽核算与脊叶 ECMP 大象流哈希碰撞对比
sw_64, hosts_64, bisec_64 = dr.fat_tree_capacity(k=64, port_gbps=100.0)
# 寻找两条在 4 脊拓扑下发生五元组 MD5 哈希碰撞的 100G 大象流，验证静态 ECMP 出现 200G 拥塞而自适应选路均衡为 100G
colliding_flows = []
seen_spine = None
for sport in range(50000, 50100):
    ft = ("10.0.1.10", "10.0.9.20", 6, sport, 443)
    h = int.from_bytes(dr.hashlib.md5(repr(ft).encode()).digest()[:4], "big") % 4
    if seen_spine is None:
        seen_spine = h
        colliding_flows.append((ft, 100.0))
    elif h == seen_spine:
        colliding_flows.append((ft, 100.0))
        break
ecmp_peak, adapt_peak = dr.compare_ecmp_and_adaptive(colliding_flows, num_spines=4)
report(
    "fat_tree_capacity_and_ecmp_elephant_collision",
    (sw_64, hosts_64, bisec_64) == (5120, 65536, 3276.8)
    and ecmp_peak == 200.0
    and adapt_peak == 100.0,
    f"k64_switches={sw_64} hosts={hosts_64} bisec={bisec_64}Tbps ecmp_peak={ecmp_peak}G adapt_peak={adapt_peak}G",
)

# 4. 多对一扇入（Incast）浅缓冲队列下传统丢包腰斩与 DCTCP 浅阈值 ECN 按比例平滑缩窗对比
# 轻微标记(1/20)时 DCTCP 仅微调窗口而不粗暴减半；16 流同步扇入浅缓冲(容量 120 包，ECN 阈值 K=30 包)时 DCTCP 零丢包且满吞吐
cw_light, a_light = dr.dctcp_update_window(cwnd=40.0, alpha=0.0, marked_pkts=1, total_pkts=20)
cw_heavy, a_heavy = dr.dctcp_update_window(cwnd=40.0, alpha=0.95, marked_pkts=20, total_pkts=20)
reno_drops, reno_peak_q, reno_util = dr.simulate_incast_queue(
    num_flows=16, rounds=40, link_cap_pkts=80, buf_cap_pkts=120, ecn_k=30, use_dctcp=False
)
dctcp_drops, dctcp_peak_q, dctcp_util = dr.simulate_incast_queue(
    num_flows=16, rounds=40, link_cap_pkts=80, buf_cap_pkts=120, ecn_k=30, use_dctcp=True
)
report(
    "incast_shallow_buffer_dctcp_vs_loss_halving",
    cw_light > 39.8
    and cw_heavy < 21.0
    and reno_drops >= 150
    and dctcp_drops == 0
    and dctcp_peak_q < 120.0
    and dctcp_util >= 0.98,
    f"cw_light={cw_light} cw_heavy={cw_heavy} reno_drops={reno_drops} dctcp_drops={dctcp_drops} dctcp_peak_q={dctcp_peak_q} util={dctcp_util}",
)

# 5. RDMA 内存区域（MR）密钥边界硬件校验与双边（Send/Recv）对比单边（Write/Read）远端 CPU 零参与
target = dr.RdmaTargetNode()
target.register_mr(pd=7, base_va=0x7F00_0000, size=64, rkey=0xABCD_1234)
# 双边 Send 未预投递 Recv WQE 时触发 RNR NAK；预投递后成功接收并令 cpu_recv_cqes 加 1
rnr_caught = False
try:
    target.handle_two_sided_send(b"RPC_HDR")
except RuntimeError:
    rnr_caught = True
target.post_recv(rkey=0xABCD_1234, offset=0, length=16)
target.handle_two_sided_send(b"RPC_HDR")
cqes_after_send = target.cpu_recv_cqes
# 单边 RDMA Write / Read 直写直读远端虚拟地址，远端 CPU CQE 计数保持不变；伪造 rkey 或越界地址均由网卡硬件拦截
target.rdma_write(remote_va=0x7F00_0000 + 16, rkey=0xABCD_1234, payload=b"TENSOR_BLOCK")
read_back = target.rdma_read(remote_va=0x7F00_0000 + 16, rkey=0xABCD_1234, length=12)
cqes_after_onesided = target.cpu_recv_cqes
bad_key_blocked = False
oob_blocked = False
try:
    target.rdma_read(remote_va=0x7F00_0000, rkey=0xDEAD_BEEF, length=4)
except PermissionError:
    bad_key_blocked = True
try:
    target.rdma_write(remote_va=0x7F00_0000 + 60, rkey=0xABCD_1234, payload=b"OVERFLOW")
except PermissionError:
    oob_blocked = True
report(
    "rdma_mr_security_and_onesided_zero_cpu",
    rnr_caught
    and cqes_after_send == 1
    and cqes_after_onesided == 1
    and read_back == b"TENSOR_BLOCK"
    and bad_key_blocked
    and oob_blocked,
    f"rnr={rnr_caught} cqes={cqes_after_send}->{cqes_after_onesided} read={read_back} guards=({bad_key_blocked},{oob_blocked})",
)

# 6. RoCEv2 无损以太网 PFC 暂停帧兜底与 DCQCN（ECN + CNP）提前降速避免 PFC 风暴协同
# 3 台 100G 源端同时向单台 100G 目的端突发写入：关闭 DCQCN 时频繁撞上 X_off(1200KB) 触发 PFC 暂停；开启 DCQCN 时浅水位 ECN(200KB) 触发 CNP 提前降速，全程 0 次 PFC 暂停
pfc_only_pauses, pfc_only_cnps, _ = dr.simulate_rocev2_pfc_dcqcn(
    steps=80, num_senders=3, line_gbps=100.0, ecn_k_kb=200.0, pfc_xoff_kb=1200.0, pfc_xon_kb=800.0, enable_dcqcn=False
)
dcqcn_pauses, dcqcn_cnps, dcqcn_end_q = dr.simulate_rocev2_pfc_dcqcn(
    steps=80, num_senders=3, line_gbps=100.0, ecn_k_kb=200.0, pfc_xoff_kb=1200.0, pfc_xon_kb=800.0, enable_dcqcn=True
)
report(
    "rocev2_pfc_and_dcqcn_coordination",
    pfc_only_pauses >= 5
    and dcqcn_pauses == 0
    and dcqcn_cnps > 0
    and dcqcn_end_q < 1200.0,
    f"pfc_only_pauses={pfc_only_pauses} dcqcn_pauses={dcqcn_pauses} cnps={dcqcn_cnps} end_q={dcqcn_end_q}KB",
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
