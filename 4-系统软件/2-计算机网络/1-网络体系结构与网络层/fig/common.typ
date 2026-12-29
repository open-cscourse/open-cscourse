#import "@preview/cetz:0.5.3": canvas, draw

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let warn = bad
#let grey = rgb("#E9ECEF")
#let sans = ("Fira Sans", "Noto Sans CJK SC")
#let mono = ("JetBrains Mono", "Noto Sans Mono CJK SC")

#let base(body) = {
  set page(width: auto, height: auto, margin: 6pt, fill: white)
  set text(font: sans, size: 8.5pt, fill: ink, lang: "zh", region: "cn")
  show raw: set text(font: mono, size: 7.2pt)
  body
}

#let small(body) = text(size: 7.6pt, body)
#let tiny(body) = text(size: 7.2pt, body)
#let arrow(col) = (end: "stealth", fill: col, scale: 0.68)

#let box(d, a, b, body, hi: false, err: false, muted: false, w: 0.8pt) = {
  let fill_c = if err { bad.lighten(91%) } else if hi { accent.lighten(90%) } else if muted { grey.lighten(35%) } else { white }
  let stroke_c = if err { bad } else if hi { accent } else { ink }
  d.rect(a, b, radius: 0.11, fill: fill_c, stroke: w + stroke_c)
  d.content(((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2), anchor: "center", align(center, body))
}
