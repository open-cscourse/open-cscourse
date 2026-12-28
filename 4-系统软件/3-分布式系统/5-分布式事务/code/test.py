"""验证 4.3.5 分布式事务配套代码与正文及幻灯片逐字一致性 python3 test.py"""
import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import dist_txn as dt

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. SS2PL + Wound-Wait 防死锁验证（年轻事务遇老事务等待，老事务抢占击伤年轻持锁者消除环路）
lm = dt.SS2PLLockManager()
r_young = lm.acquire_x("T_young", tx_ts=20, key="acct_A")
r_wait = lm.acquire_x("T_younger", tx_ts=30, key="acct_A")
r_wound = lm.acquire_x("T_old", tx_ts=10, key="acct_A")
lm.release_all("T_old")
report(
    "ss2pl_wound_wait_deadlock_prevention",
    r_young == "GRANTED"
    and r_wait == "WAIT"
    and r_wound == "WOUNDED_HOLDER_AND_GRANTED"
    and "T_young" in lm.aborted
    and len(lm.exclusive) == 0,
    f"wait={r_wait} wound={r_wound} aborted={lm.aborted}",
)

# 2. MVCC 快照隔离（SI）复现双医生请假写偏斜异常，并验证 SSI 可串行化护栏精准拦截
si_store = dt.MVCCStore({"Alice": "on_call", "Bob": "on_call"})
t1, t2 = si_store.begin(), si_store.begin()
if si_store.read(t1, "Alice") == "on_call" and si_store.read(t1, "Bob") == "on_call":
    si_store.write(t1, "Alice", "off_duty")
if si_store.read(t2, "Alice") == "on_call" and si_store.read(t2, "Bob") == "on_call":
    si_store.write(t2, "Bob", "off_duty")
ok1_si, _ = si_store.commit(t1, serializable=False)
ok2_si, _ = si_store.commit(t2, serializable=False)
t_check_si = si_store.begin()
on_call_after_si = sum(
    1 for doc in ("Alice", "Bob") if si_store.read(t_check_si, doc) == "on_call"
)

ssi_store = dt.MVCCStore({"Alice": "on_call", "Bob": "on_call"})
s1, s2 = ssi_store.begin(), ssi_store.begin()
if ssi_store.read(s1, "Alice") == "on_call" and ssi_store.read(s1, "Bob") == "on_call":
    ssi_store.write(s1, "Alice", "off_duty")
if ssi_store.read(s2, "Alice") == "on_call" and ssi_store.read(s2, "Bob") == "on_call":
    ssi_store.write(s2, "Bob", "off_duty")
ok1_ssi, _ = ssi_store.commit(s1, serializable=True)
ok2_ssi, _ = ssi_store.commit(s2, serializable=True)
t_check_ssi = ssi_store.begin()
on_call_after_ssi = sum(
    1 for doc in ("Alice", "Bob") if ssi_store.read(t_check_ssi, doc) == "on_call"
)
report(
    "mvcc_write_skew_vs_ssi_guard",
    (ok1_si, ok2_si, on_call_after_si) == (True, True, 0)
    and (ok1_ssi, ok2_ssi, on_call_after_ssi) == (True, False, 1),
    f"SI_on_call={on_call_after_si} SSI_on_call={on_call_after_ssi}",
)

# 3. 2PC 全票赞成原子转账、一票否决回滚以及协调者崩溃下 In-Doubt 持锁阻塞与 WAL 恢复
shard_a = dt.TwoPhaseParticipant("ShardA", {"A": 200})
shard_b = dt.TwoPhaseParticipant("ShardB", {"B": 50})
coord = dt.TwoPhaseCoordinator()
res_ok = coord.execute("tx_1", [(shard_a, {"A": -100}), (shard_b, {"B": 100})])
# 余额不足导致 ShardA 投 No，ShardB 即便已投 Yes 亦被协调者全局回滚并放锁
res_abort = coord.execute("tx_2", [(shard_b, {"B": 300}), (shard_a, {"A": -300})])
# 模拟准备阶段双双投 Yes 后协调者崩溃，两分片处于 In-Doubt 持锁阻塞态，随后按 WAL 恢复
res_crash = coord.execute(
    "tx_3", [(shard_a, {"A": -40}), (shard_b, {"B": 40})], crash_after_prepare=True
)
blocked_mid_crash = ("A" in shard_a.locks) and ("tx_3" in shard_a.in_doubt)
res_rec = coord.recover("tx_3", [shard_a, shard_b])
report(
    "two_phase_commit_wal_and_crash_recovery",
    res_ok == "COMMITTED"
    and (shard_a.balances["A"], shard_b.balances["B"]) == (100, 150)
    and res_abort == "ABORTED"
    and res_crash == "COORDINATOR_CRASHED_IN_DOUBT"
    and blocked_mid_crash
    and res_rec == "RECOVERED_ABORT"
    and len(shard_a.locks) == 0,
    f"ok={res_ok} abort={res_abort} blocked={blocked_mid_crash} rec={res_rec}",
)

