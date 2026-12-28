"""6.1.1 人工智能与机器学习入门配套教学模型实现（纯 Python 标准库）。"""
import math
import random


def predict_linear(feat_mat, weights):
    """计算特征矩阵与权重向量的线性预测值。"""
    return [sum(f * w for f, w in zip(row, weights)) for row in feat_mat]


def mse_loss(y_true, y_pred):
    """计算预测序列与真实标签之间的均方误差。"""
    n = len(y_true)
    return sum((yp - yt) ** 2 for yt, yp in zip(y_true, y_pred)) / n


def solve_linear_system(a_mat, b_vec):
    """使用列主元高斯消元法求解线性方程组 A w = b。"""
    d = len(b_vec)
    aug = [list(a_mat[i]) + [b_vec[i]] for i in range(d)]
    for col in range(d):
        pivot = max(range(col, d), key=lambda r: abs(aug[r][col]))
        aug[col], aug[pivot] = aug[pivot], aug[col]
        piv_val = aug[col][col]
        for j in range(col, d + 1):
            aug[col][j] /= piv_val
        for r in range(d):
            if r != col and aug[r][col] != 0.0:
                factor = aug[r][col]
                for j in range(col, d + 1):
                    aug[r][j] -= factor * aug[col][j]
    return [aug[i][d] for i in range(d)]


def poly_features(x_vals, degree):
    """将一维标量序列映射为 0 至 degree 阶多项式特征矩阵。"""
    return [[x ** p for p in range(degree + 1)] for x in x_vals]


def fit_polynomial_ridge(x_vals, y_vals, degree, lam=0.0):
    """构造多项式特征并求解带 L2 正则化的岭回归正规方程（常数项不施加惩罚）。"""
    phi = poly_features(x_vals, degree)
    n, d = len(phi), degree + 1
    xtx = [[sum(phi[i][r] * phi[i][c] for i in range(n)) for c in range(d)] for r in range(d)]
    for j in range(1, d):
        xtx[j][j] += n * lam
    xty = [sum(phi[i][r] * y_vals[i] for i in range(n)) for r in range(d)]
    return solve_linear_system(xtx, xty)


def kfold_select_lambda(x_vals, y_vals, degree, lambdas, k=5):
    """通过 K 折交叉验证在候选正则化系数中选出平均验证误差最小的超参数。"""
    n = len(x_vals)
    fold_size = n // k
    best_lam, best_val_mse = lambdas[0], float("inf")
    for lam in lambdas:
        val_err_sum = 0.0
        for fold in range(k):
            v0, v1 = fold * fold_size, (fold + 1) * fold_size
            x_tr, y_tr = x_vals[:v0] + x_vals[v1:], y_vals[:v0] + y_vals[v1:]
            x_va, y_va = x_vals[v0:v1], y_vals[v0:v1]
            w = fit_polynomial_ridge(x_tr, y_tr, degree, lam=lam)
            val_err_sum += mse_loss(y_va, predict_linear(poly_features(x_va, degree), w))
        if val_err_sum / k < best_val_mse:
            best_lam, best_val_mse = lam, val_err_sum / k
    return best_lam, best_val_mse


def softmax_probs(logits):
    """采用减去最大值平移的数值稳定方式将单样本得分向量映射为类别概率分布。"""
    m = max(logits)
    exps = [math.exp(z - m) for z in logits]
    denom = sum(exps)
    return [e / denom for e in exps]


def softmax_ce_loss_and_grad(x_batch, y_batch, w_mat, b_vec, lam=0.0):
    """计算小批量多分类 Softmax 交叉熵损失与关于权重和偏置的解析梯度。"""
    bsz, dim, num_cls = len(x_batch), len(w_mat), len(b_vec)
    loss_sum, grad_b = 0.0, [0.0] * num_cls
    grad_w = [[lam * w_mat[j][c] for c in range(num_cls)] for j in range(dim)]
    for x, y in zip(x_batch, y_batch):
        logits = [sum(x[j] * w_mat[j][c] for j in range(dim)) + b_vec[c] for c in range(num_cls)]
        probs = softmax_probs(logits)
        loss_sum -= math.log(max(probs[y], 1e-15))
        for c in range(num_cls):
            diff = (probs[c] - (1.0 if c == y else 0.0)) / bsz
            grad_b[c] += diff
            for j in range(dim):
                grad_w[j][c] += diff * x[j]
    reg = 0.5 * lam * sum(w_mat[j][c] ** 2 for j in range(dim) for c in range(num_cls))
    return loss_sum / bsz + reg, grad_w, grad_b


def train_minibatch_sgd(x_train, y_train, num_classes, lr=0.2, batch_size=16,
                        epochs=60, lam=1e-4, seed=42):
    """使用小批量随机梯度下降训练多分类线性分类器并返回参数与各轮损失轨迹。"""
    rng, n, dim = random.Random(seed), len(x_train), len(x_train[0])
    w_mat = [[rng.uniform(-0.05, 0.05) for _ in range(num_classes)] for _ in range(dim)]
    b_vec, indices, history = [0.0] * num_classes, list(range(n)), []
    for _ in range(epochs):
        rng.shuffle(indices)
        for s in range(0, n, batch_size):
            xb = [x_train[i] for i in indices[s : s + batch_size]]
            yb = [y_train[i] for i in indices[s : s + batch_size]]
            _, gw, gb = softmax_ce_loss_and_grad(xb, yb, w_mat, b_vec, lam=lam)
            b_vec = [b_vec[c] - lr * gb[c] for c in range(num_classes)]
            w_mat = [[w_mat[j][c] - lr * gw[j][c] for c in range(num_classes)] for j in range(dim)]
        history.append(softmax_ce_loss_and_grad(x_train, y_train, w_mat, b_vec, lam=lam)[0])
    return w_mat, b_vec, history


def quadratic_gd_trajectory(lam_max, lr, steps=12, theta0=1.0):
    """模拟一维二次目标 0.5 * lam_max * theta^2 在学习率 lr 下的梯度下降参数轨迹。"""
    traj, theta = [theta0], theta0
    for _ in range(steps):
        theta = theta - lr * (lam_max * theta)
        traj.append(theta)
    return traj


def evaluate_classifier(x_data, y_data, w_mat, b_vec):
    """评估多分类线性模型在给定数据集上的分类准确率。"""
    dim, num_cls = len(w_mat), len(b_vec)
    correct = 0
    for x, y in zip(x_data, y_data):
        logits = [sum(x[j] * w_mat[j][c] for j in range(dim)) + b_vec[c] for c in range(num_cls)]
        if max(range(num_cls), key=lambda c: logits[c]) == y:
            correct += 1
    return correct / len(y_data)


def xor_feature_map(x_pairs, add_interaction=False):
    """保留原始二维特征或附加二次交叉项 x1 * x2 以检验异或数据集的线性可分性。"""
    if not add_interaction:
        return [[x1, x2] for x1, x2 in x_pairs]
    return [[x1, x2, x1 * x2] for x1, x2 in x_pairs]
