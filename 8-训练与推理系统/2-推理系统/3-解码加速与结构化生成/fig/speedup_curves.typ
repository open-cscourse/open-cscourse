#import "common.typ": *

#show: fig_page

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  let ox = 1.8
  let oy = 1.05
  let w = 13.0
  let h = 4.35

  let map_x(g) = ox + (g - 1) / 13.0 * w
  let map_y(s) = oy + (s - 0.75) / 2.95 * h

  // 背景网格线与坐标轴
  for s in (1.0, 1.5, 2.0, 2.5, 3.0, 3.5) {
    let py = map_y(s)
    line((ox, py), (ox + w, py), stroke: (paint: border, thickness: 0.5pt, dash: "dashed"))
    content((ox - 0.25, py), anchor: "east", text(size: 7.5pt, fill: muted)[#s×])
  }

  for g in (1, 2, 4, 6, 8, 10, 12, 14) {
    let px = map_x(g)
    line((px, oy), (px, oy - 0.12), stroke: 0.6pt + ink)
    content((px, oy - 0.35), text(size: 7.5pt, fill: muted)[#g])
  }

  line((ox, oy), (ox + w + 0.3, oy), stroke: 0.8pt + ink, mark: (end: ">", size: 0.13))
  line((ox, oy), (ox, oy + h + 0.3), stroke: 0.8pt + ink, mark: (end: ">", size: 0.13))
  content((ox + w / 2, 0.18), text(size: 8pt, fill: ink)[单轮提议草稿步数 $gamma$（草稿相对单步开销 $c = 0.10$）])
  content((ox + 0.1, oy + h + 0.55), anchor: "west", text(size: 8pt, fill: ink)[期望墙上加速比 $S(alpha, gamma)$])

  let speedup(a, g) = {
    let num = 1.0 - calc.pow(a, g + 1)
    let den = (1.0 - a) * (0.10 * g + 1.0)
    num / den
  }

  let configs = (
    (0.90, accent, 10, "α = 0.90（拐点 γ*=10，3.43×）", 0.24),
    (0.80, good, 6, "α = 0.80（拐点 γ*=6，2.47×）", 0.24),
    (0.70, ink, 4, "α = 0.70（拐点 γ*=4，1.98×）", 0.24),
    (0.50, bad, 2, "α = 0.50（拐点 γ*=2，1.46×）", 0.24),
  )

  for cfg in configs {
    let a = cfg.at(0)
    let col = cfg.at(1)
    let opt_g = cfg.at(2)
    let label = cfg.at(3)
    let dy = cfg.at(4)

    let pts = ()
    for g in range(1, 15) {
      pts.push((map_x(g), map_y(speedup(a, g))))
    }
    line(..pts, stroke: 1.1pt + col)

    let ox_pt = map_x(opt_g)
    let oy_pt = map_y(speedup(a, opt_g))
    circle((ox_pt, oy_pt), radius: 0.11, fill: col, stroke: 0.7pt + white)
    content((ox_pt + 0.2, oy_pt + dy), anchor: "west", text(size: 7.5pt, fill: col)[#label])
  }

  content((11.3, 4.32), text(size: 7.5pt, fill: muted)[越过拐点后存活率饱和，草稿开销拖累回落])
})
