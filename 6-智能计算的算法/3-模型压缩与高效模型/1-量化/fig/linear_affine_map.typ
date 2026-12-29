// 对称线性量化与带零点非对称仿射量化的数轴映射对比。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 上通道：对称线性量化（z = 0，偏态区间浪费负半轴码字）
  rect((0, 3.60), (16.40, 6.60), radius: 0.14, fill: slt_bg, stroke: 0.8pt + slt_s)
  content((8.20, 6.12), anchor: "center", small[*对称线性量化（固定零点 $z = 0$，偏态激活区间 $[-0.8, +3.2]$）*])

  // 实数轴 [-3.2, +3.2]
  line((1.40, 4.95), (15.00, 4.95), stroke: 0.85pt + ink)
  // 负半轴空置区间 [-3.2, -0.8] -> 占 2.4 / 6.4 = 37.5% -> 宽 4.50
  rect((2.20, 4.68), (6.70, 5.22), fill: org_bg, stroke: 0.75pt + org_s)
  content((4.45, 4.95), anchor: "center", tiny(text(fill: org_s)[空置整数码字]))
  // 有效区间 [-0.8, +3.2] -> 占 4.0 / 6.4 = 62.5% -> 宽 7.50
  rect((6.70, 4.68), (14.20, 5.22), fill: blue_bg, stroke: 0.75pt + blue_s)
  content((10.45, 4.95), anchor: "center", tiny(text(fill: blue_s)[实际有效激活区间]))

  // 零点刻度 x = 0 在 2.20 + 6.00 = 8.20
  line((8.20, 4.48), (8.20, 5.42), stroke: 1.0pt + ink)
  content((8.20, 5.48), anchor: "south", tiny[$x = 0$])
  content((2.20, 4.54), anchor: "north", tiny[$-3.2$])
  content((6.70, 4.54), anchor: "north", tiny[$-0.8$])
  content((14.20, 4.54), anchor: "north", tiny[$+3.2$])
  content((11.20, 4.02), anchor: "center", tiny[对称区间被迫扩至 $[-3.2, +3.2]$，步长 $s$ 被拉宽])

  // 下通道：非对称仿射量化（零点偏移 z 贴合有效值域且精确对零）
  rect((0, 0), (16.40, 3.22), radius: 0.14, fill: slt_bg, stroke: 0.85pt + blue_s)
  content((8.20, 2.76), anchor: "center", small(text(fill: blue_s)[*非对称仿射量化（$q = "clip"(floor(x / s + 0.5) + z)$，零点精确对零）*]))

  // 实数有效轴 [-0.8, +3.2] 铺满 2.20..14.20 (宽 12.00)
  rect((2.20, 1.86), (14.20, 2.26), fill: blue_bg, stroke: 0.75pt + blue_s)
  // x = 0 位于 2.20 + (0.8 / 4.0) * 12.00 = 4.60
  line((4.60, 1.76), (4.60, 2.36), stroke: 1.0pt + grn_s)
  content((2.20, 2.32), anchor: "south", tiny[$x_min = -0.8$])
  content((4.60, 2.34), anchor: "south", tiny(text(fill: grn_s)[$x = 0$]))
  content((14.20, 2.32), anchor: "south", tiny[$x_max = +3.2$])

  // 整数网格轴 [q_min, q_max]
  line((2.20, 0.92), (14.20, 0.92), stroke: 0.9pt + ink)
  for k in range(11) {
    let xk = 2.20 + k * 1.20
    line((xk, 0.78), (xk, 1.06), stroke: 0.75pt + ink)
  }
  line((4.60, 1.72), (4.60, 1.12), stroke: 0.95pt + grn_s, mark: arrow(grn_s))
  content((2.20, 0.68), anchor: "north", tiny[$q_min = 0$])
  content((4.60, 0.68), anchor: "north", tiny(text(fill: grn_s)[整数零点 $z$（无损对零）]))
  content((14.20, 0.68), anchor: "north", tiny[$q_max = 2^b - 1$])
})
