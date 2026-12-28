"""4.3.8 网站架构与云计算教学示意与定量仿真代码（纯 Python 标准库）。

涵盖五个核心系统机制
1. 扇出尾延迟放大解析模型与对冲请求（Hedged Requests）长尾抑制仿真
2. 旁路缓存租约（Lease）防并发脏写回填、防热点惊群击穿与负缓存防穿透
3. 有界负载一致性哈希（Consistent Hashing with Bounded Loads）热点溢出保护
4. 声明式水平触发调谐循环（Reconciliation Loop）与在线离线混部 QoS 驱逐
5. 无服务器计算（Serverless FaaS）缩容至零、微虚拟机快照恢复与保活池权衡
"""

import bisect
import hashlib
import math
import random


# ---------------------------------------------------------------------------
# 1. 扇出尾延迟放大与对冲请求（Dean & Barroso, The Tail at Scale）
# ---------------------------------------------------------------------------

def fanout_tail_prob(single_tail_p, fanout_m):
    """计算 m 个独立并行子请求中至少一个撞上单节点长尾（概率 p）的端到端概率。"""
    return 1.0 - ((1.0 - single_tail_p) ** fanout_m)


def _sample_leaf_latency(rng):
    """生成单节点重尾服务延迟样本（95% 常态 8~12ms，4% 排队 25~40ms，1% 停顿 120~180ms）。"""
    u = rng.random()
    if u < 0.95:
        return 8.0 + 4.0 * rng.random()
    if u < 0.99:
        return 25.0 + 15.0 * rng.random()
    return 120.0 + 60.0 * rng.random()


def percentile(sorted_vals, q):
    """从已排序样本列表中按线性插值提取分位数 q（0 <= q <= 100）。"""
    if not sorted_vals:
        return 0.0
    pos = (len(sorted_vals) - 1) * (q / 100.0)
    lo = int(math.floor(pos))
    hi = int(math.ceil(pos))
    if lo == hi:
        return sorted_vals[lo]
    return sorted_vals[lo] + (sorted_vals[hi] - sorted_vals[lo]) * (pos - lo)


def simulate_fanout_hedged(trials=2000, fanout_m=50, hedge_delay_ms=None, seed=42):
    """仿真并行扇出请求的端到端延迟分位数及对冲请求带来的额外调用比例。"""
    rng = random.Random(seed)
    root_latencies = []
    total_calls = 0
    base_calls = trials * fanout_m
    for _ in range(trials):
        max_leaf = 0.0
        for _ in range(fanout_m):
            first = _sample_leaf_latency(rng)
            total_calls += 1
            if hedge_delay_ms is not None and first > hedge_delay_ms:
                second = _sample_leaf_latency(rng)
                total_calls += 1
                leaf = min(first, hedge_delay_ms + second)
            else:
                leaf = first
            if leaf > max_leaf:
                max_leaf = leaf
        root_latencies.append(max_leaf)
    root_latencies.sort()
    extra_ratio = (total_calls - base_calls) / base_calls
    return {
        "p50": percentile(root_latencies, 50),
        "p95": percentile(root_latencies, 95),
        "p99": percentile(root_latencies, 99),
        "extra_ratio": extra_ratio,
    }


# ---------------------------------------------------------------------------
# 2. 旁路缓存租约（Lease）防并发脏写、防惊群击穿与负缓存防穿透
# ---------------------------------------------------------------------------

NULL_SENTINEL = "__NEGATIVE_CACHE_NULL__"


class LeaseLookAsideCache:
    """带单调租约令牌、冷却窗口与空值负缓存的分布式旁路缓存节点。"""

    def __init__(self, holdoff_sec=5.0):
        self.store = {}          # key -> (value, expire_ts)
        self.leases = {}         # key -> (token_id, grant_ts)
        self.next_token = 1
        self.holdoff_sec = holdoff_sec

    def get_or_lease(self, key, now):
        """读命中直接返回；未命中时在冷却期内仅向首个读者颁发回填租约令牌。"""
        entry = self.store.get(key)
        if entry is not None and entry[1] > now:
            return ("HIT", entry[0])
        active = self.leases.get(key)
        if active is not None and (now - active[1]) < self.holdoff_sec:
            return ("WAIT_RETRY", None)
        token = self.next_token
        self.next_token += 1
        self.leases[key] = (token, now)
        return ("MISS_GRANTED", token)

    def set_with_lease(self, key, value, token, now, ttl_sec=60.0):
        """仅当租约令牌仍有效且匹配时才允许写回缓存，拦截陈旧读回填与穿透。"""
        active = self.leases.get(key)
        if active is None or active[0] != token:
            return "STALE_REJECTED"
        del self.leases[key]
        val = NULL_SENTINEL if value is None else value
        self.store[key] = (val, now + ttl_sec)
        return "STORED"

    def invalidate(self, key):
        """数据库更新后删除缓存键并同步作废在途租约，封堵并发旧值回填。"""
        self.store.pop(key, None)
        self.leases.pop(key, None)


# ---------------------------------------------------------------------------
# 3. 有界负载一致性哈希（Consistent Hashing with Bounded Loads）
# ---------------------------------------------------------------------------

def _hash32(text):
    return int.from_bytes(hashlib.md5(text.encode("utf-8")).digest()[:4], "big")


