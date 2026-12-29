// 6.1.6 显式展开多层缓存对比深度均衡层与可微优化层常数显存隐函数求导。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  content((8.75, 5.45), anchor: "center",
    text(fill: bad)[显式展开计算图（需常驻全部 $L$ 层中间激活，显存 $O(L)$）])

  unit(draw, (0.2, 3.65), (2.5, 4.95), align(center)[#tiny[输入 $x$\ 初态 $z^((0))$]], bg: grey, c: ink)
  unit(draw, (3.2, 3.65), (6.4, 4.95), align(center)[#tiny[第 1 层\ $z^((1)) = f_theta (z^((0)), x)$]], bg: white, c: bad)
  unit(draw, (7.1, 3.65), (10.3, 4.95), align(center)[#tiny[第 2 层\ $z^((2)) = f_theta (z^((1)), x)$]], bg: white, c: bad)
  content((10.95, 4.30), anchor: "center", [$dots.c$])
  unit(draw, (11.6, 3.65), (14.8, 4.95), align(center)[#tiny[第 $L$ 层\ $z^((L)) = f_theta (z^((L-1)), x)$]], bg: white, c: bad)
  unit(draw, (15.5, 3.65), (17.3, 4.95), align(center)[#tiny[损失\ $cal(L)$]], bg: grey, c: ink)

  line((2.5, 4.50), (3.2, 4.50), stroke: 0.8pt + ink, mark: arrow(ink))
  line((6.4, 4.50), (7.1, 4.50), stroke: 0.8pt + ink, mark: arrow(ink))
  line((10.3, 4.50), (10.68, 4.50), stroke: 0.8pt + ink)
  line((11.22, 4.50), (11.6, 4.50), stroke: 0.8pt + ink, mark: arrow(ink))
  line((14.8, 4.50), (15.5, 4.50), stroke: 0.8pt + ink, mark: arrow(ink))

  line((15.5, 4.00), (14.8, 4.00), stroke: (paint: bad, thickness: 0.8pt, dash: "dashed"), mark: arrow(bad))
  line((11.6, 4.00), (11.22, 4.00), stroke: (paint: bad, thickness: 0.8pt, dash: "dashed"))
  line((10.68, 4.00), (10.3, 4.00), stroke: (paint: bad, thickness: 0.8pt, dash: "dashed"), mark: arrow(bad))
  line((7.1, 4.00), (6.4, 4.00), stroke: (paint: bad, thickness: 0.8pt, dash: "dashed"), mark: arrow(bad))
  content((8.75, 3.22), anchor: "center", tiny(text(fill: bad)[逐层链式法则反向回传依赖完整历史轨迹]))

  line((0.2, 2.80), (17.3, 2.80), stroke: 0.6pt + ink.lighten(65%))

  content((8.75, 2.38), anchor: "center",
    text(fill: accent)[隐式均衡层与可微优化层（仅存平衡解 $z^star$，显存 $O(1)$）])

  unit(draw, (0.2, 0.45), (2.5, 1.90),
    align(center)[#tiny[输入特征\ $x$]], bg: grey, c: ink)

  unit(draw, (3.2, 0.45), (7.9, 1.90),
    align(center)[#tiny[黑盒求根或凸规划求解\ $f_theta (z^star, x) - z^star = 0$]],
    bg: white, c: accent)

  unit(draw, (8.6, 0.45), (11.6, 1.90),
    align(center)[#tiny[唯一暂存态\ 平衡解 $z^star$]],
    bg: ok_col.lighten(93%), c: ok_col)

  unit(draw, (12.3, 0.45), (17.3, 1.90),
    align(center)[#tiny[隐函数定理一步线性求解\ $(I - J_f^top) u^star = nabla_(z^star) cal(L)$]],
    new: true)

  line((2.5, 1.18), (3.2, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  line((7.9, 1.18), (8.6, 1.18), stroke: 0.85pt + accent, mark: arrow(accent))
  line((11.6, 1.18), (12.3, 1.18), stroke: 0.85pt + ok_col, mark: arrow(ok_col))
})
