// 本小节所有图共用的配色和版式。蓝色（accent）标出这一步新加入的部分，灰色是已有的
// 部分，红色（warn）标出代价、泄漏或者被挡住的访问。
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
// 画一个方框，new 为真时用蓝色，bad 为真时用红色
#let unit(draw, a, b, body, new: false, bad: false, w: 0.8pt) = {
  import draw: *
  let c = if bad { warn } else if new { accent } else { ink }
  rect(a, b, radius: 0.08, stroke: w + c,
    fill: if bad { warn.lighten(90%) } else if new { accent.lighten(88%) } else { grey })
  content((a, 50%, b), align(center, text(fill: c, body)))
}
// 画一摞格子，自下而上，vals 是每格的内容；hit 列出用蓝色标出的下标
#let stack(draw, x, y, w, h, vals, hit: (), bad: (), labels: ()) = {
  import draw: *
  for (k, v) in vals.enumerate() {
    let c = if k in hit { accent } else if k in bad { warn } else { ink }
    rect((x, y + k * h), (x + w, y + (k + 1) * h), radius: 0.05,
      stroke: (if k in hit or k in bad { 1pt } else { 0.6pt }) + c,
      fill: if k in hit { accent.lighten(86%) }
            else if k in bad { warn.lighten(90%) } else { grey })
    content((x + w / 2, y + (k + 0.5) * h), align(center, text(fill: c, mono(v))))
    if k < labels.len() and labels.at(k) != "" {
      content((x + w + 0.1, y + (k + 0.5) * h), anchor: "west", small(labels.at(k)))
    }
  }
}
