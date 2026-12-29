#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 3.95), (6.80, 7.35), radius: 0.14, fill: grey.lighten(55%), stroke: 0.8pt + accent)
  content((3.40, 6.92), anchor: "center", text(fill: accent)[三维堆叠 HBM 近存])
  box(draw, (0.35, 5.55), (6.45, 6.50), small[多层 DRAM 存储体（TSV）], bg: white, c: ink)
  box(draw, (0.35, 4.20), (6.45, 5.30), small[基底逻辑层与存储体旁 FP16], bg: okcol.lighten(90%), c: okcol)

  rect((0, 0.15), (6.80, 3.55), radius: 0.14, fill: grey.lighten(55%), stroke: 0.8pt + accent)
  content((3.40, 3.12), anchor: "center", text(fill: accent)[二维 DIMM 模块近存])
  box(draw, (0.35, 1.75), (6.45, 2.70), small[多内存列并发（TB/s 级）], bg: white, c: ink)
  box(draw, (0.35, 0.40), (6.45, 1.50), small[颗粒内 DPU 与缓冲归约核], bg: okcol.lighten(90%), c: okcol)

  line((6.80, 5.65), (7.55, 5.65), stroke: 1.0pt + okcol, mark: arrow(okcol))
  line((6.80, 1.85), (7.55, 1.85), stroke: 1.0pt + okcol, mark: arrow(okcol))

  box(draw, (7.55, 4.20), (11.15, 6.65),
    small[封装内高并发\ 获取 4 至 16 倍\ 存储体聚合带宽],
    bg: okcol.lighten(90%), c: okcol)

  box(draw, (7.55, 1.05), (11.15, 3.50),
    small[片外窄通道过滤\ 仅回传归约结果\ 省八成搬运能耗],
    bg: bad.lighten(92%), c: bad)

  line((11.15, 5.42), (11.95, 5.42), stroke: 0.9pt + ink, mark: arrow(ink))
  line((11.15, 2.28), (11.95, 2.28), stroke: 0.9pt + bad, mark: arrow(bad))

  box(draw, (11.95, 4.65), (17.65, 7.15),
    small[主机处理器（CPU 与 GPU）\ 执行稠密矩阵乘与片上缓存热数据],
    bg: white, c: ink)

  box(draw, (11.95, 0.35), (17.65, 4.15),
    small[近存卸载收益边界\ 超末级缓存且低算术强度获益\ 大模型解码 GEMV、图与列过滤\ 需存储体对齐与轻量一致性],
    bg: accent.lighten(90%), c: accent)
})
