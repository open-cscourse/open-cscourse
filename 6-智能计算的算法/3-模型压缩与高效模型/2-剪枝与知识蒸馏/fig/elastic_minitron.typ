// 结构化深宽嵌套裁剪配合轻量恢复蒸馏衍生多档位模型族
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 阶段 1 预训练大模型
  box_node(draw, (0.0, 0.45), (3.70, 6.15),
    [
      #text(weight: "bold", fill: c_grey)[全尺寸预训练网] \
      #v(4pt)
      #small[层深 $L$ 层结构 \ 隐藏维 $d_"model"$ \ 前馈维 $d_"ff"$ \ \ 仅需一次预训练]
    ],
    bg: bg_grey, c: c_grey)

  line((3.70, 3.30), (4.35, 3.30), stroke: 0.9pt + c_blue, mark: arrow(c_blue))

  // 阶段 2 结构化深宽裁剪
  rect((4.35, 0.45), (9.75, 6.15), radius: 0.16, fill: bg_blue.lighten(55%), stroke: 0.9pt + c_blue)
  content((7.05, 5.62), anchor: "center", text(weight: "bold", fill: c_blue)[校准排序与深宽嵌套裁剪])

  box_node(draw, (4.70, 3.35), (9.40, 5.05),
    [
      #text(weight: "bold", fill: c_blue)[层深整层裁剪] \
      #small[按去层前后相似度剔除冗余层]
    ],
    bg: white, c: c_blue, w: 0.75pt)

  box_node(draw, (4.70, 0.85), (9.40, 2.95),
    [
      #text(weight: "bold", fill: c_blue)[宽度前缀切片] \
      #small[按激活范数重排通道与神经元 \ 直接切片收缩为纯稠密子矩阵]
    ],
    bg: white, c: c_blue, w: 0.75pt)

  line((9.75, 3.30), (10.40, 3.30), stroke: 0.9pt + c_orange, mark: arrow(c_orange))

  // 阶段 3 轻量蒸馏恢复
  box_node(draw, (10.40, 1.35), (13.65, 5.25),
    [
      #text(weight: "bold", fill: c_orange)[轻量蒸馏恢复] \
      #v(3pt)
      #small[原基座充当教师 \ 仅用 1% 至 3% 词元 \ 弥合结构裁剪误差]
    ],
    bg: bg_orange, c: c_orange)

  // 阶段 4 多档位稠密模型族
  line((13.65, 4.30), (14.35, 5.30), stroke: 0.85pt + c_green, mark: arrow(c_green))
  line((13.65, 3.30), (14.35, 3.30), stroke: 0.85pt + c_green, mark: arrow(c_green))
  line((13.65, 2.30), (14.35, 1.30), stroke: 0.85pt + c_green, mark: arrow(c_green))

  box_node(draw, (14.35, 4.60), (17.60, 6.05),
    small(text(weight: "bold", fill: c_green)[云端 8B 稠密子网]),
    bg: bg_green, c: c_green)
  box_node(draw, (14.35, 2.58), (17.60, 4.02),
    small(text(weight: "bold", fill: c_green)[车载 4B 稠密子网]),
    bg: bg_green, c: c_green)
  box_node(draw, (14.35, 0.55), (17.60, 2.00),
    small(text(weight: "bold", fill: c_green)[端侧 1.5B 稠密子网]),
    bg: bg_green, c: c_green)
})
