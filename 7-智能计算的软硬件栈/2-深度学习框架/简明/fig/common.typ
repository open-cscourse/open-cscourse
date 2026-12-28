// 本节所有图共用的配色和版式。蓝色（accent）标出当前聚焦或新引入的核心机制，灰色表示既有背景结构。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let warn = rgb("#C92A2A")
#let ok = rgb("#2B8A3E")
#let grey = luma(238)
#let base(body) = {
  set page(width: auto, height: auto, margin: 6pt, fill: white)
  set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 7.5pt, fill: ink)
  body
}
#let arrow(c) = (end: ">", fill: c, scale: 0.58)
#let small(body) = text(size: 6.5pt, body)
#let tiny(body) = text(size: 5.8pt, body)
#let unit(draw, a, b, body, new: false, w: 0.9pt, bg: auto, stroke-col: auto) = {
  import draw: *
  let sc = if stroke-col != auto { stroke-col } else if new { accent } else { ink }
  let fc = if bg != auto { bg } else if new { accent.lighten(89%) } else { grey }
  rect(a, b, radius: 0.11, stroke: w + sc, fill: fc)
  content((a, 50%, b), align(center, body))
}
