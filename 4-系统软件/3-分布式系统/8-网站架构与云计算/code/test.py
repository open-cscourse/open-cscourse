"""验证 4.3.8 网站架构与云计算配套代码与正文及幻灯片一致性（运行命令为 python3 test.py）。"""

import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import web_cloud as wc

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 扇出尾延迟放大解析概率与对冲请求（Hedged Requests）抑制长尾验证
p_m100 = wc.fanout_tail_prob(0.01, 100)
p_m50 = wc.fanout_tail_prob(0.01, 50)
no_hedge = wc.simulate_fanout_hedged(trials=2000, fanout_m=50, hedge_delay_ms=None, seed=42)
hedged = wc.simulate_fanout_hedged(trials=2000, fanout_m=50, hedge_delay_ms=15.0, seed=42)
report(
    "fanout_tail_and_hedged_requests",
    abs(p_m100 - 0.6339676587) < 1e-6
    and abs(p_m50 - 0.3949939328) < 1e-6
    and no_hedge["p99"] > 170.0
    and hedged["p99"] < 55.0
    and 0.03 <= hedged["extra_ratio"] <= 0.07,
    f"P(m=100)={p_m100:.4f} raw_p99={no_hedge['p99']:.1f}ms "
    f"hedged_p99={hedged['p99']:.1f}ms extra={hedged['extra_ratio']:.4f}",
)

# 2. 旁路缓存租约拦截并发脏写回填、遏制百并发热点惊群及空值负缓存防穿透
cache = wc.LeaseLookAsideCache(holdoff_sec=5.0)
# 场景 A 读者 R1 未命中拿到租约 1 并从数据库读出旧值 v1，写者随后更新数据库为 v2 并使缓存失效
st_r1, tok1 = cache.get_or_lease("profile:7", now=10.0)
cache.invalidate("profile:7")
res_stale = cache.set_with_lease("profile:7", "v1_stale", tok1, now=10.2)
# 场景 B 100 个并发请求同时读过期热点键，仅首个请求获批回源查询数据库，其余 99 个进入短暂等待
herd_results = [cache.get_or_lease("hot:item", now=20.0 + i * 0.001) for i in range(100)]
granted = [tok for status, tok in herd_results if status == "MISS_GRANTED"]
waited = [1 for status, _ in herd_results if status == "WAIT_RETRY"]
cache.set_with_lease("hot:item", "flash_sale_data", granted[0], now=20.15)
hit_after = cache.get_or_lease("hot:item", now=20.20)
# 场景 C 查询不存在主键时写入短生存期空值哨兵，后续穿透流量被缓存直接拦截
_, tok_null = cache.get_or_lease("ghost:999", now=30.0)
cache.set_with_lease("ghost:999", None, tok_null, now=30.05, ttl_sec=10.0)
neg_hit = cache.get_or_lease("ghost:999", now=31.0)
report(
    "lease_cache_consistency_and_stampede",
    st_r1 == "MISS_GRANTED"
    and res_stale == "STALE_REJECTED"
    and len(granted) == 1
    and len(waited) == 99
    and hit_after == ("HIT", "flash_sale_data")
    and neg_hit == ("HIT", wc.NULL_SENTINEL),
    f"stale={res_stale} granted={len(granted)} waited={len(waited)} neg={neg_hit[1]}",
)

# 3. 有界负载一致性哈希在突发热点倾斜下的 (1 + epsilon) 节点容量封顶验证
bch = wc.BoundedConsistentHash(["C1", "C2", "C3", "C4"], vnodes=64, balance_factor=1.25)
# 构造 400 次请求，其中 240 次集中访问同一个突发超热商品键，其余 160 次均匀访问普通键
skewed_keys = ["celeb_post:1"] * 240 + [f"normal_post:{i}" for i in range(160)]
unbounded_loads, _, _ = bch.route_batch(skewed_keys, bounded=False)
bounded_loads, cap, _ = bch.route_batch(skewed_keys, bounded=True)
report(
    "consistent_hashing_bounded_loads",
    max(unbounded_loads.values()) >= 260
    and cap == 125
    and max(bounded_loads.values()) <= cap,
    f"unbounded_max={max(unbounded_loads.values())} bounded_max={max(bounded_loads.values())} cap={cap}",
)

