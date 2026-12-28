"""验证 8.3.6 智能体配套代码与正文一致性 python3 test.py"""
from __future__ import annotations

import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import agent_runtime as ar

ok = True


def report(name: str, cond: bool, detail: str = "") -> None:
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 工具模式校验、结构化报错自我修正与分级安全策略网关（幂等键 + 写操作审批）验证
specs = {
    "query_metrics": ar.ToolSpec("query_metrics", {"service": str, "window_min": int}, mutating=False),
    "scale_replicas": ar.ToolSpec("scale_replicas", {"service": str, "replicas": int}, mutating=True),
}
harness = ar.MockToolHarness()
harness.register("query_metrics", {"service": "auth", "window_min": 15}, [
    ar.ToolResult(True, "cpu_p99=94%", "", 12),
])
harness.register(
    "scale_replicas",
    {"service": "auth", "replicas": 6, "idempotency_key": "req-001"},
    [ar.ToolResult(True, "scaled_to=6", "", 25)],
)

# 模拟智能体轨迹
# 第 0 步 参数类型错误（传入字符串 "15"），收到结构化错误 ERR_TYPE_MISMATCH
# 第 1 步 模型根据结构化报错自我修正为整数 15，成功读取监控指标
# 第 2 步 首次尝试写操作但未获审批，被策略网关拦截 ERR_POLICY_DENIED
scripted_steps = [
    ar.ActionStep("check metrics first", "query_metrics", {"service": "auth", "window_min": "15"}),
    ar.ActionStep("fix window_min to int", "query_metrics", {"service": "auth", "window_min": 15}),
    ar.ActionStep("attempt scale without approval", "scale_replicas", {"service": "auth", "replicas": 6, "idempotency_key": "req-001"}),
    ar.ActionStep("report pending approval", "", {}, is_final=True),
]
idx_box = [0]


def scripted_policy(_ctx: list[str]) -> ar.ActionStep:
    step = scripted_steps[idx_box[0]]
    idx_box[0] += 1
    return step


rt = ar.ReActRuntime(specs=specs, executor=harness.execute)
status, traj = rt.run("stabilize auth latency", scripted_policy)
report(
    "react_schema_self_repair_and_policy_gate",
    status == "COMPLETED"
    and len(traj) == 4
    and "ERR_TYPE_MISMATCH" in traj[0].observation
    and traj[1].ok
    and "ERR_POLICY_DENIED" in traj[2].observation,
    f"status={status} steps={len(traj)} obs0={traj[0].observation} obs2={traj[2].observation}",
)

# 2. 重复动作指纹死循环检测与幂等重放防护验证
approved_fp = ar.canonical_action_key(
    "scale_replicas", {"service": "auth", "replicas": 6, "idempotency_key": "req-001"}
)
rt_loop = ar.ReActRuntime(
    specs=specs,
    executor=harness.execute,
    max_repeat_actions=2,
    approved_mutating_keys={approved_fp},
)


def looping_policy(_ctx: list[str]) -> ar.ActionStep:
    return ar.ActionStep(
        "keep calling scale with same args",
        "scale_replicas",
        {"service": "auth", "replicas": 6, "idempotency_key": "req-001"},
    )


loop_status, loop_traj = rt_loop.run("looping scale test", looping_policy)
report(
    "idempotency_and_loop_circuit_breaker",
    loop_status == "ABORT_ACTION_LOOP"
    and len(loop_traj) == 2
    and "scaled_to=6" in loop_traj[0].observation
    and "idempotent replay hit" in loop_traj[1].observation,
    f"status={loop_status} steps={len(loop_traj)} second_obs={loop_traj[1].observation}",
)

