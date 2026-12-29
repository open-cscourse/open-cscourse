// 多分支计算图上的后序拓扑排序与逆拓扑序梯度累加
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  // 左面板：多分支菱形计算图
  rect((0.0, 0.0), (10.1, 6.0), radius: 0.16, fill: slate-f, stroke: 0.8pt + slate-s)
  content((5.05, 5.52), [多分支残差依赖与逆序梯度汇聚])

  card(draw, (0.30, 2.25), (2.40, 3.55),
    [上游子图\ #tiny[$D$ 层祖先节点]],
    bg: white, c: slate-s)

  card(draw, (2.90, 2.25), (5.55, 3.55),
    [分叉节点 $u$\ #tiny[汇总 $g_1 + g_2$]],
    bg: green-f, c: green-s)

  card(draw, (6.05, 3.85), (7.75, 4.95),
    [支路 $v_1$\ #tiny[贡献 $g_1$]],
    bg: blue-f, c: blue-s)

  card(draw, (6.05, 0.85), (7.75, 1.95),
    [支路 $v_2$\ #tiny[贡献 $g_2$]],
    bg: blue-f, c: blue-s)

  card(draw, (8.20, 2.25), (9.80, 3.55),
    [损失 $L$\ #tiny[$overline(L) = 1$]],
    bg: orange-f, c: orange-s)

  // 反向梯度箭头（从右向左）
  line((8.20, 3.25), (7.75, 4.15), stroke: 0.9pt + orange-s, mark: arrow(orange-s))
  line((8.20, 2.55), (7.75, 1.65), stroke: 0.9pt + orange-s, mark: arrow(orange-s))
  line((6.05, 4.15), (5.55, 3.25), stroke: 0.9pt + orange-s, mark: arrow(orange-s))
  line((6.05, 1.65), (5.55, 2.55), stroke: 0.9pt + orange-s, mark: arrow(orange-s))
  line((2.90, 2.90), (2.40, 2.90), stroke: 0.95pt + green-s, mark: arrow(green-s))

  // 右面板：逆拓扑序与朴素递归对比
  rect((10.45, 0.0), (17.85, 6.0), radius: 0.16, fill: slate-f, stroke: 0.8pt + blue-s)
  content((14.15, 5.52), text(fill: blue-s)[反向图遍历策略复杂度对比])

  card(draw, (10.75, 3.15), (17.55, 4.95),
    [逆拓扑序遍历与 `+=` 累加\ #tiny[按 $L -> v_2 -> v_1 -> u$ 收齐后再回传]\ #tiny[每节点仅处理一次，复杂度 $O(V + E)$]],
    bg: green-f, c: green-s)

  card(draw, (10.75, 0.55), (17.55, 2.45),
    [朴素深度优先递归（错误）\ #tiny[沿两条支路重复递归上游祖先]\ #tiny[$D$ 个串联残差块触发 $O(2^D)$ 爆炸]],
    bg: orange-f, c: orange-s)
})
