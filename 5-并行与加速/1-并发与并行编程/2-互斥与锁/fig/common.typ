// 本小节所有图共用的配色和版式。蓝色（accent）标出这一步新加入的部分，红色标出出错的地方。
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
// 画一个方框：new 为真时用蓝色，否则用灰色
#let unit(draw, a, b, body, new: false, bad: false, w: 1pt, bg: auto) = {
  import draw: *
  let col = if bad { warn } else if new { accent } else { ink }
  rect(a, b, radius: 0.1, stroke: w + col,
    fill: if bg != auto { bg } else if bad { warn.lighten(88%) }
          else if new { accent.lighten(88%) } else { grey })
  content((a, 50%, b), align(center, body))
}
// 图注：放在固定宽度的框里，免得一行长句把整张图撑宽
#let note(w, body) = box(width: w * 1cm, small(body))
