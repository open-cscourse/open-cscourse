#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  boxnode(draw, (0.0, 4.2), (5.2, 6.8),
    small[主节点剥离非确定性输入\ 预求值时钟与随机源\ 固化参数 `(op, k, v, ts)`],
    bg: accent.lighten(90%), c: accent)

  boxnode(draw, (5.9, 4.2), (10.6, 6.8),
    small[确定性操作日志序列\ `#1 put k=init`\ `#2 append +50`],
    bg: white, c: accent)

  boxnode(draw, (11.3, 5.65), (16.8, 6.95),
    small[主状态机 $S_0 -> S_1 -> S_2$],
    bg: okcol.lighten(90%), c: okcol)

  boxnode(draw, (11.3, 4.05), (16.8, 5.35),
    small[备状态机 $S_0 -> S_1 -> S_2$],
    bg: okcol.lighten(90%), c: okcol)

  line((5.2, 5.5), (5.9, 5.5), stroke: 0.85pt + accent, mark: arrow(accent))
  line((10.6, 6.0), (11.3, 6.3), stroke: 0.85pt + okcol, mark: arrow(okcol))
  line((10.6, 5.0), (11.3, 4.7), stroke: 0.85pt + okcol, mark: arrow(okcol))

  line((0.0, 3.45), (16.8, 3.45), stroke: (paint: ink.lighten(55%), thickness: 0.7pt, dash: "dashed"))

  boxnode(draw, (0.0, 0.4), (7.1, 2.8),
    small(text(fill: bad)[分区左侧：旧主节点仍存活\ 槽位 9 写入 `x=100` 并确认客户端 A]),
    bg: bad.lighten(92%), c: bad)

  line((8.4, 3.05), (8.4, 2.1), stroke: (paint: bad, thickness: 1.2pt, dash: "dashed"))
  line((8.4, 1.1), (8.4, 0.15), stroke: (paint: bad, thickness: 1.2pt, dash: "dashed"))
  boxnode(draw, (7.35, 1.1), (9.45, 2.1),
    small(text(fill: bad)[心跳中断]),
    bg: white, c: bad)

  boxnode(draw, (9.7, 0.4), (16.8, 2.8),
    small(text(fill: bad)[分区右侧：备节点超时自行升主\ 槽位 9 写入 `x=200` 引发双主脑裂]),
    bg: bad.lighten(92%), c: bad)
})
