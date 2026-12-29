// 5.2.1 利用率逼近饱和时的排队延迟非线性陡升与突发变异放大曲线。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  let ox = 1.3
  let oy = 0.95
  let pw = 9.4    // rho in [0, 1.0]
  let ph = 5.0    // W / S in [0, 50]
  let px(rho) = ox + rho * pw
  let py(mult) = oy + (mult / 50.0) * ph

  // 平稳区与饱和陡升区背景
  rect((px(0.0), oy), (px(0.75), oy + ph), fill: okcol.lighten(93%), stroke: none)
  rect((px(0.75), oy), (px(1.0), oy + ph), fill: bad.lighten(92%), stroke: none)
  content((px(0.375), oy + ph - 0.42), anchor: "center", tiny(text(fill: okcol.darken(10%))[平稳区（$rho < 0.75$）]))
  content((px(0.875), oy + ph - 0.42), anchor: "center", tiny(text(fill: bad)[饱和陡升区]))

  for r in (0.25, 0.50, 0.75, 1.00) {
    line((px(r), oy), (px(r), oy + ph), stroke: (paint: ink.lighten(70%), thickness: 0.5pt, dash: "dashed"))
    content((px(r), oy - 0.30), anchor: "center", tiny[#r])
  }
  content((ox, oy - 0.30), anchor: "center", tiny[0])
  for m in (10, 20, 30, 40, 50) {
    line((ox, py(m)), (ox + pw, py(m)), stroke: (paint: ink.lighten(75%), thickness: 0.5pt))
    content((ox - 0.18, py(m)), anchor: "east", tiny[#(str(m) + "x")])
  }

  line((ox, oy), (ox + pw + 0.28, oy), stroke: 0.85pt + ink, mark: arrow(ink))
  line((ox, oy), (ox, oy + ph + 0.28), stroke: 0.85pt + ink, mark: arrow(ink))
  content((ox + pw / 2, 0.22), anchor: "center", small[服务部件利用率 $rho = lambda / mu$])
  content((ox + 0.10, oy + ph + 0.42), anchor: "west", small[归一化驻留延迟 $W / S$])

  // 1. M/M/1 平均延迟 1 / (1 - rho)
  let mean_pts = ()
  for i in range(0, 99) {
    let r = i * 0.01
    let w = 1.0 / (1.0 - r)
    mean_pts.push((px(r), py(w)))
  }
  line(..mean_pts, stroke: 1.2pt + accent)

  // 2. M/M/1 的 P99 尾延迟 4.605 / (1 - rho)
  let p99_pts = ()
  for i in range(0, 91) {
    let r = i * 0.01
    let w99 = 4.60517 / (1.0 - r)
    p99_pts.push((px(r), py(w99)))
  }
  line(..p99_pts, stroke: 1.3pt + bad)

  // 3. 金曼突发流量平均延迟 1 + 6.5 * rho / (1 - rho) (ca=2, cs=3)
  let burst_pts = ()
  for i in range(0, 89) {
    let r = i * 0.01
    let wb = 1.0 + 6.5 * r / (1.0 - r)
    burst_pts.push((px(r), py(wb)))
  }
  line(..burst_pts, stroke: (paint: gold, thickness: 1.15pt, dash: "dashed"))

  circle((px(0.80), py(5.0)), radius: 0.10, fill: accent, stroke: none)
  circle((px(0.80), py(23.03)), radius: 0.10, fill: bad, stroke: none)
  line((px(0.66), py(30.0)), (px(0.79), py(23.4)), stroke: 0.6pt + bad)
  content((px(0.65), py(30.5)), anchor: "east", tiny(text(fill: bad)[$rho = 0.8$ 时 P99 达 $23 S$]))
  line((px(0.66), py(20.5)), (px(0.79), py(5.5)), stroke: 0.6pt + accent)
  content((px(0.65), py(21.0)), anchor: "east", tiny(text(fill: accent)[$rho = 0.8$ 时均值仅 $5 S$]))

  // 右侧公式机理说明栏
  boxnode(draw, (11.5, 4.25), (17.2, 5.95),
    [#tiny(text(fill: accent)[M/M/1 平均延迟]) \
     #tiny[$W = S / (1 - rho)$]],
    bg: accent.lighten(92%), c: accent)

  boxnode(draw, (11.5, 2.35), (17.2, 4.05),
    [#tiny(text(fill: bad)[P99 尾延迟长尾放大]) \
     #tiny[$W(0.99) approx 4.61 S / (1 - rho)$]],
    bg: bad.lighten(92%), c: bad)

  boxnode(draw, (11.5, 0.45), (17.2, 2.15),
    [#tiny(text(fill: gold)[金曼突发方差放大（虚线）]) \
     #tiny[$W_q prop (c_a^2 + c_s^2) / 2 dot rho / (1 - rho)$]],
    bg: gold.lighten(92%), c: gold)
})
