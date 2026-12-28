"""验证 4.3.2 时间与一致性模型配套代码与正文一致性 python3 test.py"""
import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import time_consistency as tc

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 标量时钟单向蕴含盲区对比向量时钟充要因果/并发判定与 HLC 抗时钟回拨
la, lb, lc = tc.LamportClock(), tc.LamportClock(), tc.LamportClock()
l_a = la.tick()              # A 发原帖 L=1, V=[1,0,0]
l_b = lb.on_receive(l_a)     # B 收帖回复 L=2, V=[1,1,0]
l_c = lc.tick()              # C 独立事件 L=1, V=[0,0,1]
va, vb, vc = (1, 0, 0), (1, 1, 0), (0, 0, 1)
# HLC 在接收方物理时钟落后发送方 15ms 时仍保持严格因果递增
hlc_a, hlc_b = tc.HybridLogicalClock(), tc.HybridLogicalClock()
ts_post = hlc_a.local_or_send(pt_ms=105)
ts_reply = hlc_b.receive(pt_ms=94, msg_l=ts_post[0], msg_c=ts_post[1])
report(
    "lamport_vector_clock_and_hlc",
    l_c < l_b
    and tc.vc_happened_before(va, vb)
    and tc.vc_concurrent(vc, vb)
    and ts_reply > ts_post
    and ts_reply == (105, 1),
    f"L(c)={l_c}<L(b)={l_b} but vc_concurrent={tc.vc_concurrent(vc, vb)} hlc={ts_post}->{ts_reply}",
)

# 2. 向量时钟因果组播缓冲拦截乱序到达回帖（绝不出现“回帖先于原帖”交付）
node_a = tc.CausalBroadcastNode(0, 3)
node_b = tc.CausalBroadcastNode(1, 3)
node_c = tc.CausalBroadcastNode(2, 3)
m_post = node_a.broadcast("post_by_A")
node_b.receive(m_post)
m_reply = node_b.broadcast("reply_by_B")
# 网络乱序导致 B 的回帖抢先抵达 C，C 必须暂存回帖直至 A 的原帖到达
node_c.receive(m_reply)
held_before_post = len(node_c.delivered) == 0 and len(node_c.hold_back) == 1
node_c.receive(m_post)
delivered_payloads = [item[1] for item in node_c.delivered]
report(
    "vector_clock_causal_broadcast_order",
    held_before_post and delivered_payloads == ["post_by_A", "reply_by_B"],
    f"held_before_post={held_before_post} delivered={delivered_payloads}",
)

# 3. 线性一致性对比顺序一致性精确历史检验（区分全局实时新鲜度与单进程程序序）
# 历史 H1 并发重叠读写存在合法瞬时生效点 -> 同时满足线性一致与顺序一致
h_lin = [
    ("C1", "W", 1, 0, 10),
    ("C2", "R", 1, 6, 14),
    ("C3", "R", 1, 15, 20),
]
# 历史 H2 C1 写 1 返回后，C2 在真实时间严格更晚发起读却读到初值 0 -> 仅顺序一致，非线一致
h_seq_only = [
    ("C1", "W", 1, 0, 10),
    ("C2", "R", 0, 15, 20),
]
# 历史 H3 两个观察者以相反顺序看到并发写 1 与写 2 -> 连顺序一致亦不满足（仅因果一致）
h_causal_only = [
    ("C1", "W", 1, 0, 10),
    ("C2", "W", 2, 0, 10),
    ("C3", "R", 1, 12, 15),
    ("C3", "R", 2, 16, 20),
    ("C4", "R", 2, 12, 15),
    ("C4", "R", 1, 16, 20),
]
lin_1 = tc.check_register_history(h_lin, require_realtime=True)
seq_1 = tc.check_register_history(h_lin, require_realtime=False)
lin_2 = tc.check_register_history(h_seq_only, require_realtime=True)
seq_2 = tc.check_register_history(h_seq_only, require_realtime=False)
lin_3 = tc.check_register_history(h_causal_only, require_realtime=True)
seq_3 = tc.check_register_history(h_causal_only, require_realtime=False)
report(
    "linearizability_vs_sequential_consistency",
    (lin_1, seq_1) == (True, True)
    and (lin_2, seq_2) == (False, True)
    and (lin_3, seq_3) == (False, False),
    f"H1={(lin_1, seq_1)} H2={(lin_2, seq_2)} H3={(lin_3, seq_3)}",
)

# 4. 客户端版本向量令牌兑现四项会话保证（拦截滞后副本时光倒流）
r1, r2 = tc.AsyncReplica(0, 2), tc.AsyncReplica(1, 2)
cli = tc.SessionClient(2)
w_ok = cli.write(r1, "profile", "v2")
# 客户端漂移至尚未同步的滞后副本 r2 时，读己之所写与单调读准确拦截旧态
lag_ok, _ = cli.read(r2, "profile")
# 异步复制追平后，客户端在 r2 成功读到最新值 "v2" 并能继续单调写入 "v3"
r2.apply_remote_entry(r1.op_log[0])
caught_ok, val_r2 = cli.read(r2, "profile")
mw_ok = cli.write(r2, "profile", "v3")
report(
    "client_session_guarantees_version_vector",
    w_ok and (not lag_ok) and caught_ok and val_r2 == "v2" and mw_ok,
    f"lag_rejected={not lag_ok} caught_val={val_r2} mw_ok={mw_ok}",
)

# 5. LWW 时钟偏斜丢数据对比半格 CRDT（PN-Counter 与 OR-Set）交换/结合/幂等收敛
lww_1, lww_2 = tc.LWWRegister(), tc.LWWRegister()
lww_1.write({"Book"}, phys_ts=102)
lww_2.write({"Pen"}, phys_ts=106)
lww_1.merge(lww_2)  # Book 被静默覆盖丢失

c0, c1, c2 = tc.PNCounter(0, 3), tc.PNCounter(1, 3), tc.PNCounter(2, 3)
c0.inc(10)
c1.inc(5)
c1.dec(2)
c2.dec(3)
# 验证重复合并幂等性与乱序合并一致性 (10 + 5 - 2 - 3 == 10)
left_c = c0.clone().merge(c1).merge(c2).merge(c1)
right_c = c2.clone().merge(c0).merge(c1)

# OR-Set 验证初态含 Book 时，分区一侧 remove("Book") 与另一侧并发 add("Book") 收敛保留新增标签
s1, s2, s3 = tc.ORSet("R1"), tc.ORSet("R2"), tc.ORSet("R3")
s1.add("Book")
s2.merge(s1)
s3.merge(s1)
# 网络分区期间 R1 并发重加 Book 与 Pen，R2 移除旧观察到的 Book，R3 加入 Notebook
s1.add("Book")
s1.add("Pen")
s2.remove("Book")
s3.add("Notebook")
# 验证并半格交换律、结合律与幂等律
m_abc = s1.clone().merge(s2).merge(s3).merge(s2)
m_cba = s3.clone().merge(s1.clone().merge(s2))
expected_cart = {"Book", "Pen", "Notebook"}
report(
    "lww_loss_vs_semilattice_crdt_convergence",
    lww_1.value == {"Pen"}
    and left_c.value() == 10
    and right_c.value() == 10
    and m_abc.elements() == expected_cart
    and m_cba.elements() == expected_cart,
    f"lww={lww_1.value} pn={left_c.value()} orset={sorted(m_abc.elements())}",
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
