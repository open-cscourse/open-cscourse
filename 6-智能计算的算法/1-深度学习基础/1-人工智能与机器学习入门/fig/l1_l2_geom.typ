// 6.1.1 L1 菱形角点稀疏截断对比 L2 圆形等值线权重衰减的几何交点。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *
  let pw = 8.45
  let gap = 0.70
  let W = 2 * pw + gap  // 17.60

  // 左面板：L1 菱形可行域
  rect((0, 0), (pw, 6.8), radius: 0.14, fill: white, stroke: 0.8pt + ink.lighten(30%))
  content((pw / 2, 6.36), anchor: "center", text(fill: accent)[*$L_1$ 菱形可行域（角点稀疏截断）*])

  let o1x = 3.55
  let o1y = 2.05
  let r = 1.38
  line((1.10, o1y), (7.35, o1y), stroke: 0.75pt + ink, mark: arrow(ink))
  line((o1x, 0.50), (o1x, 5.85), stroke: 0.75pt + ink, mark: arrow(ink))
  content((7.50, o1y), anchor: "west", tiny[$w_1$])
  content((o1x - 0.18, 5.85), anchor: "east", tiny[$w_2$])

  line((o1x, o1y + r), (o1x + r, o1y), (o1x, o1y - r), (o1x - r, o1y), close: true,
    fill: accent.lighten(85%), stroke: 1.05pt + accent)
  // 可行域标签置于左下空白区，绝不挤入菱形内部
  content((1.95, 1.15), anchor: "center", tiny(text(fill: accent)[$norm(w)_1 <= r$]))

  // 无约束极小点 (o1x + 1.05, o1y + 2.55)，等值线精确首切于上顶点 (o1x, o1y + 1.38)
  let e1x = o1x + 1.05
  let e1y = o1y + 2.55
  for s in (0.56, 0.78, 1.00) {
    circle((e1x, e1y), radius: (1.805 * s, 1.337 * s), stroke: 0.65pt + bad.lighten(20%), fill: none)
  }
  circle((e1x, e1y), radius: 0.065, fill: bad, stroke: none)
  content((e1x, e1y + 0.13), anchor: "south", tiny(text(fill: bad)[$hat(w)_"ERM"$]))

  circle((o1x, o1y + r), radius: 0.085, fill: okc, stroke: 0.8pt + white)
  content((o1x - 0.20, o1y + r + 0.18), anchor: "east",
    tiny(text(fill: okc)[*$w^star_(L_1) = (0, r)$*]))

  content((pw / 2, 0.28), anchor: "center",
    tiny[尖角落在坐标轴，首切点将冗余维 $w_1$ 精确截断为 $0$])

  // 右面板：L2 圆形可行域
  let rx0 = pw + gap
  rect((rx0, 0), (W, 6.8), radius: 0.14, fill: white, stroke: 0.8pt + ink.lighten(30%))
  content((rx0 + pw / 2, 6.36), anchor: "center", text(fill: accent)[*$L_2$ 圆形可行域（平滑比例衰减）*])

  let o2x = rx0 + 3.55
  let o2y = 2.05
  line((rx0 + 1.10, o2y), (rx0 + 7.35, o2y), stroke: 0.75pt + ink, mark: arrow(ink))
  line((o2x, 0.50), (o2x, 5.85), stroke: 0.75pt + ink, mark: arrow(ink))
  content((rx0 + 7.50, o2y), anchor: "west", tiny[$w_1$])
  content((o2x - 0.18, 5.85), anchor: "east", tiny[$w_2$])

  circle((o2x, o2y), radius: r, fill: accent.lighten(85%), stroke: 1.05pt + accent)
  content((rx0 + 1.95, 1.15), anchor: "center", tiny(text(fill: accent)[$norm(w)_2 <= r$]))

  let e2x = o2x + 1.05
  let e2y = o2y + 2.55
  // 同一椭圆族与半径 1.38 圆精确相切于 (o2x + 0.388, o2y + 1.324)
  for s in (0.56, 0.77, 0.985) {
    circle((e2x, e2y), radius: (1.805 * s, 1.337 * s), stroke: 0.65pt + bad.lighten(20%), fill: none)
  }
  circle((e2x, e2y), radius: 0.065, fill: bad, stroke: none)
  content((e2x, e2y + 0.13), anchor: "south", tiny(text(fill: bad)[$hat(w)_"ERM"$]))

  let tx = o2x + 0.39
  let ty = o2y + 1.32
  circle((tx, ty), radius: 0.085, fill: okc, stroke: 0.8pt + white)
  content((tx + 0.45, ty - 0.25), anchor: "west",
    tiny(text(fill: okc)[*$w^star_(L_2)$（双维非零）*]))

  content((rx0 + pw / 2, 0.28), anchor: "center",
    tiny[圆周处处光滑，切点偏离坐标轴，各维权重按比例收缩])
})
