// 7.3.1 智能计算系统四频段优化分层与多层中间表示渐进下降脉络
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  content((3.7, 8.3), anchor: "center", text(fill: grey_s, weight: "bold")[智能计算系统四频段])
  content((13.1, 8.3), anchor: "center", text(fill: blue_s, weight: "bold")[多层 IR 渐进下降脉络])

  // 左侧四频段
  box_node(draw, (0.2, 6.3), (7.2, 7.8),
    small[*频段一（第 8 章）*\ 跨请求批次与分页 KV 调度],
    fill_c: grey_f, stroke_c: grey_s)

  box_node(draw, (0.2, 4.3), (7.2, 5.8),
    small(text(fill: blue_s)[*频段二（7.2.3 至 7.3）*\ 单次图改写与内存规划]),
    fill_c: blue_f, stroke_c: blue_s)

  box_node(draw, (0.2, 2.3), (7.2, 3.8),
    small(text(fill: green_s)[*频段三（7.4）*\ 复合算子内部并行算法]),
    fill_c: green_f, stroke_c: green_s)

  box_node(draw, (0.2, 0.3), (7.2, 1.8),
    small(text(fill: orange_s)[*频段四（7.3.5 与 5.3）*\ 异步搬运与专用矩阵指令]),
    fill_c: orange_f, stroke_c: orange_s)

  // 右侧四层 IR
  box_node(draw, (8.8, 6.3), (17.4, 7.8),
    small(text(fill: blue_s)[*图级 IR（7.3.2 至 7.3.3）*\ 代数化简、融合与显存复用]),
    fill_c: blue_f, stroke_c: blue_s)

  box_node(draw, (8.8, 4.3), (17.4, 5.8),
    small(text(fill: blue_s)[*张量程序级 IR（7.3.4）*\ 调度分离、分块与自动调优]),
    fill_c: blue_f, stroke_c: blue_s)

  box_node(draw, (8.8, 2.3), (17.4, 3.8),
    small(text(fill: green_s)[*块与线程级 IR（7.3.5）*\ 共享内存布局与张量化]),
    fill_c: green_f, stroke_c: green_s)

  box_node(draw, (8.8, 0.3), (17.4, 1.8),
    small(text(fill: orange_s)[*硬件指令级 IR（7.3.5）*\ LLVM IR、PTX 与设备机器码]),
    fill_c: orange_f, stroke_c: orange_s)

  // 逐层下降箭头
  line((13.1, 6.3), (13.1, 5.8), stroke: 0.9pt + blue_s, mark: arrow(blue_s))
  line((13.1, 4.3), (13.1, 3.8), stroke: 0.9pt + green_s, mark: arrow(green_s))
  line((13.1, 2.3), (13.1, 1.8), stroke: 0.9pt + orange_s, mark: arrow(orange_s))

  // 跨栈衔接虚线箭头
  line((7.2, 5.25), (8.8, 6.9), stroke: (paint: blue_s, thickness: 0.8pt, dash: "dashed"), mark: arrow(blue_s))
  line((7.2, 4.85), (8.8, 5.05), stroke: (paint: blue_s, thickness: 0.8pt, dash: "dashed"), mark: arrow(blue_s))
  line((7.2, 3.05), (8.8, 3.05), stroke: (paint: green_s, thickness: 0.8pt, dash: "dashed"), mark: arrow(green_s))
  line((7.2, 1.05), (8.8, 1.05), stroke: (paint: orange_s, thickness: 0.8pt, dash: "dashed"), mark: arrow(orange_s))
})
