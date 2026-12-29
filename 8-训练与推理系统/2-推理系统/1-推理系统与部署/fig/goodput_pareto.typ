#import "@preview/cetz:0.5.3"

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let soft = rgb("#E6F4F7")
#let softbad = rgb("#FFF5F5")
#let muted = rgb("#64748B")

#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  let xmap(qps) = 1.8 + (qps / 2800.0) * 14.4
  let ymap(ms) = 1.0 + (ms / 32.0) * 5.4

  // SLO violation shaded region (25..32 ms)
  rect((1.8, ymap(25.0)), (16.2, 6.4), fill: softbad, stroke: none)
  line((1.8, ymap(25.0)), (16.2, ymap(25.0)), stroke: (paint: bad, thickness: 1.0pt, dash: "dashed"))
  content((2.05, ymap(25.0) + 0.36), anchor: "west", text(size: 7.5pt, weight: "bold", fill: bad)[P99 = 25 ms SLO 违约禁区])

  // Grid lines & ticks
  for q in (0, 700, 1400, 2100, 2800) {
    let x = xmap(q)
    line((x, 1.0), (x, 6.4), stroke: 0.4pt + rgb("#E2E8F0"))
    content((x, 0.62), text(size: 7.3pt, fill: muted)[#str(q)])
  }
  for m in (0, 10, 20, 30) {
    let y = ymap(m)
    line((1.8, y), (16.2, y), stroke: 0.4pt + rgb("#E2E8F0"))
    content((1.55, y), anchor: "east", text(size: 7.3pt, fill: muted)[#str(m)])
  }

  // Axes
  line((1.8, 1.0), (16.5, 1.0), stroke: 0.9pt + ink, mark: (end: ">"))
  line((1.8, 1.0), (1.8, 6.65), stroke: 0.9pt + ink, mark: (end: ">"))
  content((9.0, 0.08), text(size: 8pt, weight: "bold")[单卡满足 SLO 的有效吞吐 Goodput (QPS)])
  content((0.35, 3.8), angle: 90deg, text(size: 8pt, weight: "bold")[P99 尾延迟 (ms)])

  // Pareto points
  let p1 = (xmap(151), ymap(15.2))
  let p2 = (xmap(849), ymap(23.2))
  let p3 = (xmap(1403), ymap(19.8))
  let p4 = (xmap(2097), ymap(23.1))
  let p5 = (xmap(2584), ymap(23.7))
  let pbad = (xmap(1659), ymap(29.6))

  line(p1, p2, p3, p4, p5, stroke: 1.3pt + accent)
  line(p5, pbad, stroke: (paint: bad, thickness: 1.1pt, dash: "dotted"))

  for pt in (p1, p2, p3, p4, p5) {
    circle(pt, radius: 0.13, fill: accent, stroke: 0.8pt + white)
  }
  circle(pbad, radius: 0.14, fill: bad, stroke: 0.8pt + white)

  content((p1.at(0) + 0.2, p1.at(1) - 0.42), anchor: "west", text(size: 7.3pt)[串行 B=1 (151 QPS)])
  content((p2.at(0), p2.at(1) - 0.48), text(size: 7.3pt)[B=4, W=1.5ms])
  content((p3.at(0), p3.at(1) - 0.48), text(size: 7.3pt)[B=8, W=2ms])
  content((p4.at(0) - 0.3, p4.at(1) - 0.48), text(size: 7.3pt)[B=16, W=3ms])

  // Callout box for optimal knee p5
  rect((11.15, 1.55), (15.95, 2.75), radius: 3pt, fill: soft, stroke: 0.7pt + accent)
  content((13.55, 2.35), text(size: 7.4pt, weight: "bold", fill: accent)[最优拐点 B=32, W=5ms])
  content((13.55, 1.88), text(size: 7.3pt)[2584 QPS (串行的 17.2 倍)])
  line((14.6, 2.75), (p5.at(0), p5.at(1) - 0.15), stroke: 0.7pt + accent, mark: (end: ">"))

  content((pbad.at(0) + 0.22, pbad.at(1) + 0.02), anchor: "west", text(size: 7.3pt, fill: bad)[B=64, W=16ms (超时回落)])
})
