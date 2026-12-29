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

  content((1.0, 5.95), anchor: "west", text(fill: bad, size: 8.0pt)[连续静态预留（按最大长度 2048 预分）：六至八成键值显存沦为碎片])

  rect((1.0, 4.95), (3.3, 5.52), fill: soft, stroke: 0.8pt + accent)
  content((2.15, 5.23), text(size: 7.2pt)[有效键值])

  rect((3.3, 4.95), (5.0, 5.52), fill: rgb("#FEF3C7"), stroke: 0.8pt + ink)
  content((4.15, 5.23), text(size: 7.2pt)[未来预留])

  rect((5.0, 4.95), (10.3, 5.52), fill: softbad, stroke: 0.8pt + bad)
  content((7.65, 5.23), text(size: 7.2pt, fill: bad)[内部碎片 (永不使用的过度预留槽)])

  rect((10.3, 4.95), (11.9, 5.52), fill: slate, stroke: (paint: bad, thickness: 0.8pt, dash: "dashed"))
  content((11.1, 5.23), text(size: 7.0pt, fill: bad)[外部碎片])

  rect((11.9, 4.95), (15.6, 5.52), fill: soft, stroke: 0.8pt + accent)
  content((13.75, 5.23), text(size: 7.2pt)[下一请求连续区])

  line((1.0, 4.55), (15.6, 4.55), stroke: 0.5pt + slate)

  content((1.0, 4.15), anchor: "west", text(fill: accent, size: 8.0pt)[分页注意力（每块 16 词元 = 2 MiB）：逻辑块经块表按需映射非连续物理块])

  content((2.5, 3.62), text(size: 7.4pt)[请求 A 逻辑块])
  rect((1.0, 2.88), (4.0, 3.36), fill: soft, stroke: 0.8pt + accent)
  content((2.5, 3.12), text(size: 7.1pt)[逻辑块 0 (16/16)])
  rect((1.0, 2.22), (4.0, 2.70), fill: soft, stroke: 0.8pt + accent)
  content((2.5, 2.46), text(size: 7.1pt)[逻辑块 1 (16/16)])
  rect((1.0, 1.56), (3.25, 2.04), fill: soft, stroke: 0.8pt + accent)
  rect((3.25, 1.56), (4.0, 2.04), fill: softbad, stroke: 0.8pt + bad)
  content((2.12, 1.80), text(size: 7.0pt)[逻辑块 2 (11/16)])

  rect((4.8, 1.50), (8.4, 3.65), radius: 3pt, fill: rgb("#F8FAFC"), stroke: 0.8pt + ink)
  content((6.6, 3.38), text(size: 7.5pt, fill: accent)[请求 A 块表])
  content((6.6, 2.85), text(size: 7.1pt)[0 → 物理块 4 (16/16)])
  content((6.6, 2.35), text(size: 7.1pt)[1 → 物理块 0 (16/16)])
  content((6.6, 1.85), text(size: 7.1pt)[2 → 物理块 6 (11/16)])

  line((4.0, 3.12), (4.8, 2.85), mark: (end: ">"), stroke: 0.7pt + accent)
  line((4.0, 2.46), (4.8, 2.35), mark: (end: ">"), stroke: 0.7pt + accent)
  line((4.0, 1.80), (4.8, 1.85), mark: (end: ">"), stroke: 0.7pt + accent)

  content((12.6, 3.62), text(size: 7.4pt)[HBM 物理键值块池 (零外部碎片)])
  for (idx, row, col, st, lbl) in (
    (0, 0, 0, "reqA",  "块 0 (A-逻辑 1)"),
    (1, 0, 1, "other", "块 1 (请求 B)"),
    (2, 1, 0, "free",  "块 2 (空闲)"),
    (3, 1, 1, "other", "块 3 (请求 B)"),
    (4, 2, 0, "reqA",  "块 4 (A-逻辑 0)"),
    (5, 2, 1, "free",  "块 5 (空闲)"),
    (6, 3, 0, "tail",  "块 6 (A-尾块)"),
    (7, 3, 1, "other", "块 7 (请求 C)"),
  ) {
    let px = 9.6 + col * 3.1
    let py = 2.95 - row * 0.56
    let bg = if st == "reqA" { soft } else if st == "tail" { rgb("#D0EBFF") } else if st == "other" { slate } else { white }
    let bd = if st == "reqA" or st == "tail" { 0.9pt + accent } else { 0.6pt + muted }
    rect((px, py), (px + 2.9, py + 0.44), fill: bg, stroke: bd)
    content((px + 1.45, py + 0.22), text(size: 6.9pt)[#lbl])
  }

  line((8.4, 2.85), (9.6, 2.05), mark: (end: ">"), stroke: 0.7pt + accent)
  line((8.4, 2.35), (9.6, 3.17), mark: (end: ">"), stroke: 0.7pt + accent)
  line((8.4, 1.85), (9.6, 1.49), mark: (end: ">"), stroke: 0.7pt + accent)
})
