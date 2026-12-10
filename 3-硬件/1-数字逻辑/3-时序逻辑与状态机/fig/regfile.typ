// 两个读口、一个写口的寄存器堆。寄存器（黑色，上一步的成果）排成一列；
// 新加的写译码器、读选择器和恒为 0 的 x0 是蓝色。
#import "seqlib.typ": *
#import "@preview/cetz:0.5.3": canvas
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8pt, fill: ink)

#canvas(length: 0.75cm, {
  import draw: *
  let a = accent
  let ys = (0, -1.6, -3.2, -6.0, -7.6)
  let names = ("x0", "x1", "x2", "x30", "x31")
  // 写译码器：一个竖直的方框，每个寄存器有一根使能线（x0 没有）
  rect((0.6, -8.4), (3.0, -1.0), stroke: 1.1pt + a, fill: white)
  lab((1.8, -4.7), [写译码器], col: a, anchor: "center", size: 7.5pt)
  wire(a, (-0.7, -3.4), (0.6, -3.4)); lab((-0.8, -3.4), [写使能 $"we"$], col: a, anchor: "east", size: 7pt)
  wire(a, (-0.7, -5.6), (0.6, -5.6)); lab((-0.8, -5.6), [写地址 $"rd"$], col: a, anchor: "east", size: 7pt)
  // 写数据总线：竖直的黑线，向每个寄存器的数据端分出一根
  wire(ink, (4.4, 1.6), (4.4, -7.4)); lab((4.4, 1.7), [写数据], anchor: "south", size: 7pt)
  for (i, y) in ys.enumerate() {
    let col = if i == 0 { a } else { ink }
    rect((6.0, y - 0.55), (8.4, y + 0.55), stroke: (paint: col, thickness: 1.1pt, dash: if i == 0 { "dashed" } else { none }), fill: white)
    lab((7.2, y), if i == 0 [x0 恒为 0] else [#names.at(i)], col: col, anchor: "center", size: 7.5pt)
    wire(col, (8.4, y), (10.6, y))
    if i > 0 {
      wire(a, (3.0, y - 0.25), (6.0, y - 0.25))
      wire(ink, (4.4, y + 0.25), (6.0, y + 0.25)); dot((4.4, y + 0.25), ink)
    }
  }
  lab((7.2, -4.6), [$dots.v$], anchor: "center")
  lab((3.7, -1.55), [使能], col: a, anchor: "south", size: 6.5pt)
  // 读选择器
  rect((10.6, -8.4), (13.0, 0.9), stroke: 1.1pt + a, fill: white)
  lab((11.8, -3.8), [读选择器], col: a, anchor: "center", size: 7.5pt)
  lab((11.8, -4.6), [每个读口一个], col: a, anchor: "center", size: 7pt)
  wire(a, (13.0, -2.0), (14.2, -2.0)); lab((14.3, -2.0), [读出 $A$], col: a)
  wire(a, (13.0, -6.6), (14.2, -6.6)); lab((14.3, -6.6), [读出 $B$], col: a)
  wire(a, (11.8, 2.2), (11.8, 0.9)); lab((11.8, 2.3), [读地址 rs1、rs2], col: a, anchor: "south", size: 7pt)
})
