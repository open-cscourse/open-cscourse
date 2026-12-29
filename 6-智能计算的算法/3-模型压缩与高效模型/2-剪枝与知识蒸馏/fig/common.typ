// 6.3.2 剪枝与知识蒸馏配图公共样式
#import "@preview/cetz:0.5.3": canvas, draw

#let ink = rgb("#1F2D3A")
#let c_blue = rgb("#2563eb")
#let bg_blue = rgb("#dbeafe")
#let c_orange = rgb("#ea580c")
#let bg_orange = rgb("#ffedd5")
#let c_green = rgb("#16a34a")
#let bg_green = rgb("#dcfce7")
#let c_grey = rgb("#475569")
#let bg_grey = rgb("#f8fafc")
#let c_red = rgb("#C92A2A")

#let sans = ("Fira Sans", "Noto Sans CJK SC")
#let mono = ("JetBrains Mono", "Noto Sans Mono CJK SC")

#let base(body) = {
  set page(width: auto, height: auto, margin: 6pt, fill: white)
  set text(font: sans, size: 8.5pt, fill: ink, lang: "zh", region: "cn")
  show raw: set text(font: mono, size: 7.2pt)
  body
}

#let small(body) = text(size: 7.6pt, body)
#let arrow(col) = (end: "stealth", fill: col, scale: 0.72)

#let box_node(d, a, b, body, bg: bg_grey, c: c_grey, w: 0.85pt, r: 0.14) = {
  d.rect(a, b, radius: r, fill: bg, stroke: w + c)
  d.content(((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2), anchor: "center", align(center, body))
}
