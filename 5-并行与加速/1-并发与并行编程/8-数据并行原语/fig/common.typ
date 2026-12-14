// 本小节所有图共用的配色和版式。蓝色（accent）标出这一步新加入的部分，灰色是已有的部分，
// 红色（warn）标出代价特别高的那一项。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let warn = rgb("#C92A2A")
#let grey = luma(235)
#let base(body) = {
  set page(width: auto, height: auto, margin: 6pt, fill: white)
  set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 7.5pt, fill: ink)
  body
}
#let arrow(c) = (end: ">", fill: c, scale: 0.6)
#let small(body) = text(size: 6.5pt, body)
#let tiny(body) = text(size: 6pt, body)
// 画一个方框：new 为真时用蓝色，否则用灰色
#let unit(draw, a, b, body, new: false, w: 1pt, bg: auto) = {
  import draw: *
  rect(a, b, radius: 0.05, stroke: w + if new { accent } else { ink },
    fill: if bg != auto { bg } else if new { accent.lighten(88%) } else { grey })
  content((a, 50%, b), align(center, body))
}
// 一排等宽的小方格，从 (x0, y) 起，每格宽 w 高 h
#let cells(draw, x0, y, n, w, h, lab: (), fills: ()) = {
  import draw: *
  for i in range(n) {
    let f = if fills.len() > i { fills.at(i) } else { grey }
    rect((x0 + i * w, y), (x0 + i * w + w, y + h), stroke: 0.6pt + ink, fill: f)
    if lab.len() > i { content((x0 + i * w + w / 2, y + h / 2), tiny(lab.at(i))) }
  }
}
