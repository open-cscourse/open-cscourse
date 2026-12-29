#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // Left panel: Linear warmup + cosine annealing schedule (0..9.2, 0..6.5)
  rect((0, 0), (9.2, 6.5), radius: 0.14, fill: white, stroke: 0.8pt + ink)
  content((4.60, 6.02), anchor: "center", small[*线性预热衔接余弦退火学习率日程*])

  let ox = 1.05
  let oy = 1.90
  line((ox, oy), (8.65, oy), stroke: 0.75pt + ink, mark: arrow(ink))
  line((ox, oy), (ox, 5.28), stroke: 0.75pt + ink, mark: arrow(ink))
  content((4.95, 1.44), anchor: "center", tiny[训练迭代步 $t$])
  content((ox + 0.15, 5.22), anchor: "west", tiny[学习率 $eta_t$])

  let wx = 2.65
  let py = 4.65
  line((ox, oy), (wx, py), stroke: 1.2pt + ok_col)
  line((wx, oy), (wx, py), stroke: (paint: ok_col, thickness: 0.65pt, dash: "dashed"))
  bezier((wx, py), (8.35, 2.25), (wx + 1.65, py), (6.55, 2.25), stroke: 1.2pt + accent)

  content((wx + 0.20, 4.94), anchor: "west", tiny(text(fill: ok_col)[峰值 $eta_max$（抑制初期 $hat(v)_t$ 失真）]))
  content((wx, 1.66), anchor: "center", tiny[$T_"warm"$])
  content((8.10, 2.62), anchor: "center", tiny[$eta_min$])

  unit(draw, (0.38, 0.36), (8.82, 1.14),
    tiny[预热期抑制低样本二阶矩失真，退火期收拢末期振荡],
    bg: accent.lighten(93%), c: accent, w: 0.65pt)

  // Right panel: Global gradient norm clipping & spike defense (9.7..17.4, 0..6.5)
  let x2 = 9.7
  rect((x2, 0), (17.4, 6.5), radius: 0.14, fill: white, stroke: 0.8pt + ink)
  content((x2 + 3.85, 6.02), anchor: "center", small[*全局梯度范数裁剪与尖峰防护*])

  // Norm ball centered at (12.1, 3.82), radius 1.18 -> x: 10.92..13.28, y: 2.64..5.00
  let bx = 12.10
  let by = 3.82
  let br = 1.18
  circle((bx, by), radius: br, stroke: (paint: accent, thickness: 0.85pt, dash: "dashed"), fill: accent.lighten(95%))
  circle((bx, by), radius: 0.07, fill: ink, stroke: none)

  // Unclipped spike vector (dx=3.30, dy=1.10 -> norm=3.48)
  line((bx, by), (15.40, 4.92), stroke: (paint: bad, thickness: 1.0pt, dash: "dashed"), mark: arrow(bad))
  content((15.45, 5.25), anchor: "center", tiny(text(fill: bad)[突发尖峰梯度 $g_t$]))

  // Clipped vector along exact same ray to radius 1.18: (12.1 + 1.119, 3.82 + 0.373) = (13.22, 4.19)
  line((bx, by), (13.22, 4.19), stroke: 1.3pt + ok_col, mark: arrow(ok_col))
  content((15.35, 3.55), anchor: "center", tiny(text(fill: ok_col)[保向缩放至 $norm(g)_2 = c$]))

  // Label cleanly below circle (y = 2.25 < 2.64)
  content((bx, 2.24), anchor: "center", tiny[裁剪球面半径 $c$])

  unit(draw, (10.06, 0.36), (17.04, 1.72),
    tiny[在送入优化器前按 $min(1, c / norm(g_t)_2)$ 截断异常梯度 \ 配合较短记忆窗口 $beta_2 = 0.95$ 避免 $v_t$ 长期受污],
    bg: grey, c: ink, w: 0.7pt)
})
