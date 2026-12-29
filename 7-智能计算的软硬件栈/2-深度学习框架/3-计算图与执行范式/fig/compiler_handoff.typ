// 7.2 深度学习框架层向 7.3 AI 编译器层移交图级中间表示的分层契约
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  card(draw, (0.0, 0.3), (5.4, 3.3),
    [*7.2 深度学习框架层*\ #small[张量视图与设备分派 (7.2.1)]\ #small[前反向自动微分构图 (7.2.2)]\ #small[守卫图捕获与函数化 (7.2.3)]],
    fill: grey-f, stroke-c: grey-s)

  line((5.4, 1.8), (6.2, 1.8), stroke: 1.1pt + blue-s, mark: arrow(blue-s))

  card(draw, (6.2, 0.3), (11.6, 3.3),
    [*层间交接图级 IR*\ #small[静态单赋值有向无环图]\ #small[无原地修改隐藏副作用]\ #small[带形状步长与符号维度]],
    fill: blue-f, stroke-c: blue-s)

  line((11.6, 1.8), (12.4, 1.8), stroke: 1.1pt + green-s, mark: arrow(green-s))

  card(draw, (12.4, 0.3), (17.8, 3.3),
    [*7.3 AI 编译器层*\ #small[代数化简与图改写 (7.3.2)]\ #small[算子融合省 HBM 往返 (7.3.3)]\ #small[循环与硬件代码生成 (7.3.4-5)]],
    fill: green-f, stroke-c: green-s)
})
