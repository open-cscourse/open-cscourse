// 多车道：向量寄存器的元素按车道交错存放，每个车道有自己的执行单元。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let m(c) = (end: ">", fill: c, scale: 0.6)
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8pt, fill: ink)
#canvas(length: 0.75cm, {
  import draw: *
  // 向量寄存器 v0 的八个元素
  content((-0.3, 4.6), anchor: "east", raw("v0"))
  for i in range(8) {
    rect((i * 1.15, 4.1), (i * 1.15 + 1.05, 5.1), stroke: 0.6pt + accent, fill: if calc.rem(i, 2) == 0 { accent.lighten(55%) } else { accent.lighten(85%) })
    content((i * 1.15 + 0.52, 4.6), text(size: 7pt)[#i])
  }
  for l in range(2) {
    let x0 = 0.0 + l * 4.8
    rect((x0, 0), (x0 + 4.3, 3.0), radius: 0.15, stroke: 1.2pt + accent, fill: accent.lighten(92%))
    content((x0 + 2.15, 2.65), text(size: 7pt, fill: accent, weight: "bold")[车道 #l])
    for k in range(4) {
      let e = 2 * k + l
      rect((x0 + 0.2 + k * 0.95, 1.5), (x0 + 1.05 + k * 0.95, 2.2), stroke: 0.6pt + accent, fill: if l == 0 { accent.lighten(55%) } else { accent.lighten(85%) })
      content((x0 + 0.62 + k * 0.95, 1.85), text(size: 7pt)[#e])
    }
    rect((x0 + 0.8, 0.2), (x0 + 3.5, 1.0), radius: 0.1, stroke: 0.8pt + accent, fill: accent.lighten(60%))
    content((x0 + 2.15, 0.6), text(size: 7pt, fill: white, weight: "bold")[乘加器])
  }
  content((4.55, 3.6), text(size: 7pt)[偶数元素 0 2 4 6 在车道 0，奇数元素在车道 1])
})
