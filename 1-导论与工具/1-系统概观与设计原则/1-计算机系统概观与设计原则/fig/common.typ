// 1.1.1 计算机系统概观与设计原则配图公共样式。
#import "@preview/cetz:0.5.3": canvas, draw

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let soft = rgb("#F1F5F9")
#let line_grey = rgb("#94A3B8")

#let base(body) = {
  set page(width: auto, height: auto, margin: 6pt, fill: white)
  set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink, lang: "zh", region: "cn")
  show raw: set text(font: ("JetBrains Mono", "Noto Sans Mono CJK SC"), size: 7.4pt)
  body
}

#let small(body) = text(size: 7.6pt, body)
#let tiny(body) = text(size: 7.0pt, body)
#let arr(col) = (end: "stealth", fill: col, scale: 0.72)
#let darr(col) = (start: "stealth", end: "stealth", fill: col, scale: 0.68)

#let box_node(d, a, b, body, fill_c: white, stroke_c: ink, w: 0.8pt, r: 0.12) = {
  d.rect(a, b, radius: r, fill: fill_c, stroke: w + stroke_c)
  d.content(((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2), anchor: "center", align(center, body))
}
