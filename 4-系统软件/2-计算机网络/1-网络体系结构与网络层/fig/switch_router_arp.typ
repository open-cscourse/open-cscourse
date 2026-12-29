#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0.1, 0.2), (8.3, 7.2), radius: 0.12, fill: accent.lighten(95%), stroke: 0.8pt + accent)
  content((4.2, 6.82), anchor: "center", text(fill: accent)[子网 A 二层广播域（10.0.1.0/24）])

  box(draw, (0.4, 4.90), (3.8, 6.30), small[主机 A1 `10.0.1.2`\ MAC `aa:11`])
  box(draw, (0.4, 3.10), (3.8, 4.50), small[主机 A2 `10.0.1.3`\ MAC `bb:22`], muted: true)
  box(draw, (4.4, 3.10), (8.0, 6.30), small[二层交换机\ 学源 `aa:11 -> P1`\ 未知目的泛洪\ 已知目的单播], hi: true)

  line((3.82, 5.60), (4.38, 5.60), stroke: 0.85pt + accent, mark: arrow(accent))
  line((4.38, 3.80), (3.82, 3.80), stroke: (paint: bad, thickness: 0.8pt, dash: "dashed"), mark: arrow(bad))

  box(draw, (0.4, 0.55), (8.0, 2.55), small[ARP 广播查询默认网关 `10.0.1.1`\ 网关单播回告接口 MAC `dd:99`])

  box(draw, (8.8, 3.10), (12.2, 6.30), small[三层路由器\ 终结二层广播\ 查 IP 转发表\ 逐跳重写帧 MAC], err: true, w: 0.95pt)
  line((8.02, 4.70), (8.78, 4.70), stroke: 0.9pt + ink, mark: arrow(ink))

  rect((12.7, 2.7), (17.3, 7.2), radius: 0.12, fill: grey.lighten(60%), stroke: 0.8pt + ink)
  content((15.0, 6.82), anchor: "center", [子网 B（203.0.113.0/24）])
  box(draw, (13.0, 3.50), (17.0, 5.80), small[远端主机\ `203.0.113.45`\ MAC `ee:88`])
  line((12.22, 4.70), (12.98, 4.70), stroke: 0.9pt + accent, mark: arrow(accent))

  box(draw, (8.8, 0.55), (17.3, 2.30), small[源宿 IP 端到端不变，外层帧 MAC 逐跳改写], hi: true)
})
