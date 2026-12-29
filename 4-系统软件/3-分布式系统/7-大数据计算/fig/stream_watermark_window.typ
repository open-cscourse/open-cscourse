// 4.3.7 流式计算事件时间、单调水位线推进与滚动窗口触发图。
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  // 上层到达事件流序列
  rect((0.0, 3.10), (18.2, 6.20), radius: 0.14, fill: soft, stroke: 0.75pt + accent)
  content((9.1, 5.80), [#small[按到达次序排列的乱序事件流（滚动窗口 `[100, 105)`，乱序容忍阈值 $Delta = 5$）]])

  unit(draw, (0.3, 3.55), (2.7, 5.20), [#tiny[事件 `e1`\ `ts = 102`]], bg: white)
  unit(draw, (3.0, 3.55), (5.4, 5.20), [#tiny[事件 `e2`\ `ts = 108`]], bg: white)
  unit(draw, (5.7, 3.55), (8.2, 5.20), [#tiny[乱序 `e3`\ `ts = 104`]], new: true)
  unit(draw, (8.5, 3.55), (10.9, 5.20), [#tiny[事件 `e4`\ `ts = 110`]], bg: white)

  unit(draw, (11.3, 3.55), (14.5, 5.20),
    [#tiny[水位线 `W(105)`\ `110 - 5 = 105`]], bg: accent.lighten(85%), c: accent, w: 0.9pt)

  unit(draw, (14.9, 3.55), (17.9, 5.20),
    [#tiny[超界迟到 `e5`\ `ts = 103`]], bg: amber.lighten(90%), c: amber)

  // 下层语义对比、窗口触发与迟到分流
  unit(draw, (0.0, 0.0), (5.8, 2.30),
    [#small[事件时间对比处理时间]\ #tiny[按源头发生时间戳归窗]\ #tiny[乱序与历史回放严格可重现]],
    bg: white, c: ink.lighten(25%))

  unit(draw, (6.3, 0.0), (12.3, 2.30),
    [#small[窗口 `[100, 105)` 触发输出]\ #tiny[`W(105)` 越过窗口右边界]\ #tiny[聚合 `{e1, e3}` 立即发射]],
    bg: okc.lighten(90%), c: okc)

  unit(draw, (12.8, 0.0), (18.2, 2.30),
    [#small[超界迟到安全兜底]\ #tiny[窗口已关闭，拒绝静默丢弃]\ #tiny[分流至侧输出流或宽限修正]],
    bg: amber.lighten(92%), c: amber)

  line((12.9, 3.55), (10.2, 2.30), stroke: 0.9pt + okc, mark: arrow(okc))
  line((16.4, 3.55), (15.8, 2.30), stroke: 0.9pt + amber, mark: arrow(amber))
})
