// 3.5.2 图2：DMA 传输准备、门铃触发、交错突发搬运与完成中断三阶段时间线
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (16.4, 5.7), radius: 0.14, fill: grey.lighten(65%), stroke: 0.7pt + ink.lighten(40%))
  content((8.2, 5.35), anchor: "center", small[1 MiB 数据块搬运时间线：PIO 全程阻塞对比 DMA 三阶段与周期窃取])

  // 上排：PIO 时间线
  content((0.35, 4.42), anchor: "west", tiny(text(fill: bad)[PIO 逐字]))
  box_node(draw, (1.85, 3.92), (16.00, 4.92),
    tiny(text(fill: bad)[CPU 100% 停顿等待 131072 次不可缓存 MMIO 往返（总耗时 32.77 ms）]),
    bg: bad.lighten(88%), c: bad)

  // 中排：DMA 模式下的 CPU 活动
  content((0.35, 2.95), anchor: "west", tiny(text(fill: okcol)[DMA 下 CPU]))
  box_node(draw, (1.85, 2.42), (3.85, 3.48),
    tiny[①准备描述符\ 敲门铃 0.6 us], bg: accent.lighten(88%), c: accent)
  box_node(draw, (4.00, 2.42), (13.80, 3.48),
    tiny(text(fill: okcol)[CPU 核心并行执行计算任务（末级缓存缺失平稳穿插访存）]),
    bg: okcol.lighten(90%), c: okcol)
  box_node(draw, (13.95, 2.42), (16.00, 3.48),
    tiny[③完成中断\ 回收 0.8 us], bg: okcol.lighten(86%), c: okcol)

  // 下排：主存总线周期窃取交错突发
  content((0.35, 1.48), anchor: "west", tiny(text(fill: accent)[主存总线]))
  box_node(draw, (4.00, 0.98), (5.84, 1.98), tiny[②DMA 突发], new: true)
  box_node(draw, (5.98, 0.98), (7.82, 1.98), tiny[CPU 访存], bg: white, c: okcol)
  box_node(draw, (7.96, 0.98), (9.80, 1.98), tiny[②DMA 突发], new: true)
  box_node(draw, (9.94, 0.98), (11.78, 1.98), tiny[CPU 访存], bg: white, c: okcol)
  box_node(draw, (11.92, 0.98), (13.80, 1.98), tiny[②DMA 突发], new: true)

  // 门铃下发与完成中断箭头
  line((3.85, 2.42), (4.20, 2.00), stroke: 0.8pt + accent, mark: arrow(accent))
  line((13.60, 2.00), (14.10, 2.40), stroke: 0.8pt + okcol, mark: arrow(okcol))

  // 时间轴底线
  line((1.85, 0.45), (16.00, 0.45), stroke: 0.8pt + ink, mark: arrow(ink))
  content((8.92, 0.22), anchor: "center", tiny[时间方向（DMA 总墙钟 151.20 us，加速 216.72 倍，周期窃取消除长尾停顿）])
})
