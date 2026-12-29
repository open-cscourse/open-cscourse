// 4.3.6 分布式存储配图公共样式。
#import "@preview/cetz:0.5.3": canvas, draw

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let okc = rgb("#2B8A3E")
#let amb = rgb("#D9480F")
#let grey = rgb("#E9ECEF")
#let soft = rgb("#F8F9FA")

#let base(body) = {
  set page(width: auto, height: auto, margin: 6pt, fill: white)
  set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink, lang: "zh", region: "cn")
  body
}

#let small(body) = text(size: 7.8pt, body)
#let tiny(body) = text(size: 7.2pt, body)
#let title_txt(body) = text(size: 8.6pt, weight: "semibold", body)
#let arrow(col) = (end: "stealth", fill: col, scale: 0.70)

#let box_node(d, a, b, body, bg: white, c: ink, w: 0.8pt, r: 0.12) = {
  d.rect(a, b, radius: r, fill: bg, stroke: w + c)
  d.content(((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2), anchor: "center", align(center, body))
}
