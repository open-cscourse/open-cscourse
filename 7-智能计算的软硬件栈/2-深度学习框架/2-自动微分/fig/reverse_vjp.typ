// 反向模式自动微分的前向数值留存与向量雅可比积（VJP）伴随回传
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  // 左侧汇总后的全维度输入偏导
  card(draw, (0.0, 3.85), (4.0, 5.25),
    [$overline(x)_1 = 0.5 + 5 = 5.5$\ #tiny[汇总双路伴随贡献]],
    bg: green-f, c: green-s)

  card(draw, (0.0, 1.20), (4.0, 2.60),
    [$overline(x)_2 = 2 - cos 5 approx 1.72$\ #tiny[汇总双路伴随贡献]],
    bg: green-f, c: green-s)

  // 中间节点（携带前向缓存与回传伴随量）
  card(draw, (5.1, 4.40), (9.3, 5.65),
    [#small[$v_1 = ln x_1$（留存 $x_1$）]\ #tiny[$overline(v)_1 = 1 =>$ 回传 $0.5$]],
    bg: blue-f, c: blue-s)

  card(draw, (5.1, 2.60), (9.3, 3.85),
    [#small[$v_2 = x_1 x_2$（留存 $x_1, x_2$）]\ #tiny[$overline(v)_2 = 1 =>$ 回传 $5$ 与 $2$]],
    bg: blue-f, c: blue-s)

  card(draw, (5.1, 0.80), (9.3, 2.05),
    [#small[$v_3 = sin x_2$（留存 $x_2$）]\ #tiny[$overline(v)_3 = -1 =>$ 回传 $-cos 5$]],
    bg: blue-f, c: blue-s)

  card(draw, (10.4, 3.50), (13.6, 4.75),
    [$v_4 = v_1 + v_2$\ #tiny[伴随量 $overline(v)_4 = 1$]],
    bg: orange-f, c: orange-s)

  card(draw, (14.6, 2.40), (17.6, 3.85),
    [$y = v_4 - v_3$\ #small[反向种子 $overline(y) = 1$]],
    bg: orange-f, c: orange-s)

  // 反向伴随回传箭头（从右向左，橙色）
  line((14.6, 3.42), (13.6, 4.05), stroke: 0.95pt + orange-s, mark: arrow(orange-s))
  line((14.6, 2.82), (9.3, 1.42), stroke: 0.95pt + orange-s, mark: arrow(orange-s))
  line((10.4, 4.35), (9.3, 5.02), stroke: 0.95pt + orange-s, mark: arrow(orange-s))
  line((10.4, 3.90), (9.3, 3.25), stroke: 0.95pt + orange-s, mark: arrow(orange-s))

  line((5.1, 5.02), (4.0, 4.78), stroke: 0.95pt + orange-s, mark: arrow(orange-s))
  line((5.1, 3.45), (4.0, 4.28), stroke: 0.95pt + orange-s, mark: arrow(orange-s))
  line((5.1, 2.98), (4.0, 2.18), stroke: 0.95pt + orange-s, mark: arrow(orange-s))
  line((5.1, 1.42), (4.0, 1.68), stroke: 0.95pt + orange-s, mark: arrow(orange-s))

  // 底部总结条
  card(draw, (0.0, -0.35), (17.6, 0.45),
    tiny[前向驻留中间值，单次反向算出整行向量雅可比积 $u^top J_f$，标量损失（$m = 1$）下一次反向即得全部参数梯度],
    bg: slate-f, c: slate-s)
})
