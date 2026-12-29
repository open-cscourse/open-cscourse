// 7.2.2 自动微分配图公共版式与配色定义
#import "@preview/cetz:0.5.3": canvas, draw

#let ink = rgb("#1F2D3A")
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

#let small(body) = text(size: 7.6pt, body)
#let tiny(body) = text(size: 7.0pt, body)
#let arrow(col) = (end: "stealth", fill: col, scale: 0.70)

#let card(d, a, b, body, bg: white, c: slate-s, w: 0.85pt, r: 0.14) = {
  d.rect(a, b, radius: r, fill: bg, stroke: w + c)
  d.content(((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2), anchor: "center", align(center, body))
}
