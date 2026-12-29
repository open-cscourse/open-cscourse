// 9.1.2 软件漏洞与防护配图公共样式
#import "@preview/cetz:0.5.3": canvas, draw

#let ink = rgb("#1F2D3A")
#let blue_s = rgb("#2563eb")
#let blue_bg = rgb("#dbeafe")
#let orange_s = rgb("#ea580c")
#let orange_bg = rgb("#ffedd5")
#let green_s = rgb("#16a34a")
#let green_bg = rgb("#dcfce7")
#let slate_s = rgb("#475569")
#let slate_bg = rgb("#f8fafc")

#let sans = ("Fira Sans", "Noto Sans CJK SC")
#let mono = ("JetBrains Mono", "Noto Sans Mono CJK SC")

#let page_setup(body) = {
  set page(width: auto, height: auto, margin: 6pt, fill: white)
  set text(font: sans, size: 8.5pt, fill: ink, lang: "zh", region: "cn")
  show raw: set text(font: mono, size: 7.5pt)
  body
}

#let small(body) = text(size: 7.6pt, body)
#let arr(col) = (end: "stealth", fill: col, scale: 0.72)

#let rbox(d, a, b, body, fill: slate_bg, stroke_c: slate_s, w: 0.85pt, rad: 0.12) = {
  d.rect(a, b, radius: rad, fill: fill, stroke: w + stroke_c)
  d.content(
    ((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2),
    anchor: "center",
    align(center)[#set par(leading: 0.45em); #body],
  )
}
