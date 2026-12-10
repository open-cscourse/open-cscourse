// 四位阵列乘法器的结构（对应 code/multiplier.py 的 array_multiplier）：每一行把一个部分积加进累加的结果。
// 加法器用黑色（前面已有）；新加的部分积（与门）和连线是蓝色。
#import "lib.typ": *
#import "@preview/cetz:0.5.3": canvas
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8pt, fill: ink)

#let arrow(col, a, b) = draw.line(a, b, stroke: 1.1pt + col, mark: (end: ">", fill: col, scale: 0.5))

#canvas(length: 0.75cm, {
  import draw: *
  let c = accent
  let yp(i) = 9.6 - 2.6 * i
  // 被乘数 a 的总线
  wire(c, (-0.9, 10.5), (-0.9, yp(3))); lab((-0.9, 10.55), [$a$（四位）], col: c, anchor: "south", size: 7.5pt)
  for i in range(4) {
    let y = yp(i)
    rect((0, y - 0.55), (3.8, y + 0.55), stroke: 1.1pt + c, fill: white)
    lab((1.9, y), [部分积 #i（$a$ 与 $b_#i$）], col: c, anchor: "center", size: 7pt)
    wire(c, (-0.9, y), (0, y)); dot((-0.9, y), c)
    arrow(c, (1.9, y + 1.15), (1.9, y + 0.55)); lab((2.05, y + 0.9), [$b_#i$], col: c, anchor: "west", size: 7pt)
  }
  // 第 0 行：最低位直接成为乘积的最低位，其余位送进第一个加法器
  wire(c, (3.8, yp(0) + 0.3), (5.2, yp(0) + 0.3)); lab((5.3, yp(0) + 0.3), [$p_0$], col: c)
  wire(c, (3.8, yp(0) - 0.3), (8.0, yp(0) - 0.3), (8.0, yp(1) + 0.75))
  arrow(c, (8.0, yp(1) + 0.75), (8.0, yp(1) + 0.65))
  for i in range(1, 4) {
    let y = yp(i)
    rect((6.0, y - 0.65), (10.0, y + 0.65), stroke: 1.1pt + ink, fill: white)
    lab((8.0, y), [四位加法器], col: ink, anchor: "center", size: 7.5pt)
    arrow(c, (3.8, y), (6.0, y))
    // 输出：和的最低位成为乘积的一位，其余三位与进位一起送给下一行
    wire(ink, (10.0, y + 0.3), (11.2, y + 0.3)); lab((11.3, y + 0.3), [$p_#i$], col: ink)
    if i < 3 {
      arrow(c, (8.0, y - 0.65), (8.0, yp(i + 1) + 0.65))
    } else {
      arrow(c, (8.0, y - 0.65), (8.0, y - 1.5)); lab((8.0, y - 1.55), [$p_4 dots p_7$], col: c, anchor: "north", size: 7.5pt)
    }
  }
  lab((8.15, yp(0) - 0.55), [累加的结果], col: c, anchor: "west", size: 6.5pt)
})
