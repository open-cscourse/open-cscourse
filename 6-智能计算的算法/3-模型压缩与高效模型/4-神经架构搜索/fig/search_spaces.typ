// 三代搜索空间的拓扑结构演进对比。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 第一行：链式宏观空间
  box_node(draw, (0.0, 5.2), (4.6, 6.7),
    [链式宏观空间 \ #small[逐层独立选核宽]],
    fill_c: slate_f, stroke_c: slate_s)

  box_node(draw, (5.4, 5.35), (8.2, 6.55), [卷积 $3 times 3$], fill_c: slate_f, stroke_c: slate_s)
  line((8.2, 5.95), (9.0, 5.95), stroke: 0.85pt + slate_s, mark: arrow(slate_s))
  box_node(draw, (9.0, 5.35), (11.8, 6.55), [卷积 $5 times 5$], fill_c: slate_f, stroke_c: slate_s)
  line((11.8, 5.95), (12.6, 5.95), stroke: 0.85pt + slate_s, mark: arrow(slate_s))
  box_node(draw, (12.6, 5.35), (16.8, 6.55), [串行流水无分叉], fill_c: slate_f, stroke_c: slate_s)

  // 第二行：重复单元微观空间
  box_node(draw, (0.0, 2.55), (4.6, 4.25),
    [重复单元微观空间 \ #small[同构多路微图堆叠]],
    fill_c: orange_f, stroke_c: orange_s)

  circle((5.7, 3.4), radius: 0.32, fill: orange_f, stroke: 0.85pt + orange_s)
  circle((9.1, 3.4), radius: 0.32, fill: orange_f, stroke: 0.85pt + orange_s)
  line((6.0, 3.55), (7.4, 4.25), (8.8, 3.55), stroke: 0.85pt + orange_s, mark: arrow(orange_s))
  line((6.02, 3.4), (8.78, 3.4), stroke: 0.85pt + orange_s, mark: arrow(orange_s))
  line((6.0, 3.25), (7.4, 2.55), (8.8, 3.25), stroke: 0.85pt + orange_s, mark: arrow(orange_s))
  content((7.4, 4.55), anchor: "center", small[多路常规单元])

  line((9.42, 3.4), (10.2, 3.4), stroke: 0.85pt + orange_s, mark: arrow(orange_s))
  box_node(draw, (10.2, 2.8), (13.1, 4.0), [降采样单元], fill_c: orange_f, stroke_c: orange_s)
  line((13.1, 3.4), (13.9, 3.4), stroke: 0.85pt + orange_s, mark: arrow(orange_s))
  box_node(draw, (13.9, 2.8), (16.8, 4.0), [重复常规单元], fill_c: orange_f, stroke_c: orange_s)

  // 第三行：分阶段层次化空间
  box_node(draw, (0.0, 0.1), (4.6, 1.8),
    [分阶段层次化空间 \ #small[阶段内同构跨阶异构]],
    fill_c: blue_f, stroke_c: blue_s)

  box_node(draw, (5.4, 0.1), (8.7, 1.8),
    [浅层高分辨 \ #small[融合卷积 $3 times 3$]],
    fill_c: blue_f, stroke_c: blue_s)
  line((8.7, 0.95), (9.4, 0.95), stroke: 0.85pt + blue_s, mark: arrow(blue_s))
  box_node(draw, (9.4, 0.1), (12.7, 1.8),
    [中层过渡段 \ #small[倒残差块 $5 times 5$]],
    fill_c: blue_f, stroke_c: blue_s)
  line((12.7, 0.95), (13.4, 0.95), stroke: 0.85pt + green_s, mark: arrow(green_s))
  box_node(draw, (13.4, 0.1), (16.8, 1.8),
    [深层低分辨 \ #small[大核配注意力]],
    fill_c: green_f, stroke_c: green_s)
})
