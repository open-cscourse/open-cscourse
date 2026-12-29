#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 3.85), (17.6, 8.15), radius: 0.16, fill: panel, stroke: 0.75pt + muted.lighten(35%))
  content((8.8, 7.75), anchor: "center", text(weight: "bold", fill: ink)[节点三态转换机（任期逻辑时钟驱动）])

  boxnode(draw, (0.6, 5.15), (4.8, 6.95),
    small[追随者 Follower\ 被动响应心跳与拉票],
    bg: white, c: ink)

  boxnode(draw, (6.7, 5.15), (10.9, 6.95),
    small[候选人 Candidate\ `current_term + 1` 拉票],
    bg: accent.lighten(90%), c: accent)

  boxnode(draw, (12.8, 5.15), (17.0, 6.95),
    small[领导者 Leader\ 单向复制日志与发心跳],
    bg: okcol.lighten(90%), c: okcol)

  line((4.8, 6.15), (6.7, 6.15), stroke: 0.85pt + accent, mark: arrow(accent))
  content((5.75, 6.55), anchor: "center", tiny(text(fill: accent)[选举超时]))

  line((10.9, 6.15), (12.8, 6.15), stroke: 0.85pt + okcol, mark: arrow(okcol))
  content((11.85, 6.55), anchor: "center", tiny(text(fill: okcol)[获多数派票]))

  line((8.2, 6.95), (8.2, 7.38), (9.4, 7.38), (9.4, 6.95), stroke: 0.8pt + purple, mark: arrow(purple))
  content((10.65, 7.28), anchor: "west", tiny(text(fill: purple)[平票超时重选]))

  line((14.9, 5.15), (14.9, 4.35), (2.7, 4.35), (2.7, 5.15), stroke: (paint: bad, thickness: 0.85pt, dash: "dashed"), mark: arrow(bad))
  line((8.8, 5.15), (8.8, 4.35), stroke: (paint: bad, thickness: 0.85pt, dash: "dashed"))
  content((8.8, 4.08), anchor: "center", tiny(text(fill: bad)[发现更高任期号立即退回追随者]))

  rect((0, 0), (17.6, 3.50), radius: 0.16, fill: panel, stroke: 0.75pt + muted.lighten(35%))
  content((8.8, 3.12), anchor: "center", text(weight: "bold", fill: ink)[随机化选举超时 150..300 ms 破除平票活锁])

  boxnode(draw, (0.6, 1.65), (3.1, 2.55), small[节点 `S1`], bg: accent.lighten(90%), c: accent)
  line((3.3, 2.10), (8.6, 2.10), stroke: 1.1pt + accent, mark: arrow(accent))
  content((5.95, 2.42), anchor: "center", tiny(text(fill: accent)[采样 165 ms 率先超时拉票]))
  boxnode(draw, (8.8, 1.65), (17.0, 2.55), small[抢先收齐多数派当选，立刻广播心跳], bg: okcol.lighten(90%), c: okcol)

  boxnode(draw, (0.6, 0.40), (3.1, 1.30), small[节点 `S2`], bg: white, c: ink)
  line((3.3, 0.85), (12.2, 0.85), stroke: (paint: muted, thickness: 0.9pt, dash: "dashed"))
  content((7.6, 1.15), anchor: "center", tiny(text(fill: muted)[采样 275 ms 尚未到期，收到新主心跳重置定时器]))
  line((12.9, 1.65), (12.9, 1.00), stroke: 0.85pt + okcol, mark: arrow(okcol))
})
