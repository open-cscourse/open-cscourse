#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  line((0.2, 0.5), (17.5, 0.5), stroke: 0.8pt + ink, mark: arrow(ink))
  content((8.85, 0.05), anchor: "center", tiny[优化推进次序（硬件耦合度与维护代价递增）])

  unit(draw, (0.2, 0.9), (4.3, 2.7),
    [1. 算法与运行时\ #tiny[消解解释器与降阶]\ #micro(text(fill: accent)[收益 10x 至 1000x])],
    bg: accent.lighten(90%), c: accent, w: 0.85pt)

  line((4.3, 1.8), (4.6, 2.5), stroke: 0.85pt + accent, mark: arrow(accent))

  unit(draw, (4.6, 1.6), (8.7, 3.4),
    [2. 数据结构重排\ #tiny[紧凑布局与缓存分块]\ #micro(text(fill: okcol)[收益 3x 至 50x])],
    bg: okcol.lighten(90%), c: okcol, w: 0.85pt)

  line((8.7, 2.5), (9.0, 3.2), stroke: 0.85pt + okcol, mark: arrow(okcol))

  unit(draw, (9.0, 2.3), (13.1, 4.1),
    [3. 多核并行扩展\ #tiny[无锁分块与负载均衡]\ #micro(text(fill: purple)[收益 2x 至 16x])],
    bg: purple.lighten(92%), c: purple, w: 0.85pt)

  line((13.1, 3.2), (13.4, 3.9), stroke: 0.85pt + gold, mark: arrow(gold))

  unit(draw, (13.4, 3.0), (17.5, 4.8),
    [4. 微架构指令调优\ #tiny[多累加器与向量化]\ #micro(text(fill: gold)[收益 1.5x 至 8x])],
    bg: gold.lighten(90%), c: gold, w: 0.85pt)

  content((4.5, 4.45), anchor: "center",
    tiny(text(fill: accent)[优先锁定高层数量级红利，再逐层深入微架构极限]))
})
