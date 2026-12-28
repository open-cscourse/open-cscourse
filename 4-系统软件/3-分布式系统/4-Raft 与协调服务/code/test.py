"""验证 4.3.4 Raft 与协调服务配套代码与正文一致性 python3 test.py"""
import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import raft_coord as rc

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 选举限制（Election Restriction）字典序比较与 Figure 8 旧任期日志幽灵覆盖反例 vs 本任期安全提交
# 候选人末尾任期更高 (3, 2) > (2, 9) 可获票；同任期但长度更短 (4, 3) < (4, 5) 被拒票
elect_cmp_ok = (
    rc.is_candidate_log_up_to_date(3, 2, 2, 9) is True
    and rc.is_candidate_log_up_to_date(4, 3, 4, 5) is False
    and rc.is_candidate_log_up_to_date(4, 5, 4, 5) is True
)
unsafe_branch = rc.reproduce_figure8_scenario(commit_current_term_entry=False)
safe_branch = rc.reproduce_figure8_scenario(commit_current_term_entry=True)
report(
    "election_restriction_and_figure8_commit_rule",
    elect_cmp_ok
    and unsafe_branch["unsafe_commit_at_t4"] == 2
    and unsafe_branch["s5_won_t5"] is True
    and unsafe_branch["s2_log_idx2_val"] == "999"
    and unsafe_branch["s4_applied_x"] == "999"
    and safe_branch["commit_at_t4"] == 3
    and safe_branch["s5_won_t5"] is False
    and safe_branch["s2_x"] == "200",
    f"unsafe_overwritten={unsafe_branch['s2_log_idx2_val']} safe_preserved={safe_branch['s2_x']}",
)

# 2. 崩溃恢复持久化（votedFor 落盘防同任期双投）与日志快照截断及慢副本 InstallSnapshot 追赶
cluster = rc.RaftCluster(["S1", "S2", "S3"])
assert cluster.run_election("S1")
# S2 已在任期 1 投票给 S1 并落盘，断电重启后面对 S3 在同一任期 1 的拉票必须拒绝
s1_term = cluster.nodes["S1"].current_term
cluster.crash_node("S2")
cluster.restart_node("S2")
_, double_vote = cluster.nodes["S2"].handle_request_vote(s1_term, "S3", 0, 0)

# 隔离极慢副本 S3，在 {S1, S2} 上连续写入 5 条数据并在 S1 上生成快照截断前缀日志
cluster.set_partition(["S3"], ["S1", "S2"])
for i in range(1, 6):
    ok_w, _ = cluster.client_write("S1", "C_boot", i, "put", f"k{i}", f"v{i}")
    assert ok_w
cluster.nodes["S1"].take_snapshot()
s1_log_after_snap = len(cluster.nodes["S1"].log)
# 恢复网络后 S1 发现 S3 的 nextIndex <= lastIncludedIndex(5)，自动通过 InstallSnapshot 追平 S3
cluster.heal_network()
cluster.replicate_round("S1")
report(
    "crash_persistence_and_install_snapshot_catchup",
    double_vote is False
    and s1_log_after_snap == 0
    and cluster.nodes["S1"].last_included_index == 5
    and cluster.nodes["S3"].last_included_index == 5
    and cluster.nodes["S3"].kv_store["k5"] == "v5",
    f"double_vote={double_vote} s1_tail_log={s1_log_after_snap} s3_snap_idx={cluster.nodes['S3'].last_included_index}",
)

# 3. 非对称网络分区下孤立旧主直读内存返回陈旧脏数据 vs ReadIndex 轻量心跳确认（零写盘）
c_read = rc.RaftCluster(["S1", "S2", "S3"])
assert c_read.run_election("S1")
assert c_read.client_write("S1", "C0", 1, "put", "route", "v1")[0]
# 分区孤立旧主 S1，多数派 {S2, S3} 选出新主 S2，当选后先提交本任期 noop 再更新 route=v2
c_read.set_partition(["S1"], ["S2", "S3"])
assert c_read.run_election("S2")
c_read.append_on_leader("S2", ("noop",))
c_read.replicate_round("S2")
assert c_read.client_write("S2", "C0", 2, "put", "route", "v2")[0]

# 孤立旧主 S1 本地仍自认 Leader，不安全本地读返回旧值 v1，而 ReadIndex 因心跳未满多数派成功拦截
stale_ok, stale_val = c_read.nodes["S1"].read_local_unsafe("route")
ri_old_ok, ri_old_msg = c_read.read_index_linearizable("S1", "route")
# 新主 S2 执行 ReadIndex 无需写入任何新日志（fsync 次数不增加），直接线性一致返回最新值 v2
fsync_before = c_read.disks["S2"].fsync_count
log_len_before = len(c_read.nodes["S2"].log)
ri_new_ok, ri_new_val = c_read.read_index_linearizable("S2", "route")
report(
    "partitioned_stale_leader_read_vs_zero_write_read_index",
    stale_ok is True
    and stale_val == "v1"
    and ri_old_ok is False
    and ri_old_msg == "QUORUM_UNCONFIRMED"
    and ri_new_ok is True
    and ri_new_val == "v2"
    and len(c_read.nodes["S2"].log) == log_len_before
    and c_read.disks["S2"].fsync_count == fsync_before,
    f"old_local={stale_val} old_read_index={ri_old_msg} new_read_index={ri_new_val}",
)

