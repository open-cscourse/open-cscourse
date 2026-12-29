#import "@preview/cetz:0.5.3"

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let soft = rgb("#E6F4F6")
#let softbad = rgb("#FCEAEA")
#let muted = rgb("#627484")

#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  // Left CFG: Before optimization
  content((3.4, 6.8), text(weight: "bold", fill: bad)[优化前：循环内重复计算（4001 周期）])

  rect((1.0, 5.3), (5.8, 6.2), radius: 3pt, stroke: 0.8pt + ink, fill: white)
  content((3.4, 5.75))[前置块 `step_k = 3 + 5`]

  rect((0.2, 1.3), (6.6, 4.5), radius: 4pt, stroke: 1.0pt + bad, fill: softbad)
  content((3.4, 4.05), text(weight: "bold")[循环体（迭代 100 次）])
  content((3.4, 3.40), text(size: 8pt)[`col = phi(1, col_next)`])
  content((3.4, 2.80), text(size: 7.8pt, fill: bad)[`row * n` 重复算 3 次，`scale * step_k`])
  content((3.4, 2.20), text(size: 7.8pt, fill: bad)[无用计算 `dbg = scale * 16`])
  content((3.4, 1.65), text(size: 7.8pt)[3 次 `load`、求和乘权、`store`])

  rect((1.6, 0.0), (5.2, 0.7), radius: 3pt, stroke: 0.8pt + ink, fill: white)
  content((3.4, 0.35))[出口块]

  line((3.4, 5.3), (3.4, 4.5), stroke: 0.8pt + ink, mark: (end: ">"))
  line((3.4, 1.3), (3.4, 0.7), stroke: 0.8pt + ink, mark: (end: ">"))
  line((6.6, 2.2), (7.0, 2.2), (7.0, 3.8), (6.6, 3.8), stroke: 0.8pt + bad, mark: (end: ">"))

  // Arrow in middle
  line((7.4, 3.4), (8.7, 3.4), stroke: 1.3pt + accent, mark: (end: ">"))
  content((8.05, 4.0), text(size: 7.8pt, fill: accent)[CSE + 移位])
  content((8.05, 2.8), text(size: 7.8pt, fill: accent)[LICM + DCE])

  // Right CFG: After optimization
  content((12.5, 6.8), text(weight: "bold", fill: accent)[优化后：不变量外提与消死（2306 周期）])

  rect((9.2, 4.3), (15.8, 6.2), radius: 4pt, stroke: 1.0pt + accent, fill: soft)
  content((12.5, 5.80), text(weight: "bold", fill: accent)[前置块（仅执行 1 次，6 周期）])
  content((12.5, 5.20), text(size: 7.8pt)[`base0 = row * n`；`up_row` 与 `dn_row`])
  content((12.5, 4.65), text(size: 7.8pt)[`weight = scale << 3`（已删 `dbg`）])

  rect((9.2, 1.3), (15.8, 3.6), radius: 4pt, stroke: 0.9pt + ink, fill: white)
  content((12.5, 3.15), text(weight: "bold")[精简循环体（每次降至 23 周期）])
  content((12.5, 2.50), text(size: 7.8pt)[`col = phi(1, col_next)`；列偏移相加])
  content((12.5, 1.80), text(size: 7.8pt)[3 次 `load`、求和乘 `weight`、`store`])

  rect((10.7, 0.0), (14.3, 0.7), radius: 3pt, stroke: 0.8pt + ink, fill: white)
  content((12.5, 0.35))[出口块]

  line((12.5, 4.3), (12.5, 3.6), stroke: 0.8pt + ink, mark: (end: ">"))
  line((12.5, 1.3), (12.5, 0.7), stroke: 0.8pt + ink, mark: (end: ">"))
  line((15.8, 2.0), (16.2, 2.0), (16.2, 3.1), (15.8, 3.1), stroke: 0.8pt + accent, mark: (end: ">"))
})
