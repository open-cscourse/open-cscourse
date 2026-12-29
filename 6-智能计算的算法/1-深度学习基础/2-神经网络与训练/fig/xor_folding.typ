#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // Left: original input space
  rect((0.0, 0.3), (5.8, 6.5), radius: 0.14, fill: grey.lighten(55%), stroke: 0.8pt + ink.lighten(20%))
  content((2.9, 6.05), anchor: "center", [原始输入空间 $(x_1, x_2)$])

  line((1.1, 1.9), (4.8, 1.9), stroke: 0.8pt + ink, mark: arrow(ink))
  line((1.1, 1.9), (1.1, 5.2), stroke: 0.8pt + ink, mark: arrow(ink))
  content((5.0, 1.9), anchor: "west", small[$x_1$])
  content((1.1, 5.35), anchor: "south", small[$x_2$])

  circle((1.5, 2.3), radius: 0.16, fill: white, stroke: 1.1pt + ink)
  content((1.65, 1.55), anchor: "center", tiny[$(0,0)$ 负])
  circle((4.1, 4.6), radius: 0.16, fill: white, stroke: 1.1pt + ink)
  content((4.1, 5.05), anchor: "center", tiny[$(1,1)$ 负])
  circle((4.1, 2.3), radius: 0.16, fill: bad, stroke: 1.1pt + bad)
  content((4.1, 1.55), anchor: "center", tiny(text(fill: bad)[$(1,0)$ 正]))
  circle((1.5, 4.6), radius: 0.16, fill: bad, stroke: 1.1pt + bad)
  content((1.85, 5.05), anchor: "center", tiny(text(fill: bad)[$(0,1)$ 正]))

  content((2.9, 0.78), anchor: "center", small[对角交错，单直线不可分])

  // Middle: hidden ReLU mapping
  line((5.85, 3.4), (6.45, 3.4), stroke: 1.0pt + accent, mark: arrow(accent))
  box-node(draw, (6.5, 2.0), (11.3, 4.8),
    small[隐藏层 ReLU 折叠映射\ $h_1 = max(0, x_1 + x_2)$\ $h_2 = max(0, x_1 + x_2 - 1)$],
    bg: accent.lighten(92%), c: accent, w: 0.9pt)
  line((11.35, 3.4), (11.95, 3.4), stroke: 1.0pt + accent, mark: arrow(accent))

  // Right: folded hidden representation space
  rect((12.0, 0.3), (17.8, 6.5), radius: 0.14, fill: accent.lighten(96%), stroke: 0.85pt + accent)
  content((14.9, 6.05), anchor: "center", text(fill: accent)[隐藏特征空间 $(h_1, h_2)$])

  line((12.95, 2.25), (16.95, 2.25), stroke: 0.8pt + ink, mark: arrow(ink))
  line((13.35, 1.85), (13.35, 5.2), stroke: 0.8pt + ink, mark: arrow(ink))
  content((17.12, 2.25), anchor: "west", small[$h_1$])
  content((13.35, 5.35), anchor: "south", small[$h_2$])

  // Exact decision boundary h1 - 2*h2 = 0.5 separating {(0,0),(2,1)} from {(1,0)}
  line((13.85, 2.05), (16.75, 4.18), stroke: (paint: accent, thickness: 1.15pt, dash: "dashed"))
  content((14.65, 3.72), anchor: "center", tiny(text(fill: accent)[分界线]))

  circle((13.35, 2.25), radius: 0.16, fill: white, stroke: 1.1pt + ink)
  content((12.88, 2.65), anchor: "center", tiny[$(0,0)$])
  circle((14.80, 2.25), radius: 0.19, fill: bad, stroke: 1.1pt + bad)
  content((15.45, 1.58), anchor: "center", tiny(text(fill: bad)[正类重合 $(1,0)$]))
  circle((16.25, 4.45), radius: 0.16, fill: white, stroke: 1.1pt + ink)
  content((16.20, 4.92), anchor: "center", tiny[$(2,1)$])

  content((14.9, 0.78), anchor: "center", small[输出层 $hat(y) = h_1 - 2 h_2$ 线性切开])
})
