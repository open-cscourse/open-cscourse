// 第 6 步：设备通过 DMA 直接读写主存，不经过处理器的缓存。蓝色是设备和它带来的两种不一致。
#import "common.typ": *
#show: base
#canvas(length: 0.75cm, {
  import draw: *
  let w = 1.2pt + accent
  let tag(p, n) = {
    circle(p, radius: 0.3, fill: accent, stroke: none)
    content(p, text(size: 6.5pt, fill: white, weight: "bold", n))
  }
  let cell(x, y, body, new: false) = {
    rect((x, y), (x + 5, y + 1), stroke: 0.8pt + if new { accent } else { ink }, fill: if new { accent.lighten(80%) } else { white })
    content((x + 2.5, y + 0.5), small(body))
  }
  // 处理器与缓存
  rect((0, 4), (7, 9.5), radius: 0.12, stroke: 1pt + ink, fill: grey)
  content((3.5, 9.0), [处理器的缓存])
  cell(1, 6.6, [块 A（脏，已被处理器改过）])
  cell(1, 5.0, [块 B（有效副本）])
  // 主存
  rect((11, 4), (18, 9.5), radius: 0.12, stroke: 1pt + ink, fill: grey)
  content((14.5, 9.0), [主存])
  cell(12, 6.6, [块 A（旧数据）])
  cell(12, 5.0, [块 B])
  // 设备
  unit(draw, (22, 4), (29, 9.5), [设备\ （磁盘、网卡等）\ 带 DMA 引擎], new: true)
  line((7, 7.1), (11, 7.1), stroke: 0.9pt + ink, mark: arrow(ink))
  line((11, 5.5), (7, 5.5), stroke: 0.9pt + ink, mark: arrow(ink))
  content((9, 7.5), small[处理器的读写], anchor: "south")
  // DMA 读写主存，不经过缓存
  line((22, 8.2), (18, 8.2), stroke: w, mark: arrow(accent)); tag((20, 8.2), [1])
  line((18, 5.6), (22, 5.6), stroke: w, mark: arrow(accent)); tag((20, 5.6), [2])
  content((20, 8.7), text(size: 6.5pt, fill: accent)[DMA 写块 B], anchor: "south")
  content((20, 4.9), text(size: 6.5pt, fill: accent)[DMA 读块 A], anchor: "north")
  // 说明
  tag((0.6, 2.4), [1]); tag((0.6, 1.2), [2])
  content((1.2, 2.4), text(size: 6.5pt, fill: accent)[设备把新数据写进主存的块 B，处理器缓存里的块 B 成了旧数据，处理器之后读到的是旧数据。], anchor: "west")
  content((1.2, 1.2), text(size: 6.5pt, fill: accent)[设备读主存的块 A，最新的内容还留在处理器的缓存里，设备读到的是旧数据。], anchor: "west")
})
