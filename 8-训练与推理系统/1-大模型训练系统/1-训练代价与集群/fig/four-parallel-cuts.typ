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

  // 1. Data batch on left -> DP cut
  rect((0.0, 1.95), (3.5, 4.35), radius: 3pt, fill: soft-gray, stroke: 0.8pt + ink)
  content((1.75, 3.80), text(size: 8.0pt, weight: "bold")[输入微批张量])
  content((1.75, 3.24), text(size: 7.4pt)[[批次 B, 序列 S, 维 H]])
  line((0.25, 2.74), (3.25, 2.74), stroke: (paint: accent, thickness: 1.0pt, dash: "dashed"))
  content((1.75, 2.32), text(size: 7.5pt, weight: "bold", fill: accent)[1. 数据并行 DP: 切 B])

  // Callout below DP
  rect((0.0, 0.35), (4.25, 1.45), radius: 3pt, fill: soft-accent, stroke: 0.7pt + accent)
  content((2.125, 1.12), text(size: 7.5pt, weight: "bold", fill: accent)[DP: 每步 1 次梯度归约])
  content((2.125, 0.66), text(size: 7.1pt)[映射至跨节点 50 GB/s 域])
  line((1.75, 1.95), (1.75, 1.45), mark: (end: ">", fill: accent), stroke: 0.8pt + accent)

  // Arrow from input to Stage 0
  line((3.5, 3.15), (4.45, 3.15), mark: (end: ">", fill: ink), stroke: 0.9pt + ink)

  // Stage 0 container (Layers 1..k)
  rect((4.45, 1.80), (10.55, 4.65), radius: 4pt, fill: white, stroke: 0.9pt + ink)
  content((7.50, 4.30), text(size: 7.9pt, weight: "bold")[阶段 0 (第 1..k 层, 节点内高速域)])

  // Inside Stage 0: Attention/FFN box (TP/SP) and MoE box (EP)
  rect((4.72, 3.10), (10.28, 3.90), radius: 2pt, fill: soft-bad, stroke: 0.8pt + bad)
  content((7.50, 3.50), text(size: 7.4pt, weight: "bold", fill: bad)[2. 张量与序列并行 TP/SP: 切 H, S])

  rect((4.72, 2.08), (10.28, 2.88), radius: 2pt, fill: soft-gray, stroke: 0.7pt + accent)
  content((7.50, 2.48), text(size: 7.4pt, weight: "bold", fill: accent)[4. 专家并行 EP: 切稀疏专家维])

  // Callout above TP/SP
  rect((4.35, 5.12), (10.70, 6.20), radius: 3pt, fill: soft-bad, stroke: 0.8pt + bad)
  content((7.525, 5.84), text(size: 7.5pt, weight: "bold", fill: bad)[TP/SP: 每层 2 次集合通信, O(L) 高频])
  content((7.525, 5.38), text(size: 7.0pt)[必须留在节点内 NVSwitch 双向 900 GB/s 域])
  line((7.50, 4.65), (7.50, 5.12), mark: (end: ">", fill: bad), stroke: 0.8pt + bad)

  // Callout below EP
  rect((4.65, 0.35), (10.35, 1.38), radius: 3pt, fill: soft-gray, stroke: 0.7pt + accent)
  content((7.50, 1.05), text(size: 7.5pt, weight: "bold", fill: accent)[EP: 每 MoE 层 2 次全对全路由])
  content((7.50, 0.62), text(size: 7.1pt)[映射至节点内或同轨道近邻域])
  line((7.50, 1.80), (7.50, 1.38), mark: (end: ">", fill: accent), stroke: 0.8pt + accent)

  // PP cut between Stage 0 and Stage 1
  line((11.20, 1.65), (11.20, 4.82), stroke: (paint: accent, thickness: 1.2pt, dash: "dashed"))
  line((10.55, 3.15), (11.85, 3.15), mark: (end: ">", fill: accent), stroke: 1.0pt + accent)

  // Stage 1 container (Layers k+1..L)
  rect((11.85, 1.80), (16.55, 4.65), radius: 4pt, fill: soft-gray, stroke: 0.9pt + ink)
  content((14.20, 3.70), text(size: 8.0pt, weight: "bold")[阶段 1 (第 k+1..L 层)])
  content((14.20, 3.02), text(size: 7.3pt, fill: muted)[跨节点模型副本分片])
  content((14.20, 2.40), text(size: 7.6pt, weight: "bold", fill: accent)[3. 流水线并行 PP])

  // Callout above PP cut
  rect((11.05, 5.12), (16.55, 6.20), radius: 3pt, fill: soft-accent, stroke: 0.8pt + accent)
  content((13.80, 5.84), text(size: 7.5pt, weight: "bold", fill: accent)[PP: 仅切口点对点收发激活])
  content((13.80, 5.38), text(size: 7.0pt)[跨节点 50 GB/s 域扩展超大规模层深])
  line((11.20, 4.82), (12.2, 5.12), mark: (end: ">", fill: accent), stroke: 0.8pt + accent)
})
