// 4.2.2 三次握手防历史重复连接、四次挥手半关闭与 TIME_WAIT 保护。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左区：三次握手拦截历史迟到 SYN 与同步随机 ISN (0 .. 8.2)
  rect((0, 0), (8.2, 7.2), radius: 0.16, fill: grey.lighten(60%), stroke: 0.75pt + ink.lighten(45%))
  content((4.1, 6.74), anchor: "center", [*三次握手拦截历史迟到连接*])

  let cx = 1.6
  let sx = 6.6
  line((cx, 6.00), (cx, 0.55), stroke: 1.0pt + ink)
  line((sx, 6.00), (sx, 0.55), stroke: 1.0pt + ink)
  content((cx, 6.24), anchor: "center", tiny[*客户端*])
  content((sx, 6.24), anchor: "center", tiny[*服务端*])

  // 旧迟到 SYN 被客户端 RST 终止
  line((3.0, 5.85), (sx, 5.35), stroke: (paint: bad, thickness: 0.8pt, dash: "dashed"), mark: arrow(bad))
  content((4.3, 5.85), anchor: "center", tiny(text(fill: bad)[网内旧迟到 `SYN(seq=old)`]))
  line((sx, 5.15), (cx, 4.65), stroke: 0.8pt + bad, mark: arrow(bad))
  content((4.1, 5.12), anchor: "center", tiny[`SYN+ACK(ack=old+1)`])
  line((cx, 4.45), (sx, 3.95), stroke: 0.85pt + bad, mark: arrow(bad))
  content((4.1, 4.42), anchor: "center", tiny(text(fill: bad)[校验非当前序号，发 `RST` 撤除]))

  // 正常三次握手
  line((cx, 3.30), (sx, 2.75), stroke: 0.85pt + accent, mark: arrow(accent))
  content((4.1, 3.28), anchor: "center", tiny[1. 新连接 `SYN(seq=x)` 随机 ISN])
  line((sx, 2.50), (cx, 1.95), stroke: 0.85pt + accent, mark: arrow(accent))
  content((4.1, 2.48), anchor: "center", tiny[2. `SYN+ACK(seq=y, ack=x+1)`])
  line((cx, 1.70), (sx, 1.15), stroke: 0.85pt + okcol, mark: arrow(okcol))
  content((4.1, 1.68), anchor: "center", tiny[3. `ACK(ack=y+1)` 双向进入 `ESTABLISHED`])

  // 右区：四次挥手半关闭与 TIME_WAIT 2MSL (8.6 .. 17.2)
  rect((8.6, 0), (17.2, 7.2), radius: 0.16, fill: grey.lighten(60%), stroke: 0.75pt + ink.lighten(45%))
  content((12.9, 6.74), anchor: "center", [*四次挥手半关闭与 `TIME_WAIT` 保护*])

  let ax = 10.1
  let bx = 15.7
  line((ax, 6.00), (ax, 2.10), stroke: 1.0pt + ink)
  line((bx, 6.00), (bx, 2.10), stroke: 1.0pt + ink)
  content((ax, 6.24), anchor: "center", tiny[*主动关闭方*])
  content((bx, 6.24), anchor: "center", tiny[*被动关闭方*])

  line((ax, 5.75), (bx, 5.30), stroke: 0.85pt + accent, mark: arrow(accent))
  content((12.9, 5.74), anchor: "center", tiny[1. `FIN(seq=u)` 入 `FIN_WAIT_1`])

  line((bx, 5.05), (ax, 4.60), stroke: 0.8pt + ink, mark: arrow(ink))
  content((12.9, 5.04), anchor: "center", tiny[2. `ACK(ack=u+1)` 对端入 `CLOSE_WAIT`])

  line((bx, 4.25), (ax, 3.85), stroke: (paint: purple, thickness: 0.8pt, dash: "dashed"), mark: arrow(purple))
  content((12.9, 4.26), anchor: "center", tiny(text(fill: purple)[半关闭期仍可反向续传剩余数据]))

  line((bx, 3.50), (ax, 3.05), stroke: 0.85pt + accent, mark: arrow(accent))
  content((12.9, 3.48), anchor: "center", tiny[3. `FIN(seq=w)` 入 `LAST_ACK`])

  line((ax, 2.80), (bx, 2.35), stroke: 0.85pt + okcol, mark: arrow(okcol))
  content((12.9, 2.78), anchor: "center", tiny[4. `ACK(ack=w+1)` 被动方归 `CLOSED`])

  boxnode(draw, (9.0, 0.35), (16.8, 1.85),
    tiny[主动方驻留 `TIME_WAIT` 满 $2"MSL"$ (60 s)\ 兜底重传 `FIN` 并消亡网内残余游荡分段],
    bg: bad.lighten(92%), c: bad)
})
