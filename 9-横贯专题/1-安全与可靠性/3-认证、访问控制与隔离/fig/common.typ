// 9.1.3 认证、访问控制与隔离配图公共样式。
#import "@preview/cetz:0.5.3": canvas, draw

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let blue_s = rgb("#2563eb")
#let blue_f = rgb("#dbeafe")
#let orange_s = rgb("#ea580c")
#let orange_f = rgb("#ffedd5")
#let green_s = rgb("#16a34a")
#let green_f = rgb("#dcfce7")
#let grey_s = rgb("#475569")
#let grey_f = rgb("#f8fafc")

#let base(body) = {
  set page(width: auto, height: auto, margin: 6pt, fill: white)
  set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink, lang: "zh", region: "cn")
  show raw: set text(font: ("JetBrains Mono", "Noto Sans Mono CJK SC"), size: 7.4pt)
  body
}

#let small(body) = text(size: 7.6pt, body)
#let arrow(col) = (end: "stealth", fill: col, scale: 0.70)

#let boxnode(d, a, b, body, bg: white, c: grey_s, w: 0.85pt, r: 0.14) = {
  d.rect(a, b, radius: r, fill: bg, stroke: w + c)
  d.content(((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2), anchor: "center", align(center, body))
}
