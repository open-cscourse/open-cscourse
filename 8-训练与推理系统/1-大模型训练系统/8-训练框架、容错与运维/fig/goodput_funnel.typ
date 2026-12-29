#import "@preview/cetz:0.5.3"
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: rgb("#1F2D3A"))

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let muted = rgb("#64748B")
#let soft-accent = rgb("#E6F4F6")
#let soft-bad = rgb("#FFF0F0")
#let soft-gray = rgb("#F4F6F8")

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  // Four-stage narrowing horizontal bars (funnel)
  rect((0.2, 4.1), (15.8, 5.05), radius: 3pt, fill: soft-gray, stroke: 0.85pt + ink)
  content((8.0, 4.57), [物理集群总卡数 $G$（100% 理论峰值墙钟容量）])

  content((12.8, 3.65), text(size: 7.6pt, fill: bad)[扣除：坏机维修、排队碎片与健康排空])
  line((8.0, 4.1), (8.0, 3.3), mark: (end: ">"), stroke: 0.85pt + muted)

  rect((0.2, 2.35), (14.4, 3.3), radius: 3pt, fill: soft-accent, stroke: 0.85pt + accent)
  content((7.3, 2.82), [作业实际占用健康卡时（约 95% 调度可用率）])

  content((12.3, 1.9), text(size: 7.6pt, fill: bad)[扣除：检查点停顿、故障回滚重算与重会合])
  line((7.3, 2.35), (7.3, 1.55), mark: (end: ">"), stroke: 0.85pt + accent)

  rect((0.2, 0.6), (13.2, 1.55), radius: 3pt, fill: soft-accent, stroke: 0.95pt + accent)
  content((6.7, 1.07), [有效推进训练时间 ETTR（异步快照 + 热备可达 90% 至 97%）])

  content((11.6, 0.15), text(size: 7.6pt, fill: bad)[扣除：流水线气泡、未重叠通信与访存停顿])
  line((5.0, 0.6), (5.0, -0.2), mark: (end: ">"), stroke: 0.95pt + accent)

  rect((0.2, -1.15), (8.2, -0.2), radius: 3pt, fill: rgb("#D0EBFF"), stroke: 1.1pt + accent)
  content((4.2, -0.67), text(weight: "bold", fill: ink)[有效模型算力产出（MFU 约 42% 至 50%）])
})
