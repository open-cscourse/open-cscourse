#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // Left panel: High-dimensional saddle point escape (0..8.3, 0..6.5)
  rect((0, 0), (8.3, 6.5), radius: 0.14, fill: white, stroke: 0.8pt + ink)
  content((4.15, 6.02), anchor: "center", small[*高维鞍点与随机噪声逃逸*])

  // Positive curvature valley profile (curving up)
  bezier((1.15, 4.95), (4.15, 3.45), (2.15, 3.55), (3.35, 3.45), stroke: 1.05pt + ink)
  bezier((4.15, 3.45), (7.15, 4.95), (4.95, 3.45), (6.15, 3.55), stroke: 1.05pt + ink)
  content((2.15, 5.15), anchor: "center", tiny[正曲率轴 $lambda_1 > 0$])

  // Negative curvature ridge profile (curving down)
  bezier((2.20, 2.05), (4.15, 3.45), (2.85, 3.25), (3.60, 3.45), stroke: (paint: accent, thickness: 1.05pt, dash: "dashed"))
  bezier((4.15, 3.45), (6.45, 1.95), (4.75, 3.45), (5.75, 3.05), stroke: (paint: accent, thickness: 1.05pt, dash: "dashed"))
  content((6.10, 4.42), anchor: "center", tiny(text(fill: accent)[负曲率逃逸轴 $lambda_2 < 0$]))

  // Saddle point dot and stochastic escape trajectory
  circle((4.15, 3.45), radius: 0.11, fill: bad, stroke: none)
  content((4.15, 3.92), anchor: "center", tiny(text(fill: bad)[鞍点 $nabla L = 0$]))
  bezier((3.05, 4.30), (4.15, 3.48), (3.40, 3.72), (3.85, 3.52), stroke: 1.0pt + bad)
  bezier((4.22, 3.43), (6.20, 2.15), (4.95, 3.35), (5.55, 2.75), stroke: 1.15pt + ok_col, mark: arrow(ok_col))

  unit(draw, (0.40, 0.32), (7.90, 1.52),
    tiny[梯度虽趋近零，但海森矩阵含负特征值 \ 小批量随机噪声打破停滞并沿负曲率滑落],
    bg: grey, c: ink.lighten(25%), w: 0.7pt)

  // Right panel: Sharp vs flat minima generalization shift (8.9..17.4, 0..6.5)
  let x2 = 8.9
  rect((x2, 0), (17.4, 6.5), radius: 0.14, fill: white, stroke: 0.8pt + ink)
  content((x2 + 4.25, 6.02), anchor: "center", small[*尖锐极小值与平坦极小值泛化对比*])

  // Training loss (solid ink): sharp minimum around x=11.1, flat minimum around x=14.9
  bezier((9.45, 4.55), (11.05, 2.05), (10.55, 4.45), (10.85, 2.05), stroke: 1.1pt + ink)
  bezier((11.05, 2.05), (12.55, 4.35), (11.25, 2.05), (11.55, 4.25), stroke: 1.1pt + ink)
  bezier((12.55, 4.35), (14.85, 2.10), (13.15, 4.35), (13.65, 2.10), stroke: 1.1pt + ink)
  bezier((14.85, 2.10), (16.85, 4.25), (16.05, 2.10), (16.45, 3.85), stroke: 1.1pt + ink)

  // Shifted test loss (dashed red/bad): shifted right by +0.42
  let dx = 0.42
  bezier((9.45 + dx, 4.65), (11.05 + dx, 2.18), (10.55 + dx, 4.55), (10.85 + dx, 2.18), stroke: (paint: bad, thickness: 1.05pt, dash: "dashed"))
  bezier((11.05 + dx, 2.18), (12.55 + dx, 4.45), (11.25 + dx, 2.18), (11.55 + dx, 4.35), stroke: (paint: bad, thickness: 1.05pt, dash: "dashed"))
  bezier((12.55 + dx, 4.45), (14.85 + dx, 2.22), (13.15 + dx, 4.45), (13.65 + dx, 2.22), stroke: (paint: bad, thickness: 1.05pt, dash: "dashed"))
  bezier((14.85 + dx, 2.22), (16.55 + dx, 3.95), (15.85 + dx, 2.22), (16.25 + dx, 3.45), stroke: (paint: bad, thickness: 1.05pt, dash: "dashed"))

  // Generalization gap arrow at sharp minimum x = 11.05
  line((11.05, 2.08), (11.05, 3.82), stroke: 1.0pt + bad, mark: arrow(bad))
  content((10.95, 5.10), anchor: "center", tiny(text(fill: bad)[尖锐谷偏移敏感]))
  content((14.95, 3.05), anchor: "center", tiny(text(fill: accent)[平坦谷泛化稳健]))

  // Legend & summary box
  rect((9.30, 0.32), (17.0, 1.52), radius: 0.10, fill: accent.lighten(93%), stroke: 0.7pt + accent)
  line((9.75, 1.15), (10.45, 1.15), stroke: 1.1pt + ink)
  content((10.60, 1.15), anchor: "west", tiny[训练损失])
  line((12.75, 1.15), (13.45, 1.15), stroke: (paint: bad, thickness: 1.05pt, dash: "dashed"))
  content((13.60, 1.15), anchor: "west", tiny(text(fill: bad)[测试分布偏移损失]))
  content((13.15, 0.62), anchor: "center", tiny[平坦盆地曲率低，参数偏移下测试误差增幅极小])
})
