// 本小节的 ALU 的内部结构，对应 3.2.1 数据通路里的 ALU 方框。
// 加减法器用黑色（前面已有）；新加的移位器、逻辑运算、比较、结果选择器和译码器是蓝色。
#import "lib.typ": *
#import "@preview/cetz:0.5.3": canvas
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8pt, fill: ink)

#let arrow(col, a, b) = draw.line(a, b, stroke: 1.1pt + col, mark: (end: ">", fill: col, scale: 0.5))

#canvas(length: 0.75cm, {
  import draw: *
  let c = accent
  let block(y, h, txt, col) = {
    rect((4, y - h / 2), (8.4, y + h / 2), stroke: 1.1pt + col, fill: white)
    lab((6.2, y), txt, col: col, anchor: "center", size: 7.5pt)
  }
  // 操作数 a、b 两根总线
  wire(ink, (0.5, 11.2), (0.5, 1.9)); lab((0.5, 11.25), [$a$], anchor: "south")
  wire(ink, (1.5, 11.2), (1.5, 1.9)); lab((1.5, 11.25), [$b$], anchor: "south")
  let tapa(y) = { wire(ink, (0.5, y), (4, y)); dot((0.5, y), ink) }
  let tapb(y) = { wire(ink, (1.5, y), (4, y)); dot((1.5, y), ink) }
  // 四个运算部件
  block(7.6, 1.6, [加减法器], ink); tapa(7.9); tapb(7.3)
  block(5.2, 1.6, [桶形移位器], c); tapa(5.5); tapb(4.9)
  block(2.8, 1.6, [与、或、异或], c); tapa(3.3); tapb(2.3)
  block(10.0, 1.6, [大小比较], c)
  // 标志位从加减法器向上送到比较电路
  arrow(ink, (6.2, 8.4), (6.2, 9.2)); lab((6.35, 8.8), [$N, V, C$], col: ink, anchor: "west", size: 7pt)
  // 各部件的结果送到右边的选择器
  rect((13, 1.4), (15, 11.0), stroke: 1.1pt + c, fill: white)
  lab((14, 6.2), [结果选择器], col: c, anchor: "center", size: 7.5pt)
  let out(y, txt) = { wire(c, (8.4, y), (13, y)); lab((12.9, y + 0.1), txt, col: c, anchor: "south-east", size: 6.5pt) }
  out(10.3, [slt, sltu])
  wire(ink, (8.4, 7.9), (13, 7.9)); lab((12.9, 8.0), [add, sub], col: ink, anchor: "south-east", size: 6.5pt)
  out(5.5, [sll, srl, sra])
  out(3.3, [and]); out(2.8, [or]); out(2.3, [xor])
  wire(c, (15, 6.2), (16.0, 6.2)); lab((16.1, 6.2), [结果], col: c)
  // 译码器：把 4 位的运算码 op 译成各部件的控制信号和选择器的选择线
  rect((10.4, -2.8), (14.6, -1.2), stroke: 1.1pt + c, fill: white)
  lab((12.5, -2.0), [译码器], col: c, anchor: "center", size: 7.5pt)
  arrow(c, (12.5, -3.6), (12.5, -2.8)); lab((12.5, -3.65), [运算码 op], col: c, anchor: "north", size: 7.5pt)
  arrow(c, (14.0, -1.2), (14.0, 1.4)); lab((14.15, -0.3), [选择线], col: c, anchor: "west", size: 7pt)
  // 控制信号：竖直的控制线在各部件右侧，用短线接进各部件
  wire(c, (10.4, -1.7), (9.4, -1.7), (9.4, 9.6))
  lab((9.3, -1.0), [控制信号], col: c, anchor: "east", size: 6.5pt)
  for (y, txt) in ((7.1, [sub]), (4.7, [left, arith]), (9.6, [signed])) {
    arrow(c, (9.4, y), (8.4, y)); dot((9.4, y), c)
    lab((9.55, y), txt, col: c, anchor: "west", size: 6.5pt)
  }
  // 比较电路的输出要穿过控制线再到选择器：已在 out(10.3) 画出
})
