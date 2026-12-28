"""验证 4.3.6 分布式存储配套代码与正文及幻灯片一致性（运行命令为 python3 test.py）。"""
import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import dist_storage as ds

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. GFS 主块租约至少一次原子记录追加、尾部零填充与读取端幂等去重
chunk = ds.GFSChunkGroup(chunk_cap=48)
s1, off1 = chunk.record_append("R1", b"alpha")
# 模拟 CS3 写入失败导致部分副本填充零字节，客户端重试同一记录落入新偏移
s2, off2 = chunk.record_append("R2", b"bravo", drop_replica="CS3")
s3, off3 = chunk.record_append("R2", b"bravo")
s4, off4 = chunk.record_append("R3", b"delta")
# 剩余空间（8 字节）不足以容纳下一条 10 字节记录，触发尾部零填充并通知切换至新块
s5, _ = chunk.record_append("R4", b"echo1")
view_cs1 = chunk.scan_dedup("CS1")
view_cs3 = chunk.scan_dedup("CS3")
report(
    "gfs_record_append_at_least_once",
    s1 == "OK"
    and s2 == "PARTIAL_ERR_RETRY"
    and s3 == "OK"
    and off3 > off2
    and s4 == "OK"
    and s5 == "RETRY_NEXT_CHUNK"
    and len(chunk.buffers["CS1"]) == 48
    and view_cs1 == view_cs3 == [("R1", b"alpha"), ("R2", b"bravo"), ("R3", b"delta")],
    f"offsets=({off1},{off2},{off3},{off4}) dedup={view_cs3}",
)

# 2. 一致性哈希环虚拟节点负载均衡与扩缩容 O(1/N) 最小数据迁移对比取模哈希
nodes4 = ["N1", "N2", "N3", "N4"]
ring_raw = ds.ConsistentHashRing(vnodes=1)
ring_vn = ds.ConsistentHashRing(vnodes=128)
for nd in nodes4:
    ring_raw.add_node(nd)
    ring_vn.add_node(nd)

keys = [f"user_key_{i}" for i in range(4000)]
cnt_raw = {nd: 0 for nd in nodes4}
cnt_vn = {nd: 0 for nd in nodes4}
before_owner = {}
for k in keys:
    cnt_raw[ring_raw.preference_list(k, 1)[0]] += 1
    owner = ring_vn.preference_list(k, 1)[0]
    cnt_vn[owner] += 1
    before_owner[k] = owner

cv_raw = ds.load_cv(cnt_raw)
cv_vn = ds.load_cv(cnt_vn)

# 从 4 节点扩容至 5 节点，测量一致性哈希迁移比例（理论期望 1/5 = 0.20）与取模迁移比例（约 4/5 = 0.80）
ring_vn.add_node("N5")
moved_ch = sum(1 for k in keys if ring_vn.preference_list(k, 1)[0] != before_owner[k]) / len(keys)
moved_mod = sum(1 for i in range(4000) if (i % 4) != (i % 5)) / 4000
report(
    "consistent_hash_vnodes_and_migration",
    cv_vn < 0.12 and cv_vn < cv_raw and (0.16 <= moved_ch <= 0.24) and moved_mod >= 0.78,
    f"cv_raw={cv_raw:.3f} cv_v128={cv_vn:.3f} moved_ch={moved_ch:.3f} moved_mod={moved_mod:.3f}",
)

# 3. Dynamo 宽松法定人数写入、提示移交恢复以及并发向量时钟兄弟版本合并
dyn = ds.DynamoCluster(["A", "B", "C", "D", "E"], n=3, r=2, w=2, vnodes=64)
pref = dyn.ring.preference_list("cart:42", 5)
# 令前 3 个原主副本中的后 2 个暂时离线，严格法定人数将拒绝，宽松法定人数借替补节点成功写满 W=2
dyn.alive.discard(pref[1])
dyn.alive.discard(pref[2])
strict_ok, _, _ = dyn.put("cart:42", ["book"], "client1", sloppy=False)
sloppy_ok, vc1, ack_nodes = dyn.put("cart:42", ["book"], "client1", sloppy=True)
dyn.alive.update([pref[1], pref[2]])
handed = dyn.handoff_hints()

