"""验证 6.2.2 预训练与缩放配套代码与正文一致性：python3 test.py"""
import glob
import math
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import pretrain_scaling as ps

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 稠密 Transformer 单词元训练算力 6N 近似误差与超长序列注意力占比反转校验
short_ctx = ps.transformer_train_flops_per_token(32, 4096, 11008, seq_len=2048, swiglu=True)
long_ctx = ps.transformer_train_flops_per_token(32, 4096, 11008, seq_len=32768, swiglu=True)
report(
    "flops_6nd_approximation",
    short_ctx["n_params"] == 6476005376
    and short_ctx["approx_rel_err"] < 0.08
    and long_ctx["attn_flops"] > long_ctx["linear_flops"],
    f"N={short_ctx['n_params']} err_2k={short_ctx['approx_rel_err']:.4f} "
    f"attn_32k_ratio={long_ctx['attn_flops'] / long_ctx['total_flops']:.3f}",
)

# 2. Chinchilla 固定训练算力最优解验证（对比偏离最优配比的同算力点损失更高）
c_budget = 5.76e23  # 约对应 70B 参数在 1.4T 词元附近训练的算力级
n_opt, d_opt = ps.chinchilla_optimal_nd(c_budget)
loss_opt = ps.chinchilla_loss(n_opt, d_opt)
loss_big_n = ps.chinchilla_loss(n_opt * 3.0, d_opt / 3.0)
loss_small_n = ps.chinchilla_loss(n_opt / 3.0, d_opt * 3.0)
report(
    "chinchilla_optimal_allocation",
    abs(6.0 * n_opt * d_opt - c_budget) / c_budget < 1e-12
    and loss_opt < loss_big_n
    and loss_opt < loss_small_n,
    f"N_opt={n_opt/1e9:.2f}B D_opt={d_opt/1e12:.2f}T ratio={d_opt/n_opt:.1f} L_opt={loss_opt:.4f}",
)

# 3. 推理感知缩放权衡（零推理负载选训练最优大模型，高累计推理负载选过度训练小模型）
cands = [i * 1e9 for i in range(4, 121, 2)]
train_only = ps.select_inference_optimal_model(loss_opt, infer_tokens=0.0, candidates_n=cands)
heavy_infer = ps.select_inference_optimal_model(loss_opt, infer_tokens=2.0e14, candidates_n=cands)
report(
    "inference_aware_overtraining",
    heavy_infer["n_params"] < train_only["n_params"] * 0.5
    and heavy_infer["tokens_per_param"] > train_only["tokens_per_param"] * 5.0,
    f"train_only=({train_only['n_params']/1e9:.0f}B, {train_only['tokens_per_param']:.1f} tok/param) "
    f"heavy_infer=({heavy_infer['n_params']/1e9:.0f}B, {heavy_infer['tokens_per_param']:.1f} tok/param)",
)

# 4. 多文档序列打包、文档内位置归零与块对角因果注意力隔离掩码
toks, docs, pos, mask = ps.pack_documents_and_mask([[11, 12], [21, 22, 23]], seq_len=7, eos_id=0)
same_doc_causal_ok = mask[2][0] and mask[2][1] and mask[2][2] and (not mask[1][2])
cross_doc_blocked = all(not mask[i][j] for i in range(3, 7) for j in range(0, 3))
pos_reset_ok = (pos == [0, 1, 2, 0, 1, 2, 3])
report(
    "sequence_packing_block_mask",
    len(toks) == 7 and same_doc_causal_ok and cross_doc_blocked and pos_reset_ok,
    f"docs={docs} pos={pos}",
)

# 5. WSD 学习率调度分支续训一致性（早分叉退火与晚分叉续训共享完全一致的前序稳定段轨迹）
lr_early_branch = [ps.wsd_lr_schedule(s, 100, 500, 100, 3e-4, 3e-5) for s in (50, 300, 500, 550, 600)]
lr_late_branch = [ps.wsd_lr_schedule(s, 100, 900, 100, 3e-4, 3e-5) for s in (50, 300, 500, 950, 1000)]
report(
    "wsd_branch_consistency",
    lr_early_branch[0] == lr_late_branch[0] == 1.5e-4
    and lr_early_branch[1] == lr_late_branch[1] == 3e-4
    and lr_early_branch[2] == lr_late_branch[2] == 3e-4
    and abs(lr_early_branch[4] - 3e-5) < 1e-12
    and abs(lr_late_branch[4] - 3e-5) < 1e-12,
    f"early_end={lr_early_branch[-1]:.1e} late_end={lr_late_branch[-1]:.1e}",
)

# 6. QK-Norm 抑制注意力内积爆炸与 z-loss 保持类别概率不变并拉回对数配分函数
q_blow = [40.0, -30.0, 50.0, -20.0]
k_blow = [35.0, -25.0, 45.0, -15.0]
drifted_logits = [120.0, 122.0, 119.0]
raw_res = ps.stabilize_qk_and_zloss(q_blow, k_blow, drifted_logits, 1, use_qknorm=False, z_coeff=0.0)
stab_res = ps.stabilize_qk_and_zloss(q_blow, k_blow, drifted_logits, 1, use_qknorm=True, z_coeff=1e-4)
prob_diff = max(abs(a - b) for a, b in zip(raw_res["probs"], stab_res["probs"]))
report(
    "qknorm_and_zloss_stability",
    raw_res["attn_logit"] > 1000.0
    and abs(stab_res["attn_logit"]) <= math.sqrt(len(q_blow)) + 1e-6
    and prob_diff < 1e-12
    and sum(stab_res["z_grads"]) > 0.02,
    f"raw_qk={raw_res['attn_logit']:.1f} norm_qk={stab_res['attn_logit']:.3f} log_z={stab_res['log_z']:.1f}",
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
