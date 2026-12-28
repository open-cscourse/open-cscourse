// 7.4.1 算子优化基础与数据布局开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 4.20
  let gap = 0.66
  let W = 3 * bw + 2 * gap  // 13.92 cm

  unit(draw, (0, 5.15), (W, 6.18),
    align(center)[*问题起点（承接第 5 章 GPU 编程、7.1 加速器架构与 7.3.5 代码生成边界）*\
      #small[硬件峰值算力与显存带宽差距悬殊，7.4 按稳定算子类别组织，本小节先确立共用的性能标尺与布局语言]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.15), (bw / 2, 4.50), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、确立性能标尺与路线], [*屋顶线与算子开发选型*],
      [算术强度与机器平衡拐点 \ 访存受限与计算受限分野 \ 调库、编译与手写选型准则]),
    (1 * (bw + gap), [二、局部性与流水重叠], [*数据局部性与延迟隐藏*],
      [重用距离与循环分块边界 \ 可分离滤波片上融合分析 \ 硬件张量化与乒乓双缓冲]),
    (2 * (bw + gap), [三、统一静态存储排布], [*特征图排布与布局代数*],
      [NCHW、NHWC 与分形排布 \ 层次化形状步长元组复合 \ 共享内存异或交错零冲突]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.28), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.85), (x + bw, 4.02),
      align(center)[#text(fill: accent)[#title] \ #v(4pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([指明主攻\ 优化方向], [提出连续与\ 无冲突约束])
  for i in range(2) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.04, 2.94), (x_to - 0.04, 2.94), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.44), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  for i in range(3) {
    let xc = i * (bw + gap) + bw / 2
    line((xc, 1.85), (xc, 1.25), stroke: 0.8pt + ink, mark: arrow(ink))
  }

  unit(draw, (0, 0.10), (W, 1.22),
    align(center)[*贯穿 7.4.2 至 7.4.8 全部具体算子与工业算子库交付*\
      #small[统一支撑后续矩阵乘、卷积、归约融合、块级编程语言、分块注意力、稀疏混合专家与异构厂商算子库]],
    new: false, w: 0.85pt)
})
