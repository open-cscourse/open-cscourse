// 8×8 的 double 矩阵按行优先存放，每一行恰好是一个 64 字节的块。两种遍历顺序。
#import "common.typ": *
#show: base
#let grid(ox, title, vertical, note) = {
  import draw: *
  group({
    translate((ox, 0))
    let s = 0.7
    for i in range(8) {
      for j in range(8) {
        rect((j * s, -i * s), ((j + 1) * s, -(i + 1) * s), stroke: 0.4pt + luma(170),
          fill: if calc.even(i) { grey } else { white })
      }
      content((-0.2, -(i + 0.5) * s), small[块 #i], anchor: "east")
    }
    rect((0, 0), (8 * s, -8 * s), stroke: 1pt + ink)
    let a = (end: ">", fill: accent, scale: 0.7)
    if vertical {
      for j in (0, 1, 7) { line(((j + 0.5) * s, -0.2 * s), ((j + 0.5) * s, -7.8 * s), stroke: 1.3pt + accent, mark: a) }
      content((2.5 * s + 0.3, -4 * s), text(fill: accent, size: 9pt)[⋯])
    } else {
      for i in (0, 1, 7) { line((0.2 * s, -(i + 0.5) * s), (7.8 * s, -(i + 0.5) * s), stroke: 1.3pt + accent, mark: a) }
      content((4 * s, -(3.5) * s - 0.1), text(fill: accent, size: 9pt)[⋮])
    }
    content((4 * s, 0.5), text(weight: "bold", title), anchor: "south")
    content((4 * s, -8 * s - 0.3), small(note), anchor: "north")
  })
}
#canvas(length: 0.75cm, {
  grid(0, [行优先遍历：沿着一行走], false, [每个块连续用 8 次，缺失率 1/8])
  grid(9.5, [列优先遍历：沿着一列走], true, [每次访问都落在另一个块，8 个块来回使用])
})
