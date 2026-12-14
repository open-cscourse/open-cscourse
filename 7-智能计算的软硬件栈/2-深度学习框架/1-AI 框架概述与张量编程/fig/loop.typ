// 训练循环的五个环节，以及在它们之间传递的两份东西：一批数据与一份参数梯度对照表。
// 蓝色的那一步在本小节里由手写的公式填出，7.2.2 用自动微分替掉它。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let y = 2.0
  let hgt = 0.95
  let box(x, wd, body, new) = unit(draw, (x, y), (x + wd, y + hgt),
    align(center, body), new: new)
  box(0.0, 2.4, [数据加载\ #small[取一批、打乱与增强]], false)
  box(2.9, 1.9, [模块前向\ #small[参数与缓冲区]], false)
  box(5.3, 1.9, [损失函数\ #small[张量进，标量出]], false)
  box(7.6, 2.1, [反向\ #small[填出各参数的梯度]], true)
  box(10.2, 2.0, [优化器\ #small[按梯度更新参数]], false)
  for (a, b) in ((2.4, 2.9), (4.8, 5.3), (7.2, 7.6), (9.7, 10.2)) {
    line((a, y + hgt / 2), (b, y + hgt / 2), stroke: 0.9pt + ink, mark: arrow(ink))
  }
  content((2.65, y + hgt / 2 + 0.08), anchor: "south", tiny[x, t])
  content((5.05, y + hgt / 2 + 0.08), anchor: "south", tiny[y])
  content((7.4, y + hgt / 2 + 0.08), anchor: "south", tiny[标量])
  content((9.95, y + hgt / 2 + 0.08), anchor: "south", tiny[梯度])
  // 回边：优化器改完参数，下一批重新前向
  line((11.2, y), (11.2, y - 0.75), (3.85, y - 0.75), (3.85, y),
    stroke: 0.9pt + ink, mark: arrow(ink))
  content((7.5, y - 0.8), anchor: "north", small[更新后的参数回到模块里，下一批重新开始])
  // 参数与梯度是模块与优化器共有的那一份表
  content((8.65, y + hgt + 0.15), anchor: "south", small(text(fill: accent)[
    这一步在本小节里是手写的，7.2.2 用自动微分替掉它]))
})
