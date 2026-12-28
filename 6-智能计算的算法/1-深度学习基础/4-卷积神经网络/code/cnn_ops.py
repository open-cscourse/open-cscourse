"""6.1.4 卷积神经网络配套教学示意实现（纯 Python 标准库）。"""
import math


def conv2d_single_channel(img, kernel, padding=0, stride=1):
    """在单通道二维特征图上执行带零填充与步幅的离散互相关滑动计算。"""
    h_in, w_in = len(img), len(img[0])
    kh, kw = len(kernel), len(kernel[0])
    h_pad, w_pad = h_in + 2 * padding, w_in + 2 * padding
    padded = [[0.0] * w_pad for _ in range(h_pad)]
    for r in range(h_in):
        for c in range(w_in):
            padded[r + padding][c + padding] = float(img[r][c])
    h_out = (h_pad - kh) // stride + 1
    w_out = (w_pad - kw) // stride + 1
    out = [[0.0] * w_out for _ in range(h_out)]
    for i in range(h_out):
        for j in range(w_out):
            acc = 0.0
            for u in range(kh):
                for v in range(kw):
                    acc += padded[i * stride + u][j * stride + v] * kernel[u][v]
            out[i][j] = acc
    return out


def shift_2d(grid, dy, dx):
    """将二维网格内容向下平移 dy 行、向右平移 dx 列，移入边界处填零。"""
    h, w = len(grid), len(grid[0])
    out = [[0.0] * w for _ in range(h)]
    for r in range(h):
        for c in range(w):
            sr, sc = r - dy, c - dx
            if 0 <= sr < h and 0 <= sc < w:
                out[r][c] = float(grid[sr][sc])
    return out


def conv2d_shape_and_cost(h_in, w_in, c_in, c_out, k_size,
                          padding=0, stride=1, dilation=1, groups=1):
    """核算多通道二维卷积的输出空间尺寸、卷积核参数量与乘加运算次数。"""
    eff_k = dilation * (k_size - 1) + 1
    h_out = (h_in + 2 * padding - eff_k) // stride + 1
    w_out = (w_in + 2 * padding - eff_k) // stride + 1
    params = c_out * (c_in // groups) * k_size * k_size
    macs = h_out * w_out * params
    return {"h_out": h_out, "w_out": w_out, "params": params, "macs": macs}


def depthwise_separable_cost(h_in, w_in, c_in, c_out, k_size, padding=1, stride=1):
    """核算深度可分离卷积（逐通道空间卷积加逐点跨通道投影）的总参数与乘加量。"""
    dw = conv2d_shape_and_cost(h_in, w_in, c_in, c_in, k_size,
                               padding=padding, stride=stride, groups=c_in)
    pw = conv2d_shape_and_cost(dw["h_out"], dw["w_out"], c_in, c_out, 1)
    return {
        "h_out": dw["h_out"],
        "w_out": dw["w_out"],
        "params": dw["params"] + pw["params"],
        "macs": dw["macs"] + pw["macs"],
    }


def backprop_chain_grad_norm(weight_mats, upstream_grad, use_residual=True):
    """反向回传上游梯度穿过 L 层线性或残差块，返回输入端梯度的欧氏范数。"""
    grad = list(upstream_grad)
    for w_mat in reversed(weight_mats):
        dim = len(grad)
        # 计算残差分支雅可比转置乘积 W^T * grad
        wt_g = [sum(w_mat[r][c] * grad[r] for r in range(dim)) for c in range(dim)]
        if use_residual:
            grad = [g + dg for g, dg in zip(grad, wt_g)]
        else:
            grad = wt_g
    return math.sqrt(sum(v * v for v in grad))


def box_iou(box_a, box_b):
    """计算两个轴对齐边界框 (x1, y1, x2, y2) 的交并比 IoU。"""
    ix1 = max(box_a[0], box_b[0])
    iy1 = max(box_a[1], box_b[1])
    ix2 = min(box_a[2], box_b[2])
    iy2 = min(box_a[3], box_b[3])
    inter_w = max(0.0, ix2 - ix1)
    inter_h = max(0.0, iy2 - iy1)
    inter_area = inter_w * inter_h
    area_a = max(0.0, box_a[2] - box_a[0]) * max(0.0, box_a[3] - box_a[1])
    area_b = max(0.0, box_b[2] - box_b[0]) * max(0.0, box_b[3] - box_b[1])
    union_area = area_a + area_b - inter_area
    return inter_area / union_area if union_area > 0.0 else 0.0


def greedy_nms(boxes, scores, iou_thresh=0.5):
    """按置信度降序执行贪心非极大值抑制，返回保留候选框的原始下标列表。"""
    order = sorted(range(len(scores)), key=lambda idx: scores[idx], reverse=True)
    keep = []
    while order:
        best = order.pop(0)
        keep.append(best)
        order = [
            idx for idx in order
            if box_iou(boxes[best], boxes[idx]) <= iou_thresh
        ]
    return keep
