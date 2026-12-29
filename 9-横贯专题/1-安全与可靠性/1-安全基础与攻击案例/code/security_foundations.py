"""9.1.1 安全基础与攻击案例教学示意代码（信任边界审计、无状态 SYN Cookie、贝叶斯基率谬误与因果溯源图）。"""
from __future__ import annotations

import hashlib
import hmac


def audit_trust_boundary(
    channels: list[dict[str, object]],
    granted_perms: dict[str, set[str]],
    required_perms: dict[str, set[str]],
) -> dict[str, object]:
    """核验跨信任边界通道的完全仲裁以及各组件的最小权限与默认拒绝策略。"""
    unmediated = [str(c["name"]) for c in channels if c.get("crosses_boundary") and not c.get("mediated")]
    wildcard = [c for c, g in granted_perms.items() if "*" in g]
    excess = {c: g - required_perms.get(c, set()) - {"*"} for c, g in granted_perms.items()
              if g - required_perms.get(c, set()) - {"*"}}
    ok = not unmediated and not excess and not wildcard
    return {"compliant": ok, "unmediated_channels": unmediated,
            "excess_permissions": excess, "default_allow_components": wildcard}


def _cookie_tag24(secret: bytes, flow_id: str, client_isn: int, slot: int, mss_idx: int) -> int:
    msg = f"{flow_id}|{client_isn}|{slot}|{mss_idx}".encode("utf-8")
    digest = hmac.new(secret, msg, hashlib.sha256).digest()
    return int.from_bytes(digest[:3], "big")


def syn_cookie_make(secret: bytes, flow_id: str, client_isn: int, time_slot: int, mss_idx: int) -> int:
    """将时间槽、最大报文段索引与 24 位消息认证码编码为无状态 32 位服务端初始序号。"""
    s5, m3 = time_slot & 0x1F, mss_idx & 0x07
    return (s5 << 27) | (m3 << 24) | _cookie_tag24(secret, flow_id, client_isn, s5, m3)

def syn_cookie_verify(
    secret: bytes, flow_id: str, client_isn: int, ack_num: int, now_slot: int, max_age: int = 2
) -> int | None:
    """收到第三次握手 ACK 时无状态还原并校验令牌，合法则返回客户端通告的 MSS 索引。"""
    cookie = (ack_num - 1) & 0xFFFFFFFF
    s5, m3, tag24 = (cookie >> 27) & 0x1F, (cookie >> 24) & 0x07, cookie & 0xFFFFFF
    if ((now_slot - s5) & 0x1F) > max_age:
        return None
    exp = _cookie_tag24(secret, flow_id, client_isn, s5, m3)
    return m3 if hmac.compare_digest(f"{tag24:06x}", f"{exp:06x}") else None


def half_open_queue_bytes(pending_syns: int, entry_bytes: int = 256, use_cookie: bool = False) -> int:
    """对比传统有状态半连接队列与开启无状态 SYN Cookie 时的服务端待握手连接内存占用。"""
    return 0 if use_cookie else pending_syns * entry_bytes


def reflection_amplified_gbps(bot_count: int, bot_uplink_mbps: float, amp_factor: float) -> float:
    """估算僵尸网络结合开放反射源产生的汇聚放大攻击峰值带宽（单位 Gbps）。"""
    return (bot_count * bot_uplink_mbps * amp_factor) / 1000.0


def ids_bayesian_ppv(base_rate: float, tpr: float, fpr: float, stages: int = 1) -> float:
    """计算单路或多路条件独立正交检测器联合告警下的贝叶斯精确率 P(Attack | Alert)。"""
    true_pos = base_rate * pow(tpr, stages)
    false_pos = (1.0 - base_rate) * pow(fpr, stages)
    total_alerts = true_pos + false_pos
    return 0.0 if total_alerts == 0.0 else true_pos / total_alerts


def trace_provenance(
    events: list[tuple[int, str, str, str]], alert_node: str, alert_time: int
) -> dict[str, object]:
    """按单调时间戳约束在系统调用因果图上执行反向零号入口寻根与正向受污染集合追踪。"""
    ordered = sorted(events, key=lambda e: e[0])
    latest: dict[str, int] = {alert_node: alert_time}
    for _ in range(len(ordered)):
        for ts, src, dst, _ in reversed(ordered):
            if dst in latest and ts <= latest[dst] and ts > latest.get(src, -1):
                latest[src] = ts
    roots = sorted(n for n in latest if n.startswith("sock:"))
    earliest = {r: min(t for t, s, d, _ in ordered if s == r and d in latest and t <= latest[d]) for r in roots}
    for _ in range(len(ordered)):
        for ts, src, dst, _ in ordered:
            if src in earliest and ts >= earliest[src] and ts < earliest.get(dst, ts + 1):
                earliest[dst] = ts
    return {"backward_suspects": sorted(latest), "entry_roots": roots, "contaminated_set": sorted(earliest)}