class BoundedConsistentHash:
    """支持 (1 + epsilon) 容量上界溢出的虚拟节点一致性哈希路由器。"""

    def __init__(self, nodes, vnodes=64, balance_factor=1.25):
        self.vnodes = vnodes
        self.balance_factor = balance_factor
        self.ring = []
        self.nodes = list(nodes)
        for nd in self.nodes:
            for v in range(vnodes):
                self.ring.append((_hash32(f"{nd}#{v}"), nd))
        self.ring.sort()

    def route_batch(self, keys, bounded=True):
        """为一批并发请求分配目标节点，开启有界负载时超限节点自动顺时针溢出。"""
        cap = math.ceil(self.balance_factor * len(keys) / len(self.nodes))
        loads = {nd: 0 for nd in self.nodes}
        assigned = []
        for k in keys:
            idx = bisect.bisect_left(self.ring, (_hash32(k), ""))
            chosen = None
            for step in range(len(self.ring)):
                _, cand = self.ring[(idx + step) % len(self.ring)]
                if (not bounded) or loads[cand] < cap:
                    chosen = cand
                    break
            loads[chosen] += 1
            assigned.append(chosen)
        return loads, cap, assigned


# ---------------------------------------------------------------------------
# 4. 声明式水平触发调谐循环与在线离线混部 QoS 驱逐
# ---------------------------------------------------------------------------

def reconcile_deployment(desired_replicas, desired_version, observed_pods):
    """比较期望状态与观测状态，生成幂等的滚动替换、扩容或缩容调谐动作。"""
    matching = [p for p in observed_pods if p["ready"] and p["version"] == desired_version]
    outdated = [p for p in observed_pods if (not p["ready"]) or p["version"] != desired_version]
    actions = []
    for pod in outdated:
        actions.append(("TERMINATE", pod["name"]))
    need = desired_replicas - len(matching)
    if need > 0:
        for i in range(need):
            actions.append(("CREATE", f"pod-{desired_version}-{len(matching) + i}"))
    elif need < 0:
        for pod in matching[desired_replicas:]:
            actions.append(("TERMINATE", pod["name"]))
    return actions


QOS_RANK = {"BestEffort": 0, "Burstable": 1, "Guaranteed": 2}


class ClusterNodeQoS:
    """模拟单机基于 Requests 准入以及内存超压时按 QoS 等级驱逐离线任务。"""

    def __init__(self, cpu_cap, mem_cap):
        self.cpu_cap = cpu_cap
        self.mem_cap = mem_cap
        self.pods = {}  # name -> dict(qos, cpu_req, mem_req, cpu_use, mem_use)

    def admit(self, name, qos, cpu_req, mem_req, cpu_use, mem_use):
        """准入阶段仅核对已承诺 Requests 总和是否超出物理容量（BestEffort 为 0）。"""
        req_cpu = sum(p["cpu_req"] for p in self.pods.values()) + cpu_req
        req_mem = sum(p["mem_req"] for p in self.pods.values()) + mem_req
        if req_cpu > self.cpu_cap or req_mem > self.mem_cap:
            return False
        self.pods[name] = {
            "qos": qos,
            "cpu_req": cpu_req,
            "mem_req": mem_req,
            "cpu_use": cpu_use,
            "mem_use": mem_use,
        }
        return True

    def enforce_memory_pressure(self):
        """当实际内存占用超限时，按 BestEffort -> Burstable -> Guaranteed 顺序驱逐。"""
        evicted = []
        while sum(p["mem_use"] for p in self.pods.values()) > self.mem_cap:
            victim = min(
                self.pods.items(),
                key=lambda kv: (QOS_RANK[kv[1]["qos"]], -(kv[1]["mem_use"] - kv[1]["mem_req"])),
            )[0]
            evicted.append(victim)
            del self.pods[victim]
        return evicted


# ---------------------------------------------------------------------------
# 5. 无服务器计算缩容至零、微虚拟机快照恢复与保活池仿真
# ---------------------------------------------------------------------------

def simulate_serverless_pool(arrival_sec, exec_sec=0.05, keep_alive_sec=60.0,
                             cold_ms=350.0, warm_ms=2.0):
    """按事件时间戳仿真 FaaS 实例池的冷热启动次数、延迟分布与累计驻留实例秒。"""
    idle_pool = []  # 存放各空闲热实例的最后归还时间戳
    latencies_ms = []
    cold_starts = 0
    instance_sec = 0.0

    for t in arrival_sec:
        fresh_pool = []
        for free_since in idle_pool:
            if t - free_since <= keep_alive_sec:
                fresh_pool.append(free_since)
            else:
                instance_sec += keep_alive_sec
        idle_pool = fresh_pool

        if idle_pool:
            free_since = idle_pool.pop()
            instance_sec += (t - free_since) + exec_sec
            latencies_ms.append(warm_ms + exec_sec * 1000.0)
            idle_pool.append(t + exec_sec)
        else:
            cold_starts += 1
            init_sec = cold_ms / 1000.0
            instance_sec += init_sec + exec_sec
            latencies_ms.append(cold_ms + exec_sec * 1000.0)
            idle_pool.append(t + init_sec + exec_sec)

    for _ in idle_pool:
        instance_sec += keep_alive_sec

    latencies_ms.sort()
    return {
        "cold_starts": cold_starts,
        "p99_ms": percentile(latencies_ms, 99),
        "instance_sec": instance_sec,
    }
