// 把标量处理器改造成深度学习处理器之后的结构。蓝色是新加入的部分。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let both = (start: ">", end: ">", fill: accent, scale: 0.6)
  // 控制
  unit(draw, (0, 3.5), (2.6, 4.4), [取指与译码])
  unit(draw, (0, 2.3), (2.6, 3.2), align(center)[循环计数器\ 与地址生成器], new: true)
  unit(draw, (0, 1.1), (2.6, 2.0), [标量单元])
  // 片上便笺存储
  rect((3.6, 1.1), (9.0, 4.4), radius: 0.12, stroke: 1pt + accent, fill: accent.lighten(94%))
  content((6.3, 4.15), text(fill: accent, weight: "bold", size: 7.5pt)[片上便笺存储，由软件显式搬运])
  unit(draw, (3.9, 2.9), (8.7, 3.7), [输入缓冲], new: true, bg: white)
  unit(draw, (3.9, 2.0), (8.7, 2.8), [权重缓冲], new: true, bg: white)
  unit(draw, (3.9, 1.3), (8.7, 1.9), [输出缓冲（32 位累加结果）], new: true, bg: white)
  // 运算单元
  unit(draw, (10.0, 2.6), (14.2, 4.4),
    align(center)[矩阵运算单元 16×16\ 权重驻留\ 每周期 256 次乘加], new: true)
  unit(draw, (10.0, 1.4), (14.2, 2.3), align(center)[向量单元\ 激活、归一化、池化], new: true)
  // 搬运
  unit(draw, (3.6, -0.3), (9.0, 0.5), [搬运单元（DMA）], new: true)
  unit(draw, (3.6, -1.6), (9.0, -0.8), [片外主存])
  // 连线
  line((1.3, 3.5), (1.3, 3.2), stroke: 0.9pt + ink, mark: arrow(ink))
  line((2.6, 1.55), (3.6, 1.55), stroke: 0.9pt + ink, mark: arrow(ink))
  line((2.6, 2.75), (3.2, 2.75), (3.2, 0.1), (3.6, 0.1), stroke: 0.9pt + accent, mark: arrow(accent))
  content((3.3, 1.0), anchor: "west", text(size: 6.5pt, fill: accent)[发起搬运])
  line((9.0, 3.3), (10.0, 3.3), stroke: 0.9pt + accent, mark: both)
  line((9.0, 1.9), (9.6, 1.9), (9.6, 1.85), (10.0, 1.85), stroke: 0.9pt + accent, mark: both)
  line((6.3, 1.1), (6.3, 0.5), stroke: 0.9pt + accent, mark: both)
  line((6.3, -0.3), (6.3, -0.8), stroke: 0.9pt + accent, mark: both)
  content((6.45, 0.8), anchor: "west", text(size: 6.5pt, fill: accent)[整块搬运，与计算同时进行])
  content((6.45, -0.55), anchor: "west", small[每周期 16 字节])
  content((0, 4.95), anchor: "west", small[
    与标量处理器相比，分支预测器、数据缓存和乱序发射都去掉了，省下的面积全部给了运算单元与片上存储])
})
