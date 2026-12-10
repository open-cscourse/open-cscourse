// 带使能的 3 位寄存器。每一位的触发器（黑色）前面加一个二选一选择器（蓝色），
// 使能 en 为 0 时选择器把触发器自己的输出送回输入。
#import "seqlib.typ": *
#import "@preview/cetz:0.5.3": canvas
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8pt, fill: ink)

#canvas(length: 0.75cm, {
  import draw: *
  let a = accent
  for (y, dn, qn) in ((0, [$d_2$], [$q_2$]), (-3.4, [$d_1$], [$q_1$]), (-6.8, [$d_0$], [$q_0$])) {
    // 选择器画成梯形，0 端在上，1 端在下，选择端在底边。
    line((2.6, y + 0.9), (4.0, y + 0.5), (4.0, y - 0.5), (2.6, y - 0.9), close: true, fill: white, stroke: 1.1pt + a)
    lab((2.7, y + 0.45), [0], col: a, size: 6.5pt); lab((2.7, y - 0.45), [1], col: a, size: 6.5pt)
    wire(a, (4.0, y), (5.2, y))
    // 触发器画成方框，时钟端在底边，用三角表示。
    rect((5.2, y - 0.9), (7.2, y + 0.9), stroke: 1.1pt + ink, fill: white)
    lab((5.3, y + 0.0), [$D$], size: 7pt); lab((7.1, y + 0.4), [$Q$], size: 7pt, anchor: "east")
    line((5.9, y - 0.9), (6.2, y - 0.55), (6.5, y - 0.9), stroke: 1.1pt + ink)
    wire(ink, (7.2, y + 0.4), (8.4, y + 0.4)); lab((8.5, y + 0.4), qn)
    // 输出绕回选择器的 0 端
    dot((7.8, y + 0.4), a)
    wire(a, (7.8, y + 0.4), (7.8, y + 1.15), (1.9, y + 1.15), (1.9, y + 0.45), (2.6, y + 0.45))
    // 新数据进选择器的 1 端
    wire(a, (0.4, y - 0.45), (2.6, y - 0.45)); lab((0.3, y - 0.45), dn, col: a, anchor: "east")
    // 使能线从选择端向下再向左，汇到左边的总线；时钟线向右汇到右边的总线
    wire(a, (3.3, y - 0.7), (3.3, y - 1.5), (-1.2, y - 1.5)); dot((-1.2, y - 1.5), a)
    wire(ink, (6.2, y - 0.9), (6.2, y - 1.2), (9.6, y - 1.2)); dot((9.6, y - 1.2), ink)
  }
  wire(a, (-1.2, -1.5), (-1.2, -8.3)); lab((-1.2, -8.4), [使能 $"en"$], col: a, anchor: "north")
  wire(ink, (9.6, -1.2), (9.6, -8.0)); lab((9.6, -8.1), [时钟 $"clk"$], anchor: "north")
})
