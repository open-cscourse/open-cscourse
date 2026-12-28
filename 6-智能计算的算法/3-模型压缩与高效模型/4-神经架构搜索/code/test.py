"""验证 6.3.4 神经架构搜索配套代码与正文一致性：python3 test.py"""
import glob
import math
import os
import random
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import nas_sim as ns

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. DARTS 连续松弛前向、双层交替更新收敛与离散 argmax 导出
ops = [
    lambda xs: [0.5 * v for v in xs],                      # 候选 0 弱缩放
    lambda xs: [2.0 * v + 0.5 for v in xs],                # 候选 1 真实目标算子
    lambda xs: [0.0 for _ in xs],                          # 候选 2 零算子
]
op_names = ["weak_conv", "target_conv", "zero"]
alphas = [0.0, 0.0, 0.0]
scales = [1.0, 0.6, 1.0]
x_tr = [0.5, 1.0, 1.5, 2.0]
y_tr = [2.0 * v + 0.5 for v in x_tr]
x_va = [0.25, 0.75, 1.25, 1.75]
y_va = [2.0 * v + 0.5 for v in x_va]
for _ in range(85):
    ns.darts_bilevel_step(x_tr, y_tr, x_va, y_va, scales, alphas, ops, lr_w=0.15, lr_alpha=0.55)
probs = ns.softmax_weights(alphas)
mixed_out = ns.darts_mixed_edge([1.0, 2.0], [0.0, math.log(3.0), -100.0], ops)
chosen = ns.discretize_arch([alphas], op_names)
report(
    "darts_bilevel_and_export",
    abs(sum(probs) - 1.0) < 1e-12 and chosen[0] == "target_conv" and probs[1] > 0.70 and mixed_out[0] > 1.9,
    f"chosen={chosen[0]} p_target={probs[1]:.3f}",
)

# 2. SPOS 单路径均匀采样权重共享超网（验证单步仅更新被采样分支，未采样兄弟分支保持不变）
supernet = [[1.0, 1.0, 1.0], [1.0, 1.0, 1.0]]
rng = random.Random(7)
snap_before = [list(layer) for layer in supernet]
path0, loss0 = ns.spos_train_step(supernet, x_scalar=1.2, y_target=2.4, rng=rng, lr=0.1)
changed_counts = [
    sum(1 for j in range(3) if abs(supernet[l][j] - snap_before[l][j]) > 1e-12)
    for l in range(2)
]
for _ in range(120):
    _, loss_last = ns.spos_train_step(supernet, x_scalar=1.2, y_target=2.4, rng=rng, lr=0.05)
report(
    "spos_single_path_supernet",
    changed_counts == [1, 1] and loss_last < 0.01,
    f"active_per_layer={changed_counts} final_loss={loss_last:.4e}",
)

# 3. 免训练零样本 SynFlow 代理指标（识别断层零通道坍塌并正确区分有效通路容量）
w_collapsed = [[[0.5, 0.4], [0.3, 0.2]], [[0.0, 0.0]]]
w_narrow = [[[0.5, 0.0], [0.0, 0.0]], [[0.5, 0.0]]]
w_wide = [[[0.5, 0.4], [0.3, 0.6]], [[0.5, 0.5]]]
s_zero = ns.synflow_proxy_score(w_collapsed)
s_narrow = ns.synflow_proxy_score(w_narrow)
s_wide = ns.synflow_proxy_score(w_wide)
report(
    "zero_cost_synflow_proxy",
    s_zero == 0.0 and 0.0 < s_narrow < s_wide,
    f"collapsed={s_zero:.2f} narrow={s_narrow:.2f} wide={s_wide:.2f}",
)

