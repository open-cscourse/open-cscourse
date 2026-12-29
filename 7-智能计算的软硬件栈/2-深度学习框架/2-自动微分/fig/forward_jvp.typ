// 前向模式自动微分的对偶数同步传播与雅可比向量积（JVP）
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  // 输入与切向种子
  card(draw, (0.0, 3.85), (3.5, 5.20),
    [$x_1 = 2$\ #small[切向种子 $dot(x)_1 = 1$]],
    bg: blue-f, c: blue-s)

  card(draw, (0.0, 1.25), (3.5, 2.60),
    [$x_2 = 5$\ #small[切向种子 $dot(x)_2 = 0$]],
    bg: slate-f, c: slate-s)

  // 第一级基础算子
  card(draw, (4.7, 4.40), (9.0, 5.65),
    [$v_1 = ln x_1 approx 0.693$\ #tiny[$dot(v)_1 = dot(x)_1 / x_1 = 0.5$]],
    bg: blue-f, c: blue-s)

  card(draw, (4.7, 2.60), (9.0, 3.85),
    [$v_2 = x_1 x_2 = 10$\ #tiny[$dot(v)_2 = dot(x)_1 x_2 + x_1 dot(x)_2 = 5$]],
    bg: blue-f, c: blue-s)

  card(draw, (4.7, 0.80), (9.0, 2.05),
    [$v_3 = sin x_2 approx -0.959$\ #tiny[$dot(v)_3 = cos(x_2) dot(x)_2 = 0$]],
    bg: slate-f, c: slate-s)

  // 第二级与输出
  card(draw, (10.2, 3.50), (13.6, 4.75),
    [$v_4 = v_1 + v_2$\ #tiny[$dot(v)_4 = 0.5 + 5 = 5.5$]],
    bg: blue-f, c: blue-s)

  card(draw, (14.6, 2.40), (17.6, 3.85),
    [$y = v_4 - v_3$\ #small[输出 $dot(y) = 5.5$]],
    bg: green-f, c: green-s)

  // 前向同步传播连边
  line((3.5, 4.75), (4.7, 5.02), stroke: 0.9pt + blue-s, mark: arrow(blue-s))
  line((3.5, 4.25), (4.7, 3.45), stroke: 0.9pt + blue-s, mark: arrow(blue-s))
  line((3.5, 2.15), (4.7, 2.98), stroke: 0.8pt + slate-s, mark: arrow(slate-s))
  line((3.5, 1.72), (4.7, 1.42), stroke: 0.8pt + slate-s, mark: arrow(slate-s))

  line((9.0, 5.02), (10.2, 4.35), stroke: 0.9pt + blue-s, mark: arrow(blue-s))
  line((9.0, 3.25), (10.2, 3.90), stroke: 0.9pt + blue-s, mark: arrow(blue-s))
  line((13.6, 4.05), (14.6, 3.42), stroke: 0.9pt + blue-s, mark: arrow(blue-s))
  line((9.0, 1.42), (14.6, 2.82), stroke: 0.8pt + slate-s, mark: arrow(slate-s))

  // 底部总结条
  card(draw, (0.0, -0.35), (17.6, 0.45),
    tiny[单次前向同步求得一列雅可比向量积 $J_f e_1$（额外存储 $O(1)$），求取全部 $n$ 维参数梯度需重复 $n$ 遍遍历],
    bg: slate-f, c: slate-s)
})
