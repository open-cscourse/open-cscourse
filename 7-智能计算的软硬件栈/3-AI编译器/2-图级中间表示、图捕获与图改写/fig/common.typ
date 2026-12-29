// 7.3.2 图级中间表示、图捕获与图改写配图公共样式。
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
#let slate-s = rgb("#475569")
#let slate-f = rgb("#f8fafc")

#let sans = ("Fira Sans", "Noto Sans CJK SC")
#let mono = ("JetBrains Mono", "Noto Sans Mono CJK SC")

#let fig-page(body) = {
  set page(width: auto, height: auto, margin: 6pt, fill: white)
  set text(font: sans, size: 8.5pt, fill: ink, lang: "zh", region: "cn")
  show raw: set text(font: mono, size: 7.5pt)
  body
}

#let note-txt(body) = text(size: 7.6pt, fill: slate-s, body)
#let arrow(col) = (end: "stealth", fill: col, scale: 0.68)

#let box-node(d, a, b, body, fill-c: slate-f, stroke-c: slate-s, radius: 0.14, lw: 0.85pt, dash: none) = {
  let st = if dash != none { (paint: stroke-c, thickness: lw, dash: dash) } else { lw + stroke-c }
  d.rect(a, b, radius: radius, fill: fill-c, stroke: st)
  d.content(
    ((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2),
    anchor: "center",
    align(center, body),
  )
}
