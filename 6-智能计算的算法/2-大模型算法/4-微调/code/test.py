"""验证 6.2.4 微调配套代码与正文一致性：python3 test.py"""
import glob
import math
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import finetune as ft

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 多轮对话 SFT 响应掩码：提示位置 (-100) 梯度严格清零，修改提示位置 logits 不改变损失值
logits_a = [
    [9.0, -3.0, 1.0, 0.5],   # t=0 系统提示词（屏蔽）
    [-2.0, 8.0, 0.0, 1.0],   # t=1 用户提问词（屏蔽）
    [0.2, 1.8, 0.5, -0.4],   # t=2 助手回复第 1 词（计入损失，目标标签 1）
    [-0.5, 0.1, 2.2, 0.3],   # t=3 助手回复结束词 <|im_end|>（计入损失，目标标签 2）
]
logits_b = [
    [-50.0, 42.0, -10.0, 7.0],  # 大幅篡改提示位置的对数几率
    [13.0, -25.0, 9.0, -4.0],
    [0.2, 1.8, 0.5, -0.4],
    [-0.5, 0.1, 2.2, 0.3],
]
labels = [-100, -100, 1, 2]
loss_a, grads_a = ft.masked_sft_loss_and_grad(logits_a, labels)
loss_b, _ = ft.masked_sft_loss_and_grad(logits_b, labels)
prompt_grad_norm = sum(abs(g) for t in (0, 1) for g in grads_a[t])
reply_grad_norm = sum(abs(g) for t in (2, 3) for g in grads_a[t])
report(
    "sft_response_masking",
    abs(loss_a - loss_b) < 1e-12 and prompt_grad_norm == 0.0 and reply_grad_norm > 0.1,
    f"loss={loss_a:.4f} prompt_grad={prompt_grad_norm} reply_grad={reply_grad_norm:.4f}",
)

# 2. LoRA 非对称初始化：A 非零、B=0 时第 0 步输出严格等于基座，且对 B 的初始梯度非零（打破鞍点）
W0 = [
    [0.5, -0.2, 0.8, 0.1],
    [-0.4, 0.7, -0.1, 0.6],
    [0.3, 0.2, -0.5, 0.9],
]
A_init = [
    [0.3, -0.5, 0.2, 0.4],
    [-0.6, 0.1, 0.7, -0.2],
]
B_zero = [[0.0, 0.0], [0.0, 0.0], [0.0, 0.0]]
x_in = [1.2, -0.8, 0.5, 1.0]
base_y = ft.matvec(W0, x_in)
init_y = ft.lora_forward(x_in, W0, A_init, B_zero, alpha=4.0)
grad_B0 = ft.lora_b_zero_step_grad(x_in, A_init, [0.5, -0.3, 0.2], alpha=4.0)
grad_B0_norm = sum(abs(v) for row in grad_B0 for v in row)
err_init = max(abs(u - v) for u, v in zip(base_y, init_y))
report(
    "lora_zero_perturbation_init",
    err_init == 0.0 and grad_B0_norm > 0.1,
    f"init_err={err_init} grad_B0_l1={grad_B0_norm:.4f}",
)

# 3. LoRA 训练后原位合并：旁路前向 W0 x + (alpha/r) B(Ax) 与合并权重 W_merged x 零误差等价
B_trained = [[0.25, -0.4], [-0.15, 0.35], [0.5, 0.1]]
y_bypass = ft.lora_forward(x_in, W0, A_init, B_trained, alpha=4.0)
W_merged = ft.lora_merge(W0, A_init, B_trained, alpha=4.0)
y_merged = ft.matvec(W_merged, x_in)
err_merge = max(abs(u - v) for u, v in zip(y_bypass, y_merged))
report("lora_zero_overhead_merge", err_merge < 1e-12, f"merge_err={err_merge:.2e}")

