// 用与非门搭出非门、与门和或门。图中的门全部是这一步新加的，所以都是蓝色。
#import "lib.typ": *
#import "@preview/cetz:0.5.3": canvas
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8pt, fill: ink)

#canvas(length: 0.75cm, {
  import draw: *
  let c = accent
  let at(o, dx, dy) = (o.at(0) + dx, o.at(1) + dy)
  // 输入端接在一起的与非门就是非门。p 是门的位置，输入从 from 接来
  let tied(p, from) = {
    gate("nand", p, col: c)
    wire(c, at(p, -0.5, 0.3), at(p, 0, 0.3))
    wire(c, at(p, -0.5, -0.3), at(p, 0, -0.3))
    wire(c, at(p, -0.5, 0.3), at(p, -0.5, -0.3))
    wire(c, from, at(p, -0.5, 0)); dot(at(p, -0.5, 0), c)
  }
  // 非：y = nand(a, a)
  let o = (0, 0)
  lab(at(o, 0, 1.0), [非门], anchor: "west", col: ink)
  lab(at(o, -0.2, 0), [$a$], col: c, anchor: "east")
  tied(at(o, 1.0, 0), at(o, -0.1, 0))
  wire(c, at(o, 2.3, 0), at(o, 3.1, 0)); lab(at(o, 3.2, 0), [$y$], col: c)
  // 与：y = nand(nand(a, b), nand(a, b))
  let o = (6.2, 0)
  lab(at(o, 0, 1.0), [与门], anchor: "west", col: ink)
  lab(at(o, -0.2, 0.3), [$a$], col: c, anchor: "east"); lab(at(o, -0.2, -0.3), [$b$], col: c, anchor: "east")
  gate("nand", at(o, 1.0, 0), col: c)
  wire(c, at(o, -0.1, 0.3), at(o, 1.0, 0.3)); wire(c, at(o, -0.1, -0.3), at(o, 1.0, -0.3))
  tied(at(o, 3.9, 0), at(o, 2.3, 0))
  wire(c, at(o, 5.2, 0), at(o, 6.0, 0)); lab(at(o, 6.1, 0), [$y$], col: c)
  // 或：y = nand(nand(a, a), nand(b, b))
  let o = (0, -3.6)
  lab(at(o, 0, 1.0), [或门], anchor: "west", col: ink)
  lab(at(o, -0.2, 0.0), [$a$], col: c, anchor: "east"); lab(at(o, -0.2, -1.8), [$b$], col: c, anchor: "east")
  tied(at(o, 1.0, 0), at(o, -0.1, 0)); tied(at(o, 1.0, -1.8), at(o, -0.1, -1.8))
  gate("nand", at(o, 3.9, -0.9), col: c)
  wire(c, at(o, 2.3, 0), at(o, 3.1, 0), at(o, 3.1, -0.6), at(o, 3.9, -0.6))
  wire(c, at(o, 2.3, -1.8), at(o, 3.1, -1.8), at(o, 3.1, -1.2), at(o, 3.9, -1.2))
  wire(c, at(o, 5.2, -0.9), at(o, 6.0, -0.9)); lab(at(o, 6.1, -0.9), [$y$], col: c)
})
