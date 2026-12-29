// 8.3.1 数据库与图计算配图公共样式
#import "@preview/cetz:0.5.3": canvas, draw

#let blue-s = rgb("#2563eb")
#let blue-f = rgb("#dbeafe")
#let orange-s = rgb("#ea580c")
#let orange-f = rgb("#ffedd5")
#let green-s = rgb("#16a34a")
#let green-f = rgb("#dcfce7")
#let gray-s = rgb("#475569")
#let gray-f = rgb("#f8fafc")
#let red-s = rgb("#dc2626")
#let red-f = rgb("#fee2e2")
#let ink = rgb("#1F2D3A")

#let sans = ("Fira Sans", "Noto Sans CJK SC")
#let mono = ("JetBrains Mono", "Noto Sans Mono CJK SC")

#let fig-page(body) = {
  set page(width: auto, height: auto, margin: 6pt, fill: white)
  set text(font: sans, size: 8.5pt, fill: ink, lang: "zh", region: "cn")
  set par(leading: 0.45em)
  show raw: set text(font: mono, size: 7.5pt)
  body
}

#let small(body) = text(size: 7.6pt, body)
#let title-txt(col, body) = text(size: 8.8pt, weight: "bold", fill: col, body)
#let arr(col) = (end: "stealth", fill: col, scale: 0.72)

#let rbox(d, a, b, body, fill: gray-f, stroke-col: gray-s, w: 0.8pt, rad: 0.14) = {
  d.rect(a, b, radius: rad, fill: fill, stroke: w + stroke-col)
  d.content(
    ((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2),
    anchor: "center",
    align(center, body),
  )
}
