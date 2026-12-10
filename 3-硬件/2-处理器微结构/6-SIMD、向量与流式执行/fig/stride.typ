// 三种访存模式：连续、步长和索引。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let m(c) = (end: ">", fill: c, scale: 0.6)
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8pt, fill: ink)
#canvas(length: 0.75cm, {
  import draw: *
  let mem(y, name, sel) = {
    content((-0.3, y + 0.4), anchor: "east", text(size: 7pt, name))
    for i in range(12) {
      let on = i in sel
      rect((i * 0.95, y), (i * 0.95 + 0.85, y + 0.8), stroke: 0.6pt + (if on { accent } else { ink }),
           fill: if on { accent.lighten(55%) } else { luma(235) })
      content((i * 0.95 + 0.42, y + 0.4), text(size: 6.5pt)[#i])
    }
  }
  mem(3.2, [连续 vle], (0, 1, 2, 3))
  mem(1.6, [步长 3 vlse], (0, 3, 6, 9))
  mem(0.0, [索引 vluxei], (7, 2, 9, 0))
})
