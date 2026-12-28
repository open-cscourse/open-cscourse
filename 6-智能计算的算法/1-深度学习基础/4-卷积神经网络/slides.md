# 卷积神经网络

## 本节逻辑脉络与核心问题

<!-- 大纲 卷积与池化数学原理 -->

![](fig/roadmap.svg){width=74%}

全连接层直接展平图像会引发参数量剧增并割裂二维邻域拓扑。本节依次剖析卷积与池化数学原理、瓶颈驱动的经典卷积架构演进以及密集视觉感知应用范式。

## 局部感受野、空间权重共享与小核堆叠

![](fig/receptive_field.svg){width=74%}

卷积层通过局部窗口滑动与全图核权重共享解耦图像分辨率与参数规模并赋予特征图平移等变性；两层 $3 \times 3$ 小核串联覆盖 $5 \times 5$ 感受野且节省 $28\%$ 参数。

## 特征图尺度核算与深度可分离卷积解耦

::: {.并排 left=50%}
```python
def conv2d_shape_and_cost(h_in, w_in, c_in, c_out, k_size,
                          padding=0, stride=1, dilation=1, groups=1):
    """核算多通道二维卷积的输出空间尺寸、卷积核参数量与乘加运算次数。"""
    eff_k = dilation * (k_size - 1) + 1
    h_out = (h_in + 2 * padding - eff_k) // stride + 1
    w_out = (w_in + 2 * padding - eff_k) // stride + 1
    params = c_out * (c_in // groups) * k_size * k_size
    macs = h_out * w_out * params
    return {"h_out": h_out, "w_out": w_out, "params": params, "macs": macs}
```

```python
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
```
:::

输出尺寸满足 $\lfloor (H_{\text{in}} + 2P - D(K-1) - 1)/S \rfloor + 1$；深度可分离卷积拆解逐通道空间滤波与 $1 \times 1$ 逐点投影，将计算量压至 $\frac{1}{C_{\text{out}}} + \frac{1}{K^2}$。

## 经典卷积网络核心模块演进脉络

<!-- 大纲 经典卷积网络架构 -->

![](fig/arch_blocks.svg){width=74%}

卷积架构从 VGG 均质 $3 \times 3$ 小核堆叠演进至 Inception 以 $1 \times 1$ 瓶颈压缩前置的多尺度并行拼接，再发展至 ResNet 恒等捷径瓶颈块与 ConvNeXt 倒置大核块。

## 残差恒等跳层连接与反向梯度高速公路

```python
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
```

残差块令输出为 $y = F(x) + x$，反向梯度导数 $\frac{\partial \mathcal{L}}{\partial x_l} = \frac{\partial \mathcal{L}}{\partial x_L}(I + \frac{\partial}{\partial x_l}\sum F_i)$ 中的加性单位项 $I$ 确保百层深网梯度无损直传，攻克训练集退化难题。

## 目标检测范式与交并比非极大值抑制机理

<!-- 大纲 卷积网络的视觉应用 -->

![](fig/iou_nms.svg){width=75%}

两阶段检测经区域提议与 RoIAlign 对齐实现高精度，单阶段检测单遍密集预测兼顾高速实时性；两类检测器均依赖交并比度量重合度并借非极大值抑制滤除重复框。

## 边界框交并比与贪心非极大值抑制实现

::: {.并排 left=50%}
```python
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
```

```python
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
```
:::

贪心 NMS 按类别置信度降序循环锁定当前最高分基准框，剔除与之交并比超过阈值的同目标冗余框并完整保留低重叠独立目标框。

## 跨尺度跳跃融合分割与深层特征感知迁移

![](fig/fpn_unet.svg){width=75%}

FCN 以全卷积适配任意尺寸输入，FPN 与 U-Net 通过自顶向下上采样加横向跳跃融合兼顾深层语义与精细边界；冻结深层特征与格拉姆矩阵还可驱动图像风格迁移。
