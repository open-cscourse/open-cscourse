// 6.1.6 显式多层展开计算图与隐式深度均衡层（DEQ）常数显存隐函数求导对照图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 总宽 14.20 cm

  // 上半：显式展开 L 层 (y: 3.30 .. 5.82)
  rect((0, 3.30), (14.20, 5.82), radius: 0.12, fill: warn.lighten(95%), stroke: 0.75pt + warn.lighten(30%))
  content((7.10, 5.52), anchor: "center", text(fill: warn)[*显式展开 $L$ 层前向计算图* #h(6pt) #tiny[反向传播必须完整暂存每层中间激活，显存开销 $O(L)$]])

  unit(draw, (0.32, 4.00), (2.12, 5.05), align(center)[#tiny[输入 $x$ \ 初值 $z^((0))$]], bg: white, c: ink)
  unit(draw, (2.68, 4.00), (5.15, 5.05), align(center)[#tiny[第 $1$ 层 \ $z^((1)) = f_theta (z^((0)), x)$]], bg: white, c: warn)
  unit(draw, (5.70, 4.00), (8.15, 5.05), align(center)[#tiny[第 $2$ 层 \ $z^((2)) = f_theta (z^((1)), x)$]], bg: white, c: warn)
  content((8.72, 4.52), anchor: "center", [*$dots.c$*])
  unit(draw, (9.28, 4.00), (11.85, 5.05), align(center)[#tiny[第 $L$ 层 \ $z^((L)) = f_theta (z^((L-1)), x)$]], bg: white, c: warn)
  unit(draw, (12.35, 4.00), (13.90, 5.05), align(center)[#tiny[损失函数 \ $cal(L)(z^((L)))$]], bg: white, c: ink)

  line((2.12, 4.65), (2.68, 4.65), stroke: 0.8pt + ink, mark: arrow(ink))
  line((5.15, 4.65), (5.70, 4.65), stroke: 0.8pt + ink, mark: arrow(ink))
  line((8.15, 4.65), (8.48, 4.65), stroke: 0.8pt + ink)
  line((8.96, 4.65), (9.28, 4.65), stroke: 0.8pt + ink, mark: arrow(ink))
  line((11.85, 4.65), (12.35, 4.65), stroke: 0.8pt + ink, mark: arrow(ink))

  line((12.35, 4.20), (11.85, 4.20), stroke: (paint: warn, thickness: 0.8pt, dash: "dashed"), mark: arrow(warn))
  line((9.28, 4.20), (8.96, 4.20), stroke: (paint: warn, thickness: 0.8pt, dash: "dashed"))
  line((8.48, 4.20), (8.15, 4.20), stroke: (paint: warn, thickness: 0.8pt, dash: "dashed"), mark: arrow(warn))
  line((5.70, 4.20), (5.15, 4.20), stroke: (paint: warn, thickness: 0.8pt, dash: "dashed"), mark: arrow(warn))
  content((7.10, 3.60), anchor: "center", tiny(text(fill: warn)[逐层链式法则回传梯度，需在显存中常驻全部历史状态 $z^((1)), z^((2)), dots, z^((L))$]))

  // 下半：隐式均衡层 DEQ 与可微凸优化层 (y: 0.12 .. 2.98)
  rect((0, 0.12), (14.20, 2.98), radius: 0.12, fill: accent.lighten(94%), stroke: 0.8pt + accent)
  content((7.10, 2.68), anchor: "center", text(fill: accent)[*隐式深度均衡层（DEQ）与可微优化层* #h(6pt) #tiny[前向黑盒求根不存轨迹，反向仅在平衡点解线性方程，显存 $O(1)$]])

  unit(draw, (0.28, 0.98), (2.02, 2.28),
    align(center)[#tiny[*输入特征 $x$*\ 注入隐式方程]],
    bg: white, c: ink)

  unit(draw, (2.48, 0.98), (6.42, 2.28),
    align(center)[#tiny[*前向黑盒求根器（不存计算图）*\ 拟牛顿法或不动点迭代求解\ $g_theta (z^star, x) = f_theta (z^star, x) - z^star = 0$]],
    bg: white, c: accent, w: 0.85pt)

  unit(draw, (6.88, 0.98), (9.18, 2.28),
    align(center)[#tiny[*唯一暂存状态*\ 平衡点 $z^star$\ 常数显存 $O(1)$]],
    bg: ok_col.lighten(93%), c: ok_col, w: 0.85pt)

  unit(draw, (9.64, 0.98), (13.92, 2.28),
    align(center)[#tiny[*反向隐函数定理（IFT）求导*\ 解 $(I - J_f^top) u^star = nabla_(z^star) cal(L)$\ 得 $nabla_theta cal(L) = (u^star)^top (partial f_theta \/ partial theta)$]],
    bg: white, c: accent, w: 0.85pt)

  line((2.02, 1.63), (2.48, 1.63), stroke: 0.85pt + ink, mark: arrow(ink))
  line((6.42, 1.63), (6.88, 1.63), stroke: 0.85pt + accent, mark: arrow(accent))
  line((9.18, 1.63), (9.64, 1.63), stroke: 0.85pt + ok_col, mark: arrow(ok_col))

  content((7.10, 0.50), anchor: "center", tiny[同一隐函数求导机制同样适用于对带约束凸规划最优解 KKT 条件求导（可微优化层 OptNet）])
})
