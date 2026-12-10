// 消息时序图的画法。
#import "common.typ": *
// 画一张消息时序图：names 是各条竖线的名字，msgs 是 (起点, 终点, 标签) 列表，自上而下依次发生
#let chart(names, xs, msgs, title) = canvas(length: 0.75cm, {
  import draw: *
  let top = 0
  let step = 1.55
  let bottom = -(msgs.len() * step + 0.4)
  content(((xs.first() + xs.last()) / 2, 1.9), text(weight: "bold", title), anchor: "south")
  for (i, nm) in names.enumerate() {
    unit(draw, (xs.at(i) - 1.5, 0.2), (xs.at(i) + 1.5, 1.5), small(nm))
    line((xs.at(i), 0.2), (xs.at(i), bottom), stroke: (paint: luma(160), dash: "dashed", thickness: 0.7pt))
  }
  for (k, (a, b, lab)) in msgs.enumerate() {
    let y = -0.8 - k * step
    line((xs.at(a), y), (xs.at(b), y), stroke: 1.1pt + accent, mark: arrow(accent))
    circle((xs.at(a) + (if b > a { 0.55 } else { -0.55 }), y), radius: 0.3, fill: accent, stroke: none)
    content((xs.at(a) + (if b > a { 0.55 } else { -0.55 }), y), text(size: 6pt, fill: white, weight: "bold", [#(k + 1)]))
    content((xs.at(a) + (if b > a { 1 } else { -1 }) * calc.min(3.4, calc.abs(xs.at(b) - xs.at(a)) / 2 + 0.3), y + 0.2), text(size: 6.5pt, fill: accent, lab),
      anchor: "south")
  }
})
