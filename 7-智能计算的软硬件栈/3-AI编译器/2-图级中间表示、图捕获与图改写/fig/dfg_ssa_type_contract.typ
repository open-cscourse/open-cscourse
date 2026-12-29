// 原地副作用算子函数化、纯函数式单次赋值数据流图与张量结构类型契约。
#import "common.typ": *
#show: fig-page

#canvas(length: 0.78cm, {
  import draw: *

  // 左侧含原地修改源码
  box-node(draw, (0.0, 1.4), (4.2, 4.8),
    [含原地修改的命令式图\ \ `x.add_(b)`\ `y = x @ w`\ \ 指针别名阻碍节点重排],
    fill-c: orange-f, stroke-c: orange-s)

  line((4.2, 3.1), (5.5, 3.1), stroke: 0.95pt + blue-s, mark: arrow(blue-s))
  content((4.85, 3.55), anchor: "center", text(size: 7.6pt, fill: blue-s)[函数化])

  // 中间 SSA 纯数据流图
  rect((5.5, 0.5), (11.3, 5.7), radius: 0.16, fill: slate-f, stroke: 0.85pt + slate-s)
  content((8.4, 5.3), anchor: "center", text(fill: slate-s)[SSA 纯函数式数据流图])

  box-node(draw, (5.8, 3.9), (8.2, 4.8), [输入 `%x0`], fill-c: white, stroke-c: slate-s)
  box-node(draw, (8.6, 3.9), (11.0, 4.8), [输入 `%b`], fill-c: white, stroke-c: slate-s)

  line((7.0, 3.9), (7.9, 3.2), stroke: 0.85pt + blue-s, mark: arrow(blue-s))
  line((9.8, 3.9), (8.9, 3.2), stroke: 0.85pt + blue-s, mark: arrow(blue-s))

  box-node(draw, (6.3, 2.2), (10.5, 3.2), [`%x1 = Add(%x0, %b)`], fill-c: blue-f, stroke-c: blue-s)
  line((8.4, 2.2), (8.4, 1.7), stroke: 0.95pt + green-s, mark: arrow(green-s))
  box-node(draw, (6.3, 0.7), (10.5, 1.7), [`%y = MatMul(%x1, %w)`], fill-c: blue-f, stroke-c: blue-s)

  // 右侧值边上的结构化张量类型契约
  line((8.5, 1.95), (11.8, 3.1), stroke: (paint: green-s, thickness: 0.9pt, dash: "dashed"), mark: arrow(green-s))

  rect((11.8, 0.5), (17.6, 5.7), radius: 0.16, fill: green-f, stroke: 0.9pt + green-s)
  content((14.7, 5.25), anchor: "center", text(fill: green-s)[值边结构化张量类型])

  box-node(draw, (12.15, 3.7), (17.25, 4.7),
    [符号形状 `(B, s0, 4096)`],
    fill-c: white, stroke-c: green-s)
  box-node(draw, (12.15, 2.3), (17.25, 3.3),
    [元素精度 BF16 或 INT8],
    fill-c: white, stroke-c: green-s)
  box-node(draw, (12.15, 0.9), (17.25, 1.9),
    [逻辑布局 NHWC 与步长],
    fill-c: white, stroke-c: green-s)
})
