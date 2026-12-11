// 第 3 步：片上便笺分成输入、权重、输出三块，蓝色是这一步新加入的部分。
// 一块数据的字节数与周期数由 ../code/d3.c 在输出驻留的映射下测得。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let ar = arrow(ink)
  let ab = arrow(accent)
  unit(draw, (0, 1.4), (1.5, 3.6), [片外\ 主存])
  unit(draw, (2.4, 2.0), (3.7, 3.0), [搬运\ 引擎], new: true)
  line((1.5, 2.5), (2.4, 2.5), stroke: 1pt + accent, mark: (start: ">", end: ">", fill: accent,
    scale: 0.6))
  content((1.95, 2.35), anchor: "north", small(text(fill: accent)[16 字节\ 每周期]))
  // 三块便笺
  unit(draw, (4.5, 3.5), (6.9, 4.5), [权重便笺 64 KiB\ 一块 18432 字节], new: true)
  unit(draw, (4.5, 2.0), (6.9, 3.0), [输入便笺 64 KiB\ 一块 32768 字节], new: true)
  unit(draw, (4.5, 0.5), (6.9, 1.5), [输出便笺 32 KiB\ 一块 12544 字节], new: true)
  for y in (4.0, 2.5, 1.0) {
    line((3.05, 3.0), (3.05, y), (4.5, y), stroke: 1pt + accent, mark: ab)
  }
  line((3.05, 2.0), (3.05, 1.0), stroke: 1pt + accent)
  // 阵列
  for r in range(4) {
    for c in range(4) {
      rect((8.4 + c * 0.6, 1.6 + r * 0.6), (8.4 + c * 0.6 + 0.5, 1.6 + r * 0.6 + 0.5),
        fill: accent.lighten(86%), stroke: 0.6pt + accent.darken(10%))
    }
  }
  content((10.95, 2.8), anchor: "west", small[16×16\ 脉动阵列])
  line((6.9, 4.2), (9.3, 4.2), (9.3, 3.95), stroke: 0.9pt + ink, mark: ar)
  line((6.9, 2.5), (8.4, 2.5), stroke: 0.9pt + ink, mark: ar)
  line((9.5, 1.6), (9.5, 1.0), (6.9, 1.0), stroke: 0.9pt + ink, mark: ar)
  content((7.65, 2.72), anchor: "south", small[64 字节每周期])
  content((7.9, 0.9), anchor: "north", small[算完的一块输出])
  content((8.0, 4.35), anchor: "south", small[每拍一行权重])
})
