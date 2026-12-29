#import "@preview/cetz:0.5.3": canvas, draw

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let ok_c = rgb("#2B8A3E")
#let muted = rgb("#5C6B77")
#let panel = rgb("#F4F6F8")

#let base(body) = {
  set page(width: auto, height: auto, margin: 6pt, fill: white)
  set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink, lang: "zh", region: "cn")
  body
}

#let small(body) = text(size: 7.6pt, body)
#let arrow(col) = (end: "stealth", fill: col, scale: 0.72)
#let biarrow(col) = (start: "stealth", end: "stealth", fill: col, scale: 0.68)

#let card(d, a, b, body, bg: white, c: ink, w: 0.85pt) = {
  d.rect(a, b, radius: 0.12, fill: bg, stroke: w + c)
  d.content(((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2), anchor: "center", align(center, body))
}
