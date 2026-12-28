"""验证 8.3.7 代码生成与AI应用配套代码功能断言与正文幻灯片逐字一致性 python3 test.py"""
from __future__ import annotations

import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import codegen_ai_apps as app

ok = True


def report(name: str, cond: bool, detail: str = "") -> None:
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. FIM 光标前后缀重排（PSM 格式）验证
sample_src = "def clamp(x: int, hi: int) -> int:\n    return \n"
cursor = sample_src.index("return ") + len("return ")
fim_prompt = app.build_fim_prompt(sample_src, cursor_offset=cursor, suffix_limit=64)
report(
    "fim_psm_formatting",
    fim_prompt.startswith("<PRE>def clamp")
    and "<SUF>\n<MID>" in fim_prompt
    and fim_prompt.endswith("<MID>"),
    f"len={len(fim_prompt)}",
)

# 2. 跨文件 AST 符号依赖签名骨架提取 vs 朴素文本截断（严格词元预算下保留被调用签名）
focal_file = (
    "from billing import QuotaLedger\n"
    "from metrics import format_cost\n\n"
    "def charge_user(ledger: QuotaLedger, units: int) -> str:\n"
    "    rem = ledger.deduct(units)\n"
    "    return format_cost(rem)\n"
)
repo_files = {
    "billing.py": (
        "class QuotaLedger:\n"
        "    tenant_id: str\n"
        "    def deduct(self, units: int) -> int:\n"
        "        step_a = max(0, units)\n"
        "        step_b = step_a * 1\n"
        "        step_c = step_b + 0\n"
        "        step_d = step_c - 0\n"
        "        return 100 - step_d\n\n"
        "class UnusedAuditExporter:\n"
        "    def dump_csv(self, path: str) -> bool:\n"
        "        return True\n"
    ),
    "metrics.py": (
        "def format_cost(balance: int) -> str:\n"
        "    prefix = 'BAL'\n"
        "    padded = str(balance).zfill(4)\n"
        "    return f'{prefix}-{padded}'\n"
    ),
    "unrelated.py": (
        "def render_banner(title: str) -> str:\n"
        "    return title.upper()\n"
    ),
}
budget = 36
ast_ctx = app.extract_repo_ast_skeleton(focal_file, repo_files, token_budget=budget)
naive_concat = "\n".join(repo_files[k] for k in sorted(repo_files))
naive_truncated = " ".join(naive_concat.split()[:budget])
ast_tokens = len(ast_ctx.split())
report(
    "repo_ast_skeleton_budget",
    ast_tokens <= budget
    and "class QuotaLedger:" in ast_ctx
    and "def deduct(self, units: int) -> int: ..." in ast_ctx
    and "def format_cost(balance: int) -> str: ..." in ast_ctx
    and "UnusedAuditExporter" not in ast_ctx
    and "format_cost" not in naive_truncated,
    f"ast_tokens={ast_tokens}/{budget} naive_has_format_cost={'format_cost' in naive_truncated}",
)

# 3. 精确查找替换补丁唯一锚点校验与沙箱测试引导自我修复循环
buggy_src = (
    "def moving_avg(vals: list[float], win: int) -> list[float]:\n"
    "    if win <= 0 or len(vals) < win:\n"
    "        return []\n"
    "    out: list[float] = []\n"
    "    for i in range(len(vals) - win):\n"
    "        out.append(sum(vals[i : i + win]) / win)\n"
    "    return out\n"
)
# 验证歧义或不存在锚点被精确拦截
ambig_blocked = False
try:
    app.apply_search_replace_patch("x = 1\nx = 1\n", "x = 1", "x = 2")
except ValueError as err:
    ambig_blocked = str(err) == "search_block_ambiguous"

candidates = [
    # 候选 1 语法错误或边界仍错（多算越界一格导致除以 win 掺入空切片）
    (
        "    for i in range(len(vals) - win):",
        "    for i in range(len(vals) - win + 2):",
    ),
    # 候选 2 正确修复 off-by-one 边界
    (
        "    for i in range(len(vals) - win):",
        "    for i in range(len(vals) - win + 1):",
    ),
]
tests = [
    (([2.0, 4.0, 6.0], 2), [3.0, 5.0]),
    (([10.0, 20.0, 30.0], 3), [20.0]),
    (([1.0, 2.0], 5), []),
]
repair_res = app.run_execution_guided_repair(buggy_src, "moving_avg", tests, candidates)
report(
    "execution_guided_patch_repair",
    ambig_blocked
    and repair_res["attempts"] == 2
    and repair_res["accepted_code"] is not None
    and "len(vals) - win + 1" in str(repair_res["accepted_code"]),
    f"ambig_blocked={ambig_blocked} attempts={repair_res['attempts']}",
)

# 4. 租户级词元令牌桶限流与生产级 AI 网关缓存加级联路由帕累托核算
limiter = app.TokenBucketLimiter(capacity=1000.0, refill_per_sec=200.0, available=1000.0, last_ts=0.0)
ok_first = limiter.allow_request(0.0, prompt_tokens=600, max_new_tokens=300)  # 剩 100
deny_burst = not limiter.allow_request(0.5, prompt_tokens=200, max_new_tokens=150)  # 0.5s 补 100 -> 200 < 350
ok_refilled = limiter.allow_request(2.0, prompt_tokens=200, max_new_tokens=150)  # 再过 1.5s 补 300 -> 500 >= 350

