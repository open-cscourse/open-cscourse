// 代理张量符号追踪与源码抽象语法树解析两类图捕获路线对比
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  rect((0.0, 3.4), (17.4, 6.4), radius: 0.16, fill: grey-f, stroke: 0.85pt + blue-s)
  content((8.7, 5.95), [*代理张量符号追踪（`torch.fx` / `jit.trace`）*])

  card(draw, (0.35, 3.7), (4.15, 5.45),
    [*注入代理张量*\ #small[无数值试运行]],
    fill: white, stroke-c: grey-s)

  card(draw, (4.65, 3.7), (8.45, 5.45),
    [*算子重载拦截*\ #small[追加符号节点]],
    fill: blue-f, stroke-c: blue-s)

  card(draw, (8.95, 3.7), (12.75, 5.45),
    [*产出平坦图*\ #small[定长循环展开]],
    fill: blue-f, stroke-c: blue-s)

  card(draw, (13.25, 3.7), (17.05, 5.45),
    [*追踪盲区*\ #small[冻结分支丢副作用]],
    fill: orange-f, stroke-c: orange-s)

  line((4.15, 4.57), (4.65, 4.57), stroke: 0.9pt + blue-s, mark: arrow(blue-s))
  line((8.45, 4.57), (8.95, 4.57), stroke: 0.9pt + blue-s, mark: arrow(blue-s))
  line((12.75, 4.57), (13.25, 4.57), stroke: 0.9pt + orange-s, mark: arrow(orange-s))

  rect((0.0, 0.0), (17.4, 3.0), radius: 0.16, fill: grey-f, stroke: 0.85pt + green-s)
  content((8.7, 2.55), [*源码语法树解析（`jit.script` / AutoGraph）*])

  card(draw, (0.35, 0.3), (4.15, 2.05),
    [*读取函数源码*\ #small[解析语法树 AST]],
    fill: white, stroke-c: grey-s)

  card(draw, (4.65, 0.3), (8.45, 2.05),
    [*控制流改写*\ #small[编译双分支子图]],
    fill: green-f, stroke-c: green-s)

  card(draw, (8.95, 0.3), (12.75, 2.05),
    [*产出结构化图*\ #small[内嵌 `cond` 原语]],
    fill: green-f, stroke-c: green-s)

  card(draw, (13.25, 0.3), (17.05, 2.05),
    [*解析边界*\ #small[受限静态子集]],
    fill: orange-f, stroke-c: orange-s)

  line((4.15, 1.17), (4.65, 1.17), stroke: 0.9pt + green-s, mark: arrow(green-s))
  line((8.45, 1.17), (8.95, 1.17), stroke: 0.9pt + green-s, mark: arrow(green-s))
  line((12.75, 1.17), (13.25, 1.17), stroke: 0.9pt + orange-s, mark: arrow(orange-s))
})
