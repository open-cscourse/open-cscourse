#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  boxnode(draw, (0.0, 5.2), (3.4, 7.1),
    [异步复制\ 主落盘即回],
    bg: bad.lighten(92%), c: bad)

  boxnode(draw, (3.9, 5.2), (10.4, 7.1),
    small[主写完 WAL 即确认客户端\ 后台异步发往 B1、B2],
    bg: white, c: ink)

  boxnode(draw, (10.9, 5.2), (16.8, 7.1),
    small(text(fill: bad)[写延迟最低，主崩溃时\ 未传尾部丢失（RPO > 0）]),
    bg: bad.lighten(92%), c: bad)

  line((3.4, 6.15), (3.9, 6.15), stroke: 0.85pt + bad, mark: arrow(bad))
  line((10.4, 6.15), (10.9, 6.15), stroke: 0.85pt + bad, mark: arrow(bad))

  boxnode(draw, (0.0, 2.7), (3.4, 4.6),
    [半同步复制\ 多数派确认],
    bg: okcol.lighten(90%), c: okcol)

  boxnode(draw, (3.9, 2.7), (10.4, 4.6),
    small[主与至少 1 台最快备节点\ 落盘即确认客户端],
    bg: white, c: accent)

  boxnode(draw, (10.9, 2.7), (16.8, 4.6),
    small(text(fill: okcol)[屏蔽单台慢备机抖动\ 已确认零丢失（RPO = 0）]),
    bg: okcol.lighten(90%), c: okcol)

  line((3.4, 3.65), (3.9, 3.65), stroke: 0.85pt + okcol, mark: arrow(okcol))
  line((10.4, 3.65), (10.9, 3.65), stroke: 0.85pt + okcol, mark: arrow(okcol))

  boxnode(draw, (0.0, 0.2), (3.4, 2.1),
    [全同步复制\ 全员落盘],
    bg: accent.lighten(90%), c: accent)

  boxnode(draw, (3.9, 0.2), (10.4, 2.1),
    small[主等待全部备节点 B1、B2\ 均落盘后才回复客户端],
    bg: white, c: ink)

  boxnode(draw, (10.9, 0.2), (16.8, 2.1),
    small[RPO = 0，受最慢备机制约\ 任一备机宕机即阻塞写入],
    bg: muted, c: ink)

  line((3.4, 1.15), (3.9, 1.15), stroke: 0.85pt + accent, mark: arrow(accent))
  line((10.4, 1.15), (10.9, 1.15), stroke: 0.85pt + accent, mark: arrow(accent))
})
