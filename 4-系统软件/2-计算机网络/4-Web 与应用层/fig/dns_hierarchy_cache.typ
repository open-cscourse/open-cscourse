#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  boxnode(draw, (0.0, 2.0), (3.6, 4.7),
    [客户端主机\ 存根解析器],
    fillc: panel, strokec: ink)

  boxnode(draw, (6.0, 1.85), (10.6, 4.85),
    [本地递归解析器\ 按 TTL 缓存授权链\ 命中直接毫秒级返回],
    fillc: accent.lighten(90%), strokec: accent, sw: 0.9pt)

  boxnode(draw, (0.0, 0.0), (10.6, 1.45),
    small[TTL 缓存截断机制\ 常规查询复用顶级域与权威 NS 缓存以跳过根查询],
    fillc: okcol.lighten(92%), strokec: okcol)

  boxnode(draw, (13.0, 4.7), (17.0, 6.25),
    [根域名服务器 `.`\ 引荐顶级域 NS],
    fillc: bad.lighten(92%), strokec: bad)

  boxnode(draw, (13.0, 2.45), (17.0, 4.0),
    [顶级域服务器 `.edu`\ 引荐二级权威 NS],
    fillc: purple.lighten(92%), strokec: purple)

  boxnode(draw, (13.0, 0.0), (17.0, 1.75),
    [权威域名服务器\ 回 CNAME 或 A 记录],
    fillc: okcol.lighten(90%), strokec: okcol)

  line((3.6, 3.85), (6.0, 3.85), stroke: 0.85pt + ink, mark: arrow(ink))
  content((4.8, 4.25), anchor: "center", small[1. 递归查询])

  line((6.0, 2.85), (3.6, 2.85), stroke: 0.85pt + okcol, mark: arrow(okcol))
  content((4.8, 2.42), anchor: "center", small(text(fill: okcol)[8. 最终 IP]))

  line((10.6, 4.35), (13.0, 5.65), stroke: 0.8pt + bad, mark: arrow(bad))
  line((13.0, 5.20), (10.6, 3.90), stroke: (paint: bad, thickness: 0.75pt, dash: "dashed"), mark: arrow(bad))
  content((11.6, 5.55), anchor: "center", small(text(fill: bad)[2-3. 迭代]))

  line((10.6, 3.45), (13.0, 3.45), stroke: 0.8pt + purple, mark: arrow(purple))
  line((13.0, 3.00), (10.6, 3.00), stroke: (paint: purple, thickness: 0.75pt, dash: "dashed"), mark: arrow(purple))
  content((11.8, 3.82), anchor: "center", small(text(fill: purple)[4-5. 迭代]))

  line((10.6, 2.45), (13.0, 1.20), stroke: 0.8pt + okcol, mark: arrow(okcol))
  line((13.0, 0.75), (10.6, 2.00), stroke: (paint: okcol, thickness: 0.75pt, dash: "dashed"), mark: arrow(okcol))
  content((12.0, 0.78), anchor: "center", small(text(fill: okcol)[6-7. 迭代]))
})
