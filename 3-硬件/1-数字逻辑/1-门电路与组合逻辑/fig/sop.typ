// 积之和电路。用法：typst compile --root <仓库根> --input v=raw sop.typ sop-raw.svg
// v=raw：多数表决函数的真值表与化简前的两级与非电路（最小项，共 8 个门）。
// v=min：化简后的电路（共 4 个门）。图中蓝色的部分是这一步新加的。
#import "lib.typ": *
#import "@preview/cetz:0.5.3": canvas
#let v = sys.inputs.at("v", default: "raw")
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8pt, fill: ink)

#canvas(length: 0.75cm, {
  import draw: *
  let names = ($a$, $b$, $c$)
  // 每个文字是 (变量序号, 是否取反)
  let terms = if v == "raw" { (((0, true), (1, false), (2, false)), ((0, false), (1, true), (2, false)),
                                ((0, false), (1, false), (2, true)), ((0, false), (1, false), (2, false))) }
              else { (((0, false), (1, false)), ((0, false), (2, false)), ((1, false), (2, false))) }
  let nt = terms.len()
  let nv = 3
  let gx = plane-gx(nv)
  let row0 = -3.3
  let mid = row0 - (nt - 1) / 2 * 1.4
  plane(names, terms, "nand", row0: row0)
  let outs = range(nt).map(i => gout((gx, row0 - i * 1.4), "nand"))
  let q = (gx + 3.2, mid)
  gate("nand", q, n: nt, col: accent)
  gather(accent, outs, q, gx + 1.6)
  wire(accent, gout(q, "nand"), (gx + 5.0, mid)); lab((gx + 5.1, mid), [$y$], col: accent)
  if v == "raw" {
    // 真值表
    let rows = range(8).map(i => (str(calc.rem(calc.quo(i, 4), 2)), str(calc.rem(calc.quo(i, 2), 2)), str(calc.rem(i, 2)),
                                  if i in (3, 5, 6, 7) { "1" } else { "0" }))
    let cells = ([$a$], [$b$], [$c$], [$y$]).map(x => strong(x))
    for r in rows { for (k, x) in r.enumerate() { cells.push(if r.at(3) == "1" { text(fill: accent, weight: "bold", x) } else { x }) } }
    content((gx + 6.3, -2.0), anchor: "west", table(columns: 4, inset: (x: 5pt, y: 3pt), stroke: none,
      align: center, table.hline(stroke: 0.6pt + ink), ..cells, table.hline(stroke: 0.6pt + ink)))
  }
})
