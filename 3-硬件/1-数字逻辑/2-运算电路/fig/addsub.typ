// 加减法器：在加法器上加一排异或门和一根 sub 控制线。
// 加法器用黑色，新加的异或门和 sub 的连线是蓝色。以四位为例。
#import "lib.typ": *
#import "@preview/cetz:0.5.3": canvas
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8pt, fill: ink)

#canvas(length: 0.75cm, {
  import draw: *
  let c = accent
  let xc(i) = 12.0 - 3.6 * i
  rect((-0.4, -0.9), (14.4, 0.9), stroke: 1.1pt + ink, fill: white)
  lab((7.0, 0), [四位加法器（行波进位或先行进位均可）], col: ink, anchor: "center", size: 8pt)
  for i in range(4) {
    let x = xc(i)
    // b 先经过异或门：异或门的两个输入在左边（b_i）和上方（sub），输出向下接加法器
    rect((x + 0.3, 2.2), (x + 1.5, 3.0), stroke: 1.1pt + c, fill: white)
    lab((x + 0.9, 2.6), [异或], col: c, anchor: "center", size: 7pt)
    wire(c, (x + 0.9, 2.2), (x + 0.9, 0.9)); lab((x + 1.05, 1.35), [$b'_#i$], col: c, anchor: "west", size: 7pt)
    wire(c, (x + 0.9, 4.2), (x + 0.9, 3.0)); lab((x + 0.9, 4.25), [$b_#i$], col: c, anchor: "south")
    wire(ink, (x - 0.5, 4.2), (x - 0.5, 0.9)); lab((x - 0.5, 4.25), [$a_#i$], anchor: "south")
    wire(ink, (x - 0.5, -0.9), (x - 0.5, -2.1)); lab((x - 0.5, -2.15), [$s_#i$], anchor: "north")
  }
  // sub 总线：横穿所有异或门的左侧，并向下接到加法器的进位输入
  let ys = 1.7
  wire(c, (14.9, ys), (xc(3) - 1.0, ys))
  lab((15.0, ys), [sub], col: c, anchor: "west")
  for i in range(4) {
    let x = xc(i)
    wire(c, (x + 0.55, ys), (x + 0.55, 2.2 + 0.0 + 0.0)); dot((x + 0.55, ys), c)
  }
  wire(c, (14.9, ys), (14.9, 0)); dot((14.9, ys), c)
  wire(c, (14.9, 0), (14.4, 0)); lab((15.0, -0.5), [$c_0$], col: c, anchor: "west", size: 7pt)
  lab((-1.0, 0), [$c_4$], col: ink, anchor: "east")
  wire(ink, (-0.4, 0), (-0.9, 0))
})
