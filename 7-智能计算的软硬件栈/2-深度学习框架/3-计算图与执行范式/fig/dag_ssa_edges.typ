// 静态单赋值计算图的数据依赖边、控制依赖边与死节点消除
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  card(draw, (0.0, 3.6), (4.3, 5.2),
    [*占位符* `x, w`\ #small[`shape=(2, 2)`]],
    fill: grey-f, stroke-c: grey-s)

  card(draw, (0.0, 0.4), (4.3, 2.1),
    [*副作用节点* `log_op`\ #small[写日志无张量输出]],
    fill: orange-f, stroke-c: orange-s)

  card(draw, (6.4, 2.0), (10.7, 3.6),
    [*算子节点* `mm`\ #small[`matmul(x, w)`]],
    fill: blue-f, stroke-c: blue-s)

  card(draw, (12.8, 3.6), (17.5, 5.2),
    [*输出节点* `out`\ #small[`scale(mm, 0.5)`]],
    fill: green-f, stroke-c: green-s)

  card(draw, (12.8, 0.4), (17.5, 2.1),
    [死节点 `unused_diag`\ #small[`relu(mm)` 不可达剔除]],
    fill: grey-f, stroke-c: grey-s, dash: "dashed")

  line((4.3, 4.4), (6.4, 3.15), stroke: 1.0pt + blue-s, mark: arrow(blue-s))
  content((5.35, 4.35), text(fill: blue-s)[#small[数据依赖边]])

  line((4.3, 1.25), (6.4, 2.45), stroke: (paint: orange-s, thickness: 1.0pt, dash: "dashed"), mark: arrow(orange-s))
  content((5.35, 1.25), text(fill: orange-s)[#small[控制依赖边]])

  line((10.7, 3.15), (12.8, 4.4), stroke: 1.0pt + green-s, mark: arrow(green-s))
  content((11.75, 4.35), text(fill: green-s)[#small[活跃可达]])

  line((10.7, 2.45), (12.8, 1.25), stroke: (paint: grey-s, thickness: 0.9pt, dash: "dashed"), mark: arrow(grey-s))
  content((11.75, 1.25), text(fill: grey-s)[#small[无输出引用]])
})
