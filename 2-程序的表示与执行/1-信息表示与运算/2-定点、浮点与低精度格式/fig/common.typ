// 本小节所有图共用的配色和版式。蓝色（accent）标出这一步新加入的部分，灰色是已有的部分。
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
// 画一行位域，specs 是若干 (位数, 标签) 对，第三项为真时用蓝色；整行从 x 到 x + w，高 h
#let fields(draw, x, y, w, h, specs, new: false, bits: true) = {
  import draw: *
  let total = specs.map(s => s.at(0)).sum()
  let cx = x
  let hi = total - 1
  for s in specs {
    let fw = w * s.at(0) / total
    let c = if s.len() > 2 and s.at(2) { accent } else { ink }
    rect((cx, y), (cx + fw, y + h), stroke: 0.8pt + c,
      fill: if s.len() > 2 and s.at(2) { accent.lighten(88%) } else { grey })
    content(((cx + fw / 2), y + h / 2), align(center, text(fill: c, small(s.at(1)))))
    if bits {
      content(((cx + fw / 2), y + h + 0.22),
        align(center, small(if s.at(0) == 1 { str(hi) } else { str(hi) + ":" + str(hi - s.at(0) + 1) })))
    }
    cx = cx + fw
    hi = hi - s.at(0)
  }
  if new { rect((x, y), (x + w, y + h), stroke: 1pt + accent) }
}
