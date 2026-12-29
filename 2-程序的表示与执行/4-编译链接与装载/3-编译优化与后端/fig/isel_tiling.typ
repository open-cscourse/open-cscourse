#import "@preview/cetz:0.5.3"

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let soft = rgb("#E6F4F6")
#let soft2 = rgb("#EDF2FF")
#let muted = rgb("#627484")

#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  // Tile B shaded region: MADD covering root add + right mul (leaves a, b outside)
  rect((5.8, 3.9), (11.5, 6.8), radius: 6pt, stroke: (paint: accent, thickness: 1.0pt, dash: "dashed"), fill: soft2)
  content((8.9, 6.38), text(size: 7.8pt, weight: "bold", fill: accent)[模式二 `madd`（3 周期）])

  // Tile A shaded region: LDR_SCALED covering load + add + shl + const 2 (leaves base, idx outside)
  rect((2.3, -0.35), (6.7, 4.85), radius: 6pt, stroke: (paint: accent, thickness: 1.0pt, dash: "dashed"), fill: soft)
  content((4.5, -0.02), text(size: 7.5pt, weight: "bold", fill: accent)[模式一 `ldr_scaled`（4 周期）])

  // Tree edges
  line((6.9, 5.6), (4.5, 4.1), stroke: 0.9pt + ink)
  line((6.9, 5.6), (9.3, 4.6), stroke: 0.9pt + ink)
  line((4.5, 4.1), (3.4, 2.9), stroke: 0.9pt + ink)
  line((3.4, 2.9), (1.1, 1.7), stroke: 0.9pt + ink)
  line((3.4, 2.9), (4.8, 1.8), stroke: 0.9pt + ink)
  line((4.8, 1.8), (1.4, 0.5), stroke: 0.9pt + ink)
  line((4.8, 1.8), (5.7, 0.6), stroke: 0.9pt + ink)
  line((9.3, 4.6), (8.2, 2.8), stroke: 0.9pt + ink)
  line((9.3, 4.6), (10.6, 2.8), stroke: 0.9pt + ink)

  let node(pos, label, col: white, st: ink) = {
    circle(pos, radius: 0.50, fill: col, stroke: 0.9pt + st)
    content(pos, text(size: 8pt, weight: "bold")[#label])
  }

  node((6.9, 5.6), `add`, st: accent)
  node((4.5, 4.1), `load`, st: accent)
  node((3.4, 2.9), `add`, st: accent)
  node((1.1, 1.7), `base`)
  node((4.8, 1.8), `shl`, st: accent)
  node((1.4, 0.5), `idx`)
  node((5.7, 0.6), `2`, st: accent)

  node((9.3, 4.6), `mul`, st: accent)
  node((8.2, 2.8), `a`)
  node((10.6, 2.8), `b`)

  // Right summary card
  rect((12.0, 1.2), (16.4, 5.7), radius: 4pt, stroke: 0.8pt + ink, fill: white)
  content((14.2, 5.15), text(weight: "bold")[动态规划树覆盖对比])
  content((14.2, 4.25), text(size: 7.8pt, fill: bad)[逐节点直译需 5 条指令])
  content((14.2, 3.65), text(size: 7.6pt, fill: bad)[`shl+add+load+mul+add`])
  content((14.2, 3.05), text(size: 7.8pt, fill: bad)[总代价 10 周期])
  line((12.4, 2.55), (16.0, 2.55), stroke: 0.5pt + muted)
  content((14.2, 2.05), text(size: 7.8pt, fill: accent)[最优模式覆盖仅 2 条指令])
  content((14.2, 1.55), text(size: 8pt, weight: "bold", fill: accent)[总代价降至 7 周期])
})
