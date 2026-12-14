// 本节在软硬件栈里的位置。上面是第 6 章的模型与算法，下面是 7.1 的加速器，
// 中间三层把模型变成硬件跑得动的东西。蓝色是本小节负责的那一层。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 10.6
  let layer(y0, y1, title, body, new) = unit(draw, (0, y0), (W, y1),
    align(center)[#title \ #small(body)], new: new)
  layer(5.4, 6.3, [模型与算法（第 6 章）], [网络结构、损失函数、优化算法], false)
  layer(3.4, 4.6, text(fill: accent)[*AI 框架（7.2）*],
    [张量抽象、模块与训练循环、设备与算子分派], true)
  layer(2.0, 2.9, [AI 编译器（7.3）], [图改写、算子融合、调度与代码生成], false)
  layer(0.9, 1.6, [算子库与核函数（7.4）], [矩阵乘、卷积、注意力], false)
  layer(-0.5, 0.4, [加速器与 GPU（7.1、5.3）], [矩阵单元、片上存储、片外带宽], false)
  // 本层连接上下两层的职责边界，标在相邻层之间的空隙中
  content((0.1, 5.0), anchor: "west", small(text(fill: accent)[如何表达模型与训练计算]))
  content((0.1, 3.15), anchor: "west", small(text(fill: accent)[如何调度至底层计算硬件]))
  // 右侧的下发箭头
  for (a, b) in ((5.4, 4.6), (3.4, 2.9), (2.0, 1.6), (0.9, 0.4)) {
    line((W + 0.3, a), (W + 0.3, b), stroke: 0.8pt + ink, mark: arrow(ink))
  }
  content((W + 0.45, 3.0), anchor: "west", small[逐\ 层\ 下\ 发])
})
