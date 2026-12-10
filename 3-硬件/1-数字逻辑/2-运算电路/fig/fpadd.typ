// 浮点加法的三个阶段：对阶、相加、规格化。图下方用二进制的例子 1.1 乘 2 的 3 次方加 1.01 乘 2 的 2 次方，也就是 12 加 5。
// 图中全部是新加的，所以是蓝色。
#import "lib.typ": *
#import "@preview/cetz:0.5.3": canvas
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8pt, fill: ink)

#let arrow(col, a, b) = draw.line(a, b, stroke: 1.1pt + col, mark: (end: ">", fill: col, scale: 0.5))

#canvas(length: 0.75cm, {
  import draw: *
  let c = accent
  let bx(i) = 0.0 + 7.4 * i
  let titles = ([对阶], [相加], [规格化])
  let lines = (
    ([比较两个阶码，求出差], [让阶码小的数的尾数右移“差”位]),
    ([尾数相加或相减], [符号相同则相加，符号不同则相减]),
    ([数出最高位前有几个 0（或有进位）], [左移或右移，同时调整阶码，再舍入]),
  )
  let exs = (
    [$1.100 times 2^3, quad 1.01 times 2^2$],
    [$1.100 + 0.101 = 10.001$],
    [$10.001 times 2^3 = 1.0001 times 2^4$],
  )
  for i in range(3) {
    let x = bx(i)
    rect((x, 0), (x + 6.4, 3.4), stroke: 1.1pt + c, fill: white)
    lab((x + 3.2, 3.05), text(weight: "bold", titles.at(i)), col: c, anchor: "north", size: 8.5pt)
    lab((x + 3.2, 1.9), lines.at(i).at(0), col: ink, anchor: "center", size: 7pt)
    lab((x + 3.2, 1.1), lines.at(i).at(1), col: ink, anchor: "center", size: 7pt)
    lab((x + 3.2, -0.5), exs.at(i), col: c, anchor: "north", size: 7.5pt)
    if i < 2 { arrow(c, (x + 6.4, 1.7), (x + 7.4, 1.7)) }
  }
  arrow(c, (-1.2, 1.7), (0, 1.7)); lab((-1.3, 1.7), [两个浮点数], col: c, anchor: "east", size: 7pt)
  arrow(c, (bx(2) + 6.4, 1.7), (bx(2) + 7.6, 1.7)); lab((bx(2) + 7.7, 1.7), [和], col: c)
})
