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

  // 左侧：高算力芯片进程网格 A
  rect((0.0, 1.15), (7.1, 4.90), radius: 5pt, fill: accent_bg, stroke: (paint: accent, thickness: 1.1pt))
  content((3.55, 4.46), text(size: 8.0pt, fill: accent)[进程网格 A（高算力芯片池）])

  rect((0.45, 2.84), (6.65, 4.02), radius: 4pt, fill: white, stroke: (paint: accent, thickness: 0.9pt))
  content((3.55, 3.43), align(center)[
    阶段 1 至 2：承担 60 层 \
    #text(size: 7.2pt, fill: ink)[按实际吞吐比例多分配网络层]
  ])

  rect((0.45, 1.42), (6.65, 2.60), radius: 4pt, fill: white, stroke: (paint: accent, thickness: 0.9pt))
  content((3.55, 2.01), align(center)[
    内部独立切分：T#sub[A] = 8, D#sub[A] = 8 \
    #text(size: 7.2pt, fill: accent)[原生通信库跑高频 AllReduce]
  ])

  // 中间唯一跨厂商连接：标准 RDMA 点对点流水线边界
  line((7.1, 3.24), (9.9, 3.24), stroke: (paint: bad, thickness: 1.4pt), mark: (end: ">", fill: bad))
  line((9.9, 2.74), (7.1, 2.74), stroke: (paint: bad, thickness: 1.4pt), mark: (end: ">", fill: bad))
  content((8.5, 3.72), text(size: 7.2pt, fill: bad)[激活前传])
  content((8.5, 2.24), text(size: 7.2pt, fill: bad)[梯度反传])

  // 右侧：次级算力芯片进程网格 B
  rect((9.9, 1.15), (17.0, 4.90), radius: 5pt, fill: panel, stroke: (paint: ink, thickness: 1.0pt))
  content((13.45, 4.46), text(size: 8.0pt, fill: ink)[进程网格 B（异构芯片池）])

  rect((10.35, 2.84), (16.55, 4.02), radius: 4pt, fill: white, stroke: (paint: ink, thickness: 0.9pt))
  content((13.45, 3.43), align(center)[
    阶段 3：承担 36 层 \
    #text(size: 7.2pt, fill: muted)[对齐单微批次阶段执行耗时]
  ])

  rect((10.35, 1.42), (16.55, 2.60), radius: 4pt, fill: white, stroke: (paint: ink, thickness: 0.9pt))
  content((13.45, 2.01), align(center)[
    内部独立切分：T#sub[B] = 4, D#sub[B] = 8 \
    #text(size: 7.2pt, fill: muted)[适配较小机内互联带宽与显存]
  ])

  // 底部跨芯拓扑隔离结论条
  rect((0.0, 0.10), (17.0, 0.95), radius: 4pt, fill: bad_bg, stroke: (paint: bad, thickness: 0.8pt))
  content((8.5, 0.525), text(size: 7.7pt, fill: bad)[高频集合通信封闭在同构网格内，跨厂商链路仅走标准 RDMA 传低频流水线边界])
})
