// 受害者缓存：L1 换出的块放进一个很小的全相联缓冲；L1 缺失时先查它，命中就与 L1 里要被替换的行对调。
#import "common.typ": *
#show: base
#canvas(length: 0.75cm, {
  import draw: *
  let w = 1.2pt + accent
  let tag(p, n) = {
    circle(p, radius: 0.3, fill: accent, stroke: none)
    content(p, text(size: 6.5pt, fill: white, weight: "bold", n))
  }
  unit(draw, (0, 3.2), (3.4, 5.2), [处理器])
  unit(draw, (6.4, 1.6), (11.6, 6.8), [])
  content((9, 6.3), [直接映射 L1], anchor: "center")
  unit(draw, (17, 3.2), (20.4, 5.2), [L2 缓存])
  // 受害者缓存：4 项，全相联
  rect((6.4, -4.2), (11.6, -0.4), radius: 0.12, stroke: 1pt + accent, fill: accent.lighten(92%))
  content((9, -0.8), text(size: 7.5pt, fill: accent, weight: "bold")[受害者缓存（全相联，4 项）], anchor: "center")
  for i in range(4) {
    let y = -1.2 - (i + 1) * 0.6 - 0.05
    rect((7.0, y), (11.0, y + 0.5), stroke: 0.7pt + accent, fill: white)
    content((9.0, y + 0.25), small[块号与数据])
  }
  line((3.4, 4.2), (6.4, 4.2), stroke: 1pt + ink, mark: arrow(ink))
  line((11.6, 4.2), (17, 4.2), stroke: 1pt + ink, mark: arrow(ink))
  content((14.3, 4.45), small[两处都缺失时才访问], anchor: "south")
  // 换出：L1 -> 受害者缓存；缺失时对调
  line((7.7, 1.6), (7.7, -0.4), stroke: w, mark: arrow(accent)); tag((7.7, 0.6), [1])
  line((10.3, -0.4), (10.3, 1.6), stroke: w, mark: arrow(accent)); tag((10.3, 0.6), [2])
  content((7.3, 0.6), small[被换出的块], anchor: "east")
  content((10.8, 0.6), small[缺失时查找，命中则对调], anchor: "west")
  // L1 行示意
  for i in range(3) {
    rect((7.0, 4.7 - i * 0.7), (11.0, 5.2 - i * 0.7), stroke: 0.7pt + ink, fill: white)
  }
  content((9, 2.5), small[每个块只有一个位置])
})
