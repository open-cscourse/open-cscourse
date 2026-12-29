#import "@preview/cetz:0.5.3"

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let accent_soft = rgb("#E6F4F6")
#let bad_soft = rgb("#FDECEC")
#let panel = rgb("#F5F7F9")
#let border = rgb("#CBD5E1")
#let muted = rgb("#52606D")

#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  // Top strip: Why traditional offline whole-graph static compilation breaks
  rect((0.2, 3.55), (16.6, 5.25), radius: 4pt, fill: bad_soft, stroke: 1.0pt + bad)
  content((8.4, 4.92), text(weight: "bold", fill: bad)[传统离线全图静态编译为何难以独自支撑在线大模型])

  rect((0.6, 3.76), (5.3, 4.58), radius: 3pt, fill: white, stroke: 0.8pt + bad)
  content((2.95, 4.17), text(size: 7.8pt)[批大小与序列长度每步剧变])

  rect((6.05, 3.76), (10.75, 4.58), radius: 3pt, fill: white, stroke: 0.8pt + bad)
  content((8.40, 4.17), text(size: 7.8pt)[分页 KV 非连续物理页寻址])

  rect((11.5, 3.76), (16.2, 4.58), radius: 3pt, fill: white, stroke: 0.8pt + bad)
  content((13.85, 4.17), text(size: 7.8pt, fill: bad)[高频重编译或海量填充浪费])

  line((5.3, 4.17), (6.05, 4.17), mark: (end: ">"), stroke: 0.9pt + bad)
  line((10.75, 4.17), (11.5, 4.17), mark: (end: ">"), stroke: 0.9pt + bad)

  // Bottom strip: Modern LLM Engine Runtime + Piecewise Compilation Collaboration
  rect((0.2, 0.30), (16.6, 3.22), radius: 5pt, fill: accent_soft, stroke: 1.1pt + accent)
  content((8.4, 2.88), text(weight: "bold", fill: accent)[现代推理引擎: 动态运行时主导 + 局部分段编译协同])

  rect((0.6, 0.58), (5.3, 2.50), radius: 3pt, fill: white, stroke: 0.9pt + accent)
  content((2.95, 2.06), text(weight: "bold")[动态运行时核心])
  content((2.95, 1.52), text(size: 7.5pt, fill: muted)[连续批处理步进调度])
  content((2.95, 1.00), text(size: 7.5pt, fill: muted)[分页块表即时映射])

  rect((6.05, 1.62), (10.85, 2.50), radius: 3pt, fill: white, stroke: 0.85pt + ink)
  content((8.45, 2.20), text(size: 7.9pt, weight: "bold")[重算与访存专用核])
  content((8.45, 1.84), text(size: 7.4pt, fill: muted)[FlashInfer / DeepGEMM])

  rect((6.05, 0.58), (10.85, 1.46), radius: 3pt, fill: white, stroke: 0.85pt + accent)
  content((8.45, 1.16), text(size: 7.9pt, weight: "bold")[逐元素局部编译融合])
  content((8.45, 0.80), text(size: 7.4pt, fill: muted)[`torch.compile` 归一化链])

  rect((11.6, 0.58), (16.2, 2.50), radius: 3pt, fill: white, stroke: 0.9pt + accent)
  content((13.9, 2.06), text(weight: "bold")[分段桶化 CUDA 图])
  content((13.9, 1.52), text(size: 7.5pt, fill: muted)[按批大小分桶录制重放])
  content((13.9, 1.00), text(size: 7.5pt, fill: muted)[免除核函数启动开销])

  line((5.3, 2.02), (6.05, 2.06), mark: (end: ">"), stroke: 0.9pt + accent)
  line((5.3, 1.10), (6.05, 1.02), mark: (end: ">"), stroke: 0.9pt + accent)
  line((10.85, 2.06), (11.6, 1.94), mark: (end: ">"), stroke: 0.9pt + accent)
  line((10.85, 1.02), (11.6, 1.16), mark: (end: ">"), stroke: 0.9pt + accent)
})
