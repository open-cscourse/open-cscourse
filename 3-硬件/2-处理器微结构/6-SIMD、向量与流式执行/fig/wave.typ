// N = 4 的脉动阵列逐拍的数据波前，格中的数字是该处理单元此拍正在累加的 k。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let m(c) = (end: ">", fill: c, scale: 0.6)
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8pt, fill: ink)
#canvas(length: 0.5cm, {
  import draw: *
  for t in range(10) {
    let x0 = calc.rem(t, 5) * 6.0
    let y0 = -calc.quo(t, 5) * 6.2
    content((x0 + 2.0, y0 + 0.9), text(size: 7.5pt, weight: "bold")[第 #t 拍])
    for i in range(4) { for j in range(4) {
      let k = t - i - j
      let on = k >= 0 and k < 4
      rect((x0 + j * 1.0, y0 - i * 1.0), (x0 + j * 1.0 + 0.9, y0 - i * 1.0 + 0.0 - 0.9), stroke: 0.5pt + (if on { accent } else { luma(190) }),
           fill: if on { accent.lighten(80% - 15% * k) } else { white })
      if on { content((x0 + j * 1.0 + 0.45, y0 - i * 1.0 - 0.45), text(size: 6.5pt)[#k]) }
    } }
  }
})
