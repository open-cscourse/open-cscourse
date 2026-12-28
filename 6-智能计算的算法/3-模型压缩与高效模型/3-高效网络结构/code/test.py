"""验证 6.3.3 高效网络结构配套代码与正文一致性 python3 test.py"""
import glob
import math
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import efficient_arch as ea

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 深度可分离卷积与倒置残差块的精确参数量及乘加量比值核验
prof = ea.conv_cost_profile(h=56, w=56, c_in=64, c_out=64, k=3, expand_ratio=6)
expected_ratio = (1.0 / 64.0) + (1.0 / 9.0)  # 73 / 576 ≈ 0.126736
err_ratio = abs(prof["dsc_ratio"] - expected_ratio)
report(
    "depthwise_separable_cost",
    prof["std"][0] == 36864 and prof["dsc"][0] == 4672 and err_ratio < 1e-12,
    f"std_params={prof['std'][0]} dsc_params={prof['dsc'][0]} ratio={prof['dsc_ratio']:.4f}",
)

# 2. 无参数通道混洗的跨组均匀特征混合核验（G=3 组，每组 M=4 通道，共 12 通道）
G, M = 3, 4
src_group_tags = [g for g in range(G) for _ in range(M)]
shuffled_tags = ea.channel_shuffle(src_group_tags, G)
out_groups = [set(shuffled_tags[g * M : (g + 1) * M]) for g in range(G)]
all_mixed = all(grp == {0, 1, 2} for grp in out_groups)
report(
    "channel_shuffle_mixing",
    len(shuffled_tags) == G * M and all_mixed,
    f"out_groups={out_groups}",
)

# 3. EfficientNet 复合缩放算力预算定律核验（alpha=1.2, beta=1.1, gamma=1.15 -> 单步基数约 1.92 ≈ 2）
sc1 = ea.compound_scale_cost(phi=1.0, alpha=1.2, beta=1.1, gamma=1.15)
sc2 = ea.compound_scale_cost(phi=2.0, alpha=1.2, beta=1.1, gamma=1.15)
report(
    "compound_scaling_budget",
    1.90 < sc1["flops_mul"] < 2.05 and abs(sc2["flops_mul"] - sc1["flops_mul"] ** 2) < 1e-12,
    f"phi1_flops={sc1['flops_mul']:.3f}x phi2_flops={sc2['flops_mul']:.3f}x",
)

# 4. RepVGG 训练态三分支（3x3 + 1x1 + Identity）与推理态单路融合 3x3 卷积零误差等价核验
C = 4
w3 = [
    [[[((o * 11 + i * 7 + r * 3 + c) % 13 - 6) * 0.1 for c in range(3)] for r in range(3)] for i in range(C)]
    for o in range(C)
]
b3 = [(o - 1.5) * 0.2 for o in range(C)]
w1 = [[((o * 5 + i * 3) % 9 - 4) * 0.15 for i in range(C)] for o in range(C)]
b1 = [(2.0 - o) * 0.1 for o in range(C)]
patch = [[[(i * 9 + r * 3 + c - 12) * 0.25 for c in range(3)] for r in range(3)] for i in range(C)]

w_eq, b_eq = ea.repvgg_fuse_3branch(w3, b3, w1, b1, use_identity=True)
y_train = ea.multibranch_patch_forward(patch, w3, b3, w1, b1, use_identity=True)
y_infer = ea.conv3x3_patch_forward(patch, w_eq, b_eq)
err_rep = max(abs(u - v) for u, v in zip(y_train, y_infer))
report("repvgg_reparam_equivalence", err_rep < 1e-12, f"max_err={err_rep:.2e}")

# 5. 二分软匹配词元合并 ToMe 与比例注意力权重守恒核验
# 构造 4 个几乎相同的蓝天背景词元（下标 0, 1, 2, 3）与 4 个正交前景目标词元（下标 4, 5, 6, 7）
tokens = [
    [1.00, 0.02, 0.00, 0.00],
    [0.99, 0.01, 0.00, 0.00],
    [1.01, 0.01, 0.00, 0.00],
    [1.00, 0.03, 0.00, 0.00],
    [0.00, 1.00, 0.00, 0.00],
    [0.00, 0.00, 1.00, 0.00],
    [0.00, 0.00, 0.00, 1.00],
    [0.00, -0.7, 0.70, 0.00],
]
sizes0 = [1.0] * len(tokens)
merged_toks, merged_sizes = ea.tome_merge_step(tokens, sizes0, r=2)
# 合并两个完全相同的键词元后，比例注意力对合并后词元（size=2）分配的概率等于合并前两词元概率之和
q = [0.6, 0.3, -0.2, 0.5]
k_dup = [[1.0, 0.0, 0.0, 0.0], [1.0, 0.0, 0.0, 0.0], [0.0, 1.0, 0.0, 0.0]]
p_raw = ea.proportional_attention_scores(q, k_dup, [1.0, 1.0, 1.0])
p_mrg = ea.proportional_attention_scores(q, [[1.0, 0.0, 0.0, 0.0], [0.0, 1.0, 0.0, 0.0]], [2.0, 1.0])
err_attn = max(abs((p_raw[0] + p_raw[1]) - p_mrg[0]), abs(p_raw[2] - p_mrg[1]))
report(
    "tome_merge_and_prop_attn",
    len(merged_toks) == 6 and abs(sum(merged_sizes) - 8.0) < 1e-12 and err_attn < 1e-12,
    f"len={len(merged_toks)} weight_sum={sum(merged_sizes):.1f} attn_err={err_attn:.2e}",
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
