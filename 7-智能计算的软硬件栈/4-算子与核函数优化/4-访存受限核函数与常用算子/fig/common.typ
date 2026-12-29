// 7.4.4 访存受限核函数与常用算子配图公共样式。
#import "@preview/cetz:0.5.3": canvas, draw

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")

#let blue_s = rgb("#2563eb")
#let blue_bg = rgb("#dbeafe")
#let org_s = rgb("#ea580c")
#let org_bg = rgb("#ffedd5")
#let grn_s = rgb("#16a34a")
#let grn_bg = rgb("#dcfce7")
#let slt_s = rgb("#475569")
#let slt_bg = rgb("#f8fafc")

#let sans = ("Fira Sans", "Noto Sans CJK SC")
#let mono = ("JetBrains Mono", "Noto Sans Mono CJK SC")

#let base(body) = {
  set page(width: auto, height: auto, margin: 6pt, fill: white)
  set text(font: sans, size: 8.5pt, fill: ink, lang: "zh", region: "cn")
  show raw: set text(font: mono, size: 7.2pt)
  body
}

#let small(body) = text(size: 7.6pt, body)
#let tiny(body) = text(size: 7.0pt, body)
#let arrow(col) = (end: "stealth", fill: col, scale: 0.72)

#let box_node(d, a, b, body, tone: "slate", bg: none, w: 0.85pt) = {
  let fill_c = if bg != none {
    bg
  } else if tone == "blue" {
    blue_bg
  } else if tone == "orange" {
    org_bg
  } else if tone == "green" {
    grn_bg
  } else {
    slt_bg
  }
  let stroke_c = if tone == "blue" {
    blue_s
  } else if tone == "orange" {
    org_s
  } else if tone == "green" {
    grn_s
  } else {
    slt_s
  }
  d.rect(a, b, radius: 0.14, fill: fill_c, stroke: w + stroke_c)
  d.content(((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2), anchor: "center", align(center, body))
}
