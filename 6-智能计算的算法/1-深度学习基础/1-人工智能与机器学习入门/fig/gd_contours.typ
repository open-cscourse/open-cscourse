// 6.1.1 梯度下降学习率步长在损失等高线上的慢收敛、平滑下降与震荡发散轨迹。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *
  let pw = 5.45
  let gap = 0.62

  let draw_ellipses(cx, cy) = {
    for (rx, ry) in ((2.15, 1.12), (1.56, 0.81), (0.98, 0.51), (0.44, 0.23)) {
      circle((cx, cy), radius: (rx, ry), stroke: 0.55pt + ink.lighten(55%), fill: none)
    }
    circle((cx, cy), radius: 0.07, fill: okc, stroke: none)
    content((cx + 0.16, cy - 0.18), anchor: "west", tiny(text(fill: okc)[$theta^star$]))
  }

  // 面板 1：步长过小
  let x0 = 0.0
  rect((x0, 0), (x0 + pw, 5.4), radius: 0.14, fill: white, stroke: 0.8pt + ink.lighten(30%))
  content((x0 + pw / 2, 4.95), anchor: "center", [*步长过小（$0 < eta << 1 / L$）*])
  let c1x = x0 + 2.85
  let c1y = 2.75
  draw_ellipses(c1x, c1y)
  let pts1 = (
    (c1x - 1.95, c1y + 0.82),
    (c1x - 1.68, c1y + 0.60),
    (c1x - 1.43, c1y + 0.43),
    (c1x - 1.20, c1y + 0.30),
    (c1x - 0.99, c1y + 0.20),
    (c1x - 0.80, c1y + 0.13),
    (c1x - 0.63, c1y + 0.08),
  )
  for i in range(pts1.len() - 1) {
    line(pts1.at(i), pts1.at(i + 1), stroke: 0.9pt + accent, mark: arrow(accent))
    circle(pts1.at(i), radius: 0.05, fill: accent, stroke: none)
  }
  circle(pts1.last(), radius: 0.05, fill: accent, stroke: none)
  content((x0 + pw / 2, 0.50), anchor: "center", tiny[单调下降但推进极慢])

  // 面板 2：步长适中
  let x1 = pw + gap
  rect((x1, 0), (x1 + pw, 5.4), radius: 0.14, fill: accent.lighten(95%), stroke: 0.85pt + accent)
  content((x1 + pw / 2, 4.95), anchor: "center", text(fill: accent)[*步长适中（$eta approx 1 / L$）*])
  let c2x = x1 + 2.85
  let c2y = 2.75
  draw_ellipses(c2x, c2y)
  let pts2 = (
    (c2x - 1.95, c2y + 0.82),
    (c2x - 1.12, c2y - 0.28),
    (c2x - 0.52, c2y + 0.11),
    (c2x - 0.18, c2y - 0.04),
    (c2x, c2y),
  )
  for i in range(pts2.len() - 1) {
    line(pts2.at(i), pts2.at(i + 1), stroke: 0.95pt + okc, mark: arrow(okc))
    circle(pts2.at(i), radius: 0.055, fill: okc, stroke: none)
  }
  content((x1 + pw / 2, 0.50), anchor: "center", tiny(text(fill: okc)[平滑稳定收敛至极小点]))

  // 面板 3：步长越界
  let x2 = 2 * (pw + gap)
  rect((x2, 0), (x2 + pw, 5.4), radius: 0.14, fill: bad.lighten(95%), stroke: 0.85pt + bad)
  content((x2 + pw / 2, 4.95), anchor: "center", text(fill: bad)[*步长越界（$eta > 2 / lambda_"max"$）*])
  let c3x = x2 + 2.72
  let c3y = 2.75
  draw_ellipses(c3x, c3y)
  let pts3 = (
    (c3x - 0.65, c3y + 0.30),
    (c3x - 0.48, c3y - 0.44),
    (c3x - 0.30, c3y + 0.66),
    (c3x - 0.10, c3y - 0.92),
    (c3x + 0.10, c3y + 1.18),
  )
  for i in range(pts3.len() - 1) {
    line(pts3.at(i), pts3.at(i + 1), stroke: 0.95pt + bad, mark: arrow(bad))
    circle(pts3.at(i), radius: 0.055, fill: bad, stroke: none)
  }
  content((x2 + pw / 2, 0.50), anchor: "center", tiny(text(fill: bad)[沿短轴陡坡反复超调发散]))
})
