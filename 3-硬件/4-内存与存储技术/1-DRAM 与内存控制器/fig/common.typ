// 3.4.1 DRAM 与内存控制器配图公共样式。
#import "@preview/cetz:0.5.3": canvas, draw

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let okcol = rgb("#2B8A3E")
#let grey = rgb("#E9ECEF")
#let sans = ("Fira Sans", "Noto Sans CJK SC")
#let mono = ("JetBrains Mono", "Noto Sans Mono CJK SC")

#let base(body) = {
  set page(width: auto, height: auto, margin: 6pt, fill: white)
  set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink, lang: "zh", region: "cn")
  show raw: set text(font: mono, size: 7.2pt)
  body
}

#let small(body) = text(size: 7.6pt, body)
#let tiny(body) = text(size: 7.0pt, body)
#let arrow(col) = (end: "stealth", fill: col, scale: 0.72)

#let unit(d, a, b, body, new: false, bg: none, c: none, w: 0.8pt) = {
  let fill_c = if bg != none { bg } else if new { accent.lighten(90%) } else { white }
  let stroke_c = if c != none { c } else if new { accent } else { ink }
  d.rect(a, b, radius: 0.12, fill: fill_c, stroke: w + stroke_c)
  d.content(((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2), anchor: "center", align(center, body))
}
