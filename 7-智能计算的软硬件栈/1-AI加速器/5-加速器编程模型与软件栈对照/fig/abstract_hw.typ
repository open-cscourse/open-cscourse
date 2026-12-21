// 抽象硬件模型如何作为中间层桥接算法程序与多代异构加速器，以及异构执行的主机设备分离。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左侧：主机侧控制流
  rect((0, 0.35), (4.2, 4.15), radius: 0.12, stroke: 0.9pt + ink, fill: luma(250))
  content((2.1, 3.88), small[*主机侧（CPU 进程）*])
  box_role(draw, (0.3, 2.95), (3.9, 3.55), tiny[分配设备显存并拷贝输入], role: c_mem, w: 0.7pt)
  box_role(draw, (0.3, 2.0), (3.9, 2.7), tiny[异步下发核函数至任务流\ （Stream / Queue）], role: c_ctrl, w: 0.7pt)
  box_role(draw, (0.3, 1.05), (3.9, 1.75), tiny[插事件（Event）等待完成\ 并拷回输出张量], role: c_ctrl, w: 0.7pt)
  content((2.1, 0.62), tiny[主机与设备地址空间分离])

  // 中间箭头
  line((4.25, 2.35), (5.55, 2.35), stroke: 1.0pt + c_dma, mark: arrow(c_dma))
  content((4.9, 2.72), tiny[运行时\ 下发])

  // 右侧：抽象硬件模型（参数化并行层次、存储空间与同步边界）
  rect((5.65, 0.35), (12.4, 4.15), radius: 0.12, stroke: 0.9pt + c_comp, fill: luma(250))
  content((9.02, 3.88), small[*抽象硬件模型（参数化暴露三类关键资源）*])
  box_role(draw, (5.95, 2.85), (12.1, 3.55), align(center)[#tiny[*1. 逻辑并行层次*] \ #tiny[网格 / 块 / 核编号（解耦物理核数）]], role: c_comp, w: 0.8pt)
  box_role(draw, (5.95, 1.85), (12.1, 2.6), align(center)[#tiny[*2. 显式存储空间限定*] \ #tiny[全局显存、共享便笺与累加缓冲（编译期约束容量）]], role: c_mem, w: 0.8pt)
  box_role(draw, (5.95, 0.85), (12.1, 1.6), align(center)[#tiny[*3. 显式同步与异步流水边界*] \ #tiny[块内屏障、跨队列事件或编译期静态依赖]], role: c_ctrl, w: 0.8pt)
})
