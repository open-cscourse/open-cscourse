#import "@preview/cetz:0.5.3"

#let accent = rgb("#0B7285")
#let accent_light = rgb("#E3F2F5")
#let accent_mid = rgb("#99D5DF")
#let ink = rgb("#1F2D3A")
#let muted = rgb("#64748B")
#let bad = rgb("#C92A2A")
#let bad_light = rgb("#FDECEC")
#let good = rgb("#2B8A3E")
#let good_light = rgb("#EBFBEE")
#let panel = rgb("#F8FAFC")
#let border = rgb("#CBD5E1")

#let fig_page(body) = {
  set page(width: auto, height: auto, margin: 6pt, fill: white)
  set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)
  body
}
