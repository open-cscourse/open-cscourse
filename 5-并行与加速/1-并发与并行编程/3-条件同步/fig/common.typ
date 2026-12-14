// 本小节所有图共用的配色和版式。蓝色（accent）标出这一步新加入的部分，
// 红色（warn）标出出错的地方，灰色是已有的部分。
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
#let small(body) = text(size: 6.5pt, body)
#let tiny(body) = text(size: 6pt, body)
// 画一个方框：new 为真时用蓝色，否则用灰色
#let unit(draw, a, b, body, new: false, w: 1pt, bg: auto, stroke-paint: auto) = {
  import draw: *
  rect(a, b, radius: 0.1, stroke: w + (if stroke-paint != auto { stroke-paint }
    else if new { accent } else { ink }),
    fill: if bg != auto { bg } else if new { accent.lighten(88%) } else { grey })
  content((a, 50%, b), align(center, body))
}
// 一根水平的时间轴
#let axis(draw, x0, x1, y, label) = {
  import draw: *
  line((x0, y), (x1, y), stroke: 0.7pt + ink, mark: arrow(ink))
  content((x0 - 0.15, y), anchor: "east", small(label))
}
// 一根横向的条，用来画柱状比较
#let bar(draw, x, y, w, h, c, body) = {
  import draw: *
  rect((x, y), (x + w, y + h), stroke: 0.6pt + c, fill: c.lighten(72%))
  content((x + w + 0.12, y + h / 2), anchor: "west", tiny(body))
}
