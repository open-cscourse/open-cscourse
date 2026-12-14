// 本小节所有图共用的配色与版式。蓝色（accent）标出这一步新加入的部分，灰色是已有的部分，
// 红色（warn）标出要读者注意的代价。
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
#let tiny(body) = text(size: 5.8pt, body)

// 一个方框。new 为真时用蓝色画，否则用灰色。
#let unit(draw, a, b, body, new: false, w: 1pt, bg: auto, c: auto) = {
  import draw: *
  let line-col = if c != auto { c } else if new { accent } else { ink }
  rect(a, b, radius: 0.1, stroke: w + line-col,
    fill: if bg != auto { bg } else if new { accent.lighten(88%) } else { grey })
  content((a, 50%, b), align(center, body))
}

// 缓冲区里的一个格子，横着排。
#let cell(draw, x, y, w, h, body, fill-col) = {
  import draw: *
  rect((x, y), (x + w, y + h), stroke: 0.6pt + ink, fill: fill-col)
  content((x + w / 2, y + h / 2), align(center, tiny(body)))
}
