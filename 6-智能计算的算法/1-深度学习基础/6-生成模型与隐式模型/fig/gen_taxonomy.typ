// 6.1.6 深度生成建模谱系：显式密度建模与隐式向量场采样对比。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *
  let cw = 3.24
  let gap = 0.30

  unit(draw, (3.4, 5.75), (14.0, 6.95),
    align(center)[高维生成建模 $p_theta (x)$\ #small[规避难解配分函数积分 $Z_theta = integral exp(-E_theta (x)) dif x$]],
    bg: grey, c: ink)

  unit(draw, (0.1, 4.05), (10.42, 5.00),
    align(center)[#small[显式密度分支（链式分解、可逆双射或变分下界）]],
    bg: accent.lighten(92%), c: accent)

  unit(draw, (10.72, 4.05), (17.50, 5.00),
    align(center)[#small[隐式与向量场分支（直接变换先验噪声）]],
    bg: bad.lighten(93%), c: bad)

  line((7.2, 5.75), (5.26, 5.00), stroke: 0.8pt + accent, mark: arrow(accent))
  line((10.2, 5.75), (14.11, 5.00), stroke: 0.8pt + bad, mark: arrow(bad))

  let cards = (
    (0.10 + 0 * (cw + gap), accent, [自回归模型], [$product_i p_theta (x_i | x_(<i))$], [链式精确似然\ 逐词串行采样]),
    (0.10 + 1 * (cw + gap), accent, [正则化流], [$x = f_theta (z)$], [可逆双射变换\ 雅可比行列式]),
    (0.10 + 2 * (cw + gap), accent, [变分自编码器], [$cal(L)_("ELBO") <= ln p_theta (x)$], [潜变量下界\ 一步平滑解码]),
    (0.10 + 3 * (cw + gap), bad, [生成对抗网络], [$min_G max_D V(D, G)$], [双网络博弈\ 一步锐利采样]),
    (0.10 + 4 * (cw + gap), ok_col, [扩散与流匹配], [$dif x_t = v_theta (x_t, t) dif t$], [多步去噪流场\ 高保真全模式]),
  )

  for (idx, item) in cards.enumerate() {
    let (x, col, title, eq, desc) = item
    rect((x, 0.35), (x + cw, 3.35), radius: 0.12, fill: col.lighten(95%), stroke: 0.85pt + col)
    content((x + cw / 2, 2.92), anchor: "center", text(fill: col)[#title])
    content((x + cw / 2, 2.28), anchor: "center", tiny[#eq])
    line((x + 0.32, 1.88), (x + cw - 0.32, 1.88), stroke: 0.5pt + col.lighten(40%))
    content((x + cw / 2, 1.10), anchor: "center", align(center, tiny[#desc]))
    let px = if idx < 3 { 5.26 } else { 14.11 }
    line((x + cw / 2, 4.05), (x + cw / 2, 3.35), stroke: 0.75pt + col, mark: arrow(col))
  }
})
