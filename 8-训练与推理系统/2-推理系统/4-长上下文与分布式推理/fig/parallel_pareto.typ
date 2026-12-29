#import "@preview/cetz:0.5.3"

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let muted = rgb("#6C7A89")

#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  let ox = 1.9
  let oy = 0.72
  let w = 15.0
  let h = 2.72

  let map-pt(xu, yg) = (ox + (xu / 160.0) * w, oy + (yg / 4500.0) * h)

  for gx in (40, 80, 120, 160) {
    let px = ox + (gx / 160.0) * w
    line((px, oy), (px, oy + h), stroke: (paint: rgb("#EDF1F5"), thickness: 0.6pt))
    content((px, oy - 0.22), text(size: 7.0pt, fill: muted)[#str(gx)])
  }
  for gy in (1000, 2000, 3000, 4000) {
    let py = oy + (gy / 4500.0) * h
    line((ox, py), (ox + w, py), stroke: (paint: rgb("#EDF1F5"), thickness: 0.6pt))
    content((ox - 0.2, py), anchor: "east", text(size: 7.0pt, fill: muted)[#str(gy)])
  }

  line((ox, oy), (ox + w + 0.3, oy), mark: (end: ">", size: 0.14), stroke: 0.9pt + ink)
  line((ox, oy), (ox, oy + h + 0.18), mark: (end: ">", size: 0.14), stroke: 0.9pt + ink)
  content((ox + w / 2, 0.14), text(size: 7.6pt, fill: ink)[单用户交互速率 (tok/s/user)])
  content((0.65, oy + h + 0.32), anchor: "west", text(size: 7.5pt, fill: ink)[单卡聚合吞吐 (tok/s/GPU)])

  let pts-tp4 = (
    map-pt(32.0, 4097),
    map-pt(41.9, 4020),
    map-pt(50.6, 3236),
    map-pt(63.8, 2042),
    map-pt(73.4, 1175),
    map-pt(82.8, 331),
    map-pt(86.2, 22),
  )
  line(..pts-tp4, stroke: 1.5pt + accent)
  for p in pts-tp4 { circle(p, radius: 0.068, fill: accent, stroke: none) }

  let pts-tp8 = (
    map-pt(31.3, 3007),
    map-pt(45.7, 2926),
    map-pt(59.4, 2850),
    map-pt(79.5, 2544),
    map-pt(102.2, 1636),
    map-pt(119.3, 954),
    map-pt(136.4, 273),
    map-pt(142.7, 18),
  )
  line(..pts-tp8, stroke: 1.35pt + ink)
  for p in pts-tp8 { circle(p, radius: 0.065, fill: ink, stroke: none) }

  let pts-pp2 = (
    map-pt(32.0, 4091),
    map-pt(50.5, 3232),
    map-pt(63.7, 2039),
    map-pt(79.3, 635),
    map-pt(86.1, 11),
  )
  line(..pts-pp2, stroke: (paint: muted, thickness: 1.0pt, dash: "dashed"))

  let pts-tp16 = (
    map-pt(15.6, 500),
    map-pt(28.1, 450),
    map-pt(46.5, 372),
    map-pt(69.2, 277),
    map-pt(109.0, 109),
    map-pt(132.9, 8),
  )
  line(..pts-tp16, stroke: (paint: bad, thickness: 1.15pt, dash: "dashed"))
  for p in pts-tp16 { circle(p, radius: 0.058, fill: bad, stroke: none) }

  content((5.4, 3.25), anchor: "west", text(size: 7.3pt, fill: accent)[TP4-DP4：高吞吐前沿 (4097 tok/s/GPU)])
  content((10.3, 2.48), anchor: "west", text(size: 7.3pt, fill: ink)[TP8-DP2：低延迟前沿 (142.7 tok/s/user)])
  content((9.1, 1.56), anchor: "west", text(size: 7.0pt, fill: muted)[TP4-PP2-DP2（流水线省显存）])
  content((2.15, 1.24), anchor: "west", text(size: 7.0pt, fill: bad)[跨机 TP16（RDMA 全归约瓶颈）])
})
