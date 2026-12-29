#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  boxnode(draw, (0.0, 4.9), (4.6, 6.6),
    [任播与智能 DNS\ 返回同城边缘 IP],
    fillc: purple.lighten(92%), strokec: purple)

  boxnode(draw, (5.6, 4.9), (17.0, 6.6),
    small[回源收敛与连接池复用\ 边缘合并并发未命中请求，保护源站带宽与连接池],
    fillc: panel, strokec: accent)

  boxnode(draw, (0.0, 0.8), (3.8, 3.2),
    [终端客户端\ 就近接入边缘],
    fillc: white, strokec: ink)

  boxnode(draw, (5.6, 0.4), (11.2, 3.8),
    small[同城边缘 CDN 缓存节点\ 保鲜期 max-age 内直接命中\ 期满带 ETag 发起条件校验],
    fillc: okcol.lighten(90%), strokec: okcol, sw: 0.9pt)

  boxnode(draw, (13.2, 0.4), (17.0, 3.8),
    small[源站反向代理网关\ TLS 卸载与七层路由\ 未改回 304 空体续期],
    fillc: accent.lighten(90%), strokec: accent)

  line((1.9, 3.2), (1.9, 4.9), stroke: 0.8pt + purple, mark: arrow(purple))
  content((2.85, 4.05), anchor: "center", small(text(fill: purple)[解析]))

  line((3.8, 2.4), (5.6, 2.4), stroke: 0.8pt + ink, mark: arrow(ink))
  line((5.6, 1.6), (3.8, 1.6), stroke: 0.85pt + okcol, mark: arrow(okcol))
  content((4.7, 2.82), anchor: "center", small[读请求])
  content((4.7, 1.15), anchor: "center", small(text(fill: okcol)[命中]))

  line((11.2, 2.6), (13.2, 2.6), stroke: 0.8pt + accent, mark: arrow(accent))
  line((13.2, 1.6), (11.2, 1.6), stroke: 0.85pt + okcol, mark: arrow(okcol))
  content((12.2, 3.02), anchor: "center", small[条件回源])
  content((12.2, 1.15), anchor: "center", small(text(fill: okcol)[304 / 200]))
})
