// 二选一选择器的网表与 Verilog 模块的对应：门是网表里已有的，蓝色的是模块的边界、端口和线名。
#import "lib.typ": *
#import "@preview/cetz:0.5.3": canvas
#show: setup

#canvas(length: 0.75cm, {
  import draw: *
  let a = accent
  // 模块的边界
  rect((0.4, -3.6), (10.0, 3.9), radius: 0.15, stroke: (paint: a, thickness: 1.2pt, dash: "dashed"))
  lab((0.6, 3.9), [`module mux2_gates`], col: a, anchor: "north-west", size: 7pt)
  // 端口
  for (nm, y) in (("a", 2.6), ("s", 0), ("b", -2.6)) {
    wire(a, (-1.3, y), (0.4, y)); lab((-1.4, y), raw("input " + nm), col: a, anchor: "east", size: 7pt)
  }
  wire(a, (9.6, 0), (11.3, 0)); lab((11.4, 0), [`output y`], col: a, size: 7pt)
  // 四个门，位置按 3.1.1 的二选一选择器
  let g0 = (1.6, 0); let g1 = (5.0, 1.4); let g2 = (5.0, -1.4); let g3 = (8.0, 0)
  gate("not", g0, n: 1); gate("and", g1); gate("and", g2); gate("or", g3)
  // 连线
  wire(ink, (0.4, 0), (g0.at(0), 0))
  dot((0.9, 0), ink); wire(ink, (0.9, 0), (0.9, -1.1), (5.0, -1.1))
  wire(ink, (0.4, 2.6), (4.2, 2.6), (4.2, 1.7), (5.0, 1.7))
  wire(ink, (0.4, -2.6), (4.2, -2.6), (4.2, -1.7), (5.0, -1.7))
  wire(ink, (2.9, 0), (3.7, 0), (3.7, 1.1), (5.0, 1.1))
  wire(ink, (6.1, 1.4), (7.2, 1.4), (7.2, 0.3), (8.0, 0.3))
  wire(ink, (6.1, -1.4), (7.2, -1.4), (7.2, -0.3), (8.0, -0.3))
  wire(ink, (9.1, 0), (9.6, 0))
  // 线名和门的实例名（蓝色，它们在 Verilog 里是 wire 声明和实例名）
  lab((3.7, 0.55), [`ns`], col: a, anchor: "east", size: 6.5pt)
  lab((6.65, 1.4), [`t0`], col: a, anchor: "south", size: 6.5pt)
  lab((6.65, -1.4), [`t1`], col: a, anchor: "north", size: 6.5pt)
  lab((2.1, 0.7), [`g0`], col: a, anchor: "south", size: 6.5pt)
  lab((5.55, 2.1), [`g1`], col: a, anchor: "south", size: 6.5pt)
  lab((5.55, -2.1), [`g2`], col: a, anchor: "north", size: 6.5pt)
  lab((8.55, 0.8), [`g3`], col: a, anchor: "south", size: 6.5pt)
})
