// 6.1.6 连续时间流匹配直线最优传输轨迹与无分类器引导条件外推。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  content((5.4, 5.15), anchor: "center", [常微分方程传输轨迹与采样步数压缩])

  unit(draw, (0.2, 1.35), (2.7, 3.85),
    align(center)[先验分布\ #tiny[$z_0 ~ cal(N)(0, I)$\ $t = 0$]],
    bg: bad.lighten(94%), c: bad)

  unit(draw, (8.1, 1.35), (10.6, 3.85),
    align(center)[数据流形\ #tiny[$x_1 ~ p_("data")$\ $t = 1$]],
    bg: ok_col.lighten(93%), c: ok_col)

  bezier((2.7, 3.25), (8.1, 3.25), (4.1, 4.35), (6.7, 2.25),
    stroke: (paint: bad, thickness: 1.0pt, dash: "dashed"), mark: arrow(bad))
  content((5.4, 4.28), anchor: "center",
    tiny(text(fill: bad)[扩散随机或弯曲轨迹（曲率大、离散步数多）]))

  line((2.7, 1.95), (8.1, 2.15), stroke: 1.25pt + accent, mark: arrow(accent))
  circle((4.5, 2.02), radius: 0.08, fill: accent, stroke: none)
  circle((6.3, 2.08), radius: 0.08, fill: accent, stroke: none)
  content((5.4, 0.78), anchor: "center",
    align(center, tiny(text(fill: accent)[直线流匹配 $x_t = (1-t) z_0 + t x_1$\ 拟合恒定速度 $v_theta approx x_1 - z_0$ 少步直达])))

  line((11.2, 0.35), (11.2, 5.25), stroke: 0.6pt + ink.lighten(65%))

  content((14.4, 5.15), anchor: "center", [无分类器引导向量外推])

  let o = (12.1, 1.45)
  let u = (13.8, 3.85)
  let c = (15.2, 2.85)
  let g = (16.7, 1.80)

  circle(o, radius: 0.09, fill: ink, stroke: none)
  content((12.1, 1.08), anchor: "center", tiny[$x_t$])

  line(o, u, stroke: 0.85pt + ink, mark: arrow(ink))
  content((13.6, 4.18), anchor: "center", tiny[空条件 $epsilon_theta (x_t, nothing)$])

  line(o, c, stroke: 0.85pt + ok_col, mark: arrow(ok_col))
  content((15.5, 3.22), anchor: "center", tiny(text(fill: ok_col)[条件 $epsilon_theta (x_t, c)$]))

  line(u, g, stroke: (paint: bad, thickness: 0.85pt, dash: "dashed"), mark: arrow(bad))
  line(o, g, stroke: 1.15pt + accent, mark: arrow(accent))
  content((14.5, 0.65), anchor: "center",
    tiny(text(fill: accent)[外推 $w > 1$ 放大条件语义方向]))
})
