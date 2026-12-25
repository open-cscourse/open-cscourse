"""7.2.2 自动微分配套可执行示意代码（纯 Python 标准库实现）。

包含五部分演示，全部由 test.py 自动校验：
1. 数值微分与自动微分在经典标量函数 f(x1, x2) = ln(x1) + x1*x2 - sin(x2) 上的精度对比。
2. 前向模式（对偶数 / 雅可比向量积）与反向模式（伴随变量 / 拓扑排序）的完整实现。
3. 张量算子（矩阵乘法、广播偏置加法）的向量雅可比乘积以及数值稳定的 Softmax 交叉熵梯度。
4. 通过对反向计算图再次求导计算二阶导数。
5. 标准反向模式与激活重计算（分段检查点）的峰值激活缓存量对比。
"""
import math


# ---------- 1. 前向模式自动微分（对偶数实现） ----------

class Dual:
    """对偶数 (val, dot)，同时携带节点数值与沿指定输入方向的切向导数。"""

    def __init__(self, val, dot=0.0):
        self.val = float(val)
        self.dot = float(dot)

    def __add__(self, other):
        other = other if isinstance(other, Dual) else Dual(other)
        return Dual(self.val + other.val, self.dot + other.dot)

    def __mul__(self, other):
        other = other if isinstance(other, Dual) else Dual(other)
        return Dual(self.val * other.val, self.dot * other.val + self.val * other.dot)

    def __sub__(self, other):
        other = other if isinstance(other, Dual) else Dual(other)
        return Dual(self.val - other.val, self.dot - other.dot)


def dual_log(x):
    return Dual(math.log(x.val), x.dot / x.val)


def dual_sin(x):
    return Dual(math.sin(x.val), math.cos(x.val) * x.dot)


def f_forward_demo(x1_val, x2_val, seed1, seed2):
    """使用前向模式计算 y = ln(x1) + x1 * x2 - sin(x2) 的值与指定方向导数。"""
    x1 = Dual(x1_val, seed1)
    x2 = Dual(x2_val, seed2)
    y = dual_log(x1) + x1 * x2 - dual_sin(x2)
    return y.val, y.dot


# ---------- 2. 反向模式自动微分（算子重载与动态磁带） ----------

class Scalar:
    """支持反向模式自动微分的标量节点，记录前向数值、父节点与局部反向规则。"""

    def __init__(self, val, parents=(), local_vjp=None):
        self.val = float(val)
        self.parents = parents
        self.local_vjp = local_vjp
        self.grad = 0.0

    def __add__(self, other):
        other = other if isinstance(other, Scalar) else Scalar(other)
        return Scalar(
            self.val + other.val,
            parents=(self, other),
            local_vjp=lambda g: (g, g),
        )

    def __sub__(self, other):
        other = other if isinstance(other, Scalar) else Scalar(other)
        return Scalar(
            self.val - other.val,
            parents=(self, other),
            local_vjp=lambda g: (g, -g),
        )

    def __mul__(self, other):
        other = other if isinstance(other, Scalar) else Scalar(other)
        return Scalar(
            self.val * other.val,
            parents=(self, other),
            local_vjp=lambda g: (g * other.val, g * self.val),
        )

    def backward(self):
        """按逆拓扑顺序遍历计算图，对每个多分支节点执行梯度累加。"""
        topo = []
        visited = set()

        def dfs(node):
            if node in visited:
                return
            visited.add(node)
            for p in node.parents:
                dfs(p)
            topo.append(node)

        dfs(self)
        for node in topo:
            node.grad = 0.0
        self.grad = 1.0
        for node in reversed(topo):
            if node.local_vjp is not None:
                grads = node.local_vjp(node.grad)
                for p, pg in zip(node.parents, grads):
                    p.grad += pg


def scalar_log(x):
    return Scalar(math.log(x.val), parents=(x,), local_vjp=lambda g: (g / x.val,))


def scalar_sin(x):
    return Scalar(math.sin(x.val), parents=(x,), local_vjp=lambda g: (g * math.cos(x.val),))


