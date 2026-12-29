#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  rect((0.0, 2.2), (17.6, 5.15), radius: 0.14, fill: soft, stroke: 0.7pt + grey)
  content((8.8, 4.82), [并行扇出尾延迟 $1 - (1 - p)^m$ 与 P95 对冲请求截尾时序])

  rect((0.8, 3.98), (14.4, 4.52), radius: 0.08, fill: bad.lighten(88%), stroke: 0.75pt + bad)
  content((7.6, 4.25), [#small[副本 1 遇瞬态停顿（原耗时 160 ms，快响应到达后取消）]])

  line((5.6, 4.58), (5.6, 2.72), stroke: (paint: accent, thickness: 0.85pt, dash: "dashed"))

  rect((5.6, 3.25), (10.1, 3.79), radius: 0.08, fill: okc.lighten(86%), stroke: 0.8pt + okc)
  content((7.85, 3.52), [#small[副本 2 对冲快响应]])

  line((0.8, 2.72), (16.5, 2.72), stroke: 0.8pt + ink, mark: arrow(ink))
  content((1.1, 2.44), [#tiny[0 ms]])
  content((5.6, 2.44), [#tiny[15 ms (P95 补发)]])
  content((10.1, 2.44), [#tiny[25 ms 返回]])
  content((14.4, 2.44), [#tiny[160 ms]])

  boxnode(draw, (0.0, 0.0), (5.2, 1.75),
    [令牌桶与滑窗限流\ #tiny[削平突发入口洪峰]\ #tiny[超额流量立即拒绝]],
    new: true)

  boxnode(draw, (6.2, 0.0), (11.4, 1.75),
    [舱壁线程池隔离\ #tiny[按依赖划分独立池]\ #tiny[阻断慢调用传染链]],
    bg: amb.lighten(90%), c: amb)

  boxnode(draw, (12.4, 0.0), (17.6, 1.75),
    [熔断与快速降级\ #tiny[错误超阈值即开路]\ #tiny[秒返兜底静态响应]],
    bg: bad.lighten(90%), c: bad)

  line((5.2, 0.88), (6.2, 0.88), stroke: 0.9pt + accent, mark: arrow(accent))
  line((11.4, 0.88), (12.4, 0.88), stroke: 0.9pt + amb, mark: arrow(amb))
})
