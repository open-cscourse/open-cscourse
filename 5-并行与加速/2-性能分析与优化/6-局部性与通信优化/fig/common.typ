#import "@preview/cetz:0.5.3": canvas, draw

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let okcol = rgb("#2B8A3E")
#let gold = rgb("#D9480F")
#let purple = rgb("#5F3DC4")
#let grey = rgb("#F1F3F5")
#let sans = ("Fira Sans", "Noto Sans CJK SC")
#let mono = ("JetBrains Mono", "Noto Sans Mono CJK SC")

#let base(body) = {
  set page(width: auto, height: auto, margin: 6pt, fill: white)
  set text(font: sans, size: 8.5pt, fill: ink, lang: "zh", region: "cn")
  show raw: set text(font: mono, size: 7.4pt)
  body
}

#let small(body) = text(size: 7.7pt, body)
#let tiny(body) = text(size: 7.0pt, body)
#let arrow(col) = (end: "stealth", fill: col, scale: 0.72)

#let box_node(d, a, b, body, bg: white, c: ink, w: 0.8pt, rad: 0.14) = {
  d.rect(a, b, radius: rad, fill: bg, stroke: w + c)
  d.content(((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2), anchor: "center", align(center, body))
}
