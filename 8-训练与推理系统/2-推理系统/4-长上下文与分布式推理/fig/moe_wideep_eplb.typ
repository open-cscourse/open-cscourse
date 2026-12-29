#import "@preview/cetz:0.5.3"

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let muted = rgb("#6C7A89")
#let soft-accent = rgb("#E6F4F6")
#let soft-bad = rgb("#FFEAEA")
#let soft-gray = rgb("#F2F5F8")

#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  rect((0.0, 0.2), (7.4, 4.0), radius: 4pt, fill: white, stroke: 0.8pt + rgb("#CBD5E1"))
  content((3.7, 3.66), text(size: 7.8pt, fill: ink)[大规模专家并行 (WideEP)])

  rect((0.4, 2.86), (3.25, 3.34), radius: 2pt, fill: soft-gray, stroke: 0.8pt + ink)
  content((1.82, 3.1), text(size: 6.9pt)[注意力 DP 秩 0])
  rect((4.1, 2.86), (6.95, 3.34), radius: 2pt, fill: soft-gray, stroke: 0.8pt + ink)
  content((5.52, 3.1), text(size: 6.9pt)[注意力 DP 秩 1])

  line((1.82, 2.86), (1.82, 1.98), mark: (end: ">", size: 0.11), stroke: 0.85pt + accent)
  line((1.82, 2.86), (5.52, 1.98), mark: (end: ">", size: 0.11), stroke: 0.85pt + accent)
  line((5.52, 2.86), (1.82, 1.98), mark: (end: ">", size: 0.11), stroke: 0.85pt + accent)
  line((5.52, 2.86), (5.52, 1.98), mark: (end: ">", size: 0.11), stroke: 0.85pt + accent)
  content((3.67, 2.42), box(fill: white, inset: 1.5pt)[#text(size: 6.8pt, fill: accent)[all-to-all-v 按需分发]])

  rect((0.4, 1.48), (3.25, 1.96), radius: 2pt, fill: soft-accent, stroke: 0.85pt + accent)
  content((1.82, 1.72), text(size: 6.9pt)[专家分组 GEMM])
  rect((4.1, 1.48), (6.95, 1.96), radius: 2pt, fill: soft-accent, stroke: 0.85pt + accent)
  content((5.52, 1.72), text(size: 6.9pt)[持久线程块防空跑])

  rect((1.1, 0.54), (6.25, 1.0), radius: 2pt, fill: soft-gray, stroke: 0.8pt + ink)
  content((3.67, 0.77), text(size: 6.9pt)[全对全合并返回原注意力秩])
  line((1.82, 1.48), (2.95, 1.0), mark: (end: ">", size: 0.1), stroke: 0.8pt + ink)
  line((5.52, 1.48), (4.45, 1.0), mark: (end: ">", size: 0.1), stroke: 0.8pt + ink)

  rect((7.8, 0.2), (16.5, 4.0), radius: 4pt, fill: white, stroke: 0.8pt + rgb("#CBD5E1"))
  content((12.15, 3.66), text(size: 7.8pt, fill: ink)[热点专家在线复制与重排 (EPLB)])

  content((8.15, 3.18), anchor: "west", text(size: 7.0pt, fill: bad)[重排前：木桶瓶颈 14K 词元])
  rect((8.15, 2.62), (12.85, 3.0), fill: soft-bad, stroke: 0.85pt + bad)
  content((10.5, 2.81), text(size: 6.8pt, fill: bad)[GPU 0: E0(8K) + E1(6K) = 14K])
  rect((8.15, 2.16), (9.2, 2.54), fill: soft-gray, stroke: 0.8pt + muted)
  content((9.45, 2.35), anchor: "west", text(size: 6.8pt, fill: muted)[GPU 1: E2(1K) + E3(1K) = 2K])

  content((8.15, 1.72), anchor: "west", text(size: 7.0pt, fill: accent)[重排并复制热点专家后：双卡均衡 8K])
  rect((8.15, 1.18), (10.85, 1.55), fill: soft-accent, stroke: 0.85pt + accent)
  content((11.05, 1.36), anchor: "west", text(size: 6.7pt, fill: ink)[GPU 0: E0a(4K)+E1a(3K)+E2(1K)])
  rect((8.15, 0.74), (10.85, 1.11), fill: soft-accent, stroke: 0.85pt + accent)
  content((11.05, 0.92), anchor: "west", text(size: 6.7pt, fill: ink)[GPU 1: E0b(4K)+E1b(3K)+E3(1K)])

  content((12.15, 0.42), text(size: 6.8pt, fill: muted)[按层滚动更新副本映射，单步耗时下降 43%])
})
