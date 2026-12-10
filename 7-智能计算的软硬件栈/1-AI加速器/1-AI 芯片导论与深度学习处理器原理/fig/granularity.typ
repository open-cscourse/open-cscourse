// 一条指令完成的乘加次数从 1 到 16 再到 16×16 时，运算单元数与数据通路数的变化。
// 下方的数字由 ../code/s4.c 测得。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let cell(x, y, s, fill, body) = {
    rect((x, y), (x + s, y + s), fill: fill, stroke: 0.6pt + accent.darken(10%))
    content((x + s / 2, y + s / 2), text(size: 5.5pt, body))
  }
  let title(x, body) = content((x, 4.6), anchor: "south", strong(small(body)))
  let note(x, lines) = {
    for (i, t) in lines.enumerate() { content((x, -0.5 - i * 0.42), small(t)) }
  }
  // 一、标量乘加单元
  title(1.4, [标量乘加单元])
  cell(1.1, 2.2, 0.6, accent.lighten(55%), [×+])
  for dy in (0.18, 0.42) {
    line((0.3, 2.2 + dy), (1.1, 2.2 + dy), stroke: 0.8pt + ink, mark: arrow(ink))
  }
  content((0.25, 2.5), anchor: "east", small[2 个\ 元素])
  line((1.7, 2.5), (2.5, 2.5), stroke: 0.8pt + ink, mark: arrow(ink))
  note(1.4, ([1 个运算单元], [每周期 1 次乘加], [每次乘加读入 2 个元素]))
  // 二、向量乘加单元，16 个乘法器加一棵加法树
  title(5.4, [向量乘加单元])
  for i in range(4) { cell(4.3, 1.4 + i * 0.7, 0.6, accent.lighten(55%), [×]) }
  content((4.6, 4.25), small[⋮])
  for i in range(4) {
    line((3.5, 1.7 + i * 0.7), (4.3, 1.7 + i * 0.7), stroke: 0.8pt + ink, mark: arrow(ink))
  }
  content((3.45, 2.75), anchor: "east", small[32 个\ 元素])
  for i in range(4) {
    line((4.9, 1.7 + i * 0.7), (5.9, 2.5), stroke: 0.6pt + ink)
  }
  line((5.9, 1.9), (5.9, 3.1), (6.7, 2.5), close: true, stroke: 0.8pt + accent,
    fill: accent.lighten(80%))
  content((6.15, 1.75), anchor: "north", small[加法树])
  line((6.7, 2.5), (7.4, 2.5), stroke: 0.8pt + ink, mark: arrow(ink))
  note(5.4, ([16 个乘法器与一棵加法树], [每周期 16 次乘加], [每次乘加读入 2 个元素]))
  // 三、矩阵运算单元，权重驻留
  title(10.6, [矩阵运算单元 16×16，权重驻留])
  for r in range(4) {
    for c in range(4) {
      cell(9.4 + c * 0.65, 1.4 + r * 0.65, 0.55, accent.lighten(70%), [w])
    }
  }
  for r in range(4) {
    line((8.6, 1.67 + r * 0.65), (9.4, 1.67 + r * 0.65), stroke: 0.8pt + ink, mark: arrow(ink))
  }
  content((8.55, 2.6), anchor: "east", small[16 个\ 元素])
  for c in range(4) {
    line((9.67 + c * 0.65, 1.4), (9.67 + c * 0.65, 0.7), stroke: 0.8pt + ink, mark: arrow(ink))
  }
  content((10.6, 4.05), anchor: "south", small[权重装入后留在阵列里])
  note(10.6, ([256 个乘加单元], [每周期 256 次乘加], [每次乘加读入 0.083 个元素]))
})
