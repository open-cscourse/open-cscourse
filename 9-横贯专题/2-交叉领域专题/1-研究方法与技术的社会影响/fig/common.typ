// 9.2.1 研究方法与技术的社会影响配图公共样式。
#import "@preview/cetz:0.5.3": canvas, draw

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let warn = rgb("#C92A2A")
#let safe = rgb("#2B8A3E")
#let gold = rgb("#D97706")
#let purple = rgb("#6741D9")
#let grey = rgb("#E9ECEF")
#let sans = ("Fira Sans", "Noto Sans CJK SC")
#let mono = ("JetBrains Mono", "Noto Sans Mono CJK SC")

#let base(body) = {
  set page(width: auto, height: auto, margin: 4pt, fill: none)
  set text(font: sans, size: 8.5pt, fill: ink, lang: "zh", region: "cn")
  show raw: set text(font: mono, size: 6.7pt)
  body
}

#let small(body) = text(size: 7.6pt, body)
#let tiny(body) = text(size: 6.9pt, body)
#let arrow(col) = (end: "stealth", fill: col, scale: 0.72)

#let unit(d, a, b, body, new: false, bg: none, c: none, w: 0.8pt) = {
  let fill_c = if bg != none { bg } else if new { accent.lighten(90%) } else { white }
  let stroke_c = if c != none { c } else if new { accent } else { ink }
  let bw_cm = (b.at(0) - a.at(0) - 0.18) * 1cm
  d.rect(a, b, radius: 0.10, fill: fill_c, stroke: w + stroke_c)
  d.content(
    ((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2),
    anchor: "center",
    box(width: bw_cm, align(center)[#set par(leading: 0.42em); #body]),
  )
}
