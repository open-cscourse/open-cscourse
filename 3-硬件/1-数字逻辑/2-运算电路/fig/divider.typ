// 恢复余数除法器的一步：把余数左移并带入被除数的下一位，试着减去除数；
// 减得动（结果不为负）就采用相减的结果并商 1，减不动就保留原来的余数并商 0。
// 一个 n 位的除法器把这样的一步重复 n 次（串联 n 级，或在一个寄存器上迭代 n 个周期）。图中全部是新加的，所以是蓝色。
#import "lib.typ": *
#import "@preview/cetz:0.5.3": canvas
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8pt, fill: ink)

#let arrow(col, a, b) = draw.line(a, b, stroke: 1.1pt + col, mark: (end: ">", fill: col, scale: 0.5))

#canvas(length: 0.75cm, {
  import draw: *
  let c = accent
  lab((-0.2, 0), [余数 $r$], col: c, anchor: "east")
  wire(c, (-0.1, 0), (0.6, 0))
  rect((0.6, -0.9), (4.6, 0.9), stroke: 1.1pt + c, fill: white)
  lab((2.6, 0), align(center)[左移一位，带入 \ 被除数的下一位], col: c, anchor: "center", size: 7pt)
  // 试减
  wire(c, (4.6, 0), (12.0, 0)); dot((5.4, 0), c)
  wire(c, (5.4, 0), (5.4, 3.0), (6.4, 3.0))
  rect((6.4, 2.2), (10.2, 3.8), stroke: 1.1pt + c, fill: white)
  lab((8.3, 3.0), [减法器 $r - d$], col: c, anchor: "center", size: 7.5pt)
  arrow(c, (8.3, 5.2), (8.3, 3.8)); lab((8.3, 5.25), [除数 $d$], col: c, anchor: "south")
  // 选择器：输入 0 是原余数，输入 1 是相减的结果；符号位为 1 表示减出了负数，要保留原余数
  rect((12.0, -0.9), (13.4, 3.8), stroke: 1.1pt + c, fill: white)
  lab((12.7, 1.45), [选择], col: c, anchor: "center", size: 7pt)
  wire(c, (10.2, 3.0), (12.0, 3.0))
  lab((11.95, 0.1), [保留], col: c, anchor: "south-east", size: 6.5pt)
  lab((11.95, 3.1), [采用], col: c, anchor: "south-east", size: 6.5pt)
  // 符号位控制选择器，并取反后成为商的一位
  wire(c, (9.0, 2.2), (9.0, -1.8), (12.7, -1.8)); arrow(c, (12.7, -1.8), (12.7, -0.9))
  lab((9.1, 1.5), [符号位], col: c, anchor: "west", size: 7pt)
  dot((11.0, -1.8), c); arrow(c, (11.0, -1.8), (11.0, -3.0))
  lab((11.0, -3.05), [商的一位 $q$（符号位取反）], col: c, anchor: "north", size: 7pt)
  wire(c, (13.4, 1.45), (14.4, 1.45)); lab((14.5, 1.45), [新的余数], col: c)
})
