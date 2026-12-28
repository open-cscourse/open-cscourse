"""8.3.7 代码生成与AI应用配套教学示意模块（纯 Python 标准库实现）。

包含四个核心机理组件
1. 代码生成 FIM 前后缀重排样本构造与基于 ast 标准库的跨文件符号依赖签名骨架提取
2. 唯一锚点查找替换补丁校验与基于执行反馈的测试时候选搜索修复循环
3. 生产级 AI 网关词元令牌桶限流、并行护栏延迟隐藏与语义缓存加大小模型级联路由核算
4. 具身智能快慢双回路安全制动裕度核算与潜空间世界模型多步前瞻模型预测控制规划
"""
from __future__ import annotations

import ast
import math
from dataclasses import dataclass


def build_fim_prompt(source: str, cursor_offset: int, suffix_limit: int = 1024) -> str:
    """按前缀-后缀-中间（PSM）格式重排光标处上下文，供自回归模型感知首尾约束。"""
    prefix = source[:cursor_offset]
    suffix = source[cursor_offset : cursor_offset + suffix_limit]
    return f"<PRE>{prefix}<SUF>{suffix}<MID>"


def _referenced_symbols(focal_code: str) -> set[str]:
    """借助编译前端抽象语法树收集当前待编辑文件引用的外部类名、函数名与导入符号。"""
    tree = ast.parse(focal_code)
    symbols: set[str] = set()
    for node in ast.walk(tree):
        if isinstance(node, ast.ImportFrom):
            for alias in node.names:
                symbols.add(alias.name)
        elif isinstance(node, ast.Name):
            symbols.add(node.id)
        elif isinstance(node, ast.Attribute):
            symbols.add(node.attr)
    return symbols


def _render_signature_stub(node: ast.AST) -> str:
    """将跨文件类定义或函数定义压缩为保留完整类型注解与返回契约的紧凑签名骨架。"""
    if isinstance(node, ast.FunctionDef):
        args_src = ast.unparse(node.args)
        ret_src = f" -> {ast.unparse(node.returns)}" if node.returns else ""
        return f"def {node.name}({args_src}){ret_src}: ..."
    if isinstance(node, ast.ClassDef):
        lines = [f"class {node.name}:"]
        for item in node.body:
            if isinstance(item, ast.AnnAssign) and isinstance(item.target, ast.Name):
                ann_src = ast.unparse(item.annotation)
                lines.append(f"    {item.target.id}: {ann_src}")
            elif isinstance(item, ast.FunctionDef):
                args_src = ast.unparse(item.args)
                ret_src = f" -> {ast.unparse(item.returns)}" if item.returns else ""
                lines.append(f"    def {item.name}({args_src}){ret_src}: ...")
        return "\n".join(lines) if len(lines) > 1 else f"class {node.name}: ..."
    return ""


def extract_repo_ast_skeleton(
    focal_code: str,
    repo_files: dict[str, str],
    token_budget: int,
) -> str:
    """按跨文件 AST 符号引用关系提取类型签名骨架，在严格词元预算内最大化接口覆盖度。"""
    needed = _referenced_symbols(focal_code)
    ranked_stubs: list[tuple[int, str, str]] = []
    for path in sorted(repo_files):
        tree = ast.parse(repo_files[path])
        for node in tree.body:
            if isinstance(node, (ast.ClassDef, ast.FunctionDef)):
                stub = _render_signature_stub(node)
                sub_names = {
                    sub.name
                    for sub in getattr(node, "body", [])
                    if isinstance(sub, ast.FunctionDef)
                }
                hit_score = (2 if node.name in needed else 0) + len(sub_names & needed)
                if hit_score > 0:
                    ranked_stubs.append((-hit_score, path, f"# file {path}\n{stub}"))
    ranked_stubs.sort()
    selected: list[str] = []
    used_tokens = 0
    for _, _, block in ranked_stubs:
        cost = len(block.split())
        if used_tokens + cost <= token_budget:
            selected.append(block)
            used_tokens += cost
    return "\n".join(selected)


