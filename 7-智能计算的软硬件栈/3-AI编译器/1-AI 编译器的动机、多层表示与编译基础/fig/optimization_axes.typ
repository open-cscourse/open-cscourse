// 7.3.1 统领 AI 编译器各层的双横轴优化分析坐标系
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  // 坐标轴
  line((2.2, 1.0), (17.0, 1.0), stroke: 1.0pt + ink, mark: (start: "stealth", end: "stealth", fill: ink, scale: 0.7))
  content((5.8, 0.45), anchor: "center", small[*确定性手工规则*])
  content((13.4, 0.45), anchor: "center", small[*代价模型自动搜索*])

  line((1.7, 1.45), (1.7, 6.75), stroke: 1.0pt + ink, mark: (start: "stealth", end: "stealth", fill: ink, scale: 0.7))
  content((0.8, 5.5), anchor: "center", small(text(fill: orange_s)[*近似*\ *松弛*]))
  content((0.8, 2.65), anchor: "center", small(text(fill: blue_s)[*严格*\ *等价*]))

  // 左上象限：近似松弛 + 手工规则
  box_node(draw, (2.4, 4.25), (9.3, 6.65),
    small(text(fill: orange_s)[*近似松弛与手工规则*\ FP16 / INT8 量化融合\ 归约结合律重排]),
    fill_c: orange_f, stroke_c: orange_s)

  // 右上象限：近似松弛 + 自动搜索
  box_node(draw, (9.9, 4.25), (16.8, 6.65),
    small(text(fill: orange_s)[*近似松弛与自动搜索*\ 局部不等价子图改写\ 自动合成校正算子（7.3.2）]),
    fill_c: orange_f, stroke_c: orange_s)

  // 左下象限：严格等价 + 手工规则
  box_node(draw, (2.4, 1.45), (9.3, 3.85),
    small(text(fill: blue_s)[*严格等价与手工规则*\ 常量折叠与死代码消除\ 代数简化与支配树融合（7.3.3）]),
    fill_c: blue_f, stroke_c: blue_s)

  // 右下象限：严格等价 + 自动搜索
  box_node(draw, (9.9, 1.45), (16.8, 3.85),
    small(text(fill: green_s)[*严格等价与自动搜索*\ 形式验证图替换搜索\ 循环自动调度调优（7.3.4）]),
    fill_c: green_f, stroke_c: green_s)
})
