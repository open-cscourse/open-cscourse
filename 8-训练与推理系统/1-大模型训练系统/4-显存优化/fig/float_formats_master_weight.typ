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

  let x0 = 1.9
  let bw = 0.24
  let formats = (
    ("FP32", 1, 8, 23, 3.98, [动态范围广，精度高 (主权重与累加)]),
    ("FP16", 1, 5, 10, 3.51, [5 位指数易下溢，需动态损失缩放]),
    ("BF16", 1, 8, 7, 3.04, [8 位指数免缩放，7 位尾数易舍入吞没]),
    ("E4M3", 1, 4, 3, 2.57, [前向激活与权重 (最大值 448)]),
    ("E5M2", 1, 5, 2, 2.10, [反向梯度保范围 (最大值 57344)]),
  )

  for (name, s, e, m, yy, note) in formats {
    content((1.7, yy + 0.16), anchor: "east", text(size: 7.4pt)[#name])
    let xs = x0 + s * bw
    let xe = xs + e * bw
    let xm = xe + m * bw
    rect((x0, yy), (xs, yy + 0.33), fill: soft-ink, stroke: 0.6pt + ink)
    rect((xs, yy), (xe, yy + 0.33), fill: soft-accent, stroke: 0.6pt + accent)
    rect((xe, yy), (xm, yy + 0.33), fill: white, stroke: 0.6pt + ink)
    content(((xs + xe) / 2, yy + 0.16), text(size: 6.5pt, fill: accent)[#e])
    content(((xe + xm) / 2, yy + 0.16), text(size: 6.5pt)[#m])
    content((xm + 0.25, yy + 0.16), anchor: "west", text(size: 6.9pt, fill: muted)[#note])
  }
  content((10.5, 4.48), anchor: "west", text(size: 6.8pt, fill: accent)[青色框为指数位，白色框为尾数位])

  rect((0.2, 1.32), (16.1, 1.88), radius: 3pt, fill: soft-bad, stroke: 0.7pt + bad)
  content((8.15, 1.60), text(size: 7.1pt, fill: bad)[纯 BF16 直接更新：权重 1.0 减步长 0.0005，小于最小分辨间隔 0.0078125，结果仍舍入为 1.0])

  let nodes = (
    (0.2, 0.35, 3.8, 1.15, soft-accent, accent, [FP32 主权重 (4B)\ 精确累积微小步长]),
    (4.4, 0.35, 7.8, 1.15, soft-ink, ink, [下转型 BF16 (2B)\ 前反向张量核心运算]),
    (8.4, 0.35, 11.8, 1.15, soft-ink, ink, [BF16 梯度 (2B)\ 通信归约减半]),
    (12.4, 0.35, 16.1, 1.15, soft-accent, accent, [FP32 矩状态 (8B)\ 算出步长回写主权重]),
  )
  for (x1, y1, x2, y2, bg, st, lbl) in nodes {
    rect((x1, y1), (x2, y2), radius: 3pt, fill: bg, stroke: 0.8pt + st)
    content(((x1 + x2) / 2, (y1 + y2) / 2), align(center, text(size: 7.0pt)[#lbl]))
  }
  line((3.8, 0.75), (4.4, 0.75), mark: (end: ">", size: 0.13), stroke: 0.8pt + ink)
  line((7.8, 0.75), (8.4, 0.75), mark: (end: ">", size: 0.13), stroke: 0.8pt + ink)
  line((11.8, 0.75), (12.4, 0.75), mark: (end: ">", size: 0.13), stroke: 0.8pt + ink)
  line((14.25, 0.35), (14.25, 0.08), (2.0, 0.08), (2.0, 0.35), mark: (end: ">", size: 0.13), stroke: 0.8pt + accent)
})
