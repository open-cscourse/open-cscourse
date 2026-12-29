// 9.1.1 伪造源地址反射放大分布式拒绝服务的非对称带宽汇聚机理
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  // 左侧僵尸网络
  box_node(draw, (0.2, 1.45), (4.45, 4.75),
    small[物联网僵尸网络\ 20,000 台弱口令终端\ 单机上行仅 1 Mbps\ 伪造源 IP 为目标地址],
    tone: "orange")

  // 接入网 BCP 38 校验提示与查询箭头
  box_node(draw, (5.25, 0.30), (11.25, 1.18),
    tiny[BCP 38 源地址过滤可源头拦截], tone: "green")

  line((4.45, 3.55), (6.65, 4.25), stroke: 0.95pt + c_orange, mark: arrow(c_orange))
  line((4.45, 2.65), (6.65, 2.25), stroke: 0.95pt + c_orange, mark: arrow(c_orange))
  content((5.50, 4.35), anchor: "center", tiny(text(fill: c_orange)[60 B 短查询]))

  // 中间开放反射器群
  box_node(draw, (6.65, 3.45), (11.25, 5.15),
    small[开放 DNS 解析器群\ 响应字节放大约 50 倍], tone: "blue", bg: white)

  box_node(draw, (6.65, 1.50), (11.25, 3.15),
    small[开放 NTP 时间服务器\ 历史列表高倍反射], tone: "blue", bg: white)

  // 汇聚放大响应洪流
  line((11.25, 4.30), (12.95, 4.10), stroke: 1.5pt + bad, mark: arrow(bad))
  line((11.25, 2.35), (12.95, 3.65), stroke: 1.5pt + bad, mark: arrow(bad))
  content((12.10, 4.65), anchor: "center", tiny(text(fill: bad)[3000 B 响应]))

  // 右侧受害目标与任意播清洗
  box_node(draw, (12.95, 2.85), (17.20, 5.15),
    small[受害者边界链路\ 汇聚洪流达 1 Tbps\ 占满机房上联带宽], tone: "orange")

  box_node(draw, (12.95, 0.55), (17.20, 2.35),
    small[任意播全球清洗中心\ BGP 牵引就近稀释], tone: "green")

  line((15.08, 2.85), (15.08, 2.35), stroke: (paint: c_green, thickness: 0.95pt, dash: "dashed"), mark: arrow(c_green))
})
