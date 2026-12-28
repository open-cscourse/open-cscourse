// 6.1.1 梯度下降等高线轨迹与学习率步长收敛对比图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let pw = 4.35
  let gap = 0.52
  let W = 3 * pw + 2 * gap  // 14.09 cm

  let draw_ellipses(cx, cy) = {
    for (rx, ry) in ((1.82, 0.92), (1.32, 0.66), (0.84, 0.42), (0.38, 0.19)) {
      circle((cx, cy), radius: (rx, ry), stroke: 0.55pt + ink.lighten(55%), fill: none)
    }
    circle((cx, cy), radius: 0.06, fill: okc, stroke: none)
    content((cx + 0.14, cy - 0.16), anchor: "west", tiny(text(fill: okc)[$theta^star$]))
  }

  // 面板 1 步长过小
  let x0 = 0.0
  rect((x0, 1.35), (x0 + pw, 4.95), radius: 0.10, fill: white, stroke: 0.8pt + ink.lighten(30%))
  content((x0 + pw / 2, 4.63), anchor: "center", [*步长过小（$0 < eta << 1 / L$）*])
  let c1x = x0 + 2.35
  let c1y = 2.95
  draw_ellipses(c1x, c1y)
  let pts1 = (
    (c1x - 1.65, c1y + 0.68),
    (c1x - 1.44, c1y + 0.50),
    (c1x - 1.24, c1y + 0.36),
    (c1x - 1.05, c1y + 0.25),
    (c1x - 0.87, c1y + 0.17),
    (c1x - 0.71, c1y + 0.11),
    (c1x - 0.56, c1y + 0.07),
  )
  for i in range(pts1.len() - 1) {
    line(pts1.at(i), pts1.at(i + 1), stroke: 0.9pt + accent, mark: arrow(accent))
    circle(pts1.at(i), radius: 0.045, fill: accent, stroke: none)
  }
  circle(pts1.last(), radius: 0.045, fill: accent, stroke: none)
  content((x0 + pw / 2, 1.66), anchor: "center", tiny[单调下降但前进迟缓，耗时冗长])

  // 面板 2 步长适中
  let x1 = pw + gap
  rect((x1, 1.35), (x1 + pw, 4.95), radius: 0.10, fill: accent.lighten(95%), stroke: 0.85pt + accent)
  content((x1 + pw / 2, 4.63), anchor: "center", text(fill: accent)[*步长适中（$eta approx 1 / L$）*])
  let c2x = x1 + 2.35
  let c2y = 2.95
  draw_ellipses(c2x, c2y)
  let pts2 = (
    (c2x - 1.65, c2y + 0.68),
    (c2x - 0.95, c2y - 0.24),
    (c2x - 0.44, c2y + 0.09),
    (c2x - 0.16, c2y - 0.03),
    (c2x, c2y),
  )
  for i in range(pts2.len() - 1) {
    line(pts2.at(i), pts2.at(i + 1), stroke: 0.95pt + okc, mark: arrow(okc))
    circle(pts2.at(i), radius: 0.048, fill: okc, stroke: none)
  }
  content((x1 + pw / 2, 1.66), anchor: "center", tiny(text(fill: okc)[满足平滑下降条件，快速收敛至极小点]))

  // 面板 3 步长过大
  let x2 = 2 * (pw + gap)
  rect((x2, 1.35), (x2 + pw, 4.95), radius: 0.10, fill: warn.lighten(95%), stroke: 0.85pt + warn)
  content((x2 + pw / 2, 4.63), anchor: "center", text(fill: warn)[*步长过大（$eta > 2 / lambda_"max"$）*])
  let c3x = x2 + 2.20
  let c3y = 2.95
  draw_ellipses(c3x, c3y)
  let pts3 = (
    (c3x - 0.55, c3y + 0.25),
    (c3x - 0.42, c3y - 0.36),
    (c3x - 0.28, c3y + 0.54),
    (c3x - 0.12, c3y - 0.76),
    (c3x + 0.06, c3y + 0.98),
  )
  for i in range(pts3.len() - 1) {
    line(pts3.at(i), pts3.at(i + 1), stroke: 0.95pt + warn, mark: arrow(warn))
    circle(pts3.at(i), radius: 0.048, fill: warn, stroke: none)
  }
  content((x2 + pw / 2, 1.66), anchor: "center", tiny(text(fill: warn)[沿陡峭方向反复超调震荡，目标值发散]))

  // 底部说明条
  unit(draw, (0, 0.10), (W, 1.08),
    align(center)[*曲率条件数与小批量向量化折中*\
      #tiny[椭圆长短轴曲率比 $kappa = lambda_"max" / lambda_"min"$ 越大锯齿震荡越明显；小批量 $B$ 将逐样本内积聚合成稠密矩阵乘以充分利用并行算力]],
    bg: grey.lighten(45%), w: 0.8pt)
})
