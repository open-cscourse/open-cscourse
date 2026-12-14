// 广播由步长置零实现。一行 4 个元素的张量，把第 0 维的步长改成 0 之后被看成 3 行，
// 三行读的是缓冲区里同一个 4 元素的区间，按元素加法因此不必先把那一行复制三份。
#import "common.typ": *
#show: base
#let w = 0.52
#let h = 0.42
#canvas(length: 1cm, {
  import draw: *
  let grid-at(x0, y0, rows, cols, st0, st1, off, hi) = {
    for i in range(rows) {
      for j in range(cols) {
        cell(draw, x0 + j * w, y0 - (i + 1) * h, w, h,
          str(off + i * st0 + j * st1), if hi { accent.lighten(80%) } else { white })
      }
    }
  }
  // 左：3×4 的张量
  content((0, 3.3), anchor: "west", small[张量 a，形状 3×4])
  content((0, 3.05), anchor: "west", tiny[步长 (4, 1)])
  grid-at(0, 2.9, 3, 4, 4, 1, 0, false)
  content((2 * w, 1.5), anchor: "north", tiny[缓冲区 12 个元素])

  content((2.4, 2.1), anchor: "center", text(size: 11pt)[+])

  // 中：一行，以及把它广播成 3 行之后的视图
  content((2.9, 3.3), anchor: "west", small[张量 r，形状 1×4])
  content((2.9, 3.05), anchor: "west", tiny[步长 (4, 1)])
  for j in range(4) { cell(draw, 2.9 + j * w, 2.9 - h, w, h, str(j), grey) }
  content((2.9 + 2 * w, 2.9 - h - 0.08), anchor: "north", tiny[缓冲区只有 4 个元素])

  content((5.9, 3.3), anchor: "west", small(text(fill: accent)[广播后的视图，形状 3×4]))
  content((5.9, 3.05), anchor: "west", tiny(text(fill: accent)[步长 (0, 1)，第 0 维置零]))
  grid-at(5.9, 2.9, 3, 4, 0, 1, 0, true)
  line((5.15, 2.27), (5.8, 2.27), stroke: 0.9pt + accent, mark: arrow(accent))

  content((8.3, 2.1), anchor: "center", text(size: 11pt)[=])
  content((8.7, 3.3), anchor: "west", small[结果 c，形状 3×4])
  content((8.7, 3.05), anchor: "west", tiny[步长 (4, 1)，新开的缓冲区])
  grid-at(8.7, 2.9, 3, 4, 4, 1, 0, false)

})
