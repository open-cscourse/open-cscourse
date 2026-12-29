// Fig 6: Global GCell congestion routing and multi-layer detailed track routing
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // Left panel: Global Routing GCell congestion map
  rect((0.2, 0.3), (8.1, 6.7), radius: 0.14, fill: grey.lighten(55%), stroke: 0.8pt + accent)
  content((4.15, 6.22), anchor: "center", [1. 全局布线 GCell 拥塞疏导])

  // 4x3 GCell grid: x from 0.95 to 7.35 (step 1.6), y from 2.2 to 5.5 (step 1.1)
  rect((0.95, 2.20), (7.35, 5.50), fill: white, stroke: 0.8pt + ink)
  // Congested center GCells
  rect((2.55, 3.30), (5.75, 4.40), fill: bad.lighten(85%), stroke: none)
  content((4.15, 3.85), anchor: "center", tiny(text(fill: bad)[拥塞热点区]))

  for gx in (2.55, 4.15, 5.75) {
    line((gx, 2.20), (gx, 5.50), stroke: 0.55pt + ink.lighten(45%))
  }
  for gy in (3.30, 4.40) {
    line((0.95, gy), (7.35, gy), stroke: 0.55pt + ink.lighten(45%))
  }

  // Pin S and Pin T
  circle((1.75, 3.85), radius: 0.15, fill: ink, stroke: none)
  circle((6.55, 3.85), radius: 0.15, fill: ink, stroke: none)
  // Blocked direct dashed line
  line((1.92, 3.85), (3.10, 3.85), stroke: (paint: bad, thickness: 0.9pt, dash: "dashed"))
  // Detoured uncongested Steiner route
  line((1.75, 4.00), (1.75, 4.95), (6.55, 4.95), (6.55, 4.02),
    stroke: 1.35pt + okcol, mark: arrow(okcol))
  content((4.15, 5.20), anchor: "center", tiny(text(fill: okcol)[拆线重布绕行低拥塞走廊]))

  box_node(draw, (0.60, 0.60), (7.70, 1.85),
    small[统计粗网格 GCell 容量与需求，规避走线溢出], bg: white, c: accent)

  // Right panel: Multi-layer metal stack & detailed track routing
  rect((8.5, 0.3), (16.9, 6.7), radius: 0.14, fill: grey.lighten(55%), stroke: 0.8pt + okcol)
  content((12.7, 6.22), anchor: "center", [2. 多层金属分工与详细轨道布线])

  box_node(draw, (8.9, 4.65), (16.5, 5.72),
    small[顶层超厚金属 (M8+)：低阻供电网与时钟主干], bg: warm.lighten(88%), c: warm)

  box_node(draw, (8.9, 3.35), (16.5, 4.42),
    small[中层金属 (M4~M7)：奇偶层正交交替跨块长线], bg: accent.lighten(90%), c: accent)

  box_node(draw, (8.9, 2.05), (16.5, 3.12),
    small[底层细间距金属 (M1~M3)：标准单元内部短互连], bg: okcol.lighten(90%), c: okcol)

  box_node(draw, (8.9, 0.60), (16.5, 1.82),
    small[精细轨道打孔清零 DRC，长线跳高层防天线效应], bg: white, c: ink)
})
