// 向量长度寄存器：每一轮由 vsetvl 决定处理多少个元素。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let m(c) = (end: ">", fill: c, scale: 0.6)
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8pt, fill: ink)
#canvas(length: 0.75cm, {
  import draw: *
  let strips = ((0, 8), (8, 8), (16, 5))
  for (s, len) in strips {
    for i in range(len) {
      rect(((s + i) * 0.62, 0), ((s + i) * 0.62 + 0.56, 0.8), stroke: 0.5pt + ink, fill: accent.lighten(if len == 8 { 80% } else { 60% }))
    }
    line((s * 0.62, -0.25), ((s + len) * 0.62 - 0.06, -0.25), stroke: 1pt + accent)
    content(((s + len / 2) * 0.62, -0.75), text(size: 7pt, fill: accent)[vl = #len])
  }
  content((-0.2, 0.4), anchor: "east", [x])
  let rem = ((0, 21), (8, 13), (16, 5))
  for (s, r) in rem {
    content((s * 0.62 + 0.1, 1.5), anchor: "west", text(size: 7pt)[剩余 #r])
    line((s * 0.62 + 0.28, 1.2), (s * 0.62 + 0.28, 0.85), stroke: 0.5pt + gray)
  }
  content((6.5, 2.4), [VLMAX = 8，21 个元素分三轮处理])
})
