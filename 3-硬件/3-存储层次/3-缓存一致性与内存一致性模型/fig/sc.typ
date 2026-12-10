// 第 7 步：顺序一致性。两个核的四条指令按各自的程序次序交错，一共 6 种交错方式，结果里没有 r1 = r2 = 0。
#import "common.typ": *
#show: base
#canvas(length: 0.75cm, {
  import draw: *
  // 程序，左边
  content((0, 8.9), small[初始时 x = 0，y = 0], anchor: "west")
  unit(draw, (0, 4.6), (6.6, 8.0), [核 0\ （a）x = 1\ （b）r1 = y])
  unit(draw, (0, 0.2), (6.6, 3.6), [核 1\ （c）y = 1\ （d）r2 = x], new: true)
  // 所有交错方式，右边
  let orders = (("a", "b", "c", "d", 0, 1), ("a", "c", "b", "d", 1, 1), ("a", "c", "d", "b", 1, 1),
    ("c", "a", "b", "d", 1, 1), ("c", "a", "d", "b", 1, 1), ("c", "d", "a", "b", 1, 0))
  content((8.6, 8.9), small[各条指令发生的先后次序], anchor: "west")
  content((17.8, 8.9), small[读到的结果], anchor: "west")
  for (k, (p, q, r, s, r1, r2)) in orders.enumerate() {
    let y = 7.4 - k * 1.45
    for (i, op) in (p, q, r, s).enumerate() {
      let core1 = op == "c" or op == "d"
      rect((8.6 + i * 2.1, y), (8.6 + i * 2.1 + 1.7, y + 1.1), radius: 0.1,
        stroke: 0.8pt + if core1 { accent } else { ink }, fill: if core1 { accent.lighten(80%) } else { grey })
      content((8.6 + i * 2.1 + 0.85, y + 0.55), op)
      if i < 3 { line((8.6 + i * 2.1 + 1.7, y + 0.55), (8.6 + i * 2.1 + 2.1, y + 0.55), stroke: 0.7pt + ink, mark: arrow(ink)) }
    }
    content((17.8, y + 0.55), small[r1 = #r1，r2 = #r2], anchor: "west")
  }
  content((8.6, -0.6), text(fill: accent)[六种交错方式只产生三种结果，r1 和 r2 不会同时为 0。], anchor: "west")
})
