#import "@preview/cetz:0.5.3": canvas, draw

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let accent_bg = rgb("#E6F4F6")
#let bad_bg = rgb("#FFF0F0")
#let panel = rgb("#F8FAFC")
#let muted = rgb("#475569")

#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#canvas(length: 0.78cm, {
  import draw: *

  // 第 1 级：单卡 HBM3
  rect((0.0, 3.44), (7.6, 4.44), radius: 4pt, fill: accent, stroke: (paint: accent, thickness: 1.1pt))
  content((3.8, 3.94), align(center)[
    #text(fill: white)[单卡 HBM3：3.35 TB/s] \
    #text(size: 7.2pt, fill: white)[rho = 295 FLOP/B]
  ])
  line((7.6, 3.94), (9.0, 3.94), stroke: (paint: accent, thickness: 1.3pt), mark: (end: ">", fill: accent))
  rect((9.0, 3.44), (17.3, 4.44), radius: 4pt, fill: accent_bg, stroke: (paint: accent, thickness: 1.0pt))
  content((13.15, 3.94), align(center)[
    算子核函数与激活重计算 \
    #text(size: 7.2pt, fill: muted)[零跨卡流量，算力换显存]
  ])

  // 第 2 级：机内 NVSwitch
  rect((0.0, 2.31), (7.6, 3.31), radius: 4pt, fill: accent_bg, stroke: (paint: accent, thickness: 1.1pt))
  content((3.8, 2.81), align(center)[
    机内 NVSwitch：单向 450 GB/s \
    #text(size: 7.2pt, fill: accent)[rho = 2200 FLOP/B]
  ])
  line((7.6, 2.81), (9.0, 2.81), stroke: (paint: accent, thickness: 1.3pt), mark: (end: ">", fill: accent))
  rect((9.0, 2.31), (17.3, 3.31), radius: 4pt, fill: accent_bg, stroke: (paint: accent, thickness: 1.0pt))
  content((13.15, 2.81), align(center)[
    张量与序列并行 (T <= 8) \
    #text(size: 7.2pt, fill: ink)[每层通信 2 至 4 次，关键路径难重叠]
  ])

  // 第 3 级：跨节点 RDMA
  rect((0.0, 1.18), (7.6, 2.18), radius: 4pt, fill: panel, stroke: (paint: ink, thickness: 0.9pt))
  content((3.8, 1.68), align(center)[
    跨节点 RDMA：单向 50 GB/s \
    #text(size: 7.2pt, fill: muted)[rho = 20000 FLOP/B]
  ])
  line((7.6, 1.68), (9.0, 1.68), stroke: (paint: ink, thickness: 1.2pt), mark: (end: ">", fill: ink))
  rect((9.0, 1.18), (17.3, 2.18), radius: 4pt, fill: panel, stroke: (paint: ink, thickness: 0.9pt))
  content((13.15, 1.68), align(center)[
    流水线并行 (P) \
    #text(size: 7.2pt, fill: muted)[仅阶段边界点对点传单份激活]
  ])

  // 第 4 级：全集群交换网
  rect((0.0, 0.05), (7.6, 1.05), radius: 4pt, fill: bad_bg, stroke: (paint: bad, thickness: 0.9pt))
  content((3.8, 0.55), align(center)[
    全集群多层交换网 \
    #text(size: 7.2pt, fill: bad)[跨机架共享收敛带宽]
  ])
  line((7.6, 0.55), (9.0, 0.55), stroke: (paint: bad, thickness: 1.2pt), mark: (end: ">", fill: bad))
  rect((9.0, 0.05), (17.3, 1.05), radius: 4pt, fill: bad_bg, stroke: (paint: bad, thickness: 0.9pt))
  content((13.15, 0.55), align(center)[
    数据并行与 ZeRO-1 (D) \
    #text(size: 7.2pt, fill: bad)[每步归约 1 次，与反向计算重叠]
  ])
})
