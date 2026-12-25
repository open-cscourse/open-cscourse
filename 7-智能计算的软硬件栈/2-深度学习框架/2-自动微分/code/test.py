"""验证 7.2.2 自动微分配套代码与正文代码段一致性：python3 test.py"""
import glob
import math
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import autodiff as ad


def near(a, b, tol=1e-9):
    return abs(a - b) <= tol


ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 前向模式与反向模式在经典函数 y = ln(x1) + x1*x2 - sin(x2) 上于 (2, 5) 处的一致性
y_exact = math.log(2.0) + 10.0 - math.sin(5.0)
dx1_exact = 0.5 + 5.0
dx2_exact = 2.0 - math.cos(5.0)

y_f1, dx1_f = ad.f_forward_demo(2.0, 5.0, 1.0, 0.0)
y_f2, dx2_f = ad.f_forward_demo(2.0, 5.0, 0.0, 1.0)
y_r, dx1_r, dx2_r = ad.f_reverse_demo(2.0, 5.0)

report(
    "forward_mode",
    near(y_f1, y_exact) and near(dx1_f, dx1_exact) and near(dx2_f, dx2_exact),
    f"y={y_f1:.6f} dx1={dx1_f:.6f} dx2={dx2_f:.6f}",
)
report(
    "reverse_mode",
    near(y_r, y_exact) and near(dx1_r, dx1_exact) and near(dx2_r, dx2_exact),
    f"y={y_r:.6f} dx1={dx1_r:.6f} dx2={dx2_r:.6f}",
)

# 2. 数值微分中心差商对比
def f_plain(x1, x2):
    return math.log(x1) + x1 * x2 - math.sin(x2)


h = 1e-6
dx1_num = (f_plain(2.0 + h, 5.0) - f_plain(2.0 - h, 5.0)) / (2 * h)
dx2_num = (f_plain(2.0, 5.0 + h) - f_plain(2.0, 5.0 - h)) / (2 * h)
report(
    "numerical_diff",
    abs(dx1_num - dx1_exact) < 1e-8 and abs(dx2_num - dx2_exact) < 1e-8,
    f"err1={abs(dx1_num - dx1_exact):.2e} err2={abs(dx2_num - dx2_exact):.2e}",
)

# 3. 矩阵乘法 VJP 与广播偏置 VJP 数值梯度核验
A = [[1.0, -2.0, 3.0], [0.5, 4.0, -1.0]]
B = [[2.0, 1.0], [-1.0, 3.0], [0.5, -2.0]]
bias = [0.2, -0.5]
G = [[1.0, -0.5], [2.0, 1.5]]  # 上游梯度 dL/dY

ga, gb = ad.matmul_vjp(A, B, G)
gbias = ad.broadcast_bias_vjp(G)

eps = 1e-6
def loss_fn(Am, Bm, bm):
    Y = ad.add_bias_broadcast(ad.matmul(Am, Bm), bm)
    return sum(Y[i][j] * G[i][j] for i in range(len(Y)) for j in range(len(Y[0])))


max_err = 0.0
for i in range(len(A)):
    for j in range(len(A[0])):
        A[i][j] += eps
        lp = loss_fn(A, B, bias)
        A[i][j] -= 2 * eps
        lm = loss_fn(A, B, bias)
        A[i][j] += eps
        max_err = max(max_err, abs((lp - lm) / (2 * eps) - ga[i][j]))
for i in range(len(B)):
    for j in range(len(B[0])):
        B[i][j] += eps
        lp = loss_fn(A, B, bias)
        B[i][j] -= 2 * eps
        lm = loss_fn(A, B, bias)
        B[i][j] += eps
        max_err = max(max_err, abs((lp - lm) / (2 * eps) - gb[i][j]))
for j in range(len(bias)):
    bias[j] += eps
    lp = loss_fn(A, B, bias)
    bias[j] -= 2 * eps
    lm = loss_fn(A, B, bias)
    bias[j] += eps
    max_err = max(max_err, abs((lp - lm) / (2 * eps) - gbias[j]))

report("tensor_vjp", max_err < 1e-7, f"max_err={max_err:.2e}")

# 4. 大数值输入下的稳定 Softmax 交叉熵（朴素 exp(1000) 会直接溢出）
naive_overflow = False
try:
    math.exp(1000.0)
except OverflowError:
    naive_overflow = True

loss_sm, grad_sm = ad.stable_softmax_cross_entropy([1000.0, 1001.0, 999.0], 1)
loss_ref, grad_ref = ad.stable_softmax_cross_entropy([0.0, 1.0, -1.0], 1)
report(
    "stable_softmax_ce",
    naive_overflow and near(loss_sm, loss_ref) and all(near(u, v) for u, v in zip(grad_sm, grad_ref)),
    f"loss={loss_sm:.6f} grad={[round(v, 4) for v in grad_sm]}",
)

# 5. 高阶导数：f(x) = x^3 在 x=2 处一阶导 12，二阶导 12
x = ad.DiffNode(2.0)
y = x * x * x
dy_dx = ad.grad_graph(y, x)
d2y_dx2 = ad.grad_graph(dy_dx, x)
report(
    "higher_order_grad",
    near(dy_dx.val, 12.0) and near(d2y_dx2.val, 12.0),
    f"dy_dx={dy_dx.val:.1f} d2y_dx2={d2y_dx2.val:.1f}",
)

# 6. 激活重计算：64 层网络取段长 8 时，峰值激活从 64 降至 16，额外前向重算 56 层
peak, fwd = ad.checkpoint_cost(64, 8)
report("checkpoint_cost", peak == 16 and fwd == 120, f"peak={peak} fwd_layers={fwd}")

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