# 4. 在线集群成员变更，非原子直接 3->5 切换存在不相交双多数派 vs 单节点增删与联合共识交集保证
c3 = ["S1", "S2", "S3"]
c4 = ["S1", "S2", "S3", "S4"]
c5 = ["S1", "S2", "S3", "S4", "S5"]
direct_3_to_5_unsafe = rc.has_disjoint_quorums(c3, c5)
step_3_to_4_safe = not rc.has_disjoint_quorums(c3, c4)
step_4_to_5_safe = not rc.has_disjoint_quorums(c4, c5)
# 联合共识过渡态下，单靠旧多数派 {S1,S2} 或单靠纯新节点侧 {S3,S4,S5} 均无法通过联合仲裁
joint_blocks_old_only = rc.is_joint_consensus_quorum(["S1", "S2"], c3, c5) is False
joint_blocks_new_only = rc.is_joint_consensus_quorum(["S3", "S4", "S5"], c3, c5) is False
joint_accepts_both = rc.is_joint_consensus_quorum(["S1", "S2", "S4"], c3, c5) is True
report(
    "membership_change_quorum_intersection_safety",
    direct_3_to_5_unsafe
    and step_3_to_4_safe
    and step_4_to_5_safe
    and joint_blocks_old_only
    and joint_blocks_new_only
    and joint_accepts_both,
    f"direct_3_5_disjoint={direct_3_to_5_unsafe} single_step_safe={step_3_to_4_safe and step_4_to_5_safe}",
)

# 5. 状态机内嵌幂等去重表跨主切换与快照压缩后的非幂等 Append 单次生效闭环
c_kv = rc.RaftCluster(["S1", "S2", "S3"])
assert c_kv.run_election("S1")
# 客户端发起非幂等追加 seq=1，S1 已提交复制到多数派并在本地生成快照，但假设回包在网络丢失且 S1 随即宕机
ok1, res1 = c_kv.client_write("S1", "Cli9", 1, "append", "cart", "Book;")
c_kv.nodes["S2"].take_snapshot()
c_kv.crash_node("S1")
# S2 当选新主，客户端向新主 S2 重传同一笔 (Cli9, seq=1) 非幂等追加，命中快照恢复的内嵌去重表绝不二次追加
assert c_kv.run_election("S2")
ok1_retry, res1_retry = c_kv.client_write("S2", "Cli9", 1, "append", "cart", "Book;")
ok2, res2 = c_kv.client_write("S2", "Cli9", 2, "append", "cart", "Pen;")
report(
    "rsm_embedded_dedup_across_leader_failover_and_snapshot",
    ok1 and ok1_retry and res1 == "Book;" and res1_retry == "Book;" and ok2 and res2 == "Book;Pen;",
    f"after_failover_retry={res1_retry} seq2={res2}",
)

# 6. 协调服务租约过期触发临时键清理 Watch 推送 + 分布式锁 GC 停顿幻觉与单调防护令牌存储守卫
coord = rc.CoordinationService()
coord.grant_lease(lease_id=101, ttl=10)
rev_reg = coord.put("/services/pay/node1", "10.0.0.8:9000", lease_id=101)
# 客户端 1 获取互斥锁得到 token_1，随后陷入长 GC 停顿导致租约 101 超时被撤销
coord.grant_lease(lease_id=201, ttl=10)
got1, token_1 = coord.acquire_lock("/locks/ledger", "client_1", lease_id=201)
coord.expire_lease(101)
coord.expire_lease(201)
watch_evs = coord.watch_since("/services/pay/", rev_reg)

# 客户端 2 合法获取同一把锁得到严格更大的 token_2，并率先写入存储
coord.grant_lease(lease_id=202, ttl=10)
got2, token_2 = coord.acquire_lock("/locks/ledger", "client_2", lease_id=202)
unfenced_store = rc.FencedStorageServer()
fenced_store = rc.FencedStorageServer()
unfenced_store.write_unfenced("ledger.db", "V2_from_client2")
fenced_store.write_fenced("ledger.db", "V2_from_client2", token_2)

# 客户端 1 从 GC 停顿中苏醒，发出迟到的僵尸写入请求
unfenced_store.write_unfenced("ledger.db", "V1_stale_zombie")
zombie_accepted = fenced_store.write_fenced("ledger.db", "V1_stale_zombie", token_1)
report(
    "lease_watch_and_distributed_lock_fencing_token",
    got1
    and got2
    and token_2 > token_1
    and [e[1] for e in watch_evs] == ["PUT", "DELETE"]
    and unfenced_store.data["ledger.db"] == "V1_stale_zombie"
    and zombie_accepted is False
    and fenced_store.data["ledger.db"] == "V2_from_client2",
    f"tokens=({token_1}->{token_2}) unfenced={unfenced_store.data['ledger.db']} fenced={fenced_store.data['ledger.db']}",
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
