#import "@preview/cetz:0.5.3"

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let soft = rgb("#E6F4F7")
#let muted = rgb("#64748B")

#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  // Tier 1: Device
  rect((0.0, 1.6), (4.8, 6.2), radius: 4pt, fill: soft, stroke: 0.9pt + accent)
  content((2.4, 5.7), text(weight: "bold", fill: accent)[端侧终端 (3-8 W)])
  content((2.4, 5.05), text(size: 7.5pt, fill: muted)[8-12 GB LPDDR5 | 68 GB/s])
  rect((0.45, 3.3), (4.35, 4.55), radius: 3pt, fill: white, stroke: 0.7pt + accent)
  content((2.4, 4.12), text(size: 8pt, weight: "bold")[轻量模型本地前向])
  content((2.4, 3.62), text(size: 7.5pt)[耗时 4.5 ms | 零外发隐私])
  content((2.4, 2.35), text(size: 7.5pt, fill: bad)[持续满载易触发 DVFS 降频])

  // Confidence gate box
  line((4.8, 3.9), (6.0, 3.9), stroke: 0.9pt + ink, mark: (end: ">"))
  rect((6.0, 2.95), (8.9, 4.85), radius: 4pt, fill: rgb("#FEF3C7"), stroke: 0.9pt + rgb("#D97706"))
  content((7.45, 4.25), text(size: 8pt, weight: "bold")[置信度门控])
  content((7.45, 3.55), text(size: 7.5pt)[score >= tau])

  // Local exit branch (80%)
  line((7.45, 2.95), (7.45, 0.85), (10.8, 0.85), stroke: 1.0pt + accent, mark: (end: ">"))
  rect((10.8, 0.3), (17.2, 1.4), radius: 3pt, fill: soft, stroke: 0.8pt + accent)
  content((14.0, 0.85), text(size: 8pt, weight: "bold", fill: accent)[80% 简单请求本地直接返回 (4.5 ms)])

  // Forward branch (20%) via Edge / WAN to Cloud
  line((8.9, 3.9), (11.8, 3.9), stroke: 0.9pt + bad, mark: (end: ">"))
  content((10.35, 4.55), text(size: 7.5pt, fill: bad)[20% 复杂请求上送])
  content((10.35, 3.35), text(size: 7.3pt, fill: muted)[广域网 RTT 38 ms])
  content((10.35, 2.8), text(size: 7.2pt, fill: muted)[(边缘网关 15-60 W)])

  // Tier 3: Cloud
  rect((11.8, 1.9), (17.2, 6.2), radius: 4pt, fill: rgb("#F8FAFC"), stroke: 0.9pt + ink)
  content((14.5, 5.7), text(weight: "bold")[云端集群 (700 W/卡)])
  content((14.5, 5.05), text(size: 7.5pt, fill: muted)[H100 80 GB | 3.35 TB/s])
  rect((12.25, 3.3), (16.75, 4.55), radius: 3pt, fill: white, stroke: 0.7pt + ink)
  content((14.5, 4.12), text(size: 8pt, weight: "bold")[全精度大模型精算])
  content((14.5, 3.62), text(size: 7.5pt)[云端执行 11.5 ms])
  content((14.5, 2.45), text(size: 7.4pt, fill: accent)[均摊 14.4 ms | 省 80% 云算力])
})
