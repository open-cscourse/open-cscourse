// 6.1.6 变分自编码器证据下界与重参数化梯度穿透机制。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  unit(draw, (0.2, 2.2), (2.4, 3.8),
    align(center)[观测样本\ $x$], bg: grey, c: ink)

  unit(draw, (3.0, 2.0), (5.8, 4.0),
    align(center)[编码器\ #small[$q_phi (z | x)$]], new: true)

  unit(draw, (6.5, 3.2), (9.0, 4.4),
    align(center)[#small[均值 $mu_phi (x)$]], bg: white, c: accent)

  unit(draw, (6.5, 1.6), (9.0, 2.8),
    align(center)[#small[标准差 $sigma_phi (x)$]], bg: white, c: accent)

  unit(draw, (9.8, 2.0), (13.3, 4.0),
    align(center)[重参数化合成\ #small[$z = mu_phi + sigma_phi dot.o epsilon$]],
    bg: ok_col.lighten(93%), c: ok_col)

  unit(draw, (9.8, 0.15), (13.3, 1.35),
    align(center)[#tiny[外生噪声 $epsilon ~ cal(N)(0, I)$]], bg: grey, c: ink)

  unit(draw, (14.0, 2.0), (16.9, 4.0),
    align(center)[解码器\ #small[$p_theta (x | z)$]], new: true)

  unit(draw, (5.8, 5.0), (12.2, 6.15),
    align(center)[#small[先验散度正则 $-D_("KL")(q_phi (z | x) || cal(N)(0, I))$]],
    bg: bad.lighten(94%), c: bad)

  unit(draw, (12.9, 5.0), (17.1, 6.15),
    align(center)[#small[重构似然 $EE[ln p_theta (x | z)]$]],
    bg: ok_col.lighten(93%), c: ok_col)

  line((2.4, 3.0), (3.0, 3.0), stroke: 0.8pt + ink, mark: arrow(ink))
  line((5.8, 3.35), (6.5, 3.8), stroke: 0.8pt + accent, mark: arrow(accent))
  line((5.8, 2.65), (6.5, 2.2), stroke: 0.8pt + accent, mark: arrow(accent))
  line((9.0, 3.8), (9.8, 3.35), stroke: 0.8pt + accent, mark: arrow(accent))
  line((9.0, 2.2), (9.8, 2.65), stroke: 0.8pt + accent, mark: arrow(accent))
  line((11.55, 1.35), (11.55, 2.0), stroke: 0.75pt + ink, mark: arrow(ink))
  line((13.3, 3.0), (14.0, 3.0), stroke: 0.8pt + ok_col, mark: arrow(ok_col))

  line((7.75, 4.4), (7.75, 5.0), stroke: 0.75pt + bad, mark: arrow(bad))
  line((15.45, 4.0), (15.45, 5.0), stroke: 0.75pt + ok_col, mark: arrow(ok_col))

  line((15.45, 2.0), (15.45, -0.30), (4.4, -0.30), (4.4, 2.0),
    stroke: (paint: bad, thickness: 0.85pt, dash: "dashed"), mark: arrow(bad))
  content((9.9, -0.72), anchor: "center",
    tiny(text(fill: bad)[梯度沿确定性仿射路径穿透回传 $nabla_phi cal(L)_("ELBO")$（避开随机采样断路）]))
})