def f_reverse_demo(x1_val, x2_val):
    """使用反向模式在一次反向遍历中同时求得对 x1 与 x2 的偏导数。"""
    x1 = Scalar(x1_val)
    x2 = Scalar(x2_val)
    y = scalar_log(x1) + x1 * x2 - scalar_sin(x2)
    y.backward()
    return y.val, x1.grad, x2.grad


# ---------- 3. 张量算子的向量雅可比乘积与稳定 Softmax 交叉熵 ----------

def matmul(a, b):
    """二维矩阵乘法，输入形状分别为 (M, K) 与 (K, N)。"""
    m, k, n = len(a), len(a[0]), len(b[0])
    return [[sum(a[i][p] * b[p][j] for p in range(k)) for j in range(n)] for i in range(m)]


def transpose(a):
    return [[a[i][j] for i in range(len(a))] for j in range(len(a[0]))]


def matmul_vjp(a, b, grad_c):
    """矩阵乘法 C = A @ B 的反向规则，返回对 A 与 B 的梯度。"""
    grad_a = matmul(grad_c, transpose(b))
    grad_b = matmul(transpose(a), grad_c)
    return grad_a, grad_b


def add_bias_broadcast(x, bias):
    """将形状为 (1, H) 的偏置广播加到形状为 (B, H) 的矩阵上。"""
    return [[x[i][j] + bias[j] for j in range(len(bias))] for i in range(len(x))]


def broadcast_bias_vjp(grad_y):
    """广播偏置加法的反向规则，沿批维度求和归约回 (1, H)。"""
    cols = len(grad_y[0])
    return [sum(grad_y[i][j] for i in range(len(grad_y))) for j in range(cols)]


def stable_softmax_cross_entropy(logits, target_idx):
    """利用最大值平移技巧计算稳定的 Softmax 交叉熵损失及其对数几率梯度。"""
    m = max(logits)
    shifted = [z - m for z in logits]
    exps = [math.exp(z) for z in shifted]
    denom = sum(exps)
    probs = [e / denom for e in exps]
    loss = -shifted[target_idx] + math.log(denom)
    grad = [p - (1.0 if i == target_idx else 0.0) for i, p in enumerate(probs)]
    return loss, grad


# ---------- 4. 面向高阶导数的可微反向图示意 ----------

class DiffNode:
    """将反向传播本身也记录为可微节点，以支持对一阶导数再次求导。"""

    def __init__(self, val, parents=(), make_grads=None):
        self.val = float(val)
        self.parents = parents
        self.make_grads = make_grads

    def __add__(self, other):
        other = other if isinstance(other, DiffNode) else DiffNode(other)
        return DiffNode(self.val + other.val, (self, other), lambda g: (g, g))

    def __mul__(self, other):
        other = other if isinstance(other, DiffNode) else DiffNode(other)
        return DiffNode(
            self.val * other.val,
            (self, other),
            lambda g: (g * other, g * self),
        )


def grad_graph(out, target):
    """构造从输出 out 到目标节点 target 的符号化反向计算图节点。"""
    topo = []
    visited = set()

    def dfs(node):
        if node in visited:
            return
        visited.add(node)
        for p in node.parents:
            dfs(p)
        topo.append(node)

    dfs(out)
    adjoints = {out: DiffNode(1.0)}
    for node in reversed(topo):
        if node not in adjoints or node.make_grads is None:
            continue
        g = adjoints[node]
        for p, pg in zip(node.parents, node.make_grads(g)):
            adjoints[p] = adjoints[p] + pg if p in adjoints else pg
    return adjoints[target]


# ---------- 5. 激活重计算（分段检查点）显存与计算量对比 ----------

def checkpoint_cost(num_layers, segment_len):
    """估算 L 层串行网络在分段检查点策略下的峰值激活数与前向计算总次数。"""
    checkpoints = math.ceil(num_layers / segment_len)
    peak_activations = checkpoints + segment_len
    total_forward_layers = num_layers + (num_layers - checkpoints)
    return peak_activations, total_forward_layers
