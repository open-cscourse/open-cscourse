"""8.3.6 智能体配套教学示意代码（纯 Python 标准库实现）。

包含四个核心机理模块
1. 带模式校验、分级安全网关、预算与重复动作熔断及确定性桩回放的 ReAct 运行时
2. 多轮智能体前缀键值缓存命中率、粘性路由与子智能体上下文隔离词元核算器
3. 长程多步误差级联衰减对比单步确定性验证器局部重试的端到端可靠度核算器
4. 有状态环境多试验探索指标 pass@k 与生产稳健度指标 pass^k 联合评测器
"""
from __future__ import annotations

from dataclasses import dataclass, field
import hashlib
import json
import math
from typing import Callable


@dataclass(frozen=True)
class ToolSpec:
    """工具接口模式声明与运行时风险属性。"""

    name: str
    required_params: dict[str, type]
    mutating: bool = False
    timeout_ms: int = 5000


@dataclass(frozen=True)
class ToolResult:
    """外部工具沙箱执行结果或结构化错误反馈。"""

    ok: bool
    output: str
    error_code: str = ""
    latency_ms: int = 10


@dataclass(frozen=True)
class ActionStep:
    """策略模型单轮产出的推理思考与工具调用请求。"""

    thought: str
    tool_name: str
    tool_args: dict[str, object]
    output_tokens: int = 120
    is_final: bool = False


@dataclass(frozen=True)
class TrajectoryRecord:
    """全链路可观测轨迹单步结构化审计记录。"""

    step_idx: int
    prefix_hash: str
    thought: str
    tool_name: str
    tool_args: dict[str, object]
    observation: str
    ok: bool
    input_tokens: int
    output_tokens: int
    latency_ms: int


def canonical_action_key(tool_name: str, tool_args: dict[str, object]) -> str:
    """生成参数键有序的规范化动作指纹，用于桩回放匹配与死循环检测。"""
    payload = json.dumps(tool_args, sort_keys=True, ensure_ascii=False)
    return f"{tool_name}({payload})"


def validate_tool_call(
    specs: dict[str, ToolSpec], tool_name: str, tool_args: dict[str, object]
) -> str | None:
    """校验工具名合法性、必填参数完整性与静态类型契约，返回结构化错误说明。"""
    if tool_name not in specs:
        return f"ERR_UNKNOWN_TOOL tool={tool_name}"
    spec = specs[tool_name]
    allowed = set(spec.required_params.keys()) | {"idempotency_key"}
    unknown = sorted(set(tool_args.keys()) - allowed)
    if unknown:
        return f"ERR_UNEXPECTED_ARGS fields={','.join(unknown)}"
    for field_name, expected_type in spec.required_params.items():
        if field_name not in tool_args:
            return f"ERR_MISSING_ARG field={field_name}"
        val = tool_args[field_name]
        if expected_type is int and isinstance(val, bool):
            return f"ERR_TYPE_MISMATCH field={field_name} expected=int got=bool"
        if not isinstance(val, expected_type):
            return (
                f"ERR_TYPE_MISMATCH field={field_name} "
                f"expected={expected_type.__name__} got={type(val).__name__}"
            )
    return None


class MockToolHarness:
    """冻结外部非确定性工具响应的确定性测试桩回放器。"""

    def __init__(self) -> None:
        self._stubs: dict[str, list[ToolResult]] = {}

    def register(
        self, tool_name: str, tool_args: dict[str, object], results: list[ToolResult]
    ) -> None:
        key = canonical_action_key(tool_name, tool_args)
        self._stubs[key] = list(results)

    def execute(self, tool_name: str, tool_args: dict[str, object]) -> ToolResult:
        key = canonical_action_key(tool_name, tool_args)
        queue = self._stubs.get(key)
        if not queue:
            return ToolResult(False, f"no stub registered for {key}", "ERR_NO_STUB", 1)
        if len(queue) > 1:
            return queue.pop(0)
        return queue[0]


