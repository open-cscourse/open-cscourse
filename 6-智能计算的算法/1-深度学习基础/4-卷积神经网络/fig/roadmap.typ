// 6.1.4 卷积神经网络开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 4.24
  let gap = 0.54
  let W = 3 * bw + 2 * gap  // 13.80 cm

  unit(draw, (0, 5.05), (W, 6.00),
    align(center)[*问题起点（承接 6.1.1 分类损失与 6.1.2 多层感知机反向传播）*\
      #tiny[全连接层直接展平高分辨率图像会引发参数量剧增与过拟合，同时割裂像素在二维平面上的空间邻域拓扑关联]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.05), (bw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、空间归纳偏置与基础算子], [*卷积与池化数学原理*],
      [局部感受野、权重共享与平移等变 \ 填充、步幅、空洞与计算量公式 \ 矩阵微分、深度可分离与池化层]),
    (1 * (bw + gap), [二、瓶颈驱动的网络深度演进], [*经典卷积网络架构*],
      [LeNet-5、AlexNet 与 VGG 小核堆叠 \ Inception 多尺度分支与逐点降维 \ ResNet 恒等残差与 ConvNeXt 融合]),
    (2 * (bw + gap), [三、从全局分类到密集预测], [*卷积网络的视觉应用*],
      [两阶段与单阶段目标检测范式 \ 边界框交并比与非极大值抑制 \ FCN、U-Net、FPN 与特征迁移]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([算子\ 组合], [骨干\ 迁移])
  for i in range(2) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.04, 2.88), (x_to - 0.04, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.34), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 2 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.49), anchor: "east", tiny[支撑多模态生成与底层算子加速])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*衔接 6.1.6 扩散生成骨干、6.2 视觉自注意力架构及 7.4.3 卷积核函数优化*\
      #tiny[残差捷径与跨尺度跳跃融合支撑扩散模型 U-Net 骨干，卷积数学形式则为 Im2Col 矩阵乘归约与 Winograd 加速奠定基础]],
    new: false, w: 0.85pt)
})
