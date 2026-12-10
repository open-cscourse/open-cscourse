// latch_bad.v 综合出的电路。op 为 3 时没有任何赋值，y 必须保持原值，
// 于是综合工具在组合逻辑后面加了一组锁存器（蓝色）：op 不等于 3 时锁存器透明，y 跟随组合逻辑的结果；
// op 等于 3 时锁存器关闭，y 保持关闭前的值。Yosys 的统计里它们是 8 个 $_DLATCH_N_ 单元。
#import "lib.typ": *
#import "@preview/cetz:0.5.3": canvas
#show: setup

#canvas(length: 0.75cm, {
  import draw: *
  let a = accent
  for (nm, y) in (("a", 1.2), ("b", 0.4)) {
    wire(ink, (-0.6, y), (0.6, y)); lab((-0.7, y), raw(nm), anchor: "east", size: 7pt)
  }
  wire(ink, (-0.6, -0.6), (0.6, -0.6)); lab((-0.7, -0.6), raw("op"), anchor: "east", size: 7pt)
  blk((0.6, -1.0), (4.4, 1.6), [组合逻辑\ #text(size: 6.5pt)[按 op 选出\ #raw("a + b")、#raw("a - b")、#raw("a & b")]])
  dot((0.0, -0.6), ink)
  wire(a, (0.0, -0.6), (0.0, -2.2), (5.0, -2.2))
  blk((5.0, -2.7), (6.6, -1.7), mono([op != 3], size: 6.5pt), col: a)
  wire(ink, (4.4, 0.3), (7.4, 0.3))
  // 锁存器
  blk((7.4, -0.9), (9.8, 1.3), [D 锁存器\ #text(size: 6.5pt)[共 8 位]], col: a, fill: grey)
  lab((7.45, 0.3), [D], anchor: "west", size: 6pt, col: a)
  wire(a, (6.6, -2.2), (8.6, -2.2), (8.6, -0.9))
  lab((8.6, -0.85), [E], anchor: "south", size: 6pt, col: a)
  wire(a, (9.8, 0.3), (11.0, 0.3)); lab((11.1, 0.3), raw("y"), size: 7pt)
})
