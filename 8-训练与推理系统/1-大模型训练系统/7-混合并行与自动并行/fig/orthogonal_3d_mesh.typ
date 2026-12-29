#import "@preview/cetz:0.5.3": canvas, draw

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let accent_bg = rgb("#E6F4F6")
#let bad_bg = rgb("#FFF0F0")
#let panel = rgb("#F8FAFC")
#let border = rgb("#CBD5E1")
#let muted = rgb("#475569")

#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#canvas(length: 0.78cm, {
  import draw: *

  // 左侧面板：数据并行副本 d = 0
  rect((0.0, 0.10), (4.6, 4.78), radius: 5pt, fill: panel, stroke: (paint: ink, thickness: 0.9pt))
  content((2.3, 4.38), text(size: 8.0pt, fill: ink)[数据副本 d = 0])

  rect((0.3, 2.62), (2.15, 3.98), radius: 4pt, fill: accent_bg, stroke: (paint: accent, thickness: 1.1pt))
  content((1.225, 3.30), align(center)[Rank 2 \ #text(size: 7.3pt, fill: accent)[(0,1,0)]])

  rect((2.45, 2.62), (4.3, 3.98), radius: 4pt, fill: white, stroke: (paint: border, thickness: 0.8pt))
  content((3.375, 3.30), align(center)[Rank 3 \ #text(size: 7.3pt, fill: muted)[(0,1,1)]])

  rect((0.3, 0.62), (2.15, 1.98), radius: 4pt, fill: accent, stroke: (paint: accent, thickness: 1.2pt))
  content((1.225, 1.30), align(center)[#text(fill: white)[Rank 0] \ #text(size: 7.3pt, fill: white)[(0,0,0)]])

  rect((2.45, 0.62), (4.3, 1.98), radius: 4pt, fill: accent_bg, stroke: (paint: accent, thickness: 1.1pt))
  content((3.375, 1.30), align(center)[Rank 1 \ #text(size: 7.3pt, fill: accent)[(0,0,1)]])

  // 中间面板：数据并行副本 d = 1
  rect((5.0, 0.10), (9.6, 4.78), radius: 5pt, fill: panel, stroke: (paint: border, thickness: 0.9pt, dash: "dashed"))
  content((7.3, 4.38), text(size: 8.0pt, fill: muted)[数据副本 d = 1])

  rect((5.3, 2.62), (7.15, 3.98), radius: 4pt, fill: white, stroke: (paint: border, thickness: 0.8pt))
  content((6.225, 3.30), align(center)[Rank 6 \ #text(size: 7.3pt, fill: muted)[(1,1,0)]])

  rect((7.45, 2.62), (9.3, 3.98), radius: 4pt, fill: white, stroke: (paint: border, thickness: 0.8pt))
  content((8.375, 3.30), align(center)[Rank 7 \ #text(size: 7.3pt, fill: muted)[(1,1,1)]])

  rect((5.3, 0.62), (7.15, 1.98), radius: 4pt, fill: bad_bg, stroke: (paint: bad, thickness: 1.1pt))
  content((6.225, 1.30), align(center)[#text(fill: bad)[Rank 4] \ #text(size: 7.3pt, fill: bad)[(1,0,0)]])

  rect((7.45, 0.62), (9.3, 1.98), radius: 4pt, fill: white, stroke: (paint: border, thickness: 0.8pt))
  content((8.375, 1.30), align(center)[Rank 5 \ #text(size: 7.3pt, fill: muted)[(1,0,1)]])

  // 从 Rank 0 出发的三条正交通信连线
  line((2.15, 1.30), (2.45, 1.30), stroke: (paint: accent, thickness: 1.5pt), mark: (end: ">", fill: accent))
  line((1.225, 1.98), (1.225, 2.62), stroke: (paint: accent, thickness: 1.4pt, dash: "dashed"), mark: (end: ">", fill: accent))
  content((1.7, 2.30), text(size: 7.3pt, fill: accent)[PP])

  bezier((1.225, 0.62), (6.225, 0.62), (2.5, 0.20), (4.9, 0.20), stroke: (paint: bad, thickness: 1.3pt), mark: (end: ">", fill: bad))

  // 右侧四张正交进程组说明卡
  rect((10.1, 3.70), (17.3, 4.78), radius: 4pt, fill: panel, stroke: (paint: ink, thickness: 0.8pt))
  content((13.7, 4.24), align(center)[
    编码：rank = d(PT) + pT + t \
    #text(size: 7.2pt, fill: muted)[三组仅在 {Rank 0} 处唯一相交]
  ])

  rect((10.1, 2.50), (17.3, 3.58), radius: 4pt, fill: accent_bg, stroke: (paint: accent, thickness: 1.0pt))
  content((13.7, 3.04), align(center)[
    TP 组 {0, 1}：固定 (d, p)，步长 1 \
    #text(size: 7.2pt, fill: ink)[连续编号落入同机 NVSwitch]
  ])

  rect((10.1, 1.30), (17.3, 2.38), radius: 4pt, fill: white, stroke: (paint: accent, thickness: 0.9pt, dash: "dashed"))
  content((13.7, 1.84), align(center)[
    PP 组 {0, 2}：固定 (d, t)，步长 T \
    #text(size: 7.2pt, fill: muted)[跨阶段点对点传边界激活]
  ])

  rect((10.1, 0.10), (17.3, 1.18), radius: 4pt, fill: bad_bg, stroke: (paint: bad, thickness: 0.9pt))
  content((13.7, 0.64), align(center)[
    DP 组 {0, 4}：固定 (p, t)，步长 P T \
    #text(size: 7.2pt, fill: bad)[跨副本归约同步分片梯度]
  ])
})
