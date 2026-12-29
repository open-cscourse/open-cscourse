#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  content((8.2, 5.05), small[传统光栅扫描将二维词元展平逐个串行解码])
  card(draw, (0.0, 3.15), (4.3, 4.65), [光栅展平网格\ #small[$16 times 16$ 共 256 词元]], sc: grey-s, fc: grey-f)
  card(draw, (5.1, 3.15), (10.5, 4.65), [逐词元单步预测\ #small[每步仅出 1 个位置]], sc: orange-s, fc: orange-f)
  card(draw, (11.3, 3.15), (16.4, 4.65), [串行运行 256 步\ #small[并行算力闲置]], sc: orange-s, fc: orange-f)

  line((4.3, 3.9), (5.1, 3.9), stroke: 0.85pt + orange-s, mark: arrow(orange-s))
  line((10.5, 3.9), (11.3, 3.9), stroke: 0.85pt + orange-s, mark: arrow(orange-s))

  content((8.2, 2.35), small[视觉自回归按尺度由粗到细并行生成并复用键值缓存])
  card(draw, (0.0, 0.45), (3.3, 1.95), [尺度 1 起始\ #small[$1 times 1$ 词元]], sc: blue-s, fc: blue-f)
  card(draw, (4.0, 0.45), (7.5, 1.95), [中间尺度递进\ #small[$4 times 4$ 整图并行]], sc: blue-s, fc: blue-f)
  card(draw, (8.2, 0.45), (11.8, 1.95), [目标尺度定稿\ #small[$16 times 16$ 整图并行]], sc: blue-s, fc: blue-f)
  card(draw, (12.5, 0.45), (16.4, 1.95), [约 10 步完成\ #small[跨尺度复用缓存]], sc: green-s, fc: green-f)

  line((3.3, 1.2), (4.0, 1.2), stroke: 0.85pt + blue-s, mark: arrow(blue-s))
  line((7.5, 1.2), (8.2, 1.2), stroke: 0.85pt + blue-s, mark: arrow(blue-s))
  line((11.8, 1.2), (12.5, 1.2), stroke: 0.85pt + green-s, mark: arrow(green-s))
})
