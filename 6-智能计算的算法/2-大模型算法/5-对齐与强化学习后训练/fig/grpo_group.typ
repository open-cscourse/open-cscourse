// 组相对策略优化的同题并行采样与无评论家优势标准化。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  box_node(draw, (0.0, 2.1), (3.4, 4.7),
    [同一推理题 $q$ \ #note[旧策略并行 \ 采样 $G$ 条轨迹]],
    fg: slate_fg, bg: slate_bg)

  // 三条代表性候选轨迹与确定性验证器得分
  box_node(draw, (4.1, 4.8), (8.1, 6.1),
    [轨迹 $o_1$ 验证通过],
    fg: blue_fg, bg: blue_bg)
  box_node(draw, (8.8, 4.8), (11.2, 6.1),
    [$r_1 = +1$],
    fg: green_fg, bg: green_bg)

  box_node(draw, (4.1, 2.9), (8.1, 4.2),
    [轨迹 $o_2$ 答案错误],
    fg: slate_fg, bg: slate_bg)
  box_node(draw, (8.8, 2.9), (11.2, 4.2),
    [$r_2 = 0$],
    fg: orange_fg, bg: orange_bg)

  content((6.1, 2.45), anchor: "center", note[$dots.v$])

  box_node(draw, (4.1, 0.8), (8.1, 2.1),
    [轨迹 $o_G$ 验证通过],
    fg: blue_fg, bg: blue_bg)
  box_node(draw, (8.8, 0.8), (11.2, 2.1),
    [$r_G = +1$],
    fg: green_fg, bg: green_bg)

  line((3.4, 4.0), (4.1, 5.45), stroke: 0.8pt + slate_fg, mark: arrow(slate_fg))
  line((3.4, 3.4), (4.1, 3.55), stroke: 0.8pt + slate_fg, mark: arrow(slate_fg))
  line((3.4, 2.8), (4.1, 1.45), stroke: 0.8pt + slate_fg, mark: arrow(slate_fg))

  line((8.1, 5.45), (8.8, 5.45), stroke: 0.8pt + green_fg, mark: arrow(green_fg))
  line((8.1, 3.55), (8.8, 3.55), stroke: 0.8pt + orange_fg, mark: arrow(orange_fg))
  line((8.1, 1.45), (8.8, 1.45), stroke: 0.8pt + green_fg, mark: arrow(green_fg))

  box_node(draw, (12.0, 1.4), (17.6, 5.4),
    [组内标准化相对优势 \ $hat(A)_(i, t) = (r_i - mu_r) / (sigma_r + epsilon.alt)$ \ #note[彻底省去价值评论家 $V_psi$ \ 截断并附加散度更新 $pi_theta$]],
    fg: blue_fg, bg: blue_bg)

  line((11.2, 5.45), (12.0, 4.3), stroke: 0.85pt + blue_fg, mark: arrow(blue_fg))
  line((11.2, 3.55), (12.0, 3.4), stroke: 0.85pt + blue_fg, mark: arrow(blue_fg))
  line((11.2, 1.45), (12.0, 2.5), stroke: 0.85pt + blue_fg, mark: arrow(blue_fg))

  content((8.8, 0.2), anchor: "center",
    note[确定性规则验证器免疫刷分漏洞，配合组内基线使 $7$B 模型静态状态从 $252$ GB 降至 $126$ GB])
})
