// 在线人类反馈强化学习的四模型协同循环与静态显存账本。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  box_node(draw, (0.0, 2.7), (2.7, 4.5),
    [提示分布 \ #note[输入问题 $x$]],
    fg: slate_fg, bg: slate_bg)

  line((2.7, 3.6), (3.3, 3.6), stroke: 0.85pt + slate_fg, mark: arrow(slate_fg))

  box_node(draw, (3.3, 2.3), (7.3, 4.9),
    [演员策略 $pi_theta$ \ #note[可训练状态 $16 P$ GB \ 在线采样生成回答 $y$]],
    fg: blue_fg, bg: blue_bg)

  // 中间三路评分与估值模型
  box_node(draw, (8.1, 4.8), (12.7, 6.5),
    [奖励模型 $r_phi (x, y)$ \ #note[冻结权重 $2 P$ GB]],
    fg: green_fg, bg: green_bg)

  box_node(draw, (8.1, 2.75), (12.7, 4.45),
    [参考策略 $pi_"ref" (y | x)$ \ #note[冻结权重 $2 P$ GB]],
    fg: slate_fg, bg: slate_bg)

  box_node(draw, (8.1, 0.7), (12.7, 2.4),
    [价值评论家 $V_psi (s_t)$ \ #note[可训练状态 $16 P$ GB]],
    fg: orange_fg, bg: orange_bg)

  line((7.3, 4.2), (8.1, 5.65), stroke: 0.85pt + green_fg, mark: arrow(green_fg))
  line((7.3, 3.6), (8.1, 3.6), stroke: 0.85pt + slate_fg, mark: arrow(slate_fg))
  line((7.3, 3.0), (8.1, 1.55), stroke: 0.85pt + orange_fg, mark: arrow(orange_fg))

  box_node(draw, (13.5, 1.7), (17.5, 5.5),
    [截断与散度更新 \ #note[奖励减散度惩罚 \ 逆序递推优势 $hat(A)_t$ \ 同步更新 $pi_theta$ 与 $V_psi$]],
    fg: blue_fg, bg: blue_bg)

  line((12.7, 5.65), (13.5, 4.4), stroke: 0.85pt + green_fg, mark: arrow(green_fg))
  line((12.7, 3.6), (13.5, 3.6), stroke: 0.85pt + slate_fg, mark: arrow(slate_fg))
  line((12.7, 1.55), (13.5, 2.8), stroke: 0.85pt + orange_fg, mark: arrow(orange_fg))

  // 反向更新闭环虚线
  line((15.5, 5.5), (15.5, 6.95), (5.3, 6.95), (5.3, 4.9),
    stroke: (paint: blue_fg, thickness: 0.85pt, dash: "dashed"), mark: arrow(blue_fg))

  content((8.8, 0.15), anchor: "center",
    note[四套同规模模型常驻显存，混合精度静态状态合计 $36 P$ GB])
})
