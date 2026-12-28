"""验证 4.3.9 对等系统与分布式操作系统配套代码及正文与幻灯片逐字一致性。"""
import glob
import os
import random
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import p2p_dos as pd

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 反熵 Push / Pull / Push-Pull 尾部二次收敛对比与 Bayou 离线日程合并
tr_push = pd.anti_entropy_theory_trace(256, 12, mode="push")
tr_pull = pd.anti_entropy_theory_trace(256, 12, mode="pull")
tr_pp = pd.anti_entropy_theory_trace(256, 12, mode="push-pull")
avg_push = sum(pd.simulate_anti_entropy_rounds(256, "push", seed=s) for s in range(20)) / 20
avg_pp = sum(pd.simulate_anti_entropy_rounds(256, "push-pull", seed=s) for s in range(20)) / 20

primary = pd.BayouReplica("R0_primary", is_primary=True)
laptop_a = pd.BayouReplica("R1_alice", is_primary=False)
laptop_b = pd.BayouReplica("R2_bob", is_primary=False)
# 两台离线笔记本并发预约同一会议室 R101 的 14_00 时段，各自附带备选时段合并逻辑
laptop_a.submit_booking("R101", "14_00", "15_00", "Alice")
laptop_b.submit_booking("R101", "14_00", "16_00", "Bob")
# 尚未与主副本同步前，两机成对反熵即可按确定性时间戳顺序收敛到同一暂定日程视图
laptop_a.anti_entropy_sync(laptop_b)
tentative_same = laptop_a.calendar == laptop_b.calendar
# 随后与主副本同步，暂定写入转为全局已提交前缀且全网日程一致无覆盖丢失
laptop_a.anti_entropy_sync(primary)
laptop_b.anti_entropy_sync(primary)
report(
    "gossip_anti_entropy_and_bayou_merge",
    tr_pp[10] < tr_pull[10] < tr_push[10]
    and avg_pp < avg_push - 2.0
    and tentative_same
    and len(primary.committed_log) == 2
    and laptop_a.tentative_log == []
    and primary.calendar == {("R101", "14_00"): "Alice", ("R101", "16_00"): "Bob"}
    and laptop_b.calendar == primary.calendar,
    f"s10_push={tr_push[10]:.2e} s10_pp={tr_pp[10]:.2e} avg_rounds=({avg_push:.2f},{avg_pp:.2f}) cal={primary.calendar}",
)

# 2. Chord O(log N) 指状表路由、动态入网稳定化协议与 Kademlia 异或距离收敛
# (a) 6 位小环教学示例，包含 7 个节点 [4, 14, 21, 32, 38, 48, 56]
small_ids = [4, 14, 21, 32, 38, 48, 56]
small_dir = {}
boot = None
for nid in small_ids:
    node = pd.ChordNode(nid, m_bits=6)
    small_dir[nid] = node
    node.join(boot, small_dir)
    if boot is None:
        boot = node
    for _ in range(len(small_dir) * 2):
        for u in list(small_dir.values()):
            u.stabilize(small_dir)
for u in small_dir.values():
    u.fix_fingers(small_dir)

succ_54, hops_4_to_54 = small_dir[4].find_successor(54, small_dir)

# (b) 10 位环 64 个节点动态加入并稳定化，测量全对全查询平均跳数（理论约 1/2 log2(64) = 3 跳）
rng = random.Random(7)
ids64 = sorted(rng.sample(range(1024), 64))
dir64 = {}
boot64 = None
for nid in ids64:
    nd = pd.ChordNode(nid, m_bits=10)
    dir64[nid] = nd
    nd.join(boot64, dir64)
    if boot64 is None:
        boot64 = nd
    for _ in range(4):
        for u in dir64.values():
            u.stabilize(dir64)
for _ in range(64):
    for u in dir64.values():
        u.stabilize(dir64)
for u in dir64.values():
    u.fix_fingers(dir64)

ring_intact = all(
    dir64[ids64[i]].successor == ids64[(i + 1) % 64]
    and dir64[ids64[i]].predecessor == ids64[i - 1]
    for i in range(64)
)
probe_hops = []
exact_match = True
for q in range(0, 1024, 16):
    expected = next((x for x in ids64 if x >= q), ids64[0])
    got, h = dir64[ids64[0]].find_successor(q, dir64)
    if got != expected:
        exact_match = False
    probe_hops.append(h)
avg_hops = sum(probe_hops) / len(probe_hops)
max_hops = max(probe_hops)