# 4. 声明式水平触发调谐循环与在线离线混部 QoS 分级驱逐验证
observed = [
    {"name": "pod-v1-0", "version": "v1", "ready": True},
    {"name": "pod-v2-0", "version": "v2", "ready": True},
    {"name": "pod-v2-1", "version": "v2", "ready": False},
]
acts = wc.reconcile_deployment(desired_replicas=3, desired_version="v2", observed_pods=observed)

node = wc.ClusterNodeQoS(cpu_cap=16, mem_cap=64)
# 在线核心服务申请 Guaranteed（8C/32G）与 Burstable（4C/16G），实际常态仅用 26G 内存
ad1 = node.admit("pay-guaranteed", "Guaranteed", 8, 32, 6, 20)
ad2 = node.admit("feed-burstable", "Burstable", 4, 16, 2, 6)
# 离线批处理以 BestEffort（0 请求配额）回收利用闲置的 38G 内存空间中的 24G
ad3 = node.admit("train-besteffort", "BestEffort", 0, 0, 6, 24)
# 超额在线服务（再申请 6C/24G，使总 Requests 达 72G > 64G）被准入控制拒绝
ad_reject = node.admit("extra-online", "Guaranteed", 6, 24, 4, 20)
# 在线服务迎来流量高峰，内存实际占用升至 32G + 18G = 50G，总实际占用达 74G > 64G 触发驱逐
node.pods["pay-guaranteed"]["mem_use"] = 32
node.pods["feed-burstable"]["mem_use"] = 18
evicted = node.enforce_memory_pressure()
report(
    "declarative_reconcile_and_qos_eviction",
    acts == [("TERMINATE", "pod-v1-0"), ("TERMINATE", "pod-v2-1"),
             ("CREATE", "pod-v2-1"), ("CREATE", "pod-v2-2")]
    and ad1 and ad2 and ad3 and (not ad_reject)
    and evicted == ["train-besteffort"]
    and "pay-guaranteed" in node.pods and "feed-burstable" in node.pods,
    f"actions={len(acts)} evicted={evicted}",
)

# 5. 无服务器计算缩容至零、微虚拟机快照恢复与保活窗口成本延迟对比
# 构造一天（3600 秒窗口示例）内三波突发流量（每波 20 个间隔 1 秒的请求，波间静默 900 秒）
arrivals = (
    [10.0 + i for i in range(20)]
    + [950.0 + i for i in range(20)]
    + [1900.0 + i for i in range(20)]
)
full_cold = wc.simulate_serverless_pool(arrivals, keep_alive_sec=60.0, cold_ms=350.0)
snap_fast = wc.simulate_serverless_pool(arrivals, keep_alive_sec=60.0, cold_ms=28.0)
no_keep = wc.simulate_serverless_pool(arrivals, keep_alive_sec=0.0, cold_ms=350.0)
always_on_sec = 3600.0
report(
    "serverless_snapshot_and_scale_to_zero",
    full_cold["cold_starts"] == 3
    and no_keep["cold_starts"] == 60
    and snap_fast["p99_ms"] < 85.0
    and full_cold["p99_ms"] >= 390.0
    and snap_fast["instance_sec"] < always_on_sec * 0.08,
    f"cold_60s={full_cold['cold_starts']} full_p99={full_cold['p99_ms']:.1f}ms "
    f"snap_p99={snap_fast['p99_ms']:.1f}ms inst_sec={snap_fast['instance_sec']:.1f}s/{always_on_sec:.0f}s",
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
