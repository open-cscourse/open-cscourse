// Fig 4: Global placement density spreading, HPWL box and detailed swap
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // Panel 1: Global analytical placement
  rect((0.2, 0.3), (5.4, 6.7), radius: 0.14, fill: grey.lighten(55%), stroke: 0.8pt + accent)
  content((2.8, 6.22), anchor: "center", [1. 全局解析布局])

  rect((0.65, 2.55), (4.95, 5.65), radius: 0.08, fill: white, stroke: 0.75pt + ink.lighten(30%))
  // Grid lines
  for gx in (1.72, 2.80, 3.88) {
    line((gx, 2.55), (gx, 5.65), stroke: 0.45pt + grey)
  }
  for gy in (3.58, 4.62) {
    line((0.65, gy), (4.95, gy), stroke: 0.45pt + grey)
  }
  // Center cluster spreading outward
  for pt in ((2.6, 4.1), (2.9, 4.2), (2.8, 3.9)) {
    circle(pt, radius: 0.14, fill: accent, stroke: none)
  }
  line((2.5, 4.25), (1.3, 5.15), stroke: 0.8pt + warm, mark: arrow(warm))
  line((3.05, 4.25), (4.3, 5.10), stroke: 0.8pt + warm, mark: arrow(warm))
  line((2.55, 3.85), (1.35, 3.05), stroke: 0.8pt + warm, mark: arrow(warm))
  line((3.0, 3.85), (4.25, 3.05), stroke: 0.8pt + warm, mark: arrow(warm))

  box_node(draw, (0.55, 0.65), (5.05, 2.20),
    small[平滑线长加静电密度势能\ $min (tilde("HPWL") + lambda D)$], bg: white, c: accent)

  line((5.4, 3.5), (5.95, 3.5), stroke: 0.9pt + accent, mark: arrow(accent))

  // Panel 2: HPWL bounding box definition
  rect((5.95, 0.3), (11.15, 6.7), radius: 0.14, fill: grey.lighten(55%), stroke: 0.8pt + accent)
  content((8.55, 6.22), anchor: "center", [2. 超边 HPWL 外接框])

  rect((6.65, 3.05), (10.35, 5.45), fill: accent.lighten(92%),
    stroke: (paint: accent, thickness: 0.85pt, dash: "dashed"))
  circle((6.95, 5.15), radius: 0.15, fill: accent, stroke: none)
  circle((8.65, 3.35), radius: 0.15, fill: accent, stroke: none)
  circle((10.05, 4.55), radius: 0.15, fill: accent, stroke: none)
  line((6.95, 5.15), (8.65, 4.55), (10.05, 4.55), stroke: 0.7pt + accent)
  line((8.65, 4.55), (8.65, 3.35), stroke: 0.7pt + accent)
  content((8.50, 2.75), anchor: "center", tiny[水平跨度 $Delta x_e$])
  content((10.72, 4.25), anchor: "center", tiny[$Delta y_e$])

  box_node(draw, (6.30, 0.65), (10.80, 2.20),
    small[多引脚超边半周长求和\ $"HPWL" = sum_e (Delta x_e + Delta y_e)$], bg: white, c: accent)

  line((11.15, 3.5), (11.7, 3.5), stroke: 0.9pt + okcol, mark: arrow(okcol))

  // Panel 3: Legalization & Detailed Placement swap
  rect((11.7, 0.3), (16.9, 6.7), radius: 0.14, fill: grey.lighten(55%), stroke: 0.8pt + okcol)
  content((14.3, 6.22), anchor: "center", [3. 合法化与站点交换])

  // Two legalized standard cell rows
  box_node(draw, (12.1, 4.45), (13.45, 5.45), tiny[`C3`], bg: white, c: ink)
  box_node(draw, (13.62, 4.45), (14.97, 5.45), tiny[`C4`], bg: white, c: ink)
  box_node(draw, (15.14, 4.45), (16.49, 5.45), tiny[`C1`], bg: bad.lighten(88%), c: bad)

  box_node(draw, (12.1, 2.75), (13.45, 3.75), tiny[`C0`], bg: okcol.lighten(88%), c: okcol)
  box_node(draw, (13.62, 2.75), (14.97, 3.75), tiny[`C5`], bg: okcol.lighten(88%), c: okcol)
  box_node(draw, (15.14, 2.75), (16.49, 3.75), tiny[`C2`], bg: bad.lighten(88%), c: bad)

  // Pairwise swap arrow
  bezier((15.8, 4.42), (14.3, 3.78), (15.4, 4.0), (14.8, 4.0),
    stroke: 0.9pt + accent, mark: (start: "stealth", end: "stealth", fill: accent, scale: 0.6))

  box_node(draw, (12.05, 0.65), (16.55, 2.20),
    small[对齐行站点并成对交换\ 线长 27.2 降至 17.6 um], bg: okcol.lighten(92%), c: okcol)
})