kad_path, kad_rem = pd.kademlia_xor_lookup(ids64, ids64[0], ids64[45], m_bits=10)
kad_dists = [u ^ ids64[45] for u in kad_path]
kad_monotone = all(kad_dists[i] > kad_dists[i + 1] for i in range(len(kad_dists) - 1))
report(
    "chord_stabilize_routing_and_kademlia_xor",
    succ_54 == 56
    and hops_4_to_54 == 2
    and ring_intact
    and exact_match
    and 2.2 <= avg_hops <= 3.5
    and max_hops <= 6
    and kad_rem == 0
    and kad_monotone,
    f"small(4->54)=(succ={succ_54},hops={hops_4_to_54},f4={small_dir[4].finger}) avg_hops64={avg_hops:.2f} max={max_hops} kad_hops={len(kad_path)-1}",
)

# 3. Merkle 哈希树 O(d log K) 增量对账与 BitTorrent 稀缺优先及一报还一报激励
base_kvs = [(f"k{i:03d}", f"v{i}") for i in range(64)]
peer_kvs = list(base_kvs)
peer_kvs[19] = ("k019", "v19_updated")
lv_a = pd.build_merkle_levels(base_kvs)
lv_b = pd.build_merkle_levels(peer_kvs)
diffs, hash_cmps = pd.merkle_reconcile_diff(lv_a, lv_b)

rarest = pd.select_rarest_piece(
    local_have={0, 1},
    peer_bitfields=[{0, 1, 2, 3}, {1, 2, 4}, {0, 2, 3}, {2, 3}],
)
unchoked = pd.tit_for_tat_unchoke(
    {"P_fast": 820, "P_mid1": 540, "P_mid2": 410, "P_slow": 190, "P_freerider": 0, "P_low": 60},
    regular_slots=4,
    optimistic_peer="P_newcomer",
)
report(
    "merkle_reconcile_and_bittorrent_incentives",
    diffs == [19]
    and hash_cmps == 13
    and rarest == 4
    and unchoked == ["P_fast", "P_mid1", "P_mid2", "P_slow", "P_newcomer"]
    and "P_freerider" not in unchoked,
    f"merkle_cmps={hash_cmps}/64 rarest={rarest} unchoked={unchoked}",
)

# 4. 惰性释放一致性（LRC）软件 DSM 孪生页与差异合并消除伪共享颠簸
seq_xfers = pd.count_sequential_false_sharing_transfers(50)
n0 = pd.LRCNode(0, num_nodes=2, page_words=16)
n1 = pd.LRCNode(1, num_nodes=2, page_words=16)
# 两节点在同一 4 KiB 虚拟页的不同偏移（0..3 与 8..11）各执行 50 次循环写，期间零跨网传输
for step in range(1, 51):
    n0.write_word(step % 4, 100 + step)
    n1.write_word(8 + (step % 4), 200 + step)
diffs0, vc0 = n0.release()
n1.acquire_from(diffs0, vc0)
# n1 读取偏移 2 时按需触发一次缺页合并，同时完好保留自身在偏移 8..11 的并发修改
val_from_n0 = n1.read_word(2)
val_own_n1 = n1.read_word(10)
diffs1, vc1 = n1.release()
n0.acquire_from(diffs1, vc1)
report(
    "lrc_dsm_twin_diff_false_sharing",
    seq_xfers == 100
    and len(diffs0) == 1
    and val_from_n0 == 150
    and val_own_n1 == 250
    and n0.read_word(10) == 250
    and n0.page[:4] == n1.page[:4]
    and n0.page[8:12] == n1.page[8:12],
    f"seq_page_xfers={seq_xfers} lrc_sync_msgs=2 merged_slice=({n1.page[:4]},{n1.page[8:12]})",
)

# 5. Plan 9 进程级私有命名空间克隆（rfork）与远端 9P 服务联合挂载隔离
parent_ns = pd.Plan9Namespace()
parent_ns.bind("/bin", {"ls": "local_elf_ls", "cat": "local_elf_cat"}, mode="REPLACE")
parent_ns.bind("/net", {"tcp/clone": "local_nic_stack"}, mode="REPLACE")

worker_ns = parent_ns.rfork_nameg()
# 子进程将远端网关的 9P 网络协议栈覆盖挂载至自身 /net，并在 /bin 前置绑定远端工具目录
worker_ns.bind("/net", {"tcp/clone": "remote_gateway_9p_tcp"}, mode="REPLACE")
worker_ns.bind("/bin", {"gpu_run": "remote_9p_launcher"}, mode="BEFORE")
report(
    "plan9_per_process_namespace_isolation",
    parent_ns.open_read("/net/tcp/clone") == "local_nic_stack"
    and worker_ns.open_read("/net/tcp/clone") == "remote_gateway_9p_tcp"
    and worker_ns.open_read("/bin/gpu_run") == "remote_9p_launcher"
    and worker_ns.open_read("/bin/ls") == "local_elf_ls",
    f"parent_net={parent_ns.open_read('/net/tcp/clone')} child_net={worker_ns.open_read('/net/tcp/clone')}",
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
