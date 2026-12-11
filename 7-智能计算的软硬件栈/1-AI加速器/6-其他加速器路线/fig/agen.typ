// 流接口里的地址发生器：一个基址加上各维的长度与步长，就展开成一条地址流。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  content((3.0, 5.05), strong(small[流接口里的地址发生器]))
  unit(draw, (0, 3.5), (1.9, 4.6), text(size: 5.5pt)[基址\ 各维长度\ 各维步长])
  unit(draw, (2.3, 3.5), (4.1, 4.6), text(size: 5.5pt)[地址发生器\ 最多五维], new: true)
  line((1.9, 4.05), (2.3, 4.05), stroke: 0.8pt + ink, mark: arrow(ink))
  for k in range(4) {
    rect((4.5 + k * 0.42, 3.85), (4.5 + k * 0.42 + 0.36, 4.25),
      fill: accent.lighten(70%), stroke: 0.5pt + accent)
  }
  content((6.22, 4.05), anchor: "west", text(size: 5.5pt)[…])
  line((4.1, 4.05), (4.5, 4.05), stroke: 0.8pt + accent, mark: arrow(accent))
  content((5.35, 3.7), anchor: "north", text(size: 5.5pt)[地址流])
  let gx = 0.6
  let gy = 1.0
  let g = 0.42
  for r in range(5) {
    for c in range(8) {
      let inside = r >= 1 and r <= 3 and c >= 2 and c <= 5
      rect((gx + c * g, gy + (4 - r) * g), (gx + c * g + g - 0.04, gy + (4 - r) * g + g - 0.04),
        fill: if inside { accent.lighten(70%) } else { luma(240) },
        stroke: 0.4pt + if inside { accent } else { luma(180) })
    }
  }
  for r in range(3) {
    line((gx + 2 * g + 0.17, gy + (3 - r) * g + 0.17), (gx + 5 * g + 0.21, gy + (3 - r) * g + 0.17),
      stroke: 0.9pt + accent.darken(15%), mark: arrow(accent.darken(15%)))
  }
  content((gx + 8 * g + 0.2, gy + 2.5 * g), anchor: "west",
    text(size: 5.5pt)[每行取四个，走三行])
  content((gx - 0.15, gy + 2 * g), anchor: "east", text(size: 5.5pt)[张量])
})
