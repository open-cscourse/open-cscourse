#import "@preview/cetz:0.5.3"

#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: rgb("#1F2D3A"))

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let accent-bg = rgb("#E6F4F7")
#let soft-bg = rgb("#F4F6F8")
#let bad-bg = rgb("#FFF0F0")

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  // 上轨：普通张量并行
  content((0.0, 4.55), anchor: "west", text(size: 7.9pt, fill: bad)[普通张量并行：单次全归约通信量 $2 (T - 1) \/ T dot V$，层边界激活在每卡完整复制 $(s, h)$])

  rect((0.0, 3.12), (3.0, 4.22), radius: 3pt, fill: soft-bg, stroke: 0.8pt + ink)
  content((1.5, 3.67), align(center)[行并行输出\ 部分和 $(s, h)$])

  rect((3.5, 3.12), (6.6, 4.22), radius: 3pt, fill: bad-bg, stroke: 0.85pt + bad)
  content((5.05, 3.67), align(center)[全归约\ #text(size: 7.5pt)[流量 $2 (T - 1) V \/ T$]])

  rect((7.1, 3.12), (13.3, 4.22), radius: 3pt, fill: bad-bg, stroke: (paint: bad, thickness: 0.85pt, dash: "dashed"))
  content((10.2, 3.67), align(center)[残差 + 归一化 + 随机失活\ #text(size: 7.7pt)[每卡冗余复制 $(s, h)$（64 MiB）]])

  rect((13.8, 3.12), (16.7, 4.22), radius: 3pt, fill: soft-bg, stroke: 0.8pt + ink)
  content((15.25, 3.67), align(center)[列并行输入\ 完整 $(s, h)$])

  line((3.0, 3.67), (3.5, 3.67), stroke: 0.8pt + ink, mark: (end: ">", size: 0.15))
  line((6.6, 3.67), (7.1, 3.67), stroke: 0.8pt + bad, mark: (end: ">", size: 0.15))
  line((13.3, 3.67), (13.8, 3.67), stroke: 0.8pt + ink, mark: (end: ">", size: 0.15))

  // 下轨：张量并行 + 序列并行
  content((0.0, 2.22), anchor: "west", text(size: 7.9pt, fill: accent)[张量并行 + 序列并行：拆为归约散播加全收集，总通信字节零增加，边界激活显存除以 $T$])

  rect((0.0, 0.80), (3.0, 1.90), radius: 3pt, fill: soft-bg, stroke: 0.8pt + ink)
  content((1.5, 1.35), align(center)[行并行输出\ 部分和 $(s, h)$])

  rect((3.45, 0.80), (6.3, 1.90), radius: 3pt, fill: accent-bg, stroke: 0.85pt + accent)
  content((4.875, 1.35), align(center)[归约散播\ #text(size: 7.5pt)[流量 $(T - 1) V \/ T$]])

  rect((6.75, 0.80), (10.5, 1.90), radius: 3pt, fill: white, stroke: 0.9pt + accent)
  content((8.625, 1.35), align(center)[序列并行段 $(s\/T, h)$\ #text(size: 7.7pt)[显存降至 $64\/T$ MiB]])

  rect((10.95, 0.80), (13.8, 1.90), radius: 3pt, fill: accent-bg, stroke: 0.85pt + accent)
  content((12.375, 1.35), align(center)[全收集\ #text(size: 7.5pt)[流量 $(T - 1) V \/ T$]])

  rect((14.25, 0.80), (16.7, 1.90), radius: 3pt, fill: soft-bg, stroke: 0.8pt + ink)
  content((15.475, 1.35), align(center)[列并行输入\ 完整 $(s, h)$])

  line((3.0, 1.35), (3.45, 1.35), stroke: 0.8pt + ink, mark: (end: ">", size: 0.15))
  line((6.3, 1.35), (6.75, 1.35), stroke: 0.8pt + accent, mark: (end: ">", size: 0.15))
  line((10.5, 1.35), (10.95, 1.35), stroke: 0.8pt + accent, mark: (end: ">", size: 0.15))
  line((13.8, 1.35), (14.25, 1.35), stroke: 0.8pt + ink, mark: (end: ">", size: 0.15))
})
