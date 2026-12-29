#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (5.8, 7.2), radius: 0.14, fill: panel, stroke: 0.7pt + border)
  content((2.9, 6.7), anchor: "center", [单机本地调用])

  boxnode(draw, (0.4, 4.7), (5.4, 6.1),
    small[共享地址空间与电源],
    bg: white, c: ink)

  line((2.9, 4.7), (2.9, 4.0), stroke: 0.8pt + accent, mark: arrow(accent))

  boxnode(draw, (0.4, 2.4), (5.4, 4.0),
    small[全有或全无崩溃\ 正常返回 或 整机同毁],
    bg: accent.lighten(92%), c: accent)

  boxnode(draw, (0.4, 0.5), (5.4, 1.8),
    small[无半死悬空状态],
    bg: okcol.lighten(91%), c: okcol)

  rect((6.3, 0), (17.6, 7.2), radius: 0.14, fill: panel, stroke: 0.7pt + border)
  content((11.95, 6.7), anchor: "center", [跨网远程调用与超时三态模糊性])

  boxnode(draw, (6.7, 4.8), (8.9, 6.0), small[客户端\ 超时], bg: white, c: ink)
  line((8.9, 5.4), (10.7, 5.4), stroke: 0.85pt + bad, mark: arrow(bad))
  content((9.8, 5.8), anchor: "center", tiny(text(fill: bad)[去程丢包]))
  content((11.0, 5.4), anchor: "center", text(fill: bad)[×])
  boxnode(draw, (11.4, 4.8), (17.2, 6.0),
    small[真相 A 执行 0 次\ 请求未达或前置崩溃],
    bg: accent.lighten(92%), c: accent)

  boxnode(draw, (6.7, 2.6), (8.9, 3.8), small[客户端\ 超时], bg: white, c: ink)
  line((8.9, 3.45), (11.4, 3.45), stroke: 0.85pt + okcol, mark: arrow(okcol))
  line((11.4, 2.95), (9.6, 2.95), stroke: (paint: bad, thickness: 0.85pt, dash: "dashed"), mark: arrow(bad))
  content((9.3, 2.95), anchor: "center", text(fill: bad)[×])
  content((10.3, 2.55), anchor: "center", tiny(text(fill: bad)[回包丢失]))
  boxnode(draw, (11.4, 2.6), (17.2, 3.8),
    small[真相 B 已执行 1 次\ 已扣款落盘但回包丢失],
    bg: bad.lighten(92%), c: bad)

  boxnode(draw, (6.7, 0.5), (8.9, 1.7), small[客户端\ 超时], bg: white, c: ink)
  line((8.9, 1.35), (11.4, 1.35), stroke: 0.85pt + accent, mark: arrow(accent))
  line((11.4, 0.85), (8.9, 0.85), stroke: (paint: muted, thickness: 0.85pt, dash: "dashed"), mark: arrow(muted))
  content((10.15, 0.45), anchor: "center", tiny(text(fill: muted)[迟到回包]))
  boxnode(draw, (11.4, 0.5), (17.2, 1.7),
    small[真相 C 请求仍在途\ 远端 GC 停顿或排队],
    bg: white, c: muted)
})
