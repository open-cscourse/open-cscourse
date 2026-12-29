// Shared CeTZ styling for 3.6.6 figures.
#import "@preview/cetz:0.5.3": canvas, draw

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let okcol = rgb("#2B8A3E")
#let warm = rgb("#D9480F")
#let grey = rgb("#F1F3F5")
#let sans = ("Fira Sans", "Noto Sans CJK SC")

#let base(body) = {
  set page(width: auto, height: auto, margin: 6pt, fill: white)
  set text(font: sans, size: 8.5pt, fill: ink, lang: "zh", region: "cn")
  body
}

#let small(body) = text(size: 7.7pt, body)
#let tiny(body) = text(size: 7.1pt, body)
#let arrow(col) = (end: "stealth", fill: col, scale: 0.70)

#let box_node(d, a, b, body, bg: white, c: ink, w: 0.8pt, r: 0.12) = {
  d.rect(a, b, radius: r, fill: bg, stroke: w + c)
  d.content(((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2), anchor: "center", align(center, body))
}
