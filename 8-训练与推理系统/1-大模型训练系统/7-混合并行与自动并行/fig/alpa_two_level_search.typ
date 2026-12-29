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

  // 上层：算子间动态规划 (Inter-op DP)
  rect((0.0, 2.75), (17.0, 4.90), radius: 5pt, fill: panel, stroke: (paint: ink, thickness: 1.0pt))
  content((8.5, 4.52), text(size: 8.0pt, fill: ink)[外层：算子间并行（动态规划） -> 适配跨节点低带宽链路])

  rect((0.5, 3.00), (5.3, 4.14), radius: 4pt, fill: white, stroke: (paint: ink, thickness: 0.9pt))
  content((2.9, 3.57), align(center)[阶段 1 算子段 \ #text(size: 7.2pt, fill: muted)[映射子网格 M1]])

  line((5.3, 3.57), (6.1, 3.57), stroke: (paint: ink, thickness: 1.2pt), mark: (end: ">", fill: ink))

  rect((6.1, 3.00), (10.9, 4.14), radius: 4pt, fill: accent_bg, stroke: (paint: accent, thickness: 1.1pt))
  content((8.5, 3.57), align(center)[阶段 2 算子段 \ #text(size: 7.2pt, fill: accent)[映射子网格 M2]])

  line((10.9, 3.57), (11.7, 3.57), stroke: (paint: ink, thickness: 1.2pt), mark: (end: ">", fill: ink))

  rect((11.7, 3.00), (16.5, 4.14), radius: 4pt, fill: white, stroke: (paint: ink, thickness: 0.9pt))
  content((14.1, 3.57), align(center)[阶段 3 算子段 \ #text(size: 7.2pt, fill: muted)[映射子网格 M3]])

  // 层间放大指示箭头
  line((8.5, 2.75), (8.5, 2.22), stroke: (paint: accent, thickness: 1.4pt), mark: (end: ">", fill: accent))
  content((11.6, 2.48), text(size: 7.2pt, fill: accent)[查询单阶段最小耗时 t#sub[min] (阶段, 子网格)])

  // 下层：算子内整数线性规划 (Intra-op ILP)
  rect((0.0, 0.10), (17.0, 2.22), radius: 5pt, fill: accent_bg, stroke: (paint: accent, thickness: 1.1pt))
  content((8.5, 1.84), text(size: 8.0pt, fill: accent)[内层：算子内并行（0-1 整数线性规划） -> 适配机内高带宽网格])

  rect((0.5, 0.34), (5.0, 1.48), radius: 4pt, fill: white, stroke: (paint: accent, thickness: 0.9pt))
  content((2.75, 0.91), align(center)[算子 u 切分向量 s#sub[u] \ #text(size: 7.2pt, fill: muted)[节点计算与归约代价]])

  line((5.0, 0.91), (6.1, 0.91), stroke: (paint: bad, thickness: 1.2pt), mark: (end: ">", fill: bad))

  rect((6.1, 0.34), (10.9, 1.48), radius: 4pt, fill: bad_bg, stroke: (paint: bad, thickness: 0.9pt))
  content((8.5, 0.91), align(center)[边重排布代价 R#sub[uv] \ #text(size: 7.2pt, fill: bad)[布局不一致时集合转换]])

  line((10.9, 0.91), (12.0, 0.91), stroke: (paint: bad, thickness: 1.2pt), mark: (end: ">", fill: bad))

  rect((12.0, 0.34), (16.5, 1.48), radius: 4pt, fill: white, stroke: (paint: accent, thickness: 0.9pt))
  content((14.25, 0.91), align(center)[算子 v 切分向量 s#sub[v] \ #text(size: 7.2pt, fill: muted)[联合最小化总端到端代价]])
})
