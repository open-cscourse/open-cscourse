// 计数器：上一步的寄存器（黑色）的输出经过加一电路（蓝色）和清零门（蓝色）回到自己的输入。
// 用作程序计数器时，这就是 3.2.1 第 0 步的硬件。
#import "seqlib.typ": *
#import "@preview/cetz:0.5.3": canvas
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8pt, fill: ink)

#canvas(length: 0.75cm, {
  import draw: *
  let a = accent
  // 寄存器
  rect((3.8, -0.4), (6.8, 2.4), stroke: 1.1pt + ink, fill: white)
  lab((4.0, 1.0), [$D$], size: 7pt); lab((6.6, 1.0), [$Q$], size: 7pt, anchor: "east")
  lab((5.3, 1.9), [寄存器], anchor: "center")
  line((4.9, -0.4), (5.3, 0.0), (5.7, -0.4), stroke: 1.1pt + ink)
  wire(ink, (5.3, -0.4), (5.3, -1.0)); lab((5.3, -1.1), [时钟 $"clk"$], anchor: "north")
  // 加一电路
  rect((8.8, 0.3), (10.8, 1.7), stroke: 1.1pt + a, fill: white)
  lab((9.8, 1.0), [加 1], col: a, anchor: "center", size: 8.5pt)
  wire(ink, (6.8, 1.0), (8.8, 1.0)); lab((7.8, 1.1), [$q$], anchor: "south", size: 7pt)
  // 清零门把加一的结果与 reset 的反相相与。
  gate("and", (1.2, 1.0), col: a)
  wire(a, (2.3, 1.0), (3.8, 1.0))
  wire(a, (10.8, 1.0), (11.8, 1.0), (11.8, 3.6), (0.0, 3.6), (0.0, 1.3), (1.2, 1.3))
  draw.circle((1.1, 0.7), radius: 0.1, fill: white, stroke: 1.1pt + a)
  wire(a, (-0.9, 0.7), (1.0, 0.7)); lab((-1.0, 0.7), [清零 $"reset"$], col: a, anchor: "east")
  lab((5.8, 3.75), [计数器的输出 $q$ 加 1 之后送回输入], col: a, anchor: "south", size: 7pt)
})
