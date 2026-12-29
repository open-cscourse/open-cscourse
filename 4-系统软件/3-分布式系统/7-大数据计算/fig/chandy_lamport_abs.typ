// 4.3.7 Chandy-Lamport 分布式异步屏障快照与多通道屏障对齐图。
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  // 左列双输入源通道
  unit(draw, (0.0, 3.55), (4.8, 5.55),
    [#tiny[快通道源 0（偏移已记）\ 屏障 `b_n` 已率先送达]], bg: white, c: accent)

  unit(draw, (0.0, 0.55), (4.8, 2.55),
    [#tiny[慢通道源 1（偏移已记）\ 屏障 `b_n` 随流刚抵达]], bg: white, c: okc)

  // 快通道对齐缓冲区
  unit(draw, (5.5, 3.55), (9.4, 5.55),
    [#tiny[快通道对齐缓冲区\ 暂存 `b_n` 之后新记录]], bg: amber.lighten(90%), c: amber)

  // 中间有状态合流算子
  unit(draw, (10.1, 0.55), (14.3, 5.55),
    [#small[有状态合流算子]\ #tiny[双通道 `b_n` 对齐瞬间]\ #tiny[写时复制截取一致状态]\ #tiny[排空缓冲继续主流水线]],
    bg: okc.lighten(92%), c: okc, w: 0.9pt)

  // 右列下游汇与异步持久化
  unit(draw, (15.0, 3.45), (18.2, 5.55),
    [#tiny[下游事务汇算子\ 广播 `b_n` 两阶段提交]], bg: white, c: okc)

  unit(draw, (15.0, 0.55), (18.2, 2.65),
    [#tiny[可靠检查点存储\ 后台异步刷写快照]], bg: soft, c: ink.lighten(25%))

  line((4.8, 4.55), (5.5, 4.55), stroke: 0.85pt + amber, mark: arrow(amber))
  line((9.4, 4.55), (10.1, 4.20), stroke: 0.85pt + amber, mark: arrow(amber))
  line((4.8, 1.55), (10.1, 1.85), stroke: 0.9pt + okc, mark: arrow(okc))
  line((14.3, 4.50), (15.0, 4.50), stroke: 0.85pt + okc, mark: arrow(okc))
  line((14.3, 1.60), (15.0, 1.60), stroke: (paint: ink, thickness: 0.8pt, dash: "dashed"), mark: arrow(ink))
})
