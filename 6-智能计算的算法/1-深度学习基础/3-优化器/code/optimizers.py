"""6.1.3 优化器核心机理教学示意实现（纯 Python 标准库）。"""
import math


def optimize_quadratic_canyon(method, steps, lr, beta1=0.9, beta2=0.999, eps=1e-8):
    """在狭长病态峡谷 f(x, y) = 0.5 * x^2 + 50 * y^2 上迭代对比各类一阶优化器。"""
    x, y = 10.0, 1.0
    mx, my, vx, vy = 0.0, 0.0, 0.0, 0.0
    for t in range(1, steps + 1):
        px = x - lr * beta1 * mx if method == "nesterov" else x
        py = y - lr * beta1 * my if method == "nesterov" else y
        gx, gy = px, 100.0 * py
        if method == "sgd":
            x, y = x - lr * gx, y - lr * gy
        elif method in ("momentum", "nesterov"):
            mx, my = beta1 * mx + gx, beta1 * my + gy
            x, y = x - lr * mx, y - lr * my
        elif method == "adam":
            mx, my = beta1 * mx + (1.0 - beta1) * gx, beta1 * my + (1.0 - beta1) * gy
            vx, vy = beta2 * vx + (1.0 - beta2) * gx * gx, beta2 * vy + (1.0 - beta2) * gy * gy
            cb1, cb2 = 1.0 - beta1 ** t, 1.0 - beta2 ** t
            x -= lr * (mx / cb1) / (math.sqrt(vx / cb2) + eps)
            y -= lr * (my / cb1) / (math.sqrt(vy / cb2) + eps)
    return x, y, 0.5 * x * x + 50.0 * y * y


def adam_vs_adamw_step(w, grad, m, v, step, lr, wd, decoupled=True,
                       beta1=0.9, beta2=0.999, eps=1e-8):
    """对比耦合 L2 正则（decoupled=False）与解耦权重衰减 AdamW（decoupled=True）单步更新。"""
    g_eff = grad if decoupled else (grad + wd * w)
    m_new = beta1 * m + (1.0 - beta1) * g_eff
    v_new = beta2 * v + (1.0 - beta2) * g_eff * g_eff
    m_hat = m_new / (1.0 - beta1 ** step)
    v_hat = v_new / (1.0 - beta2 ** step)
    w_decay = (w - lr * wd * w) if decoupled else w
    w_new = w_decay - lr * m_hat / (math.sqrt(v_hat) + eps)
    return w_new, m_new, v_new


def mat_transpose(A):
    """计算二维列表矩阵的转置。"""
    return [[A[r][c] for r in range(len(A))] for c in range(len(A[0]))]


def mat_mul(A, B):
    """计算两个二维列表矩阵的乘积 A @ B。"""
    bt = mat_transpose(B)
    return [[sum(a * b for a, b in zip(row, col)) for col in bt] for row in A]


def newton_schulz_orthogonalize(G, steps=5, coeffs=(3.4445, -4.7750, 2.0315), eps=1e-7):
    """利用五次牛顿—舒尔茨无求逆多项式迭代将二维动量矩阵逼近正交白化矩阵。"""
    a, b, c = coeffs
    tall = len(G) > len(G[0])
    X = mat_transpose(G) if tall else [row[:] for row in G]
    norm = math.sqrt(sum(v * v for row in X for v in row)) + eps
    X = [[v / norm for v in row] for row in X]
    for _ in range(steps):
        A = mat_mul(X, mat_transpose(X))
        A2 = mat_mul(A, A)
        B = [[b * A[i][j] + c * A2[i][j] for j in range(len(A))] for i in range(len(A))]
        BX = mat_mul(B, X)
        X = [[a * X[i][j] + BX[i][j] for j in range(len(X[0]))] for i in range(len(X))]
    return mat_transpose(X) if tall else X


def warmup_cosine_lr(step, total_steps, lr_max, lr_min, warmup_steps):
    """计算线性预热衔接余弦退火在第 step 步（从 1 开始计数）的当前学习率。"""
    if step <= warmup_steps:
        return lr_max * (step / max(1, warmup_steps))
    if step >= total_steps:
        return lr_min
    progress = (step - warmup_steps) / max(1, total_steps - warmup_steps)
    cosine = 0.5 * (1.0 + math.cos(math.pi * progress))
    return lr_min + (lr_max - lr_min) * cosine


def mup_layer_lrs_and_memory(base_lr, base_width, target_width, num_params, zero_shards=1):
    """按最大更新参数化缩放各层学习率，并核算混合精度 AdamW 单卡静态显存字节数。"""
    width_ratio = base_width / target_width
    lrs = {
        "embed": base_lr,
        "hidden": base_lr * width_ratio,
        "readout": base_lr * width_ratio,
    }
    param_and_grad_bytes = 4 * num_params
    optim_state_bytes = (12 * num_params) // zero_shards
    return lrs, param_and_grad_bytes + optim_state_bytes
