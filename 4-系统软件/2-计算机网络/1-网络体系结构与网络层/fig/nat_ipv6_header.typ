#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0.1, 3.75), (17.3, 7.25), radius: 0.12, fill: accent.lighten(95%), stroke: 0.8pt + accent)
  content((8.7, 6.88), anchor: "center", text(fill: accent)[NAT 边界网关五元组端口映射与多机消歧])

  box(draw, (0.35, 5.40), (5.05, 6.60), small[内网主机 1\ `192.168.1.10:51234`])
  box(draw, (0.35, 3.95), (5.05, 5.15), small[内网主机 2\ `192.168.1.11:51234`])

  box(draw, (5.75, 3.95), (12.25, 6.60), small[NAT 网关公网 `198.51.100.7`\ `.10:51234 <-> :40001`\ `.11:51234 <-> :40002`], hi: true)

  box(draw, (12.95, 4.55), (17.05, 6.05), small[公网服务器\ `93.184.216.34:443`])

  line((5.07, 6.00), (5.73, 5.80), stroke: 0.85pt + accent, mark: arrow(accent))
  line((5.07, 4.55), (5.73, 4.75), stroke: 0.85pt + accent, mark: arrow(accent))
  line((12.27, 5.50), (12.93, 5.50), stroke: 0.85pt + bad, mark: arrow(bad))
  line((12.93, 5.05), (12.27, 5.05), stroke: 0.85pt + ink, mark: arrow(ink))

  rect((0.1, 0.20), (17.3, 3.45), radius: 0.12, fill: grey.lighten(60%), stroke: 0.8pt + ink)
  content((8.7, 3.08), anchor: "center", [IPv4 变长首部向 IPv6 定长 40 字节首部流化转发演进])

  box(draw, (0.4, 0.55), (8.0, 2.65), small[IPv4 首部（20 至 60 字节变长）\ 含途中路由器分片与逐跳首部校验和\ NAT 跨层改写端口并阻断外网主动入站], err: true)

  line((8.08, 1.60), (9.22, 1.60), stroke: 1.0pt + accent, mark: arrow(accent))

  box(draw, (9.3, 0.55), (17.0, 2.65), small[IPv6 首部（40 字节定长基首部）\ 128 位海量地址恢复端到端全局直达\ 免除途中分片与首部校验和，流水线线速解析], hi: true)
})
