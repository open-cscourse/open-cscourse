#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  boxnode(draw, (0.0, 2.1), (3.5, 4.35),
    [突发写流量\ #tiny[秒杀下单请求]\ #tiny[瞬时洪峰涌入]],
    bg: amb.lighten(90%), c: amb)

  rect((4.35, 1.45), (9.15, 5.15), radius: 0.14, fill: soft, stroke: 0.8pt + accent)
  content((6.75, 4.82), [#small[异步队列削峰填谷]])

  boxnode(draw, (4.75, 3.65), (8.75, 4.45), [#small[分区 P0 顺序日志]], new: true)
  boxnode(draw, (4.75, 2.65), (8.75, 3.45), [#small[分区 P1 顺序日志]], new: true)
  boxnode(draw, (4.75, 1.65), (8.75, 2.45), [#small[分区 P2 顺序日志]], new: true)

  rect((10.05, 1.75), (13.75, 5.15), radius: 0.14, fill: soft, stroke: 0.7pt + grey)
  content((11.9, 4.82), [#small[消费者组并发拉取]])

  boxnode(draw, (10.4, 3.5), (13.4, 4.4), [#small[消费者 C1]], bg: white)
  boxnode(draw, (10.4, 2.05), (13.4, 2.95), [#small[消费者 C2]], bg: white)

  boxnode(draw, (14.6, 2.35), (17.7, 4.55),
    [幂等落库\ #tiny[唯一业务键去重]\ #tiny[恒速平稳写入]],
    bg: okc.lighten(90%), c: okc)

  boxnode(draw, (10.05, 0.0), (17.7, 1.25),
    [死信队列 DLQ 隔离异常消息\ #tiny[超最大重试上限后转入人工与补偿审计]],
    bg: bad.lighten(90%), c: bad)

  line((3.5, 3.22), (4.35, 3.22), stroke: 1.0pt + amb, mark: arrow(amb))
  line((8.75, 4.05), (10.4, 4.05), stroke: 0.85pt + accent, mark: arrow(accent))
  line((8.75, 3.05), (10.4, 3.85), stroke: 0.85pt + accent, mark: arrow(accent))
  line((8.75, 2.05), (10.4, 2.5), stroke: 0.85pt + accent, mark: arrow(accent))
  line((13.75, 3.45), (14.6, 3.45), stroke: 0.9pt + okc, mark: arrow(okc))
  line((11.9, 1.75), (11.9, 1.25), stroke: (paint: bad, thickness: 0.85pt, dash: "dashed"), mark: arrow(bad))
})
