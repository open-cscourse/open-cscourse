// alu.v 的结构。十个运算部件同时工作，选择器按 op 选出一个结果。
// 黑色的部件在 alu.v 里用 assign 声明的线写成；蓝色的部件写在 always @* 块里。
#import "lib.typ": *
#import "@preview/cetz:0.5.3": canvas
#show: setup

#canvas(length: 0.75cm, {
  import draw: *
  let a = accent
  let ops = (
    ("a + b", "sum", false), ("a - b", "diff", false), ("a & b", none, true), ("a | b", none, true),
    ("a ^ b", none, true), ("a << sh", none, true), ("a >> sh", none, true), ("a >>> sh", none, true),
    ("a < b 有符号", "lt", false), ("a < b 无符号", "ltu", false))
  let y(i) = 3.6 - i * 0.8
  // 输入 a、b 汇成一束，竖直地送到每个部件
  wire(ink, (-0.4, 0.8), (1.2, 0.8)); lab((-0.5, 0.8), raw("input a"), anchor: "east", size: 7pt)
  wire(ink, (-0.4, 0.0), (1.2, 0.0)); lab((-0.5, 0.0), raw("input b"), anchor: "east", size: 7pt)
  dot((1.2, 0.8), ink); dot((1.2, 0.0), ink)
  // 结果选择器：梯形，宽边在左
  draw.line((7.0, 4.1), (7.9, 3.4), (7.9, -3.4), (7.0, -4.1), close: true, stroke: 1.1pt + a, fill: white)
  draw.line((1.2, y(0)), (1.2, y(9)), stroke: 2.4pt + ink)
  lab((1.2, y(0) + 0.3), [a、b], anchor: "south", size: 7pt)
  for (i, (expr, name, blue)) in ops.enumerate() {
    let c = if blue { a } else { ink }
    draw.line((1.2, y(i)), (2.6, y(i)), stroke: 2.4pt + ink)
    blk((2.6, y(i) - 0.28), (5.4, y(i) + 0.28), mono(expr, size: 6.5pt), col: c)
    wire(c, (5.4, y(i)), (7.0, y(i)))
    if name != none { lab((6.2, y(i)), raw(name), anchor: "south", size: 6.5pt) }
    lab((7.02, y(i)), str(i), col: a, size: 6pt)
  }
  wire(a, (7.45, -4.9), (7.45, -3.75)); lab((7.45, -5.0), raw("input op"), col: ink, anchor: "north", size: 7pt)
  wire(a, (7.9, 0.4), (9.2, 0.4)); lab((9.3, 0.4), raw("output y"), size: 7pt)
})
