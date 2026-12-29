#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // Left: 10-layer ReLU log10 variance trajectories
  rect((0.0, 0.3), (9.8, 6.8), radius: 0.14, fill: grey.lighten(60%), stroke: 0.85pt + ink.lighten(20%))
  content((4.9, 6.35), anchor: "center", [10 层 ReLU 网络预激活方差（对数尺度）])

  rect((0.55, 0.95), (9.35, 5.85), radius: 0.08, fill: white, stroke: 0.65pt + ink.lighten(35%))
  line((1.55, 1.45), (8.95, 1.45), stroke: 0.75pt + ink, mark: arrow(ink))
  line((1.55, 1.45), (1.55, 5.60), stroke: 0.75pt + ink, mark: arrow(ink))
  content((5.2, 0.62), anchor: "center", tiny[网络层深 $l = 1 .. 10$])

  let ymap(lv) = 1.65 + (lv + 11.0) * (3.60 / 15.0)
  content((1.45, ymap(3.0)), anchor: "east", tiny[$10^3$])
  content((1.45, ymap(0.0)), anchor: "east", tiny[$10^0$])
  content((1.45, ymap(-5.0)), anchor: "east", tiny[$10^(-5)$])
  content((1.45, ymap(-10.0)), anchor: "east", tiny[$10^(-10)$])

  let pts_hi = ()
  let pts_km = ()
  let pts_lo = ()
  for l in range(1, 11) {
    let x = 1.55 + l * 0.68
    pts_hi.push((x, ymap(0.32 * l)))
    pts_km.push((x, ymap(0.04)))
    pts_lo.push((x, ymap(-1.08 * l)))
  }
  line(..pts_hi, stroke: 1.15pt + bad)
  line(..pts_km, stroke: 1.3pt + accent)
  line(..pts_lo, stroke: (paint: ink, thickness: 1.05pt, dash: "dashed"))

  content((4.5, 5.38), anchor: "center", tiny(text(fill: bad)[方差过大 $4 / d_("in")$ 发散]))
  content((6.3, 3.92), anchor: "center", tiny(text(fill: accent)[Kaiming $2 / d_("in")$ 守恒]))
  content((6.6, 2.85), anchor: "center", tiny[方差过小退化归零])

  // Right: Xavier vs Kaiming second-moment cards
  box-node(draw, (10.3, 3.75), (17.7, 6.8),
    small[Xavier 对称激活准则\ 零点斜率近 $1$，二阶矩无折损\ $"Var"(W) = 2 / (d_("in") + d_("out"))$],
    bg: white, c: ink, w: 0.85pt)

  box-node(draw, (10.3, 0.3), (17.7, 3.35),
    small[Kaiming 半轴截断准则\ ReLU 负区置零折损一半能量\ $"Var"(W) = 2 / d_("in")$ 二倍补偿],
    bg: accent.lighten(92%), c: accent, w: 0.9pt)
})
