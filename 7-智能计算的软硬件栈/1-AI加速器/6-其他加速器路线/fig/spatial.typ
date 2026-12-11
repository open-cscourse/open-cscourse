// 空间架构的控制器层次：同一段代码换一种调度与并行度，周期数怎样变化。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左：控制器树
  content((2.5, 4.9), strong(small[控制器树]))
  unit(draw, (1.1, 3.8), (3.9, 4.4), small[外层循环控制器])
  content((2.5, 3.65), anchor: "north", text(size: 5.5pt)[$T = 14912$，迭代 64 次])
  let kid(x0, x1, title, t) = {
    unit(draw, (x0, 2.3), (x1, 2.9), text(size: 5.5pt, title))
    content(((x0 + x1) / 2, 2.15), anchor: "north", text(size: 5.5pt)[$T = #t$])
  }
  kid(0.0, 1.5, [片外搬运], 70)
  kid(1.7, 3.3, [内层循环], 148)
  kid(3.5, 5.0, [求和], 7)
  line((2.5, 3.8), (2.5, 3.15), stroke: 0.7pt + ink)
  line((0.75, 3.15), (4.25, 3.15), stroke: 0.7pt + ink)
  for x in (0.75, 2.5, 4.25) { line((x, 3.15), (x, 2.9), stroke: 0.7pt + ink, mark: arrow(ink)) }
  // 中：两种调度的时间线
  let tx = 5.5
  content((tx + 1.8, 4.9), strong(small[两种调度]))
  let s = 0.0075
  let c0 = luma(225)
  let c1 = accent.lighten(70%)
  let c2 = luma(200)
  let seg(x, y, len, col, label) = {
    rect((x, y), (x + len * s, y + 0.34), radius: 0.03, fill: col, stroke: 0.4pt + ink)
    if label != none { content((x + len * s / 2, y + 0.17), text(size: 5pt, label)) }
  }
  content((tx, 4.4), anchor: "west", small[顺序])
  let x = tx
  for _ in range(2) {
    seg(x, 3.8, 70, c0, [搬运]); x += 70 * s
    seg(x, 3.8, 148, c1, [内层循环]); x += 148 * s
    seg(x, 3.8, 7, c2, none); x += 7 * s
  }
  content((tx, 3.3), anchor: "west", small[流水])
  for k in range(3) {
    seg(tx + k * 148 * s, 2.9, 70, c0, [搬运])
    seg(tx + k * 148 * s, 2.5, 148, c1, [内层循环])
    seg(tx + (k + 1) * 148 * s - 7 * s, 2.1, 7, c2, none)
  }
  line((tx, 1.95), (tx + 3.6, 1.95), stroke: 0.6pt + ink, mark: arrow(ink))
  content((tx + 3.6, 1.82), anchor: "north-east", text(size: 5pt)[时间])
})
