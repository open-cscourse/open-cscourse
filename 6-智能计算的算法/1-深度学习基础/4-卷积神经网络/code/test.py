"""验证 6.1.4 卷积神经网络配套代码与正文及幻灯片一致性 python3 test.py"""
import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import cnn_ops as co

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 二维卷积空间平移等变性数值核验（先平移再卷积与先卷积再平移在内部有效域完全一致）
img = [[0.0] * 9 for _ in range(9)]
for r in range(1, 4):
    for c in range(1, 4):
        img[r][c] = float(r * 2 + c)
kernel = [[1.0, 0.0, -1.0], [2.0, 0.0, -2.0], [1.0, 0.0, -1.0]]
dy, dx = 2, 3
out_shift_then_conv = co.conv2d_single_channel(co.shift_2d(img, dy, dx), kernel, padding=1, stride=1)
out_conv_then_shift = co.shift_2d(co.conv2d_single_channel(img, kernel, padding=1, stride=1), dy, dx)
max_eq_err = max(
    abs(out_shift_then_conv[r][c] - out_conv_then_shift[r][c])
    for r in range(len(img))
    for c in range(len(img[0]))
)
report("translation_equivariance_2d", max_eq_err < 1e-12, f"max_err={max_eq_err:.2e}")

# 2. 两层 3x3 小核堆叠的有效感受野（精确扩张为 5x5）及相对单层 5x5 的参数节省（28%）
impulse = [[0.0] * 9 for _ in range(9)]
impulse[4][4] = 1.0
ones_3x3 = [[1.0] * 3 for _ in range(3)]
feat_l1 = co.conv2d_single_channel(impulse, ones_3x3, padding=1, stride=1)
feat_l2 = co.conv2d_single_channel(feat_l1, ones_3x3, padding=1, stride=1)
nonzero_rows = [r for r in range(9) if any(feat_l2[r][c] > 0.0 for c in range(9))]
nonzero_cols = [c for c in range(9) if any(feat_l2[r][c] > 0.0 for r in range(9))]
rf_h = max(nonzero_rows) - min(nonzero_rows) + 1
rf_w = max(nonzero_cols) - min(nonzero_cols) + 1
cost_5x5 = co.conv2d_shape_and_cost(56, 56, 64, 64, 5, padding=2)
cost_3x3 = co.conv2d_shape_and_cost(56, 56, 64, 64, 3, padding=1)
two_3x3_params = 2 * cost_3x3["params"]
report(
    "stacked_3x3_receptive_field",
    rf_h == 5 and rf_w == 5 and two_3x3_params * 25 == cost_5x5["params"] * 18,
    f"rf={rf_h}x{rf_w} params_2x3x3={two_3x3_params} vs_5x5={cost_5x5['params']}",
)

# 3. 空洞卷积尺寸推导与深度可分离卷积乘加计算量压缩比（3x3, 64->128 压缩 1152/137 ≈ 8.41 倍）
dilated_cfg = co.conv2d_shape_and_cost(32, 32, 64, 64, 3, padding=2, stride=1, dilation=2)
std_cfg = co.conv2d_shape_and_cost(56, 56, 64, 128, 3, padding=1, stride=1)
dsc_cfg = co.depthwise_separable_cost(56, 56, 64, 128, 3, padding=1, stride=1)
mac_ratio = std_cfg["macs"] / dsc_cfg["macs"]
report(
    "dilation_and_dsconv_cost",
    dilated_cfg["h_out"] == 32 and std_cfg["macs"] * (9 + 128) == dsc_cfg["macs"] * (9 * 128),
    f"dilated_out={dilated_cfg['h_out']}x{dilated_cfg['w_out']} mac_saving={mac_ratio:.2f}x",
)

# 4. 24 层零均值对称权重深层网络梯度回传核验（无残差指数衰减 vs 残差恒等捷径保持量级）
L, dim = 24, 4
blocks = [
    [
        [(0.35 if idx % 2 == 0 else -0.35) if r == c else 0.01 for c in range(dim)]
        for r in range(dim)
    ]
    for idx in range(L)
]
up_grad = [0.5, -0.5, 0.5, -0.5]
norm_plain = co.backprop_chain_grad_norm(blocks, up_grad, use_residual=False)
norm_res = co.backprop_chain_grad_norm(blocks, up_grad, use_residual=True)
report(
    "residual_gradient_highway",
    norm_plain < 1e-9 and 0.1 < norm_res < 2.0,
    f"plain_norm={norm_plain:.2e} residual_norm={norm_res:.3f}",
)

# 5. 目标检测边界框交并比 IoU 与贪心非极大值抑制 NMS 去重测试
boxes = [
    (10.0, 10.0, 50.0, 50.0),
    (12.0, 12.0, 52.0, 52.0),
    (14.0, 10.0, 54.0, 50.0),
    (80.0, 80.0, 120.0, 120.0),
]
scores = [0.86, 0.94, 0.79, 0.88]
iou_01 = co.box_iou(boxes[0], boxes[1])
iou_13 = co.box_iou(boxes[1], boxes[3])
kept = co.greedy_nms(boxes, scores, iou_thresh=0.5)
report(
    "bbox_iou_and_greedy_nms",
    0.80 < iou_01 < 0.85 and iou_13 == 0.0 and kept == [1, 3],
    f"iou_01={iou_01:.3f} iou_13={iou_13:.1f} kept={kept}",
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
