# 人工智能与机器学习入门

## 本节逻辑脉络与核心问题

<!-- 大纲 机器学习范式与经验风险 -->

![](fig/roadmap.svg){width=74%}

高维感知任务难以由人工穷举显式分支规则。本节依次建立机器学习任务框架与经验风险最小化准则，推导线性分类回归模型与小批量随机梯度下降，并剖析偏差方差分解、正则化与线性超平面局限。

## 从符号规则编程到经验风险最小化

![](fig/paradigm_erm.svg){width=75%}

传统编程依赖人工编写确定性规则；监督学习选定参数化假设空间 $\mathcal{H} = \{f_\theta\}$ 与损失函数 $\ell$，在独立同分布训练集上最小化平均经验风险 $\hat{R}(\theta) = \frac{1}{N}\sum_{i=1}^N \ell(f_\theta(x^{(i)}), y^{(i)})$ 以逼近未知期望风险。

## 多分类 Softmax 交叉熵损失与解析梯度

<!-- 大纲 线性模型与随机梯度下降 -->

```python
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
```

最大化多分类条件对数似然等价于最小化经验交叉熵损失，损失关于原始得分 $z$ 的梯度化简为预测概率与独热标签之差 $(p - q)$。

## 梯度下降步长收敛条件与小批量矩阵向量化

![](fig/gd_contours.svg){width=75%}

闭式正规方程受困于 $O(d^3)$ 矩阵求逆开销；一阶梯度下降须将步长控制在 $0 < \eta < 2/\lambda_{\max}$ 内以防超调发散，小批量抽样则把零散内积聚合成高算术强度的稠密矩阵乘法。

## 小批量随机梯度下降训练循环

```python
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
```

每轮遍历前随机打乱样本下标并按批大小切分无放回子集，既将随机梯度方差按 $1/B$ 缩减，又避免全批量遍历海量冗余样本的延迟。

## 模型容量、偏差方差分解与三集物理隔离

<!-- 大纲 泛化理论、正则化与非线性边界 -->

![](fig/bias_variance.svg){width=75%}

期望测试均方误差分解为偏差平方、方差与不可约噪声之和；工程调优必须严格隔离训练集、验证集（或 $K$ 折交叉验证）与单次盲测的测试集以杜绝信息泄露。

## 多项式特征映射与 L2 岭回归闭合求解

```python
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
```

无约束高阶多项式为迎合局部训练噪声会产生剧烈权重震荡；岭回归在非截距主对角线垫高 $N\lambda$，显著改善条件数并压制高阶方差。

## L1 稀疏菱形与 L2 圆形约束的几何对比

![](fig/l1_l2_geom.svg){width=74%}

$L_1$ 菱形可行域的尖角恰好位于坐标轴上，向外扩张的损失等值线极易先触碰顶点而令冗余特征权重精确归零；$L_2$ 圆周处处光滑，使各维权重按比例平滑衰减。

## 异或线性不可分局限与非线性特征映射

```python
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
```

单个线性超平面在二维异或四顶点上准确率上限仅为 $75\%$，而手工枚举高维交叉项又面临组合爆炸，由此引出 6.1.2 自动学习多层非线性表示的神经网络。