# 4. Spanner TrueTime + Commit-Wait 在极端反向时钟偏斜（+eps 对比 -eps）下严保外部一致性 s1 < s2
eps = 5
# 分片 1 本地时钟快 +5ms，真实时刻 100ms 发起提交；若无 Commit-Wait，s1=110，T2 在偏慢 -5ms 的分片 2 会拿到更小戳
clk_fast = dt.TrueTimeClock(abs_time_ms=100, skew_ms=+eps, eps_ms=eps)
s1, t_commit_1, wait_1 = dt.spanner_commit_with_wait(clk_fast)
# T2 在 T1 提交返回后的下一毫秒（t_commit_1 + 1）于时钟最慢（-5ms）的分片 2 启动并提交
clk_slow = dt.TrueTimeClock(abs_time_ms=t_commit_1 + 1, skew_ms=-eps, eps_ms=eps)
s2, t_commit_2, wait_2 = dt.spanner_commit_with_wait(clk_slow)
# 验证无锁只读安全时间水位，存在预备戳 112 的未决事务时 s_read=115 须等待，清空后立即可读
ro_blocked = dt.can_serve_lockfree_readonly(s_read=115, paxos_safe_ts=120, indoubt_prepare_timestamps=[112])
ro_ready = dt.can_serve_lockfree_readonly(s_read=115, paxos_safe_ts=120, indoubt_prepare_timestamps=[])
report(
    "spanner_truetime_commit_wait_and_safe_read",
    s1 < t_commit_1 < s2
    and wait_1 >= 2 * eps
    and (not ro_blocked)
    and ro_ready,
    f"s1={s1} < t_commit_1={t_commit_1} < s2={s2} wait1={wait_1}ms",
)

# 5. Percolator 主锁原子提交崩溃自愈（前滚与回滚）及 Saga 逆向幂等补偿链
perc = dt.PercolatorStore()
# 情形 A 客户端已完成主锁 Commit 但未来得及清理从锁 k2 即崩溃 -> 后续读者查主锁自动前滚 k2
perc.prewrite(start_ts=10, mutations={"k1": "v1", "k2": "v2"}, primary="k1")
perc.commit_primary(start_ts=10, commit_ts=15, primary="k1")
val_rolled_forward = perc.read("k2", read_ts=20)
# 情形 B 客户端在 Prewrite 后未翻转主锁即崩溃 -> 后续读者查主锁自动回滚清理并返回旧值
perc.prewrite(start_ts=25, mutations={"k1": "dirty1", "k2": "dirty2"}, primary="k1")
val_rolled_back = perc.read("k2", read_ts=30)

state = {"stock": 10, "frozen_cash": 0}
saga_ok, failed_step = dt.run_saga([
    (lambda: (state.update(stock=state["stock"] - 1) or True),
     lambda: state.update(stock=state["stock"] + 1)),
    (lambda: (state.update(frozen_cash=state["frozen_cash"] + 100) or True),
     lambda: state.update(frozen_cash=0)),
    (lambda: False, lambda: None),  # 第三步外部支付风控拒付，触发逆序补偿 C2 -> C1
])
report(
    "percolator_primary_lock_and_saga_compensation",
    val_rolled_forward == "v2"
    and val_rolled_back == "v2"
    and (not saga_ok)
    and failed_step == 2
    and state == {"stock": 10, "frozen_cash": 0},
    f"perc_fwd={val_rolled_forward} perc_rb={val_rolled_back} saga_state={state}",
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
