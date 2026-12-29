// 边界框交并比几何面积比定义与贪心非极大值抑制去重流程。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左框：交并比 IoU 几何定义
  rect((0, 0), (7.2, 6.0), radius: 0.14, fill: white, stroke: 0.8pt + ink)
  content((3.6, 5.55), anchor: "center", small[边界框交并比 IoU 面积定义])

  rect((0.65, 2.75), (4.05, 5.00), fill: accent.lighten(90%), stroke: 1.0pt + accent)
  rect((2.25, 1.95), (5.95, 4.30), fill: bad.lighten(92%), stroke: 1.0pt + bad)
  rect((2.25, 2.75), (4.05, 4.30), fill: accent.lighten(62%), stroke: 1.0pt + ink)

  content((1.45, 4.55), anchor: "center", tiny(text(fill: accent)[框 $A$]))
  content((5.05, 2.40), anchor: "center", tiny(text(fill: bad)[框 $B$]))
  content((3.15, 3.52), anchor: "center", tiny[$A inter B$])

  unit(draw, (0.35, 0.35), (6.85, 1.55),
    tiny[$"IoU"(A, B) = "Area"(A inter B) / "Area"(A union B) in [0, 1]$],
    new: true, w: 0.75pt)

  // 右框：贪心非极大值抑制 NMS 流程
  rect((7.7, 0), (17.4, 6.0), radius: 0.14, fill: white, stroke: 0.8pt + ink)
  content((12.55, 5.55), anchor: "center", small[贪心非极大值抑制 NMS 去重流程])

  rect((8.05, 1.85), (12.45, 5.05), radius: 0.10, fill: grey.lighten(45%), stroke: 0.6pt + ink.lighten(40%))
  rect((8.30, 3.45), (10.35, 4.80), fill: none, stroke: (paint: bad, thickness: 0.8pt, dash: "dashed"))
  rect((8.65, 3.15), (10.65, 4.50), fill: none, stroke: (paint: bad, thickness: 0.8pt, dash: "dashed"))
  rect((8.45, 3.30), (10.50, 4.65), fill: accent.lighten(82%), stroke: 1.2pt + accent)
  content((9.48, 3.98), anchor: "center", tiny(text(fill: accent)[甲 0.94]))

  rect((10.45, 2.05), (12.25, 3.25), fill: ok_col.lighten(84%), stroke: 1.15pt + ok_col)
  content((11.35, 2.65), anchor: "center", tiny(text(fill: ok_col)[乙 0.88]))

  unit(draw, (12.80, 4.10), (17.05, 5.05),
    tiny[1. 得分降序排列 \ $0.94, 0.88, 0.86, 0.79$],
    bg: white, c: ink, w: 0.7pt)
  line((14.92, 4.10), (14.92, 3.82), stroke: 0.7pt + ink, mark: arrow(ink))
  unit(draw, (12.80, 2.85), (17.05, 3.80),
    tiny[2. 锁定首框 0.94 \ 剔除重叠框 0.86 与 0.79],
    bg: bad.lighten(92%), c: bad, w: 0.7pt)
  line((14.92, 2.85), (14.92, 2.57), stroke: 0.7pt + ink, mark: arrow(ink))
  unit(draw, (12.80, 1.85), (17.05, 2.55),
    tiny[3. 保留独立框乙 0.88],
    bg: ok_col.lighten(90%), c: ok_col, w: 0.7pt)

  unit(draw, (8.05, 0.35), (17.05, 1.55),
    tiny[滤除同目标高 IoU 重叠框，完整保留低重叠相邻目标框],
    bg: white, c: ink, w: 0.7pt)
})
