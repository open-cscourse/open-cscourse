// 7.4.1 算子优化基础与数据布局配图公共样式。
#import "@preview/cetz:0.5.3": canvas, draw

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let warn = rgb("#C92A2A")
#let okcol = rgb("#2B8A3E")
#let purple = rgb("#5F3DC4")
#let amber = rgb("#D9480F")
#let grey = rgb("#E9ECEF")
#let sans = ("Fira Sans", "Noto Sans CJK SC")
#let mono = ("JetBrains Mono", "Noto Sans Mono CJK SC")

#let base(body) = {
  set page(width: auto, height: auto, margin: 4pt, fill: none)
  set text(font: sans, size: 8.8pt, fill: ink, lang: "zh", region: "cn")
  show raw: set text(font: mono, size: 6.9pt)
  body
}

#let small(body) = text(size: 7.8pt, body)
#let tiny(body) = text(size: 7.1pt, body)
#let micro(body) = text(size: 6.4pt, body)
#let arrow(col) = (end: "stealth", fill: col, scale: 0.72)

#let unit(d, a, b, body, new: false, bg: none, c: none, w: 0.8pt) = {
  let fill_c = if bg != none { bg } else if new { accent.lighten(90%) } else { white }
  let stroke_c = if c != none { c } else if new { accent } else { ink }
  d.rect(a, b, radius: 0.10, fill: fill_c, stroke: w + stroke_c)
  d.content(((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2), anchor: "center", align(center, body))
}
