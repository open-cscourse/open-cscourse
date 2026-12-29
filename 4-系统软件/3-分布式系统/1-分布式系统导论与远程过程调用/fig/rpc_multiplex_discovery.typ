#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (8.9, 7.2), radius: 0.14, fill: panel, stroke: 0.7pt + border)
  content((4.45, 6.7), anchor: "center", [单连接 `request_id` 乱序多路复用])

  boxnode(draw, (0.35, 3.8), (3.0, 6.0),
    small[客户端挂起表\ `#1 -> Future1`\ `#2 -> Future2`],
    bg: accent.lighten(92%), c: accent)

  boxnode(draw, (5.9, 3.8), (8.55, 6.0),
    small[服务端协程池\ `#1` 慢查 80 ms\ `#2` 快读 5 ms],
    bg: okcol.lighten(91%), c: okcol)

  line((3.0, 5.4), (5.9, 5.4), stroke: 0.85pt + accent, mark: arrow(accent))
  content((4.45, 5.8), anchor: "center", tiny(text(fill: accent)[`Req#1`、`Req#2` 并发发包]))

  line((5.9, 4.35), (3.0, 4.35), stroke: 0.85pt + okcol, mark: arrow(okcol))
  content((4.45, 3.95), anchor: "center", tiny(text(fill: okcol)[`Resp#2` 越过 `#1` 先回]))

  boxnode(draw, (0.35, 0.5), (8.55, 3.1),
    small[单条长连接帧头携带 4 B `request_id`\ 乱序回包精准唤醒协程，消除应用层队头阻塞],
    bg: white, c: ink)

  rect((9.3, 0), (17.6, 7.2), radius: 0.14, fill: panel, stroke: 0.7pt + border)
  content((13.45, 6.7), anchor: "center", [服务注册发现与二选一（P2C）选路])

  boxnode(draw, (10.3, 5.1), (16.6, 6.15),
    small[服务注册中心（心跳租约摘除死节点）],
    bg: white, c: accent)

  boxnode(draw, (9.65, 1.3), (12.45, 3.8),
    small[客户端 P2C\ 随机抽 2 节点\ 选未决更少者],
    bg: accent.lighten(92%), c: accent)

  line((11.6, 5.1), (11.1, 3.8), stroke: (paint: accent, thickness: 0.75pt, dash: "dashed"), mark: arrow(accent))

  boxnode(draw, (13.8, 3.45), (17.25, 4.6), small[节点 1 慢 未决 18], bg: bad.lighten(92%), c: bad)
  boxnode(draw, (13.8, 1.95), (17.25, 3.1), small[节点 2 健 未决 1], bg: okcol.lighten(91%), c: okcol)
  boxnode(draw, (13.8, 0.45), (17.25, 1.6), small[节点 3 健 未决 2], bg: white, c: ink)

  line((12.45, 2.85), (13.8, 3.95), stroke: (paint: bad, thickness: 0.75pt, dash: "dashed"))
  line((12.45, 2.55), (13.8, 2.55), stroke: 0.95pt + okcol, mark: arrow(okcol))
})
