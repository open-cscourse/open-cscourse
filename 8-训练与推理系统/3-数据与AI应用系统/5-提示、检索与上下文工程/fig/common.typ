// 8.3.5 提示、检索与上下文工程配图公共样式
#import "@preview/cetz:0.5.3": canvas, draw

#let ink = rgb("#1F2D3A")
#let blue-s = rgb("#2563EB")
#let blue-f = rgb("#DBEAFE")
#let orange-s = rgb("#EA580C")
#let orange-f = rgb("#FFEDD5")
#let green-s = rgb("#16A34A")
#let green-f = rgb("#DCFCE7")
#let slate-s = rgb("#475569")
#let slate-f = rgb("#F8FAFC")

#let sans = ("Fira Sans", "Noto Sans CJK SC")
#let mono = ("JetBrains Mono", "Noto Sans Mono CJK SC")

#let page-setup(body) = {
  set page(width: auto, height: auto, margin: 6pt, fill: white)
  set text(font: sans, size: 8.5pt, fill: ink, lang: "zh", region: "cn")
  set par(leading: 0.48em)
  show raw: set text(font: mono, size: 7.5pt)
  body
}

#let sub(body) = text(size: 7.6pt, fill: slate-s, body)
#let title-txt(col, body) = text(size: 8.5pt, weight: "semibold", fill: col, body)
#let arr(col) = (end: "stealth", fill: col, scale: 0.68)

#let card(d, a, b, body, fill-c: white, stroke-c: slate-s, sw: 0.8pt, rad: 0.14) = {
  d.rect(a, b, radius: rad, fill: fill-c, stroke: sw + stroke-c)
  d.content(
    ((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2),
    anchor: "center",
    align(center, body),
  )
}
