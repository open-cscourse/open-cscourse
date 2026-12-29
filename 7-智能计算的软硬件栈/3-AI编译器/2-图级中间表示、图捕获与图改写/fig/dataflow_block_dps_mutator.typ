// 数据流块纯度隔离、目标传递式下降与自底向上变换器安全改写机制。
#import "common.typ": *
#show: fig-page

#canvas(length: 0.78cm, {
  import draw: *

  // 左半区 外层控制流与数据流块隔离及 DPS 下降
  rect((0.0, 0.4), (9.0, 6.0), radius: 0.16, fill: slate-f, stroke: 0.85pt + slate-s)
  content((4.5, 5.58), anchor: "center", text(fill: slate-s)[高层模块函数作用域（容纳动态控制流与外部通信）])

  box-node(draw, (0.4, 2.75), (8.6, 5.15),
    [数据流块纯度隔离区（DataflowBlock）\ 块内禁止副作用，执行纯函数图改写\ `Y = MatMul(X, W)`],
    fill-c: blue-f, stroke-c: blue-s)

  line((4.5, 2.75), (4.5, 2.1), stroke: 0.95pt + green-s, mark: arrow(green-s))
  content((6.3, 2.42), anchor: "center", text(size: 7.6pt, fill: green-s)[目标传递化下降])

  box-node(draw, (0.4, 0.65), (8.6, 2.1),
    [显式传入预分配显存缓冲\ `MatMul_DPS(X, W, out=Y_buf)`],
    fill-c: green-f, stroke-c: green-s)

  // 右半区 自底向上安全图改写三角色
  rect((9.6, 0.4), (17.5, 6.0), radius: 0.16, fill: slate-f, stroke: 0.85pt + slate-s)
  content((13.55, 5.58), anchor: "center", text(fill: slate-s)[非破坏式安全图改写接口])

  box-node(draw, (10.0, 4.05), (17.1, 5.1),
    [只读访问者（Visitor）\ 按拓扑序统计依赖与活跃度],
    fill-c: white, stroke-c: slate-s)

  line((13.55, 4.05), (13.55, 3.55), stroke: 0.85pt + blue-s, mark: arrow(blue-s))

  box-node(draw, (10.0, 2.4), (17.1, 3.55),
    [图构造器（IR Builder）\ 静态推导类型并实例化新子图],
    fill-c: blue-f, stroke-c: blue-s)

  line((13.55, 2.4), (13.55, 1.9), stroke: 0.85pt + green-s, mark: arrow(green-s))

  box-node(draw, (10.0, 0.7), (17.1, 1.9),
    [自底向上变换器（Mutator）\ 重映射引用并回收归零旧节点],
    fill-c: green-f, stroke-c: green-s)
})
