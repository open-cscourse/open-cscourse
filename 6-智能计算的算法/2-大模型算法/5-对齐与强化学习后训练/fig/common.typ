// 6.2.5 对齐与强化学习后训练配图公共样式。
#import "@preview/cetz:0.5.3": canvas, draw

#let ink = rgb("#1F2D3A")
#let blue_fg = rgb("#2563eb")
#let blue_bg = rgb("#dbeafe")
#let orange_fg = rgb("#ea580c")
#let orange_bg = rgb("#ffedd5")
#let green_fg = rgb("#16a34a")
#let green_bg = rgb("#dcfce7")
#let slate_fg = rgb("#475569")
#let slate_bg = rgb("#f8fafc")

#let sans = ("Fira Sans", "Noto Sans CJK SC")
#let mono = ("JetBrains Mono", "Noto Sans Mono CJK SC")

#let base(body) = {
  set page(width: auto, height: auto, margin: 6pt, fill: white)
  set text(font: sans, size: 8.5pt, fill: ink, lang: "zh", region: "cn")
  show raw: set text(font: mono, size: 7.4pt)
  body
}

#let note(body) = text(size: 7.6pt, fill: slate_fg, body)
#let arrow(col) = (end: "stealth", fill: col, scale: 0.70)

#let box_node(d, a, b, body, fg: slate_fg, bg: slate_bg, w: 0.85pt) = {
  d.rect(a, b, radius: 0.14, fill: bg, stroke: w + fg)
  d.content(
    ((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2),
    anchor: "center",
    align(center, body),
  )
}
