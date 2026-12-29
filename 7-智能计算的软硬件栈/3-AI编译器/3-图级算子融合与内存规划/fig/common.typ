// 7.3.3 图级算子融合与内存规划配图公共样式
#import "@preview/cetz:0.5.3": canvas, draw

#let ink = rgb("#1e293b")
#let blue-s = rgb("#2563eb")
#let blue-f = rgb("#dbeafe")
#let blue-bg = rgb("#f4f8ff")
#let orange-s = rgb("#ea580c")
#let orange-f = rgb("#ffedd5")
#let orange-bg = rgb("#fffaf5")
#let green-s = rgb("#16a34a")
#let green-f = rgb("#dcfce7")
#let green-bg = rgb("#f3fcf6")
#let grey-s = rgb("#475569")
#let grey-f = rgb("#f8fafc")
#let red-s = rgb("#dc2626")
#let red-f = rgb("#fee2e2")

#let sans = ("Fira Sans", "Noto Sans CJK SC")
#let mono = ("JetBrains Mono", "Noto Sans Mono CJK SC")

#let page-setup(body) = {
  set page(width: auto, height: auto, margin: 6pt, fill: white)
  set text(font: sans, size: 8.5pt, fill: ink, lang: "zh", region: "cn")
  show raw: set text(font: mono, size: 7.6pt)
  body
}

#let sm(body) = text(size: 7.8pt, body)
#let arr(col) = (end: "stealth", fill: col, scale: 0.72)

#let box-node(d, a, b, body, fill-c: white, stroke-c: grey-s, sw: 0.85pt, rad: 0.14) = {
  d.rect(a, b, radius: rad, fill: fill-c, stroke: sw + stroke-c)
  d.content(((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2), anchor: "center", align(center, body))
}
