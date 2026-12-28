"""验证 4.3.3 复制与共识配套代码与正文一致性 python3 -B test.py"""
import glob
import itertools
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import replication_consensus as rc

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 确定性复制状态机收敛公理与无仲裁主备网络分区脑裂对比多数派法定人数保护
r1, r2 = rc.DeterministicKVStore(), rc.DeterministicKVStore()
committed_log = [
    ("put", "acct:7", "init", 1001),
    ("append", "acct:7", "+deposit50", 1002),
    ("append", "acct:7", "-fee2", 1005),
]
for entry in committed_log:
    r1.apply_entry(*entry)
    r2.apply_entry(*entry)

part_3 = rc.simulate_split_brain_vs_quorum(total_nodes=3, side_a_nodes=1, side_b_nodes=2)
part_sym = rc.simulate_split_brain_vs_quorum(total_nodes=5, side_a_nodes=2, side_b_nodes=2)
report(
    "rsm_determinism_and_split_brain_vs_majority_quorum",
    r1.data == r2.data
    and r1.data["acct:7"] == ("init+deposit50-fee2", 1005)
    and part_3["unquorumed_diverged"] is True
    and part_3["quorum_active_sides"] == 1
    and "side_b" in part_3["quorum_commits"]
    and part_sym["quorum_active_sides"] == 0,
    f"rsm_val={r1.data['acct:7'][0]} active_sides_3={part_3['quorum_active_sides']}",
)

# 2. 多数派法定人数交集鸽巢原理穷举核验（2f+1=5 节点中任意两个 >=3 集合必共享至少 1 个节点）
nodes_5 = list(range(5))
quorums_5 = [set(c) for k in (3, 4, 5) for c in itertools.combinations(nodes_5, k)]
all_intersect = all(len(q1 & q2) >= 1 for q1 in quorums_5 for q2 in quorums_5)
report(
    "majority_quorum_pigeonhole_intersection",
    len(quorums_5) == 16 and all_intersect,
    f"num_quorums={len(quorums_5)} min_overlap=1",
)

# 3. CRAQ 分摊查询链式复制：干净版本任意节点零回查本地强读，在途脏版本回查尾节点保线性一致性
chain = rc.CRAQChain(num_nodes=3)
v1 = chain.write_propagate_to_tail("k1", "alpha")
chain.write_reverse_ack("k1", v1)  # v1 已全链转为 Clean

# 全部 3 个节点读 Clean 版本均走本地快路径，0 次尾节点版本查询
reads_clean = [chain.read_linearizable(i, "k1") for i in range(3)]
# 发起并发新写 v2="beta"，已抵达尾节点提交，但反向 ACK 尚未传回节点 0 与节点 1（处于 Dirty）
v2 = chain.write_propagate_to_tail("k1", "beta")
val_mid_dirty, mode_mid = chain.read_linearizable(1, "k1")
val_tail, mode_tail = chain.read_linearizable(2, "k1")
# 反向 ACK 抵达后，节点 1 转为 Clean 且旧版本 v1 被自动回收，不再触发尾节点回查
chain.write_reverse_ack("k1", v2)
q_before = chain.tail_queries
val_mid_clean, mode_mid_after = chain.read_linearizable(1, "k1")

report(
    "craq_clean_local_read_and_dirty_tail_query_linearizability",
    all(r == ((1, "alpha"), "local_clean") for r in reads_clean)
    and chain.tail_queries == 1
    and val_mid_dirty == (2, "beta")
    and mode_mid == "tail_version_query"
    and val_tail == (2, "beta")
    and mode_tail == "local_clean"
    and val_mid_clean == (2, "beta")
    and mode_mid_after == "local_clean"
    and chain.tail_queries == q_before
    and len(chain.nodes[1]["k1"]) == 1,
    f"dirty_read={val_mid_dirty} mode={mode_mid} tail_queries={chain.tail_queries}",
)

# 4. 单决议 Paxos 跨交集多数派安全性（迟到提议者见到多个已接受值时必须沿用最高 accepted_n 的值）
accs = [rc.PaxosAcceptor(i) for i in range(5)]
# 模拟旧提议 n=10 仅在少数派 {0, 1} 落盘 "stale_val" 便发生网络中断（尚未全局选定）
for idx in (0, 1):
    accs[idx].on_prepare(10)
    accs[idx].on_accept(10, "stale_val")
