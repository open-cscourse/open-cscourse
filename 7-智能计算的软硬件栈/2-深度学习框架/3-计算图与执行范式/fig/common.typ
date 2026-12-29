// 7.2.3 计算图与执行范式配图公共样式
#import "@preview/cetz:0.5.3": canvas, draw

#let ink = rgb("#1F2D3A")
#let accent = rgb("#0B7285")
#let bad = rgb("#C92A2A")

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

#let base(body) = {
  set page(width: auto, height: auto, margin: 6pt, fill: white)
  set text(font: sans, size: 8.5pt, fill: ink, lang: "zh", region: "cn")
  show raw: set text(font: mono, size: 7.2pt)
  body
}

#let small(body) = text(size: 7.6pt, body)
#let arrow(col) = (end: "stealth", fill: col, scale: 0.72)

#let card(d, a, b, body, fill: grey-f, stroke-c: grey-s, w: 0.85pt, dash: none) = {
  let st = if dash == none { w + stroke-c } else { (paint: stroke-c, thickness: w, dash: dash) }
  d.rect(a, b, radius: 0.14, fill: fill, stroke: st)
  d.content(((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2), anchor: "center", align(center, body))
}
