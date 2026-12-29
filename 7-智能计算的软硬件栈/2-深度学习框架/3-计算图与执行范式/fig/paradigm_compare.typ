// 命令式动态图与声明式静态图的生命周期对比
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  rect((0.0, 0.0), (8.2, 6.7), radius: 0.16, fill: grey-f, stroke: 0.85pt + grey-s)
  content((4.1, 6.2), [*命令式动态图（按运行定义）*])

  card(draw, (0.45, 4.25), (7.75, 5.6),
    [逐算子求值并即时分派\ #small[临时挂载当步求导图]],
    fill: white, stroke-c: grey-s)

  line((4.1, 4.25), (4.1, 3.7), stroke: 0.95pt + grey-s, mark: arrow(grey-s))

  card(draw, (0.45, 2.35), (7.75, 3.7),
    [原生控制流与断点检视\ #small[反向后立即销毁求导图]],
    fill: white, stroke-c: grey-s)

  card(draw, (0.45, 0.4), (7.75, 1.8),
    [#small[调试直观，缺全局视野]\ #small[难跨核融合与独立部署]],
    fill: orange-f, stroke-c: orange-s)

  rect((9.0, 0.0), (17.2, 6.7), radius: 0.16, fill: grey-f, stroke: 0.85pt + blue-s)
  content((13.1, 6.2), [*声明式静态图（先定义后运行）*])

  card(draw, (9.45, 4.25), (16.75, 5.6),
    [构图期占位符运行一次\ #small[登记节点与边组装整图]],
    fill: blue-f, stroke-c: blue-s)

  line((13.1, 4.25), (13.1, 3.7), stroke: 0.95pt + blue-s, mark: arrow(blue-s))

  card(draw, (9.45, 2.35), (16.75, 3.7),
    [运行期脱离宿主解释器\ #small[融合复用后反复执行]],
    fill: green-f, stroke-c: green-s)

  card(draw, (9.45, 0.4), (16.75, 1.8),
    [#small[有整图视野可独立部署]\ #small[构图运行割裂分支受限]],
    fill: blue-f, stroke-c: blue-s)
})
