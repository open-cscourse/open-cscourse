// 本小节所有图共用的配色与版式。蓝色（accent）标出核心机制与新增部分，灰色是基础节点，
// 红色（warn）标出代价、局限或反向梯度路径。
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

#let unit(draw, a, b, body, new: false, w: 1pt, bg: auto, c: auto) = {
  import draw: *
  let line-col = if c != auto { c } else if new { accent } else { ink }
  rect(a, b, radius: 0.1, stroke: w + line-col,
    fill: if bg != auto { bg } else if new { accent.lighten(88%) } else { grey })
  content((a, 50%, b), align(center, body))
}
