#import "@preview/cetz:0.5.3": canvas, draw

#let ink = rgb("#1e293b")
#let blue_s = rgb("#2563eb")
#let blue_f = rgb("#dbeafe")
#let org_s = rgb("#ea580c")
#let org_f = rgb("#ffedd5")
#let grn_s = rgb("#16a34a")
#let grn_f = rgb("#dcfce7")
#let gry_s = rgb("#475569")
#let gry_f = rgb("#f8fafc")

#let fig_page(body) = {
  set page(width: auto, height: auto, margin: 6pt, fill: white)
  set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink, lang: "zh", region: "cn")
  set par(leading: 0.48em)
  body
}

#let arr(col) = (end: "stealth", fill: col, scale: 0.68)

#let cbox(d, p1, p2, stroke_c, fill_c, label, rad: 0.14) = {
  d.rect(p1, p2, radius: rad, fill: fill_c, stroke: 0.9pt + stroke_c)
  d.content(
    ((p1.at(0) + p2.at(0)) / 2, (p1.at(1) + p2.at(1)) / 2),
    anchor: "center",
    align(center, label),
  )
}
