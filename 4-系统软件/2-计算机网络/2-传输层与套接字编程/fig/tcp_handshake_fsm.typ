// 4.2.2 TCP 三次握手双队列与四次挥手 2MSL 状态演化图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.18

  // 左栏 三次握手、ISN 交换与内核双队列 (0 .. 6.88)
  rect((0, 0.10), (6.88, 5.85), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((3.44, 5.55), anchor: "center", [*三次握手建连与内核双监听队列*])

  let cx = 1.10
  let sx = 5.30
  line((cx, 4.98), (cx, 0.68), stroke: 1.0pt + ink)
  line((sx, 4.98), (sx, 0.68), stroke: 1.0pt + ink)
  content((cx, 5.16), anchor: "center", tiny[*客户端*])
  content((sx, 5.16), anchor: "center", tiny[*服务端 (`LISTEN`)*])

  // 1. SYN
  unit(draw, (0.20, 4.35), (2.00, 4.80), tiny[`SYN_SENT`], new: true)
  line((cx, 4.28), (sx, 3.82), stroke: 0.85pt + accent, mark: arrow(accent))
  content((3.20, 4.25), anchor: "center", tiny[`SYN, seq=x` (随机 ISN)])

  // SYN Queue
  unit(draw, (3.92, 3.16), (6.68, 3.76), tiny[`SYN_RCVD` 入半连接池\ 或回无状态 SYN Cookie], bg: warn.lighten(90%), c: warn)

  // 2. SYN-ACK
  line((sx, 3.08), (cx, 2.62), stroke: 0.85pt + accent, mark: arrow(accent))
  content((3.20, 3.04), anchor: "center", tiny[`SYN+ACK, seq=y, ack=x+1`])

  // 3. ACK
  unit(draw, (0.20, 2.04), (2.00, 2.52), tiny[`ESTABLISHED`], bg: okcol.lighten(88%), c: okcol)
  line((cx, 1.96), (sx, 1.50), stroke: 0.85pt + okcol, mark: arrow(okcol))
  content((3.20, 1.92), anchor: "center", tiny[`ACK, seq=x+1, ack=y+1`])

  // Accept Queue
  unit(draw, (3.85, 0.82), (6.68, 1.44), tiny[晋升入全连接队列\ 供 `accept()` 摘取句柄], bg: okcol.lighten(88%), c: okcol)

  content((3.44, 0.40), anchor: "center", tiny[同步双向初始序列号、`MSS` 与窗口缩放选项])

  // 右栏 四次挥手全双工半关闭与 TIME_WAIT 2MSL (7.18 .. 14.18)
  rect((7.18, 0.10), (W, 5.85), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((10.68, 5.55), anchor: "center", [*四次挥手半关闭与 `TIME_WAIT` 双重保障*])

  let ax = 8.35
  let bx = 12.98
  line((ax, 4.98), (ax, 1.62), stroke: 1.0pt + ink)
  line((bx, 4.98), (bx, 1.62), stroke: 1.0pt + ink)
  content((ax, 5.16), anchor: "center", tiny[*主动关闭方*])
  content((bx, 5.16), anchor: "center", tiny[*被动关闭方*])

  // FIN 1
  unit(draw, (7.38, 4.44), (9.32, 4.86), tiny[`FIN_WAIT_1`], new: true)
  line((ax, 4.38), (bx, 4.06), stroke: 0.85pt + accent, mark: arrow(accent))
  content((10.66, 4.38), anchor: "center", tiny[1. `FIN, seq=u` (关发送向)])

  // ACK 1 & 半关闭单向续传
  unit(draw, (12.00, 3.60), (13.98, 4.02), tiny[`CLOSE_WAIT`], new: true)
  line((bx, 3.90), (ax, 3.64), stroke: 0.8pt + ink, mark: arrow(ink))
  content((10.66, 3.92), anchor: "center", tiny[2. `ACK, ack=u+1`])
  unit(draw, (7.38, 3.16), (9.32, 3.58), tiny[`FIN_WAIT_2`], new: true)
  line((bx, 3.44), (ax, 3.22), stroke: (paint: purple, thickness: 0.75pt, dash: "dashed"), mark: arrow(purple))
  content((10.75, 3.48), anchor: "center", tiny(text(fill: purple)[半关闭期仍可反向续传数据]))

  // FIN 2
  unit(draw, (12.00, 2.66), (13.98, 3.08), tiny[`LAST_ACK`], new: true)
  line((bx, 2.94), (ax, 2.64), stroke: 0.85pt + accent, mark: arrow(accent))
  content((10.66, 2.94), anchor: "center", tiny[3. `FIN, seq=w, ack=u+1`])

  // ACK 2 先发出，主动方落地 TIME_WAIT 框 (无箭头穿框)
  line((ax, 2.52), (bx, 2.16), stroke: 0.85pt + okcol, mark: arrow(okcol))
  content((10.82, 2.46), anchor: "center", tiny[4. `ACK, ack=w+1`])
  unit(draw, (7.38, 1.66), (9.32, 2.38), tiny[`TIME_WAIT`\ *静候 2MSL*], bg: warn.lighten(88%), c: warn)
  unit(draw, (12.00, 1.68), (13.98, 2.10), tiny[`CLOSED`], bg: okcol.lighten(88%), c: okcol)

  // 底部 2MSL 双重刚性理由框 (不用 1. 避免列表缩进溢出)
  unit(draw, (7.35, 0.26), (14.00, 1.44),
    tiny[*主动关闭方强制留守* $2"MSL"$ *的两项刚性使命*\
      一、兜底末次 `ACK` 丢失，重发确认响应重传 `FIN`\
      二、令旧连接网内游荡迟到报文段消亡，防污染新连接],
    bg: warn.lighten(92%), c: warn)
})
