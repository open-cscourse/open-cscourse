"""验证 1.2.5 测试方法配套代码功能断言与正文幻灯片代码逐字一致性。"""
import glob
import os
import random
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import testing_methods as tm

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 100% 语句覆盖反例：单个常规用例跑完 5/5 条语句，分支覆盖却仅 50%，漏掉 win=0 除零缺陷
cov = tm.CoverageTracker(total_stmts=5, decision_names=("cap", "bonus"))
q_normal = tm.compute_batch_quota(requests=12, limit=10, bonus=True, win=4, cov=cov)
s_cov, b_cov = cov.summary()
div_zero_caught = False
try:
    tm.compute_batch_quota(requests=8, limit=10, bonus=True, win=0, cov=cov)
except ZeroDivisionError:
    div_zero_caught = True
s_cov_after, b_cov_after = cov.summary()
report(
    "stmt_vs_branch_coverage",
    q_normal == 3
    and abs(s_cov - 1.0) < 1e-9
    and abs(b_cov - 0.5) < 1e-9
    and div_zero_caught
    and abs(b_cov_after - 1.0) < 1e-9,
    f"stmt={s_cov} branch_before={b_cov} branch_after={b_cov_after} div_zero={div_zero_caught}",
)

# 2. Stub 与 Mock 确定性依赖隔离：无需物理等待与外部网络即可精确核验超限告警交互
clock = tm.StubClock(fixed_sec=105)
alerts = tm.MockAlertSink()
pass_low = tm.guard_window_traffic(count=40, max_qps=10.0, window_start=100, clock=clock, alert_sink=alerts)
pass_high = tm.guard_window_traffic(count=75, max_qps=10.0, window_start=100, clock=clock, alert_sink=alerts)
report(
    "stub_mock_isolation",
    pass_low is True and pass_high is False and alerts.calls == [("OVERLOAD", 15.0)],
    f"calls={alerts.calls}",
)

# 3. 性质测试与最小反例收缩：从随机生成的冗长失败序列自动收敛至极小反例 [0]*9
rng_prop = random.Random(2026)
roundtrip_ok = lambda xs: tm.rle_decode(tm.rle_encode_buggy(xs)) == xs
raw_fail = None
for _ in range(300):
    # 随机拼接若干游程片段以模拟真实字节流生成器
    seq = []
    for _ in range(rng_prop.randint(2, 5)):
        seq.extend([rng_prop.randint(0, 15)] * rng_prop.randint(1, 12))
    if not roundtrip_ok(seq) and len(seq) >= 14:
        raw_fail = seq
        break
minimal = tm.shrink_counterexample(raw_fail, roundtrip_ok) if raw_fail else []
report(
    "property_roundtrip_shrinking",
    raw_fail is not None
    and len(raw_fail) >= 14
    and minimal == [0] * 9
    and not roundtrip_ok(minimal)
    and roundtrip_ok(minimal[:-1]),
    f"raw_len={len(raw_fail) if raw_fail else 0} minimal={minimal}",
)

# 4. 覆盖率引导灰盒模糊测试 vs 纯盲目随机测试：无任何魔数提示下靠边覆盖反馈穿透五层校验捕获溢出
crash_inp, steps_used, edges_guided, err_tag = tm.coverage_guided_fuzz(
    seed_bytes=b"\x00\x00\x00\x00\x00", budget=15000, rng=random.Random(7)
)
rng_blind = random.Random(7)
blind_edges = set()
blind_crashes = 0
for _ in range(15000):
    rand_buf = bytes(rng_blind.randrange(256) for _ in range(5))
    try:
        _, es = tm.parse_frame_instrumented(rand_buf)
        blind_edges.update(es)
    except ValueError:
        blind_crashes += 1
report(
    "coverage_guided_fuzzing",
    crash_inp == b"\x4f\x43\x02\x04\xff"
    and err_tag == "frame_checksum_overflow"
    and blind_crashes == 0
    and edges_guided > len(blind_edges),
    f"guided_steps={steps_used} guided_edges={edges_guided} blind_edges={len(blind_edges)}",
)

# 5. 处理器差分测试（一）：正确流水线与黄金 ISA 模型在 50 组受约束随机程序上 100% 锁步一致，
#    注入旁路优先级缺陷（bypass_priority）后当拍精准定位目的寄存器写回值偏差
rng_isa = random.Random(42)
clean_all_pass = True
bypass_caught = None
for trial in range(50):
    prog = tm.gen_constrained_program(rng_isa, length=20)
    p_ok, _, _, _, _ = tm.run_difftest(prog, bug_mode=None)
    if not p_ok:
        clean_all_pass = False
    if bypass_caught is None:
        b_ok, step_i, key, g_r, d_r = tm.run_difftest(prog, bug_mode="bypass_priority")
        if not b_ok:
            bypass_caught = (trial, step_i, key, g_r[2], d_r[2])
report(
    "difftest_bypass_priority_bug",
    clean_all_pass and bypass_caught is not None and bypass_caught[2] == "wb_val",
    f"clean_50={clean_all_pass} caught={bypass_caught}",
)

# 6. 处理器差分测试（二）：除零精确异常下，注入漏关写使能缺陷（imprecise_trap）在陷入当拍即被捕获
trap_prog = [
    ("ADDI", 1, 0, 100),
    ("ADDI", 2, 0, 0),
    ("ADDI", 3, 0, 77),
    ("DIV", 3, 1, 2),  # rs2=x2=0 触发精确同步异常，规范要求 x3 保持不变（wb_rd=0）
]
clean_trap_ok, _, _, _, _ = tm.run_difftest(trap_prog, bug_mode=None)
trap_ok, t_idx, t_key, g_trap, d_trap = tm.run_difftest(trap_prog, bug_mode="imprecise_trap")
report(
    "difftest_precise_exception_bug",
    clean_trap_ok and (not trap_ok) and t_idx == 3 and t_key == "wb_rd",
    f"step={t_idx} diff_field={t_key} golden_wb={g_trap[1]} dut_wb={d_trap[1]}",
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
