// 对 8×8 的 double 矩阵做行优先和列优先遍历时，访存地址随时间的变化。
// 矩阵共 512 字节，恰好占 8 个 64 字节的块，每一行是一个块。
#import "common.typ": *
#show: base
#let panel(ox, title, pts) = {
  import draw: *
  let sx = 7.0 / 64          // 横轴：第几次访存
  let sy = 7.0 / 512         // 纵轴：地址
  group({
    translate((ox, 0))
    for b in range(0, 9) { line((0, b * 64 * sy), (7.0, b * 64 * sy), stroke: 0.4pt + luma(200)) }
    for b in range(0, 8) { content((-0.15, (b + 0.5) * 64 * sy), small[块 #b], anchor: "east") }
    line((0, 0), (7.4, 0), stroke: 0.9pt + ink, mark: arrow(ink))
    line((0, 0), (0, 7.4), stroke: 0.9pt + ink, mark: arrow(ink))
    let prev = none
    for (t, a) in pts {
      let p = ((t + 0.5) * sx, (a + 4) * sy)
      if prev != none { line(prev, p, stroke: 0.4pt + accent.lighten(40%)) }
      prev = p
    }
    for (t, a) in pts { circle(((t + 0.5) * sx, (a + 4) * sy), radius: 0.09, fill: accent, stroke: none) }
    content((3.5, -0.2), small[访存的次序（共 64 次）], anchor: "north")
    content((3.5, 7.9), text(weight: "bold", title))
  })
}
#canvas(length: 0.62cm, {
  let n = 8
  let rows = range(n * n).map(t => (t, t * 8))
  let cols = range(n * n).map(t => (t, (calc.rem(t, n) * n + calc.quo(t, n)) * 8))
  panel(0, [行优先遍历：连续 8 次落在同一个块里], rows)
  panel(10.5, [列优先遍历：每次换一个块], cols)
})
