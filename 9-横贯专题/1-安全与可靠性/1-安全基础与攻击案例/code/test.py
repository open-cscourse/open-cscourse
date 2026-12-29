"""验证 9.1.1 安全基础与攻击案例配套代码与正文及幻灯片一致性 python3 test.py"""
import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import security_foundations as sf

ok = True


def report(name: str, cond: bool, detail: str = "") -> None:
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 脆弱单体与最小 TCB 信任边界审计（检出未仲裁调试旁路、通配符默认放行与超额权限）
bad_channels = [
    {"name": "https_ingress", "crosses_boundary": True, "mediated": True},
    {"name": "legacy_debug_port", "crosses_boundary": True, "mediated": False},
    {"name": "local_ipc", "crosses_boundary": False, "mediated": False},
]
bad_granted = {
    "media_parser": {"read_socket", "parse_buf", "read_private_key"},
    "admin_helper": {"*"},
}
req_perms = {
    "media_parser": {"read_socket", "parse_buf"},
    "admin_helper": {"reload_cfg"},
}
res_bad = sf.audit_trust_boundary(bad_channels, bad_granted, req_perms)

good_channels = [
    {"name": "https_ingress", "crosses_boundary": True, "mediated": True},
    {"name": "local_ipc", "crosses_boundary": False, "mediated": False},
]
good_granted = {
    "media_parser": {"read_socket", "parse_buf"},
    "admin_helper": {"reload_cfg"},
}
res_good = sf.audit_trust_boundary(good_channels, good_granted, req_perms)
report(
    "trust_boundary_audit",
    (not res_bad["compliant"])
    and res_bad["unmediated_channels"] == ["legacy_debug_port"]
    and res_bad["excess_permissions"] == {"media_parser": {"read_private_key"}}
    and res_bad["default_allow_components"] == ["admin_helper"]
    and bool(res_good["compliant"]),
    f"bad_bypass={res_bad['unmediated_channels']} good={res_good['compliant']}",
)

# 2. 无状态 SYN Cookie 生成、合法握手还原、伪造与过期拦截以及半连接内存对比
secret = b"911-kernel-syn-secret-key"
flow = "198.51.100.7:52410->203.0.113.5:443"
c_isn = 0x1A2B3C4D
srv_isn = sf.syn_cookie_make(secret, flow, c_isn, time_slot=10, mss_idx=5)
mss_ok = sf.syn_cookie_verify(secret, flow, c_isn, ack_num=(srv_isn + 1) & 0xFFFFFFFF, now_slot=11)
mss_forged = sf.syn_cookie_verify(secret, flow, c_isn, ack_num=(srv_isn + 2) & 0xFFFFFFFF, now_slot=11)
mss_expired = sf.syn_cookie_verify(secret, flow, c_isn, ack_num=(srv_isn + 1) & 0xFFFFFFFF, now_slot=14)
mem_stateful = sf.half_open_queue_bytes(1_000_000, entry_bytes=256, use_cookie=False)
mem_cookie = sf.half_open_queue_bytes(1_000_000, entry_bytes=256, use_cookie=True)
report(
    "stateless_syn_cookie",
    mss_ok == 5 and mss_forged is None and mss_expired is None and mem_stateful == 256_000_000 and mem_cookie == 0,
    f"mss={mss_ok} stateful_MB={mem_stateful // 1_000_000} cookie_B={mem_cookie}",
)

# 3. 入侵检测系统贝叶斯基率谬误核算与正交双传感器联合关联压降误报
ppv_single = sf.ids_bayesian_ppv(base_rate=1e-5, tpr=0.999, fpr=0.001, stages=1)
ppv_dual = sf.ids_bayesian_ppv(base_rate=1e-5, tpr=0.999, fpr=0.001, stages=2)
report(
    "ids_base_rate_fallacy",
    abs(ppv_single - 0.0098912) < 1e-5 and abs(ppv_dual - 0.908999) < 1e-4,
    f"single_ppv={ppv_single:.4%} dual_ppv={ppv_dual:.4%}",
)

# 4. 系统调用因果溯源图单调时间戳反向寻根与正向污染集剪枝
trace_events = [
    (5, "file:nginx.conf", "proc:nginx", "read"),
    (6, "proc:nginx", "file:init.pid", "write"),
    (10, "sock:203.0.113.9", "proc:nginx", "accept"),
    (12, "proc:nginx", "proc:/bin/sh", "spawn"),
    (15, "proc:/bin/sh", "file:/tmp/drop", "write"),
    (16, "sock:192.0.2.8", "proc:nginx", "accept"),
    (18, "file:/tmp/drop", "proc:backdoor", "exec"),
    (21, "file:/etc/shadow", "proc:backdoor", "read"),
    (24, "proc:backdoor", "sock:198.51.100.4", "connect"),
]
prov = sf.trace_provenance(trace_events, alert_node="proc:backdoor", alert_time=21)
roots = prov["entry_roots"]
contam = prov["contaminated_set"]
report(
    "provenance_causal_trace",
    roots == ["sock:203.0.113.9"]
    and "sock:192.0.2.8" not in prov["backward_suspects"]
    and "file:init.pid" not in contam
    and "file:nginx.conf" not in contam
    and "sock:198.51.100.4" in contam
    and "file:/tmp/drop" in contam,
    f"roots={roots} contaminated={len(contam)}",
)

# 5. 僵尸网络伪造源地址反射放大 DDoS 汇聚带宽与时间槽回绕校验
peak_gbps = sf.reflection_amplified_gbps(bot_count=20_000, bot_uplink_mbps=1.0, amp_factor=50.0)
wrap_isn = sf.syn_cookie_make(secret, flow, c_isn, time_slot=31, mss_idx=3)
wrap_ok = sf.syn_cookie_verify(secret, flow, c_isn, ack_num=(wrap_isn + 1) & 0xFFFFFFFF, now_slot=0)
report(
    "reflection_ddos_and_wrap",
    abs(peak_gbps - 1000.0) < 1e-9 and wrap_ok == 3,
    f"amplified_gbps={peak_gbps:.1f} wrap_mss={wrap_ok}",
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
