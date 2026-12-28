"""验证 1.2.1 学习方法与软件工程素养配套代码与正文一致性：python3 test.py"""
import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import se_discipline as sd

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 最小可复现示例（MRE）自动分块二分缩减：从 40 条混合操作日志缩减到 2 条最小故障触发对
raw_ops = [f"NOP_{i}" for i in range(15)] + ["LOCK_A"] + [f"CALC_{i}" for i in range(20)] + ["DEADLOCK_B", "CLEANUP"]
bug_pred = lambda ops: ("LOCK_A" in ops) and ("DEADLOCK_B" in ops) and (ops.index("LOCK_A") < ops.index("DEADLOCK_B"))
mre = sd.reduce_failing_input(raw_ops, bug_pred)
report("mre_delta_reduction", mre == ["LOCK_A", "DEADLOCK_B"], f"len={len(raw_ops)}->{len(mre)} mre={mre}")

# 2. 表示暴露反例对比表示独立封装与表示不变量守护（环形回绕 + 防外部列表篡改）
leaky = sd.LeakyQueue(capacity=2)
leaky.enqueue("x")
leaky.items.extend(["y", "z_illegal"])  # 外部直接篡改暴露的列表，静默突破容量上限 2
leaky_broken = len(leaky.items) > leaky.capacity

rq = sd.BoundedRingQueue(capacity=3)
rq.enqueue("t1")
rq.enqueue("t2")
rq.enqueue("t3")
first = rq.dequeue()
rq.enqueue("t4")  # 触发环形回绕写入物理下标 0
snap = rq.to_list()
snap.append("tamper_copy")  # 修改返回副本不影响内部表示
report(
    "rep_independence_and_invariant",
    leaky_broken and first == "t1" and rq.to_list() == ["t2", "t3", "t4"],
    f"leaky_len={len(leaky.items)} ring_seq={rq.to_list()}",
)

# 3. 表示不变量自检防线：若内部空闲槽残留脏引用，check_rep 立即捕获断言异常
rq_corrupt = sd.BoundedRingQueue(capacity=2)
rq_corrupt.enqueue("job")
rq_corrupt._buf[1] = "stale_ref"  # 模拟内部实现漏清零缺陷
caught_rep = False
try:
    rq_corrupt.check_rep()
except AssertionError:
    caught_rep = True
report("check_rep_catches_corruption", caught_rep, f"caught={caught_rep}")

# 4. 一次性大爆炸联调 O(2^k) 对比小步垂直增量集成的嫌疑范围
cmp8 = sd.compare_integration_strategies(num_modules=8, defect_prob=0.2)
report(
    "big_bang_vs_incremental",
    cmp8["big_bang_suspect_subsets"] == 255
    and cmp8["incremental_suspects_per_step"] == 1
    and cmp8["big_bang_fail_prob"] > 0.83,
    f"subsets={cmp8['big_bang_suspect_subsets']} fail_p={cmp8['big_bang_fail_prob']}",
)

# 5. 防御式前置与后置契约断言：拦截负数或 NaN 脏计时样本，正常计算中位数与 P95
caught_bad_sample = False
try:
    sd.normalize_latencies([1.2, -0.5, 1.4], baseline_ms=2.4)
except ValueError:
    caught_bad_sample = True
stats = sd.normalize_latencies([2.0, 1.0, 1.5, 1.2, 5.0], baseline_ms=3.0)
report(
    "defensive_contract_fail_fast",
    caught_bad_sample and stats["median_ms"] == 1.5 and stats["p95_ms"] == 5.0 and stats["median_speedup"] == 2.0,
    f"stats={stats}",
)

# 6. 大型代码库双轨阅读追踪：从入口提取调用主干并定位核心状态字段的写入与读取函数
graph = {
    "cli_run": ["parse_args", "exec_loop"],
    "parse_args": [],
    "exec_loop": ["fetch_inst", "commit_state"],
    "fetch_inst": [],
    "commit_state": ["check_halt"],
    "check_halt": [],
    "unused_debug_dump": ["check_halt"],
}
fops = {
    "cli_run": {"writes": ("pc",), "reads": ()},
    "fetch_inst": {"writes": (), "reads": ("pc",)},
    "commit_state": {"writes": ("pc",), "reads": ("pc",)},
    "unused_debug_dump": {"writes": ("pc",), "reads": ("pc",)},
}
trace = sd.trace_request_lifecycle("cli_run", graph, fops, target_field="pc")
report(
    "dual_track_code_trace",
    "unused_debug_dump" not in trace["call_spine"]
    and trace["writers"] == ["cli_run", "commit_state"]
    and trace["readers"] == ["fetch_inst", "commit_state"],
    f"writers={trace['writers']} readers={trace['readers']}",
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
