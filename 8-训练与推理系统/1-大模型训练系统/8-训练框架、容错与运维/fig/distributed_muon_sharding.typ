#import "@preview/cetz:0.5.3"
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: rgb("#1F2D3A"))

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let muted = rgb("#64748B")
#let soft-accent = rgb("#E6F4F6")
#let soft-gray = rgb("#F4F6F8")

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  // Step 1: 1D FSDP flat slices
  rect((0.1, 0.6), (3.5, 4.2), radius: 3pt, fill: soft-gray, stroke: 0.85pt + ink)
  content((1.8, 3.7), text(weight: "bold")[一维动量切片])
  rect((0.4, 2.7), (3.2, 3.25), radius: 2pt, fill: white, stroke: 0.7pt + muted)
  content((1.8, 2.97), text(size: 7.6pt)[卡 0 持各层切片 0])
  rect((0.4, 1.9), (3.2, 2.45), radius: 2pt, fill: white, stroke: 0.7pt + muted)
  content((1.8, 2.17), text(size: 7.6pt)[卡 1 持各层切片 1])
  rect((0.4, 1.1), (3.2, 1.65), radius: 2pt, fill: white, stroke: 0.7pt + muted)
  content((1.8, 1.37), text(size: 7.6pt)[卡 2 持各层切片 2])

  line((3.5, 2.4), (4.6, 2.4), mark: (end: ">"), stroke: 0.95pt + accent)
  content((4.05, 2.85), text(size: 7.3pt, fill: accent)[装箱汇聚])

  // Step 2: Owner rank holds whole 2D matrices
  rect((4.4, 0.6), (8.5, 4.2), radius: 3pt, fill: soft-accent, stroke: 0.9pt + accent)
  content((6.45, 3.7), text(weight: "bold", fill: accent)[属主卡持完整矩阵])
  rect((4.65, 2.7), (8.25, 3.25), radius: 2pt, fill: white, stroke: 0.75pt + accent)
  content((6.45, 2.97), text(size: 7.6pt)[卡 0 持完整矩阵 $W_A$])
  rect((4.65, 1.9), (8.25, 2.45), radius: 2pt, fill: white, stroke: 0.75pt + accent)
  content((6.45, 2.17), text(size: 7.6pt)[卡 1 持完整矩阵 $W_B$])
  rect((4.65, 1.1), (8.25, 1.65), radius: 2pt, fill: white, stroke: 0.75pt + accent)
  content((6.45, 1.37), text(size: 7.6pt)[卡 2 持完整矩阵 $W_C$])

  line((8.5, 2.4), (9.3, 2.4), mark: (end: ">"), stroke: 0.95pt + accent)

  // Step 3: Local Newton-Schulz iteration (zero intra-GEMM comm)
  rect((9.3, 0.6), (13.6, 4.2), radius: 3pt, fill: rgb("#D0EBFF"), stroke: 1.0pt + accent)
  content((11.45, 3.65), text(weight: "bold")[卡内牛顿-舒尔茨])
  content((11.45, 2.3), align(center)[5 轮对称矩阵乘\ $X_(k+1) <- f(X_k, X_k X_k^top)$\ 全程零跨卡通信])

  line((13.6, 2.4), (14.3, 2.4), mark: (end: ">"), stroke: 0.95pt + accent)

  // Step 4: Scatter back to FSDP slices
  rect((14.3, 0.6), (17.1, 4.2), radius: 3pt, fill: soft-gray, stroke: 0.85pt + ink)
  content((15.7, 3.65), text(weight: "bold")[回写分片])
  content((15.7, 2.2), align(center)[正交更新量\ 按切片分发回\ 原 FSDP 各卡])
})
