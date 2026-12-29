// 6.2.3 高效注意力与模型结构配图公共样式。
#import "@preview/cetz:0.5.3": canvas, draw

#let ink = rgb("#1e293b")
#let blue-s = rgb("#2563eb")
#let blue-f = rgb("#dbeafe")
#let orange-s = rgb("#ea580c")
#let orange-f = rgb("#ffedd5")
#let green-s = rgb("#16a34a")
#let green-f = rgb("#dcfce7")
#let slate-s = rgb("#475569")
#let slate-f = rgb("#f8fafc")

#let sans = ("Fira Sans", "Noto Sans CJK SC")
#let mono = ("JetBrains Mono", "Noto Sans Mono CJK SC")

#let base(body) = {
  set page(width: auto, height: auto, margin: 6pt, fill: white)
  set text(font: sans, size: 8.5pt, fill: ink, lang: "zh", region: "cn")
  show raw: set text(font: mono, size: 7.4pt)
  body
}

#let small(body) = text(size: 7.8pt, body)
#let arr(col) = (end: "stealth", fill: col, scale: 0.65)

#let bnode(d, a, b, body, fill: slate-f, stroke-c: slate-s, w: 0.8pt, r: 0.14) = {
  d.rect(a, b, radius: r, fill: fill, stroke: w + stroke-c)
  d.content(((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2), anchor: "center", align(center, body))
}
