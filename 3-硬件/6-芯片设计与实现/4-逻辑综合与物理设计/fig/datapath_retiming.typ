// Fig 2: Datapath Pareto frontier and pipeline register retiming
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // Left panel: Adder Pareto frontier
  rect((0.2, 0.3), (7.5, 6.9), radius: 0.14, fill: grey.lighten(55%), stroke: 0.8pt + ink.lighten(30%))
  content((3.85, 6.42), anchor: "center", [64 位加法器面积延迟帕累托前沿])

  // Axes
  line((1.2, 1.3), (6.9, 1.3), stroke: 0.8pt + ink, mark: arrow(ink))
  line((1.2, 1.3), (1.2, 5.8), stroke: 0.8pt + ink, mark: arrow(ink))
  content((4.1, 0.75), anchor: "center", tiny[关键路径延迟])
  content((0.72, 3.65), anchor: "center", tiny[面\ 积])

  // Pareto curve
  bezier((1.9, 5.0), (3.5, 3.1), (2.2, 3.8), (2.8, 3.4), stroke: 1.1pt + accent)
  bezier((3.5, 3.1), (5.8, 1.85), (4.2, 2.6), (4.9, 2.0), stroke: 1.1pt + accent)

  circle((1.9, 5.0), radius: 0.14, fill: bad, stroke: none)
  box_node(draw, (2.25, 4.45), (6.65, 5.65),
    tiny[Kogge-Stone 树\ $O(log_2 n)$ 极低延迟], bg: white, c: bad)

  circle((3.5, 3.1), radius: 0.14, fill: accent, stroke: none)
  box_node(draw, (3.80, 2.75), (7.15, 3.95),
    tiny[Brent-Kung 树\ 面积延迟折中], bg: white, c: accent)

  circle((5.8, 1.85), radius: 0.14, fill: okcol, stroke: none)
  box_node(draw, (1.65, 1.42), (5.45, 2.58),
    tiny[行波进位 RCA\ $O(n)$ 最小面积], bg: white, c: okcol)

  // Right panel: Register Retiming
  rect((7.9, 0.3), (16.9, 6.9), radius: 0.14, fill: grey.lighten(55%), stroke: 0.8pt + ink.lighten(30%))
  content((12.4, 6.42), anchor: "center", [跨组合逻辑重定时均衡关键路径])

  // Before retiming
  content((12.4, 5.65), anchor: "center", small(text(fill: bad)[重定时前切分 `[3, 5]`：最慢级 450 ps，周期 550 ps]))
  box_node(draw, (8.2, 4.15), (11.7, 5.25),
    small[第 1 级 450 ps], bg: bad.lighten(88%), c: bad)
  box_node(draw, (11.85, 4.15), (12.65, 5.25), tiny[`FF1`], bg: white, c: ink)
  box_node(draw, (12.80, 4.15), (14.30, 5.25),
    tiny[第 2 级\ 170 ps], bg: okcol.lighten(90%), c: okcol)
  box_node(draw, (14.45, 4.15), (15.25, 5.25), tiny[`FF2`], bg: white, c: ink)
  box_node(draw, (15.40, 4.15), (16.65, 5.25),
    tiny[第 3 级\ 220 ps], bg: okcol.lighten(90%), c: okcol)

  // Retiming shift arrows
  line((12.25, 4.12), (10.95, 2.55), stroke: 0.9pt + accent, mark: arrow(accent))
  line((14.85, 4.12), (13.95, 2.55), stroke: 0.9pt + accent, mark: arrow(accent))
  content((12.8, 3.35), anchor: "center", tiny(text(fill: accent)[触发器跨组合子块前移，零额外周期开销]))

  // After retiming
  box_node(draw, (8.2, 1.40), (10.45, 2.50),
    tiny[第 1 级\ 300 ps], bg: accent.lighten(90%), c: accent)
  box_node(draw, (10.60, 1.40), (11.40, 2.50), tiny[`FF1`], bg: white, c: accent)
  box_node(draw, (11.55, 1.40), (13.40, 2.50),
    tiny[第 2 级\ 240 ps], bg: okcol.lighten(90%), c: okcol)
  box_node(draw, (13.55, 1.40), (14.35, 2.50), tiny[`FF2`], bg: white, c: accent)
  box_node(draw, (14.50, 1.40), (16.65, 2.50),
    tiny[第 3 级\ 300 ps], bg: accent.lighten(90%), c: accent)
  content((12.4, 0.82), anchor: "center", small(text(fill: okcol)[重定时后切分 `[2, 4]`：最慢级 300 ps，周期 400 ps]))
})
