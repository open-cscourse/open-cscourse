// 一块 16×16 的累加器片段摊在一个线程束的 32 条通道上：格子里写的是持有它的通道号。
// 蓝框是第 5 条通道手里的八个元素。右边是片段装载指令里“给地址”和“收数据”两种角色。
#import "common.typ": *
#show: base
#let cell = 0.4
#canvas(length: 1cm, {
  import draw: *
  content((3.2, 7.0), small[一块 16×16 的片段落在哪条通道上])
  for r in range(16) {
    for c in range(16) {
      let g = calc.rem(r, 8)
      let t = calc.div-euclid(calc.rem(c, 8), 2)
      let l = g * 4 + t
      let x = c * cell
      let y = 6.4 - r * cell
      rect((x, y - cell), (x + cell, y), stroke: 0.25pt + luma(170),
        fill: if calc.rem(g, 2) == 0 { luma(246) } else { luma(230) })
      content((x + cell / 2, y - cell / 2), tiny[#l])
    }
  }
  for (r, c) in ((1, 2), (1, 10), (9, 2), (9, 10)) {
    rect((c * cell, 6.4 - r * cell - cell), ((c + 2) * cell, 6.4 - r * cell),
      stroke: 1.1pt + accent)
  }
  content((-0.15, 6.4 - 0.5 * cell), anchor: "east", tiny[第 0 行])
  content((-0.15, 6.4 - 15.5 * cell), anchor: "east", tiny[第 15 行])
  content((3.2, -0.1), anchor: "north",
    align(center, tiny[通道号 l 的组号 g = l ÷ 4 决定它占第 g 行和第 g+8 行，\
      组内位次 t = l mod 4 决定它占第 2t、2t+1 列和第 2t+8、2t+9 列]))

  // 右：片段装载指令的两种角色
  let ox = 7.6
  content((ox + 2.0, 7.0), text(fill: accent, small[一条片段装载指令]))
  for i in range(4) {
    let y = 6.3 - i * 0.95
    unit(draw, (ox, y - 0.76), (ox + 1.1, y - 0.04), tiny[通道 #(i * 8)–#(i * 8 + 7)],
      new: true)
    line((ox + 1.2, y - 0.4), (ox + 1.8, y - 0.4), mark: arrow(accent),
      stroke: 0.6pt + accent)
  }
  for i in range(4) {
    let y = 6.3 - i * 0.95
    rect((ox + 1.9, y - 0.76), (ox + 3.0, y - 0.04), stroke: 0.7pt + ink, fill: grey)
    content((ox + 2.45, y - 0.4), tiny[第 #i 块 8×8])
    line((ox + 3.1, y - 0.4), (ox + 3.7, y - 0.4), mark: arrow(ink), stroke: 0.6pt + ink)
    unit(draw, (ox + 3.8, y - 0.76), (ox + 4.9, y - 0.04), tiny[通道 #(i * 8)–#(i * 8 + 7)])
  }
  content((ox + 2.4, 2.5), anchor: "north",
    align(center, tiny[左边每条通道只给出一行的起始地址，读回来的四块\
      另按片段布局分发到 32 条通道上，拼起来正好是一块 16×16]))
})
