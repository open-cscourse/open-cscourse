// 6.1.3 优化器开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 4.30
  let gap = 0.65
  let W = 3 * bw + 2 * gap  // 14.20 cm

  unit(draw, (0, 5.10), (W, 6.08),
    align(center)[*问题起点（承接 6.1.1 小批量梯度下降与 6.1.2 反向传播）*\
      #small[高维损失面各方向曲率悬殊且梯度含随机噪声，如何在显存与算力预算内快速稳定收敛并跨规模迁移超参数]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.10), (bw / 2, 4.46), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、克服病态曲率], [*动量与自适应学习率*],
      [狭长峡谷条件数与横向震荡 \ 经典动量与 Nesterov 前瞻阻尼 \ AdaGrad、RMSProp 与 Adam \ 解耦衰减 AdamW 与状态显存账本]),
    (1 * (bw + gap), [二、升维空间几何], [*预条件与矩阵优化器*],
      [牛顿法与自然梯度曲率白化 \ 二阶矩阵存储与求逆复杂度墙 \ 克罗内克积近似 K-FAC 与 Shampoo \ 牛顿—舒尔茨正交化与 Muon]),
    (2 * (bw + gap), [三、驾驭并行规模], [*批大小与超参数缩放*],
      [梯度噪声尺度与临界批大小 \ 线性与平方根学习率缩放法则 \ 线性预热防失准与余弦退火 \ 最大更新参数化零样本跨规模迁移]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.24), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.76), (x + bw, 4.00),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([矩阵\ 升维], [规模\ 扩展])
  for i in range(2) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.04, 2.88), (x_to - 0.04, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.36), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 2 * (bw + gap) + bw / 2
  line((x_last, 1.76), (x_last, 1.16), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.16, 1.46), anchor: "east", tiny[框定并行上限与显存开销])

  unit(draw, (0, 0.08), (W, 1.14),
    align(center)[*衔接 6.2.2 预训练缩放定律与 8.1.3—8.1.4 分布式训练系统*\
      #small[临界批大小界定数据并行最大有效加速卡数，单参数 16 字节优化器状态账本直接催生分布式显存分片]],
    new: false, w: 0.85pt)
})
