// 本节所有简明示意图共用的配色、字号与方框辅助函数。
// 主题蓝（accent）标出本步起关键作用的结构，深灰（ink）表示已有上下文，红色（warn）标出瓶颈或浪费。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let warn = rgb("#C92A2A")
#let ok = rgb("#2B8A3E")
#let grey = luma(238)

#let base(body) = {
  set page(width: auto, height: auto, margin: 5pt, fill: white)
  set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 7.4pt, fill: ink)
  body
}

#let arrow(c) = (end: ">", fill: c, scale: 0.58)
#let both(c) = (start: ">", end: ">", fill: c, scale: 0.55)
#let small(body) = text(size: 6.4pt, body)
#let tiny(body) = text(size: 5.7pt, body)

#let unit(draw, a, b, body, new: false, bad: false, w: 0.9pt, bg: auto) = {
  import draw: *
  let st = if bad { warn } else if new { accent } else { ink }
  let fl = if bg != auto { bg } else if bad { warn.lighten(90%) } else if new { accent.lighten(90%) } else { grey }
  rect(a, b, radius: 0.11, stroke: w + st, fill: fl)
  content((a, 50%, b), align(center, body))
}
