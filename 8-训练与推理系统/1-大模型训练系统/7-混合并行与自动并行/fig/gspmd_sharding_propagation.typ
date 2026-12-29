#import "@preview/cetz:0.5.3": canvas, draw

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let accent_bg = rgb("#E6F4F6")
#let bad_bg = rgb("#FFF0F0")
#let panel = rgb("#F8FAFC")
#let muted = rgb("#475569")

#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#canvas(length: 0.78cm, {
  import draw: *

  // 顶行：两个人工稀疏标注的权重张量
  rect((3.1, 3.50), (6.5, 4.90), radius: 4pt, fill: accent, stroke: (paint: accent, thickness: 1.1pt))
  content((4.8, 4.20), align(center)[
    #text(fill: white)[人工标 W1] \
    #text(size: 7.4pt, fill: white)[(R, S1) 列切]
  ])

  rect((9.6, 3.50), (13.0, 4.90), radius: 4pt, fill: accent, stroke: (paint: accent, thickness: 1.1pt))
  content((11.3, 4.20), align(center)[
    #text(fill: white)[人工标 W2] \
    #text(size: 7.4pt, fill: white)[(R, S0) 行切]
  ])

  // 主干数据流：输入 X -> MatMul 1 -> 隐层 H (含 GeLU) -> MatMul 2 -> AllReduce -> 输出 Y
  rect((0.0, 1.35), (2.7, 2.95), radius: 4pt, fill: accent, stroke: (paint: accent, thickness: 1.1pt))
  content((1.35, 2.15), align(center)[
    #text(fill: white)[人工标 X] \
    #text(size: 7.4pt, fill: white)[(S0, R)]
  ])

  line((2.7, 2.15), (3.4, 2.15), stroke: (paint: ink, thickness: 1.2pt), mark: (end: ">", fill: ink))
  line((4.8, 3.50), (4.8, 2.95), stroke: (paint: accent, thickness: 1.2pt), mark: (end: ">", fill: accent))

  rect((3.4, 1.35), (6.2, 2.95), radius: 4pt, fill: panel, stroke: (paint: ink, thickness: 0.9pt))
  content((4.8, 2.15), align(center)[
    MatMul 1 \
    #text(size: 7.3pt, fill: muted)[收缩维未切]
  ])

  line((6.2, 2.15), (6.8, 2.15), stroke: (paint: accent, thickness: 1.2pt), mark: (end: ">", fill: accent))

  rect((6.8, 1.35), (9.4, 2.95), radius: 4pt, fill: accent_bg, stroke: (paint: accent, thickness: 1.0pt, dash: "dashed"))
  content((8.1, 2.15), align(center)[
    推导 H / GeLU \
    #text(size: 7.3pt, fill: accent)[(S0, S1)]
  ])

  line((9.4, 2.15), (10.0, 2.15), stroke: (paint: accent, thickness: 1.2pt), mark: (end: ">", fill: accent))
  line((11.3, 3.50), (11.3, 2.95), stroke: (paint: accent, thickness: 1.2pt), mark: (end: ">", fill: accent))

  rect((10.0, 1.35), (12.6, 2.95), radius: 4pt, fill: panel, stroke: (paint: ink, thickness: 0.9pt))
  content((11.3, 2.15), align(center)[
    MatMul 2 \
    #text(size: 7.3pt, fill: muted)[收缩维双切]
  ])

  line((12.6, 2.15), (13.2, 2.15), stroke: (paint: bad, thickness: 1.3pt), mark: (end: ">", fill: bad))

  rect((13.2, 1.35), (17.0, 2.95), radius: 4pt, fill: bad_bg, stroke: (paint: bad, thickness: 1.0pt))
  content((15.1, 2.15), align(center)[
    插入 AllReduce \
    #text(size: 7.3pt, fill: bad)[输出 Y: (S0, R)]
  ])

  // 底部图例条
  rect((0.0, 0.1), (17.0, 0.95), radius: 4pt, fill: panel, stroke: (paint: muted, thickness: 0.7pt))
  content((8.5, 0.525), text(size: 7.6pt, fill: ink)[仅对 3 个边界张量加切分注解，编译器沿图自动传播中间布局并补齐最小集合通信])
})
