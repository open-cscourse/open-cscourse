"""验证 4.3.1 分布式系统导论与远程过程调用配套代码与正文一致性 python3 test.py"""
import glob
import json
import os
import random
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import rpc_runtime as rpc

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. Varint + ZigZag 编码压缩率与 TLV 前后向模式演进兼容性（含未知字段无损保留与禁用已废弃字段号）
schema_v1 = {1: ("amount", "uint"), 2: ("currency", "str"), 3: ("delta", "sint")}
schema_v2 = {
    1: ("amount", "uint"),
    2: ("currency", "str"),
    3: ("delta", "sint"),
    4: ("trace_id", "str"),
}
msg_v2 = {"amount": 150, "currency": "cny", "delta": -5, "trace_id": "tr-901"}
wire_v2 = rpc.encode_tlv_message(msg_v2, schema_v2)
json_bytes = json.dumps(msg_v2, separators=(",", ":")).encode("utf-8")

# 旧版 v1 网关解码新版 v2 报文，可正常读取 1..3 号字段并将新增 4 号未知字段无损保留透传
parsed_by_v1, unknown_tail = rpc.decode_tlv_message(wire_v2, schema_v1)
reencoded_by_v1 = rpc.encode_tlv_message(parsed_by_v1, schema_v1, unknown_raw=unknown_tail)
parsed_back_v2, rem_unknown = rpc.decode_tlv_message(reencoded_by_v1, schema_v2)

# 若删除 3 号字段后标记为 reserved，收到违规复用 3 号字段的报文将立即检出
reserved_caught = False
try:
    rpc.decode_tlv_message(wire_v2, {1: ("amount", "uint")}, reserved_numbers=(3,))
except ValueError:
    reserved_caught = True

report(
    "tlv_varint_zigzag_and_schema_evolution",
    len(rpc.encode_varint(rpc.zigzag_encode(-1))) == 1
    and rpc.encode_varint(150) == b"\x96\x01"
    and len(wire_v2) < len(json_bytes)
    and parsed_back_v2 == msg_v2
    and rem_unknown == b""
    and reserved_caught,
    f"tlv={len(wire_v2)}B vs json={len(json_bytes)}B unknown={len(unknown_tail)}B",
)

# 2. 至少一次（At-least-once）语义下回包丢失导致非幂等扣款重复执行，而天然幂等覆盖写安全
bare_srv = rpc.DedupAccountServer({"alice": 500, "bob": 500}, enable_dedup=False)
bal_after_dup, tries1 = rpc.call_over_lossy_channel(
    bare_srv, "C7", 1, 0, "deduct", "alice", 100, drop_resp_attempts=(1,)
)
# 天然幂等操作 put_balance 即使遭遇去程丢包 + 回包丢包重传多次，最终状态依然精确为 350
bal_idemp, tries2 = rpc.call_over_lossy_channel(
    bare_srv, "C7", 2, 0, "put_balance", "bob", 350,
    drop_req_attempts=(1,), drop_resp_attempts=(2,)
)
report(
    "at_least_once_duplicate_side_effect_vs_natural_idempotence",
    bal_after_dup == 300 and tries1 == 2 and bal_idemp == 350 and tries2 == 3,
    f"non_idemp_alice={bal_after_dup} (expected 300 bug) natural_idemp_bob={bal_idemp}",
)

# 3. 持久化滑动窗口幂等去重表（含崩溃重启 WAL 恢复与 ack_seq 过期窗口裁剪）
shared_wal = []
dedup_srv = rpc.DedupAccountServer({"alice": 500}, enable_dedup=True, wal_log=shared_wal)
# 第 1 笔调用 seq=1，首传已执行但回包丢失，第 2 次尝试命中去重表直接重放 400
r1, att1 = rpc.call_over_lossy_channel(
    dedup_srv, "C7", 1, 0, "deduct", "alice", 100, drop_resp_attempts=(1,)
)
# 模拟服务端进程断电崩溃并从持久化 WAL 重启恢复内存状态机与去重表
recovered_srv = rpc.DedupAccountServer({"alice": 500}, enable_dedup=True, wal_log=shared_wal)
# 网络中游荡的 seq=1 迟到重传包抵达重启后的服务端，依然命中恢复后的去重表，绝不二次扣款
r1_dup = recovered_srv.handle_rpc("C7", 1, 0, "deduct", "alice", 100)
# 客户端发起 seq=2 并捎带 ack_seq=1，服务端自动裁剪 seq<=1 的旧缓存并扣减至 340
r2, att2 = rpc.call_over_lossy_channel(
    recovered_srv, "C7", 2, 1, "deduct", "alice", 60, drop_req_attempts=(1,)
)
# 已被裁剪水位线淘汰的远古 seq=1 若再次抵达，将被水位线拦截拒绝
stale_rejected = False
try:
    recovered_srv.handle_rpc("C7", 1, 1, "deduct", "alice", 100)
