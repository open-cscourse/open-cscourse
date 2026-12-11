// 在压缩模型上直接推理：权重按行交错分给四个处理单元，以及一个处理单元内部的流水线。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左：权重矩阵、激活向量与各单元的乘加次数
  content((2.6, 5.5), strong(small[按行交错划分之后谁忙谁闲]))
  let cw = 0.52
  let ch = 0.36
  let mx = 1.35
  let my = 4.75
  let acts = (0, 1, 0, 1)                     // 激活向量里哪两个分量非零
  let rows = (
    (1, 1, 0, 1), (0, 0, 1, 0), (0, 1, 0, 1), (0, 0, 0, 0),
    (0, 0, 1, 1), (1, 0, 0, 0), (0, 0, 0, 1), (0, 1, 0, 0),
  )
  for (c, v) in acts.enumerate() {
    rect((mx + c * cw, my), (mx + c * cw + cw, my + ch),
      fill: if v == 1 { accent.lighten(55%) } else { luma(242) },
      stroke: 0.5pt + if v == 1 { accent.darken(10%) } else { luma(175) })
    content((mx + c * cw + cw / 2, my + ch / 2),
      text(size: 5.5pt)[#if v == 1 [$a_#c$] else [0]])
  }
  content((mx - 0.12, my + ch / 2), anchor: "east", text(size: 5.5pt)[激活])
  for (r, row) in rows.enumerate() {
    let y = my - 0.2 - (r + 1) * ch
    content((mx - 0.12, y + ch / 2), anchor: "east", text(size: 5.5pt)[单元 #calc.rem(r, 4)])
    for (c, v) in row.enumerate() {
      let hit = v == 1 and acts.at(c) == 1
      rect((mx + c * cw, y), (mx + c * cw + cw, y + ch),
        fill: if hit { accent.lighten(55%) } else if v == 1 { accent.lighten(85%) } else { luma(242) },
        stroke: 0.5pt + if v == 1 { accent.darken(10%) } else { luma(175) })
      if v == 1 { content((mx + c * cw + cw / 2, y + ch / 2), text(size: 5pt)[$w$]) }
    }
  }
  // 各单元实际要做的乘加次数
  let cnt = (3, 0, 3, 1)
  content((mx + 4 * cw + 0.25, my + ch / 2), anchor: "west", text(size: 5.5pt)[乘加次数])
  for (i, k) in cnt.enumerate() {
    let yy = my - 0.2 - (i + 1) * ch
    rect((mx + 4 * cw + 0.25, yy), (mx + 4 * cw + 0.25 + k * 0.3, yy + ch),
      fill: accent.lighten(60%), stroke: 0.5pt + accent)
    content((mx + 4 * cw + 0.3 + k * 0.3, yy + ch / 2), anchor: "west", text(size: 5.5pt)[#k])
  }
  content((mx, 1.0), anchor: "north-west",
    text(size: 5.5pt)[一列的时间由最慢的单元决定，四个单元共 12 个拍位只用掉 7 个])
  // 右：一个处理单元的流水线
  let bx = 6.3
  content((bx + 3.5, 5.5), strong(small[一个处理单元的流水线]))
  let stages = ([激活队列], [前导非零\ 检测], [指针读出\ 奇偶两体], [稀疏矩阵\ 读出], [权重解码\ 地址累加], [乘加与\ 整流], )
  for (i, s) in stages.enumerate() {
    let x = bx + i * 1.2
    rect((x, 4.1), (x + 1.05, 4.9), radius: 0.08, fill: accent.lighten(85%),
      stroke: 0.8pt + accent)
    content((x + 0.525, 4.5), text(size: 5.5pt, align(center, s)))
    if i < 5 { line((x + 1.05, 4.5), (x + 1.2, 4.5), stroke: 0.8pt + accent, mark: arrow(accent)) }
  }
  // PE0 在压缩稀疏列格式下存了些什么
  content((bx, 3.5), anchor: "west", small[单元 0 存下来的东西])
  let tw = 1.0
  let tbl = (
    ([虚拟权重], [$w_(0 0)$], [$w_(0 1)$], [$w_(4 2)$], [$w_(0 3)$], [$w_(4 3)$]),
    ([相对下标], [0], [0], [1], [0], [0]),
    ([列指针], [0], [1], [2], [3], [5]),
  )
  for (r, row) in tbl.enumerate() {
    let y = 2.9 - r * 0.42
    content((bx + 1.15, y + 0.21), anchor: "east", text(size: 5.5pt, row.at(0)))
    for c in range(5) {
      rect((bx + 1.25 + c * tw, y), (bx + 1.25 + c * tw + tw, y + 0.42),
        fill: if r == 0 { accent.lighten(80%) } else { luma(240) }, stroke: 0.5pt + ink)
      content((bx + 1.25 + c * tw + tw / 2, y + 0.21), text(size: 5.5pt, row.at(c + 1)))
    }
  }
  content((bx, 1.25), anchor: "north-west",
    text(size: 5.5pt)[四位的虚拟权重查码本还原成数值，相对下标累加成绝对行号])
})
