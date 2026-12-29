// 6.3.4 神经架构搜索配图公共样式（统一 CeTZ 0.5.3 规范配色与排版）。
#import "@preview/cetz:0.5.3": canvas, draw

#let ink = rgb("#1F2D3A")
#let accent = rgb("#0B7285")
#let bad = rgb("#C92A2A")

#let blue_s = rgb("#2563eb")
#let blue_f = rgb("#dbeafe")
#let orange_s = rgb("#ea580c")
#let orange_f = rgb("#ffedd5")
#let green_s = rgb("#16a34a")
#let green_f = rgb("#dcfce7")
#let slate_s = rgb("#475569")
#let slate_f = rgb("#f8fafc")

#let base(body) = {
  set page(width: auto, height: auto, margin: 6pt, fill: white)
  set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink, lang: "zh", region: "cn")
  body
}

#let small(body) = text(size: 7.8pt, body)
#let arrow(col) = (end: "stealth", fill: col, scale: 0.72)

#let box_node(d, a, b, body, fill_c: slate_f, stroke_c: slate_s, rad: 0.14, w: 0.85pt, dash: none) = {
  let st = if dash != none { (paint: stroke_c, thickness: w, dash: dash) } else { w + stroke_c }
  d.rect(a, b, radius: rad, fill: fill_c, stroke: st)
  d.content(((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2), anchor: "center", align(center, body))
}
