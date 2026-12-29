#import "@preview/cetz:0.5.3"

#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: rgb("#1F2D3A"))

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let accent-bg = rgb("#CBEBF0")
#let soft-bg = rgb("#E9ECEF")
#let bad-bg = rgb("#FFD8D8")
#let muted = rgb("#52606D")

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  // 左图：80 层模型单步计算与全归约耗时对比（毫秒）
  content((4.1, 3.88), text(size: 8.1pt, fill: ink)[80 层单步耗时对比（通信量约 40 GiB）])
  line((0.8, 0.72), (0.8, 3.48), stroke: 0.8pt + ink)
  line((0.8, 0.72), (7.6, 0.72), stroke: 0.8pt + ink)

  for (ms, y) in ((0, 0.72), (500, 2.02), (1000, 3.32)) {
    line((0.68, y), (0.8, y), stroke: 0.7pt + ink)
    content((0.58, y), anchor: "east", text(size: 7.1pt, fill: muted)[#str(ms)])
  }
  content((0.2, 3.68), anchor: "west", text(size: 7.1pt, fill: muted)[ms])

  rect((1.35, 0.72), (2.75, 1.84), fill: soft-bg, stroke: 0.8pt + ink)
  content((2.05, 2.06), text(size: 7.4pt)[430 ms])
  content((2.05, 0.30), align(center, text(size: 7.3pt)[8 卡计算\ 基准耗时]))

  rect((3.5, 0.72), (4.9, 0.97), fill: accent-bg, stroke: 0.8pt + accent)
  content((4.2, 1.20), text(size: 7.4pt, fill: accent)[95 ms])
  content((4.2, 0.30), align(center, text(size: 7.3pt, fill: accent)[机内 NVSwitch\ 450 GB/s]))

  rect((5.65, 0.72), (7.05, 2.96), fill: bad-bg, stroke: 0.85pt + bad)
  content((6.35, 3.18), text(size: 7.4pt, fill: bad)[860 ms])
  content((6.35, 0.30), align(center, text(size: 7.3pt, fill: bad)[跨机 RDMA\ 50 GB/s]))

  // 右图：单卡相对吞吐随并行度 T 的跨节点断崖
  content((13.3, 3.88), text(size: 8.1pt, fill: ink)[单卡相对吞吐随并行度 $T$ 的跨机悬崖])
  line((9.6, 0.72), (9.6, 3.48), stroke: 0.8pt + ink)
  line((9.6, 0.72), (17.2, 0.72), stroke: 0.8pt + ink)

  for (pct, y) in (("0%", 0.72), ("50%", 2.02), ("100%", 3.32)) {
    line((9.48, y), (9.6, y), stroke: 0.7pt + ink)
    content((9.38, y), anchor: "east", text(size: 7.1pt, fill: muted)[#pct])
  }

  let pts = ((10.2, 3.32), (11.45, 3.22), (12.7, 2.96), (13.95, 2.67), (15.2, 1.84), (16.45, 1.11))
  let labels = ("1", "2", "4", "8", "16", "32")
  for i in range(6) {
    let (px, py) = pts.at(i)
    content((px, 0.38), text(size: 7.3pt)[#labels.at(i)])
  }
  content((17.0, 0.38), text(size: 7.3pt, fill: muted)[$T$])

  line((14.57, 0.72), (14.57, 3.50), stroke: (paint: bad, thickness: 0.85pt, dash: "dashed"))
  content((12.85, 3.42), text(size: 7.3pt, fill: accent)[单节点 8 卡内])
  content((15.85, 3.42), text(size: 7.3pt, fill: bad)[跨出单节点])

  line(pts.at(0), pts.at(1), pts.at(2), pts.at(3), stroke: 1.3pt + accent)
  line(pts.at(3), pts.at(4), pts.at(5), stroke: 1.3pt + bad)
  for i in range(4) {
    circle(pts.at(i), radius: 0.09, fill: accent, stroke: none)
  }
  for i in (4, 5) {
    circle(pts.at(i), radius: 0.09, fill: bad, stroke: none)
  }
  content((15.85, 2.15), text(size: 7.3pt, fill: bad)[−43% 断崖])
})
