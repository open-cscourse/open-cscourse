// 数值有限差分、符号代数展开与自动微分计算图复用的机理对比
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  // 左栏：数值有限差分
  rect((0.0, 0.0), (5.5, 7.1), radius: 0.16, fill: slate-f, stroke: 0.8pt + orange-s)
  content((2.75, 6.62), text(fill: orange-s)[数值有限差分])

  card(draw, (0.30, 4.00), (5.20, 6.15),
    [$frac(f(x + h e_i) - f(x - h e_i), 2 h)$\ #v(-0.25em) #tiny[黑盒扰动，需 $O(n)$ 遍前向]],
    bg: white, c: orange-s)

  // 步长误差 U 形曲线示意
  line((0.65, 1.98), (4.85, 1.98), stroke: 0.7pt + slate-s, mark: arrow(slate-s))
  line((0.65, 1.98), (0.65, 3.60), stroke: 0.7pt + slate-s, mark: arrow(slate-s))
  bezier((1.00, 3.12), (2.75, 2.15), (1.45, 2.20), (2.15, 2.15), stroke: 1.0pt + orange-s)
  bezier((2.75, 2.15), (4.50, 3.12), (3.35, 2.15), (4.05, 2.20), stroke: 1.0pt + orange-s)
  content((1.65, 3.45), tiny(text(fill: orange-s)[舍入抵消]))
  content((3.90, 3.45), tiny(text(fill: orange-s)[截断误差]))
  content((4.55, 1.70), tiny[步长 $h$])

  card(draw, (0.30, 0.35), (5.20, 1.45),
    [#small[截断与舍入误差相互掣肘]],
    bg: orange-f, c: orange-s)

  // 中栏：符号代数微分
  rect((6.05, 0.0), (11.55, 7.1), radius: 0.16, fill: slate-f, stroke: 0.8pt + slate-s)
  content((8.80, 6.62), text(fill: slate-s)[符号代数微分])

  card(draw, (7.45, 5.05), (10.15, 6.05), [$(u dot v)'$], bg: white, c: slate-s)
  card(draw, (6.35, 3.40), (8.55, 4.35), [$u' dot v$], bg: white, c: slate-s)
  card(draw, (9.05, 3.40), (11.25, 4.35), [$u dot v'$], bg: white, c: slate-s)
  line((8.35, 5.05), (7.55, 4.35), stroke: 0.8pt + slate-s, mark: arrow(slate-s))
  line((9.25, 5.05), (10.05, 4.35), stroke: 0.8pt + slate-s, mark: arrow(slate-s))

  card(draw, (6.35, 2.00), (8.55, 2.85), tiny[子式 $z_k$ 副本], bg: orange-f, c: orange-s)
  card(draw, (9.05, 2.00), (11.25, 2.85), tiny[子式 $z_k$ 副本], bg: orange-f, c: orange-s)
  line((7.45, 3.40), (7.45, 2.85), stroke: 0.8pt + orange-s, mark: arrow(orange-s))
  line((10.15, 3.40), (10.15, 2.85), stroke: 0.8pt + orange-s, mark: arrow(orange-s))

  card(draw, (6.35, 0.35), (11.25, 1.45),
    [#small[公共子式随深度指数膨胀]],
    bg: orange-f, c: orange-s)

  // 右栏：自动微分计算图
  rect((12.10, 0.0), (17.60, 7.1), radius: 0.16, fill: slate-f, stroke: 0.8pt + blue-s)
  content((14.85, 6.62), text(fill: blue-s)[自动微分计算图])

  card(draw, (12.40, 3.70), (13.65, 4.65), [$x$], bg: white, c: slate-s)
  card(draw, (14.15, 3.70), (15.65, 4.65), tiny[共享 $v_1$], bg: blue-f, c: blue-s)
  card(draw, (16.15, 4.85), (17.30, 5.75), [$v_2$], bg: white, c: blue-s)
  card(draw, (16.15, 2.55), (17.30, 3.45), [$v_3$], bg: white, c: blue-s)

  line((13.65, 4.18), (14.15, 4.18), stroke: 0.85pt + blue-s, mark: arrow(blue-s))
  line((15.65, 4.40), (16.15, 5.15), stroke: 0.85pt + blue-s, mark: arrow(blue-s))
  line((15.65, 3.95), (16.15, 3.15), stroke: 0.85pt + blue-s, mark: arrow(blue-s))

  card(draw, (12.40, 0.35), (17.30, 1.75),
    [#small[逐算子局部导数与数值复用]\ #tiny[机器精度且兼容宿主控制流]],
    bg: green-f, c: green-s)
})
