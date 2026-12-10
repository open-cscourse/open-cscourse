// Yosys 把 mux2.v 的一行 assign 综合成门级网表。上面是源代码，下面是 abc -g NAND 映射之后的结果：
// 三个与非门和一个非门（蓝色），线名 _0_、_1_、_2_ 是 Yosys 起的。门的连接取自 write_verilog 的输出。
#import "lib.typ": *
#import "@preview/cetz:0.5.3": canvas
#show: setup

#canvas(length: 0.75cm, {
  import draw: *
  let a = accent
  // 源代码与综合命令
  blk((1.2, 5.6), (8.6, 6.6), mono([assign y = s ? b : a;], size: 7.5pt))
  arr(ink, (4.9, 5.6), (4.9, 3.6))
  lab((5.1, 4.6), mono([yosys: synth; abc -g NAND], size: 6.5pt))
  // 网表
  for (nm, y) in (("a", 2.6), ("s", 0), ("b", -2.6)) {
    wire(ink, (-0.6, y), (0.4, y)); lab((-0.7, y), raw(nm), anchor: "east", size: 7pt)
  }
  let g0 = (1.6, 0); let g1 = (5.0, 1.4); let g2 = (5.0, -1.4); let g3 = (8.0, 0)
  gate("not", g0, n: 1, col: a); gate("nand", g1, col: a); gate("nand", g2, col: a); gate("nand", g3, col: a)
  wire(ink, (0.4, 0), (g0.at(0), 0))
  dot((0.9, 0), ink); wire(ink, (0.9, 0), (0.9, -1.1), (5.0, -1.1))
  wire(ink, (0.4, 2.6), (4.2, 2.6), (4.2, 1.7), (5.0, 1.7))
  wire(ink, (0.4, -2.6), (4.2, -2.6), (4.2, -1.7), (5.0, -1.7))
  wire(ink, (2.9, 0), (3.7, 0), (3.7, 1.1), (5.0, 1.1))
  wire(ink, (6.3, 1.4), (7.2, 1.4), (7.2, 0.3), (8.0, 0.3))
  wire(ink, (6.3, -1.4), (7.2, -1.4), (7.2, -0.3), (8.0, -0.3))
  wire(ink, (9.3, 0), (10.2, 0)); lab((10.3, 0), raw("y"), size: 7pt)
  lab((3.7, 0.55), raw("_0_"), col: a, anchor: "east", size: 6.5pt)
  lab((6.75, 1.4), raw("_2_"), col: a, anchor: "south", size: 6.5pt)
  lab((6.75, -1.4), raw("_1_"), col: a, anchor: "north", size: 6.5pt)
})
