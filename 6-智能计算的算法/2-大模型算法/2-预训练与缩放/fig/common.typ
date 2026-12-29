#import "@preview/cetz:0.5.3": canvas, draw

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")

#let blue_s = rgb("#2563eb")
#let blue_f = rgb("#dbeafe")
#let org_s = rgb("#ea580c")
#let org_f = rgb("#ffedd5")
#let grn_s = rgb("#16a34a")
#let grn_f = rgb("#dcfce7")
#let slt_s = rgb("#475569")
#let slt_f = rgb("#f8fafc")

#let base(body) = {
  set page(width: auto, height: auto, margin: 6pt, fill: white)
  set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink, lang: "zh", region: "cn")
  body
}

#let sm(body) = text(size: 7.8pt, body)
#let arrow(col) = (end: "stealth", fill: col, scale: 0.72)

#let card(d, a, b, body, bg: white, st: slt_s, lw: 0.85pt, rad: 0.14) = {
  d.rect(a, b, radius: rad, fill: bg, stroke: lw + st)
  d.content(((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2), anchor: "center", align(center, body))
}
