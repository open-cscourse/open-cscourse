// 本小节所有图共用的配色和版式。蓝色（accent）标出这一步新加入的部分，灰色是已有的部分，
// 红色（warn）标出会出错的地方。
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
#let both(c) = (start: ">", end: ">", fill: c, scale: 0.6)
#let small(body) = text(size: 6.5pt, body)
#let tiny(body) = text(size: 5.8pt, body)
// 画一个方框：new 为真时用蓝色，否则用灰色。
#let unit(draw, a, b, body, new: false, w: 1pt, bg: auto) = {
  import draw: *
  rect(a, b, radius: 0.1, stroke: w + if new { accent } else { ink },
    fill: if bg != auto { bg } else if new { accent.lighten(88%) } else { grey })
  content((a, 50%, b), align(center, body))
}
// 画一个不带圆角的方格，用来表示磁盘上的一个块。
#let cell(draw, x, y, w, h, body, col: ink, bg: grey) = {
  import draw: *
  rect((x, y), (x + w, y + h), stroke: 0.6pt + col, fill: bg)
  content((x + w / 2, y + h / 2), align(center, body))
}
