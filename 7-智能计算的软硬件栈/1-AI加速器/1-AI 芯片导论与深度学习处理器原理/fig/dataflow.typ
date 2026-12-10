// 三种驻留数据流：留在运算阵列里的是哪一个张量。虚线箭头表示换一块数据时才发生的装入。
// 下方的片外访存量由 ../code/s5.c 在同样的分块下测得。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let dash(d) = if d { (paint: accent, thickness: 0.8pt, dash: "dashed") } else { 0.8pt + ink }
  let head(d) = if d { arrow(accent) } else { arrow(ink) }
  // 画一个 4×4 的运算阵列，驻留的张量用蓝色填充并写上记号
  let array(x0, mark_, top, left_, bottom) = {
    for r in range(4) {
      for c in range(4) {
        rect((x0 + c * 0.62, 1.6 + r * 0.62), (x0 + c * 0.62 + 0.52, 1.6 + r * 0.62 + 0.52),
          fill: accent.lighten(65%), stroke: 0.6pt + accent.darken(10%))
        content((x0 + c * 0.62 + 0.26, 1.6 + r * 0.62 + 0.26), text(size: 5.5pt, mark_))
      }
    }
    for c in range(4) {                      // 从上方流入
      line((x0 + 0.26 + c * 0.62, 4.55), (x0 + 0.26 + c * 0.62, 4.15),
        stroke: dash(top.at(1)), mark: head(top.at(1)))
    }
    content((x0 + 1.2, 4.67), anchor: "south",
      small(if top.at(1) { text(fill: accent, top.at(0)) } else { top.at(0) }))
    for r in range(4) {                      // 从左侧流入
      line((x0 - 0.8, 1.86 + r * 0.62), (x0 - 0.05, 1.86 + r * 0.62),
        stroke: dash(left_.at(1)), mark: head(left_.at(1)))
    }
    content((x0 - 0.9, 2.8), anchor: "east",
      small(if left_.at(1) { text(fill: accent, left_.at(0)) } else { left_.at(0) }))
    for c in range(4) {                      // 向下流出
      line((x0 + 0.26 + c * 0.62, 1.55), (x0 + 0.26 + c * 0.62, 1.05), stroke: 0.8pt + ink,
        mark: arrow(ink))
    }
    content((x0 + 1.2, 0.95), anchor: "north", small(bottom))
  }
  let caption(x, title_, lines) = {
    content((x, 5.5), anchor: "south", strong(small(title_)))
    for (i, t) in lines.enumerate() { content((x, 0.25 - i * 0.4), small(t)) }
  }
  array(2.4, [w], ([换块时装入权重], true), ([输入], false), [部分和])
  caption(3.6, [权重驻留], ([权重装好后不动，输入流过阵列，部分和逐级向下累加],
    [片外访存 1 001 472 字节，算术强度 7.2]))
  array(9.0, [Σ], ([权重], false), ([输入], false), [算完的输出])
  caption(10.2, [输出驻留], ([部分和留在阵列里累加，权重与输入都流过],
    [片外访存 509 952 字节，算术强度 14.2]))
  array(15.6, [x], ([权重], false), ([换块时装入输入], true), [部分和])
  caption(16.8, [输入驻留], ([输入留在阵列里，权重流过，部分和向下累加],
    [片外访存 980 992 字节，算术强度 7.4]))
})
