// 菱形（多分支）计算图上逆拓扑序反向遍历与梯度累加示意图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.0

  // 左侧：菱形计算图
  rect((0, 0.55), (7.6, 5.15), radius: 0.12, stroke: 0.85pt + ink, fill: grey.lighten(60%))
  content((3.8, 4.85), anchor: "center", [*多分支计算图（逆拓扑序遍历保障完整累加）*])

  unit(draw, (0.4, 2.45), (1.9, 3.25), tiny[*节点 $u$*\ 汇总 $g_1 + g_2$], bg: warn.lighten(90%), c: warn, w: 0.9pt)
  unit(draw, (3.1, 3.55), (4.6, 4.35), tiny[*节点 $v_1$*\ 贡献 $g_1$], new: true, w: 0.8pt)
  unit(draw, (3.1, 1.35), (4.6, 2.15), tiny[*节点 $v_2$*\ 贡献 $g_2$], new: true, w: 0.8pt)
  unit(draw, (5.75, 2.45), (7.25, 3.25), tiny[*损失 $L$*\ $overline(L) = 1$], bg: warn.lighten(90%), c: warn, w: 0.9pt)

  // 前向黑线（上方小虚线表示前向方向）与反向红线（实线粗箭头）
  line((5.75, 3.05), (4.6, 3.85), stroke: 0.9pt + warn, mark: arrow(warn))
  line((5.75, 2.65), (4.6, 1.85), stroke: 0.9pt + warn, mark: arrow(warn))
  line((3.1, 3.85), (1.9, 3.05), stroke: 0.9pt + warn, mark: arrow(warn))
  line((3.1, 1.85), (1.9, 2.65), stroke: 0.9pt + warn, mark: arrow(warn))

  content((1.85, 3.85), anchor: "center", tiny(text(fill: warn)[`u.grad += g1`]))
  content((1.85, 1.80), anchor: "center", tiny(text(fill: warn)[`u.grad += g2`]))
  content((3.8, 0.88), anchor: "center", tiny[必须等 $v_1$ 与 $v_2$ 全部回传完毕后，才能继续向 $u$ 的上游传播])

  // 右侧：逆拓扑顺序与常见错误对比
  rect((8.0, 0.55), (W, 5.15), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((11.0, 4.85), anchor: "center", text(fill: accent)[*为何必须先做拓扑排序*])

  unit(draw, (8.3, 3.15), (13.7, 4.42),
    tiny[*正确做法（逆拓扑序）*\ 前向拓扑序为 $u -> v_1 -> v_2 -> L$\ 反向按 $L -> v_2 -> v_1 -> u$ 遍历\ 访问 $u$ 时 $g_1$ 与 $g_2$ 均已就绪],
    bg: white, c: accent, w: 0.8pt)

  unit(draw, (8.3, 1.55), (13.7, 2.82),
    tiny[*错误做法（朴素递归）*\ 若沿 $L -> v_1 -> u$ 立即展开 $u$ 的上游\ 随后沿 $L -> v_2 -> u$ 又重跑一遍上游\ 导致子图被指数级重复遍历],
    bg: warn.lighten(93%), c: warn, w: 0.8pt)

  content((11.0, 1.00), anchor: "center", tiny[每个节点仅在逆拓扑序中处理一次，复杂度严格为 $O(V + E)$])

  content((W / 2, 0.15), anchor: "center",
    small[后序深度优先遍历可在线性时间内构造拓扑序，配合梯度累加保证每个节点只反向传播一次])
})
