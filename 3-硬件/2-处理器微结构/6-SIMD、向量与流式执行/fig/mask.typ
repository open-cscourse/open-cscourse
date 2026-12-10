// 掩码与收集：被掩码屏蔽的元素保持原值，收集按索引向量从内存取数。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let m(c) = (end: ">", fill: c, scale: 0.6)
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8pt, fill: ink)
#canvas(length: 0.75cm, {
  import draw: *
  let row(y, name, vals, hl: (), fill: luma(235)) = {
    content((-0.3, y + 0.4), anchor: "east", raw(name))
    for (i, s) in vals.enumerate() {
      let on = i in hl
      rect((i * 1.1, y), (i * 1.1 + 1.0, y + 0.8), stroke: 0.6pt + (if on { accent } else { ink }),
           fill: if on { accent.lighten(70%) } else { fill })
      content((i * 1.1 + 0.5, y + 0.4), text(size: 7pt, s))
    }
  }
  let xs = ("3", "-1", "4", "-1", "5", "-9")
  row(7.6, "x", xs)
  row(6.2, "掩码", ("1", "0", "1", "0", "1", "0"), hl: (0, 2, 4))
  row(4.8, "y 原值", ("1", "1", "1", "1", "1", "1"))
  row(3.4, "y 新值", ("7", "1", "9", "1", "11", "1"), hl: (0, 2, 4))
  content((3.3, 8.7), [掩码为 1 的元素才被更新])
  // 收集
  content((3.3, 2.3), [收集：v0 的第 i 个元素取自 x[idx[i]]])
  let idx = (3, 0, 4, 1)
  row(0.2, "idx", idx.map(str), hl: (0, 1, 2, 3))
  for (i, t) in idx.enumerate() {
    line((i * 1.1 + 0.5, 0.2), (t * 1.1 + 0.5, -1.6), stroke: 0.6pt + accent, mark: m(accent))
  }
  for k in range(5) {
    rect((k * 1.1, -2.4), (k * 1.1 + 1.0, -1.6), stroke: 0.6pt + ink, fill: luma(235))
    content((k * 1.1 + 0.5, -2.0), text(size: 7pt)[x[#k]])
  }
})
