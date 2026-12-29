// TLS 1.3 单次往返（1-RTT）前向保密握手消息流与 0-RTT 早数据重放边界
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (17.6, 8.2), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)

  boxnode(draw, (0.6, 6.8), (4.6, 7.85), [客户端], bg: blue_bg, c: blue)
  boxnode(draw, (13.0, 6.8), (17.0, 7.85), [服务端], bg: green_bg, c: green)

  line((2.6, 6.8), (2.6, 2.0), stroke: (paint: slate, thickness: 0.85pt, dash: "dashed"))
  line((15.0, 6.8), (15.0, 2.0), stroke: (paint: slate, thickness: 0.85pt, dash: "dashed"))

  line((2.8, 5.95), (14.8, 5.65), stroke: 0.9pt + blue, mark: arrow(blue))
  content((8.8, 6.22), anchor: "center", small(text(fill: blue)[1. ClientHello + 随机数 + 临时公钥 $X = g^x$]))

  line((14.8, 4.7), (2.8, 4.4), stroke: 0.9pt + orange, mark: arrow(orange))
  content((8.8, 4.98), anchor: "center", small(text(fill: orange)[2a. ServerHello + 临时公钥 $Y = g^y$（HKDF 派生握手密钥）]))

  line((14.8, 3.5), (2.8, 3.2), stroke: 0.9pt + green, mark: arrow(green))
  content((8.8, 3.78), anchor: "center", small(text(fill: green)[2b. 密文证书 + 完整转录哈希签名 CertificateVerify + Finished]))

  line((2.8, 2.35), (14.8, 2.05), stroke: 0.9pt + blue, mark: arrow(blue))
  content((8.8, 2.62), anchor: "center", small(text(fill: blue)[3. 验签通过，1-RTT 发出 Finished 与加密业务请求]))

  boxnode(draw, (0.4, 0.3), (8.5, 1.7),
    small(text(fill: green)[握手后即刻抹除临时私钥 $(x, y)$\ 长期私钥日后失窃亦保历史前向保密]),
    bg: green_bg, c: green)

  boxnode(draw, (9.1, 0.3), (17.2, 1.7),
    small(text(fill: orange)[0-RTT 早数据未含服务端新鲜随机挑战\ 易遭截获重放，仅限幂等只读请求]),
    bg: orange_bg, c: orange)
})
