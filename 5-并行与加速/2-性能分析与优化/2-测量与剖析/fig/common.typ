#import "@preview/cetz:0.5.3": canvas, draw

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let ok = rgb("#2B8A3E")
#let muted = rgb("#6C757D")
#let panel = rgb("#F8F9FA")
#let sans = ("Fira Sans", "Noto Sans CJK SC")
#let mono = ("JetBrains Mono", "Noto Sans Mono CJK SC")

#let base(body) = {
  set page(width: auto, height: auto, margin: 6pt, fill: white)
  set text(font: sans, size: 8.5pt, fill: ink, lang: "zh", region: "cn")
  show raw: set text(font: mono, size: 7.2pt)
  body
}

#let small(body) = text(size: 7.8pt, body)
#let tiny(body) = text(size: 7.2pt, body)
#let arrow(col) = (end: "stealth", fill: col, scale: 0.68)
#let biarrow(col) = (start: "stealth", end: "stealth", fill: col, scale: 0.60)

#let box_node(d, a, b, body, bg: white, c: ink, w: 0.8pt, r: 0.12) = {
  d.rect(a, b, radius: r, fill: bg, stroke: w + c)
  d.content(((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2), anchor: "center", align(center, body))
}
