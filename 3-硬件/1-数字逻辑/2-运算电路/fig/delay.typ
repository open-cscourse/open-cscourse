// 行波进位加法器与分组先行进位加法器的最长路径逻辑级数，由 code/timing.py 的 depth 测得。
// 每一项是（位宽，行波进位的级数，先行进位的级数）；code/test.py 检查这里的数据与测得的一致。
#import "lib.typ": *
#import "@preview/cetz:0.5.3": canvas
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8pt, fill: ink)
#let rows = ((4, 12, 8), (8, 20, 12), (16, 36, 12), (32, 68, 16), (64, 132, 16))

#canvas(length: 0.75cm, {
  import draw: *
  let sc = 7.0 / 132       // 每一级门的高度
  let gw = 3.0             // 每组的宽度
  line((0, 0), (gw * 5 + 0.4, 0), stroke: 1pt + ink)
  line((0, 0), (0, 7.6), stroke: 1pt + ink)
  lab((-0.2, 7.6), [逻辑级数], col: ink, anchor: "south", size: 7.5pt)
  for t in (0, 30, 60, 90, 120) {
    line((-0.15, t * sc), (0, t * sc), stroke: 0.8pt + ink)
    lab((-0.2, t * sc), [#t], col: ink, anchor: "east", size: 7pt)
  }
  for (i, r) in rows.enumerate() {
    let x = 0.5 + gw * i
    rect((x, 0), (x + 1.0, r.at(1) * sc), fill: ink.lighten(35%), stroke: none)
    rect((x + 1.1, 0), (x + 2.1, r.at(2) * sc), fill: accent, stroke: none)
    lab((x + 0.5, r.at(1) * sc), [#r.at(1)], col: ink, anchor: "south", size: 7pt)
    lab((x + 1.6, r.at(2) * sc), [#r.at(2)], col: accent, anchor: "south", size: 7pt)
    lab((x + 1.05, -0.15), [#r.at(0) 位], col: ink, anchor: "north", size: 7.5pt)
  }
  rect((1.0, 6.8), (1.4, 7.2), fill: ink.lighten(35%), stroke: none); lab((1.5, 7.0), [行波进位], col: ink, size: 7.5pt)
  rect((4.2, 6.8), (4.6, 7.2), fill: accent, stroke: none); lab((4.7, 7.0), [分组先行进位], col: accent, size: 7.5pt)
})
