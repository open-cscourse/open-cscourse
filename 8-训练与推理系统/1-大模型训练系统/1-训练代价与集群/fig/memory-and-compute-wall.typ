#import "@preview/cetz:0.5.3"

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let muted = rgb("#5C6B77")
#let soft-accent = rgb("#E3FAFC")
#let soft-bad = rgb("#FFF5F5")
#let soft-gray = rgb("#F1F5F9")

#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  // Left panel title
  content((3.9, 6.02), text(weight: "bold", size: 8.8pt)[7B 模型单副本显存账本 (GB)])

  // Stacked bars (x: 0.4..4.65)
  rect((0.4, 0.0), (4.65, 0.52), fill: rgb("#CFE8EF"), stroke: 0.7pt + accent)
  content((2.525, 0.26), text(size: 7.3pt)[BF16 参数 14 GB (2B)])

  rect((0.4, 0.52), (4.65, 1.04), fill: rgb("#B2DFDB"), stroke: 0.7pt + accent)
  content((2.525, 0.78), text(size: 7.3pt)[BF16 梯度 14 GB (2B)])

  rect((0.4, 1.04), (4.65, 2.08), fill: soft-accent, stroke: 0.7pt + accent)
  content((2.525, 1.56), text(size: 7.6pt)[FP32 主参数副本 28 GB (4B)])

  rect((0.4, 2.08), (4.65, 4.16), fill: soft-gray, stroke: 0.7pt + ink)
  content((2.525, 3.52), text(size: 7.7pt)[AdamW 一阶与二阶矩])
  content((2.525, 2.48), text(size: 7.7pt)[56 GB (4B + 4B)])

  rect((0.4, 4.16), (4.65, 5.45), fill: soft-bad, stroke: (paint: bad, thickness: 0.8pt, dash: "dashed"))
  content((2.525, 4.80), text(size: 7.6pt, fill: bad)[微批激活与缓冲 36.5 GB+])

  // Persistent 112 GB bracket (x = 5.00)
  line((4.78, 0.05), (5.00, 0.05), (5.00, 4.12), (4.78, 4.12), stroke: 0.8pt + accent)
  content((6.50, 1.92), text(size: 7.8pt, weight: "bold", fill: accent)[常驻状态 112 GB])
  content((6.50, 1.40), text(size: 7.3pt, fill: muted)[每参数 16 字节])

  // 80 GB single-GPU HBM ceiling line (80 / 112 * 4.16 = 2.97)
  line((0.15, 2.97), (7.85, 2.97), stroke: (paint: bad, thickness: 1.15pt, dash: "dashed"))
  rect((5.15, 3.08), (7.90, 3.55), radius: 2pt, fill: white, stroke: none)
  content((6.52, 3.31), text(size: 7.6pt, weight: "bold", fill: bad)[单卡 80 GB 上限])

  // Divider
  line((8.20, 0.0), (8.20, 5.95), stroke: (paint: rgb("#CBD5E1"), thickness: 0.7pt))

  // Right panel: 6ND compute wall
  content((12.6, 6.02), text(weight: "bold", size: 8.8pt)[7B 配 15T 词元算力与时间墙])

  rect((8.65, 4.28), (16.65, 5.45), radius: 3pt, fill: soft-gray, stroke: 0.7pt + ink)
  content((12.65, 5.05), text(size: 8.0pt, weight: "bold")[总运算量 6ND = 6.3×10²³ FLOP])
  content((12.65, 4.58), text(size: 7.2pt, fill: muted)[H100 峰值 989 TFLOP/s, 40% MFU 实得 395.6 TFLOP/s])

  // Single GPU box
  rect((8.65, 2.38), (16.65, 3.60), radius: 3pt, fill: soft-bad, stroke: 0.9pt + bad)
  content((12.65, 3.18), text(size: 8.0pt, weight: "bold", fill: bad)[单卡串行执行: 约 50.5 年])
  content((12.65, 2.68), text(size: 7.4pt, fill: ink)[累计需 44.2 万 GPU 小时])

  // Arrow down
  line((12.65, 2.30), (12.65, 1.48), mark: (end: ">", fill: accent), stroke: 1.1pt + accent)
  content((14.45, 1.89), text(size: 7.5pt, fill: accent)[千卡集群切分])

  // 1024 GPU box
  rect((8.65, 0.15), (16.65, 1.38), radius: 3pt, fill: soft-accent, stroke: 0.9pt + accent)
  content((12.65, 0.96), text(size: 8.0pt, weight: "bold", fill: accent)[1024 卡并行 (40% MFU): 18.0 天])
  content((12.65, 0.45), text(size: 7.1pt, fill: ink)[70B 同词元量于 8192 卡需 22.5 天与 4.34 GWh 电])
})
