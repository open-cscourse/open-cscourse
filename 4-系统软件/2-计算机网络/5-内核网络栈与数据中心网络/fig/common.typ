#import "@preview/cetz:0.5.3": canvas, draw

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let soft = rgb("#F1F3F5")
#let muted = rgb("#495057")

#let base(body) = {
  set page(width: auto, height: auto, margin: 6pt, fill: white)
  set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink, lang: "zh", region: "cn")
  show raw: set text(font: ("JetBrains Mono", "Noto Sans Mono CJK SC"), size: 7.5pt)
  body
}

#let small(body) = text(size: 7.8pt, body)
#let arrow(col) = (end: "stealth", fill: col, scale: 0.72)

#let node(d, a, b, body, fill-c: white, stroke-c: ink, sw: 0.85pt) = {
  d.rect(a, b, radius: 0.12, fill: fill-c, stroke: sw + stroke-c)
  d.content(((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2), anchor: "center", align(center, body))
}
