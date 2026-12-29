#import "@preview/cetz:0.5.3"

#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: rgb("#1F2D3A"))

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let accent-bg = rgb("#E6F4F7")
#let soft-bg = rgb("#F4F6F8")
#let bad-bg = rgb("#FFF0F0")
#let muted = rgb("#52606D")

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  rect((0, 1.30), (2.35, 3.00), radius: 3pt, fill: soft-bg, stroke: 0.8pt + ink)
  content((1.175, 2.38), align(center)[输入 $X$\ 复制 $(b s, h)$])
  content((1.175, 1.56), text(size: 7.3pt, fill: muted)[算子 $f$ 入口])

  rect((3.2, 2.32), (13.3, 3.88), radius: 4pt, fill: rgb("#FAFCFD"), stroke: (paint: accent, thickness: 0.7pt, dash: "dashed"))
  content((4.05, 3.66), text(size: 7.3pt, fill: accent)[设备 0])

  rect((3.2, 0.42), (13.3, 1.98), radius: 4pt, fill: rgb("#FAFCFD"), stroke: (paint: accent, thickness: 0.7pt, dash: "dashed"))
  content((4.05, 1.76), text(size: 7.3pt, fill: accent)[设备 1])

  rect((3.6, 2.48), (6.3, 3.46), radius: 3pt, fill: accent-bg, stroke: 0.8pt + accent)
  content((4.95, 2.97), align(center)[列切 $W_(1,0)$\ $(h, 4h\/T)$])

  rect((6.95, 2.48), (9.55, 3.46), radius: 3pt, fill: white, stroke: 0.8pt + accent)
  content((8.25, 2.97), align(center)[逐元素 GeLU\ 零中间通信])

  rect((10.2, 2.48), (12.9, 3.46), radius: 3pt, fill: accent-bg, stroke: 0.8pt + accent)
  content((11.55, 2.97), align(center)[行切 $W_(2,0)$\ 部分和 $Z_0$])

  rect((3.6, 0.58), (6.3, 1.56), radius: 3pt, fill: accent-bg, stroke: 0.8pt + accent)
  content((4.95, 1.07), align(center)[列切 $W_(1,1)$\ $(h, 4h\/T)$])

  rect((6.95, 0.58), (9.55, 1.56), radius: 3pt, fill: white, stroke: 0.8pt + accent)
  content((8.25, 1.07), align(center)[逐元素 GeLU\ 零中间通信])

  rect((10.2, 0.58), (12.9, 1.56), radius: 3pt, fill: accent-bg, stroke: 0.8pt + accent)
  content((11.55, 1.07), align(center)[行切 $W_(2,1)$\ 部分和 $Z_1$])

  rect((14.1, 1.30), (17.2, 3.00), radius: 3pt, fill: bad-bg, stroke: 0.9pt + bad)
  content((15.65, 2.36), align(center)[算子 $g$ 全归约\ $Z = Z_0 + Z_1$])
  content((15.65, 1.56), text(size: 7.3pt, fill: bad)[恢复 $(b s, h)$])

  line((2.35, 2.52), (3.6, 2.97), stroke: 0.8pt + ink, mark: (end: ">", size: 0.15))
  line((2.35, 1.78), (3.6, 1.07), stroke: 0.8pt + ink, mark: (end: ">", size: 0.15))

  line((6.3, 2.97), (6.95, 2.97), stroke: 0.8pt + accent, mark: (end: ">", size: 0.15))
  line((9.55, 2.97), (10.2, 2.97), stroke: 0.8pt + accent, mark: (end: ">", size: 0.15))

  line((6.3, 1.07), (6.95, 1.07), stroke: 0.8pt + accent, mark: (end: ">", size: 0.15))
  line((9.55, 1.07), (10.2, 1.07), stroke: 0.8pt + accent, mark: (end: ">", size: 0.15))

  line((12.9, 2.97), (14.1, 2.52), stroke: 0.85pt + bad, mark: (end: ">", size: 0.15))
  line((12.9, 1.07), (14.1, 1.78), stroke: 0.85pt + bad, mark: (end: ">", size: 0.15))

  rect((0.0, -0.32), (17.2, 0.22), radius: 3pt, fill: bad-bg, stroke: 0.6pt + bad)
  content((8.6, -0.05), text(size: 7.5pt, fill: bad)[反例：若先按行切再按列切，由于 $"GeLU"(A + B) != "GeLU"(A) + "GeLU"(B)$，非线性前必须多做一次全归约])
})
