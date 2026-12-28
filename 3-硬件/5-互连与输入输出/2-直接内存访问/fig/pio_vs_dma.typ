// 3.5.2 PIO 逐字搬运瓶颈、DMA 四步握手生命周期与总线周期窃取时间轴对比图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左栏外框 (0 .. 6.85)
  rect((0, 0), (6.85, 5.95), radius: 0.12, fill: grey.lighten(60%), stroke: 0.7pt + ink.lighten(40%))
  content((3.42, 5.68), anchor: "center", small[*PIO 逐字中转瓶颈与 DMA 四步主控握手*])

  // 左上：PIO 模式
  rect((0.20, 3.52), (6.65, 5.38), radius: 0.10, fill: warn.lighten(95%), stroke: 0.7pt + warn.lighten(30%))
  content((3.42, 5.16), anchor: "center", tiny(text(fill: warn)[*编程输入输出（PIO）处理器充当逐字搬运工*]))

  unit(draw, (0.34, 4.00), (2.04, 4.94),
    tiny[*CPU 核心*\ 循环执行\ `load/store`], bg: warn.lighten(88%), c: warn)
  unit(draw, (2.62, 4.00), (4.30, 4.94),
    tiny[*高速外设*\ 不可缓存\ 数据寄存器], bg: white, c: ink)
  unit(draw, (4.78, 4.00), (6.48, 4.94),
    tiny[*DRAM 主存*\ 目标数据\ 页缓冲区], bg: white, c: ink)

  line((2.60, 4.47), (2.06, 4.47), stroke: 0.8pt + warn, mark: arrow(warn))
  content((2.33, 4.72), anchor: "center", tiny(text(fill: warn)[①读]))
  line((1.19, 4.00), (1.19, 3.80), stroke: 0.75pt + warn)
  line((1.19, 3.80), (5.63, 3.80), stroke: 0.75pt + warn)
  line((5.63, 3.80), (5.63, 3.98), stroke: 0.75pt + warn, mark: arrow(warn))
  content((3.42, 3.64), anchor: "center", tiny(text(fill: warn)[②CPU 写主存（1 MiB 需循环 131072 次）]))

  // 左下：DMA 四步握手
  rect((0.20, 0.16), (6.65, 3.34), radius: 0.10, fill: accent.lighten(95%), stroke: 0.7pt + accent.lighten(30%))
  content((3.42, 3.12), anchor: "center", tiny(text(fill: accent)[*直接内存访问（DMA）独立总线主设备四步闭环*]))

  unit(draw, (0.34, 1.84), (2.14, 2.88),
    tiny[*CPU 核心*\ 并行执行\ 计算线程], bg: okcol.lighten(90%), c: okcol)
  unit(draw, (2.56, 1.84), (4.54, 2.88),
    tiny[*DMA 控制器*\ 独立总线主设备\ 地址计数与突发], new: true)
  unit(draw, (4.86, 1.84), (6.50, 2.88),
    tiny[*外设缓冲*\ 网卡 / NVMe\ 数据端口], bg: white, c: ink)
  unit(draw, (2.56, 0.32), (6.50, 1.24),
    tiny[*DRAM 主存控制器*\ 响应 64B 至 256B 连续宽突发], bg: white, c: accent)

  line((2.16, 2.56), (2.54, 2.56), stroke: 0.8pt + accent, mark: arrow(accent))
  content((1.24, 1.58), anchor: "center", tiny(text(fill: accent)[①配参数敲门铃]))
  line((2.54, 2.12), (2.16, 2.12), stroke: 0.8pt + okcol, mark: arrow(okcol))
  content((1.24, 1.28), anchor: "center", tiny(text(fill: okcol)[③单次中断 ④回收]))
  unit(draw, (0.34, 0.32), (2.14, 1.04),
    tiny[仅首尾介入\ 核占用 `< 1%`], bg: okcol.lighten(92%), c: okcol)

  line((4.56, 2.36), (4.84, 2.36), stroke: 0.85pt + accent, mark: (start: "stealth", end: "stealth", fill: accent, scale: 0.65))
  line((3.55, 1.82), (3.55, 1.26), stroke: 0.9pt + accent, mark: (start: "stealth", end: "stealth", fill: accent, scale: 0.68))
  content((5.02, 1.54), anchor: "center", tiny(text(fill: accent)[*②自主突发搬运*]))

  // 右栏外框 (7.10 .. 14.20)
  rect((7.10, 0), (14.20, 5.95), radius: 0.12, fill: grey.lighten(60%), stroke: 0.7pt + ink.lighten(40%))
  content((10.65, 5.68), anchor: "center", small[*执行时间轴对比与总线周期窃取机制*])

  // 时间轴 1：PIO
  content((7.30, 5.14), anchor: "west", tiny(text(fill: warn)[*1. PIO 逐字模式（1 MiB 耗时约 32.8 ms，CPU 全程锁死）*]))
  unit(draw, (7.30, 4.22), (13.98, 4.92),
    tiny(text(fill: warn)[*CPU 100% 阻塞于 MMIO 往返（约 250 ns / 8B）*\ 读外设与写主存串行交替，无空闲算力]),
    bg: warn.lighten(88%), c: warn)

  // 时间轴 2：DMA 独占突发模式
  content((7.30, 3.88), anchor: "west", tiny(text(fill: accent)[*2. DMA 独占突发（Burst Mode，最快传完但阻塞 CPU 缺失）*]))
  unit(draw, (7.30, 3.12), (8.25, 3.66), tiny[①配置\ 门铃], bg: accent.lighten(88%), c: accent)
  unit(draw, (8.34, 3.12), (12.86, 3.66), tiny(text(fill: okcol)[*CPU 并行计算（缓存缺失等总线）*]), bg: okcol.lighten(90%), c: okcol)
  unit(draw, (12.95, 3.12), (13.98, 3.66), tiny[③中断\ ④回收], bg: okcol.lighten(86%), c: okcol)
  unit(draw, (8.34, 2.46), (12.86, 3.00), tiny(text(fill: accent)[*DMA 连续锁总线满速突发（约 150 us）*]), new: true)

  // 时间轴 3：DMA 周期窃取 / 交错突发模式
  content((7.30, 2.12), anchor: "west", tiny(text(fill: accent)[*3. DMA 周期窃取（Cycle Stealing，分块让出总线保延迟）*]))
  unit(draw, (7.30, 1.36), (8.25, 1.90), tiny[①配置\ 门铃], bg: accent.lighten(88%), c: accent)
  unit(draw, (8.34, 1.36), (12.86, 1.90), tiny(text(fill: okcol)[*CPU 算力与缺失访存均平稳推进*]), bg: okcol.lighten(90%), c: okcol)
  unit(draw, (12.95, 1.36), (13.98, 1.90), tiny[③中断\ ④回收], bg: okcol.lighten(86%), c: okcol)

  // 4 wider interleaved bus blocks across 8.34 .. 12.86
  unit(draw, (8.34, 0.66), (9.41, 1.24), tiny[DMA块], new: true)
  unit(draw, (9.49, 0.66), (10.56, 1.24), tiny[CPU访存], bg: white, c: okcol)
  unit(draw, (10.64, 0.66), (11.71, 1.24), tiny[DMA块], new: true)
  unit(draw, (11.79, 0.66), (12.86, 1.24), tiny[CPU访存], bg: white, c: okcol)

  content((10.65, 0.42), anchor: "center", tiny[时间方向（耗时缩逾 200 倍，处理器核占用率 < 1%）])
  line((7.30, 0.20), (13.98, 0.20), stroke: 0.75pt + ink, mark: arrow(ink))
})
