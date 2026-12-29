// 3.5.2 图1：PIO 逐字搬运与 DMA 引擎卸载主存传输的总线路径对比
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左栏：PIO 逐字搬运 (0 .. 8.0)
  rect((0, 0), (8.0, 5.6), radius: 0.14, fill: bad.lighten(96%), stroke: 0.7pt + bad.lighten(35%))
  content((4.0, 5.25), anchor: "center", small(text(fill: bad)[编程输入输出（PIO）逐字中转]))

  box_node(draw, (0.35, 3.30), (2.85, 4.75),
    tiny[CPU 核心\ `load/store`\ 循环阻塞], bg: bad.lighten(88%), c: bad)
  box_node(draw, (5.20, 3.30), (7.65, 4.75),
    tiny[外设端口\ 不可缓存\ MMIO 窗口], bg: white, c: ink)
  box_node(draw, (2.30, 0.55), (5.80, 1.85),
    tiny[DRAM 主存缓冲区\ 单核极限 32 MB/s], bg: white, c: ink)

  line((5.17, 4.02), (2.88, 4.02), stroke: 0.85pt + bad, mark: arrow(bad))
  content((4.02, 4.36), anchor: "center", tiny(text(fill: bad)[①读 250 ns]))

  line((1.60, 3.27), (1.60, 1.20), stroke: 0.85pt + bad)
  line((1.60, 1.20), (2.26, 1.20), stroke: 0.85pt + bad, mark: arrow(bad))
  content((1.60, 0.80), anchor: "west", tiny(text(fill: bad)[②转写]))

  // 右栏：DMA 引擎主控卸载 (8.5 .. 17.2)
  rect((8.5, 0), (17.2, 5.6), radius: 0.14, fill: accent.lighten(96%), stroke: 0.7pt + accent.lighten(35%))
  content((12.85, 5.25), anchor: "center", small(text(fill: accent)[直接内存访问（DMA）主控卸载]))

  box_node(draw, (8.85, 3.30), (11.25, 4.75),
    tiny[CPU 核心\ 并行执行\ 计算线程], bg: okcol.lighten(90%), c: okcol)
  box_node(draw, (11.85, 3.30), (14.40, 4.75),
    tiny[DMA 引擎\ 独立主设备\ 地址与计数], new: true)
  box_node(draw, (14.90, 3.30), (16.85, 4.75),
    tiny[高速外设\ NVMe\ 或网卡], bg: white, c: ink)
  box_node(draw, (11.75, 0.55), (16.55, 1.85),
    tiny[DRAM 主存控制器\ 64 至 256 B 宽突发], bg: white, c: accent)

  line((11.28, 4.28), (11.82, 4.28), stroke: 0.8pt + accent, mark: arrow(accent))
  line((11.82, 3.78), (11.28, 3.78), stroke: 0.8pt + okcol, mark: arrow(okcol))
  box_node(draw, (8.85, 0.65), (11.35, 2.25),
    tiny[①配参门铃\ ③完成中断\ 核介入 < 1%], bg: okcol.lighten(92%), c: okcol)

  line((14.43, 4.02), (14.87, 4.02), stroke: 0.85pt + accent, mark: (start: "stealth", end: "stealth", fill: accent, scale: 0.65))
  line((13.12, 3.27), (13.12, 1.88), stroke: 0.95pt + accent, mark: (start: "stealth", end: "stealth", fill: accent, scale: 0.7))
  content((14.85, 2.55), anchor: "center", tiny(text(fill: accent)[②自主突发直传]))
})
