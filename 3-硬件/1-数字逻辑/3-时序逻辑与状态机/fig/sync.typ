// 两级触发器同步器。上图：结构；下图：第一级的输出在亚稳态里停留一段时间，第二级采样到的是已经稳定的值。
#import "seqlib.typ": *
#import "@preview/cetz:0.5.3": canvas
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8pt, fill: ink)

#canvas(length: 0.75cm, {
  import draw: *
  let a = accent
  let ff(x, name, col) = {
    rect((x, -0.9), (x + 2.2, 0.9), stroke: 1.1pt + col, fill: white)
    lab((x + 0.12, 0.0), [$D$], col: col, size: 7pt); lab((x + 2.1, 0.0), [$Q$], col: col, anchor: "east", size: 7pt)
    line((x + 0.8, -0.9), (x + 1.1, -0.6), (x + 1.4, -0.9), stroke: 1.1pt + col)
    lab((x + 1.1, 1.05), name, col: col, anchor: "south", size: 7pt)
  }
  lab((-4.1, 0.0), [来自另一个时钟域的信号], anchor: "east", size: 7pt)
  awire(ink, (-4.0, 0.0), (2.0, 0.0))
  ff(2.0, [触发器 1], ink); ff(7.0, [触发器 2], a)
  awire(ink, (4.2, 0.0), (7.0, 0.0)); lab((5.6, 0.1), [可能亚稳], anchor: "south", size: 6.5pt)
  awire(a, (9.2, 0.0), (11.0, 0.0)); lab((11.1, 0.0), [同步后的信号], col: a, size: 7pt)
  // 本地时钟
  wire(ink, (3.1, -0.9), (3.1, -1.8), (8.1, -1.8), (8.1, -0.9)); dot((5.6, -1.8), ink)
  lab((5.6, -1.95), [本地时钟 clk], anchor: "north", size: 7pt)
  // 波形
  let y1 = -5.0; let y2 = -7.0; let y3 = -9.0
  let T = 2.4
  for (y, name, col) in ((y1, [时钟 clk], ink), (y2, [触发器 1 的输出], ink), (y3, [触发器 2 的输出], a)) {
    lab((0.6, y + 0.3), name, anchor: "east", size: 7pt, col: col)
  }
  // 时钟：四个周期
  let pts = ((0.8, y1),)
  for k in range(4) { pts += ((0.8 + k * T + 0.5, y1), (0.8 + k * T + 0.5, y1 + 0.7), (0.8 + k * T + 0.5 + T / 2, y1 + 0.7), (0.8 + k * T + 0.5 + T / 2, y1)) }
  pts.push((0.8 + 4 * T + 0.5, y1))
  line(..pts, stroke: 1.1pt + ink)
  let e1 = 0.8 + 0.5 + 1 * T; let e2 = 0.8 + 0.5 + 2 * T      // 第 2、第 3 个上升沿
  for x in (0.8 + 0.5 + T, 0.8 + 0.5 + 2 * T, 0.8 + 0.5 + 3 * T) { line((x, y1 + 1.0), (x, y3 - 0.3), stroke: (paint: luma(150), thickness: 0.6pt, dash: "dashed")) }
  // 触发器 1：在第 2 个上升沿采样到正在变化的输入，输出在亚稳态里停一段时间，然后落到 1
  line((0.8, y2), (e1, y2), stroke: 1.1pt + ink)
  line((e1, y2), (e1 + 0.3, y2 + 0.5), (e1 + 0.6, y2 + 0.2), (e1 + 0.9, y2 + 0.55), (e1 + 1.25, y2 + 0.3), (e1 + 1.45, y2 + 0.7), stroke: (paint: rgb("#C92A2A"), thickness: 1.1pt, dash: "dotted"))
  line((e1 + 1.45, y2 + 0.7), (0.8 + 4 * T + 0.5, y2 + 0.7), stroke: 1.1pt + ink)
  lab((e1 + 0.7, y2 - 0.1), [亚稳态], col: rgb("#C92A2A"), anchor: "north", size: 6.5pt)
  // 触发器 2：在第 3 个上升沿采样到的是已经稳定的 1
  line((0.8, y3), (e2, y3), (e2, y3 + 0.7), (0.8 + 4 * T + 0.5, y3 + 0.7), stroke: 1.6pt + a)
  lab((e2 + 0.1, y3 - 0.1), [采样时已经稳定], col: a, anchor: "north", size: 6.5pt, )
})
