// 第 8 步：存储缓冲。写先进入存储缓冲，读可以越过它直接读缓存。
#import "common.typ": *
#show: base
#canvas(length: 0.75cm, {
  import draw: *
  let w = 1.2pt + accent
  unit(draw, (0, 5.0), (8.4, 6.6), [核])
  unit(draw, (0, 1.4), (3.4, 3.4), [存储缓冲\ 先进先出], new: true)
  unit(draw, (5.0, 1.4), (8.4, 3.4), [缓存])
  line((1.7, 5.0), (1.7, 3.4), stroke: w, mark: arrow(accent))
  content((1.9, 4.2), text(size: 6.5pt, fill: accent)[写], anchor: "west")
  line((3.4, 2.4), (5.0, 2.4), stroke: w, mark: arrow(accent))
  content((4.2, 2.8), text(size: 6.5pt, fill: accent)[排空], anchor: "south")
  line((6.7, 5.0), (6.7, 3.4), stroke: 1pt + ink, mark: arrow(ink))
  content((6.5, 4.2), small[读], anchor: "east")
})
