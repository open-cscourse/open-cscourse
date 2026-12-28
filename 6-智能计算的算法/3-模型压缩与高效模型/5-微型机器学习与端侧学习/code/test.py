"""验证 6.3.5 微型机器学习与端侧学习配套代码与正文一致性。"""
import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import tinyml_ondevice as tm

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


def make_kernel(c_out, c_in, seed):
    return [
        [
            [
                [((seed + co * 13 + ci * 7 + kr * 3 + kc) % 11 - 5) * 0.08 for kc in range(3)]
                for kr in range(3)
            ]
            for ci in range(c_in)
        ]
        for co in range(c_out)
    ]


# 1. 传统逐层全图推理对比按空间小块分片局部推理（输出严格等价且峰值 SRAM 削减 4 倍以上）
H_IN, W_IN, C0 = 22, 22, 2
x_img = [
    [[((r * 17 + c * 11 + ch * 5) % 19 - 8) * 0.12 for ch in range(C0)] for c in range(W_IN)]
    for r in range(H_IN)
]
kernels = [
    make_kernel(16, 2, 1),   # 22x22x2  -> 20x20x16（浅层高分辨率通道扩张）
    make_kernel(16, 16, 2),  # 20x20x16 -> 18x18x16（逐层全图峰值在此层高达 11584 元素）
    make_kernel(4, 16, 3),   # 18x18x16 -> 16x16x4 （阶段末端回落至紧凑通道）
]
out_full, peak_full = tm.layerwise_stage_infer(x_img, kernels)
out_patch, peak_patch = tm.patch_based_stage_infer(x_img, kernels, patch_hw=4)
max_diff = max(
    abs(out_full[r][c][ch] - out_patch[r][c][ch])
    for r in range(16)
    for c in range(16)
    for ch in range(4)
)
shrink_ratio = peak_full / peak_patch
report(
    "patch_based_inference",
    max_diff < 1e-12 and peak_full == 11584 and peak_patch == 2624 and shrink_ratio > 4.4,
    f"max_err={max_diff:.2e} full_sram={peak_full} patch_sram={peak_patch} ratio={shrink_ratio:.2f}x",
)

# 2. 五类端侧微调策略的片上 SRAM 激活缓存与可训参数账本对比
mcu_backbone = [
    {"in_c": 16, "out_c": 48, "h": 64, "w": 64, "k": 3},  # 浅层高分辨率块
    {"in_c": 48, "out_c": 96, "h": 32, "w": 32, "k": 3},
    {"in_c": 96, "out_c": 128, "h": 16, "w": 16, "k": 3},
    {"in_c": 128, "out_c": 160, "h": 8, "w": 8, "k": 1},  # 高语义敏感点卷积层
    {"in_c": 160, "out_c": 10, "h": 1, "w": 1, "k": 1},   # 末端池化分类头
]
led_full = tm.training_sram_ledger(mcu_backbone, "full")
led_lora = tm.training_sram_ledger(mcu_backbone, "lora", lora_rank=4)
led_head = tm.training_sram_ledger(mcu_backbone, "head_only")
led_bias = tm.training_sram_ledger(mcu_backbone, "bias_only", bias_start=0)
led_sparse = tm.training_sram_ledger(
    mcu_backbone, "sparse", bias_start=2, sparse_plan={2: 0.25, 3: 0.5}
)
SRAM_256K = 256 * 1024
report(
    "training_sram_ledger",
    (
        led_full["total_train_sram_bytes"] > SRAM_256K
        and led_lora["trainable_sram_bytes"] < led_full["trainable_sram_bytes"] * 0.2
        and led_lora["saved_act_bytes"] == led_full["saved_act_bytes"]
        and led_bias["saved_act_bytes"] > led_head["saved_act_bytes"] * 100
        and led_sparse["total_train_sram_bytes"] < 64 * 1024
    ),
    f"full={led_full['total_train_sram_bytes']}B lora_act={led_lora['saved_act_bytes']}B "
    f"bias_act={led_bias['saved_act_bytes']}B sparse={led_sparse['total_train_sram_bytes']}B",
)