# 3. 多轮智能体负载的输入输出词元比与缓存感知粘性路由 vs 无状态轮询路由核算
sticky_stats = ar.simulate_agent_kv_workload(
    num_turns=40,
    static_prefix_tokens=4000,
    obs_tokens_per_turn=680,
    gen_tokens_per_turn=120,
    sticky_routing=True,
    num_workers=8,
)
rr_stats = ar.simulate_agent_kv_workload(
    num_turns=40,
    static_prefix_tokens=4000,
    obs_tokens_per_turn=680,
    gen_tokens_per_turn=120,
    sticky_routing=False,
    num_workers=8,
)
report(
    "agent_kv_workload_and_sticky_routing",
    sticky_stats["total_input_tokens"] == 784000.0
    and sticky_stats["total_output_tokens"] == 4800.0
    and sticky_stats["io_token_ratio"] > 150.0
    and sticky_stats["prefix_hit_rate"] > 0.96
    and sticky_stats["fresh_prefill_tokens"] < rr_stats["fresh_prefill_tokens"] * 0.20,
    f"io_ratio={sticky_stats['io_token_ratio']:.1f}:1 "
    f"sticky_hit={sticky_stats['prefix_hit_rate']:.4f} (fresh={sticky_stats['fresh_prefill_tokens']:.0f}) "
    f"rr_hit={rr_stats['prefix_hit_rate']:.4f} (fresh={rr_stats['fresh_prefill_tokens']:.0f})",
)

# 4. 子智能体独立上下文隔离（上下文垃圾回收）词元节省量核算
sub_stats = ar.compare_subagent_isolation(
    parent_prefix_tokens=4000,
    subtask_count=4,
    turns_per_subtask=10,
    raw_turn_growth_tokens=800,
    summary_return_tokens=300,
    subagent_prefix_tokens=1200,
)
report(
    "subagent_context_garbage_collection",
    sub_stats["saved_ratio"] > 0.70,
    f"inline={sub_stats['inline_input_tokens']:.0f} "
    f"isolated={sub_stats['isolated_input_tokens']:.0f} "
    f"saved={sub_stats['saved_ratio']*100:.1f}%",
)

# 5. 长程多步误差级联衰减对比每步确定性验证器局部重试可靠度核算
r_unverified = ar.cascade_reliability(0.95, num_steps=30, max_attempts=1)
r_ver_m2 = ar.cascade_reliability(0.95, num_steps=30, max_attempts=2, verifier_recall=1.0)
r_ver_m3 = ar.cascade_reliability(0.95, num_steps=30, max_attempts=3, verifier_recall=1.0)
r_partial_m3 = ar.cascade_reliability(0.95, num_steps=30, max_attempts=3, verifier_recall=0.90)
report(
    "error_cascade_and_step_verifier",
    abs(r_unverified - (0.95 ** 30)) < 1e-9
    and r_unverified < 0.22
    and r_ver_m2 > 0.92
    and r_ver_m3 > 0.996
    and 0.84 < r_partial_m3 < 0.87,
    f"T=30 p=0.95 -> unverified={r_unverified:.4f} m2_ideal={r_ver_m2:.4f} "
    f"m3_ideal={r_ver_m3:.4f} m3_recall90={r_partial_m3:.4f}",
)

# 6. 有状态基准探索指标 pass@k 与生产稳健度指标 pass^k 联合评测核算
# 设单任务在 n=10 次独立沙箱试验中成功 c=8 次（经验单次成功率 80%），评估 k=5
bench_res = ar.evaluate_agent_benchmark(success_counts=[8], trials_per_task=10, k=5)
# 10 次成功 8 次仅失败 2 次，任取 5 次必含至少 3 次成功，故无偏 pass@5 为 1.0
# 而连续 5 次全成功的无偏估计 C(8,5)/C(10,5) 为 56/252 约 0.2222
report(
    "stateful_eval_pass_at_k_vs_pass_power_k",
    bench_res["pass_at_k"] == 1.0
    and abs(bench_res["pass_power_k"] - (56.0 / 252.0)) < 1e-9,
    f"pass@5={bench_res['pass_at_k']:.4f} pass^5={bench_res['pass_power_k']:.4f}",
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

sys.exit(0 if ok else 1)