@dataclass
class ReActRuntime:
    """带安全策略网关、超时与预算熔断、重复动作拦截及轨迹追踪的智能体运行时。"""

    specs: dict[str, ToolSpec]
    executor: Callable[[str, dict[str, object]], ToolResult]
    static_prefix: str = "SYSTEM_POLICY_AND_TOOL_CATALOG_V1"
    max_steps: int = 12
    max_total_tokens: int = 64000
    max_repeat_actions: int = 2
    approved_mutating_keys: set[str] = field(default_factory=set)

    def _check_policy_gate(
        self, spec: ToolSpec, tool_args: dict[str, object], seen_idem_keys: set[str]
    ) -> ToolResult | None:
        """拦截未授权的高风险写操作工具并强制校验幂等键防重放。"""
        if not spec.mutating:
            return None
        idem_key = tool_args.get("idempotency_key")
        if not isinstance(idem_key, str) or not idem_key:
            return ToolResult(False, "mutating tool requires idempotency_key", "ERR_NO_IDEM_KEY", 1)
        if idem_key in seen_idem_keys:
            return ToolResult(True, f"idempotent replay hit key={idem_key}", "", 1)
        action_fp = canonical_action_key(spec.name, tool_args)
        if action_fp not in self.approved_mutating_keys:
            return ToolResult(False, "blocked by policy gate pending approval", "ERR_POLICY_DENIED", 1)
        seen_idem_keys.add(idem_key)
        return None

    def run(
        self, user_goal: str, policy_fn: Callable[[list[str]], ActionStep]
    ) -> tuple[str, list[TrajectoryRecord]]:
        """执行感知、推理与工具沙箱交互闭环，返回终止状态码与完整审计轨迹。"""
        context_blocks: list[str] = [self.static_prefix, f"goal={user_goal}"]
        trajectory: list[TrajectoryRecord] = []
        action_counts: dict[str, int] = {}
        seen_idem_keys: set[str] = set()
        total_tokens = 0

        for step_idx in range(self.max_steps):
            prompt_text = "\n".join(context_blocks)
            prefix_hash = hashlib.sha256(prompt_text.encode("utf-8")).hexdigest()[:16]
            input_tokens = max(1, len(prompt_text.split()) * 4)
            step = policy_fn(list(context_blocks))
            total_tokens += input_tokens + step.output_tokens
            if total_tokens > self.max_total_tokens:
                return "ABORT_TOKEN_BUDGET", trajectory
            if step.is_final:
                trajectory.append(
                    TrajectoryRecord(
                        step_idx, prefix_hash, step.thought, "FINAL_ANSWER",
                        step.tool_args, "DONE", True, input_tokens, step.output_tokens, 0,
                    )
                )
                return "COMPLETED", trajectory

            fp = canonical_action_key(step.tool_name, step.tool_args)
            action_counts[fp] = action_counts.get(fp, 0) + 1
            if action_counts[fp] > self.max_repeat_actions:
                return "ABORT_ACTION_LOOP", trajectory

            schema_err = validate_tool_call(self.specs, step.tool_name, step.tool_args)
            if schema_err is not None:
                res = ToolResult(False, schema_err, "ERR_SCHEMA", 1)
            else:
                spec = self.specs[step.tool_name]
                gate_res = self._check_policy_gate(spec, step.tool_args, seen_idem_keys)
                res = gate_res if gate_res is not None else self.executor(step.tool_name, step.tool_args)
                if res.latency_ms > spec.timeout_ms:
                    res = ToolResult(False, f"timeout>{spec.timeout_ms}ms", "ERR_TIMEOUT", spec.timeout_ms)

            obs = f"ok={res.ok} code={res.error_code} out={res.output}"
            context_blocks.append(f"thought={step.thought} call={fp}")
            context_blocks.append(f"obs={obs}")
            trajectory.append(
                TrajectoryRecord(
                    step_idx, prefix_hash, step.thought, step.tool_name,
                    dict(step.tool_args), obs, res.ok, input_tokens,
                    step.output_tokens, res.latency_ms,
                )
            )
        return "ABORT_MAX_STEPS", trajectory


