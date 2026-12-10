// 标量 saxpy 循环的时空图：每个周期处理一个元素。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let m(c) = (end: ">", fill: c, scale: 0.6)
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8pt, fill: ink)
#canvas(length: 0.75cm, {
  import draw: *
  content((-0.2, 0.5), anchor: "east", [一个执行单元])
  for i in range(8) {
    rect((i * 1.1, 0), (i * 1.1 + 1.0, 1.0), fill: luma(225), stroke: 0.6pt + ink)
    content((i * 1.1 + 0.5, 0.5), text(size: 7pt)[#raw("i=" + str(i))])
  }
  line((0, -0.5), (9.0, -0.5), stroke: 0.9pt + ink, mark: m(ink))
  content((9.1, -0.5), anchor: "west", [时间])
  for i in (0, 8) { content((i * 1.1 + (if i == 0 { 0.5 } else { 0 }), -1.0), text(size: 7pt)[#(if i == 0 [第 0 个周期] else [第 8 个周期])]) }
  content((4.4, 1.7), [八个元素要用八个周期])
})
