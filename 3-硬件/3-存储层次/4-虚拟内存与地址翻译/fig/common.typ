// 本小节各图共用的颜色、页面设置和小部件。蓝色（accent）标出这一步新加的部分。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let statefill = luma(235)
#let small(body) = text(size: 6.5pt, body)
#let tiny(body) = text(size: 6pt, body)
// 带箭头的连线；new 为真时画成蓝色。
#let wire(new, ..pts, arrow: true) = {
  import draw: *
  let c = if new { accent } else { ink }
  line(..pts, stroke: (if new { 1.6pt } else { 0.8pt }) + c,
    mark: if arrow { (end: ">", fill: c, scale: 0.6) } else { none })
}
// 方框；new 为真时画成蓝色，state 为真时灰底（状态元件）。
#let unit(new, a, b, body, state: false) = {
  import draw: *
  rect(a, b, radius: 0.12, stroke: (if new { 1.6pt } else { 0.8pt }) + (if new { accent } else { ink }),
    fill: if state { statefill } else if new { accent.lighten(88%) } else { white })
  content((a, 50%, b), align(center, body))
}
