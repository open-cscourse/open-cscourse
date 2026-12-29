// 7.4.7 稀疏与混合专家核函数配图公共样式
#import "@preview/cetz:0.5.3": canvas, draw

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")

#let blue_s = rgb("#2563eb")
#let blue_f = rgb("#dbeafe")
#let org_s = rgb("#ea580c")
#let org_f = rgb("#ffedd5")
#let grn_s = rgb("#16a34a")
#let grn_f = rgb("#dcfce7")
#let gry_s = rgb("#475569")
#let gry_f = rgb("#f8fafc")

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

#let card(d, a, b, body, bg: gry_f, c: gry_s, w: 0.8pt, r: 0.12) = {
  d.rect(a, b, radius: r, fill: bg, stroke: w + c)
  d.content(
    ((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2),
    anchor: "center",
    align(center, body),
  )
}
