// 4.2.2 端口五元组多路分用与监听套接字半连接/全连接双队列握手。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左区：二元组与五元组多路分用 (0 .. 8.8)
  rect((0, 0), (8.8, 7.2), radius: 0.16, fill: grey.lighten(60%), stroke: 0.75pt + ink.lighten(45%))
  content((4.4, 6.72), anchor: "center", [*端口多路分用*])

  boxnode(draw, (0.3, 2.8), (2.4, 4.4),
    small[网卡接收\ IP 分组],
    bg: white, c: ink)

  // UDP 分支
  line((2.4, 3.95), (3.1, 5.45), stroke: 0.85pt + purple, mark: arrow(purple))
  boxnode(draw, (3.1, 4.75), (8.5, 6.15),
    tiny[UDP 二元组 `(目的IP, 端口 53)`\ 汇入同一数据报套接字],
    bg: purple.lighten(92%), c: purple)

  // TCP 分支
  line((2.4, 3.35), (3.1, 3.35), stroke: 0.85pt + accent, mark: arrow(accent))
  boxnode(draw, (3.1, 2.45), (8.5, 4.20),
    tiny[TCP 五元组哈希查表\ `(源IP, 源端口, 目的IP, 443)`\ 区分同端口并发会话],
    bg: accent.lighten(90%), c: accent)

  line((4.5, 2.45), (4.35, 1.75), stroke: 0.8pt + okcol, mark: arrow(okcol))
  line((7.1, 2.45), (7.20, 1.75), stroke: 0.8pt + okcol, mark: arrow(okcol))

  boxnode(draw, (3.1, 0.45), (5.65, 1.75),
    tiny[连接句柄 `cfd1`\ 会话 A],
    bg: okcol.lighten(90%), c: okcol)
  boxnode(draw, (5.95, 0.45), (8.5, 1.75),
    tiny[连接句柄 `cfd2`\ 会话 B],
    bg: okcol.lighten(90%), c: okcol)

  // 右区：监听套接字双队列握手 (9.2 .. 17.2)
  rect((9.2, 0), (17.2, 7.2), radius: 0.16, fill: grey.lighten(60%), stroke: 0.75pt + ink.lighten(45%))
  content((13.2, 6.72), anchor: "center", [*监听句柄 `lfd` 双队列*])

  boxnode(draw, (9.6, 4.85), (16.8, 6.15),
    tiny[收 `SYN` 入半连接队列 (`SYN_RCVD`)\ 满载回无状态 SYN Cookie],
    bg: bad.lighten(92%), c: bad)

  line((13.2, 4.85), (13.2, 4.10), stroke: 0.85pt + accent, mark: arrow(accent))
  content((13.45, 4.48), anchor: "west", tiny[核验末次 `ACK`])

  boxnode(draw, (9.6, 2.70), (16.8, 4.05),
    tiny[晋升全连接队列 (`ESTABLISHED`)\ 上限受 `listen(backlog)` 约束],
    bg: accent.lighten(90%), c: accent)

  line((13.2, 2.70), (13.2, 1.95), stroke: 0.85pt + okcol, mark: arrow(okcol))
  content((13.45, 2.32), anchor: "west", tiny[调用 `accept(lfd)`])

  boxnode(draw, (9.6, 0.45), (16.8, 1.90),
    tiny[返回专属句柄 `cfd` 读写\ 监听句柄 `lfd` 留守迎客],
    bg: okcol.lighten(90%), c: okcol)
})
