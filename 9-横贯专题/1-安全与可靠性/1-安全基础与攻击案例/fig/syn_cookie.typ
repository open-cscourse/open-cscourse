// 9.1.1 无状态 SYN Cookie 的 32 位初始序号位域结构与零内存握手时序
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  // 顶部：32 位服务端初始序号位域结构
  rect((0, 4.35), (17.2, 6.35), radius: 0.16, fill: bg_blue.lighten(55%), stroke: 0.9pt + c_blue)
  content((8.6, 5.95), anchor: "center", small(text(fill: c_blue)[无状态 32 位服务端初始序号位域编码]))

  box_node(draw, (0.45, 4.60), (4.65, 5.55),
    small[`[31:27]` 5 位时间槽], tone: "blue", bg: white)
  box_node(draw, (4.65, 4.60), (9.05, 5.55),
    small[`[26:24]` 3 位 MSS 索引], tone: "green", bg: white)
  box_node(draw, (9.05, 4.60), (16.75, 5.55),
    small[`[23:0]` 24 位私钥 HMAC 截断认证码], tone: "blue")

  // 底部：三次握手零内存时序
  box_node(draw, (0.45, 3.25), (4.35, 4.05), small[外部客户端或伪造源], tone: "grey")
  box_node(draw, (7.65, 3.25), (11.15, 4.05), small[服务端协议栈], tone: "blue")

  line((2.40, 3.25), (2.40, 0.25), stroke: 0.9pt + c_grey)
  line((9.40, 3.25), (9.40, 0.25), stroke: 0.9pt + c_blue)

  // 第 1 步 SYN
  line((2.40, 2.65), (9.40, 2.65), stroke: 0.95pt + c_orange, mark: arrow(c_orange))
  content((5.90, 2.90), anchor: "center", tiny[`1. SYN (seq = client_isn)`])
  box_node(draw, (11.45, 2.25), (17.05, 3.05),
    small[算令牌并分配 0 字节内存], tone: "green")

  // 第 2 步 SYN+ACK
  line((9.40, 1.65), (2.40, 1.65), stroke: 0.95pt + c_blue, mark: arrow(c_blue))
  content((5.90, 1.90), anchor: "center", tiny[`2. SYN+ACK (seq = cookie)`])
  box_node(draw, (11.45, 1.25), (17.05, 2.05),
    small[伪造源无回包，零状态消耗], tone: "grey")

  // 第 3 步 ACK
  line((2.40, 0.65), (9.40, 0.65), stroke: 0.95pt + c_green, mark: arrow(c_green))
  content((5.90, 0.90), anchor: "center", tiny[`3. ACK (ack = cookie + 1)`])
  box_node(draw, (11.45, 0.25), (17.05, 1.05),
    small[核验时间槽与 HMAC 后建连], tone: "blue")
})
