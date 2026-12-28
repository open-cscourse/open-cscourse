// 4.3.7 流式计算事件时间水位线窗口触发与异步屏障快照机制图。
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 上半层 事件时间乱序流、水位线与窗口聚合
  rect((0.0, 3.12), (14.0, 6.28), radius: 0.12, fill: soft, stroke: 0.75pt + accent)
  content((7.0, 5.98), [#small[*事件时间乱序数据流、单调水位线推进与滚动窗口触发（设最大乱序容忍度 $Delta = 5$）*]])

  content((1.05, 5.52), [#tiny[*按到达次序* `->`]])
  unit(draw, (0.22, 4.42), (1.66, 5.26), [#tiny[事件 `e1`\ `ts = 102`]], bg: white)
  unit(draw, (1.84, 4.42), (3.28, 5.26), [#tiny[事件 `e2`\ `ts = 108`]], bg: white)
  unit(draw, (3.46, 4.42), (4.90, 5.26), [#tiny[乱序 `e3`\ `ts = 104`]], new: true)
  unit(draw, (5.08, 4.42), (6.52, 5.26), [#tiny[事件 `e4`\ `ts = 110`]], bg: white)

  // 水位线令牌 W(105) (宽 1.98 cm，高 1.18 cm 容纳 3 行)
  unit(draw, (6.72, 4.26), (8.70, 5.44),
    [#tiny[*水位线 `W(105)`*\ $110 - 5 = 105$\ 越过窗口右界]], bg: accent.lighten(85%), c: accent, w: 0.9pt)

  // 紧邻触发的窗口 [100, 105) (宽 2.38 cm，高 1.18 cm 容纳 3 行)
  unit(draw, (9.12, 4.26), (11.50, 5.44),
    [#tiny[*窗口 `[100, 105)`*\ 收齐 `{e1, e3}`\ 见 `W` 立即输出]], bg: okc.lighten(88%), c: okc)

  line((8.70, 4.85), (9.12, 4.85), stroke: 0.85pt + okc, mark: arrow(okc))

  // 窗口输出之后才抵达的超界迟到事件 (宽 2.08 cm，高 1.18 cm 容纳 3 行)
  unit(draw, (11.72, 4.26), (13.80, 5.44),
    [#tiny[*超界迟到 `e5`*\ `ts = 103 < 105`\ 宽限或侧输出]], bg: amber.lighten(90%), c: amber)

  // 上半层底部两行说明条 (宽 13.58 cm，每行 <= 48 汉字，高 0.86 cm)
  unit(draw, (0.22, 3.26), (13.80, 4.08),
    [#tiny[多输入合流算子取各通道水位线最小值 $W = min_i W_i$ 推进事件时钟，确保慢通道旧事件未遗漏]\ #tiny[在 `W(105)` 触发窗口后才到达的超界迟到事件 `e5`，按允许迟到宽限期触发增量修正或分流至侧输出流]],
    bg: white, c: ink.lighten(35%), w: 0.6pt)

  // 下半层 Chandy-Lamport 异步屏障快照 (ABS) 与精确一次状态一致性
  rect((0.0, 0.05), (14.0, 2.88), radius: 0.12, fill: okc.lighten(95%), stroke: 0.75pt + okc)
  content((7.0, 2.60), [#small[*异步屏障快照（ABS）与多输入屏障对齐实现端到端精确一次状态一致性*]])

  unit(draw, (0.22, 1.54), (3.58, 2.30),
    [#tiny[*快通道源 1*（偏移已记）\ 屏障 `b_n` 已先抵达下游]], bg: white, c: accent)

  unit(draw, (0.22, 0.36), (3.58, 1.12),
    [#tiny[*慢通道源 2*（偏移已记）\ 屏障 `b_n` 随流刚刚抵达]], bg: white, c: okc)

  unit(draw, (3.98, 1.54), (6.52, 2.30),
    [#tiny[*对齐暂存缓冲*\ 挂起快照 `n+1` 记录]], bg: amber.lighten(92%), c: amber)

  unit(draw, (6.92, 0.36), (10.55, 2.30),
    [#tiny[*有状态合流算子*\ 双通道 `b_n` 对齐瞬间\ 建写时复制本地快照\ 后台*异步刷写*持久存储\ 释放缓冲并广播 `b_n`]],
    bg: white, c: okc, w: 0.85pt)

  unit(draw, (10.95, 1.44), (13.80, 2.30),
    [#tiny[*事务汇算子 Sink*\ 收齐 `b_n` 两阶段提交]], bg: okc.lighten(88%), c: okc)

  unit(draw, (10.95, 0.36), (13.80, 1.22),
    [#tiny[*持久化检查点库*\ 崩溃后全图回滚至 `n`]], bg: soft, c: ink.lighten(25%))

  line((3.58, 1.92), (3.98, 1.92), stroke: 0.8pt + amber, mark: arrow(amber))
  line((6.52, 1.92), (6.92, 1.75), stroke: 0.8pt + amber, mark: arrow(amber))
  line((3.58, 0.74), (6.92, 0.92), stroke: 0.85pt + okc, mark: arrow(okc))
  line((10.55, 1.85), (10.95, 1.85), stroke: 0.85pt + okc, mark: arrow(okc))
  line((10.55, 0.79), (10.95, 0.79), stroke: (paint: ink, thickness: 0.75pt, dash: "dashed"), mark: arrow(ink))
})
