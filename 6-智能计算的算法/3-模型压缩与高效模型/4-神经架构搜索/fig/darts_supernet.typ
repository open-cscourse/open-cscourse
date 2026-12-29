// 连续松弛混合边与单路径权重共享超网的显存与前向对比。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左面板：连续松弛混合超网
  rect((0.0, 0.0), (8.6, 6.3), radius: 0.16, fill: white, stroke: 0.85pt + blue_s)
  content((4.3, 5.8), anchor: "center", text(fill: blue_s)[连续松弛混合超网])

  circle((0.95, 3.55), radius: 0.45, fill: slate_f, stroke: 0.85pt + slate_s)
  content((0.95, 3.55), anchor: "center", [$x_i$])
  circle((7.55, 3.55), radius: 0.55, fill: blue_f, stroke: 0.85pt + blue_s)
  content((7.55, 3.55), anchor: "center", [$overline(o)(x_i)$])

  box_node(draw, (2.1, 4.5), (6.4, 5.4), [$p_1 = 0.62$ 卷积 $3 times 3$], fill_c: blue_f, stroke_c: blue_s)
  box_node(draw, (2.1, 3.1), (6.4, 4.0), [$p_2 = 0.25$ 卷积 $5 times 5$], fill_c: blue_f, stroke_c: blue_s)
  box_node(draw, (2.1, 1.7), (6.4, 2.6), [$p_3 = 0.13$ 恒等跳连], fill_c: orange_f, stroke_c: orange_s)

  line((1.32, 3.82), (2.1, 4.95), stroke: 1.4pt + blue_s, mark: arrow(blue_s))
  line((6.4, 4.95), (7.10, 3.88), stroke: 1.4pt + blue_s, mark: arrow(blue_s))
  line((1.40, 3.55), (2.1, 3.55), stroke: 0.95pt + blue_s, mark: arrow(blue_s))
  line((6.4, 3.55), (7.00, 3.55), stroke: 0.95pt + blue_s, mark: arrow(blue_s))
  line((1.32, 3.28), (2.1, 2.15), stroke: 0.8pt + orange_s, mark: arrow(orange_s))
  line((6.4, 2.15), (7.10, 3.22), stroke: 0.8pt + orange_s, mark: arrow(orange_s))

  box_node(draw, (0.6, 0.35), (8.0, 1.35),
    [全分支同时驻留显存 $O(|cal(O)|)$],
    fill_c: slate_f, stroke_c: slate_s)

  // 右面板：单路径权重共享超网
  rect((9.2, 0.0), (17.8, 6.3), radius: 0.16, fill: white, stroke: 0.85pt + green_s)
  content((13.5, 5.8), anchor: "center", text(fill: green_s)[单路径权重共享超网])

  circle((10.15, 3.55), radius: 0.45, fill: slate_f, stroke: 0.85pt + slate_s)
  content((10.15, 3.55), anchor: "center", [$x_i$])
  circle((16.85, 3.55), radius: 0.45, fill: green_f, stroke: 0.85pt + green_s)
  content((16.85, 3.55), anchor: "center", [$x_j$])

  box_node(draw, (11.35, 4.5), (15.65, 5.4), [共享分支本步休眠], fill_c: slate_f, stroke_c: slate_s, dash: "dashed")
  box_node(draw, (11.35, 3.1), (15.65, 4.0), [单路采样激活更新], fill_c: green_f, stroke_c: green_s)
  box_node(draw, (11.35, 1.7), (15.65, 2.6), [共享分支本步休眠], fill_c: slate_f, stroke_c: slate_s, dash: "dashed")

  line((10.52, 3.82), (11.35, 4.95), stroke: (paint: slate_s, thickness: 0.75pt, dash: "dashed"))
  line((15.65, 4.95), (16.48, 3.82), stroke: (paint: slate_s, thickness: 0.75pt, dash: "dashed"))
  line((10.60, 3.55), (11.35, 3.55), stroke: 1.5pt + green_s, mark: arrow(green_s))
  line((15.65, 3.55), (16.40, 3.55), stroke: 1.5pt + green_s, mark: arrow(green_s))
  line((10.52, 3.28), (11.35, 2.15), stroke: (paint: slate_s, thickness: 0.75pt, dash: "dashed"))
  line((15.65, 2.15), (16.48, 3.28), stroke: (paint: slate_s, thickness: 0.75pt, dash: "dashed"))

  box_node(draw, (9.8, 0.35), (17.2, 1.35),
    [单步仅载入单路显存 $O(1)$],
    fill_c: green_f, stroke_c: green_s)
})
