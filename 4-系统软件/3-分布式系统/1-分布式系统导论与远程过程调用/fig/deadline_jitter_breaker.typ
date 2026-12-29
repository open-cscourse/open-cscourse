#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 4.3), (17.6, 7.3), radius: 0.14, fill: panel, stroke: 0.7pt + border)
  content((8.8, 6.85), anchor: "center", [尾部截止期超时传播（拦截下游无效僵尸请求）])

  boxnode(draw, (0.4, 4.65), (4.6, 6.35),
    small[网关 A 预算 100 ms\ 本地耗时 25 ms],
    bg: accent.lighten(92%), c: accent)
  line((4.6, 5.5), (6.4, 5.5), stroke: 0.85pt + accent, mark: arrow(accent))
  content((5.5, 5.9), anchor: "center", tiny(text(fill: accent)[余 72 ms]))

  boxnode(draw, (6.4, 4.65), (10.8, 6.35),
    small[聚合 B 停顿 75 ms\ 剩余预算耗尽],
    bg: bad.lighten(92%), c: bad)
  line((10.8, 5.5), (12.6, 5.5), stroke: (paint: bad, thickness: 0.85pt, dash: "dashed"), mark: arrow(bad))
  content((11.7, 5.9), anchor: "center", tiny(text(fill: bad)[余 0 ms]))

  boxnode(draw, (12.6, 4.65), (17.2, 6.35),
    small[存储 C 入口直接拦截\ `DEADLINE_EXCEEDED`],
    bg: okcol.lighten(91%), c: okcol)

  rect((0, 0), (7.6, 3.9), radius: 0.14, fill: panel, stroke: 0.7pt + border)
  content((3.8, 3.45), anchor: "center", [指数退避全抖动防重试风暴])

  boxnode(draw, (0.4, 1.75), (7.2, 3.0),
    small[在 `[0, min(cap, base * 2^k)]`\ 均匀随机采样，打散同步惊群],
    bg: accent.lighten(92%), c: accent)
  boxnode(draw, (0.4, 0.35), (7.2, 1.45),
    small[配合 10% 全局重试预算比率上限],
    bg: white, c: ink)

  rect((8.0, 0), (17.6, 3.9), radius: 0.14, fill: panel, stroke: 0.7pt + border)
  content((12.8, 3.45), anchor: "center", [三态熔断器状态机])

  boxnode(draw, (8.35, 1.85), (11.15, 3.0), small[闭合 Closed\ 正常放行], bg: okcol.lighten(91%), c: okcol)
  boxnode(draw, (14.45, 1.85), (17.25, 3.0), small[打开 Open\ 快速降级], bg: bad.lighten(92%), c: bad)
  boxnode(draw, (11.4, 0.3), (14.2, 1.45), small[半开 Half-Open\ 限量试探], bg: accent.lighten(92%), c: accent)

  line((11.15, 2.55), (14.45, 2.55), stroke: 0.8pt + bad, mark: arrow(bad))
  content((12.8, 2.9), anchor: "center", tiny(text(fill: bad)[失败率越界]))

  line((15.85, 1.85), (14.2, 0.85), stroke: 0.8pt + accent, mark: arrow(accent))
  content((15.95, 1.15), anchor: "center", tiny(text(fill: accent)[冷却到期]))

  line((13.6, 1.45), (14.7, 1.85), stroke: (paint: bad, thickness: 0.75pt, dash: "dashed"), mark: arrow(bad))
  content((12.8, 1.8), anchor: "center", tiny(text(fill: bad)[试探失败]))

  line((11.4, 0.85), (9.75, 1.85), stroke: 0.8pt + okcol, mark: arrow(okcol))
  content((9.65, 1.15), anchor: "center", tiny(text(fill: okcol)[试探成功]))
})
