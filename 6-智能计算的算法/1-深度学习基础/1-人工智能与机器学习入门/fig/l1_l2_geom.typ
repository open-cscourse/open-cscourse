// 6.1.1 L1 菱形稀疏约束与 L2 圆形权重衰减的等值线相切几何直观图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let pw = 6.75
  let gap = 0.60
  let W = 2 * pw + gap  // 14.10 cm

  // 左面板 L1 菱形可行域
  rect((0, 0.10), (pw, 5.55), radius: 0.10, fill: white, stroke: 0.8pt + ink.lighten(30%))
  content((pw / 2, 5.20), anchor: "center", text(fill: accent)[*$L_1$ 稀疏约束（$norm(w)_1 <= r$ 菱形可行域）*])

  let o1x = 2.60
  let o1y = 2.15
  line((0.65, o1y), (6.05, o1y), stroke: 0.75pt + ink, mark: arrow(ink))
  line((o1x, 0.95), (o1x, 4.65), stroke: 0.75pt + ink, mark: arrow(ink))
  content((6.14, o1y), anchor: "west", tiny[$w_1$])
  content((o1x - 0.16, 4.62), anchor: "east", tiny[$w_2$])

  // 菱形半径 r = 1.12 -> 上顶点 (o1x, o1y + 1.12)
  let r = 1.12
  line((o1x, o1y + r), (o1x + r, o1y), (o1x, o1y - r), (o1x - r, o1y), close: true,
    fill: accent.lighten(82%), stroke: 1.0pt + accent)
  content((o1x, o1y - 0.35), anchor: "center", tiny(text(fill: accent)[$norm(w)_1 <= r$]))

  // 无约束最优解中心 (o1x + 1.55, o1y + 1.55), 上顶点 dx = -1.55, dy = -0.43
  // 取 rx = 1.66, ry = 1.16: (1.55/1.66)^2 + (0.43/1.16)^2 = 0.872 + 0.137 = 1.009 ≈ 1
  // 最高点 y = (2.15 + 1.55) + 1.16 = 4.86 < 5.00 (完全不碰顶部标题)
  let e1x = o1x + 1.55
  let e1y = o1y + 1.55
  for s in (0.35, 0.68, 1.00) {
    circle((e1x, e1y), radius: (1.66 * s, 1.16 * s), stroke: 0.65pt + warn.lighten(20%), fill: none)
  }
  circle((e1x, e1y), radius: 0.055, fill: warn, stroke: none)
  content((e1x + 0.12, e1y + 0.04), anchor: "west", tiny(text(fill: warn)[$hat(w)_"ERM"$]))

  circle((o1x, o1y + r), radius: 0.075, fill: okc, stroke: 0.8pt + white)
  content((o1x - 0.14, o1y + r + 0.16), anchor: "east", tiny(text(fill: okc)[*$w^star_(L_1) = (0, r)$*]))

  content((pw / 2, 0.50), anchor: "center",
    tiny[菱形顶点落在坐标轴上，等值线先触碰尖角使 $w_1 = 0$])

  // 右面板 L2 圆形可行域
  let rx0 = pw + gap
  rect((rx0, 0.10), (W, 5.55), radius: 0.10, fill: white, stroke: 0.8pt + ink.lighten(30%))
  content((rx0 + pw / 2, 5.20), anchor: "center", text(fill: accent)[*$L_2$ 权重衰减（$norm(w)_2 <= r$ 圆形可行域）*])

  let o2x = rx0 + 2.60
  let o2y = 2.15
  line((rx0 + 0.65, o2y), (rx0 + 6.05, o2y), stroke: 0.75pt + ink, mark: arrow(ink))
  line((o2x, 0.95), (o2x, 4.65), stroke: 0.75pt + ink, mark: arrow(ink))
  content((rx0 + 6.14, o2y), anchor: "west", tiny[$w_1$])
  content((o2x - 0.16, 4.62), anchor: "east", tiny[$w_2$])

  circle((o2x, o2y), radius: r, fill: accent.lighten(82%), stroke: 1.0pt + accent)
  content((o2x, o2y - 0.35), anchor: "center", tiny(text(fill: accent)[$norm(w)_2 <= r$]))

  let e2x = o2x + 1.55
  let e2y = o2y + 1.55
  // 切点约在 (o2x + 0.68, o2y + 0.89): 0.68^2 + 0.89^2 = 0.462 + 0.792 = 1.254 ≈ 1.12^2
  // dx = 0.87, dy = 0.66; 对 rx = 1.66, ry = 1.16: sqrt((0.87/1.66)^2 + (0.66/1.16)^2) = sqrt(0.275 + 0.324) = 0.774
  for s in (0.34, 0.56, 0.774) {
    circle((e2x, e2y), radius: (1.66 * s, 1.16 * s), stroke: 0.65pt + warn.lighten(20%), fill: none)
  }
  circle((e2x, e2y), radius: 0.055, fill: warn, stroke: none)
  content((e2x + 0.12, e2y + 0.04), anchor: "west", tiny(text(fill: warn)[$hat(w)_"ERM"$]))

  let tx = o2x + 0.68
  let ty = o2y + 0.89
  circle((tx, ty), radius: 0.075, fill: okc, stroke: 0.8pt + white)
  content((tx + 0.34, ty - 0.24), anchor: "west", tiny(text(fill: okc)[*$w^star_(L_2)$（双维非零）*]))

  content((rx0 + pw / 2, 0.50), anchor: "center",
    tiny[圆周光滑无尖角，切点偏离坐标轴，各维权重按比例收缩])
})
