// 同一个 16×16 的图形，逐点画与整字写屏的差别。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let s = 0.13
  // 一个 16×16 的小图形，方框加一条对角线再加一个点，正好 75 个黑格
  let on(r, c) = (r == 0 or r == 15 or c == 0 or c == 15 or r == c or (r == 8 and c == 7))
  for r in range(16) {
    for c in range(16) {
      rect((c * s, -r * s), ((c + 1) * s, -(r + 1) * s), stroke: 0.2pt + luma(180),
        fill: if on(r, c) { ink } else { white })
    }
  }
  content((16 * s / 2, 0.15), anchor: "south", small[一个 16×16 的图形])

  // 左：逐点画。右：按行整字写
  content((16 * s / 2, -16 * s - 0.15), anchor: "north",
    small[75 次 #mono("Screen.drawPixel")])

  let bx = 3.4
  for r in range(16) {
    rect((bx, -r * s), (bx + 16 * s, -(r + 1) * s), stroke: 0.4pt + accent,
      fill: accent.lighten(88%))
  }
  content((bx + 16 * s / 2, 0.15), anchor: "south", small(text(fill: accent)[每行正好一个字]))
  content((bx + 16 * s / 2, -16 * s - 0.15), anchor: "north",
    small(text(fill: accent)[16 次 #mono("Memory.poke")]))
})
