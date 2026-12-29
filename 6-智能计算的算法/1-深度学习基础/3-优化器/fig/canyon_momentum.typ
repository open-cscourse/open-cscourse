#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // Left panel: canyon contours & trajectories (0..10.4, 0..6.8)
  rect((0, 0), (10.4, 6.8), radius: 0.14, fill: white, stroke: 0.8pt + ink)
  content((5.2, 6.28), anchor: "center", small[*病态曲率狭长峡谷等高线（条件数 $kappa = 100$）*])

  let cx = 6.0
  let cy = 3.65

  // Concentric ellipses inside x: 2.0..10.0, y: 2.15..5.15
  for (rx, ry) in ((3.80, 1.48), (2.85, 1.10), (1.92, 0.73), (0.98, 0.36)) {
    circle((cx, cy), radius: (rx, ry), stroke: (paint: ink.lighten(55%), thickness: 0.6pt, dash: "dashed"), fill: none)
  }

  line((1.1, cy), (9.95, cy), stroke: 0.55pt + ink.lighten(45%), mark: arrow(ink.lighten(45%)))
  line((cx, 1.85), (cx, 5.55), stroke: 0.55pt + ink.lighten(45%), mark: arrow(ink.lighten(45%)))
  content((9.75, cy + 0.32), anchor: "center", tiny[$x$])
  content((cx + 0.32, 5.48), anchor: "center", tiny[$y$])

  // Start point and valley floor minimum (no text crossing ellipses)
  let sx = 2.65
  let sy = 4.62
  circle((sx, sy), radius: 0.09, fill: ink, stroke: none)
  circle((cx, cy), radius: 0.10, fill: ok_col, stroke: none)

  // Naive SGD zigzag trajectory
  let sgd_pts = (
    (2.65, 4.62), (2.86, 2.72), (3.07, 4.48), (3.27, 2.86),
    (3.46, 4.34), (3.65, 2.98), (3.83, 4.22), (4.00, 3.10),
    (4.17, 4.12), (4.33, 3.20)
  )
  line(..sgd_pts, stroke: 1.05pt + bad, mark: arrow(bad))

  // Momentum damped acceleration trajectory
  bezier((2.65, 4.62), (4.15, 3.25), (3.05, 3.05), (3.65, 3.12), stroke: 1.15pt + accent)
  bezier((4.15, 3.25), (5.88, 3.63), (4.68, 3.36), (5.25, 3.74), stroke: 1.15pt + accent, mark: arrow(accent))

  // Clean bottom legend strip outside all ellipses (y: 0.30..1.40)
  rect((0.40, 0.32), (10.0, 1.36), radius: 0.10, fill: grey, stroke: 0.6pt + ink.lighten(45%))
  line((0.65, 0.84), (1.30, 0.84), stroke: 1.1pt + bad, mark: arrow(bad))
  content((1.42, 0.84), anchor: "west", tiny(text(fill: bad)[普通 SGD 跨谷震荡]))
  line((4.40, 0.84), (5.05, 0.84), stroke: 1.15pt + accent, mark: arrow(accent))
  content((5.17, 0.84), anchor: "west", tiny(text(fill: accent)[动量法阻尼加速]))
  circle((7.75, 0.84), radius: 0.09, fill: ok_col, stroke: none)
  content((7.95, 0.84), anchor: "west", tiny(text(fill: ok_col)[谷底极小点]))

  // Right cards (10.9..17.4, width 6.5)
  let rx0 = 10.9
  let rx1 = 17.4

  unit(draw, (rx0, 3.62), (rx1, 6.80),
    align(center)[#text(fill: bad)[*普通梯度下降步长受限*] \ #v(3pt)
      #tiny[稳定上限 $eta < 2 / lambda_max$ \ 陡轴正负翻转来回震荡 \ 缓轴每步仅缩减约 $2 / kappa$]],
    bg: bad.lighten(93%), c: bad, w: 0.8pt)

  unit(draw, (rx0, 0.00), (rx1, 3.18),
    align(center)[#text(fill: accent)[*动量指数滑动平均阻尼*] \ #v(3pt)
      #tiny[$m_t = beta_1 m_(t - 1) + g_t$ \ 法向交替分量正负抵消 \ 谷底同向累加 $(1 - beta_1)^(-1)$ 倍]],
    new: true, w: 0.85pt)
})
