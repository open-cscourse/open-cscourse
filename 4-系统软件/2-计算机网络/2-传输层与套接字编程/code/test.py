"""验证 4.2.2 传输层与套接字编程配套代码与正文一致性 python3 test.py"""
import glob
import os
import re
import socket
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import transport_socket as ts

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. RFC 6298 自适应 RTO 估算与 Karn 消歧/指数退避规则验证
est = ts.RtoEstimator(clock_granularity=0.01, min_rto=0.20, max_rto=60.0)
rto1 = est.observe_rtt(0.100)  # SRTT=0.100, RTTVAR=0.050 -> RTO=0.300
rto2 = est.observe_rtt(0.120)  # SRTT=0.1025, RTTVAR=0.0425 -> RTO=0.2725
srtt_before = est.srtt
# 重传样本必须被 Karn 规则忽略，不得污染 SRTT
rto_after_retx = est.observe_rtt(0.015, is_retrans=True)
rto_backoff = est.backoff_on_timeout()
report(
    "rfc6298_rto_and_karn_rule",
    abs(rto1 - 0.300) < 1e-6
    and abs(rto2 - 0.2725) < 1e-6
    and est.srtt == srtt_before
    and rto_after_retx == rto2
    and abs(rto_backoff - 2.0 * rto2) < 1e-6,
    f"rto1={rto1:.4f}s rto2={rto2:.4f}s backoff={rto_backoff:.4f}s",
)

# 2. 按字节编址滑动窗口与 SACK 选择性重传（仅精准重传丢包分段，零冗余重传已达段）
msg = b"".join(f"SEG_{i:02d}_PAYLOAD!!".encode() for i in range(12))  # 12 * 16 = 192 B
res_sr = ts.selective_repeat_transfer(
    payload=msg, mss=16, window_bytes=64, drop_first_seqs={16, 80, 96}
)
report(
    "selective_repeat_sack_transfer",
    res_sr["delivered"] == msg
    and res_sr["retrans_segments"] == 3
    and res_sr["tx_segments"] == 12 + 3,
    f"tx={res_sr['tx_segments']} retx={res_sr['retrans_segments']} bytes={len(res_sr['delivered'])}",
)

# 3. 丢包反馈 Reno（缓冲膨胀高延迟）对比模型驱动 BBR（满吞吐且低排队延迟）
cc = ts.simulate_aimd_vs_bbr(rounds=40, btl_bw_pkts=10, rt_prop_ms=40.0, q_cap_pkts=30)
# 接收窗口 rwnd 小于瓶颈 BDP 时，流量控制主导实际在途上限
cc_rwnd_cap = ts.simulate_aimd_vs_bbr(
    rounds=24, btl_bw_pkts=10, rt_prop_ms=40.0, q_cap_pkts=30, rwnd_pkts=4
)
report(
    "aimd_bufferbloat_vs_bbr_and_rwnd_cap",
    cc["reno_avg_bw"] == 10.0
    and cc["bbr_avg_bw"] >= 9.5
    and cc["reno_avg_rtt_ms"] > 100.0
    and cc["bbr_avg_rtt_ms"] < 50.0
    and cc_rwnd_cap["reno_avg_bw"] == 4.0
    and 3.8 <= cc_rwnd_cap["bbr_avg_bw"] <= 4.0,
    f"reno_rtt={cc['reno_avg_rtt_ms']}ms bbr_rtt={cc['bbr_avg_rtt_ms']}ms rwnd_cap_bw={cc_rwnd_cap['bbr_avg_bw']}",
)

# 4. 真实本地回环 TCP 套接字在跨帧粘连合并与 3 字节碎片化拆包下的长度前缀分帧无损还原
sample_msgs = [
    b"RPC_PING",
    b"GET /index.html HTTP/1.1\r\nHost: example.edu\r\n\r\n",
    b"",
    b"BINARY_TENSOR_CHUNK_" + bytes(range(64)),
]
got_msgs = ts.run_loopback_framing_demo(sample_msgs)
report(
    "posix_loopback_length_prefixed_framing",
    got_msgs == sample_msgs,
    f"frames={len(got_msgs)} total_bytes={sum(len(m) for m in got_msgs)}",
)

# 5. 对端提前半途断开时 recv_exact 准确抛出 EOFError 而非静默返回残缺半包
a, b = socket.socketpair()
eof_caught = False
a.sendall(b"HALF")
a.close()
try:
    ts.recv_exact(b, 10)
except EOFError:
    eof_caught = True
finally:
    b.close()
report("recv_exact_truncated_eof_detection", eof_caught, f"eof_caught={eof_caught}")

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
