// 三种驻留数据流：留在运算阵列里的是哪一个张量。虚线箭头表示换一块数据时才发生的装入。
// 下面的片外访存量是同一个卷积层在同样大小的分块下测得的。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let g = 0.44
  let dash(d) = if d { (paint: accent, thickness: 0.7pt, dash: "dashed") } else { 0.7pt + ink }
  let head(d) = if d { arrow(accent) } else { arrow(ink) }
  let array(x0, mark_, top, left_, bottom) = {
    for r in range(4) {
      for c in range(4) {
        rect((x0 + c * g, 1.8 + r * g), (x0 + c * g + g - 0.07, 1.8 + r * g + g - 0.07),
          fill: accent.lighten(65%), stroke: 0.5pt + accent.darken(10%))
        content((x0 + c * g + (g - 0.07) / 2, 1.8 + r * g + (g - 0.07) / 2), text(size: 5pt, mark_))
      }
    }
    for c in range(4) {                      // 从上方流入
      line((x0 + 0.19 + c * g, 4.05), (x0 + 0.19 + c * g, 3.6),
        stroke: dash(top.at(1)), mark: head(top.at(1)))
    }
    content((x0 + 0.78, 4.15), anchor: "south",
      text(size: 6pt, if top.at(1) { text(fill: accent, top.at(0)) } else { top.at(0) }))
    for r in range(4) {                      // 从左侧流入
      line((x0 - 0.72, 1.99 + r * g), (x0 - 0.05, 1.99 + r * g),
        stroke: dash(left_.at(1)), mark: head(left_.at(1)))
    }
    content((x0 - 0.8, 2.6), anchor: "east",
      text(size: 6pt, if left_.at(1) { text(fill: accent, left_.at(0)) } else { left_.at(0) }))
    for c in range(4) {                      // 向下流出
      line((x0 + 0.19 + c * g, 1.75), (x0 + 0.19 + c * g, 1.35), stroke: 0.7pt + ink,
        mark: arrow(ink))
    }
    content((x0 + 0.78, 1.28), anchor: "north", text(size: 6pt, bottom))
  }
  let caption(x, title_, lines) = {
    content((x, 4.75), anchor: "south", strong(small(title_)))
    for (i, t) in lines.enumerate() { content((x, 0.75 - i * 0.38), text(size: 6pt, t)) }
  }
  array(1.5, [w], ([换块时装入权重], true), ([输入], false), [部分和])
  caption(2.28, [权重驻留], ([权重不动，输入流过], [片外 100 万字节，强度 7.2]))
  array(6.3, [Σ], ([权重], false), ([输入], false), [算完的输出])
  caption(7.08, [输出驻留], ([部分和留在阵列里累加], [片外 51 万字节，强度 14.2]))
  array(11.1, [x], ([权重], false), ([换块时装入输入], true), [部分和])
  caption(11.88, [输入驻留], ([输入不动，权重流过], [片外 98 万字节，强度 7.4]))
})
