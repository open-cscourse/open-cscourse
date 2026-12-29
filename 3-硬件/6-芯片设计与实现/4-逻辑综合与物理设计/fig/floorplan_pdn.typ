// Fig 3: Floorplanning hard macro Halo and orthogonal PDN IR drop
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // Left panel: Floorplan
  rect((0.2, 0.3), (8.6, 6.9), radius: 0.14, fill: grey.lighten(55%), stroke: 0.8pt + ink.lighten(30%))
  content((4.4, 6.42), anchor: "center", [布图规划与 SRAM 硬宏 Halo 保护圈])

  // Die & I/O ring
  rect((0.6, 0.75), (8.2, 5.95), radius: 0.10, fill: white, stroke: 1.0pt + ink)
  content((4.4, 5.65), anchor: "center", tiny[外围输入输出焊盘环 (I/O Pad Ring)])

  // Core area
  rect((1.1, 1.15), (7.7, 5.30), radius: 0.08, fill: accent.lighten(95%), stroke: 0.8pt + accent)

  // Left & Right edge-placed SRAMs with dashed Halo
  rect((1.22, 3.25), (3.55, 5.15), radius: 0.06, fill: bad.lighten(93%),
    stroke: (paint: bad, thickness: 0.8pt, dash: "dashed"))
  box_node(draw, (1.38, 3.45), (3.35, 4.98),
    tiny[SRAM 0\ 贴边摆放\ 引脚朝内], bg: bad.lighten(84%), c: bad)

  rect((5.25, 3.25), (7.58, 5.15), radius: 0.06, fill: bad.lighten(93%),
    stroke: (paint: bad, thickness: 0.8pt, dash: "dashed"))
  box_node(draw, (5.45, 3.45), (7.42, 4.98),
    tiny[SRAM 1\ 红虚线为\ Halo 禁布圈], bg: bad.lighten(84%), c: bad)

  // Standard cell rows & vertical straps
  for r in range(5) {
    let ry = 1.45 + r * 0.36
    line((1.25, ry), (7.55, ry), stroke: 0.55pt + ink.lighten(50%))
  }
  for vx in (3.85, 4.40, 4.95) {
    line((vx, 1.22), (vx, 5.22), stroke: 1.3pt + okcol.lighten(15%))
  }
  box_node(draw, (1.75, 1.38), (7.05, 2.65),
    tiny[中央连续标准单元区\ 初始利用率 60%~75%], bg: white, c: accent)

  // Right panel: Orthogonal PDN cross-section & IR Drop
  rect((9.0, 0.3), (16.9, 6.9), radius: 0.14, fill: grey.lighten(55%), stroke: 0.8pt + ink.lighten(30%))
  content((12.95, 6.42), anchor: "center", [正交电源分配网络与压降抑制])

  box_node(draw, (9.4, 4.75), (16.5, 5.85),
    small[顶层超厚低阻金属条带 ($V_"DD" / V_"SS"$)], bg: okcol.lighten(88%), c: okcol)

  for vx in (10.6, 12.95, 15.3) {
    line((vx, 4.75), (vx, 4.15), stroke: 1.6pt + okcol)
    line((vx, 3.10), (vx, 2.50), stroke: 1.6pt + accent)
  }
  content((14.1, 4.45), anchor: "center", tiny[叠层通孔柱])

  box_node(draw, (9.4, 3.10), (16.5, 4.15),
    small[中层正交金属电源网格分流], bg: accent.lighten(90%), c: accent)

  box_node(draw, (9.4, 1.55), (16.5, 2.50),
    small[底层 M1 标准单元行水平电源地轨], bg: white, c: ink)

  box_node(draw, (9.4, 0.50), (16.5, 1.35),
    tiny[$V_"drop" = I R_"PDN" + L_"pkg" d I / d t$，防压降与电迁移], bg: bad.lighten(93%), c: bad)
})
