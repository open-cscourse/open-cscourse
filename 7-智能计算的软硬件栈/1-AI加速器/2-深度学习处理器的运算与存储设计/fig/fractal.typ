// 分形结构的深度学习处理器：每一层都由同样的四个部件加上若干个下一层的节点构成。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左：三层嵌套，核、簇、芯片
  rect((0.2, 0.3), (7.6, 4.6), stroke: 1.1pt + ink, radius: 0.14)
  content((0.4, 4.4), anchor: "north-west", small[芯片])
  for (i, j) in ((0, 0), (1, 0), (0, 1), (1, 1)) {
    let x = 0.7 + i * 3.5
    let y = 0.7 + j * 1.85
    rect((x, y), (x + 3.1, y + 1.6), stroke: 0.9pt + accent, radius: 0.12,
      fill: accent.lighten(95%))
    content((x + 0.15, y + 1.45), anchor: "north-west", text(size: 6pt, fill: accent.darken(20%))[簇])
    for k in range(4) {
      rect((x + 0.75 + k * 0.56, y + 0.3), (x + 0.75 + k * 0.56 + 0.46, y + 0.76),
        fill: accent.lighten(70%), stroke: 0.5pt + accent.darken(10%))
      content((x + 0.98 + k * 0.56, y + 0.53), text(size: 5pt)[核])
    }
  }
  // 右：每一层节点的结构都一样
  let px = 8.6
  rect((px, 0.9), (px + 4.4, 4.2), stroke: 1.1pt + accent, radius: 0.14)
  content((px + 2.2, 4.35), anchor: "south", strong(small[每一层节点的结构都一样]))
  let cell(x, y, w, h, body) = unit(draw, (x, y), (x + w, y + h), small(body), new: true)
  cell(px + 0.25, 3.3, 1.9, 0.7, [局部存储器])
  cell(px + 2.25, 3.3, 1.9, 0.7, [局部控制器])
  cell(px + 0.25, 2.4, 1.9, 0.7, [局部运算器])
  cell(px + 2.25, 2.4, 1.9, 0.7, [局部搬运引擎])
  for k in range(4) {
    rect((px + 0.3 + k * 1.05, 1.2), (px + 0.3 + k * 1.05 + 0.85, 1.9), fill: luma(235),
      stroke: 0.6pt + ink, radius: 0.08)
    content((px + 0.72 + k * 1.05, 1.55), text(size: 5.5pt)[下一层\ 的节点])
  }
  line((px + 2.2, 2.4), (px + 2.2, 1.95), stroke: 0.8pt + ink)
  line((px + 0.72, 1.95), (px + 3.87, 1.95), stroke: 0.8pt + ink)
  for k in range(4) {
    line((px + 0.72 + k * 1.05, 1.95), (px + 0.72 + k * 1.05, 1.9), stroke: 0.8pt + ink,
      mark: arrow(ink))
  }
})
