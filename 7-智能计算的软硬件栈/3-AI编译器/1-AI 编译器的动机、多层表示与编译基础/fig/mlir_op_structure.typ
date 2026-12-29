// 7.3.1 MLIR 万物皆操作的统一递归数据结构
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (16.4, 7.2), radius: 0.18, fill: grey_f, stroke: 1.0pt + blue_s)
  content((8.2, 6.65), anchor: "center", text(fill: blue_s, weight: "bold")[外层统一操作 Operation（例如结构化循环 `scf.for`）])

  box_node(draw, (0.8, 5.0), (7.6, 6.15),
    small(text(fill: blue_s)[*SSA 操作数 `Operands`*\ 接收上游数据流输入边]),
    fill_c: blue_f, stroke_c: blue_s)

  box_node(draw, (8.8, 5.0), (15.6, 6.15),
    small(text(fill: orange_s)[*静态属性 `Attributes`*\ 编译期步长、形状与布局标签]),
    fill_c: orange_f, stroke_c: orange_s)

  // 可递归嵌套的 Region
  rect((0.8, 2.0), (15.6, 4.55), radius: 0.15, fill: white, stroke: (paint: green_s, thickness: 0.9pt, dash: "dashed"))
  content((8.2, 4.15), anchor: "center", small(text(fill: green_s, weight: "bold")[可选嵌套区域 `Region`（内含基本块 `Block` 与子操作序列）]))

  box_node(draw, (1.4, 2.4), (7.5, 3.65),
    small[子操作一 `linalg.matmul`],
    fill_c: green_f, stroke_c: green_s)

  line((7.5, 3.025), (8.9, 3.025), stroke: 0.85pt + green_s, mark: arrow(green_s))

  box_node(draw, (8.9, 2.4), (15.0, 3.65),
    small[子操作二 `arith.maxnumf`],
    fill_c: green_f, stroke_c: green_s)

  line((8.2, 2.0), (8.2, 1.55), stroke: 0.85pt + blue_s, mark: arrow(blue_s))

  box_node(draw, (2.2, 0.4), (14.2, 1.55),
    small(text(fill: blue_s)[*SSA 输出结果 `Results`*（所有抽象层共享遍历、校验与死代码消除）]),
    fill_c: blue_f, stroke_c: blue_s)
})
