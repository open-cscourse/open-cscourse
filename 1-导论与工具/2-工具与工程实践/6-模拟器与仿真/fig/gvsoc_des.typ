// 1.2.6 异构片上系统离散事件驱动全平台仿真器（GVSoC）架构与时间推进图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.16

  // 上半部左栏：异构片上系统组件模型
  rect((0.05, 2.75), (8.45, 5.55), radius: 0.12, fill: grey.lighten(45%), stroke: 0.85pt + ink)
  content((4.25, 5.30), anchor: "center", small(text(fill: ink)[*异构多核片上系统（SoC）全平台组件模型*]))

  unit(draw, (0.28, 4.10), (2.72, 5.02),
    align(center)[*主控核 `FC`*\ #tiny[任务编排与外设控制]],
    bg: white, c: ink, w: 0.8pt)

  unit(draw, (3.02, 4.10), (5.48, 5.02),
    align(center)[*并行计算簇*\ #tiny[多核协同张量算子]],
    new: true, w: 0.85pt)

  unit(draw, (5.78, 4.10), (8.22, 5.02),
    align(center)[*异步 `DMA` 引擎*\ #tiny[后台数据分块预取]],
    bg: ok_c.lighten(92%), c: ok_c, w: 0.85pt)

  unit(draw, (0.28, 2.95), (8.22, 3.72),
    align(center)[*片上交叉互连网络、多体共享紧耦合存储 `TCDM` 与片外存储接口*\
      #tiny[建模总线带宽上限、存储体并发冲突顺延与外设中断请求路由]],
    bg: white, c: accent, w: 0.8pt)

  line((1.50, 4.10), (1.50, 3.72), stroke: 0.75pt + ink, mark: (start: "stealth", end: "stealth", fill: ink, scale: 0.65))
  line((4.25, 4.10), (4.25, 3.72), stroke: 0.75pt + accent, mark: (start: "stealth", end: "stealth", fill: accent, scale: 0.65))
  line((7.00, 4.10), (7.00, 3.72), stroke: 0.75pt + ok_c, mark: (start: "stealth", end: "stealth", fill: ok_c, scale: 0.65))

  // 上半部右栏：离散事件驱动调度核（宽 5.21 cm）
  unit(draw, (8.95, 2.75), (W, 5.55),
    align(center)[#text(fill: accent)[*离散事件驱动引擎（GVSoC）*] \ #v(3pt)
      #tiny[维护按时间戳 `t` 升序排列的 \ 最小堆优先队列（事件轮）] \ #v(3pt)
      #tiny[`(t=10, 簇核访存完成)` \ `(t=14, 总线冲突重发)` \ `(t=40, DMA 传输结束)`] \ #v(3pt)
      #tiny(text(fill: warn)[仅在状态跃迁时刻弹出回调 \ 零开销跨过全部空闲时钟拍])],
    new: true, w: 0.9pt)

  line((8.45, 4.45), (8.95, 4.45), stroke: 0.85pt + accent, mark: arrow(accent))
  content((8.70, 4.72), anchor: "center", tiny[投递])
  line((8.95, 3.65), (8.45, 3.65), stroke: 0.85pt + warn, mark: arrow(warn))
  content((8.70, 3.38), anchor: "center", tiny[触发])

  // 下半部：离散事件跳跃推进与计算搬运重叠时间轴
  rect((0.05, 0.18), (W, 2.38), radius: 0.12, fill: white, stroke: 0.8pt + ink)
  content((7.10, 2.12), anchor: "center", small[*计算与 `DMA` 异步重叠的离散事件跳跃时间轴（兼顾 `10` 至 `50 MIPS` 高速与周期近似精度）*])

  // 时间轴线
  line((1.85, 0.55), (13.75, 0.55), stroke: 0.85pt + ink, mark: arrow(ink))
  content((0.95, 1.55), anchor: "center", tiny[*计算簇核*])
  content((0.95, 1.00), anchor: "center", tiny[*`DMA` 通道*])
  content((0.95, 0.55), anchor: "center", tiny[*仿真时间戳*])

  // 计算簇与 DMA 重叠条块
  unit(draw, (2.00, 1.35), (6.50, 1.78), tiny[算子分块 `Tile 0` 乘加计算], new: true, w: 0.75pt)
  unit(draw, (2.00, 0.80), (7.90, 1.22), tiny[`DMA` 后台并发预取 `Tile 1`（含冲突 `+2` 拍）], bg: ok_c.lighten(90%), c: ok_c, w: 0.75pt)
  unit(draw, (8.10, 1.35), (13.40, 1.78), tiny[`DMA` 完成中断唤醒 `Tile 1` 计算], new: true, w: 0.75pt)

  // 事件时刻刻度与跳跃弧线
  for (xp, lbl) in ((2.00, [`t=0`]), (6.50, [`t=28`]), (7.90, [`t=40`]), (13.40, [`t=68`])) {
    line((xp, 0.47), (xp, 0.63), stroke: 0.85pt + warn)
    content((xp, 0.30), anchor: "center", tiny(text(fill: warn)[#lbl]))
  }
  content((4.25, 0.32), anchor: "center", tiny(text(fill: accent)[引擎单步直跳下一事件]))
  content((10.75, 0.32), anchor: "center", tiny(text(fill: accent)[跳过中间无事件拍]))
})
