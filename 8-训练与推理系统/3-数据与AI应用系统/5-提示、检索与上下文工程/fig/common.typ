// 8.3.5 提示、检索与上下文工程配图公共样式
#import "@preview/cetz:0.5.3": canvas, draw

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let warn = rgb("#C92A2A")
#let okc = rgb("#2B8A3E")
#let amb = rgb("#D9480F")
#let purp = rgb("#5F3DC4")
#let grey = rgb("#E9ECEF")
#let soft = rgb("#F8F9FA")
#let sans = ("Fira Sans", "Noto Sans CJK SC")
#let mono = ("JetBrains Mono", "Noto Sans Mono CJK SC")

#let base(body) = {
  set page(width: auto, height: auto, margin: 4pt, fill: none)
  set text(font: sans, size: 8.3pt, fill: ink, lang: "zh", region: "cn")
  set par(leading: 0.42em)
  show raw: set text(font: mono, size: 6.6pt)
  body
}

#let small(body) = text(size: 7.4pt, body)
#let tiny(body) = text(size: 6.7pt, body)
#let arrow(col) = (end: "stealth", fill: col, scale: 0.70)

#let unit(d, a, b, body, new: false, bg: none, c: none, w: 0.75pt) = {
  let fill_c = if bg != none { bg } else if new { accent.lighten(90%) } else { white }
  let stroke_c = if c != none { c } else if new { accent } else { ink }
  let bw = calc.max(0.4, b.at(0) - a.at(0) - 0.22) * 1cm
  d.rect(a, b, radius: 0.10, fill: fill_c, stroke: w + stroke_c)
  d.content(
    ((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2),
    anchor: "center",
    box(width: bw, align(center, body)),
  )
}
