"""6.3.1 量化教学示意实现（纯 Python 标准库）：
涵盖对称与非对称仿射量化、多粒度分组量化、伪量化直通估计器与可学习步长、
激活离群值下的 SmoothQuant 通道平滑与沃尔什-哈达玛正交旋转，以及 GPTQ 海森逆逐列误差补偿。
"""
import math
import random


def half_up_round(v):
    """对称四舍五入取整，避免偶数舍入在半整数边界引入方向偏置。"""
    return math.floor(v + 0.5) if v >= 0.0 else math.ceil(v - 0.5)


def linear_quant_dequant(xs, bits=8, symmetric=True, clip_ratio=1.0):
    """执行均匀对称线性量化或带零点非对称仿射量化并返回重构序列、步长与零点。"""
    if symmetric:
        qmin, qmax = -(1 << (bits - 1)) + 1, (1 << (bits - 1)) - 1
        amax = max(abs(v) for v in xs) * clip_ratio
        s = amax / qmax if amax > 0.0 else 1.0
        z = 0
    else:
        qmin, qmax = 0, (1 << bits) - 1
        xmin = min(0.0, min(xs) * clip_ratio)
        xmax = max(0.0, max(xs) * clip_ratio)
        s = (xmax - xmin) / (qmax - qmin) if xmax > xmin else 1.0
        z = max(qmin, min(qmax, half_up_round(qmin - xmin / s)))
    qs = [max(qmin, min(qmax, half_up_round(v / s) + z)) for v in xs]
    x_hat = [s * (q - z) for q in qs]
    return x_hat, s, z


def quantize_matrix_granularity(mat, bits=4, group_size=0):
    """按逐张量（0）、逐输出通道（-1）或逐分组（>0）粒度执行对称量化重构。"""
    rows, cols = len(mat), len(mat[0])
    if group_size == 0:
        flat = [v for row in mat for v in row]
        rec, _, _ = linear_quant_dequant(flat, bits=bits, symmetric=True)
        return [rec[r * cols : (r + 1) * cols] for r in range(rows)]
    step = cols if group_size < 0 else group_size
    out = []
    for row in mat:
        rec_row = []
        for c0 in range(0, cols, step):
            seg, _, _ = linear_quant_dequant(row[c0 : c0 + step], bits=bits, symmetric=True)
            rec_row.extend(seg)
        out.append(rec_row)
    return out


def fake_quant_ste_lsq(x, s, qmin, qmax, grad_out):
    """伪量化节点的前向取整重构，以及反向直通估计器（STE）对输入与步长的近似梯度。"""
    u = x / s
    if u < qmin:
        x_hat, grad_x, grad_s = s * qmin, 0.0, grad_out * qmin
    elif u > qmax:
        x_hat, grad_x, grad_s = s * qmax, 0.0, grad_out * qmax
    else:
        u_bar = half_up_round(u)
        x_hat = s * u_bar
        grad_x = grad_out
        grad_s = grad_out * (u_bar - u)
    return x_hat, grad_x, grad_s


def walsh_hadamard_vec(vec):
    """对二次幂长度向量执行正交归一化沃尔什-哈达玛变换，满足 H = H^T 且 H H^T = I。"""
    h = list(vec)
    n = len(h)
    span = 1
    while span < n:
        for i in range(0, n, span * 2):
            for j in range(i, i + span):
                u, v = h[j], h[j + span]
                h[j], h[j + span] = u + v, u - v
        span *= 2
    inv_norm = 1.0 / math.sqrt(n)
    return [v * inv_norm for v in h]


def smoothquant_transform(X, W, alpha=0.5):
    """按激活与权重逐特征通道极值的幂次比计算平滑因子，构造代数等价的平滑激活与权重。"""
    cols = len(X[0])
    scales = []
    for k in range(cols):
        act_max = max(abs(row[k]) for row in X)
        w_max = max(abs(row[k]) for row in W)
        scales.append((act_max ** alpha) / (w_max ** (1.0 - alpha)))
    x_smooth = [[row[k] / scales[k] for k in range(cols)] for row in X]
    w_smooth = [[row[k] * scales[k] for k in range(cols)] for row in W]
    return x_smooth, w_smooth, scales


def matmul_nt(X, W):
    """计算精确浮点矩阵乘法 Y = X W^T，其中 X 形状为 M x K，W 形状为 N x K。"""
    return [[sum(a * b for a, b in zip(rx, rw)) for rw in W] for rx in X]