def simulate_agent_kv_workload(
    num_turns: int,
    static_prefix_tokens: int,
    obs_tokens_per_turn: int,
    gen_tokens_per_turn: int,
    sticky_routing: bool = True,
    num_workers: int = 8,
) -> dict[str, float]:
    """核算多轮智能体累计输入输出词元比，以及粘性路由对比轮询路由的前缀缓存命中率。"""
    worker_cached_len: dict[int, int] = {w: 0 for w in range(num_workers)}
    total_input = 0
    total_output = 0
    cached_tokens = 0
    context_len = static_prefix_tokens

    for turn in range(num_turns):
        worker_id = 0 if sticky_routing else (turn % num_workers)
        hit = min(context_len, worker_cached_len[worker_id])
        cached_tokens += hit
        total_input += context_len
        total_output += gen_tokens_per_turn
        worker_cached_len[worker_id] = context_len + gen_tokens_per_turn
        context_len += gen_tokens_per_turn + obs_tokens_per_turn

    return {
        "total_input_tokens": float(total_input),
        "total_output_tokens": float(total_output),
        "io_token_ratio": total_input / max(1, total_output),
        "fresh_prefill_tokens": float(total_input - cached_tokens),
        "prefix_hit_rate": cached_tokens / max(1, total_input),
    }


def compare_subagent_isolation(
    parent_prefix_tokens: int,
    subtask_count: int,
    turns_per_subtask: int,
    raw_turn_growth_tokens: int,
    summary_return_tokens: int,
    subagent_prefix_tokens: int = 1200,
) -> dict[str, float]:
    """对比单窗口内联执行与委派独立子智能体（上下文垃圾回收）的累计输入词元消耗。"""
    inline_total = 0
    ctx = parent_prefix_tokens
    for _ in range(subtask_count * turns_per_subtask):
        inline_total += ctx
        ctx += raw_turn_growth_tokens

    isolated_total = 0
    parent_ctx = parent_prefix_tokens
    for _ in range(subtask_count):
        # 主智能体发起一次子任务委派请求，子智能体在独立轻量窗口内跑完并仅回传摘要
        isolated_total += parent_ctx
        sub_ctx = subagent_prefix_tokens
        for _ in range(turns_per_subtask):
            isolated_total += sub_ctx
            sub_ctx += raw_turn_growth_tokens
        parent_ctx += summary_return_tokens
    # 主智能体汇总全部子智能体结论生成最终答复
    isolated_total += parent_ctx

    return {
        "inline_input_tokens": float(inline_total),
        "isolated_input_tokens": float(isolated_total),
        "saved_ratio": 1.0 - (isolated_total / max(1, inline_total)),
    }


def cascade_reliability(
    single_step_p: float,
    num_steps: int,
    max_attempts: int = 1,
    verifier_recall: float = 1.0,
) -> float:
    """核算长程 T 步任务在单步成功率 p、验证器检出率 r_v 与最多 m 次尝试下的端到端成功率。"""
    if not (0.0 <= single_step_p <= 1.0) or not (0.0 <= verifier_recall <= 1.0):
        raise ValueError("概率参数必须位于 [0, 1] 闭区间内")
    if num_steps < 0 or max_attempts < 1:
        raise ValueError("步数必须非负且最大尝试次数至少为 1")
    caught_fail_q = (1.0 - single_step_p) * verifier_recall
    if caught_fail_q >= 1.0:
        step_eff = 0.0
    else:
        step_eff = single_step_p * (1.0 - pow(caught_fail_q, max_attempts)) / (1.0 - caught_fail_q)
    return pow(step_eff, num_steps)


def evaluate_agent_benchmark(
    success_counts: list[int], trials_per_task: int, k: int
) -> dict[str, float]:
    """联合核算有状态环境多试验探索指标无偏 pass@k 与生产连续稳健度无偏 pass^k。"""
    if trials_per_task < k or k < 1 or not success_counts:
        raise ValueError("试验次数必须不小于 k 且任务列表非空")
    denom = math.comb(trials_per_task, k)
    pass_at_k_sum = 0.0
    pass_hat_k_sum = 0.0
    for c in success_counts:
        if c < 0 or c > trials_per_task:
            raise ValueError("成功次数越界")
        fail_ways = math.comb(trials_per_task - c, k) if (trials_per_task - c) >= k else 0
        all_ok_ways = math.comb(c, k) if c >= k else 0
        pass_at_k_sum += 1.0 - (fail_ways / denom)
        pass_hat_k_sum += all_ok_ways / denom
    n_tasks = len(success_counts)
    return {
        "pass_at_k": pass_at_k_sum / n_tasks,
        "pass_power_k": pass_hat_k_sum / n_tasks,
    }
