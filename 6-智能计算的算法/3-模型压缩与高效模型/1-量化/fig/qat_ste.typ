// 量化感知训练伪量化前反向通路与直通估计器门限导数窗口。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左面板：伪量化前反向计算图
  rect((0, 0), (9.20, 6.50), radius: 0.14, fill: slt_bg, stroke: 0.8pt + slt_s)
  content((4.60, 6.04), anchor: "center", small[*量化感知训练伪量化前反向通路*])

  unit(draw, (0.34, 4.30), (3.84, 5.45),
    tiny[全精度主权重 $W$ \ （已折叠批归一化）], bg: white, c: slt_s, w: 0.75pt)

  unit(draw, (0.34, 2.75), (3.84, 3.85),
    tiny[可学习步长 $s$ \ （LSQ 联合更新）], bg: blue_bg, c: blue_s, w: 0.75pt)

  unit(draw, (4.55, 3.25), (7.55, 4.90),
    tiny[*伪量化节点* \ 取整再反量化 \ 输出阶梯 $hat(W)$], bg: grn_bg, c: grn_s, w: 0.85pt)

  unit(draw, (0.34, 0.55), (3.84, 1.70),
    tiny[前层伪量化激活 $hat(X)$], bg: white, c: slt_s, w: 0.75pt)

  unit(draw, (4.55, 0.55), (8.86, 1.70),
    tiny[浮点算子 $Y = hat(X) hat(W)^top$], bg: blue_bg, c: blue_s, w: 0.8pt)

  // 前向箭头
  line((3.84, 4.78), (4.52, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))
  line((3.84, 3.35), (4.52, 3.72), stroke: 0.85pt + blue_s, mark: arrow(blue_s))
  line((6.85, 3.25), (6.85, 1.73), stroke: 0.85pt + ink, mark: arrow(ink))
  content((7.85, 2.52), anchor: "center", tiny[前向 $hat(W)$])
  line((3.84, 1.12), (4.52, 1.12), stroke: 0.85pt + ink, mark: arrow(ink))

  // 反向 STE 梯度虚线箭头
  line((5.60, 1.73), (5.60, 3.22), stroke: (paint: org_s, thickness: 0.9pt, dash: "dashed"), mark: arrow(org_s))
  line((4.52, 4.70), (3.88, 5.10), stroke: (paint: org_s, thickness: 0.9pt, dash: "dashed"), mark: arrow(org_s))
  line((4.52, 3.45), (3.88, 3.05), stroke: (paint: org_s, thickness: 0.9pt, dash: "dashed"), mark: arrow(org_s))
  content((4.65, 2.40), anchor: "center", tiny(text(fill: org_s)[STE 梯度]))

  // 右面板：前向阶梯与反向 STE 导数窗口
  let dx = 9.60
  let rw = 7.80
  rect((dx, 0), (dx + rw, 6.50), radius: 0.14, fill: slt_bg, stroke: 0.85pt + blue_s)
  content((dx + rw / 2, 6.04), anchor: "center", small(text(fill: blue_s)[*前向阶梯与反向 STE 导数窗口*]))

  // 上框：前向阶梯函数
  rect((dx + 0.32, 3.25), (dx + rw - 0.32, 5.55), radius: 0.10, fill: white, stroke: 0.75pt + blue_s)
  let cx = dx + rw / 2
  let cy = 4.38
  line((dx + 0.80, cy), (dx + rw - 0.70, cy), stroke: 0.7pt + slt_s, mark: arrow(slt_s))
  line((cx, 3.42), (cx, 5.38), stroke: 0.7pt + slt_s, mark: arrow(slt_s))
  line((cx - 1.75, cy - 0.70), (cx + 1.75, cy + 0.70), stroke: (paint: slt_s, thickness: 0.65pt, dash: "dashed"))
  line((cx - 2.65, cy - 0.56), (cx - 1.75, cy - 0.56), stroke: 1.15pt + blue_s)
  for k in (-2, -1, 0, 1, 2) {
    let xl = cx + (k - 0.5) * 0.70
    let xr = cx + (k + 0.5) * 0.70
    let yv = cy + k * 0.28
    line((xl, yv), (xr, yv), stroke: 1.15pt + blue_s)
    if k < 2 { line((xr, yv), (xr, yv + 0.28), stroke: 0.85pt + blue_s) }
  }
  line((cx + 1.75, cy + 0.56), (cx + 2.65, cy + 0.56), stroke: 1.15pt + blue_s)
  content((dx + 1.95, 5.05), anchor: "center", tiny[前向阶梯 $hat(x)$])

  // 下框：反向 STE 矩形导数门限
  rect((dx + 0.32, 0.36), (dx + rw - 0.32, 2.95), radius: 0.10, fill: white, stroke: 0.75pt + org_s)
  let by = 1.15
  line((dx + 0.80, by), (dx + rw - 0.70, by), stroke: 0.75pt + ink, mark: arrow(ink))
  line((cx, 0.85), (cx, 2.72), stroke: 0.75pt + ink, mark: arrow(ink))
  rect((cx - 1.75, by), (cx + 1.75, by + 1.05), fill: org_bg, stroke: none)
  line((cx - 2.65, by), (cx - 1.75, by), stroke: 1.25pt + org_s)
  line((cx - 1.75, by), (cx - 1.75, by + 1.05), stroke: 1.1pt + org_s)
  line((cx - 1.75, by + 1.05), (cx + 1.75, by + 1.05), stroke: 1.25pt + org_s)
  line((cx + 1.75, by + 1.05), (cx + 1.75, by), stroke: 1.1pt + org_s)
  line((cx + 1.75, by), (cx + 2.65, by), stroke: 1.25pt + org_s)

  content((cx + 0.15, by + 1.25), anchor: "west", tiny(text(fill: org_s)[*近似导数 $= 1$*]))
  content((cx - 1.75, by - 0.08), anchor: "north", tiny[$x_min$])
  content((cx + 1.75, by - 0.08), anchor: "north", tiny[$x_max$])
})
