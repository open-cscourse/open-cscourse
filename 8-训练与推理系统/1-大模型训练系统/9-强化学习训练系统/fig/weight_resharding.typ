#import "@preview/cetz:0.5.3"

#let accent = rgb("#0B7285")
#let accent_bg = rgb("#E6F4F7")
#let ink = rgb("#1F2D3A")
#let muted = rgb("#5C6F82")
#let bad = rgb("#C92A2A")
#let bad_bg = rgb("#FDECEC")
#let neutral_bg = rgb("#F4F6F8")

#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  content((8.2, 6.3), text(weight: "bold")[训练分片布局向推理张量并行布局的零落地流式重同步])

  // 左侧：训练侧行分片
  content((2.5, 5.4), text(size: 8pt, weight: "bold")[训练器 (FSDP 行分片)])
  rect((0.4, 4.2), (4.6, 5.0), fill: neutral_bg, stroke: 0.8pt + ink)
  content((2.5, 4.6), text(size: 7.6pt)[训练卡 0：行分片 R0])
  rect((0.4, 3.2), (4.6, 4.0), fill: neutral_bg, stroke: 0.8pt + ink)
  content((2.5, 3.6), text(size: 7.6pt)[训练卡 1：行分片 R1])
  rect((0.4, 2.2), (4.6, 3.0), fill: neutral_bg, stroke: 0.8pt + ink)
  content((2.5, 2.6), text(size: 7.6pt)[训练卡 2：行分片 R2])
  rect((0.4, 1.2), (4.6, 2.0), fill: neutral_bg, stroke: 0.8pt + ink)
  content((2.5, 1.6), text(size: 7.6pt)[训练卡 3：行分片 R3])

  // 中间：流式分桶重排桥接
  rect((5.8, 2.1), (10.6, 4.8), radius: 4pt, fill: accent_bg, stroke: 1pt + accent)
  content((8.2, 4.15), text(weight: "bold", fill: accent)[流式分桶重排桥接])
  content((8.2, 3.4), text(size: 7.6pt)[逐桶上限 256 MiB 缓冲])
  content((8.2, 2.7), text(size: 7.6pt)[按列切块经 RDMA 点对点直发])

  rect((5.8, 0.9), (10.6, 1.7), radius: 3pt, fill: bad_bg, stroke: 0.8pt + bad)
  content((8.2, 1.3), text(size: 7.5pt, fill: bad)[无需落盘或单卡拼出完整权重])

  // 右侧：推理侧列切分 TP4
  content((13.9, 5.4), text(size: 8pt, weight: "bold", fill: accent)[推理引擎 (TP4 列切分)])
  rect((11.7, 1.2), (12.75, 5.0), fill: accent_bg, stroke: 0.8pt + accent)
  content((12.22, 3.1), text(size: 7.6pt)[C0])
  rect((12.85, 1.2), (13.9, 5.0), fill: accent_bg, stroke: 0.8pt + accent)
  content((13.37, 3.1), text(size: 7.6pt)[C1])
  rect((14.0, 1.2), (15.05, 5.0), fill: accent_bg, stroke: 0.8pt + accent)
  content((14.52, 3.1), text(size: 7.6pt)[C2])
  rect((15.15, 1.2), (16.2, 5.0), fill: accent_bg, stroke: 0.8pt + accent)
  content((15.67, 3.1), text(size: 7.6pt)[C3])

  // 箭头
  line((4.6, 4.6), (5.8, 3.8), mark: (end: ">"), stroke: 0.8pt + ink)
  line((4.6, 3.6), (5.8, 3.5), mark: (end: ">"), stroke: 0.8pt + ink)
  line((4.6, 2.6), (5.8, 3.2), mark: (end: ">"), stroke: 0.8pt + ink)
  line((4.6, 1.6), (5.8, 2.9), mark: (end: ">"), stroke: 0.8pt + ink)

  line((10.6, 3.8), (11.7, 4.3), mark: (end: ">"), stroke: 0.9pt + accent)
  line((10.6, 3.5), (12.85, 3.6), mark: (end: ">"), stroke: 0.9pt + accent)
  line((10.6, 3.2), (14.0, 2.8), mark: (end: ">"), stroke: 0.9pt + accent)
  line((10.6, 2.9), (15.15, 2.0), mark: (end: ">"), stroke: 0.9pt + accent)
})
