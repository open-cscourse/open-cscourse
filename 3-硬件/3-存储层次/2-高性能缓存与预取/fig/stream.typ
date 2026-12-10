// 流预取：连续两次缺失在相邻的块上，就分配一个流缓冲，预取后面的几个块；以后缺失的块正好在流缓冲头部时，从这里取走。
#import "common.typ": *
#show: base
#canvas(length: 0.75cm, {
  import draw: *
  let w = 1.2pt + accent
  let tag(p, n) = {
    circle(p, radius: 0.3, fill: accent, stroke: none)
    content(p, text(size: 6.5pt, fill: white, weight: "bold", n))
  }
  unit(draw, (0, 6.2), (4.4, 8.2), [最近的缺失\ #small[…，b-1，b]], new: true)
  content((0, 9.0), text(weight: "bold", fill: accent)[流缓冲（先进先出，深度 4）], anchor: "west")
  // 流缓冲：块 b+1 到 b+4
  for i in range(4) {
    rect((7.0 + i * 2.0, 6.4), (8.9 + i * 2.0, 7.4), stroke: 0.9pt + accent, fill: if i == 0 { accent.lighten(60%) } else { accent.lighten(85%) })
    content((7.95 + i * 2.0, 6.9), small[b+#(i + 1)])
  }
  content((7.95, 7.8), text(size: 6.5pt, fill: accent)[头部], anchor: "south")
  content((13.95, 7.8), text(size: 6.5pt, fill: accent)[尾部], anchor: "south")
  // 另一个空闲的流缓冲
  for i in range(4) { rect((7.0 + i * 2.0, 4.8), (8.9 + i * 2.0, 5.6), stroke: 0.7pt + ink, fill: white) }
  content((6.8, 5.2), small[另一个流缓冲], anchor: "east")
  // 连线
  line((4.4, 7.2), (7.0, 7.2), stroke: w, mark: arrow(accent)); tag((5.7, 7.2), [1])
  content((5.7, 6.6), text(size: 6.5pt, fill: accent)[b-1 与 b\ 相邻：分配流], anchor: "north")
  unit(draw, (7.0, 1.0), (11.4, 3.0), [L1 缓存])
  line((7.95, 6.4), (7.95, 3.0), stroke: w, mark: arrow(accent)); tag((7.95, 4.1), [2])
  content((8.3, 3.8), text(size: 6.5pt, fill: accent)[缺失的块恰是头部：\ 取走进入 L1], anchor: "west")
  unit(draw, (16.0, 1.0), (20.4, 3.0), [L2 缓存或主存])
  line((18.2, 3.0), (18.2, 6.0), (13.95, 6.0), (13.95, 6.35), stroke: w, mark: arrow(accent)); tag((18.2, 4.5), [3])
  content((18.5, 4.5), text(size: 6.5pt, fill: accent)[头部取走后，在尾部\ 补取下一块 b+5], anchor: "west")
  line((11.4, 2.0), (16.0, 2.0), stroke: 1pt + ink, mark: arrow(ink))
  content((13.7, 2.25), small[普通缺失], anchor: "south")
})
