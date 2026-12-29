// 6.2.4 微调配图公共样式
#import "@preview/cetz:0.5.3": canvas, draw

#let ink = rgb("#1F2D3A")
#let blue_s = rgb("#2563eb")
#let blue_f = rgb("#dbeafe")
#let orange_s = rgb("#ea580c")
#let orange_f = rgb("#ffedd5")
#let green_s = rgb("#16a34a")
#let green_f = rgb("#dcfce7")
#let slate_s = rgb("#475569")
#let slate_f = rgb("#f8fafc")

#let sans = ("Fira Sans", "Noto Sans CJK SC")
#let mono = ("JetBrains Mono", "Noto Sans Mono CJK SC")

#let base(body) = {
  set page(width: auto, height: auto, margin: 6pt, fill: white)
  set text(font: sans, size: 8.5pt, fill: ink, lang: "zh", region: "cn")
  show raw: set text(font: mono, size: 7.2pt)
  body
}

#let small(body) = text(size: 8.0pt, body)
#let tiny(body) = text(size: 7.4pt, body)
#let arrow(col) = (end: "stealth", fill: col, scale: 0.70)

#let box_node(d, a, b, body, fill_c: white, stroke_c: ink, w: 0.8pt, r: 0.12) = {
  d.rect(a, b, radius: r, fill: fill_c, stroke: w + stroke_c)
  d.content(((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2), anchor: "center", align(center, body))
}
