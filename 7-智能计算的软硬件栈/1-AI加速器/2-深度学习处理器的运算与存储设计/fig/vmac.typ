// 第 1 步：向量乘加单元的流水线。16 个乘法器占一级，四级加法树把 16 个乘积归约成一个数，
// 最后一级把它累加到部分和寄存器上。级数与停顿由 ../code/d1.c 测得。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let ar = arrow(ink)
  // 流水级的分界线与名称
  for (x, name) in ((2.6, [乘法 1 级]), (6.2, [加法树 4 级]), (8.0, [累加 1 级])) {
    line((x, -0.2), (x, 3.5), stroke: (paint: luma(170), thickness: 0.6pt, dash: "dashed"))
    content((x - 0.1, 3.6), anchor: "south-east", small(name))
  }
  // 16 个乘法器，画出其中 4 个
  for i in range(4) {
    let y = 0.4 + i * 0.72
    line((0.1, y + 0.3), (1.5, y + 0.3), stroke: 0.7pt + ink, mark: ar)
    line((0.1, y + 0.14), (1.5, y + 0.14), stroke: 0.7pt + ink, mark: ar)
    unit(draw, (1.5, y), (2.2, y + 0.44), text(size: 6pt)[×], bg: accent.lighten(60%))
  }
  content((0.0, 1.7), anchor: "east", small[输入与权重\ 各 16 个])
  content((1.85, 1.6), anchor: "south", small[⋮])
  // 四级加法树，画出最后两级
  let add(x, y, body) = unit(draw, (x, y), (x + 0.6, y + 0.44), text(size: 6pt, body),
    bg: accent.lighten(60%))
  for i in range(2) {
    let y = 0.76 + i * 1.44
    line((2.2, y - 0.14), (3.4, y + 0.22), stroke: 0.7pt + ink)
    line((2.2, y + 0.58), (3.4, y + 0.22), stroke: 0.7pt + ink, mark: ar)
    add(3.4, y, [+])
  }
  line((4.0, 0.98), (5.0, 1.7), stroke: 0.7pt + ink)
  line((4.0, 2.42), (5.0, 1.7), stroke: 0.7pt + ink, mark: ar)
  add(5.0, 1.48, [+])
  content((4.3, 3.1), anchor: "south", small[16 个乘积要 4 级才归约成 1 个])
  // 累加器
  line((5.6, 1.7), (6.9, 1.7), stroke: 0.7pt + ink, mark: ar)
  unit(draw, (6.9, 1.28), (7.8, 2.12), text(size: 6pt)[+], bg: accent.lighten(60%))
  unit(draw, (8.6, 1.18), (10.0, 2.22), [部分和\ 寄存器], new: true)
  line((7.8, 1.7), (8.6, 1.7), stroke: 0.9pt + accent, mark: arrow(accent))
  line((9.3, 1.18), (9.3, 0.55), (7.35, 0.55), (7.35, 1.28), stroke: 0.9pt + accent,
    mark: arrow(accent))
  content((8.3, 0.43), anchor: "north", small(text(fill: accent)[下一条乘加指令要用它的值]))
  // 结论
  content((0.2, -0.5), anchor: "north-west", small[
    一条指令每拍都能发出，但它的结果 6 拍之后才回到部分和寄存器。连着累加同一个部分和时，
    单元每 6 拍才动一次，平均每拍只做 2.67 次乘加。])
})
