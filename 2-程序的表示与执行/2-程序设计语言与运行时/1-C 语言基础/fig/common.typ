// 本小节所有图共用的配色和版式。蓝色（accent）标出这一步新加入的部分，灰色是已有的部分，
// 红色（warn）标出被浪费掉或者出了错的地方。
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
#let mono(body) = text(font: ("Fira Mono", "Noto Sans CJK SC"), size: 6.5pt, body)
// 画一个方框，new 为真时用蓝色，否则用灰色
#let unit(draw, a, b, body, new: false, w: 1pt, bg: auto) = {
  import draw: *
  rect(a, b, radius: 0.1, stroke: w + if new { accent } else { ink },
    fill: if bg != auto { bg } else if new { accent.lighten(88%) } else { grey })
  content((a, 50%, b), align(center, body))
}
// 画一排等宽的格子，vals 是格子里的内容，hit 列出要用蓝色标出的下标
#let cells(draw, x, y, w, h, vals, hit: (), bad: (), plain: ink) = {
  import draw: *
  for (k, v) in vals.enumerate() {
    let c = if k in hit { accent } else if k in bad { warn } else { plain }
    rect((x + k * w, y), (x + (k + 1) * w, y + h), radius: 0.05,
      stroke: (if k in hit or k in bad { 1pt } else { 0.6pt }) + c,
      fill: if k in hit { accent.lighten(86%) }
            else if k in bad { warn.lighten(88%) } else { grey })
    content((x + (k + 0.5) * w, y + h / 2), align(center, text(fill: c, mono(v))))
  }
}
