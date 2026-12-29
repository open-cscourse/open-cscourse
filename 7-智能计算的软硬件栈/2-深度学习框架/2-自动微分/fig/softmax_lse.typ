// Softmax 交叉熵朴素分步溢出机理与最大值平移联合梯度流水线对比
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  // 上泳道：朴素分步求导（上溢与除零震荡）
  rect((0.0, 3.45), (17.6, 6.20), radius: 0.16, fill: slate-f, stroke: 0.8pt + orange-s)
  content((8.80, 5.76), text(fill: orange-s)[朴素分步求导（大得分指数上溢与极小概率除零发散）])

  card(draw, (0.35, 3.80), (4.05, 5.20),
    [原始对数几率 $z_i$\ #tiny[例 $(1000, 1001, 999)$]],
    bg: white, c: slate-s)

  card(draw, (4.70, 3.80), (8.55, 5.20),
    [直接求指数 $e^(z_i)$\ #tiny[$z_i > 89$ 上溢为 $infinity$]],
    bg: orange-f, c: orange-s)

  card(draw, (9.20, 3.80), (13.00, 5.20),
    [比值 $p_t = infinity / infinity$\ #tiny[坍缩为无效值 NaN]],
    bg: orange-f, c: orange-s)

  card(draw, (13.65, 3.80), (17.25, 5.20),
    [对数局部导数 $-1 / p_t$\ #tiny[$p_t -> 0$ 反向震荡]],
    bg: orange-f, c: orange-s)

  line((4.05, 4.50), (4.70, 4.50), stroke: 0.85pt + orange-s, mark: arrow(orange-s))
  line((8.55, 4.50), (9.20, 4.50), stroke: 0.85pt + orange-s, mark: arrow(orange-s))
  line((13.00, 4.50), (13.65, 4.50), stroke: 0.85pt + orange-s, mark: arrow(orange-s))

  // 下泳道：最大值平移与联合反向化简
  rect((0.0, 0.0), (17.6, 2.85), radius: 0.16, fill: slate-f, stroke: 0.8pt + blue-s)
  content((8.80, 2.40), text(fill: blue-s)[最大值平移与联合反向化简（全程有界且绕开对数求导奇点）])

  card(draw, (0.35, 0.40), (4.25, 1.80),
    [平移 $tilde(z)_i = z_i - max_j z_j$\ #tiny[压缩至非正区间 $<= 0$]],
    bg: blue-f, c: blue-s)

  card(draw, (4.90, 0.40), (8.90, 1.80),
    [有界指数 $e^(tilde(z)_i) in (0, 1]$\ #tiny[分母 $>= 1$，杜绝上下溢]],
    bg: blue-f, c: blue-s)

  card(draw, (9.55, 0.40), (13.30, 1.80),
    [稳定交叉熵损失\ #tiny[$-tilde(z)_t + ln sum_j e^(tilde(z)_j)$]],
    bg: blue-f, c: blue-s)

  card(draw, (13.95, 0.40), (17.25, 1.80),
    [解析联合梯度\ #tiny[$p_i - y_i in [-1, 1]$]],
    bg: green-f, c: green-s)

  line((4.25, 1.10), (4.90, 1.10), stroke: 0.85pt + blue-s, mark: arrow(blue-s))
  line((8.90, 1.10), (9.55, 1.10), stroke: 0.85pt + blue-s, mark: arrow(blue-s))
  line((13.30, 1.10), (13.95, 1.10), stroke: 0.85pt + green-s, mark: arrow(green-s))
})
