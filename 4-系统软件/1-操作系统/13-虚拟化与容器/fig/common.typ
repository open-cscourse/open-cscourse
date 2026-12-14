// 本小节所有图共用的配色和版式。蓝色（accent）标出这一步新加入的部分，灰色是已有的部分，
// 红色（warn）标出出错、被拒绝或代价很高的那一条路，绿色（good）标出省下来的那一部分。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let warn = rgb("#C92A2A")
#let good = rgb("#2B8A3E")
#let grey = luma(235)
#let base(body) = {
  set page(width: auto, height: auto, margin: 6pt, fill: white)
  set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 7.5pt, fill: ink)
  body
}
#let arrow(c) = (end: ">", fill: c, scale: 0.6)
#let biarrow(c) = (start: ">", end: ">", fill: c, scale: 0.55)
#let small(body) = text(size: 6.5pt, body)
#let tiny(body) = text(size: 5.8pt, body)

// 画一个方框：new 为真时用蓝色，否则用灰色；col 可以直接指定颜色。
#let unit(draw, a, b, body, new: false, w: 1pt, bg: auto, col: auto) = {
  import draw: *
  let c = if col != auto { col } else if new { accent } else { ink }
  rect(a, b, radius: 0.12, stroke: w + c,
    fill: if bg != auto { bg } else if new { accent.lighten(88%) } else { grey })
  content((a, 50%, b), align(center, body))
}
