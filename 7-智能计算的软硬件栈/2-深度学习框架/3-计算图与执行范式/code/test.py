"""验证 7.2.3 计算图与执行范式配套代码与正文一致性（运行命令为 python3 test.py）。"""
import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import comp_graph as cg

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 计算图数据依赖边、控制依赖边拓扑调度与死节点消除
g = cg.GraphIR()
x_n = g.add_node("placeholder", shape=(2, 2), name="x")
w_n = g.add_node("placeholder", shape=(2, 2), name="w")
audit_log = []
se_n = g.add_node("side_effect", attr=lambda: audit_log.append("step_logged"), name="log_op")
mm_n = g.add_node("matmul", (x_n, w_n), shape=(2, 2), ctrl_deps=(se_n,), name="mm")
dead_n = g.add_node("relu", (mm_n,), shape=(2, 2), name="unused_diag")
out_n = g.add_node("scale", (mm_n,), shape=(2, 2), attr=0.5, name="out")
g.output_names = [out_n]

pruned = g.eliminate_dead_nodes()
exec_events = []
res = pruned.execute({"x": [[1.0, 2.0], [3.0, 4.0]], "w": [[2.0, 0.0], [0.0, 2.0]]}, event_log=exec_events)
ctrl_before_mm = exec_events.index("log_op") < exec_events.index("mm")
report(
    "dag_ctrl_and_dce",
    ("unused_diag" not in pruned.nodes) and ctrl_before_mm and audit_log == ["step_logged"] and res == [[1.0, 2.0], [3.0, 4.0]],
    f"live_nodes={len(pruned.nodes)} events={exec_events}",
)

# 2. 惰性求值对比立即求值（推迟执行并在物化屏障处跳过未读取的死分支）
tracker = {"kernel_runs": 0}
lx = cg.LazyTensor("leaf", value=[[1.0, -2.0], [3.0, -4.0]], tracker=tracker)
lb = cg.LazyTensor("leaf", value=[[0.5, 0.5], [0.5, 0.5]], tracker=tracker)
l_hidden = lx + lb
l_unused_branch = (l_hidden + lb).relu()  # 未被目标结果引用的诊断旁路
l_out = l_hidden.relu()
runs_before_barrier = tracker["kernel_runs"]
mat_val = cg.materialize(l_out)
runs_after_barrier = tracker["kernel_runs"]
report(
    "lazy_materialization",
    runs_before_barrier == 0 and runs_after_barrier == 2 and mat_val == [[1.5, 0.0], [3.5, 0.0]],
    f"before={runs_before_barrier} after={runs_after_barrier} (eager_would_run=4)",
)


# 3. 代理张量符号追踪与源码抽象语法树分支捕获对比
def gated_block(use_heavy, x, w, b):
    if use_heavy:
        return (x @ w + b).relu()
    else:
        return (x + b).scale(0.5)


traced_true_only = cg.trace_function(
    lambda x, w, b: gated_block(True, x, w, b),
    [("x", (2, 2)), ("w", (2, 2)), ("b", (1, 2))],
)
true_g, false_g = cg.capture_ast_cond(gated_block, [("x", (2, 2)), ("w", (2, 2)), ("b", (1, 2))])
sample_feed = {
    "x": [[1.0, -2.0], [2.0, 1.0]],
    "w": [[1.0, 0.0], [0.0, 1.0]],
    "b": [[1.0, 1.0]],
}
# 单次代理追踪冻结了 use_heavy=True 分支，而 AST 双分支捕获可在运行时按谓词动态切换
out_traced = traced_true_only.execute(sample_feed)
out_cond_true = cg.run_cond(True, true_g, false_g, sample_feed)
out_cond_false = cg.run_cond(False, true_g, false_g, sample_feed)
report(
    "tracing_vs_ast_cond",
    out_traced == out_cond_true == [[2.0, 0.0], [3.0, 2.0]] and out_cond_false == [[1.0, -0.5], [1.5, 1.0]],
    f"true_ops={len(true_g.nodes)} false_ops={len(false_g.nodes)}",
)

# 4. 守卫检查缓存复用、条件失配重捕获与超限即时回退
guarded_runner = cg.GuardedGraphCache(gated_block, ("x", "w", "b"), max_entries=2)
r1 = guarded_runner.call(True, sample_feed["x"], sample_feed["w"], sample_feed["b"])
r2 = guarded_runner.call(True, sample_feed["x"], sample_feed["w"], sample_feed["b"])
r3 = guarded_runner.call(False, sample_feed["x"], sample_feed["w"], sample_feed["b"])
# 第三种新形状组合超出 max_entries=2，触发安全即时回退
x_batch3 = [[1.0, -2.0], [2.0, 1.0], [0.0, 3.0]]
r4 = guarded_runner.call(False, x_batch3, sample_feed["w"], sample_feed["b"])
st = guarded_runner.stats
report(
    "guard_cache_and_fallback",
    st == {"hits": 1, "traces": 2, "fallbacks": 1} and r1 == r2 and r3 == out_cond_false and len(r4) == 3,
    f"stats={st}",
)

# 5. 动态异步队列与整图下沉调度时序（大算子计算受限对比小算子主机发射受限）
heavy_kernels = [100.0] * 8
tiny_kernels = [3.0] * 8
sim_heavy = cg.simulate_execution_timeline(heavy_kernels, host_dispatch_us=12.0, sunk_launch_us=5.0)
sim_tiny = cg.simulate_execution_timeline(tiny_kernels, host_dispatch_us=12.0, sunk_launch_us=5.0)
report(
    "async_vs_sunk_schedule",
    sim_heavy["eager_bubble_us"] == 0.0
    and sim_heavy["eager_total_us"] == 812.0
    and sim_tiny["eager_bubble_us"] == 63.0
    and sim_tiny["eager_total_us"] == 99.0
    and sim_tiny["sunk_total_us"] == 29.0,
    f"heavy={sim_heavy} tiny={sim_tiny}",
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
