#import "@preview/cetz:0.5.3": canvas, draw

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let okc = rgb("#2B8A3E")
#let amb = rgb("#D9480F")
#let soft = rgb("#F8F9FA")
#let muted = rgb("#E9ECEF")

#let base(body) = {
  set page(width: auto, height: auto, margin: 6pt, fill: white)
  set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink, lang: "zh", region: "cn")
  set par(leading: 0.45em)
  show raw: set text(font: ("JetBrains Mono", "Noto Sans Mono CJK SC"), size: 7.2pt)
  body
}

#let small(body) = text(size: 7.6pt, body)
#let tiny(body) = text(size: 7.0pt, body)
#let arrow(col) = (end: "stealth", fill: col, scale: 0.68)

#let box-node(d, a, b, body, fill-c: white, stroke-c: ink, radius: 0.14, w: 0.8pt) = {
  d.rect(a, b, radius: radius, fill: fill-c, stroke: w + stroke-c)
  d.content(((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2), anchor: "center", align(center, body))
}