workload: list[app.GatewayRequest] = []
# 25% 语义缓存命中请求
for _ in range(25):
    workload.append(app.GatewayRequest(0.96, 0.30, 0.92, True, True))
# 50% 简单分类抽取请求（其中 45 条小模型高置信答对，5 条低置信自动回退旗舰大模型救回）
for _ in range(45):
    workload.append(app.GatewayRequest(0.40, 0.35, 0.91, True, True))
for _ in range(5):
    workload.append(app.GatewayRequest(0.40, 0.50, 0.62, False, True))
# 25% 高难多步推理请求（直接路由至旗舰大模型）
for _ in range(23):
    workload.append(app.GatewayRequest(0.25, 0.85, 0.40, False, True))
for _ in range(2):
    workload.append(app.GatewayRequest(0.25, 0.92, 0.30, False, False))

cascade_stats = app.evaluate_gateway_cascade(workload)
all_large_stats = app.evaluate_gateway_cascade(workload, cache_thresh=1.01, easy_thresh=-1.0)
all_small_stats = app.evaluate_gateway_cascade(workload, cache_thresh=1.01, easy_thresh=1.01, conf_thresh=0.0)
report(
    "gateway_limiter_and_cascade",
    ok_first
    and deny_burst
    and ok_refilled
    and abs(cascade_stats["accuracy"] - all_large_stats["accuracy"]) < 1e-9
    and cascade_stats["accuracy"] > all_small_stats["accuracy"] + 0.25
    and cascade_stats["cost_per_1k_usd"] < all_large_stats["cost_per_1k_usd"] * 0.35
    and cascade_stats["avg_latency_ms"] < all_large_stats["avg_latency_ms"] * 0.45,
    f"cascade(lat={cascade_stats['avg_latency_ms']:.1f}ms,cost=${cascade_stats['cost_per_1k_usd']:.2f}/1k,"
    f"acc={cascade_stats['accuracy']:.2f}) vs all_large(lat={all_large_stats['avg_latency_ms']:.1f}ms,"
    f"cost=${all_large_stats['cost_per_1k_usd']:.2f}/1k,acc={all_large_stats['accuracy']:.2f})",
)

# 5. 具身快慢双回路硬实时制动安全包线对比（2 Hz 云端串行 vs 200 Hz 机载伺服）
cloud_loop = app.check_dual_loop_safety_margin(
    obstacle_dist_m=0.40, speed_mps=1.5, loop_hz=2.0, comm_jitter_s=0.15
)
edge_servo = app.check_dual_loop_safety_margin(
    obstacle_dist_m=0.40, speed_mps=1.5, loop_hz=200.0, comm_jitter_s=0.0
)
report(
    "embodied_dual_loop_safety",
    (cloud_loop["is_safe"] is False)
    and (edge_servo["is_safe"] is True)
    and float(cloud_loop["stop_dist_m"]) > 1.10
    and float(edge_servo["stop_dist_m"]) < 0.25,
    f"cloud_stop={cloud_loop['stop_dist_m']:.3f}m(safe={cloud_loop['is_safe']}) "
    f"edge_stop={edge_servo['stop_dist_m']:.3f}m(safe={edge_servo['is_safe']})",
)

# 6. 潜空间世界模型多步反事实推演与避障轨迹优选验证
planner = app.WorldModelMPCPlanner(goal=(1.0, 0.0), hazard_center=(0.5, 0.0), hazard_radius=0.22, dt=0.25)
candidate_seqs = [
    # 轨迹 A 贪心直线冲向目标，但第 2 步穿过 (0.5, 0.0) 碰撞危险区
    [(1.0, 0.0), (1.0, 0.0), (1.0, 0.0), (1.0, 0.0)],
    # 轨迹 B 先向上绕开危险区再折向目标，全程零碰撞风险且贴近目标
    [(1.0, 1.2), (1.0, 0.2), (1.0, -0.6), (1.0, -0.8)],
    # 轨迹 C 原地退缩，虽安全但远离目标
    [(-0.4, 0.0), (-0.4, 0.0), (-0.4, 0.0), (-0.4, 0.0)],
]
chosen_act, chosen_cost = planner.select_action((0.0, 0.0), candidate_seqs, risk_limit=0.0)
report(
    "world_model_latent_mpc",
    chosen_act == (1.0, 1.2) and chosen_cost < 0.20,
    f"chosen_first_action={chosen_act} cost={chosen_cost:.3f}",
)

# 7. 正文与幻灯片多行 Python 代码块逐字一致性校验
srcs = [open(f, encoding="utf-8").read() for f in glob.glob("*.py")]
srcs += [re.sub(r"(\S)[ \t]+#.*$", r"\1", s, flags=re.M) for s in srcs]
for md in ("../content.md", "../slides.md"):
    if not os.path.exists(md):
        continue
    md_ok = True
    for blk in re.findall(r"```python\n(.*?)\n```", open(md, encoding="utf-8").read(), re.S):
        if "\n" in blk and not any(blk in s for s in srcs):
            report("verbatim_" + os.path.basename(md), False, blk.split("\n")[0])
            md_ok = False
    if md_ok:
        report("verbatim_" + os.path.basename(md), True)

sys.exit(0 if ok else 1)
