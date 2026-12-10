// 打包 SIMD：128 位寄存器分成四个 32 位的分道，一条指令同时处理四个元素。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let m(c) = (end: ">", fill: c, scale: 0.6)
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8pt, fill: ink)
#canvas(length: 0.75cm, {
  import draw: *
  let reg(y, name, labels, hl: false) = {
    content((-0.3, y + 0.5), anchor: "east", raw(name))
    for i in range(4) {
      rect((i * 1.8, y), (i * 1.8 + 1.7, y + 1.0), stroke: 0.7pt + (if hl { accent } else { ink }),
           fill: if hl { accent.lighten(80%) } else { luma(235) })
      content((i * 1.8 + 0.85, y + 0.5), text(size: 7pt, labels.at(i)))
    }
  }
  reg(5.2, "x", ([x[i]], [x[i+1]], [x[i+2]], [x[i+3]]))
  reg(3.7, "va", ([a], [a], [a], [a]))
  reg(2.2, "y", ([y[i]], [y[i+1]], [y[i+2]], [y[i+3]]))
  for i in range(4) {
    rect((i * 1.8, 0.2), (i * 1.8 + 1.7, 1.0), radius: 0.1, stroke: 0.8pt + accent, fill: accent.lighten(60%))
    content((i * 1.8 + 0.85, 0.6), text(size: 7pt, fill: white, weight: "bold")[a*x+y])
    line((i * 1.8 + 0.85, 2.2), (i * 1.8 + 0.85, 1.0), stroke: 0.7pt + accent, mark: m(accent))
  }
  line((7.4, 5.7), (7.4, 0.2), stroke: none)
  content((3.6, -0.5), text(size: 7pt)[四个分道各有一个乘加器，互不相通，同一个周期完成])
  content((3.6, 6.7), [128 位寄存器，四个 32 位分道])
})
