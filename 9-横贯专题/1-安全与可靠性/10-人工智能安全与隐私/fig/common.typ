// 9.1.10 人工智能安全与隐私配图公共样式
#import "@preview/cetz:0.5.3": canvas, draw

#let ink = rgb("#1F2D3A")
#let accent = rgb("#0B7285")
#let bad = rgb("#C92A2A")
#let blue = rgb("#2563EB")
#let blue_bg = rgb("#DBEAFE")
#let orange = rgb("#EA580C")
#let orange_bg = rgb("#FFEDD5")
#let green = rgb("#16A34A")
#let green_bg = rgb("#DCFCE7")
#let redc = rgb("#DC2626")
#let red_bg = rgb("#FEE2E2")
#let purple = rgb("#7C3AED")
#let purple_bg = rgb("#EDE9FE")
#let slate = rgb("#475569")
#let slate_bg = rgb("#F8FAFC")
#let border = rgb("#CBD5E1")

#let sans = ("Fira Sans", "Noto Sans CJK SC")
#let mono = ("JetBrains Mono", "Noto Sans Mono CJK SC")

#let base(body) = {
  set page(width: auto, height: auto, margin: 6pt, fill: white)
  set text(font: sans, size: 8.5pt, fill: ink, lang: "zh", region: "cn")
  show raw: set text(font: mono, size: 7.2pt)
  body
}

#let small(body) = text(size: 7.8pt, body)
#let tiny(body) = text(size: 7.2pt, body)
#let arrow(col) = (end: "stealth", fill: col, scale: 0.70)

#let boxnode(d, a, b, body, bg: white, c: ink, w: 0.8pt) = {
  d.rect(a, b, radius: 0.12, fill: bg, stroke: w + c)
  d.content(((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2), anchor: "center", align(center, body))
}
