// 网表的例子：g0 = nand(a, b)，g1 = nor(g0, c)。用法：typst compile --root <仓库根> --input v=net netlist.typ netlist-net.svg
// v=net：电路和模拟器里保存它的数据，数据与 code/test.py 里构造出的 Circuit 一致；
// v=table：同一个电路和它的真值表。图中的内容都是这一步新加的，所以全部是蓝色。
#import "lib.typ": *
#import "@preview/cetz:0.5.3": canvas
#let v = sys.inputs.at("v", default: "net")
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8pt, fill: ink)

#canvas(length: 0.75cm, {
  import draw: *
  let c = accent
  let n0 = (1.5, 0.6); let n1 = (4.6, 0)
  gate("nand", n0, col: c); gate("nor", n1, col: c)
  wire(c, (0, 0.9), (1.5, 0.9)); wire(c, (0, 0.3), (1.5, 0.3)); wire(c, (0, -0.3), (4.6, -0.3))
  wire(c, (2.8, 0.6), (3.7, 0.6), (3.7, 0.3), (4.6, 0.3))
  wire(c, (5.9, 0), (6.7, 0))
  lab((-0.1, 0.9), [a], col: c, anchor: "east"); lab((-0.1, 0.3), [b], col: c, anchor: "east"); lab((-0.1, -0.3), [c], col: c, anchor: "east")
  lab((3.2, 0.7), [g0], col: c, anchor: "south", size: 6.5pt); lab((6.3, 0.1), [g1], col: c, anchor: "south", size: 6.5pt)
  if v == "net" {
    content((0, -1.5), anchor: "north-west", text(size: 7.5pt, fill: c, raw(lang: "python",
"inputs  = [\"a\", \"b\", \"c\"]
gates   = {\"g0\": (\"nand\", [\"a\", \"b\"]),
           \"g1\": (\"nor\",  [\"g0\", \"c\"])}
outputs = [\"g1\"]")))
  } else {
    // 真值表：第一个输入 a 是最高位，行号 i 就是 abc 表示的数
    let cells = ([a], [b], [c], [g0], [g1]).map(x => strong(x))
    for i in range(8) {
      let (a, b, cc) = (calc.rem(calc.quo(i, 4), 2), calc.rem(calc.quo(i, 2), 2), calc.rem(i, 2))
      let g0 = 1 - a * b
      let g1 = 1 - calc.min(1, g0 + cc)
      for x in (a, b, cc, g0, g1) { cells.push(str(x)) }
    }
    content((0, -1.5), anchor: "north-west", text(fill: c, table(columns: 5, inset: (x: 6pt, y: 2.5pt), stroke: none,
      align: center, table.hline(stroke: 0.6pt + c), ..cells, table.hline(stroke: 0.6pt + c))))
  }
})