def quant_matmul_sim(X, W, bits=8, per_token_act=False):
    """模拟静态逐张量（默认）或动态逐词元激活量化配合权重逐输出通道量化的矩阵乘法 X W^T。"""
    cols = len(X[0])
    if per_token_act:
        qx = [linear_quant_dequant(row, bits=bits, symmetric=True)[0] for row in X]
    else:
        flat_x = [v for row in X for v in row]
        rec_x, _, _ = linear_quant_dequant(flat_x, bits=bits, symmetric=True)
        qx = [rec_x[i * cols : (i + 1) * cols] for i in range(len(X))]
    qw = [linear_quant_dequant(row, bits=bits, symmetric=True)[0] for row in W]
    return [[sum(a * b for a, b in zip(rx, rw)) for rw in qw] for rx in qx]


def hadamard_rotate_pair(X, W, seed=7):
    """利用带随机正负号对角阵的正交哈达玛变换同步旋转激活与权重，打散尖峰并保持内积恒等。"""
    cols = len(X[0])
    rng = random.Random(seed)
    signs = [rng.choice((-1.0, 1.0)) for _ in range(cols)]
    x_rot = [walsh_hadamard_vec([row[k] * signs[k] for k in range(cols)]) for row in X]
    w_rot = [walsh_hadamard_vec([row[k] * signs[k] for k in range(cols)]) for row in W]
    return x_rot, w_rot


def build_hessian_inv_upper(X, damp_ratio=0.01):
    """由校准输入 X 构造阻尼海森矩阵 H = 2 X^T X + lambda I，求逆后分解出满足 H^{-1} = U^T U 的上三角阵 U。"""
    k_dim = len(X[0])
    H = [
        [2.0 * sum(row[i] * row[j] for row in X) for j in range(k_dim)]
        for i in range(k_dim)
    ]
    diag_mean = sum(H[i][i] for i in range(k_dim)) / k_dim
    for i in range(k_dim):
        H[i][i] += damp_ratio * diag_mean

    # 高斯-约当消元求对称正定矩阵逆 G = H^{-1}
    aug = [
        H[i][:] + [1.0 if i == j else 0.0 for j in range(k_dim)]
        for i in range(k_dim)
    ]
    for p in range(k_dim):
        piv = aug[p][p]
        for c in range(2 * k_dim):
            aug[p][c] /= piv
        for r in range(k_dim):
            if r != p:
                fac = aug[r][p]
                for c in range(2 * k_dim):
                    aug[r][c] -= fac * aug[p][c]
    G = [row[k_dim:] for row in aug]

    # 下三角乔列斯基分解 G = L L^T，取 U = L^T 即满足 G = H^{-1} = U^T U
    L = [[0.0] * k_dim for _ in range(k_dim)]
    for i in range(k_dim):
        for j in range(i + 1):
            s_val = sum(L[i][m] * L[j][m] for m in range(j))
            if i == j:
                L[i][j] = math.sqrt(max(G[i][i] - s_val, 1e-15))
            else:
                L[i][j] = (G[i][j] - s_val) / L[j][j]
    return [[L[c][r] if c >= r else 0.0 for c in range(k_dim)] for r in range(k_dim)]


def gptq_compensate_row(w_row, h_inv_upper, bits=4):
    """基于海森逆矩阵的上三角乔列斯基因子逐列量化权重，并将量化误差解析补偿至未量化列。"""
    k_dim = len(w_row)
    qmax = (1 << (bits - 1)) - 1
    amax = max(abs(v) for v in w_row)
    s = amax / qmax if amax > 0.0 else 1.0
    w_work = list(w_row)
    w_quant = [0.0] * k_dim
    for j in range(k_dim):
        q_j = max(-qmax, min(qmax, half_up_round(w_work[j] / s)))
        w_hat_j = s * q_j
        w_quant[j] = w_hat_j
        err = (w_work[j] - w_hat_j) / h_inv_upper[j][j]
        for col in range(j + 1, k_dim):
            w_work[col] -= err * h_inv_upper[j][col]
    return w_quant


def mse_1d(u, v):
    """计算两个一维序列的均方误差。"""
    return sum((a - b) ** 2 for a, b in zip(u, v)) / len(u)


def mse_2d(A, B):
    """计算两个二维矩阵的逐元素均方误差。"""
    n_elem = len(A) * len(A[0])
    return sum((a - b) ** 2 for ra, rb in zip(A, B) for a, b in zip(ra, rb)) / n_elem
