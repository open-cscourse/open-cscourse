// 前向模式（JVP）与反向模式（VJP）在经典标量函数 y = ln(x1) + x1*x2 - sin(x2)（于 x1=2, x2=5 处）的对照图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.2

  // 左侧面板：前向模式（沿输入到输出同步传播数值与切向导数，设 dot(x1)=1, dot(x2)=0）
  rect((0, 0.55), (6.85, 6.2), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((3.42, 5.9), anchor: "center", text(fill: accent)[*前向模式（单次遍历仅得对 x#sub[1] 的偏导）*])

  // 节点坐标（左图）
  let node(x, y, body, is_hi) = unit(draw, (x - 0.96, y - 0.36), (x + 0.96, y + 0.36), tiny(body), new: is_hi, w: 0.75pt)
  node(1.08, 4.75, [$x_1 = 2$\ $dot(x)_1 = 1$], true)
  node(1.08, 1.85, [$x_2 = 5$\ $dot(x)_2 = 0$], false)
  node(3.42, 5.10, [$v_1 = ln x_1 approx 0.69$\ $dot(v)_1 = 0.5$], true)
  node(3.42, 3.35, [$v_2 = x_1 x_2 = 10$\ $dot(v)_2 = 5$], true)
  node(3.42, 1.55, [$v_3 = sin x_2 approx -0.96$\ $dot(v)_3 = 0$], false)
  node(5.76, 4.25, [$v_4 = v_1 + v_2$\ $dot(v)_4 = 5.5$], true)
  node(5.76, 2.25, [$y = v_4 - v_3$\ $dot(y) = 5.5$], true)

  // 连边（左图）
  line((2.04, 4.90), (2.46, 5.05), stroke: 0.8pt + accent, mark: arrow(accent))
  line((2.04, 4.55), (2.46, 3.55), stroke: 0.8pt + accent, mark: arrow(accent))
  line((2.04, 2.05), (2.46, 3.15), stroke: 0.8pt + ink, mark: arrow(ink))
  line((2.04, 1.75), (2.46, 1.60), stroke: 0.8pt + ink, mark: arrow(ink))
  line((4.38, 4.95), (4.80, 4.45), stroke: 0.8pt + accent, mark: arrow(accent))
  line((4.38, 3.50), (4.80, 4.05), stroke: 0.8pt + accent, mark: arrow(accent))
  line((5.76, 3.89), (5.76, 2.61), stroke: 0.8pt + accent, mark: arrow(accent))
  line((4.38, 1.65), (4.80, 2.10), stroke: 0.8pt + ink, mark: arrow(ink))

  content((3.42, 0.85), anchor: "center", tiny[若需再求对 $x_2$ 的偏导，须令 $dot(x)_1 = 0, dot(x)_2 = 1$ 重跑一遍])

  // 右侧面板：反向模式（从 overline(y)=1 反向回传伴随变量，一次遍历同时得全部偏导）
  let dx = 7.35
  rect((dx, 0.55), (W, 6.2), radius: 0.12, stroke: 0.85pt + warn, fill: warn.lighten(96%))
  content((dx + 3.42, 5.9), anchor: "center", text(fill: warn)[*反向模式（单次反向同时得全部输入偏导）*])

  let rnode(x, y, body, is_out) = unit(draw, (dx + x - 0.96, y - 0.36), (dx + x + 0.96, y + 0.36), tiny(body),
    bg: if is_out { warn.lighten(88%) } else { white }, c: if is_out { warn } else { ink }, w: 0.75pt)
  rnode(1.08, 4.75, [$overline(x)_1 = 0.5 + 5$\ $= 5.5$], true)
  rnode(1.08, 1.85, [$overline(x)_2 = 2 - cos 5$\ $approx 1.72$], true)
  rnode(3.42, 5.10, [$v_1 = ln x_1$\ $overline(v)_1 = 1$], false)
  rnode(3.42, 3.35, [$v_2 = x_1 x_2$\ $overline(v)_2 = 1$], false)
  rnode(3.42, 1.55, [$v_3 = sin x_2$\ $overline(v)_3 = -1$], false)
  rnode(5.76, 4.25, [$v_4 = v_1 + v_2$\ $overline(v)_4 = 1$], false)
  rnode(5.76, 2.25, [$y = v_4 - v_3$\ $overline(y) = 1$], true)

  // 反向连边（从右向左，用红色标出梯度流向）
  line((dx + 2.46, 5.05), (dx + 2.04, 4.90), stroke: 0.85pt + warn, mark: arrow(warn))
  line((dx + 2.46, 3.55), (dx + 2.04, 4.55), stroke: 0.85pt + warn, mark: arrow(warn))
  line((dx + 2.46, 3.15), (dx + 2.04, 2.05), stroke: 0.85pt + warn, mark: arrow(warn))
  line((dx + 2.46, 1.60), (dx + 2.04, 1.75), stroke: 0.85pt + warn, mark: arrow(warn))
  line((dx + 4.80, 4.45), (dx + 4.38, 4.95), stroke: 0.85pt + warn, mark: arrow(warn))
  line((dx + 4.80, 4.05), (dx + 4.38, 3.50), stroke: 0.85pt + warn, mark: arrow(warn))
  line((dx + 5.76, 2.61), (dx + 5.76, 3.89), stroke: 0.85pt + warn, mark: arrow(warn))
  line((dx + 4.80, 2.10), (dx + 4.38, 1.65), stroke: 0.85pt + warn, mark: arrow(warn))

  content((dx + 3.42, 0.85), anchor: "center", tiny[$x_1$ 与 $x_2$ 各有两条流出路径，反向回传时须将两路贡献相加])

  content((W / 2, 0.15), anchor: "center",
    small[输入维度 n 远大于输出维度 m（标量损失 m = 1）时，反向模式只需一次反向遍历即可求得全部梯度])
})
