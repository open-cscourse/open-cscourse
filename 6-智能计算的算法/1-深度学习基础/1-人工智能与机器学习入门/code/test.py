"""验证 6.1.1 人工智能与机器学习入门配套代码与正文一致性：python3 test.py"""
import copy
import glob
import math
import os
import random
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import ml_intro as ml

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 多项式特征（区间 [-1, 1] 随机采样）下欠拟合（M=1）、无正则过拟合（M=9）与 L2 岭回归对比
rng1 = random.Random(42)
x_train_poly = sorted(rng1.uniform(-0.95, 0.95) for _ in range(10))
y_train_poly = [math.sin(math.pi * x) + rng1.gauss(0.0, 0.22) for x in x_train_poly]
x_test_poly = [-1.0 + 2.0 * (i + 0.5) / 60.0 for i in range(60)]
y_test_poly = [math.sin(math.pi * x) for x in x_test_poly]

w_m1 = ml.fit_polynomial_ridge(x_train_poly, y_train_poly, degree=1, lam=0.0)
w_m9_plain = ml.fit_polynomial_ridge(x_train_poly, y_train_poly, degree=9, lam=0.0)
w_m9_ridge = ml.fit_polynomial_ridge(x_train_poly, y_train_poly, degree=9, lam=1e-2)

tr_err_m1 = ml.mse_loss(y_train_poly, ml.predict_linear(ml.poly_features(x_train_poly, 1), w_m1))
te_err_m1 = ml.mse_loss(y_test_poly, ml.predict_linear(ml.poly_features(x_test_poly, 1), w_m1))
tr_err_m9 = ml.mse_loss(y_train_poly, ml.predict_linear(ml.poly_features(x_train_poly, 9), w_m9_plain))
te_err_m9 = ml.mse_loss(y_test_poly, ml.predict_linear(ml.poly_features(x_test_poly, 9), w_m9_plain))
te_err_ridge = ml.mse_loss(y_test_poly, ml.predict_linear(ml.poly_features(x_test_poly, 9), w_m9_ridge))

norm_plain = math.sqrt(sum(w * w for w in w_m9_plain[1:]))
norm_ridge = math.sqrt(sum(w * w for w in w_m9_ridge[1:]))
report(
    "poly_underfit_overfit_ridge",
    tr_err_m1 > 0.15
    and tr_err_m9 < 1e-10
    and te_err_m9 > te_err_m1
    and te_err_ridge < 0.08
    and norm_ridge * 20.0 < norm_plain,
    f"te_m1={te_err_m1:.3f} te_m9={te_err_m9:.3f} te_ridge={te_err_ridge:.3f} "
    f"norm_plain={norm_plain:.1f} norm_ridge={norm_ridge:.2f}",
)

# 2. 数值稳定 Softmax 与多分类交叉熵解析梯度 vs 中心有限差分梯度核验
probs_huge = ml.softmax_probs([1000.0, 1001.0, 999.0])
probs_base = ml.softmax_probs([0.0, 1.0, -1.0])
shift_err = max(abs(a - b) for a, b in zip(probs_huge, probs_base))

xb_chk = [[0.7, -1.2, 0.4], [-0.5, 0.9, 1.1], [1.3, 0.2, -0.8], [-0.2, -0.6, 0.5]]
yb_chk = [0, 2, 1, 2]
w_chk = [[0.3, -0.2, 0.1], [-0.4, 0.5, -0.1], [0.2, 0.1, -0.3]]
b_chk = [0.1, -0.15, 0.05]
lam_chk = 0.05
_, gw_ana, gb_ana = ml.softmax_ce_loss_and_grad(xb_chk, yb_chk, w_chk, b_chk, lam=lam_chk)

eps = 1e-6
max_grad_err = 0.0
for j in range(3):
    for c in range(3):
        wp, wm = copy.deepcopy(w_chk), copy.deepcopy(w_chk)
        wp[j][c] += eps
        wm[j][c] -= eps
        lp, _, _ = ml.softmax_ce_loss_and_grad(xb_chk, yb_chk, wp, b_chk, lam=lam_chk)
        lm, _, _ = ml.softmax_ce_loss_and_grad(xb_chk, yb_chk, wm, b_chk, lam=lam_chk)
        fd = (lp - lm) / (2.0 * eps)
        max_grad_err = max(max_grad_err, abs(gw_ana[j][c] - fd))
for c in range(3):
    bp, bm = list(b_chk), list(b_chk)
    bp[c] += eps
    bm[c] -= eps
    lp, _, _ = ml.softmax_ce_loss_and_grad(xb_chk, yb_chk, w_chk, bp, lam=lam_chk)
    lm, _, _ = ml.softmax_ce_loss_and_grad(xb_chk, yb_chk, w_chk, bm, lam=lam_chk)
    fd = (lp - lm) / (2.0 * eps)
    max_grad_err = max(max_grad_err, abs(gb_ana[c] - fd))

report(
    "softmax_stability_and_grad_check",
    shift_err < 1e-12 and max_grad_err < 1e-8,
    f"shift_err={shift_err:.2e} max_grad_err={max_grad_err:.2e}",
)

