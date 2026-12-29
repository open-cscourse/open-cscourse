// 自回归生成的马尔可夫决策展开与逆序广义优势估计。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 顶部：前向自回归词元采样轨迹
  box_node(draw, (0.0, 4.2), (3.8, 6.2),
    [状态 $s_1 = x$ \ #note[输入提示序列]],
    fg: slate_fg, bg: slate_bg)

  line((3.8, 5.2), (4.8, 5.2), stroke: 0.85pt + blue_fg, mark: arrow(blue_fg))
  content((4.3, 5.65), anchor: "center", note[$pi_theta (y_1 | s_1)$])

  box_node(draw, (4.8, 4.2), (9.2, 6.2),
    [状态 $s_2 = (x, y_1)$ \ #note[确定性前缀拼接]],
    fg: blue_fg, bg: blue_bg)

  line((9.2, 5.2), (10.2, 5.2), stroke: (paint: blue_fg, thickness: 0.85pt, dash: "dashed"), mark: arrow(blue_fg))

  box_node(draw, (10.2, 4.2), (14.2, 6.2),
    [终态 $s_T, y_T$ \ #note[生成完整轨迹]],
    fg: blue_fg, bg: blue_bg)

  line((14.2, 5.2), (15.0, 5.2), stroke: 0.85pt + green_fg, mark: arrow(green_fg))

  box_node(draw, (15.0, 4.2), (18.0, 6.2),
    [序列奖励 \ $R(x, y)$],
    fg: green_fg, bg: green_bg)

  // 底部：价值评论家基线与逆序 GAE 优势递推
  box_node(draw, (0.0, 1.1), (3.8, 3.1),
    [广义优势 $hat(A)_1$ \ #note[$delta_1 + gamma lambda hat(A)_2$]],
    fg: orange_fg, bg: orange_bg)

  box_node(draw, (4.8, 1.1), (9.2, 3.1),
    [评论家基线 $V_psi (s_t)$ \ #note[$delta_t = r_t + gamma V_(t+1) - V_t$]],
    fg: orange_fg, bg: orange_bg)

  box_node(draw, (10.2, 1.1), (14.2, 3.1),
    [末尾优势 $hat(A)_T$ \ #note[$delta_T = R - V_psi (s_T)$]],
    fg: orange_fg, bg: orange_bg)

  // 纵向估值箭头与逆序递推箭头
  line((1.9, 4.2), (1.9, 3.1), stroke: 0.8pt + slate_fg, mark: arrow(slate_fg))
  line((7.0, 4.2), (7.0, 3.1), stroke: 0.8pt + slate_fg, mark: arrow(slate_fg))
  line((12.2, 4.2), (12.2, 3.1), stroke: 0.8pt + slate_fg, mark: arrow(slate_fg))
  line((16.5, 4.2), (16.5, 2.1), (14.2, 2.1), stroke: 0.85pt + green_fg, mark: arrow(green_fg))

  line((10.2, 2.1), (9.2, 2.1), stroke: 0.9pt + orange_fg, mark: arrow(orange_fg))
  line((4.8, 2.1), (3.8, 2.1), stroke: 0.9pt + orange_fg, mark: arrow(orange_fg))

  content((9.0, 0.35), anchor: "center",
    note[前向按词元采样探索完整序列，反向以线性时间逆序递推词元优势并减去状态基线])
})
