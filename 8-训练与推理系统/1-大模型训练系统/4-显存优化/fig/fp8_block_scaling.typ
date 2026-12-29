#import "@preview/cetz:0.5.3"
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let muted = rgb("#5C6B77")
#let soft-accent = rgb("#E6F4F6")
#let soft-bad = rgb("#FCEAEA")
#let soft-ink = rgb("#EEF2F5")
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  rect((0.2, 3.05), (5.3, 4.50), radius: 3pt, fill: soft-ink, stroke: 0.7pt + ink)
  content((2.75, 4.22), text(size: 7.3pt)[前向激活 1×128 条带在线缩放])
  rect((0.45, 3.65), (2.65, 3.98), fill: soft-accent, stroke: 0.6pt + accent)
  rect((2.80, 3.65), (5.05, 3.98), fill: soft-bad, stroke: 0.7pt + bad)
  content((1.55, 3.81), text(size: 6.5pt, fill: accent)[常规块 紧缩放])
  content((3.92, 3.81), text(size: 6.5pt, fill: bad)[离群块 独立缩放])
  content((2.75, 3.32), text(size: 6.9pt, fill: ink)[输出 FP8 E4M3 + 每块 FP32 因子])

  rect((0.2, 1.65), (5.3, 2.78), radius: 3pt, fill: soft-ink, stroke: 0.7pt + ink)
  content((2.75, 2.45), text(size: 7.3pt)[模型权重 128×128 子块缩放])
  content((2.75, 1.98), text(size: 6.9pt, fill: ink)[输出 FP8 E4M3 + 子块缩放矩阵])

  rect((0.2, 0.30), (5.3, 1.38), radius: 3pt, fill: soft-accent, stroke: 0.7pt + accent)
  content((2.75, 1.05), text(size: 7.3pt, fill: accent)[反向输入梯度在线缩放])
  content((2.75, 0.58), text(size: 6.9pt)[输出 FP8 E5M2 (5 位指数防下溢)])

  rect((6.1, 1.25), (10.1, 3.90), radius: 3pt, fill: soft-accent, stroke: 0.9pt + accent)
  content((8.1, 3.00), align(center, text(size: 7.6pt, fill: accent)[FP8 张量核心\ 子块矩阵乘]))
  content((8.1, 1.95), align(center, text(size: 6.9pt)[每 128 元素完成\ 一次局部内积]))

  rect((10.9, 1.95), (15.4, 3.98), radius: 3pt, fill: white, stroke: 0.9pt + ink)
  content((13.15, 3.35), align(center, text(size: 7.5pt)[CUDA 核心 FP32 主累加器]))
  content((13.15, 2.50), align(center, text(size: 6.8pt, fill: muted)[乘回两路块缩放因子后累加\ 消除张量核心短累加器误差]))

  rect((10.9, 0.48), (15.4, 1.45), radius: 3pt, fill: soft-ink, stroke: 0.7pt + ink)
  content((13.15, 0.96), align(center, text(size: 7.3pt)[输出 BF16 激活或梯度]))

  line((5.3, 3.70), (6.1, 3.25), mark: (end: ">", size: 0.12), stroke: 0.8pt + ink)
  line((5.3, 2.25), (6.1, 2.58), mark: (end: ">", size: 0.12), stroke: 0.8pt + ink)
  line((5.3, 0.88), (6.1, 1.85), mark: (end: ">", size: 0.12), stroke: 0.8pt + accent)
  line((10.1, 2.80), (10.9, 2.80), mark: (end: ">", size: 0.12), stroke: 0.9pt + accent)
  line((13.15, 1.95), (13.15, 1.45), mark: (end: ">", size: 0.12), stroke: 0.8pt + ink)
})
