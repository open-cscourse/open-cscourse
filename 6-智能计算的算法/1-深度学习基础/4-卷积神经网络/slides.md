# 卷积神经网络

## 全连接参数膨胀与卷积空间权值共享
<!-- 大纲 卷积归纳偏置与算子解耦 -->

![](fig/local_sharing.svg){width=64%}

全连接层直接展平百万像素三通道图像会在单层膨胀出逾三十亿参数并割裂二维邻接拓扑。二维卷积凭借局部感受野连接与全图空间权值共享解耦图像分辨率，导出目标位移时特征响应同步移动的平移等变性。

## 填充、步幅、空洞扩张率与有效感受野

![](fig/stride_dilation_rf.svg){width=64%}

零填充维持边界尺寸，步幅在提取特征的同时完成空间降采样，多层 $3 \times 3$ 小核串联可线性扩大感受野并节省参数。空洞扩张率在核采样点间插入像素空隙，无需新增参数或降低分辨率即可把有效核宽扩张至 $D(K - 1) + 1$。

## 多通道三维卷积账本与逐点瓶颈降维

![](fig/channel_bottleneck.svg){width=64%}

多通道标准卷积将空间邻域滤波与跨通道组合耦合在四维核内，乘加运算量随输入输出通道乘积急剧增长。前置 $1 \times 1$ 逐点卷积瓶颈层先行压缩通道维，可在保持同等空间感受野的前提下省去逾八成乘加开销。

## 深度可分离卷积解耦空间与跨通道滤波

![](fig/depthwise_separable.svg){width=64%}

深度可分离卷积将标准三维滤波拆解为分组数等于输入通道数的逐通道空间卷积与 $1 \times 1$ 逐点跨通道投影两步串联。该因式分解将乘加计算量压缩至标准卷积的 $\frac{1}{C_{\text{out}}} + \frac{1}{K^2}$，在典型 $3 \times 3$ 核配置下省去近九成算力。

## 空间尺度与深度可分离乘加量核算

::: {.并排 left=55%}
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

输出空间尺寸统一服从下式：

$$H_{\text{out}} = \left\lfloor \frac{H_{\text{in}} + 2P - D(K_H - 1) - 1}{S} \right\rfloor + 1$$

分组数取 $G = C_{\text{in}}$ 即得逐通道空间卷积，再叠加 $K = 1$ 的逐点卷积开销，即可精确核算轻量化骨干的显存与算力账本。
:::

在线性算子 $y = T_W x$ 视角下，关于输入的反向梯度等价于核空间旋转 $180^\circ$ 并互换进出通道后的转置卷积，关于核权重的梯度等价于输入与上游梯度的二维互相关。

## 从金字塔小核堆叠到残差与现代大核演进
<!-- 大纲 经典与现代卷积架构 -->

![](fig/arch_blocks.svg){width=64%}

经典骨干由 VGG 均质 $3 \times 3$ 金字塔堆叠演进至 GoogLeNet 多分支瓶颈压缩与全局平均池化去全连接头。ResNet 引入零参数恒等跳层捷径攻克超二十层平直网络的训练退化，ConvNeXt 进一步融合 $7 \times 7$ 逐通道大核与倒置瓶颈。

## 残差恒等跳层捷径与反向梯度直传机制

::: {.并排 left=55%}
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

残差重参数化令模块输出 $y = F(x) + x$，浅层反向梯度展开为：

$$\frac{\partial \mathcal{L}}{\partial x_l} = \frac{\partial \mathcal{L}}{\partial x_L} \left(I + \frac{\partial}{\partial x_l} \sum_{i=l}^{L-1} F_i(x_i)\right)$$

在 $24$ 层对称权重测试中，平直网络输入梯度萎缩至 $1.13 \times 10^{-11}$，开启恒等捷径后稳健保持在 $0.158$。
:::

括号内的加性单位项 $I$ 构筑了无衰减梯度直传通道，使百层以上深网在权重衰减下轻松保底拟合恒等映射。

## 代表性卷积骨干架构要素与视觉迁移学习

| 代表架构 | 核心结构创新 | 解决的关键瓶颈 |
| :--- | :--- | :--- |
| VGG-16 | 全网均质 $3 \times 3$ 小核串联，空间减半时通道翻倍 | 以更少参数与更多非线性层替代单层大核 |
| GoogLeNet | 多尺度并行支路前置 $1 \times 1$ 瓶颈，末端全局平均池化 | 同步捕获多尺度目标并消除全连接头参数冗余 |
| ResNet-50 | 三层 $1 \times 1 \to 3 \times 3 \to 1 \times 1$ 瓶颈配恒等跳层捷径 | 消除深层平直网络训练退化，突破百层深度极限 |
| ConvNeXt | 块首 $7 \times 7$ 逐通道大核、$C \to 4C \to C$ 倒置瓶颈与单次归一化 | 低开销获取大感受野，追平视觉自注意力模型精度 |

下游小样本场景普遍复用预训练骨干浅中层的通用边缘纹理表征，按数据规模与域偏移程度选择冻结骨干的线性探测或分层低学习率全网微调。

## 边界框交并比定义与非极大值抑制机理
<!-- 大纲 密集视觉感知与特征复用 -->

![](fig/iou_nms.svg){width=64%}

交并比以两框交集面积除以并集面积给出尺度无关的重合度基准，贯穿正负样本分配、精度评估与后处理去重。贪心非极大值抑制按类别得分降序迭代锁定局部最高分框，剔除同目标高重叠冗余框并保留相邻独立目标框。

## 贪心非极大值抑制实现与目标检测范式

::: {.并排 left=55%}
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

两类深度目标检测路线对比：

- 两阶段路线（Faster R-CNN）先由区域提议网络筛出前景候选框，再经双线性插值 RoIAlign 裁出定长特征精修。
- 单阶段路线（YOLO、RetinaNet、FCOS）在特征网格单遍密集回归，借聚焦损失 $(1 - p_t)^\gamma$ 压低海量易分背景权重。
:::

两阶段级联在复杂小目标场景定位精细，单阶段架构配合聚焦损失则在保持高帧率实时推理的同时追平了检测精度。

## 跨尺度特征金字塔分割与深层感知迁移

![](fig/fpn_unet.svg){width=64%}

特征金字塔 FPN 与对称编码解码 U-Net 通过自顶向下双倍上采样配合同尺度横向跳跃融合，同时兼顾深层强类别语义与浅层锐利像素边界。冻结权重的预训练深层特征图与跨通道内积格拉姆矩阵还可直接度量感知结构与纹理风格以驱动图像风格迁移。
