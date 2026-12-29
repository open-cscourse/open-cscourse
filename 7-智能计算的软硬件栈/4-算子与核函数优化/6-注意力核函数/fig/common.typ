// 7.4.6 注意力核函数配图公共样式（遵循 FIGURES.md 规范）。
#import "@preview/cetz:0.5.3": canvas, draw

#let ink = rgb("#1F2D3A")
#let accent = rgb("#0B7285")
#let bad = rgb("#C92A2A")
#let bad-bg = rgb("#FEE2E2")

#let blue-s = rgb("#2563EB")
#let blue-f = rgb("#DBEAFE")
#let orange-s = rgb("#EA580C")
#let orange-f = rgb("#FFEDD5")
#let green-s = rgb("#16A34A")
#let green-f = rgb("#DCFCE7")
#let gray-s = rgb("#475569")
#let gray-f = rgb("#F8FAFC")

#let page-setup(body) = {
  set page(width: auto, height: auto, margin: 6pt, fill: white)
  set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink, lang: "zh", region: "cn")
  body
}

#let small(body) = text(size: 7.8pt, body)
#let title-txt(body) = text(size: 9pt, weight: "medium", body)
#let arr(col) = (end: "stealth", fill: col, scale: 0.72)

#let rbox(d, a, b, body, fill: white, stroke: gray-s, w: 0.85pt, radius: 0.12) = {
  d.rect(a, b, radius: radius, fill: fill, stroke: w + stroke)
  d.content(
    ((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2),
    anchor: "center",
    align(center, body),
  )
}
