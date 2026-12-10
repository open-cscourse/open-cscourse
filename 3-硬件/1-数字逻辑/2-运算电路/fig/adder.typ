// 半加器与全加器的门级电路，网表与 code/adder.py 生成的一致。
// 用法：typst compile --root <仓库根> --input v=half adder.typ adder-half.svg，v 取 half 或 full。
// v=half：半加器，全部是新加的，所以是蓝色。
// v=full：全加器，两个半加器用黑色画出，新加的进位门和 cin 的连线是蓝色。
#import "lib.typ": *
#import "@preview/cetz:0.5.3": canvas
#let v = sys.inputs.at("v", default: "half")
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8pt, fill: ink)

#canvas(length: 0.75cm, {
  import draw: *
  // 半加器的异或部分：与上一小节的异或门相同，由 4 个与非门搭成，其中第一个门的输出同时就是进位的反相。
  // o 是输入线的左端；上输入接 x，下输入接 y；和从 (o.x + 6.8, o.y) 输出，进位的反相从 (o.x + 2.7, o.y) 引出。
  let xorcell(o, x, y, col, xcol: none, ycol: none) = {
    let (ox, oy) = o
    let cx = if xcol == none { col } else { xcol }
    let cy = if ycol == none { col } else { ycol }
    gate("nand", (ox + 1.0, oy), col: col)
    gate("nand", (ox + 3.2, oy + 1.1), col: col)
    gate("nand", (ox + 3.2, oy - 1.1), col: col)
    gate("nand", (ox + 5.5, oy), col: col)
    wire(cx, (ox, oy + 1.4), (ox + 3.2, oy + 1.4)); dot((ox + 0.5, oy + 1.4), cx)
    wire(cx, (ox + 0.5, oy + 1.4), (ox + 0.5, oy + 0.3), (ox + 1.0, oy + 0.3))
    wire(cy, (ox, oy - 1.4), (ox + 3.2, oy - 1.4)); dot((ox + 0.5, oy - 1.4), cy)
    wire(cy, (ox + 0.5, oy - 1.4), (ox + 0.5, oy - 0.3), (ox + 1.0, oy - 0.3))
    wire(col, (ox + 2.3, oy), (ox + 2.7, oy)); dot((ox + 2.7, oy), col)
    wire(col, (ox + 2.7, oy), (ox + 2.7, oy + 0.8), (ox + 3.2, oy + 0.8))
    wire(col, (ox + 2.7, oy), (ox + 2.7, oy - 0.8), (ox + 3.2, oy - 0.8))
    wire(col, (ox + 4.5, oy + 1.1), (ox + 5.0, oy + 1.1), (ox + 5.0, oy + 0.3), (ox + 5.5, oy + 0.3))
    wire(col, (ox + 4.5, oy - 1.1), (ox + 5.0, oy - 1.1), (ox + 5.0, oy - 0.3), (ox + 5.5, oy - 0.3))
  }
  if v == "half" {
    let c = accent
    lab((-0.1, 1.4), [$a$], col: c, anchor: "east"); lab((-0.1, -1.4), [$b$], col: c, anchor: "east")
    xorcell((0, 0), none, none, c)
    wire(c, (6.8, 0), (7.6, 0)); lab((7.7, 0), [和 $s$], col: c)
    // 进位：对 g0 的输出再取反。从分叉点向下，绕到异或单元的下方
    wire(c, (2.7, -0.8), (2.7, -3.0), (3.2, -3.0))
    gate("not", (3.2, -3.0), n: 1, col: c)
    wire(c, (4.5, -3.0), (5.3, -3.0)); lab((5.4, -3.0), [进位 $c$], col: c)
  } else {
    let c = accent
    // 第一个半加器的异或部分
    xorcell((0, 0), none, none, ink)
    lab((-0.1, 1.4), [$a$], col: ink, anchor: "east"); lab((-0.1, -1.4), [$b$], col: ink, anchor: "east")
    // 第二个半加器：上输入接 cin，下输入接第一个半加器的和
    xorcell((8.5, 0), none, none, ink, xcol: c, ycol: ink)
    wire(ink, (6.8, 0), (7.6, 0), (7.6, -1.4), (8.5, -1.4))
    lab((7.2, 0.05), [$s_1$], col: ink, anchor: "south", size: 7pt)
    // cin 从上方绕进来，是新加的
    lab((-0.1, 3.0), [$c_"in"$], col: c, anchor: "east")
    wire(c, (-0.1, 3.0), (7.9, 3.0), (7.9, 1.4), (8.5, 1.4))
    // 第二个半加器的 cin 也要送到它的另一个门：已包含在 xorcell 里
    wire(ink, (15.3, 0), (16.1, 0)); lab((16.2, 0), [和 $s$], col: ink)
    // 进位门：把两个半加器的“进位的反相”再做一次与非
    gate("nand", (13.0, -3.4), col: c)
    wire(c, (2.7, -0.8), (2.7, -3.7), (13.0, -3.7))
    wire(c, (11.2, -0.8), (11.2, -3.1), (13.0, -3.1))
    wire(c, (14.3, -3.4), (15.1, -3.4)); lab((15.2, -3.4), [进位 $c_"out"$], col: c)
  }
})
