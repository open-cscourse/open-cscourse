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

  // 上半通道：ZeRO-3 + 流水线冲突
  rect((0.0, 2.52), (17.2, 4.66), radius: 5pt, fill: bad_bg, stroke: (paint: bad, thickness: 1.0pt))
  content((8.6, 4.28), text(size: 8.0pt, fill: bad)[ZeRO-3 + 流水线：微批次交替切换迫使重复全收集])

  rect((0.4, 2.76), (3.6, 3.92), radius: 4pt, fill: white, stroke: (paint: bad, thickness: 0.9pt))
  content((2.0, 3.34), align(center)[微批 1 \ #text(size: 7.2pt, fill: bad)[拉取 L1 -> 释放]])

  line((3.6, 3.34), (4.3, 3.34), stroke: (paint: bad, thickness: 1.2pt), mark: (end: ">", fill: bad))

  rect((4.3, 2.76), (7.5, 3.92), radius: 4pt, fill: white, stroke: (paint: bad, thickness: 0.9pt))
  content((5.9, 3.34), align(center)[微批 2 \ #text(size: 7.2pt, fill: bad)[重拉 L1 -> 释放]])

  line((7.5, 3.34), (8.2, 3.34), stroke: (paint: bad, thickness: 1.2pt), mark: (end: ">", fill: bad))

  rect((8.2, 2.76), (11.4, 3.92), radius: 4pt, fill: white, stroke: (paint: bad, thickness: 0.9pt))
  content((9.8, 3.34), align(center)[微批 m \ #text(size: 7.2pt, fill: bad)[第 m 次拉取 L1]])

  rect((12.0, 2.76), (16.8, 3.92), radius: 4pt, fill: bad, stroke: (paint: bad, thickness: 1.0pt))
  content((14.4, 3.34), align(center)[
    #text(fill: white)[跨机流量放大 m 倍] \
    #text(size: 7.2pt, fill: white)[AllGather 执行 m 次]
  ])

  // 下半通道：ZeRO-1 + 流水线正交配合
  rect((0.0, 0.10), (17.2, 2.24), radius: 5pt, fill: panel, stroke: (paint: accent, thickness: 1.0pt))
  content((8.6, 1.86), text(size: 8.0pt, fill: accent)[ZeRO-1 + 流水线：权重常驻片上，仅切分优化器状态])

  rect((0.4, 0.34), (3.6, 1.50), radius: 4pt, fill: accent_bg, stroke: (paint: accent, thickness: 0.9pt))
  content((2.0, 0.92), align(center)[微批 1 \ #text(size: 7.2pt, fill: accent)[直接读常驻权重]])

  line((3.6, 0.92), (4.3, 0.92), stroke: (paint: accent, thickness: 1.2pt), mark: (end: ">", fill: accent))

  rect((4.3, 0.34), (7.5, 1.50), radius: 4pt, fill: accent_bg, stroke: (paint: accent, thickness: 0.9pt))
  content((5.9, 0.92), align(center)[微批 2 至 m \ #text(size: 7.2pt, fill: accent)[零参数通信连跑]])

  line((7.5, 0.92), (8.2, 0.92), stroke: (paint: accent, thickness: 1.2pt), mark: (end: ">", fill: accent))

  rect((8.2, 0.34), (11.4, 1.50), radius: 4pt, fill: white, stroke: (paint: accent, thickness: 0.9pt))
  content((9.8, 0.92), align(center)[步末同步 \ #text(size: 7.2pt, fill: muted)[梯度归约散射 1 次]])

  rect((12.0, 0.34), (16.8, 1.50), radius: 4pt, fill: accent, stroke: (paint: accent, thickness: 1.0pt))
  content((14.4, 0.92), align(center)[
    #text(fill: white)[跨机同步仅每步 1 次] \
    #text(size: 7.2pt, fill: white)[与反向尾部计算重叠]
  ])
})
