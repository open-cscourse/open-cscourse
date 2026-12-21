// 主机与设备的异步异构执行流（左）与参数化抽象硬件模型暴露的三类核心资源（右）。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  rect((0.0, 0.35), (4.4, 4.25), radius: 0.12, stroke: 0.9pt + ink, fill: luma(251))
  content((2.2, 3.96), small[*主机侧（CPU 进程）*])
  box_role(draw, (0.3, 3.0), (4.1, 3.62), tiny[分配设备显存并拷入张量], role: c_mem, w: 0.75pt)
  line((2.2, 3.0), (2.2, 2.74), stroke: 0.75pt + ink, mark: arrow(ink))
  box_role(draw, (0.3, 2.02), (4.1, 2.72), align(center)[#tiny[异步下发核函数至任务流] \ #tiny[（Stream / Queue）]], role: c_ctrl, w: 0.75pt)
  line((2.2, 2.02), (2.2, 1.76), stroke: 0.75pt + ink, mark: arrow(ink))
  box_role(draw, (0.3, 1.04), (4.1, 1.74), align(center)[#tiny[插事件（Event）等待完成] \ #tiny[并拷回最终输出]], role: c_ctrl, w: 0.75pt)
  content((2.2, 0.65), tiny[主机与设备地址空间分离])

  line((4.45, 2.38), (5.75, 2.38), stroke: 1.1pt + c_dma, mark: arrow(c_dma))
  content((5.1, 2.8), tiny[运行时\ 异步下发])

  rect((5.85, 0.35), (12.6, 4.25), radius: 0.12, stroke: 0.95pt + c_comp, fill: luma(251))
  content((9.22, 3.96), small[*抽象硬件模型（参数化暴露三类性能关键资源）*])
  box_role(draw, (6.15, 2.9), (12.3, 3.62), align(center)[#tiny[*1. 逻辑并行层次*] \ #tiny[网格、线程块或逻辑核编号（解耦物理核数）]], role: c_comp, w: 0.8pt)
  box_role(draw, (6.15, 1.88), (12.3, 2.64), align(center)[#tiny[*2. 显式存储空间限定*] \ #tiny[全局显存、共享便笺与累加缓冲（编译期约束容量）]], role: c_mem, w: 0.8pt)
  box_role(draw, (6.15, 0.86), (12.3, 1.62), align(center)[#tiny[*3. 显式同步与异步流水边界*] \ #tiny[块内屏障、跨队列事件或编译期静态依赖]], role: c_ctrl, w: 0.8pt)
})