# 4. 逐层硬件延迟查找表（LUT）与“相同 FLOPs 不同访存算子真机延迟悬殊”验证
lut = {}
cand_ops = ["fused_k3", "frag_multibranch", "mbconv_k3", "mbconv_k5", "skip"]
base_specs = {
    "fused_k3":         (1.10, 30.0, 120.0, 1.55),  # 高算术强度，FLOPs=30M 但真机延迟仅 1.10 ms
    "frag_multibranch": (2.25, 30.0, 210.0, 1.50),  # 相同 FLOPs=30M，但多分支碎片访存导致延迟 2.25 ms
    "mbconv_k3":        (0.95, 16.0, 110.0, 1.35),
    "mbconv_k5":        (1.65, 26.0, 145.0, 1.78),
    "skip":             (0.15,  0.5,  64.0, 0.20),
}
for l in range(6):
    scale = 1.0 + 0.1 * l
    for op, (lat, flp, mem, acc_gain) in base_specs.items():
        lut[(l, op)] = {
            "latency_ms": round(lat * scale, 3),
            "flops_m": round(flp, 2),
            "peak_kb": round(mem * (1.2 if l < 2 else 0.8), 1),
            "acc_gain": acc_gain * (1.15 if l >= 3 else 1.0),
        }

arch_fused = ["fused_k3"] * 6
arch_frag = ["frag_multibranch"] * 6
res_fused = ns.predict_lut_latency(arch_fused, lut)
res_frag = ns.predict_lut_latency(arch_frag, lut)
exp_lat = ns.expected_lut_latency([[1.0, 0.0, 0.0, 0.0, 0.0]] * 6, cand_ops, lut)
report(
    "lut_equal_flops_latency_gap",
    res_fused["flops_m"] == res_frag["flops_m"]
    and res_frag["latency_ms"] > 1.9 * res_fused["latency_ms"]
    and abs(exp_lat - res_fused["latency_ms"]) < 1e-9,
    f"flops={res_fused['flops_m']}M fused={res_fused['latency_ms']}ms frag={res_frag['latency_ms']}ms",
)

# 5. 双目标帕累托最优前沿过滤（剔除被支配内部架构点，保留延迟严格递增且精度严格递增前沿）
raw_cands = [
    {"arch": "A", "latency_ms": 5.0, "acc": 71.0},
    {"arch": "B", "latency_ms": 6.5, "acc": 70.2},   # 被 A 支配
    {"arch": "C", "latency_ms": 7.2, "acc": 74.5},
    {"arch": "D", "latency_ms": 8.0, "acc": 74.1},   # 被 C 支配
    {"arch": "E", "latency_ms": 9.5, "acc": 76.8},
    {"arch": "F", "latency_ms": 9.5, "acc": 75.0},   # 同延迟被 E 支配
]
front = ns.pareto_frontier(raw_cands)
front_names = [c["arch"] for c in front]
report(
    "pareto_frontier_filter",
    front_names == ["A", "C", "E"],
    f"frontier={front_names}",
)

# 6. 硬件延迟约束下的老化进化搜索（针对严苛低延迟档与宽松高精度档分别定制满足预算的高优子网）
def eval_subnet(arch):
    hw = ns.predict_lut_latency(arch, lut)
    acc = 65.0 + sum(lut[(l, op)]["acc_gain"] for l, op in enumerate(arch))
    return {"acc": round(acc, 3), "latency_ms": hw["latency_ms"]}

tight_best = ns.aging_evolution_hw_search(cand_ops, 6, eval_subnet, latency_limit_ms=6.5, steps=60, seed=11)
loose_best = ns.aging_evolution_hw_search(cand_ops, 6, eval_subnet, latency_limit_ms=11.5, steps=60, seed=11)
report(
    "aging_evolution_hw_adaptation",
    tight_best is not None
    and loose_best is not None
    and tight_best["latency_ms"] <= 6.5
    and loose_best["latency_ms"] <= 11.5
    and loose_best["acc"] > tight_best["acc"] + 2.0,
    f"tight=({tight_best['latency_ms']}ms,{tight_best['acc']}%) loose=({loose_best['latency_ms']}ms,{loose_best['acc']}%)",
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
