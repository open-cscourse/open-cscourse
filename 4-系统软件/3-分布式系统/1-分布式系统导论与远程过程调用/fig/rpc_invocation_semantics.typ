#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (5.5, 7.2), radius: 0.14, fill: panel, stroke: 0.7pt + border)
  content((2.75, 6.7), anchor: "center", [1. 不重试（至多一次）])

  boxnode(draw, (0.35, 4.7), (5.15, 6.0), small[单次发包\ 超时即报错], bg: white, c: ink)
  line((2.75, 4.7), (2.75, 4.1), stroke: 0.8pt + muted, mark: arrow(muted))
  boxnode(draw, (0.35, 2.6), (5.15, 4.1), small[执行 0 次或 1 次\ 无重复副作用], bg: okcol.lighten(91%), c: okcol)
  boxnode(draw, (0.35, 0.5), (5.15, 2.0), small[瞬时丢包即失败\ 可用性受损], bg: white, c: muted)

  rect((5.9, 0), (11.4, 7.2), radius: 0.14, fill: panel, stroke: 0.7pt + border)
  content((8.65, 6.7), anchor: "center", [2. 盲目重传（至少一次）])

  boxnode(draw, (6.25, 4.7), (11.05, 6.0), small[超时持续重传\ 直至收到响应], bg: white, c: ink)
  line((8.65, 4.7), (8.65, 4.1), stroke: 0.8pt + bad, mark: arrow(bad))
  boxnode(draw, (6.25, 2.6), (11.05, 4.1), small[回包丢失下重复扣款\ 500 -> 400 -> 300], bg: bad.lighten(92%), c: bad)
  boxnode(draw, (6.25, 0.5), (11.05, 2.0), small[仅适配天然幂等操作\ `put(k, v)` 或只读], bg: white, c: bad)

  rect((11.8, 0), (17.6, 7.2), radius: 0.14, fill: panel, stroke: 0.7pt + border)
  content((14.7, 6.7), anchor: "center", [3. 幂等键 + 持久化去重])

  boxnode(draw, (12.15, 4.7), (17.25, 6.0), small[携带 `(client_id, seq, ack)`\ 超时重传原序号], bg: accent.lighten(92%), c: accent)
  line((14.7, 4.7), (14.7, 4.1), stroke: 0.8pt + accent, mark: arrow(accent))
  boxnode(draw, (12.15, 2.6), (17.25, 4.1), small[首传业务变更与结果\ 同写 WAL 原子落盘], bg: okcol.lighten(91%), c: okcol)
  boxnode(draw, (12.15, 0.5), (17.25, 2.0), small[重传命中缓存回 400\ 按 `ack` 裁剪旧项], bg: accent.lighten(92%), c: accent)
})