# 3. 内存硬预算下的稀疏层与稀疏通道分组动态规划寻优
cands = [
    (1, 0.25, 1.1, 28000),
    (1, 0.50, 1.6, 56000),
    (2, 0.25, 2.4, 15000),
    (2, 0.50, 3.5, 30000),
    (3, 0.50, 4.2, 14000),
    (3, 1.00, 5.1, 28000),
]
best = tm.select_sparse_update_plan(cands, sram_budget=60000)
report(
    "sparse_knapsack_plan",
    best["cost_bytes"] <= 60000 and abs(best["gain"] - 8.6) < 1e-6 and best["plan"] == {2: 0.5, 3: 1.0},
    f"gain=+{best['gain']}% cost={best['cost_bytes']}B plan={best['plan']}",
)

# 4. 量化感知梯度缩放（QAS）修正全整数训练的权重与偏置有效步长失配
s_w, s_x = 0.02, 0.05
s_b = s_w * s_x
q_w0, q_b0 = [50, -40], [100, -80]
real_gw, real_gb = [0.8, -1.2], [0.5, -0.6]
# 整数域直接求导得到的梯度分别是 s_w * g_w 与 (s_w * s_x) * g_b
grad_qw = [s_w * g for g in real_gw]
grad_qb = [s_b * g for g in real_gb]
lr = 0.1
ref_w = [q * s_w - lr * g for q, g in zip(q_w0, real_gw)]
ref_b = [q * s_b - lr * g for q, g in zip(q_b0, real_gb)]
_, _, naive_w, naive_b = tm.qas_quantized_sgd_step(q_w0, s_w, q_b0, s_x, grad_qw, grad_qb, lr, use_qas=False)
_, _, qas_w, qas_b = tm.qas_quantized_sgd_step(q_w0, s_w, q_b0, s_x, grad_qw, grad_qb, lr, use_qas=True)
err_qas_w = max(abs(u - v) for u, v in zip(qas_w, ref_w))
err_qas_b = max(abs(u - v) for u, v in zip(qas_b, ref_b))
err_naive_w = max(abs(u - v) for u, v in zip(naive_w, ref_w))
report(
    "qas_gradient_alignment",
    err_qas_w <= 0.5 * s_w + 1e-12 and err_qas_b <= 0.5 * s_b + 1e-12 and err_naive_w > 0.1,
    f"qas_w_err={err_qas_w:.4f} qas_b_err={err_qas_b:.5f} naive_w_err={err_naive_w:.4f}",
)

# 5. 端侧两任务顺序流式学习中的灾难性遗忘与弹性权重固化（EWC）抑制核验
# 任务 A 由前两维特征决定类别；任务 B 由后两维决定类别，但在前两维带有反向干扰漂移
task_a = [
    ([2.0, 1.5, 0.1, -0.1], 1.0),
    ([1.8, 2.2, -0.2, 0.1], 1.0),
    ([-2.0, -1.6, 0.2, -0.1], 0.0),
    ([-1.7, -2.1, -0.1, 0.2], 0.0),
]
task_b = [
    ([-2.4, -2.1, 1.3, 1.2], 1.0),
    ([-2.2, -2.3, 1.2, 1.4], 1.0),
    ([2.3, 2.2, -1.3, -1.1], 0.0),
    ([2.5, 2.0, -1.1, -1.4], 0.0),
]


def eval_acc(w, data):
    correct = sum(
        1 for x, y in data if (tm.sigmoid(sum(wi * xi for wi, xi in zip(w, x))) >= 0.5) == (y >= 0.5)
    )
    return correct / len(data)


w_a = tm.train_continual_ewc([0.0, 0.0, 0.0, 0.0], task_a, lr=0.25, steps=40)
fisher_a = tm.estimate_diagonal_fisher(w_a, task_a)
w_naive_b = tm.train_continual_ewc(w_a, task_b, lr=0.35, steps=120, ewc_lambda=0.0)
w_ewc_b = tm.train_continual_ewc(
    w_a, task_b, lr=0.35, steps=120, fisher=fisher_a, w_anchor=w_a, ewc_lambda=40.0
)
acc_a_init = eval_acc(w_a, task_a)
acc_a_naive, acc_b_naive = eval_acc(w_naive_b, task_a), eval_acc(w_naive_b, task_b)
acc_a_ewc, acc_b_ewc = eval_acc(w_ewc_b, task_a), eval_acc(w_ewc_b, task_b)
report(
    "continual_learning_ewc",
    acc_a_init == 1.0 and acc_a_naive <= 0.25 and acc_a_ewc == 1.0 and acc_b_ewc == 1.0,
    f"naive(A={acc_a_naive:.2f},B={acc_b_naive:.2f}) ewc(A={acc_a_ewc:.2f},B={acc_b_ewc:.2f})",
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
