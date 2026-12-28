"""验证 6.1.2 神经网络与训练配套代码与正文及幻灯片一致性。"""
import copy
import glob
import math
import os
import random
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import mlp_training as mt

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 解析反向传播梯度与中心差商有限差分（eps=1e-6）逐项核验，最大绝对误差 < 1e-7
x_sample = [0.7, -1.2, 0.4]
y_sample = 1.0
W1_init = [[0.35, -0.25, 0.60], [-0.40, 0.55, -0.15], [0.20, 0.30, -0.50]]
b1_init = [0.10, -0.05, 0.20]
W2_init = [0.45, -0.65, 0.30]
b2_init = -0.12
_, _, grads = mt.two_layer_mlp_forward_backward(x_sample, y_sample, W1_init, b1_init, W2_init, b2_init)

eps = 1e-6
max_grad_err = 0.0
for j in range(len(W1_init)):
    for i in range(len(x_sample)):
        Wp = copy.deepcopy(W1_init)
        Wm = copy.deepcopy(W1_init)
        Wp[j][i] += eps
        Wm[j][i] -= eps
        lp = mt.two_layer_mlp_forward_backward(x_sample, y_sample, Wp, b1_init, W2_init, b2_init)[0]
        lm = mt.two_layer_mlp_forward_backward(x_sample, y_sample, Wm, b1_init, W2_init, b2_init)[0]
        num_g = (lp - lm) / (2.0 * eps)
        max_grad_err = max(max_grad_err, abs(num_g - grads["dW1"][j][i]))

for j in range(len(W2_init)):
    Wp2 = list(W2_init)
    Wm2 = list(W2_init)
    Wp2[j] += eps
    Wm2[j] -= eps
    lp = mt.two_layer_mlp_forward_backward(x_sample, y_sample, W1_init, b1_init, Wp2, b2_init)[0]
    lm = mt.two_layer_mlp_forward_backward(x_sample, y_sample, W1_init, b1_init, Wm2, b2_init)[0]
    num_g = (lp - lm) / (2.0 * eps)
    max_grad_err = max(max_grad_err, abs(num_g - grads["dW2"][j]))

report("backprop_finite_diff", max_grad_err < 1e-7, f"max_err={max_grad_err:.2e}")

# 2. 两层 ReLU 多层感知机 100% 拟合非线性可分的异或（XOR）数据集
preds, _ = mt.train_xor_mlp(steps=1200, lr=0.25, seed=7)
targets = [0, 1, 1, 0]
xor_acc = sum(int((p >= 0.5) == bool(t)) for p, t in zip(preds, targets)) / 4.0
xor_margin = min(preds[1] - preds[0], preds[2] - preds[3])
report("xor_nonlinear_fit", xor_acc == 1.0 and xor_margin > 0.9, f"acc={xor_acc:.2f} preds={[round(p, 3) for p in preds]}")

# 3. 10 层深度 ReLU 网络下，过小/过大初始化与 Kaiming 初始化（std=sqrt(2/width)）的激活方差对比
width = 64
vars_small = mt.simulate_deep_relu_variance(10, width, weight_std=0.05, num_samples=48, seed=11)
vars_large = mt.simulate_deep_relu_variance(10, width, weight_std=math.sqrt(4.0 / width), num_samples=48, seed=11)
vars_kaiming = mt.simulate_deep_relu_variance(10, width, weight_std=math.sqrt(2.0 / width), num_samples=48, seed=11)
report(
    "kaiming_variance_conservation",
    vars_small[-1] < 1e-8 and vars_large[-1] > 200.0 and (0.4 < vars_kaiming[-1] < 2.5),
    f"L10_small={vars_small[-1]:.2e} L10_kaiming={vars_kaiming[-1]:.3f} L10_large={vars_large[-1]:.1f}",
)

# 4. 批归一化（BatchNorm）训练/推理双态统计与层归一化（LayerNorm / RMSNorm）单样本尺度不变性
batch = [[1.0, 10.0, -5.0], [3.0, 20.0, 5.0], [5.0, 30.0, 15.0], [7.0, 40.0, 25.0]]
gamma = [1.0, 1.0, 1.0]
beta = [0.0, 0.0, 0.0]
rm = [0.0, 0.0, 0.0]
rv = [1.0, 1.0, 1.0]
for _ in range(60):
    bn_train = mt.batch_norm_1d(batch, gamma, beta, rm, rv, training=True, momentum=0.2)
col0_mean = sum(bn_train[b][0] for b in range(4)) / 4.0
col0_var = sum((bn_train[b][0] - col0_mean) ** 2 for b in range(4)) / 4.0
bn_eval = mt.batch_norm_1d(batch, gamma, beta, rm, rv, training=False)
eval_diff = max(abs(bn_train[b][c] - bn_eval[b][c]) for b in range(4) for c in range(3))

vec = [2.0, -4.0, 6.0, -8.0]
ln_a = mt.layer_and_rms_norm(vec, [1.0] * 4, [0.0] * 4, use_rms=False, eps=0.0)
ln_b = mt.layer_and_rms_norm([v * 5.0 for v in vec], [1.0] * 4, [0.0] * 4, use_rms=False, eps=0.0)
rms_a = mt.layer_and_rms_norm(vec, [1.0] * 4, use_rms=True, eps=0.0)
rms_b = mt.layer_and_rms_norm([v * 5.0 for v in vec], [1.0] * 4, use_rms=True, eps=0.0)
scale_err = max(max(abs(u - v) for u, v in zip(ln_a, ln_b)), max(abs(u - v) for u, v in zip(rms_a, rms_b)))
report(
    "norm_train_eval_and_invariance",
    abs(col0_mean) < 1e-12 and abs(col0_var - 1.0) < 1e-4 and eval_diff < 1e-3 and scale_err < 1e-12,
    f"bn_eval_diff={eval_diff:.2e} ln_rms_scale_err={scale_err:.2e}",
)

# 5. 倒数缩放随机失活（Inverted Dropout）训练态蒙特卡洛期望与推理态输出一致性，以及 GELU / SwiGLU 核验
rng = random.Random(2026)
x_drop = [1.5, -2.4, 3.2, 0.8]
trials = 40000
acc_drop = [0.0] * len(x_drop)
for _ in range(trials):
    d = mt.inverted_dropout(x_drop, p=0.4, training=True, rng=rng)
    for k in range(len(x_drop)):
        acc_drop[k] += d[k] / trials
eval_drop = mt.inverted_dropout(x_drop, p=0.4, training=False)
drop_exp_err = max(abs(u - v) for u, v in zip(acc_drop, eval_drop))
gelu_ok = abs(mt.gelu(0.0)) < 1e-12 and mt.gelu(-0.5) < 0.0 and mt.gelu(2.0) > 1.9
swiglu_out = mt.swiglu_vec([1.0, 2.0], [[0.5], [1.0]], [[1.0], [0.5]])
expected_swiglu = (1.0 * 0.5 + 2.0 * 1.0) * (2.0 * mt.sigmoid(2.0))
report(
    "inverted_dropout_and_gates",
    drop_exp_err < 0.03 and gelu_ok and abs(swiglu_out[0] - expected_swiglu) < 1e-12,
    f"dropout_exp_err={drop_exp_err:.4f} swiglu={swiglu_out[0]:.4f}",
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