# 4. 700 亿参数模型静态训练显存账本：全参 >1 TB，BF16-LoRA ~142.6 GB，NF4-QLoRA ~38.7 GB（单张 48GB/80GB 卡可容纳）
N_70B = 70_000_000_000
N_LORA = 160_000_000  # 约占 0.23% 可训练参数
mem_full = ft.estimate_finetune_memory_bytes(N_70B, N_70B, mode="full")
mem_lora = ft.estimate_finetune_memory_bytes(N_70B, N_LORA, mode="lora_bf16")
mem_qlora = ft.estimate_finetune_memory_bytes(N_70B, N_LORA, mode="qlora_nf4")
gb = 1e9
report(
    "qlora_70b_memory_budget",
    mem_full == 1_120_000_000_000 and (142 * gb < mem_lora < 143 * gb) and (38 * gb < mem_qlora < 39 * gb),
    f"full={mem_full/gb:.1f}GB lora={mem_lora/gb:.2f}GB qlora={mem_qlora/gb:.2f}GB",
)

# 5. DoRA 幅度与方向解耦：初始 m=||W0||_row 且 B=0 时还原基座；更新后单独缩放幅度精确改变输出行范数
m_init = [math.sqrt(sum(v * v for v in row)) for row in W0]
_, y_dora_init = ft.dora_merge_and_forward(x_in, W0, A_init, B_zero, m_init, alpha=4.0, eps=0.0)
err_dora0 = max(abs(u - v) for u, v in zip(base_y, y_dora_init))
m_scaled = [2.0 * m for m in m_init]
W_dora_upd, _ = ft.dora_merge_and_forward(x_in, W0, A_init, B_trained, m_scaled, alpha=4.0, eps=0.0)
norms_upd = [math.sqrt(sum(v * v for v in row)) for row in W_dora_upd]
err_norm = max(abs(nu - ms) for nu, ms in zip(norms_upd, m_scaled))
report(
    "dora_magnitude_direction",
    err_dora0 < 1e-12 and err_norm < 1e-12,
    f"init_err={err_dora0:.2e} norm_err={err_norm:.2e}",
)

# 6. TIES-Merging 多专家合并：修剪微小噪声并在符号冲突坐标消除反向拉锯抵消
base_w = [1.0, 2.0, -1.0, 0.5]
# 专家 1, 2 在坐标 0 上有强正增量 (+0.8, +0.6)，专家 3 在坐标 0 上有弱负冲突 (-0.5) 且在坐标 2 上有强正增量 (+0.9)
# 坐标 1 和 3 含微小冗余噪声 (+0.02, -0.01 等)，在 keep_ratio=0.5 下应被修剪归零
exp1 = [1.8, 2.02, -0.97, 0.90]   # tau1 = [+0.80, +0.02, +0.03, +0.40] -> 保留坐标 0, 3
exp2 = [1.6, 1.99, -1.02, 0.92]   # tau2 = [+0.60, -0.01, -0.02, +0.42] -> 保留坐标 0, 3
exp3 = [0.5, 2.01, -0.10, 0.48]   # tau3 = [-0.50, +0.01, +0.90, -0.02] -> 保留坐标 2, 0
merged_ties = ft.ties_merge_task_vectors(base_w, [exp1, exp2, exp3], keep_ratio=0.5, scaling=1.0)
# 坐标 0 上 col_sum = 0.8 + 0.6 - 0.5 = +0.9 > 0，主符号为 +1，仅对同号的 +0.8 与 +0.6 求平均得 +0.7（朴素平均会被拉低到 +0.3）
# 坐标 1 上微小噪声全部被修剪，保持基座值 2.0；坐标 2 上保留专家 3 的 +0.9 得 -0.1
report(
    "ties_model_merging",
    abs(merged_ties[0] - 1.7) < 1e-12 and abs(merged_ties[1] - 2.0) < 1e-12 and abs(merged_ties[2] - (-0.1)) < 1e-12,
    f"merged={[round(v, 3) for v in merged_ties]}",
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
