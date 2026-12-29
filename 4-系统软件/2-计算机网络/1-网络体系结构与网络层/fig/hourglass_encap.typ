#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  content((3.9, 7.35), anchor: "center", text(fill: accent)[IP 沙漏细腰解耦模型])
  content((12.9, 7.35), anchor: "center", [五层协议栈逐层首部封装])

  box(draw, (0.3, 5.75), (7.5, 6.85), small[应用层（HTTP / DNS / RPC）])
  box(draw, (1.0, 4.45), (6.8, 5.55), small[传输层（TCP / UDP / QUIC）])
  box(draw, (1.8, 3.05), (6.0, 4.25), small[网络层细腰\ IPv4 / IPv6 尽力转发], err: true, w: 1.0pt)
  box(draw, (1.0, 1.75), (6.8, 2.85), small[链路层（以太网 / Wi-Fi / 光纤）], hi: true)
  box(draw, (0.3, 0.45), (7.5, 1.55), small[物理层（双绞线 / 光纤 / 无线电）])

  line((0.3, 5.75), (1.8, 4.25), stroke: (paint: accent, thickness: 0.75pt, dash: "dashed"))
  line((7.5, 5.75), (6.0, 4.25), stroke: (paint: accent, thickness: 0.75pt, dash: "dashed"))
  line((1.8, 3.05), (0.3, 1.55), stroke: (paint: accent, thickness: 0.75pt, dash: "dashed"))
  line((6.0, 3.05), (7.5, 1.55), stroke: (paint: accent, thickness: 0.75pt, dash: "dashed"))

  // Encapsulation rows
  box(draw, (12.0, 5.80), (15.8, 6.80), small[应用报文 M], muted: true)

  line((13.9, 5.78), (13.9, 5.52), stroke: 0.8pt + ink, mark: arrow(ink))
  box(draw, (10.4, 4.50), (12.0, 5.50), small[TCP 头])
  box(draw, (12.0, 4.50), (15.8, 5.50), small[应用报文 M], muted: true)

  line((13.1, 4.48), (13.1, 4.22), stroke: 0.8pt + bad, mark: arrow(bad))
  box(draw, (9.0, 3.15), (10.4, 4.15), small[IP 头], err: true)
  box(draw, (10.4, 3.15), (12.0, 4.15), small[TCP 头])
  box(draw, (12.0, 3.15), (15.8, 4.15), small[应用报文 M], muted: true)

  line((12.8, 3.13), (12.8, 2.87), stroke: 0.8pt + accent, mark: arrow(accent))
  box(draw, (8.4, 1.80), (9.8, 2.80), small[帧头], hi: true)
  box(draw, (9.8, 1.80), (11.1, 2.80), small[IP 头], err: true)
  box(draw, (11.1, 1.80), (12.6, 2.80), small[TCP 头])
  box(draw, (12.6, 1.80), (15.8, 2.80), small[应用报文 M], muted: true)
  box(draw, (15.8, 1.80), (17.2, 2.80), small[FCS], hi: true)

  box(draw, (8.4, 0.45), (17.2, 1.50), small[交换机仅查帧头，路由器解封至 IP 头选路])
})
