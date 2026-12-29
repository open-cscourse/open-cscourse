// Fig 5: Clock tree synthesis symmetric H-tree, useful skew and OCV
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // Left panel: Symmetric H-Tree CTS
  rect((0.2, 0.3), (7.6, 6.7), radius: 0.14, fill: grey.lighten(55%), stroke: 0.8pt + accent)
  content((3.9, 6.22), anchor: "center", [对称 H 树时钟树综合 (CTS)])

  rect((0.65, 2.05), (7.15, 5.75), radius: 0.08, fill: white, stroke: 0.7pt + ink.lighten(40%))
  // Geometric H-tree
  line((2.15, 3.90), (5.65, 3.90), stroke: 1.5pt + accent)
  line((2.15, 2.95), (2.15, 4.85), stroke: 1.2pt + accent)
  line((5.65, 2.95), (5.65, 4.85), stroke: 1.2pt + accent)

  for cy in (2.95, 4.85) {
    line((1.35, cy), (2.95, cy), stroke: 0.95pt + accent)
    line((4.85, cy), (6.45, cy), stroke: 0.95pt + accent)
    for cx in (1.35, 2.95, 4.85, 6.45) {
      line((cx, cy - 0.38), (cx, cy + 0.38), stroke: 0.8pt + accent)
      rect((cx - 0.14, cy + 0.38), (cx + 0.14, cy + 0.64), fill: okcol.lighten(80%), stroke: 0.65pt + okcol)
      rect((cx - 0.14, cy - 0.64), (cx + 0.14, cy - 0.38), fill: okcol.lighten(80%), stroke: 0.65pt + okcol)
    }
  }
  box_node(draw, (3.35, 3.55), (4.45, 4.25), tiny[`CLK`], bg: accent.lighten(85%), c: accent)

  box_node(draw, (0.60, 0.55), (7.20, 1.85),
    small[等长几何分支与多级对称缓冲\ 对齐全部叶节点触发器延迟], bg: white, c: accent)

  // Right panel: Useful Skew & OCV
  rect((8.0, 0.3), (16.9, 6.7), radius: 0.14, fill: grey.lighten(55%), stroke: 0.8pt + ink.lighten(30%))
  content((12.45, 6.22), anchor: "center", [有用正偏斜借时与片上工艺变异 OCV])

  // Launch FF -> Long Comb -> Capture FF
  box_node(draw, (8.35, 4.35), (9.85, 5.55), tiny[发射\ `FF1`], bg: white, c: ink)
  line((9.85, 4.95), (10.45, 4.95), stroke: 0.8pt + bad, mark: arrow(bad))
  box_node(draw, (10.45, 4.35), (14.45, 5.55),
    small[关键组合长路径 430 ps], bg: bad.lighten(90%), c: bad)
  line((14.45, 4.95), (15.05, 4.95), stroke: 0.8pt + bad, mark: arrow(bad))
  box_node(draw, (15.05, 4.35), (16.55, 5.55), tiny[捕获\ `FF2`], bg: white, c: ink)

  // Clock paths with intentional skew buffer
  line((8.5, 3.15), (9.1, 3.15), (9.1, 4.35), stroke: 0.8pt + accent, mark: arrow(accent))
  line((9.1, 3.15), (10.75, 3.15), stroke: 0.8pt + accent, mark: arrow(accent))
  box_node(draw, (10.75, 2.65), (15.15, 3.65),
    tiny[时钟延迟 $+delta_"skew"$ (+30 ps)], bg: okcol.lighten(88%), c: okcol)
  line((15.15, 3.15), (15.8, 3.15), (15.8, 4.35), stroke: 0.8pt + okcol, mark: arrow(okcol))

  box_node(draw, (8.35, 0.60), (16.55, 2.38),
    small[正偏斜拓宽建立周期，同时抬高短路径保持门槛\ 片上工艺变异 OCV 对发射与捕获路径乘早晚降额系数],
    bg: white, c: ink)
})
