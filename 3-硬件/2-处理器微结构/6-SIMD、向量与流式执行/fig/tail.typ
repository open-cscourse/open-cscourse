// n = 10 时，主循环处理前八个元素，不足四个的尾部元素要另外处理。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let m(c) = (end: ">", fill: c, scale: 0.6)
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8pt, fill: ink)
#canvas(length: 0.75cm, {
  import draw: *
  for i in range(10) {
    let tailpart = i >= 8
    rect((i * 1.0, 0), (i * 1.0 + 0.9, 0.9), stroke: 0.6pt + ink,
         fill: if tailpart { accent.lighten(70%) } else { luma(230) })
    content((i * 1.0 + 0.45, 0.45), text(size: 7pt)[#i])
  }
  for g in range(2) {
    let x0 = g * 4.0
    line((x0, -0.3), (x0 + 3.9, -0.3), stroke: 1pt + ink)
    content((x0 + 1.95, -0.8), text(size: 7pt)[向量指令，四个一组])
  }
  line((8.0, -0.3), (9.9, -0.3), stroke: 1pt + accent)
  content((8.95, -0.8), text(size: 7pt, fill: accent)[尾部循环])
  content((8.95, -1.3), text(size: 7pt, fill: accent)[一次一个])
  content((4.5, 1.6), [十个元素分成两组四个和两个剩余元素])
})