# 3. 小批量随机梯度下降训练三分类线性分类器收敛性与留出测试集准确率
rng3 = random.Random(7)
centers = [(-2.0, -1.5), (2.2, -1.2), (0.0, 2.3)]
x_tr_cls, y_tr_cls, x_te_cls, y_te_cls = [], [], [], []
for cls_id, (cx, cy) in enumerate(centers):
    for _ in range(40):
        x_tr_cls.append([cx + rng3.gauss(0.0, 0.55), cy + rng3.gauss(0.0, 0.55)])
        y_tr_cls.append(cls_id)
    for _ in range(20):
        x_te_cls.append([cx + rng3.gauss(0.0, 0.55), cy + rng3.gauss(0.0, 0.55)])
        y_te_cls.append(cls_id)

w_cls, b_cls, hist_cls = ml.train_minibatch_sgd(
    x_tr_cls, y_tr_cls, num_classes=3, lr=0.2, batch_size=16, epochs=50, lam=1e-4, seed=42
)
acc_te = ml.evaluate_classifier(x_te_cls, y_te_cls, w_cls, b_cls)
report(
    "minibatch_sgd_multiclass",
    hist_cls[-1] < hist_cls[0] * 0.15 and acc_te >= 0.95,
    f"loss_start={hist_cls[0]:.3f} loss_end={hist_cls[-1]:.3f} test_acc={acc_te:.3f}",
)

# 4. 学习率步长收敛阈值验证（0 < lr < 2/lam_max 收敛，lr > 2/lam_max 超调发散）
lam_max = 4.0  # 收敛临界学习率 2 / lam_max = 0.5
traj_small = ml.quadratic_gd_trajectory(lam_max, lr=0.05, steps=15, theta0=1.0)
traj_opt = ml.quadratic_gd_trajectory(lam_max, lr=0.25, steps=15, theta0=1.0)
traj_div = ml.quadratic_gd_trajectory(lam_max, lr=0.55, steps=15, theta0=1.0)
report(
    "learning_rate_threshold",
    abs(traj_opt[-1]) < 1e-12 and 0.0 < abs(traj_small[-1]) < 0.5 and abs(traj_div[-1]) > 3.0,
    f"opt_end={traj_opt[-1]:.2e} small_end={traj_small[-1]:.3f} div_end={traj_div[-1]:.2f}",
)

# 5. K 折交叉验证在候选正则化系数中自动剔除无正则过拟合与过强正则欠拟合配置
rng5 = random.Random(99)
x_cv = [-1.0 + 2.0 * i / 19.0 for i in range(20)]
rng5.shuffle(x_cv)
y_cv = [math.sin(math.pi * x) + rng5.gauss(0.0, 0.22) for x in x_cv]
best_lam, best_cv_mse = ml.kfold_select_lambda(
    x_cv, y_cv, degree=11, lambdas=[0.0, 1e-3, 1e-2, 1.0], k=5
)
_, zero_cv_mse = ml.kfold_select_lambda(x_cv, y_cv, degree=11, lambdas=[0.0], k=5)
report(
    "kfold_cross_validation",
    best_lam in (1e-3, 1e-2) and best_cv_mse < zero_cv_mse * 0.2,
    f"best_lam={best_lam} cv_mse={best_cv_mse:.4f} unreg_cv_mse={zero_cv_mse:.2f}",
)

# 6. 异或数据集上纯线性分类器 75% 准确率硬上限与二次特征映射 100% 可分性对比
xor_pairs = [(0.0, 0.0), (0.0, 1.0), (1.0, 0.0), (1.0, 1.0)]
xor_labels = [0, 1, 1, 0]
x_xor_lin = ml.xor_feature_map(xor_pairs, add_interaction=False)
x_xor_quad = ml.xor_feature_map(xor_pairs, add_interaction=True)

max_lin_acc = 0.0
for w1 in (-2.0, -1.0, 0.0, 1.0, 2.0):
    for w2 in (-2.0, -1.0, 0.0, 1.0, 2.0):
        for b0 in (-2.5, -1.5, -0.5, 0.5, 1.5, 2.5):
            hits = sum(
                (1 if (w1 * x1 + w2 * x2 + b0 >= 0.0) else 0) == y
                for (x1, x2), y in zip(xor_pairs, xor_labels)
            )
            max_lin_acc = max(max_lin_acc, hits / 4.0)
w_lin, b_lin, _ = ml.train_minibatch_sgd(
    x_xor_lin, xor_labels, num_classes=2, lr=0.5, batch_size=1, epochs=200, lam=0.0, seed=1
)
sgd_lin_acc = ml.evaluate_classifier(x_xor_lin, xor_labels, w_lin, b_lin)

w_quad, b_quad, hist_quad = ml.train_minibatch_sgd(
    x_xor_quad, xor_labels, num_classes=2, lr=1.0, batch_size=2, epochs=400, lam=0.0, seed=1
)
acc_xor_quad = ml.evaluate_classifier(x_xor_quad, xor_labels, w_quad, b_quad)
report(
    "xor_linear_limit_vs_feature_map",
    max_lin_acc == 0.75 and sgd_lin_acc <= 0.75 and acc_xor_quad == 1.0 and hist_quad[-1] < 0.02,
    f"grid_max_linear={max_lin_acc:.2f} sgd_linear={sgd_lin_acc:.2f} acc_feature_map={acc_xor_quad:.2f}",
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
