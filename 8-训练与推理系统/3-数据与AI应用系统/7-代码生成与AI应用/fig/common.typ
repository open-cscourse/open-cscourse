// 8.3.7 代码生成与AI应用配图公共样式
#import "@preview/cetz:0.5.3": canvas, draw

#let ink = rgb("#1F2D3A")
#let c_blue = rgb("#2563eb")
#let bg_blue = rgb("#dbeafe")
#let c_org = rgb("#ea580c")
#let bg_org = rgb("#ffedd5")
#let c_grn = rgb("#16a34a")
#let bg_grn = rgb("#dcfce7")
#let c_gry = rgb("#475569")
#let bg_gry = rgb("#f8fafc")

#let sans = ("Fira Sans", "Noto Sans CJK SC")
#let mono = ("JetBrains Mono", "Noto Sans Mono CJK SC")

#let base(body) = {
  set page(width: auto, height: auto, margin: 6pt, fill: white)
  set text(font: sans, size: 8.5pt, fill: ink, lang: "zh", region: "cn")
  set par(leading: 0.48em)
  show raw: set text(font: mono, size: 7.4pt)
  body
}

#let small(body) = text(size: 7.5pt, body)
#let arrow(col) = (end: "stealth", fill: col, scale: 0.72)

#let card(d, a, b, body, stroke_c: c_gry, fill_c: bg_gry, w: 0.85pt, rad: 0.14) = {
  d.rect(a, b, radius: rad, fill: fill_c, stroke: w + stroke_c)
  d.content(
    ((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2),
    anchor: "center",
    align(center, body),
  )
}
