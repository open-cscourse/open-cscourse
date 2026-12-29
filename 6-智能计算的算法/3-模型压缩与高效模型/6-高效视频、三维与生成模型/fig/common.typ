// 6.3.6 高效视频、三维与生成模型配图公共样式。
#import "@preview/cetz:0.5.3": canvas, draw

#let ink = rgb("#1F2D3A")
#let accent = rgb("#0B7285")
#let bad = rgb("#C92A2A")

#let blue-s = rgb("#2563eb")
#let blue-f = rgb("#dbeafe")
#let orange-s = rgb("#ea580c")
#let orange-f = rgb("#ffedd5")
#let green-s = rgb("#16a34a")
#let green-f = rgb("#dcfce7")
#let grey-s = rgb("#475569")
#let grey-f = rgb("#f8fafc")

#let base(body) = {
  set page(width: auto, height: auto, margin: 6pt, fill: white)
  set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink, lang: "zh", region: "cn")
  set par(leading: 0.45em)
  body
}

#let small(body) = text(size: 7.6pt, body)
#let arrow(col) = (end: "stealth", fill: col, scale: 0.65)

#let card(d, a, b, body, sc: grey-s, fc: grey-f, w: 0.85pt, r: 0.14) = {
  d.rect(a, b, radius: r, fill: fc, stroke: w + sc)
  d.content(((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2), anchor: "center", align(center, body))
}
