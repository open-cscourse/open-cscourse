// 输出驻留脉动阵列：A 从左边、B 从上边错开送入，C 的每个元素累加在一个处理单元里。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let m(c) = (end: ">", fill: c, scale: 0.6)
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8pt, fill: ink)
#canvas(length: 0.75cm, {
  import draw: *
  let p = 2.2
  for i in range(4) { for j in range(4) {
    rect((j * p, -i * p), (j * p + 1.5, -i * p + 1.5), radius: 0.1, stroke: 1pt + accent, fill: accent.lighten(90%))
    content((j * p + 0.75, -i * p + 0.75), text(size: 6.5pt)[#raw("c" + str(i) + str(j))])
    // A 向右，B 向下
    line((j * p - 0.65, -i * p + 0.75), (j * p, -i * p + 0.75), stroke: 0.8pt + accent, mark: m(accent))
    line((j * p + 0.75, -i * p + 2.15), (j * p + 0.75, -i * p + 1.5), stroke: 0.8pt + accent, mark: m(accent))
  } }
  for i in range(4) {
    content((-0.75, -i * p + 0.75), anchor: "east", text(size: 7pt)[A 的第 #i 行])
    content((-0.75, -i * p + 0.25), anchor: "east", text(size: 6pt, fill: gray.darken(30%))[晚 #i 拍])
  }
  for j in range(4) {
    content((j * p + 0.75, 3.2), text(size: 7pt)[B 的第 #j 列])
    content((j * p + 0.75, 2.7), text(size: 6pt, fill: gray.darken(30%))[晚 #j 拍])
  }
  content((4.4, -8.2), text(size: 7pt)[每个处理单元每拍把收到的 a 与 b 相乘并累加到自己的 c，再把 a 右传、b 下传])
})
