// 两位相等比较器的门级电路：每一位用四个与非门搭成的异或门比较，再用一个或非门汇总。
// 图中的电路全部是新加的，所以是蓝色。
#import "lib.typ": *
#import "@preview/cetz:0.5.3": canvas
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8pt, fill: ink)

#canvas(length: 0.75cm, {
  import draw: *
  let c = accent
  // 异或单元，o 是它的参考点（输入线的左端）；返回输出点由调用者按 (o.x + 6.8, o.y) 计算
  let xorcell(o, x, y) = {
    let (ox, oy) = o
    lab((ox - 0.1, oy + 1.4), x, col: c, anchor: "east"); lab((ox - 0.1, oy - 1.4), y, col: c, anchor: "east")
    gate("nand", (ox + 1.0, oy), col: c)
    gate("nand", (ox + 3.2, oy + 1.1), col: c)
    gate("nand", (ox + 3.2, oy - 1.1), col: c)
    gate("nand", (ox + 5.5, oy), col: c)
    wire(c, (ox, oy + 1.4), (ox + 3.2, oy + 1.4)); dot((ox + 0.5, oy + 1.4), c)
    wire(c, (ox + 0.5, oy + 1.4), (ox + 0.5, oy + 0.3), (ox + 1.0, oy + 0.3))
    wire(c, (ox, oy - 1.4), (ox + 3.2, oy - 1.4)); dot((ox + 0.5, oy - 1.4), c)
    wire(c, (ox + 0.5, oy - 1.4), (ox + 0.5, oy - 0.3), (ox + 1.0, oy - 0.3))
    wire(c, (ox + 2.3, oy), (ox + 2.7, oy)); dot((ox + 2.7, oy), c)
    wire(c, (ox + 2.7, oy), (ox + 2.7, oy + 0.8), (ox + 3.2, oy + 0.8))
    wire(c, (ox + 2.7, oy), (ox + 2.7, oy - 0.8), (ox + 3.2, oy - 0.8))
    wire(c, (ox + 4.5, oy + 1.1), (ox + 5.0, oy + 1.1), (ox + 5.0, oy + 0.3), (ox + 5.5, oy + 0.3))
    wire(c, (ox + 4.5, oy - 1.1), (ox + 5.0, oy - 1.1), (ox + 5.0, oy - 0.3), (ox + 5.5, oy - 0.3))
  }
  xorcell((0, 2.2), [$a_1$], [$b_1$])
  xorcell((0, -2.2), [$a_0$], [$b_0$])
  let q = (9.2, 0)
  gate("nor", q, col: c)
  wire(c, (6.8, 2.2), (7.8, 2.2), (7.8, 0.3), (9.2, 0.3))
  wire(c, (6.8, -2.2), (7.8, -2.2), (7.8, -0.3), (9.2, -0.3))
  wire(c, (10.5, 0), (11.3, 0)); lab((11.4, 0), [相等], col: c)
})
