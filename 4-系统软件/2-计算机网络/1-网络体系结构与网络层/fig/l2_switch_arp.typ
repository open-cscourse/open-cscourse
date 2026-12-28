// 二层以太网帧格式、交换机源 MAC 自学习与 ARP 跨层地址解析流程图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.2

  // 顶部：以太网与 802.1Q VLAN 帧结构
  rect((0, 5.02), (W, 6.32), radius: 0.12, stroke: 0.85pt + ink, fill: grey.lighten(55%))
  content((W / 2, 6.02), anchor: "center", [*以太网帧结构与 IEEE 802.1Q 虚拟局域网（VLAN）标签*])

  unit(draw, (0.25, 5.16), (2.30, 5.76), tiny[*目的 MAC*\ 6 字节], bg: white, c: ink, w: 0.75pt)
  unit(draw, (2.30, 5.16), (4.35, 5.76), tiny[*源 MAC*\ 6 字节], new: true, w: 0.75pt)
  unit(draw, (4.35, 5.16), (6.95, 5.76), tiny[*802.1Q 标签*\ 4 字节含 VID], bg: warn.lighten(92%), c: warn, w: 0.75pt)
  unit(draw, (6.95, 5.16), (8.75, 5.76), tiny[*类型号*\ `0x0800`], bg: white, c: ink, w: 0.75pt)
  unit(draw, (8.75, 5.16), (12.15, 5.76), tiny[*网络层数据报载荷*\ 46 至 1500 字节 MTU], bg: white, c: accent, w: 0.75pt)
  unit(draw, (12.15, 5.16), (13.95, 5.76), tiny[*CRC-32*\ 4 字节], new: true, w: 0.75pt)

  // 左下：二层交换机自学习闭环
  rect((0, 0.10), (6.95, 4.78), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((3.47, 4.44), anchor: "center", text(fill: accent)[*二层交换机源 MAC 自学习与泛洪*])

  unit(draw, (0.25, 3.15), (2.22, 4.08),
    tiny[*主机 A（P1）*\ `aa:11` 发帧\ 寻 `bb:22`],
    bg: white, c: ink, w: 0.78pt)

  unit(draw, (2.56, 2.28), (4.68, 4.08),
    tiny[*二层交换芯片*\ 1. 学源 `aa:11`\ 2. 查目的表项\ 3. 未知则泛洪\ 已知则单播],
    new: true, w: 0.85pt)

  unit(draw, (5.02, 3.18), (6.72, 4.08),
    tiny[*主机 B（P2）*\ `bb:22` 应答\ 习得 `P2`],
    bg: white, c: accent, w: 0.78pt)

  unit(draw, (5.02, 2.12), (6.72, 3.02),
    tiny[*主机 C（P3）*\ `cc:33` 丢弃\ 泛洪探询帧],
    bg: grey.lighten(30%), c: ink.lighten(35%), w: 0.72pt)

  line((2.25, 3.60), (2.53, 3.60), stroke: 0.85pt + ink, mark: arrow(ink))
  line((4.71, 3.62), (4.99, 3.62), stroke: 0.85pt + accent, mark: arrow(accent))
  line((4.71, 2.70), (4.99, 2.58), stroke: (paint: warn, thickness: 0.75pt, dash: "dashed"), mark: arrow(warn))

  unit(draw, (0.25, 0.28), (6.72, 1.88),
    tiny[*动态自学习转发表（含超时老化计时器）*\
      入帧记录 `aa:11 -> P1`，B 应答后记录 `bb:22 -> P2`\
      此后双向单播直达，P3 零打扰；VLAN 按 VID 隔离广播域],
    bg: white, c: ink, w: 0.75pt)

  // 右下：ARP 跨层地址解析与跨子网网关衔接
  rect((7.20, 0.10), (W, 4.78), radius: 0.12, stroke: 0.85pt + ink, fill: grey.lighten(60%))
  content((10.70, 4.44), anchor: "center", [*ARP 局域网地址解析与跨网段改写*])

  unit(draw, (7.45, 2.95), (10.30, 4.08),
    tiny[*源主机 `10.0.1.2`*\ 网卡 `aa:11`\ 查 ARP 缓存未命中\ 发送广播请求],
    bg: white, c: ink, w: 0.78pt)

  unit(draw, (11.10, 2.95), (13.95, 4.08),
    tiny[*目标或默认网关*\ 接口 `10.0.1.1`\ 网卡 `dd:99`\ 核对 IP 单播应答],
    new: true, w: 0.82pt)

  line((10.33, 3.72), (11.07, 3.72), stroke: 0.85pt + warn, mark: arrow(warn))
  content((10.70, 3.94), anchor: "center", tiny(text(fill: warn)[广播问]))
  line((11.07, 3.24), (10.33, 3.24), stroke: 0.85pt + accent, mark: arrow(accent))
  content((10.70, 3.02), anchor: "center", tiny(text(fill: accent)[单播答]))

  unit(draw, (7.45, 1.62), (13.95, 2.72),
    tiny[*ARP 请求* 二层广播 `ff:ff:ff:ff:ff:ff` 寻 `10.0.1.1`\
      *ARP 应答* 单播回告 `dd:99`，源主机写入带生存期缓存],
    bg: white, c: accent, w: 0.75pt)

  unit(draw, (7.45, 0.28), (13.95, 1.42),
    tiny[*跨子网转发规律* 源与目的 IP 端到端不变（非 NAT）；\
      帧每跨越一跳路由器，源与目的 MAC 均按新链路逐跳重写],
    bg: warn.lighten(93%), c: warn, w: 0.75pt)
})
