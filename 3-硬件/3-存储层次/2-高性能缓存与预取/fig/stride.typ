// 以指令地址（PC）为索引的步长预取器：每条访存指令一个表项，同一条指令的两次地址之差重复出现，就按这个步长预取。
#import "common.typ": *
#show: base
#canvas(length: 0.75cm, {
  import draw: *
  let w = 1.2pt + accent
  // 访存流
  content((0, 8.0), text(weight: "bold")[朴素矩阵乘法的访存流], anchor: "west")
  let acc = (([0x100], [A[i][0]], [0x0]), ([0x104], [B[0][j]], [0x20000]), ([0x100], [A[i][1]], [0x8]), ([0x104], [B[1][j]], [0x20400]), ([0x100], [A[i][2]], [0x10]), ([0x104], [B[2][j]], [0x20800]))
  for (i, (pc, nm, addr)) in acc.enumerate() {
    let y = 6.6 - i * 1.0
    rect((0, y), (6.2, y + 0.8), stroke: 0.8pt + ink, fill: grey)
    content((0.2, y + 0.4), small[PC #pc], anchor: "west")
    content((2.6, y + 0.4), small(nm), anchor: "west")
    content((4.7, y + 0.4), small(addr), anchor: "west")
  }
  // 步长表
  content((9.2, 8.0), text(weight: "bold", fill: accent)[步长表（用 PC 的低位索引）], anchor: "west")
  let hdr = ([PC], [上次地址], [步长], [已重复])
  let xs = (9.2, 11.4, 14.4, 16.6)
  let ws = (2.2, 3.0, 2.2, 2.4)
  for i in range(4) {
    rect((xs.at(i), 6.8), (xs.at(i) + ws.at(i), 7.6), stroke: 0.8pt + accent, fill: accent.lighten(80%))
    content((xs.at(i) + ws.at(i) / 2, 7.2), small(hdr.at(i)))
  }
  let rows = (([0x100], [0x10], [8], [是]), ([0x104], [0x20800], [1024], [是]))
  for (r, row) in rows.enumerate() {
    for i in range(4) {
      rect((xs.at(i), 5.8 - r * 1.0), (xs.at(i) + ws.at(i), 6.6 - r * 1.0), stroke: 0.8pt + accent, fill: white)
      content((xs.at(i) + ws.at(i) / 2, 6.2 - r * 1.0), small(row.at(i)))
    }
  }
  line((6.2, 4.4), (8.6, 4.4), (8.6, 6.2), (9.2, 6.2), stroke: w, mark: arrow(accent))
  content((6.5, 3.6), text(size: 6.5pt, fill: accent)[用 PC 查表，更新上次地址和步长], anchor: "north-west")
  // 预取
  unit(draw, (9.2, 1.0), (14.4, 3.0), [预取目标\ #small[地址 + k × 步长，k 取 1 到 d]], new: true)
  line((13.6, 4.8), (13.6, 3.0), stroke: w, mark: arrow(accent))
  content((13.8, 3.9), text(size: 6.5pt, fill: accent)[步长已重复且不为 0 时], anchor: "west")
  unit(draw, (17.0, 1.0), (20.4, 3.0), [L1 缓存])
  line((14.4, 1.6), (17.0, 1.6), stroke: w, mark: arrow(accent))
})
