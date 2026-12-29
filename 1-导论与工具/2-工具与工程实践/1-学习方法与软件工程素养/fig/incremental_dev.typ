#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0.2, 0.20), (8.2, 6.20), radius: 0.14, fill: bad.lighten(95%), stroke: 0.85pt + bad)
  content((4.2, 5.82), anchor: "center", text(fill: bad)[*一次性大爆炸集成*])

  boxnode(draw, (0.6, 4.15), (2.7, 5.35), small[模块 1\ 未联调], bg: white, c: bad)
  boxnode(draw, (3.15, 4.15), (5.25, 5.35), small[模块 2\ 未联调], bg: white, c: bad)
  boxnode(draw, (5.7, 4.15), (7.8, 5.35), small[模块 k\ 未联调], bg: white, c: bad)

  line((1.65, 4.15), (3.8, 3.55), stroke: 0.8pt + bad, mark: arrow(bad))
  line((4.20, 4.15), (4.2, 3.55), stroke: 0.8pt + bad, mark: arrow(bad))
  line((6.75, 4.15), (4.6, 3.55), stroke: 0.8pt + bad, mark: arrow(bad))

  boxnode(draw, (0.6, 2.25), (7.8, 3.55),
    [*截止前夜首次整体拼装*\ #small[多处接口误解与时序缺陷并发]],
    bg: bad.lighten(88%), c: bad)

  line((4.2, 2.25), (4.2, 1.80), stroke: 0.85pt + bad, mark: arrow(bad))

  boxnode(draw, (0.6, 0.50), (7.8, 1.80),
    [*嫌疑子集指数爆炸 $O(2^k)$*\ #small[8 模块达 255 种交互组合]],
    bg: white, c: bad)

  rect((9.0, 0.20), (17.0, 6.20), radius: 0.14, fill: accent.lighten(96%), stroke: 0.85pt + accent)
  content((13.0, 5.82), anchor: "center", text(fill: accent)[*小步垂直切片增量演进*])

  boxnode(draw, (9.4, 4.15), (16.6, 5.35),
    [*1. 端到端最小可行骨架*\ #small[首日打通最简闭环与自动测试]],
    bg: accent.lighten(91%), c: accent)

  line((13.0, 4.15), (13.0, 3.55), stroke: 0.85pt + accent, mark: arrow(accent))

  boxnode(draw, (9.4, 2.25), (16.6, 3.55),
    [*2. 叠加单条垂直薄切片*\ #small[每次微改几十行即刻跑回归]],
    bg: accent.lighten(91%), c: accent)

  line((13.0, 2.25), (13.0, 1.80), stroke: 0.85pt + okcol, mark: arrow(okcol))

  boxnode(draw, (9.4, 0.50), (16.6, 1.80),
    [*单步排错范围恒为 $O(1)$*\ #small[根因锁定在刚修改的薄切片]],
    bg: okcol.lighten(91%), c: okcol)
})
