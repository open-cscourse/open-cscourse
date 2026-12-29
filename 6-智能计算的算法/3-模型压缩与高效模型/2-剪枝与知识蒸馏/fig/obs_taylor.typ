// 二阶泰勒展开等高线几何与最优脑外科手术联动补偿原理
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左侧参数空间等高线面板
  rect((0.0, 0.0), (8.40, 7.10), radius: 0.16, fill: bg_grey, stroke: 0.85pt + c_grey)
  content((4.20, 6.50), anchor: "center", text(weight: "bold")[损失曲面等高线与置零投影对比])

  // 坐标轴 w1, w2
  line((1.10, 1.00), (7.60, 1.00), stroke: 0.8pt + c_grey, mark: arrow(c_grey))
  line((2.20, 0.65), (2.20, 5.85), stroke: 0.8pt + c_grey, mark: arrow(c_grey))
  content((7.35, 0.62), anchor: "center", small[$w_1$])
  content((1.75, 5.65), anchor: "center", small[$w_2$])

  // 倾斜耦合椭圆等高线（以极小点 w* = (4.10, 2.55) 为中心旋转 35 度）
  let cx = 4.10
  let cy = 2.55
  group({
    translate((cx, cy))
    rotate(34deg)
    circle((0, 0), radius: (2.85, 1.25), stroke: (paint: c_orange.lighten(20%), thickness: 0.8pt, dash: "dashed"), fill: none)
    circle((0, 0), radius: (2.15, 0.90), stroke: 0.9pt + c_blue, fill: bg_blue.lighten(60%))
    circle((0, 0), radius: (1.10, 0.45), stroke: 0.8pt + c_grey, fill: white)
  })

  // 极小点 w*
  circle((cx, cy), radius: 0.10, fill: ink, stroke: none)
  content((cx + 0.45, cy - 0.25), anchor: "center", small[$w^*$])

  // 直接置零 w1 -> 0（保持 w2 不变，落到外层高损失等高线）
  let y_direct = cy
  line((cx, cy), (2.20, y_direct), stroke: (paint: c_orange, thickness: 0.95pt, dash: "dashed"), mark: arrow(c_orange))
  circle((2.20, y_direct), radius: 0.10, fill: c_orange, stroke: none)
  content((1.28, 2.55), anchor: "center", small(text(fill: c_orange)[仅置零]))

  // OBS 联动补偿（置零 w1 同时调整 w2 至内层切点）
  let y_obs = 3.82
  line((cx, cy), (2.20, y_obs), stroke: 1.05pt + c_green, mark: arrow(c_green))
  circle((2.20, y_obs), radius: 0.11, fill: c_green, stroke: none)
  content((4.65, 4.75), anchor: "center", small(text(fill: c_green)[联动补偿 $delta w^*$]))

  // 右侧三阶准则演进卡片
  box_node(draw, (8.95, 5.05), (17.50, 7.10),
    [
      #text(weight: "bold", fill: c_grey)[零阶幅值准则] \
      #small[假设曲率各向同性 $H = c I$，得分 $S_i = |w_i|$]
    ],
    bg: bg_grey, c: c_grey)

  box_node(draw, (8.95, 2.65), (17.50, 4.75),
    [
      #text(weight: "bold", fill: c_orange)[二阶对角近似 OBD] \
      #small[忽略参数间非对角耦合，得分 $S_i = frac(1, 2) H_(i i) w_i^2$]
    ],
    bg: bg_orange, c: c_orange)

  box_node(draw, (8.95, 0.0), (17.50, 2.35),
    [
      #text(weight: "bold", fill: c_blue)[全海森逆联动补偿 OBS] \
      #small[$S_i = frac(w_i^2, 2 [H^(-1)]_(i i)), quad delta w^* = -frac(w_i, [H^(-1)]_(i i)) H^(-1) e_i$]
    ],
    bg: bg_blue, c: c_blue)
})
