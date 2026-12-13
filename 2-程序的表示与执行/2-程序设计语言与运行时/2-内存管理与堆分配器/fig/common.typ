// 本小节所有图共用的配色和版式。蓝色（accent）标出这一步新加入的部分，灰色是已有的部分，
// 红色（warn）标出出错或者被浪费掉的部分。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#1864AB")
#let ink = rgb("#1F2D3A")
#let warn = rgb("#C92A2A")
#let grey = luma(236)
#let base(body) = {
  set page(width: auto, height: auto, margin: 6pt, fill: white)
  set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 7.5pt, fill: ink)
  body
}
#let small(body) = text(size: 6.5pt, body)
#let tiny(body) = text(size: 5.8pt, body)
#let arrow(c) = (end: ">", fill: c, scale: 0.6)
#let biarrow(c) = (start: ">", end: ">", fill: c, scale: 0.6)

// 画一个方框：new 为真时用蓝色，否则用灰色；bg 可以单独指定底色。
#let unit(draw, a, b, body, new: false, w: 0.9pt, bg: auto, col: auto) = {
  import draw: *
  let c = if col != auto { col } else if new { accent } else { ink }
  rect(a, b, radius: 0.1, stroke: w + c,
    fill: if bg != auto { bg } else if new { accent.lighten(88%) } else { grey })
  content((a, 50%, b), align(center, body))
}

// 画一个堆块：从 x 开始、宽 w，alloc 为真画成已分配，为假画成空闲。
#let blk(draw, x, y, w, h, label, alloc: true, new: false, foot: true) = {
  import draw: *
  let c = if new { accent } else { ink }
  rect((x, y), (x + w, y + h), stroke: 0.8pt + c,
    fill: if alloc { c.lighten(80%) } else { white })
  rect((x, y), (x + 0.22, y + h), stroke: 0.8pt + c, fill: c.lighten(45%))
  if foot {
    rect((x + w - 0.22, y), (x + w, y + h), stroke: 0.8pt + c, fill: c.lighten(45%))
  }
  content((x + w / 2, y + h / 2), small(label))
}
