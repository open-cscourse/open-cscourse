// 直接偏好优化的闭式奖励映射与配分函数抵消数据流。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  box_node(draw, (0.0, 1.9), (3.5, 4.5),
    [成对偏好数据 \ #note[同一提示 $x$ 下 \ 优选 $y_w$ 与劣选 $y_l$]],
    fg: slate_fg, bg: slate_bg)

  box_node(draw, (4.2, 3.5), (8.6, 5.4),
    [当前策略 $pi_theta (y | x)$ \ #note[可训练状态 $16 P$ GB]],
    fg: blue_fg, bg: blue_bg)

  box_node(draw, (4.2, 1.0), (8.6, 2.9),
    [参考策略 $pi_"ref" (y | x)$ \ #note[冻结权重 $2 P$ GB]],
    fg: slate_fg, bg: slate_bg)

  line((3.5, 3.7), (4.2, 4.45), stroke: 0.85pt + blue_fg, mark: arrow(blue_fg))
  line((3.5, 2.7), (4.2, 1.95), stroke: 0.85pt + slate_fg, mark: arrow(slate_fg))

  box_node(draw, (9.3, 1.8), (13.6, 4.6),
    [构造隐式奖励差 \ #note[$hat(r)_theta = beta ln(pi_theta / pi_"ref")$ \ 相减消去配分函数 $Z(x)$]],
    fg: green_fg, bg: green_bg)

  line((8.6, 4.45), (9.3, 3.7), stroke: 0.85pt + blue_fg, mark: arrow(blue_fg))
  line((8.6, 1.95), (9.3, 2.7), stroke: 0.85pt + slate_fg, mark: arrow(slate_fg))

  box_node(draw, (14.3, 1.8), (17.7, 4.6),
    [交叉熵反传 \ #note[$-ln sigma(hat(r)_w - hat(r)_l)$ \ 错排自动放大权重]],
    fg: orange_fg, bg: orange_bg)

  line((13.6, 3.2), (14.3, 3.2), stroke: 0.85pt + green_fg, mark: arrow(green_fg))

  line((16.0, 4.6), (16.0, 5.9), (6.4, 5.9), (6.4, 5.4),
    stroke: (paint: orange_fg, thickness: 0.85pt, dash: "dashed"), mark: arrow(orange_fg))

  content((8.85, 0.35), anchor: "center",
    note[闭式反解绕开显式奖励模型与评论家，静态模型状态显存减半至 $18 P$ GB])
})
