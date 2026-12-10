// 第 0 步：没有缓存，每次访存都要等主存。
#import "common.typ": *
#show: base
#canvas(length: 0.75cm, {
  import draw: *
  unit(draw, (0, 0), (3, 2), [处理器], new: true)
  unit(draw, (8, 0), (11.4, 2), [主存（DRAM）], new: true)
  line((3, 1.5), (8, 1.5), stroke: 1.6pt + accent, mark: arrow(accent))
  line((8, 0.5), (3, 0.5), stroke: 1.6pt + accent, mark: arrow(accent))
  content((5.5, 1.5), text(size: 6.5pt, fill: accent)[地址], anchor: "south", padding: 0.08)
  content((5.5, 0.5), text(size: 6.5pt, fill: accent)[数据], anchor: "north", padding: 0.08)
  content((5.5, -1.1), text(fill: accent)[每次访存都等待 100 个周期])
})
