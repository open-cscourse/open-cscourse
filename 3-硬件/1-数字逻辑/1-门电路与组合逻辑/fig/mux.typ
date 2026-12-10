// 二选一多路选择器的门级电路。用法：typst compile --root <仓库根> --input v=mux mux.typ mux.svg
// v=mux：新加的选择器，全部是蓝色；v=delay：同一电路，蓝色标出最长路径，并标出每个门的级数。
#import "lib.typ": *
#import "@preview/cetz:0.5.3": canvas
#let v = sys.inputs.at("v", default: "mux")
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8pt, fill: ink)

#canvas(length: 0.75cm, {
  import draw: *
  // 线按网表中的名字：g0 是 s 的反相，g1 是 nand(a, g0)，g2 是 nand(b, s)，g3 是输出。
  // 在 v=delay 时，只有 s、g0、g1、g3 这条最长路径是蓝色。
  let on(on-path) = if v == "mux" or on-path { accent } else { ink }
  let cs = on(true)
  let cg2 = on(false)
  lab((-0.2, 1.5), [$a$], col: on(true), anchor: "east")
  lab((-0.2, -1.5), [$b$], col: cg2, anchor: "east")
  lab((-0.2, 0), [$s$], col: on(true), anchor: "east")
  let n1 = (3.2, 1.2); let n2 = (3.2, -1.2); let n3 = (5.8, 0); let inv = (1.4, 0.9)
  gate("not", inv, n: 1, col: cs); gate("nand", n1, col: cs); gate("nand", n2, col: cg2); gate("nand", n3, col: cs)
  wire(on(false), (-0.1, 1.5), (3.2, 1.5))
  wire(cg2, (-0.1, -1.5), (3.2, -1.5))
  wire(cs, (-0.1, 0), (0.8, 0)); dot((0.8, 0), cs)
  wire(cs, (0.8, 0.9), (0.8, 0)); wire(cs, (0.8, 0.9), (1.4, 0.9))
  wire(cg2, (0.8, 0), (0.8, -0.9), (3.2, -0.9))
  wire(cs, (2.7, 0.9), (3.2, 0.9))
  wire(cs, (4.5, 1.2), (5.1, 1.2), (5.1, 0.3), (5.8, 0.3))
  wire(cg2, (4.5, -1.2), (5.1, -1.2), (5.1, -0.3), (5.8, -0.3))
  wire(cs, (7.1, 0), (7.9, 0)); lab((8.0, 0), [$y$], col: cs)
  lab((2.95, 0.85), [g0], col: cs, anchor: "north", size: 6.5pt)
  lab((4.6, 1.5), [g1], col: cs, anchor: "south", size: 6.5pt)
  lab((4.6, -1.5), [g2], col: cg2, anchor: "north", size: 6.5pt)
  lab((7.5, 0.1), [g3], col: cs, anchor: "south", size: 6.5pt)
  if v == "delay" {
    // 每个门下方标出它的输出线离输入有几级门
    for (p, k, c) in ((inv, 1, cs), (n1, 2, cs), (n2, 1, cg2), (n3, 3, cs)) {
      lab((p.at(0) + 0.65, p.at(1) - 0.75), [第 #k 级], col: c, anchor: "north", size: 6.5pt)
    }
  }
  lab((0.0, -3.0), [$s$ 为 0 时 $y$ 取 $a$，$s$ 为 1 时取 $b$], col: ink, anchor: "west", size: 7pt)
})
