// 执行帧拦截、守卫条件检查、图断裂分段接力与即时回退闭环
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  card(draw, (0.0, 2.15), (3.7, 3.95),
    [*Python 执行帧*\ #small[PEP 523 帧拦截]],
    fill: grey-f, stroke-c: grey-s)

  card(draw, (4.3, 2.15), (8.1, 3.95),
    [*守卫条件校验*\ #small[核对形状与控制标志]],
    fill: blue-f, stroke-c: blue-s)

  line((3.7, 3.05), (4.3, 3.05), stroke: 0.95pt + blue-s, mark: arrow(blue-s))

  card(draw, (9.3, 4.45), (17.4, 5.85),
    [*守卫全部命中快路径*\ #small[微秒级直达缓存已编译子图]],
    fill: green-f, stroke-c: green-s)

  line((6.2, 3.95), (6.2, 5.15), (9.3, 5.15), stroke: 0.95pt + green-s, mark: arrow(green-s))
  content((7.7, 5.45), text(fill: green-s)[#small[命中]])

  card(draw, (9.3, 2.15), (13.1, 3.95),
    [*字节码符号捕获*\ #small[生成子图与新守卫]],
    fill: blue-f, stroke-c: blue-s)

  card(draw, (13.7, 2.15), (17.4, 3.95),
    [*图断裂分段接力*\ #small[解释器求值后续接]],
    fill: blue-f, stroke-c: blue-s)

  line((8.1, 3.05), (9.3, 3.05), stroke: 0.95pt + blue-s, mark: arrow(blue-s))
  content((8.7, 3.4), text(fill: blue-s)[#small[失配]])
  line((13.1, 3.05), (13.7, 3.05), stroke: 0.9pt + blue-s, mark: arrow(blue-s))

  card(draw, (9.3, 0.25), (17.4, 1.65),
    [*超缓存上限即时回退*\ #small[退回立即执行阻断重编译风暴]],
    fill: orange-f, stroke-c: orange-s)

  line((6.2, 2.15), (6.2, 0.95), (9.3, 0.95), stroke: 0.95pt + orange-s, mark: arrow(orange-s))
  content((7.7, 1.25), text(fill: orange-s)[#small[超上限]])
})
