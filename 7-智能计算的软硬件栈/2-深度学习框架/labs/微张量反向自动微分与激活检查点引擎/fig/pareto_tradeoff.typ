// Fig 5: Memory vs Compute Pareto frontier (L=16) and depth scaling (L=4..25).
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // Left panel: Pareto frontier at L=16
  let lx0 = 1.20
  let lx1 = 6.75
  let y0 = 1.05
  let y1 = 5.05
  let lw = lx1 - lx0
  let lh = y1 - y0

  rect((0.05, 0.25), (7.05, 5.70), radius: 0.12, stroke: 0.75pt + grey.darken(15%), fill: grey.lighten(75%))
  content((3.55, 5.42), anchor: "center", small[*`L = 16` 显存与计算量帕累托权衡*])

  // X: ComputeX [0.8, 4.2], Y: Mem% [0, 110]
  let px(c) = lx0 + ((c - 0.8) / 3.4) * lw
  let py(m) = y0 + (m / 110.0) * lh

  for m in (25, 50, 75, 100) {
    line((lx0, py(m)), (lx1, py(m)), stroke: (paint: grey, thickness: 0.6pt, dash: "dashed"))
  }
  line((lx0, y0), (lx1 + 0.15, y0), stroke: 0.85pt + ink, mark: arrow(ink))
  line((lx0, y0), (lx0, y1 + 0.15), stroke: 0.85pt + ink, mark: arrow(ink))

  // Pareto curve connecting the 3 strategies
  line(
    (px(1.000), py(100.0)),
    (px(1.334), py(28.7)),
    (px(3.841), py(7.2)),
    stroke: (paint: accent, thickness: 1.2pt, dash: "dashed"),
  )

  // Points
  circle((px(1.000), py(100.0)), radius: 0.10, fill: warn, stroke: white + 0.7pt)
  circle((px(1.334), py(28.7)), radius: 0.11, fill: ok, stroke: white + 0.7pt)
  circle((px(3.841), py(7.2)), radius: 0.10, fill: accent, stroke: white + 0.7pt)

  // Labels with generous breathing room
  unit(draw, (2.35, 4.18), (6.50, 5.02),
    tiny(text(fill: warn)[*标准反传*: `12,608` (`100%`)\ 计算倍率 `1.00x`]),
    bg: white, c: warn, w: 0.7pt)
  line((2.35, 4.65), (px(1.000) + 0.14, py(100.0) - 0.04), stroke: 0.7pt + warn, mark: arrow(warn))

  unit(draw, (2.70, 2.95), (6.65, 3.88),
    tiny(text(fill: ok)[*`sqrt(L)` 分段*: `3,616` (`-71.3%`)\ 计算倍率 `1.33x`（推荐平衡点）]),
    bg: ok.lighten(93%), c: ok, w: 0.85pt)
  line((2.70, 3.12), (px(1.334) + 0.11, py(28.7) + 0.10), stroke: 0.8pt + ok, mark: arrow(ok))

  unit(draw, (3.25, 1.82), (6.68, 2.68),
    tiny(text(fill: accent)[*全层重算*: `904` (`-92.8%`)\ 计算倍率 `3.84x`]),
    bg: white, c: accent, w: 0.7pt)
  line((6.10, 1.82), (px(3.841), py(7.2) + 0.14), stroke: 0.7pt + accent, mark: arrow(accent))

  content((lx0 - 0.12, py(100)), anchor: "east", tiny[`100%`])
  content((lx0 - 0.12, py(50)), anchor: "east", tiny[`50%`])
  content((lx0 - 0.12, y0), anchor: "east", tiny[`0%`])
  content((px(1.0), y0 - 0.25), anchor: "center", tiny[`1.0x`])
  content((px(2.0), y0 - 0.25), anchor: "center", tiny[`2.0x`])
  content((px(3.0), y0 - 0.25), anchor: "center", tiny[`3.0x`])
  content((px(4.0), y0 - 0.25), anchor: "center", tiny[`4.0x`])
  content(((lx0 + lx1) / 2, 0.48), anchor: "center", tiny[*总计算开销倍率 (FLOPs)*])

  // Right panel: Depth scaling L = 4, 9, 16, 25
  let rx0 = 8.45
  let rx1 = 13.75
  let rw = rx1 - rx0

  rect((7.30, 0.25), (14.15, 5.70), radius: 0.12, stroke: 0.75pt + grey.darken(15%), fill: grey.lighten(75%))
  content((10.72, 5.42), anchor: "center", small[*深度 `L` 扩展规律：`O(L)` vs `O(sqrt(L))` vs `O(1)`*])

  let sx(l) = rx0 + ((l - 2.0) / 25.0) * rw
  let sy(e) = y0 + (e / 21000.0) * lh

  for e in (5000, 10000, 15000, 20000) {
    line((rx0, sy(e)), (rx1, sy(e)), stroke: (paint: grey, thickness: 0.6pt, dash: "dashed"))
  }
  line((rx0, y0), (rx1 + 0.15, y0), stroke: 0.85pt + ink, mark: arrow(ink))
  line((rx0, y0), (rx0, y1 + 0.15), stroke: 0.85pt + ink, mark: arrow(ink))

  let std_pts = ((4, 3296), (9, 7176), (16, 12608), (25, 19592))
  let sq_pts  = ((4, 1808), (9, 2712), (16, 3616),  (25, 4520))
  let fl_pts  = ((4, 904),  (9, 904),  (16, 904),   (25, 904))

  line(..std_pts.map(p => (sx(p.at(0)), sy(p.at(1)))), stroke: 1.35pt + warn)
  line(..sq_pts.map(p => (sx(p.at(0)), sy(p.at(1)))), stroke: 1.35pt + ok)
  line(..fl_pts.map(p => (sx(p.at(0)), sy(p.at(1)))), stroke: 1.35pt + accent)

  for p in std_pts { circle((sx(p.at(0)), sy(p.at(1))), radius: 0.075, fill: warn, stroke: white + 0.5pt) }
  for p in sq_pts  { circle((sx(p.at(0)), sy(p.at(1))), radius: 0.075, fill: ok, stroke: white + 0.5pt) }
  for p in fl_pts  { circle((sx(p.at(0)), sy(p.at(1))), radius: 0.075, fill: accent, stroke: white + 0.5pt) }

  // Curve legends placed directly in open space
  content((sx(18), sy(16500)), anchor: "east", tiny(text(fill: warn)[*标准 `O(L)`*]))
  content((sx(24), sy(5850)), anchor: "east", tiny(text(fill: ok)[*分段 `O(sqrt(L))`*]))
  content((sx(24), sy(1950)), anchor: "east", tiny(text(fill: accent)[*全重算 `O(1)`*]))

  content((rx0 - 0.12, sy(20000)), anchor: "east", tiny[`20k`])
  content((rx0 - 0.12, sy(10000)), anchor: "east", tiny[`10k`])
  content((rx0 - 0.12, y0), anchor: "east", tiny[`0`])
  for l in (4, 9, 16, 25) {
    content((sx(l), y0 - 0.25), anchor: "center", tiny(raw(str(l))))
  }
  content(((rx0 + rx1) / 2, 0.48), anchor: "center", tiny[*网络深度 `L` (层)*])
})
