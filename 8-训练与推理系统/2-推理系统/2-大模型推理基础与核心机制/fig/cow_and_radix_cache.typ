#import "@preview/cetz:0.5.3"
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let muted = rgb("#64748B")
#let soft = rgb("#E6F4F6")
#let softbad = rgb("#FDECEC")
#let slate = rgb("#E2E8F0")
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  content((4.3, 5.55), text(fill: accent, size: 8.0pt)[基数树前缀哈希命中与 LRU 淘汰])

  rect((1.0, 4.42), (7.6, 5.05), radius: 3pt, fill: soft, stroke: 0.9pt + accent)
  content((4.3, 4.73), text(size: 7.0pt)[系统提示前缀 (块 10..21，引用计数 = 2)])

  rect((0.8, 3.05), (4.1, 3.82), radius: 3pt, fill: rgb("#D0EBFF"), stroke: 0.8pt + accent)
  content((2.45, 3.43), text(size: 6.9pt)[对话 A 历史\ (块 35，引用 = 1)])

  rect((4.5, 3.05), (7.8, 3.82), radius: 3pt, fill: slate, stroke: (paint: muted, thickness: 0.8pt, dash: "dashed"))
  content((6.15, 3.43), text(size: 6.9pt, fill: muted)[已完结会话 B\ (块 42，引用 = 0)])

  line((3.4, 4.42), (2.45, 3.82), mark: (end: ">"), stroke: 0.8pt + accent)
  line((5.2, 4.42), (6.15, 3.82), mark: (end: ">"), stroke: 0.8pt + muted)

  rect((0.8, 1.40), (7.8, 2.42), radius: 3pt, fill: rgb("#F8FAFC"), stroke: 0.7pt + muted)
  content((4.3, 2.10), text(size: 7.0pt, fill: accent)[新请求前缀哈希命中 → 免重算预填充])
  content((4.3, 1.68), text(size: 6.8pt, fill: muted)[引用归零块留驻 LRU 队列，缺块时按序回收])
  line((6.15, 3.05), (5.8, 2.42), mark: (end: ">"), stroke: (paint: muted, thickness: 0.7pt, dash: "dashed"))

  line((8.35, 1.3), (8.35, 5.7), stroke: 0.5pt + slate)

  content((12.4, 5.55), text(fill: accent, size: 8.0pt)[并行采样写时复制 (Copy-on-Write)])

  rect((8.9, 4.42), (11.7, 5.02), fill: soft, stroke: 0.8pt + accent)
  content((10.3, 4.72), text(size: 7.1pt)[样本 1 块表])

  rect((13.1, 4.42), (15.9, 5.02), fill: soft, stroke: 0.8pt + accent)
  content((14.5, 4.72), text(size: 7.1pt)[样本 2 块表])

  rect((9.9, 3.10), (14.9, 3.75), fill: soft, stroke: 0.9pt + accent)
  content((12.4, 3.42), text(size: 7.0pt)[共享提示物理块 8 (引用 = 2)])
  line((10.5, 4.42), (11.7, 3.75), mark: (end: ">"), stroke: 0.8pt + accent)
  line((14.3, 4.42), (13.1, 3.75), mark: (end: ">"), stroke: 0.8pt + accent)

  rect((8.8, 1.40), (12.0, 2.28), fill: rgb("#D0EBFF"), stroke: 0.8pt + accent)
  content((10.4, 1.84), text(size: 6.8pt)[原尾块 9 (引用→1)\ 续写词元 X])

  rect((12.8, 1.40), (16.2, 2.28), fill: softbad, stroke: 0.8pt + bad)
  content((14.5, 1.84), text(size: 6.8pt, fill: bad)[新复制块 14 (引用=1)\ 续写词元 Y])

  line((9.5, 4.42), (9.8, 2.28), mark: (end: ">"), stroke: 0.7pt + accent)
  line((15.3, 4.42), (14.9, 2.28), mark: (end: ">"), stroke: 0.7pt + bad)
  line((12.0, 1.84), (12.8, 1.84), mark: (end: ">"), stroke: (paint: bad, thickness: 0.8pt, dash: "dashed"))
})
