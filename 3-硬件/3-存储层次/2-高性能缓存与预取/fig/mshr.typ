// 非阻塞缓存：MSHR 记录每次尚未完成的缺失。同一块的后续访问并入已有的表项，只有新的缺失才向下一级发出请求。
#import "common.typ": *
#show: base
#canvas(length: 0.75cm, {
  import draw: *
  let w = 1.2pt + accent
  let tag(p, n) = {
    circle(p, radius: 0.3, fill: accent, stroke: none)
    content(p, text(size: 6.5pt, fill: white, weight: "bold", n))
  }
  unit(draw, (0, 3.3), (3.4, 5.3), [处理器])
  unit(draw, (7, 3.3), (12, 5.3), [L1 缓存\ #small[查标记，命中则直接返回]])
  unit(draw, (17, 3.3), (20.4, 5.3), [L2 缓存\ #small[或主存]])
  // MSHR 表
  rect((6.4, -3.2), (12.6, 2.5), radius: 0.12, stroke: 1pt + accent, fill: accent.lighten(92%))
  content((9.5, 2.1), text(size: 7.5pt, fill: accent, weight: "bold")[MSHR（缺失状态保持寄存器）], anchor: "center")
  let cell(x0, x1, y, body, new: true) = {
    rect((x0, y), (x1, y + 0.8), stroke: 0.8pt + accent, fill: white)
    content(((x0 + x1) / 2, y + 0.4), small(body))
  }
  content((7.9, 1.0), small[块号], anchor: "south")
  content((10.9, 1.0), small[数据到达的时刻], anchor: "south")
  for (i, (b, t)) in (([块 X], [第 116 周期]), ([块 Y], [第 117 周期]), ([空闲], [])).enumerate() {
    let y = 0.0 - i * 1.0
    cell(7.0, 8.8, y, b)
    cell(8.8, 12.0, y, t)
  }
  // 访问
  line((3.4, 4.3), (7, 4.3), stroke: 1pt + ink, mark: arrow(ink))
  content((5.2, 4.05), small[依次访问 X、Y、X], anchor: "north", padding: 0.05)
  line((12, 4.3), (17, 4.3), stroke: w, mark: arrow(accent))
  content((14.5, 4.55), text(size: 6.5pt, fill: accent)[只为块 X 和块 Y 各发一次请求], anchor: "south", padding: 0.05)
  line((17.5, 3.3), (17.5, 0.9), (12.6, 0.9), stroke: (paint: accent, thickness: 1.2pt, dash: "dashed"), mark: arrow(accent))
  content((17.8, 2.1), text(size: 6.5pt, fill: accent)[数据返回], anchor: "west")
  line((8.5, 3.3), (8.5, 2.5), stroke: w, mark: arrow(accent)); tag((8.5, 2.9), [1])
  line((10.5, 2.5), (10.5, 3.3), stroke: w, mark: arrow(accent)); tag((10.5, 2.9), [2])
  content((8.1, 2.9), small[缺失时，分配一项], anchor: "east")
  content((10.9, 2.9), small[已有项时，并入], anchor: "west")
  content((9.5, -3.7), text(size: 6.5pt, fill: accent)[没有空闲项时，处理器停顿，直到最早的一次缺失完成], anchor: "north")
})
