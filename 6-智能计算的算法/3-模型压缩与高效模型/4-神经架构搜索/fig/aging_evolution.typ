// 老化进化算法的先进先出种群队列与锦标赛变异机制。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  box_node(draw, (0.0, 2.3), (3.3, 4.0),
    [最老个体 $a_1$ \ #small[到期出队淘汰]],
    fill_c: orange_f, stroke_c: orange_s, dash: "dashed")

  box_node(draw, (3.7, 2.3), (6.5, 4.0),
    [个体 $a_2$ \ #small[精度 $74.1%$]],
    fill_c: slate_f, stroke_c: slate_s)

  box_node(draw, (6.9, 2.3), (10.1, 4.0),
    [锦标赛优胜父代 \ #small[精度 $75.6%$]],
    fill_c: blue_f, stroke_c: blue_s)

  box_node(draw, (10.5, 2.3), (13.3, 4.0),
    [个体 $a_4$ \ #small[精度 $73.8%$]],
    fill_c: slate_f, stroke_c: slate_s)

  box_node(draw, (13.7, 2.3), (17.0, 4.0),
    [变异子代 $a'$ \ #small[评估后入队尾]],
    fill_c: green_f, stroke_c: green_s)

  // 顶部变异分支
  line((8.5, 4.0), (8.5, 5.2), (10.0, 5.2), stroke: 0.9pt + blue_s, mark: arrow(blue_s))
  box_node(draw, (10.0, 4.6), (14.2, 5.8),
    [单点变异算子或核宽],
    fill_c: blue_f, stroke_c: blue_s)
  line((14.2, 5.2), (15.35, 5.2), (15.35, 4.0), stroke: 0.9pt + green_s, mark: arrow(green_s))

  // 底部先进先出说明
  line((1.65, 2.3), (1.65, 1.4), stroke: 0.9pt + orange_s, mark: arrow(orange_s))
  box_node(draw, (0.0, 0.2), (5.8, 1.4),
    [按入队时间淘汰老个体],
    fill_c: orange_f, stroke_c: orange_s)

  box_node(draw, (6.4, 0.2), (17.0, 1.4),
    [抑制随机训练噪声，避免虚高分个体长期垄断父代],
    fill_c: slate_f, stroke_c: slate_s)
})
