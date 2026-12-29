// 神经架构搜索的三要素闭环寻优框架。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  box_node(draw, (0.0, 2.2), (4.8, 4.4),
    [搜索空间 $cal(A)$ \ #small[合法算子与连接域]],
    fill_c: slate_f, stroke_c: slate_s)

  box_node(draw, (6.2, 2.2), (11.0, 4.4),
    [搜索策略 \ #small[采样或松弛生成架构]],
    fill_c: blue_f, stroke_c: blue_s)

  box_node(draw, (12.4, 2.2), (17.2, 4.4),
    [性能与硬件评估 \ #small[度量精度与真机开销]],
    fill_c: green_f, stroke_c: green_s)

  box_node(draw, (12.4, 5.1), (17.2, 6.3),
    [目标芯片资源上限 $B_("hw")$],
    fill_c: slate_f, stroke_c: slate_s)

  line((4.8, 3.3), (6.2, 3.3), stroke: 0.9pt + slate_s, mark: arrow(slate_s))
  content((5.5, 3.75), anchor: "center", small[界定域])

  line((11.0, 3.3), (12.4, 3.3), stroke: 0.9pt + blue_s, mark: arrow(blue_s))
  content((11.7, 3.75), anchor: "center", small[候选 $a$])

  line((14.8, 5.1), (14.8, 4.4), stroke: 0.9pt + slate_s, mark: arrow(slate_s))

  line((14.8, 2.2), (14.8, 0.85), (14.2, 0.85), stroke: 0.9pt + orange_s)
  box_node(draw, (9.2, 0.15), (14.2, 1.55),
    [回传验证精度 $"Acc"(a)$ \ #small[实测延迟与内存约束]],
    fill_c: orange_f, stroke_c: orange_s)
  line((9.2, 0.85), (8.6, 0.85), (8.6, 2.2), stroke: 0.9pt + orange_s, mark: arrow(orange_s))
})
