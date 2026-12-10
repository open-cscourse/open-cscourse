// 卡诺图。用法：typst compile --root <仓库根> --input v=maj kmap.typ kmap-maj.svg
// v=maj：三变量的多数表决函数；v=four：四变量的例子，其中有绕过边界的圈。
// 蓝色的圈就是这一步新加的内容。同一种线型的圈（包括被边界截成几块的）是同一个乘积项。
#import "lib.typ": *
#import "@preview/cetz:0.5.3": canvas
#let v = sys.inputs.at("v", default: "maj")
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8pt, fill: ink)

#canvas(length: 0.75cm, {
  import draw: *
  let gray = (0, 1, 3, 2)
  let bits(k, n) = range(n).map(i => str(calc.rem(calc.quo(k, calc.pow(2, n - 1 - i)), 2))).join()
  let nr = if v == "maj" { 2 } else { 4 }
  let rowlab = if v == "maj" { ("0", "1") } else { gray.map(k => bits(k, 2)) }
  let ones = if v == "maj" { (3, 5, 6, 7) } else { (0, 1, 2, 5, 8, 9, 10) }
  // 单元格 (r, c) 对应的最小项编号
  let idx(r, c) = if v == "maj" { r * 4 + gray.at(c) } else { gray.at(r) * 4 + gray.at(c) }
  for r in range(nr) { for c in range(4) {
    rect((c, -r - 1), (c + 1, -r), stroke: 0.6pt + ink, fill: if idx(r, c) in ones { accent.lighten(92%) } else { white })
    content((c + 0.5, -r - 0.5), text(size: 9pt, if idx(r, c) in ones { "1" } else { "0" }))
    content((c + 0.85, -r - 0.82), text(size: 5pt, fill: luma(130), str(idx(r, c))))
  } }
  for c in range(4) { content((c + 0.5, 0.3), text(size: 7.5pt, bits(gray.at(c), 2))) }
  for r in range(nr) { content((-0.3, -r - 0.5), anchor: "east", text(size: 7.5pt, rowlab.at(r))) }
  content((-0.3, 0.3), anchor: "east", if v == "maj" { [$a space b c$] } else { [$a b space c d$] })
  // 圈：每一块是 (列起, 列止, 行起, 行止)，几块合成一个圈
  let circ(inset, dash, ..pieces) = for p in pieces.pos() {
    rect((p.at(0) + inset, -p.at(3) - 1 + inset), (p.at(1) + 1 - inset, -p.at(2) - inset), radius: 0.3,
         stroke: (paint: accent, thickness: 1.3pt, dash: dash))
  }
  // 图例：线型与圈的线型相同
  let legend(items, y0) = for (i, (dash, body)) in items.enumerate() {
    line((4.5, y0 - 0.5 - i * 0.7), (5.2, y0 - 0.5 - i * 0.7), stroke: (paint: accent, thickness: 1.3pt, dash: dash))
    content((5.4, y0 - 0.5 - i * 0.7), anchor: "west", text(size: 7.5pt, fill: accent, body))
  }
  if v == "maj" {
    circ(0.06, none, (2, 3, 1, 1))              // a b
    circ(0.16, "dashed", (1, 2, 1, 1))          // a c
    circ(0.06, "dotted", (2, 2, 0, 1))          // b c
    legend(((none, [$a b$]), ("dashed", [$a c$]), ("dotted", [$b c$])), -0.2)
  } else {
    circ(0.06, none, (0, 1, 0, 0), (0, 1, 3, 3))                              // 非b 非c
    circ(0.16, "dashed", (0, 0, 0, 0), (3, 3, 0, 0), (0, 0, 3, 3), (3, 3, 3, 3))   // 非b 非d
    circ(0.24, "dotted", (1, 1, 0, 1))                                       // 非a 非c d
    legend(((none, [$overline(b) overline(c)$]), ("dashed", [$overline(b) overline(d)$]), ("dotted", [$overline(a) overline(c) d$])), -0.2)
  }
})
