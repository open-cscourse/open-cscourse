// 高温软标签响应蒸馏与中间层特征投影对齐架构
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 输入样本
  box_node(draw, (0.0, 1.90), (2.25, 4.60),
    [
      #text(weight: "bold", fill: c_grey)[输入样本] \
      #small[图像或词元 $x$]
    ],
    bg: bg_grey, c: c_grey)

  // 教师分支（上）
  line((2.25, 3.85), (2.95, 5.10), stroke: 0.85pt + c_grey, mark: arrow(c_grey))
  box_node(draw, (2.95, 4.30), (7.85, 6.20),
    [
      #text(weight: "bold", fill: c_grey)[冻结高容量教师] \
      #small[宽表征 $h^((t))$ 与对数几率 $z^((t))$]
    ],
    bg: bg_grey, c: c_grey)

  // 学生分支（下）
  line((2.25, 2.65), (2.95, 1.40), stroke: 0.85pt + c_blue, mark: arrow(c_blue))
  box_node(draw, (2.95, 0.30), (7.85, 2.20),
    [
      #text(weight: "bold", fill: c_blue)[待训紧凑学生] \
      #small[窄表征 $h^((s))$ 与对数几率 $z^((s))$]
    ],
    bg: bg_blue, c: c_blue)

  // 中间层特征投影对齐
  line((5.40, 4.30), (5.40, 3.85), stroke: (paint: c_orange, thickness: 0.9pt, dash: "dashed"))
  line((5.40, 2.65), (5.40, 2.20), stroke: (paint: c_orange, thickness: 0.9pt, dash: "dashed"))
  box_node(draw, (2.70, 2.65), (8.10, 3.85),
    small(text(fill: c_orange)[特征投影对齐 $norm(h^((t)) - g_phi (h^((s))))_2^2$]),
    bg: bg_orange, c: c_orange, w: 0.75pt)

  // 高温软化输出
  line((7.85, 5.25), (8.55, 5.25), stroke: 0.85pt + c_orange, mark: arrow(c_orange))
  box_node(draw, (8.55, 4.30), (12.95, 6.20),
    [
      #text(weight: "bold", fill: c_orange)[高温软标签 $p^((t))(T)$] \
      #small[$T > 1$ 暴露类间相似暗知识]
    ],
    bg: bg_orange, c: c_orange)

  line((7.85, 1.25), (8.55, 1.25), stroke: 0.85pt + c_blue, mark: arrow(c_blue))
  box_node(draw, (8.55, 0.30), (12.95, 2.20),
    [
      #text(weight: "bold", fill: c_blue)[学生软输出 $p^((s))(T)$] \
      #small[兼顾常温硬预测 $p^((s))(1)$]
    ],
    bg: bg_blue, c: c_blue)

  // 右侧联合蒸馏损失
  line((12.95, 5.10), (13.65, 4.25), stroke: 0.9pt + c_green, mark: arrow(c_green))
  line((12.95, 1.40), (13.65, 2.25), stroke: 0.9pt + c_green, mark: arrow(c_green))

  box_node(draw, (13.65, 0.85), (17.60, 5.65),
    [
      #text(weight: "bold", fill: c_green)[联合蒸馏目标] \
      #v(4pt)
      #small[软散度乘 $T^2$ 补偿梯度 \ $alpha T^2 "KL"(p^((t)) || p^((s)))$ \ \ 叠加硬标签交叉熵 \ $(1 - alpha) cal(L)_"CE"$]
    ],
    bg: bg_green, c: c_green)
})
