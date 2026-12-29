// 6.1.6 去噪扩散概率模型前向闭式加噪马尔可夫链与反向预测噪声分数去噪。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  let nodes = (
    (0.2, [干净样本 $x_0$], [$x_0 ~ q(x_0)$], ok_col),
    (4.7, [中间态 $x_(t-1)$], [保留部分结构], accent),
    (9.2, [加噪态 $x_t$], [含混入噪声 $epsilon$], accent),
    (13.7, [纯噪声 $x_T$], [$x_T ~ cal(N)(0, I)$], bad),
  )

  for (x, title, desc, col) in nodes {
    rect((x, 2.0), (x + 3.4, 3.7), radius: 0.12, fill: col.lighten(94%), stroke: 0.85pt + col)
    content((x + 1.7, 3.18), anchor: "center", text(fill: col)[#title])
    content((x + 1.7, 2.48), anchor: "center", tiny[#desc])
  }

  line((3.6, 3.15), (4.7, 3.15), stroke: 0.75pt + ink, mark: arrow(ink))
  line((8.1, 3.15), (9.2, 3.15), stroke: 0.75pt + ink, mark: arrow(ink))
  line((12.6, 3.15), (13.7, 3.15), stroke: 0.75pt + ink, mark: arrow(ink))
  content((13.15, 3.48), anchor: "center", tiny[加噪])

  bezier((1.9, 3.7), (10.9, 3.7), (4.2, 4.75), (8.6, 4.75),
    stroke: 0.9pt + ink, mark: arrow(ink))
  content((6.4, 4.92), anchor: "center",
    small[一步闭式加噪 $x_t = sqrt(overline(alpha)_t) x_0 + sqrt(1 - overline(alpha)_t) epsilon$])

  line((13.7, 2.52), (12.6, 2.52), stroke: 0.85pt + bad, mark: arrow(bad))
  line((9.2, 2.52), (8.1, 2.52), stroke: 0.85pt + accent, mark: arrow(accent))
  line((4.7, 2.52), (3.6, 2.52), stroke: 0.85pt + ok_col, mark: arrow(ok_col))
  content((4.15, 1.72), anchor: "center", tiny(text(fill: ok_col)[反向还原]))

  unit(draw, (5.1, 0.15), (12.3, 1.42),
    align(center)[#small[去噪网络 $epsilon_theta (x_t, t)$ 预测噪声]\ #tiny[等价估计对数密度分数 $-sqrt(1 - overline(alpha)_t) nabla_(x_t) ln q(x_t)$]],
    new: true)

  line((10.9, 2.0), (10.9, 1.42), stroke: 0.8pt + accent, mark: arrow(accent))
  line((6.4, 1.42), (6.4, 2.0), stroke: 0.8pt + accent, mark: arrow(accent))
})
