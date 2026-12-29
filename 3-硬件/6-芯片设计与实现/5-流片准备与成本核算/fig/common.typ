#import "@preview/cetz:0.5.3": canvas, draw

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let okcol = rgb("#2B8A3E")
#let warm = rgb("#D9480F")
#let muted = rgb("#5C6B77")
#let panel = rgb("#F4F6F8")

#let base(body) = {
  set page(width: auto, height: auto, margin: 6pt, fill: white)
  set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink, lang: "zh", region: "cn")
  body
}

#let small(body) = text(size: 7.6pt, body)
#let tiny(body) = text(size: 7.0pt, body)
#let bold(body) = text(weight: "bold", body)
#let arrow(col) = (end: "stealth", fill: col, scale: 0.68)

#let boxnode(d, a, b, body, bg: white, c: ink, w: 0.8pt, rad: 0.12) = {
  d.rect(a, b, radius: rad, fill: bg, stroke: w + c)
  d.content(((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2), anchor: "center", align(center, body))
}