# 新提议者以 n=15 在多数派 {1, 2, 3} 运行，因节点 1 汇报 (10, "stale_val")，按 P2c 沿用并全局批准！
r_choose = rc.paxos_run_round(accs, [1, 2, 3], n=15, candidate_v="other_val")

# 再构造一组全新 5 节点集群：n=10 仅写入节点 {0}（未选定），n=14 在 {1, 2, 3} 无历史记录选定 "chosen_v"
accs2 = [rc.PaxosAcceptor(i) for i in range(5)]
accs2[0].on_prepare(10)
accs2[0].on_accept(10, "uncommitted_v")
r_first = rc.paxos_run_round(accs2, [1, 2, 3], n=14, candidate_v="chosen_v")
# 第三位提议者以 n=22 访问多数派 {0, 2, 4}，同时看到节点 0 的 (10, "uncommitted_v") 与节点 2 的 (14, "chosen_v")
# 必须挑选 accepted_n 最高（14 > 10）的 "chosen_v"，绝不能误选编号较低的未提交值或自提新值 "intruder_v"
r_after = rc.paxos_run_round(accs2, [0, 2, 4], n=22, candidate_v="intruder_v")

report(
    "single_decree_paxos_safety_highest_accepted_n_adoption",
    r_choose["chosen"] is True
    and r_choose["value"] == "stale_val"
    and r_first["chosen"] is True
    and r_first["value"] == "chosen_v"
    and r_after["chosen"] is True
    and r_after["adopted_prior"] is True
    and r_after["value"] == "chosen_v",
    f"r_first={r_first['value']} r_after={r_after['value']}",
)

# 5. 双提议者交替抢占活锁（Dueling Proposers）：Prepare 互相抬高承诺号导致 Accept 持续被拒
duel_accs = [rc.PaxosAcceptor(i) for i in range(3)]
ok1, _, _ = rc.paxos_prepare_phase(duel_accs, [0, 1, 2], n=11)  # P1 完成 Prepare(11)
ok2, _, _ = rc.paxos_prepare_phase(duel_accs, [0, 1, 2], n=12)  # P2 抢先插入 Prepare(12)
p1_acks = sum(1 for a in duel_accs if a.on_accept(11, "v_p1"))  # P1 的 Accept(11) 全军覆没
ok3, _, _ = rc.paxos_prepare_phase(duel_accs, [0, 1, 2], n=21)  # P1 重试 Prepare(21)
p2_acks = sum(1 for a in duel_accs if a.on_accept(12, "v_p2"))  # P2 的 Accept(12) 亦全军覆没
report(
    "paxos_dueling_proposers_livelock",
    ok1 and ok2 and ok3 and p1_acks == 0 and p2_acks == 0,
    f"p1_acks={p1_acks} p2_acks={p2_acks} (motivates stable leader)",
)

# 6. 视图戳复制（VR / Multi-Paxos 同构）正常态 1-RTT 复制与主崩溃后的 View Change 无损恢复
vr = rc.VRCluster(num_nodes=3)
c1 = vr.replicate_normal_op(view=0, cmd="set k=10", reachable_ids=[0, 1, 2])
c2 = vr.replicate_normal_op(view=0, cmd="set k=20", reachable_ids=[0, 1])
# 旧主节点 0 试图写第 3 条指令但发生网络隔离（仅写进节点 0 本地日志，未达多数派未提交）
c3_isolated = vr.replicate_normal_op(view=0, cmd="set k=999_isolated", reachable_ids=[0])
# 存活多数派 {1, 2} 触发视图切换进入 view=1（新主为 1 % 3 = 1），保留已提交前 2 条并继续单轮服务
vc_info = vr.run_view_change(new_view=1, quorum_ids=[1, 2])
c4_new_view = vr.replicate_normal_op(view=1, cmd="set k=30", reachable_ids=[1, 2])

report(
    "viewstamped_replication_1rtt_normal_and_view_change",
    c1["committed"] is True
    and c1["rtts"] == 1
    and c2["committed"] is True
    and c3_isolated["committed"] is False
    and vc_info == {"new_primary": 1, "log_len": 2, "commit_num": 2}
    and c4_new_view["committed"] is True
    and vr.replicas[1].log == [(0, "set k=10"), (0, "set k=20"), (1, "set k=30")],
    f"vc={vc_info} final_log_len={len(vr.replicas[1].log)}",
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
