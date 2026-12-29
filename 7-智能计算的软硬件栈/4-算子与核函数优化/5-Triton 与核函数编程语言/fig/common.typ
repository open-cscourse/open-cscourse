// 7.4.5 Triton 与核函数编程语言公共绘图样式
#import "@preview/cetz:0.5.3": canvas, draw

#let ink = rgb("#1F2D3A")
#let muted = rgb("#475569")

#let blue-s = rgb("#2563EB")
#let blue-f = rgb("#DBEAFE")

#let orange-s = rgb("#EA580C")
#let orange-f = rgb("#FFEDD5")

#let green-s = rgb("#16A34A")
#let green-f = rgb("#DCFCE7")

#let grey-s = rgb("#475569")
#let grey-f = rgb("#F8FAFC")

#let sans = ("Fira Sans", "Noto Sans CJK SC")
#let mono = ("JetBrains Mono", "Noto Sans Mono CJK SC")

#let fig-page(body) = {
  set page(width: auto, height: auto, margin: 6pt, fill: white)
  set text(font: sans, size: 8.5pt, fill: ink, lang: "zh", region: "cn")
  show raw: set text(font: mono, size: 7.4pt)
  body
}

#let small(body) = text(size: 7.6pt, body)
#let arrow-mark(col) = (end: "stealth", fill: col, scale: 0.68)

#let card(d, a, b, body, fill: grey-f, stroke-c: grey-s, w: 0.8pt, r: 0.12) = {
  d.rect(a, b, radius: r, fill: fill, stroke: w + stroke-c)
  d.content(
    ((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2),
    anchor: "center",
    align(center, body),
  )
}
