// 进阶优化里的两条：缩短数值的位宽（含一组数共享一个指数的块浮点），以及跳过为零的权重。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左：几种数值格式的位宽
  let b = 0.1
  let x0 = 0.0
  content((x0, 4.6), anchor: "west", strong(small[同一个数用多少位表示]))
  let fmt(y, name, parts) = {
    content((x0 - 0.15, y + 0.17), anchor: "east", small(name))
    let x = x0
    for (bits, label, col) in parts {
      rect((x, y), (x + bits * b, y + 0.34), fill: col, stroke: 0.4pt + ink)
      if bits >= 5 { content((x + bits * b / 2, y + 0.17), text(size: 5pt, label)) }
      x += bits * b
    }
    content((x + 0.12, y + 0.17), anchor: "west", text(size: 5.5pt)[#{
      let t = 0
      for (bits, _, _) in parts { t += bits }
      t
    } 位])
  }
  let sg = luma(215)
  let ex = accent.lighten(55%)
  let ma = accent.lighten(80%)
  fmt(4.0, [FP32], ((1, [], sg), (8, [指数 8], ex), (23, [尾数 23], ma)))
  fmt(3.5, [FP16], ((1, [], sg), (5, [指数 5], ex), (10, [尾数 10], ma)))
  fmt(3.0, [BF16], ((1, [], sg), (8, [指数 8], ex), (7, [尾数 7], ma)))
  fmt(2.5, [INT8], ((1, [], sg), (7, [定点 7], ma)))
  // 块浮点：一组数共享一个指数
  content((x0 - 0.15, 1.75), anchor: "east", small[块浮点])  // 一组 8 个数共用一个指数
  rect((x0, 1.6), (x0 + 8 * b, 1.94), fill: ex, stroke: 0.4pt + ink)
  content((x0 + 4 * b, 1.77), text(size: 5pt)[指数 8])
  for i in range(8) {
    rect((x0 + (8 + i * 8) * b, 1.6), (x0 + (8 + i * 8 + 8) * b, 1.94), fill: ma,
      stroke: 0.4pt + ink)
    content((x0 + (12 + i * 8) * b, 1.77), text(size: 5pt)[8])
  }
  content((x0 + 72 * b + 0.12, 1.77), anchor: "west", text(size: 5.5pt)[8 个数共 72 位])
  content((x0, 1.3), anchor: "north-west", small[
    位宽减半，搬同样多的元素只要一半字节，乘法器的面积大致按位宽的平方缩小。\
    块浮点让一组数共用一个指数，于是乘法只在定点上做，加法树也不必对阶。])
  // 右：跳过为零的权重
  let px = 9.6
  content((px, 4.6), anchor: "west", strong(small[跳过为零的权重]))
  let vals = ((3, 0, 0, 5), (0, 0, 2, 0), (0, 7, 0, 0), (4, 0, 0, 1))
  for (r, row) in vals.enumerate() {
    for (c, v) in row.enumerate() {
      let x = px + c * 0.5
      let y = 3.9 - r * 0.5
      rect((x, y), (x + 0.44, y + 0.44), fill: if v == 0 { luma(238) } else { accent.lighten(60%) },
        stroke: 0.4pt + if v == 0 { luma(170) } else { accent.darken(10%) })
      content((x + 0.22, y + 0.22), text(size: 5.5pt)[#v])
    }
  }
  unit(draw, (px + 2.6, 2.9), (px + 3.9, 3.7), small[选数\ 模块], new: true)
  unit(draw, (px + 4.6, 2.9), (px + 5.9, 3.7), small[乘加\ 单元])
  line((px + 2.0, 3.3), (px + 2.6, 3.3), stroke: 0.8pt + ink, mark: arrow(ink))
  line((px + 3.9, 3.3), (px + 4.6, 3.3), stroke: 0.8pt + ink, mark: arrow(ink))
  content((px + 4.25, 3.78), anchor: "south", text(size: 5.5pt)[只送非零的那几个])
  // 2:4 结构化稀疏
  content((px, 2.4), anchor: "north-west", small[每四个权重里固定留两个，硬件只要一个两位的下标])
  for i in range(4) {
    let keep = (i == 1 or i == 2)
    rect((px + i * 0.5, 1.5), (px + i * 0.5 + 0.44, 1.94),
      fill: if keep { accent.lighten(60%) } else { luma(238) },
      stroke: 0.4pt + if keep { accent.darken(10%) } else { luma(170) })
  }
  content((px + 2.2, 1.72), anchor: "west", small[→ 两个值加两个下标])
  content((px, 1.2), anchor: "north-west", small[
    代价是要在运算单元前面加一个选数模块，\
    非零的位置越不规则，它就越贵。])
})
