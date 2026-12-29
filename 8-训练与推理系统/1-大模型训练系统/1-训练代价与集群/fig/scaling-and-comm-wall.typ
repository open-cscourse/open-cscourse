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

  // Left panel: Strong vs Weak scaling curves
  content((4.0, 5.85), text(weight: "bold", size: 8.8pt)[强扩展与弱扩展加速比规律])

  // Axes
  line((0.9, 0.70), (7.5, 0.70), mark: (end: ">", fill: ink), stroke: 0.8pt + ink)
  line((0.9, 0.70), (0.9, 5.20), mark: (end: ">", fill: ink), stroke: 0.8pt + ink)
  content((4.3, 0.22), text(size: 7.6pt)[加速卡规模 n])
  content((0.35, 5.08), text(size: 7.6pt)[加速比])

  // Ideal linear dashed
  line((0.9, 0.70), (6.5, 4.85), stroke: (paint: muted, thickness: 0.7pt, dash: "dashed"))
  content((5.0, 4.85), text(size: 7.4pt, fill: muted)[理想线性扩展])

  // Weak scaling (Gustafson) curve
  bezier((0.9, 0.70), (4.6, 3.25), (2.5, 1.80), (3.6, 2.60), stroke: 1.2pt + accent)
  bezier((4.6, 3.25), (7.1, 3.92), (5.5, 3.74), (6.3, 3.88), stroke: 1.2pt + accent)
  content((5.85, 4.28), text(size: 7.7pt, weight: "bold", fill: accent)[弱扩展 (数据并行)])
  content((5.95, 2.90), text(size: 7.2pt, fill: muted)[受全局批上限制约])

  // Strong scaling (Amdahl) curve
  line((0.9, 2.12), (7.2, 2.12), stroke: (paint: bad, thickness: 0.7pt, dash: "dotted"))
  bezier((0.9, 0.70), (3.8, 1.92), (1.7, 1.56), (2.7, 1.84), stroke: 1.2pt + bad)
  bezier((3.8, 1.92), (7.1, 2.06), (4.9, 2.00), (6.0, 2.04), stroke: 1.2pt + bad)
  content((5.45, 2.42), text(size: 7.7pt, weight: "bold", fill: bad)[强扩展上限 1/(1-P)])
  content((5.45, 1.48), text(size: 7.4pt, fill: bad)[受通信串行比例制约])

  // Divider
  line((8.1, 0.2), (8.1, 5.80), stroke: (paint: rgb("#CBD5E1"), thickness: 0.7pt))

  // Right panel: 70B @ 8192 GPUs communication wall comparison
  content((12.4, 5.85), text(weight: "bold", size: 8.8pt)[70B 模型 8192 卡单步耗时对比])

  // Bar 1: Compute time 2.07 s
  content((10.8, 4.88), text(size: 7.7pt)[单步前反向计算 (16M 词元, 40% MFU)])
  rect((8.7, 4.15), (11.18, 4.60), radius: 2pt, fill: soft-gray, stroke: 0.8pt + ink)
  content((12.15, 4.38), text(size: 7.9pt, weight: "bold")[2.07 s])

  // Bar 2: Flat cross-node ring 5.60 s
  content((11.5, 3.35), text(size: 7.7pt, fill: bad)[扁平跨节点全归约 (每卡收发 280 GB / 50 GB/s)])
  rect((8.7, 2.62), (15.42, 3.07), radius: 2pt, fill: soft-bad, stroke: 0.9pt + bad)
  content((16.1, 2.85), text(size: 7.9pt, weight: "bold", fill: bad)[5.60 s])

  // Bar 3: Hierarchical NVSwitch + Rail RDMA 0.73 s
  content((11.65, 1.82), text(size: 7.7pt, fill: accent)[节点内 NVSwitch 分层归约 + 同轨道聚合])
  rect((8.7, 1.09), (9.58, 1.54), radius: 2pt, fill: soft-accent, stroke: 0.9pt + accent)
  content((12.25, 1.32), text(size: 7.9pt, weight: "bold", fill: accent)[0.73 s (可与反向重叠)])
})