def apply_search_replace_patch(
    original: str,
    search_block: str,
    replace_block: str,
) -> str:
    """校验查找块在原文件中精确唯一出现一次后执行局部替换，防止整文件重写篡改与歧义落位。"""
    occurrences = original.count(search_block)
    if occurrences == 0:
        raise ValueError("search_block_not_found")
    if occurrences > 1:
        raise ValueError("search_block_ambiguous")
    return original.replace(search_block, replace_block, 1)


def run_execution_guided_repair(
    original_code: str,
    entry_fn: str,
    test_cases: list[tuple[tuple[object, ...], object]],
    candidate_patches: list[tuple[str, str]],
) -> dict[str, object]:
    """在隔离命名空间中依次应用候选补丁并运行确定性单测套件，依据执行反馈筛选正确修复。"""
    history: list[dict[str, object]] = []
    for idx, (search_blk, replace_blk) in enumerate(candidate_patches, start=1):
        try:
            patched = apply_search_replace_patch(original_code, search_blk, replace_blk)
            namespace: dict[str, object] = {}
            compiled = compile(patched, f"<sandbox_candidate_{idx}>", "exec")
            exec(compiled, namespace)
            fn = namespace[entry_fn]
            if not callable(fn):
                raise TypeError("entry_not_callable")
            for args, expected in test_cases:
                actual = fn(*args)
                if actual != expected:
                    raise AssertionError(f"args={args} expected={expected} got={actual}")
            history.append({"attempt": idx, "status": "passed", "error": ""})
            return {"accepted_code": patched, "attempts": idx, "history": history}
        except Exception as exc:
            history.append({"attempt": idx, "status": "failed", "error": type(exc).__name__})
    return {"accepted_code": None, "attempts": len(candidate_patches), "history": history}


@dataclass
class TokenBucketLimiter:
    """租户级词元令牌桶限流器，按输入加最大输出预估词元数拦截突发流量洪峰。"""

    capacity: float
    refill_per_sec: float
    available: float
    last_ts: float = 0.0

    def allow_request(self, now_ts: float, prompt_tokens: int, max_new_tokens: int) -> bool:
        elapsed = max(0.0, now_ts - self.last_ts)
        self.available = min(self.capacity, self.available + elapsed * self.refill_per_sec)
        self.last_ts = now_ts
        cost = float(prompt_tokens + max_new_tokens)
        if self.available >= cost:
            self.available -= cost
            return True
        return False


@dataclass(frozen=True)
class GatewayRequest:
    """单条线上请求的特征画像，含语义缓存最高相似度、任务复杂度分与两级模型可否答对标记。"""

    cache_similarity: float
    complexity: float
    small_confidence: float
    small_correct: bool
    large_correct: bool


def evaluate_gateway_cascade(
    requests: list[GatewayRequest],
    cache_thresh: float = 0.92,
    easy_thresh: float = 0.55,
    conf_thresh: float = 0.80,
) -> dict[str, float]:
    """核算带并行输入护栏、语义缓存、轻量小模型分流与低置信度回退旗舰大模型的延迟与成本。"""
    guardrail_ms = 25.0
    cache_ms, cache_cost = 12.0, 0.00005
    small_prefill_ms, small_decode_ms, small_cost = 20.0, 110.0, 0.00040
    large_prefill_ms, large_decode_ms, large_cost = 75.0, 745.0, 0.00850

    total_ms = 0.0
    total_cost = 0.0
    correct_cnt = 0
    cache_hits, small_only, large_calls = 0, 0, 0

    for req in requests:
        if req.cache_similarity >= cache_thresh:
            cache_hits += 1
            total_ms += max(guardrail_ms, cache_ms)
            total_cost += cache_cost
            correct_cnt += 1 if req.large_correct else 0
        elif req.complexity <= easy_thresh:
            first_stage_ms = max(guardrail_ms, small_prefill_ms) + small_decode_ms
            if req.small_confidence >= conf_thresh:
                small_only += 1
                total_ms += first_stage_ms
                total_cost += small_cost
                correct_cnt += 1 if req.small_correct else 0
            else:
                large_calls += 1
                total_ms += first_stage_ms + large_prefill_ms + large_decode_ms
                total_cost += small_cost + large_cost
                correct_cnt += 1 if req.large_correct else 0
        else:
            large_calls += 1
            total_ms += max(guardrail_ms, large_prefill_ms) + large_decode_ms
            total_cost += large_cost
            correct_cnt += 1 if req.large_correct else 0

    n = max(1, len(requests))
    return {
        "avg_latency_ms": total_ms / n,
        "cost_per_1k_usd": (total_cost / n) * 1000.0,
        "accuracy": correct_cnt / n,
        "cache_ratio": cache_hits / n,
        "small_ratio": small_only / n,
        "large_ratio": large_calls / n,
    }


