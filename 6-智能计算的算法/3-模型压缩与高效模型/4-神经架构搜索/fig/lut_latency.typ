// 逐层算子硬件延迟查找表构建与可微期望延迟计算。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  box_node(draw, (0.0, 1.6), (4.4, 4.4),
    [目标芯片离线实测 \ #small[仅测 $L times |cal(O)|$ 项] \ #small[单算子耗时与内存]],
    fill_c: orange_f, stroke_c: orange_s)

  line((4.4, 3.0), (5.2, 3.0), stroke: 0.9pt + orange_s, mark: arrow(orange_s))

  rect((5.2, 0.4), (11.2, 5.6), radius: 0.16, fill: slate_f, stroke: 0.85pt + slate_s)
  content((8.2, 5.12), anchor: "center", [逐层延迟查找表 $"LUT"(l, o)$])

  box_node(draw, (5.6, 3.6), (10.8, 4.6), [第 $1$ 层融合卷积 $1.1$ 毫秒], fill_c: blue_f, stroke_c: blue_s)
  box_node(draw, (5.6, 2.2), (10.8, 3.2), [第 $2$ 层倒残差块 $1.5$ 毫秒], fill_c: blue_f, stroke_c: blue_s)
  box_node(draw, (5.6, 0.8), (10.8, 1.8), [第 $L$ 层大核模块 $1.9$ 毫秒], fill_c: white, stroke_c: slate_s)

  line((11.2, 4.1), (12.0, 4.1), stroke: 0.9pt + green_s, mark: arrow(green_s))
  box_node(draw, (12.0, 3.2), (17.2, 5.2),
    [离散子网微秒级累加 \ #small[$hat("Lat")(a) = T_("stem") + sum_l "LUT"(l, o_l)$]],
    fill_c: green_f, stroke_c: green_s)

  line((11.2, 1.8), (12.0, 1.8), stroke: 0.9pt + blue_s, mark: arrow(blue_s))
  box_node(draw, (12.0, 0.7), (17.2, 2.7),
    [连续松弛可微期望正则 \ #small[$EE["Lat"] = sum_l sum_o p_(l,o) "LUT"(l, o)$]],
    fill_c: blue_f, stroke_c: blue_s)
})
