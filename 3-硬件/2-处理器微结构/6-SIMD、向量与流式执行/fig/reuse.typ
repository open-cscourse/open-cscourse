// 矩阵乘法中的数据复用：计算 C[1][2] 要读 A 的第 1 行和 B 的第 2 列。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let m(c) = (end: ">", fill: c, scale: 0.6)
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8pt, fill: ink)
#canvas(length: 0.75cm, {
  import draw: *
  let mat(x0, name, hlrow: none, hlcol: none, one: none) = {
    for i in range(4) { for j in range(4) {
      let on = (hlrow != none and i == hlrow) or (hlcol != none and j == hlcol) or (one != none and (i, j) == one)
      rect((x0 + j * 0.9, -i * 0.9), (x0 + j * 0.9 + 0.8, -i * 0.9 + 0.8), stroke: 0.6pt + (if on { accent } else { ink }),
           fill: if on { accent.lighten(55%) } else { luma(235) })
    } }
    content((x0 + 1.75, 1.3), name)
  }
  mat(0, [A], hlrow: 1)
  content((4.1, -1.35), [×])
  mat(4.6, [B], hlcol: 2)
  content((8.7, -1.35), [得到])
  mat(9.2, [C], one: (1, 2))
  content((6.0, -4.6), [A 的每个元素要参与 4 次乘法，B 的每个元素也一样])
  content((6.0, -5.3), [一共 128 次读取，却只有 32 个不同的数据])
})
