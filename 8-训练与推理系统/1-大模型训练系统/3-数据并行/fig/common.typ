// 本小节所有图共用的配色与版式。蓝色（accent）标出这一步新加入的东西，灰色是已有的部分，
// 红色（warn）标出被通信拖住或者闲着不干活的那一部分，绿色（good）标出被藏起来的通信。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let good = rgb("#2B8A3E")
#let warn = rgb("#C92A2A")
#let ink = rgb("#1F2D3A")
#let grey = luma(235)
#let base(body) = {
  set page(width: auto, height: auto, margin: 6pt, fill: white)
  set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 7.5pt, fill: ink)
  body
}
#let arrow(c) = (end: ">", fill: c, scale: 0.6)
#let small(body) = text(size: 6.5pt, body)
#let tiny(body) = text(size: 6pt, body)
#let mono(body) = text(font: ("Fira Mono", "Noto Sans Mono CJK SC"), size: 6pt, body)
// 画一个方框：new 为真时用蓝色描边，否则用灰底
#let unit(draw, a, b, body, new: false, w: 1pt, bg: auto, col: auto) = {
  import draw: *
  let c = if col != auto { col } else if new { accent } else { ink }
  rect(a, b, radius: 0.08, stroke: w + c,
    fill: if bg != auto { bg } else if new { accent.lighten(88%) } else { grey })
  content((a, 50%, b), align(center, body))
}
// 图下方的说明文字：宽度固定，超出就换行，免得一行长句把图撑宽
#let note(w, body) = box(width: w, small(body))
