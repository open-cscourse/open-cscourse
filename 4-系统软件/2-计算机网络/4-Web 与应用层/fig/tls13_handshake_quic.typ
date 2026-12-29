#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0.0, 0.0), (9.2, 6.35), radius: 0.12, fill: panel, stroke: 0.75pt + ink.lighten(45%))
  boxnode(draw, (0.5, 5.15), (3.3, 6.05), [客户端], fillc: white, strokec: ink)
  boxnode(draw, (5.9, 5.15), (8.7, 6.05), [服务端], fillc: accent.lighten(90%), strokec: accent)

  line((1.9, 5.15), (1.9, 0.35), stroke: (paint: muted, thickness: 0.7pt, dash: "dashed"))
  line((7.3, 5.15), (7.3, 0.35), stroke: (paint: muted, thickness: 0.7pt, dash: "dashed"))

  line((1.9, 4.35), (7.3, 4.00), stroke: 0.85pt + accent, mark: arrow(accent))
  content((4.6, 4.60), anchor: "center", small[ClientHello + ECDHE 公钥])

  line((7.3, 3.20), (1.9, 2.85), stroke: 0.85pt + purple, mark: arrow(purple))
  content((4.6, 3.45), anchor: "center", small(text(fill: purple)[ServerHello + 证书链签名]))

  boxnode(draw, (2.2, 1.65), (7.0, 2.45),
    small[验签通过，导出对称密钥],
    fillc: white, strokec: okcol)

  line((1.9, 1.00), (7.3, 0.65), stroke: 0.9pt + okcol, mark: arrow(okcol))
  content((4.6, 1.25), anchor: "center", small(text(fill: okcol)[1-RTT 发送 AEAD 加密请求]))

  rect((9.6, 0.0), (17.0, 6.35), radius: 0.12, fill: panel, stroke: 0.75pt + okcol.lighten(30%))
  boxnode(draw, (10.0, 4.45), (16.6, 6.00),
    small[TCP + TLS 1.3 分步握手需 2 RTT\ QUIC 融合传输与加密仅需 1 RTT],
    fillc: accent.lighten(90%), strokec: accent)

  boxnode(draw, (10.0, 2.25), (12.9, 3.90),
    small[UDP 报头\ 公开 CID],
    fillc: white, strokec: ink)

  boxnode(draw, (13.1, 2.25), (16.6, 3.90),
    small[TLS 1.3 密文区\ 包号 + 确认 + 流帧],
    fillc: okcol.lighten(88%), strokec: okcol, sw: 0.9pt)

  boxnode(draw, (10.0, 0.35), (16.6, 1.85),
    small[UDP 外壳穿透 NAT 与防火墙\ 加密控制头阻断中间盒协议僵化],
    fillc: white, strokec: okcol)
})
