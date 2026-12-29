// Kernel-level hardware throughput/stall/coalescing diagnosis and concurrency debugging sanitizers.
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0.15), (8.05, 6.95), radius: 0.14, fill: white, stroke: 0.8pt + accent)
  content((4.02, 6.50), anchor: "center", small(text(fill: accent)[核内硬件剖析三步链]))

  box_node(draw, (0.35, 4.85), (7.70, 6.05),
    tiny[峰值吞吐 SOL 占比\ 区分算力受限与带宽受限],
    bg: panel, c: ink)
  line((4.02, 4.85), (4.02, 4.42), stroke: 0.85pt + accent, mark: arrow(accent))

  box_node(draw, (0.35, 3.15), (7.70, 4.38),
    tiny[线程束停顿归因\ 长短记分牌与块内屏障],
    bg: accent.lighten(90%), c: accent)
  line((4.02, 3.15), (4.02, 2.72), stroke: 0.85pt + accent, mark: arrow(accent))

  box_node(draw, (0.35, 1.62), (7.70, 2.68),
    tiny(text(fill: ok)[连续合并 4 扇区 128 B（效率 100%）]),
    bg: ok.lighten(91%), c: ok)
  box_node(draw, (0.35, 0.42), (7.70, 1.48),
    tiny(text(fill: bad)[跨步分散 32 扇区 1024 B（效率 12.5%）]),
    bg: bad.lighten(91%), c: bad)

  rect((8.45, 0.15), (16.50, 6.95), radius: 0.14, fill: white, stroke: 0.8pt + bad)
  content((12.48, 6.50), anchor: "center", small(text(fill: bad)[并发卫士与异常溯源]))

  box_node(draw, (8.80, 4.85), (16.15, 6.05),
    tiny[`memcheck` 越界卫士\ 定位非法访存线程坐标],
    bg: panel, c: ink)
  line((12.48, 4.85), (12.48, 4.42), stroke: 0.85pt + bad, mark: arrow(bad))

  box_node(draw, (8.80, 3.15), (16.15, 4.38),
    tiny[`racecheck` 与 `synccheck`\ 拦截共享竞争与发散屏障],
    bg: bad.lighten(92%), c: bad)
  line((12.48, 3.15), (12.48, 2.72), stroke: 0.85pt + bad, mark: arrow(bad))

  box_node(draw, (8.80, 0.42), (16.15, 2.68),
    tiny[语句级非数值溯源\ 源码映射配线程束归约\ 锁定首条 NaN 或 Inf 语句],
    bg: panel, c: ink)
})
