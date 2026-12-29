// 矩阵乘法转置核函数复用与零步长广播归约对偶的张量级 VJP 规则
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  // 左面板：矩阵乘法局部反向规则
  rect((0.0, 0.0), (8.55, 6.3), radius: 0.16, fill: slate-f, stroke: 0.8pt + blue-s)
  content((4.28, 5.82), text(fill: blue-s)[矩阵乘法局部反向（核函数复用）])

  card(draw, (1.45, 4.25), (7.10, 5.30),
    [前向 $C = A B$\ #tiny[$A in RR^(M times K), quad B in RR^(K times N)$]],
    bg: blue-f, c: blue-s)

  card(draw, (1.85, 2.55), (6.70, 3.60),
    [上游伴随梯度 $overline(C) in RR^(M times N)$],
    bg: orange-f, c: orange-s)

  line((4.28, 4.25), (4.28, 3.60), stroke: (paint: slate-s, thickness: 0.75pt, dash: "dashed"))

  card(draw, (0.40, 0.45), (4.10, 1.75),
    [$overline(A) = overline(C) B^top$\ #tiny[形状对齐 $M times K$]],
    bg: green-f, c: green-s)

  card(draw, (4.45, 0.45), (8.15, 1.75),
    [$overline(B) = A^top overline(C)$\ #tiny[形状对齐 $K times N$]],
    bg: green-f, c: green-s)

  line((3.35, 2.55), (2.35, 1.75), stroke: 0.9pt + orange-s, mark: arrow(orange-s))
  line((5.20, 2.55), (6.20, 1.75), stroke: 0.9pt + orange-s, mark: arrow(orange-s))

  // 右面板：零步长广播与求和归约对偶
  rect((9.05, 0.0), (17.60, 6.3), radius: 0.16, fill: slate-f, stroke: 0.8pt + green-s)
  content((13.32, 5.82), text(fill: green-s)[零步长广播与轴向求和归约对偶])

  card(draw, (9.45, 4.10), (13.05, 5.30),
    [偏置参数 $b$\ #tiny[物理形状 $1 times H$]],
    bg: blue-f, c: blue-s)

  card(draw, (9.45, 0.55), (13.05, 1.80),
    [广播视图 $tilde(b)$\ #tiny[逻辑形状 $B times H$]],
    bg: blue-f, c: blue-s)

  line((11.25, 4.10), (11.25, 1.80), stroke: 0.95pt + blue-s, mark: arrow(blue-s))
  content((10.35, 2.95), tiny(text(fill: blue-s)[前向扇出]))

  card(draw, (13.60, 4.10), (17.20, 5.30),
    [偏置梯度 $overline(b)$\ #tiny[$sum_i overline(Y)_(i j)$（$1 times H$）]],
    bg: green-f, c: green-s)

  card(draw, (13.60, 0.55), (17.20, 1.80),
    [上游梯度 $overline(Y)$\ #tiny[批梯度 $B times H$]],
    bg: orange-f, c: orange-s)

  line((15.40, 1.80), (15.40, 4.10), stroke: 0.95pt + orange-s, mark: arrow(orange-s))
  content((16.32, 2.95), tiny(text(fill: orange-s)[反向归约]))
})
