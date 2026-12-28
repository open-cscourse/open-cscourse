// 4.2.1 网络体系结构与网络层开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.12
  let gap = 0.57
  let W = 4 * bw + 3 * gap  // 14.19 cm

  unit(draw, (0, 5.05), (W, 5.98),
    align(center)[*本节核心追问*\
      #small[异构物理链路如何经分层封装、二层局域交换与三层全局路由连接百亿主机与智算节点]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.05), (bw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、网络体系概述], [*分组交换与沙漏栈*],
      [统计复用分组交换机制 \ 四维延迟与带宽延迟积 \ IP 细腰沙漏与端到端]),
    (1 * (bw + gap), [二、链路与局域网], [*成帧交换与地址解析*],
      [以太网成帧与冗余校验 \ 源 MAC 自学习与 VLAN \ ARP 广播查询跨层衔接]),
    (2 * (bw + gap), [三、网际编址体系], [*CIDR 前缀与地址转换*],
      [IPv4 报头字段与防环 \ CIDR 聚合与最长匹配 \ NAT 端口映射与 IPv6]),
    (3 * (bw + gap), [四、转发与路由层], [*数据平面与域间路由*],
      [硬件转发与控制面分离 \ OSPF 最短路与 ECMP \ BGP 路径防环与策略]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([局域\ 落地], [跨域\ 寻址], [全网\ 选路])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.03, 2.88), (x_to - 0.03, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.35), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.49), anchor: "east", tiny[向上承载端到端传输与应用])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*承上启下的网络底座*\
      #small[向上支撑传输层可靠连接（4.2.2）与 Web 应用（4.2.4），向下衔接内核旁路与数据中心 RDMA（4.2.5）]],
    new: false, w: 0.85pt)
})
