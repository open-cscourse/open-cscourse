"""验证 3.5.3 总线与系统互连配套代码与正文一致性 python3 test.py"""
import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import bus_interconnect as bi

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 赤字轮询（DRR）多主权重带宽分配与防饥饿验证
sched = bi.simulate_drr_arbiter(
    queues=[[8, 8], [4, 4, 4], [12]],
    quantums=[8, 4, 4],
    steps=10,
)
served_by_master = [sum(b for m, b in sched if m == idx) for idx in range(3)]
report(
    "drr_weighted_fair_arbitration",
    served_by_master == [16, 12, 12] and sched[0] == (0, 8) and sched[1] == (1, 4),
    f"schedule={sched} totals={served_by_master}",
)

# 2. 原子锁总线 vs 分离事务总线吞吐利用率与加速比验证
cmp_8 = bi.compare_atomic_vs_split_bus(num_txns=8, addr_cycles=1, mem_latency=20, data_beats=4)
cmp_64 = bi.compare_atomic_vs_split_bus(num_txns=64, addr_cycles=1, mem_latency=20, data_beats=4)
report(
    "atomic_vs_split_transaction_bus",
    cmp_8["atomic_cycles"] == 200
    and cmp_8["split_cycles"] == 53
    and cmp_8["atomic_util"] == 0.16
    and cmp_8["split_util"] == 0.6038
    and cmp_8["speedup"] == 3.77
    and cmp_64["split_util"] == 0.9242,
    f"cmp8={cmp_8} cmp64_util={cmp_64['split_util']}",
)

# 3. AXI VALID/READY 双槽寄存器切片（Skid Buffer）满吞吐流转、反压保持与无丢拍无重拍验证
skid = bi.AxiSkidBuffer()
src_items = [101, 102, 103, 104, 105]
src_idx = 0
dst_ready_pattern = [1, 1, 0, 0, 1, 1, 0, 1, 1, 1]
received = []
valid_held_stable = True
prev_unaccepted = None
for m_rdy in dst_ready_pattern:
    s_rdy, m_vld, m_dat = skid.outputs()
    if prev_unaccepted is not None and (not m_vld or m_dat != prev_unaccepted):
        valid_held_stable = False
    s_vld = 1 if src_idx < len(src_items) else 0
    s_dat = src_items[src_idx] if s_vld else None
    skid.step(s_vld, s_dat, m_rdy)
    if s_vld and s_rdy:
        src_idx += 1
    if m_vld and m_rdy:
        received.append(m_dat)
        prev_unaccepted = None
    elif m_vld and not m_rdy:
        prev_unaccepted = m_dat
report(
    "axi_skid_buffer_backpressure_and_stability",
    received == src_items and valid_held_stable,
    f"received={received} stable={valid_held_stable}",
)

# 4. AXI4 事务 ID 同 ARID 保序、异 ARID 乱序返回消除队头阻塞验证
ooo = bi.simulate_axi_ooo_reads(
    requests=[(0, 0, "miss_A0", 24), (1, 1, "hit_B0", 4), (2, 0, "hit_A1", 4)],
    data_beats=2,
)
report(
    "axi4_id_ordering_and_out_of_order_interleave",
    ooo == [("hit_B0", 1, 7), ("miss_A0", 0, 26), ("hit_A1", 0, 28)],
    f"completions={ooo}",
)

# 5. 交叉开关多体交叉存储体冲突率、异或哈希消冲突与片上令牌桶 QoS 实时保护验证
unit_batches = [[i * 64 for i in range(4)] for _ in range(4)]
stride512_batches = [[r * 2048 + i * 512 for i in range(4)] for r in range(4)]
conc_unit, conf_unit = bi.eval_crossbar_bank_conflict(unit_batches, num_banks=8, xor_hash=False)
conc_bad, conf_bad = bi.eval_crossbar_bank_conflict(stride512_batches, num_banks=8, xor_hash=False)
conc_xor, conf_xor = bi.eval_crossbar_bank_conflict(stride512_batches, num_banks=8, xor_hash=True)
max_wait_qos, rt_cnt, bulk_cnt = bi.simulate_soc_qos(
    total_cycles=120,
    rt_arrivals=[10, 30, 50, 70, 90],
    bulk_rate=0.20,
    bucket_max=2.0,
    service_cycles=3,
)
report(
    "crossbar_bank_conflict_and_soc_qos",
    (conc_unit, conf_unit) == (4.0, 0.0)
    and (conc_bad, conf_bad) == (1.0, 0.75)
    and (conc_xor, conf_xor) == (4.0, 0.0)
    and max_wait_qos <= 2
    and rt_cnt == 5
    and bulk_cnt >= 20,
    f"bad_conf={conf_bad} xor_conf={conf_xor} max_rt_wait={max_wait_qos} bulk={bulk_cnt}",
)

# 6. PCIe 5.0 x16 128b/130b 物理带宽、TLP 净荷效率与信用流控窗口上限验证
raw_bw, posted_256, credit_lim_4k = bi.calc_pcie_tlp_bandwidth(
    gt_per_s=32.0,
    lanes=16,
    encoding=(128, 130),
    payload_bytes=256,
    overhead_bytes=22,
    cpld_credits_bytes=4096,
    rtt_ns=250.0,
)
_, posted_8b, credit_ok_16k = bi.calc_pcie_tlp_bandwidth(
    gt_per_s=32.0,
    lanes=16,
    encoding=(128, 130),
    payload_bytes=8,
    overhead_bytes=22,
    cpld_credits_bytes=16384,
    rtt_ns=250.0,
)
_, _, nonposted_256_16k = bi.calc_pcie_tlp_bandwidth(
    gt_per_s=32.0,
    lanes=16,
    encoding=(128, 130),
    payload_bytes=256,
    overhead_bytes=22,
    cpld_credits_bytes=16384,
    rtt_ns=250.0,
)
report(
    "pcie5_x16_tlp_and_credit_flow_control",
    (raw_bw, posted_256, credit_lim_4k) == (63.02, 58.03, 16.38)
    and posted_8b == 16.8
    and nonposted_256_16k == 58.03,
    f"raw={raw_bw}GB/s posted256={posted_256}GB/s posted8={posted_8b}GB/s credit4k={credit_lim_4k}GB/s",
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