def check_dual_loop_safety_margin(
    obstacle_dist_m: float,
    speed_mps: float,
    loop_hz: float,
    comm_jitter_s: float,
    max_decel_mps2: float = 6.0,
) -> dict[str, float | bool]:
    """核算单个控制周期加通信抖动内的盲行距离与全力制动总停车距离是否超出物理避障边界。"""
    reaction_s = (1.0 / loop_hz) + comm_jitter_s
    blind_travel_m = speed_mps * reaction_s
    braking_m = (speed_mps * speed_mps) / (2.0 * max_decel_mps2)
    stop_dist_m = blind_travel_m + braking_m
    return {
        "reaction_s": reaction_s,
        "blind_travel_m": blind_travel_m,
        "stop_dist_m": stop_dist_m,
        "is_safe": stop_dist_m < obstacle_dist_m,
    }


class WorldModelMPCPlanner:
    """紧凑潜空间世界模型多步反事实推演与模型预测控制（MPC）安全轨迹优选器。"""

    def __init__(
        self,
        goal: tuple[float, float],
        hazard_center: tuple[float, float],
        hazard_radius: float,
        dt: float = 0.2,
    ) -> None:
        self.goal = goal
        self.hazard_center = hazard_center
        self.hazard_radius = hazard_radius
        self.dt = dt

    def predict_next_latent(
        self,
        state: tuple[float, float],
        action: tuple[float, float],
    ) -> tuple[tuple[float, float], float]:
        """学习到的潜状态转移函数 z_{t+1} = f(z_t, a_t) 与碰撞风险预测头 r(z_{t+1})。"""
        nx = state[0] + action[0] * self.dt
        ny = state[1] + action[1] * self.dt
        dist_hazard = math.hypot(nx - self.hazard_center[0], ny - self.hazard_center[1])
        collision_risk = 1.0 if dist_hazard <= self.hazard_radius else 0.0
        return (nx, ny), collision_risk

    def select_action(
        self,
        init_state: tuple[float, float],
        candidate_sequences: list[list[tuple[float, float]]],
        risk_limit: float = 0.0,
    ) -> tuple[tuple[float, float], float]:
        """在内部世界模型中并行展开多条候选动作序列，剔除碰撞轨迹并返回最低代价首步动作。"""
        best_first_action = (0.0, 0.0)
        best_cost = float("inf")
        for seq in candidate_sequences:
            z = init_state
            max_risk = 0.0
            effort = 0.0
            for act in seq:
                z, risk = self.predict_next_latent(z, act)
                max_risk = max(max_risk, risk)
                effort += 0.02 * (act[0] * act[0] + act[1] * act[1])
            if max_risk > risk_limit:
                continue
            goal_dist = math.hypot(z[0] - self.goal[0], z[1] - self.goal[1])
            total_cost = goal_dist + effort
            if total_cost < best_cost:
                best_cost = total_cost
                best_first_action = seq[0]
        return best_first_action, best_cost
