// 图 6：DoRA 幅度方向显式解耦与 LongLoRA 移位稀疏局部注意力
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左栏：DoRA 幅度与方向解耦
  rect((0, 0), (8.4, 6.2), radius: 0.14, fill: white, stroke: 0.8pt + slate_s)
  content((4.2, 5.75), anchor: "center", small[DoRA 权重幅度与方向解耦])

  box_node(draw, (0.35, 3.85), (3.75, 5.20),
    tiny[可训幅度向量 \ $m in RR^(d_"out")$],
    fill_c: orange_f, stroke_c: orange_s, w: 0.75pt)

  box_node(draw, (4.15, 3.85), (8.05, 5.20),
    tiny[低秩方向矩阵 \ $V = W_0 + alpha / r B A$],
    fill_c: blue_f, stroke_c: blue_s, w: 0.75pt)

  line((6.10, 3.85), (6.10, 3.40), stroke: 0.75pt + blue_s, mark: arrow(blue_s))

  box_node(draw, (4.15, 2.20), (8.05, 3.35),
    tiny[按输出通道归一化 \ $V / norm(V)_c$],
    fill_c: slate_f, stroke_c: slate_s, w: 0.75pt)

  line((2.05, 3.85), (3.10, 1.75), stroke: 0.75pt + orange_s, mark: arrow(orange_s))
  line((6.10, 2.20), (5.20, 1.75), stroke: 0.75pt + slate_s, mark: arrow(slate_s))

  box_node(draw, (0.35, 0.40), (8.05, 1.70),
    tiny[合成权重 $W' = m dot.o (V / norm(V)_c)$（离线合并零延迟）],
    fill_c: green_f, stroke_c: green_s, w: 0.75pt)

  // 右栏：LongLoRA 移位稀疏局部注意力
  rect((8.85, 0), (17.6, 6.2), radius: 0.14, fill: white, stroke: 0.8pt + slate_s)
  content((13.225, 5.75), anchor: "center", small[LongLoRA 移位稀疏局部注意力])

  box_node(draw, (9.20, 3.85), (13.05, 5.20),
    tiny[第 1 组头原位分块 \ 词元 $1$ 至 $w$],
    fill_c: blue_f, stroke_c: blue_s, w: 0.75pt)

  box_node(draw, (13.40, 3.85), (17.25, 5.20),
    tiny[第 1 组头原位分块 \ 词元 $w + 1$ 至 $2 w$],
    fill_c: blue_f, stroke_c: blue_s, w: 0.75pt)

  box_node(draw, (10.95, 2.15), (15.50, 3.45),
    tiny[第 2 组头平移 $w / 2$ 跨界桥接 \ 词元 $w / 2 + 1$ 至 $3 w / 2$],
    fill_c: orange_f, stroke_c: orange_s, w: 0.75pt)

  line((11.60, 3.85), (12.40, 3.45), stroke: 0.75pt + orange_s, mark: arrow(orange_s))
  line((14.85, 3.85), (14.05, 3.45), stroke: 0.75pt + orange_s, mark: arrow(orange_s))

  box_node(draw, (9.20, 0.40), (17.25, 1.70),
    tiny[训练算力降至 $cal(O)(T dot w)$ 并解冻词嵌入与归一化层],
    fill_c: green_f, stroke_c: green_s, w: 0.75pt)
})