except RuntimeError:
    stale_rejected = True

report(
    "persistent_sliding_window_deduplication_and_crash_recovery",
    r1 == 400
    and r1_dup == 400
    and r2 == 340
    and ("C7", 1) not in recovered_srv.dedup_cache
    and ("C7", 2) in recovered_srv.dedup_cache
    and stale_rejected,
    f"r1={r1} after_crash_dup={r1_dup} r2={r2} cache_size={len(recovered_srv.dedup_cache)}",
)

# 4. 单连接长度前缀分帧与 request_id 乱序异步响应多路复用匹配
chan = rpc.MultiplexClientChannel()
id_slow = chan.send_request("HeavyReport", b"query_year=2026")
id_fast = chan.send_request("PingCache", b"key=hot_user")
# 服务端快请求 id_fast (2) 越过慢请求 id_slow (1) 率先完成并在同一连接上拼帧回传
rx_wire = rpc.pack_response_frame(id_fast, b"HIT_USER_42") + rpc.pack_response_frame(
    id_slow, b"REPORT_DONE"
)
order = chan.on_wire_bytes_received(rx_wire)
report(
    "single_conn_out_of_order_multiplexing",
    order == [id_fast, id_slow]
    and chan.pending[id_fast]["result"] == b"HIT_USER_42"
    and chan.pending[id_slow]["result"] == b"REPORT_DONE",
    f"arrival_order={order}",
)

# 5. 二选一（P2C）客户端负载均衡规避慢节点堆积
rng = random.Random(2026)
nodes = [
    {"endpoint": "10.0.0.1:8080", "healthy": True, "inflight": 18},  # 发生 GC 慢节点积压
    {"endpoint": "10.0.0.2:8080", "healthy": True, "inflight": 1},
    {"endpoint": "10.0.0.3:8080", "healthy": True, "inflight": 2},
    {"endpoint": "10.0.0.4:8080", "healthy": False, "inflight": 0},  # 故障摘除节点
]
picks = [rpc.pick_p2c_backend(nodes, rng)["endpoint"] for _ in range(60)]
report(
    "p2c_load_balancing_avoids_slow_and_unhealthy_nodes",
    "10.0.0.4:8080" not in picks and picks.count("10.0.0.1:8080") == 0,
    f"slow_picks={picks.count('10.0.0.1:8080')}/60",
)

# 6. 全链路截止时间传递（拦截僵尸下游调用）与全抖动指数退避去同步化
ok_chain = rpc.propagate_deadline_chain(
    100.0, [("GatewayA", 15.0), ("AggB", 25.0), ("StoreC", 20.0)], net_hop_ms=2.0
)
expired_chain = rpc.propagate_deadline_chain(
    100.0, [("GatewayA", 25.0), ("AggB", 75.0), ("StoreC", 30.0)], net_hop_ms=3.0
)
jitter_samples = [rpc.full_jitter_backoff_ms(3, base_ms=20.0, cap_ms=640.0, rng=rng) for _ in range(32)]
report(
    "deadline_propagation_and_full_jitter_backoff",
    ok_chain["status"] == "OK"
    and ok_chain["executed"] == ["GatewayA", "AggB", "StoreC"]
    and expired_chain["status"] == "DEADLINE_EXCEEDED"
    and expired_chain["executed"] == ["GatewayA", "AggB"]  # StoreC 在入口前即被预算归零拦截
    and all(0.0 <= x <= 160.0 for x in jitter_samples)
    and len({round(x, 2) for x in jitter_samples}) >= 25,
    f"expired_executed={expired_chain['executed']} ok_rem={ok_chain['remaining_ms']}ms",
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
