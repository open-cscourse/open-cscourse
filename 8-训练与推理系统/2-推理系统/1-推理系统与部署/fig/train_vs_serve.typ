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

  // Top lane: Offline training
  rect((0, 3.65), (17.2, 6.15), radius: 4pt, fill: rgb("#F8FAFC"), stroke: 0.7pt + rgb("#CBD5E1"))
  content((0.4, 5.72), anchor: "west", text(weight: "bold", fill: accent)[离线训练：确定性大批次流水（目标：周级累计吞吐）])

  for i in range(0, 4) {
    let x0 = 0.5 + i * 4.05
    rect((x0, 3.98), (x0 + 3.75, 5.32), radius: 3pt, fill: soft, stroke: 0.8pt + accent)
    content((x0 + 1.87, 4.86), text(size: 8pt, weight: "bold")[Batch 512 (前向+反向)])
    content((x0 + 1.87, 4.32), text(size: 7.4pt, fill: muted)[算术强度 > 295 FLOP/B])
  }

  // Bottom lane: Online inference serving
  rect((0, 0.0), (17.2, 3.32), radius: 4pt, fill: rgb("#F8FAFC"), stroke: 0.7pt + rgb("#CBD5E1"))
  content((0.4, 2.92), anchor: "west", text(weight: "bold", fill: bad)[在线推理：泊松随机到达洪峰（目标：P99 尾延迟 <= 25 ms SLO）])

  // Timeline axis
  line((0.6, 0.72), (16.6, 0.72), stroke: 0.8pt + ink, mark: (end: ">"))
  content((16.7, 0.36), anchor: "east", text(size: 7.4pt, fill: muted)[时间轴 (ms)])

  // Sparse request (B=1 low util)
  line((1.9, 2.2), (1.9, 1.65), stroke: 0.9pt + accent, mark: (end: ">"))
  rect((1.05, 0.9), (2.8, 1.56), radius: 2pt, fill: soft, stroke: 0.8pt + accent)
  content((1.92, 1.23), text(size: 7.4pt)[B=1 闲置])

  // Burst arrivals causing queueing vs SLO deadline
  let arrs = (4.5, 4.78, 5.06, 5.34, 5.62, 5.9)
  for x in arrs {
    line((x, 2.2), (x, 1.66), stroke: 0.8pt + ink, mark: (end: ">"))
  }
  content((5.2, 2.45), text(size: 7.3pt)[突发请求簇])

  rect((4.5, 0.9), (6.1, 1.56), radius: 2pt, fill: soft, stroke: 0.8pt + accent)
  content((5.3, 1.23), text(size: 7.4pt)[第 1 批])

  rect((6.18, 0.9), (9.95, 1.56), radius: 2pt, fill: rgb("#FEF3C7"), stroke: 0.8pt + rgb("#D97706"))
  content((8.06, 1.23), text(size: 7.4pt)[排队等待与凑批延迟])

  // SLO cutoff line
  line((10.35, 0.45), (10.35, 2.52), stroke: (paint: bad, thickness: 1.1pt, dash: "dashed"))
  content((10.5, 2.25), anchor: "west", text(size: 7.7pt, weight: "bold", fill: bad)[25 ms SLO 红线])

  rect((10.05, 0.9), (13.95, 1.56), radius: 2pt, fill: softbad, stroke: 0.9pt + bad)
  content((12.0, 1.23), text(size: 7.4pt, fill: bad)[尾请求超时违约 (P99)])
})
