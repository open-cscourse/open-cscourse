// 确定性数据流优化遍（恒等对消、CSE、DCE）与并行矩阵乘合并前后拓扑对比。
#import "common.typ": *
#show: fig-page

#canvas(length: 0.78cm, {
  import draw: *

  // 左图 改写前含冗余与拆分矩阵乘的子图
  rect((0.0, 0.3), (7.8, 6.7), radius: 0.16, fill: slate-f, stroke: 0.85pt + slate-s)
  content((3.9, 6.3), anchor: "center", text(fill: slate-s)[改写前子图（两次窄矩阵乘与冗余分支）])

  box-node(draw, (0.35, 4.75), (3.65, 5.9), [连续逆转置\ `T(T(X))`], fill-c: orange-f, stroke-c: orange-s)
  box-node(draw, (4.15, 4.75), (7.45, 5.9), [死分支\ `Mul(X, C)`], fill-c: orange-f, stroke-c: orange-s, dash: "dashed")

  line((2.0, 4.75), (2.0, 4.2), stroke: 0.8pt + slate-s, mark: arrow(slate-s))
  line((2.0, 4.5), (5.8, 4.5), (5.8, 4.2), stroke: 0.8pt + slate-s, mark: arrow(slate-s))

  box-node(draw, (0.35, 3.25), (3.65, 4.2), [重复 `Add(X, B)`], fill-c: blue-f, stroke-c: blue-s)
  box-node(draw, (4.15, 3.25), (7.45, 4.2), [重复 `Add(X, B)`], fill-c: orange-f, stroke-c: orange-s)

  line((2.0, 3.25), (2.0, 2.7), stroke: 0.8pt + slate-s, mark: arrow(slate-s))
  line((5.8, 3.25), (5.8, 2.7), stroke: 0.8pt + slate-s, mark: arrow(slate-s))

  box-node(draw, (0.35, 1.75), (3.65, 2.7), [`MatMul(H1, W1)`], fill-c: white, stroke-c: slate-s)
  box-node(draw, (4.15, 1.75), (7.45, 2.7), [`MatMul(H2, W2)`], fill-c: white, stroke-c: slate-s)

  line((2.0, 1.75), (3.2, 1.35), stroke: 0.8pt + slate-s, mark: arrow(slate-s))
  line((5.8, 1.75), (4.6, 1.35), stroke: 0.8pt + slate-s, mark: arrow(slate-s))

  box-node(draw, (1.7, 0.55), (6.1, 1.35), [输出 `Add(P1, P2)`], fill-c: white, stroke-c: slate-s)

  // 中间多遍协同箭头
  line((8.0, 2.55), (9.6, 2.55), stroke: 1.05pt + blue-s, mark: arrow(blue-s))
  content((8.8, 3.85), anchor: "center", align(center, text(size: 7.6pt, fill: blue-s)[恒等对消\ CSE 与 DCE\ 子图合并\ 常量折叠]))

  // 右图 改写后精简计算图
  rect((9.8, 0.3), (17.6, 6.7), radius: 0.16, fill: slate-f, stroke: 0.85pt + green-s)
  content((13.7, 6.3), anchor: "center", text(fill: green-s)[改写后等价图（单次宽矩阵乘）])

  box-node(draw, (10.15, 4.85), (13.35, 5.85), [直连输入 `X`], fill-c: white, stroke-c: slate-s)
  box-node(draw, (13.85, 4.85), (17.25, 5.85), [预拼接常量 `W12`], fill-c: green-f, stroke-c: green-s)

  line((11.75, 4.85), (11.75, 4.3), stroke: 0.85pt + blue-s, mark: arrow(blue-s))

  box-node(draw, (10.15, 3.15), (13.55, 4.3), [归并公共子式\ `H1 = Add(X, B)`], fill-c: blue-f, stroke-c: blue-s)

  line((11.85, 3.15), (12.8, 2.7), stroke: 0.85pt + green-s, mark: arrow(green-s))
  line((15.55, 4.85), (14.6, 2.7), stroke: 0.85pt + green-s, mark: arrow(green-s))

  box-node(draw, (10.7, 1.75), (16.7, 2.7), [单次宽矩阵乘 `MatMul(H1, W12)`], fill-c: green-f, stroke-c: green-s)

  line((13.7, 1.75), (13.7, 1.35), stroke: 0.85pt + green-s, mark: arrow(green-s))

  box-node(draw, (10.4, 0.55), (17.0, 1.35), [零拷贝切片 `Split` 接输出 `Add`], fill-c: white, stroke-c: green-s)
})