# 模拟两个客户端基于同一祖先版本 vc1 并发添加商品，读取时保留两个并发兄弟版本供购物车求并集
_, vc_a, _ = dyn.put("cart:42", ["book", "pen"], "clientA", context_vc=vc1)
_, vc_b, _ = dyn.put("cart:42", ["book", "lamp"], "clientB", context_vc=vc1)
read_ok, siblings = dyn.get("cart:42")
sib_vals = sorted(val for _, val in siblings)
report(
    "dynamo_sloppy_quorum_and_vclock",
    (not strict_ok)
    and sloppy_ok
    and handed == 1
    and read_ok
    and sib_vals == [["book", "lamp"], ["book", "pen"]],
    f"acks={ack_nodes} handed={handed} siblings={sib_vals}",
)

# 4. 强一致分片键值服务单调配置纪元防护与在线零脑裂原子迁移
g1, g2 = ds.ShardGroup("G1"), ds.ShardGroup("G2")
g1.active_epoch["S_user"] = 1
r_init = g1.client_put("S_user", 1, "u100", "v1")
copied = ds.migrate_shard_atomic(g1, g2, "S_user", new_epoch=2)
# 缓存了旧路由表（epoch=1）的慢客户端继续写向源组 G1 必然被拦截，新纪元（epoch=2）写向 G2 成功
r_stale_src = g1.client_put("S_user", 1, "u100", "split_brain_dirty")
r_stale_dst = g2.client_put("S_user", 1, "u100", "stale_epoch_write")
r_new_dst = g2.client_put("S_user", 2, "u100", "v2")
report(
    "sharded_kv_epoch_atomic_migration",
    r_init == "OK"
    and copied == 1
    and r_stale_src == "ERR_STALE_EPOCH"
    and r_stale_dst == "ERR_STALE_EPOCH"
    and r_new_dst == "OK"
    and ("S_user" not in g1.data)
    and g2.data["S_user"]["u100"] == "v2",
    f"src_after={r_stale_src} dst_v={g2.data['S_user']['u100']}",
)

# 5. Aurora 日志即数据库 4/6 跨可用区容错与存储侧按历史 LSN 页面物化
aurora = ds.AuroraStorageCluster()
ok1, lsn1, _ = aurora.append_redo("P7", "bal_alice", 1000)
# 整个 AZ1（2 个存储节点）断联，剩余 4/6 存活仍满足写多数派 V_W=4，持续无阻塞提交
aurora.alive.difference_update(["AZ1_S1", "AZ1_S2"])
ok2, lsn2, acks2 = aurora.append_redo("P7", "bal_bob", 500)
ok3, lsn3, _ = aurora.append_redo("P7", "bal_alice", 850)
# 再叠加 AZ2 坏 1 台（共损毁 AZ+1 = 3 台），写入安全暂停，但剩余 3/6 仍满足读多数派 V_R=3 且零已提交数据丢失
aurora.alive.discard("AZ2_S3")
ok_over_fault, _, _ = aurora.append_redo("P7", "bal_bob", 999)
r_hist_ok, page_at_lsn2 = aurora.read_page_at_lsn("P7", lsn2)
r_latest_ok, page_at_lsn3 = aurora.read_page_at_lsn("P7", lsn3)
# 故障可用区恢复并通过后台对等反熵补齐缺失的 LSN 日志段
aurora.alive.update(["AZ1_S1", "AZ1_S2", "AZ2_S3"])
aurora.gossip_fill_gaps()
report(
    "aurora_quorum_and_lsn_materialization",
    ok1
    and ok2
    and acks2 == 4
    and ok3
    and (not ok_over_fault)
    and r_hist_ok
    and page_at_lsn2 == {"bal_alice": 1000, "bal_bob": 500}
    and r_latest_ok
    and page_at_lsn3 == {"bal_alice": 850, "bal_bob": 500}
    and len(aurora.redo_logs["AZ1_S1"]) == 3,
    f"page@lsn2={page_at_lsn2} page@lsn3={page_at_lsn3}",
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
