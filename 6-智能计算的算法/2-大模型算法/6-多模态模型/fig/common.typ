// 6.2.6 多模态模型配图公共样式（遵循 FIGURES.md 疏朗单焦点规范）。
#import "@preview/cetz:0.5.3": canvas, draw

#let ink = rgb("#1e293b")
#let blue_stroke = rgb("#2563eb")
#let blue_fill = rgb("#dbeafe")
#let orange_stroke = rgb("#ea580c")
#let orange_fill = rgb("#ffedd5")
#let green_stroke = rgb("#16a34a")
#let green_fill = rgb("#dcfce7")
#let grey_stroke = rgb("#475569")
#let grey_fill = rgb("#f8fafc")

#let sans = ("Fira Sans", "Noto Sans CJK SC")
#let mono = ("JetBrains Mono", "Noto Sans Mono CJK SC")

#let base(body) = {
  set page(width: auto, height: auto, margin: 6pt, fill: white)
  set text(font: sans, size: 8.5pt, fill: ink, lang: "zh", region: "cn")
  show raw: set text(font: mono, size: 7.2pt)
  body
}

#let small(body) = text(size: 7.4pt, fill: ink.lighten(12%), body)
#let tiny(body) = text(size: 6.9pt, fill: ink.lighten(15%), body)
#let arrow(col) = (end: "stealth", fill: col, scale: 0.72)

#let box_node(d, a, b, body, fill_c: grey_fill, stroke_c: grey_stroke, w: 0.85pt) = {
  d.rect(a, b, radius: 0.14, fill: fill_c, stroke: w + stroke_c)
  d.content(((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2), anchor: "center", align(center, body))
}
