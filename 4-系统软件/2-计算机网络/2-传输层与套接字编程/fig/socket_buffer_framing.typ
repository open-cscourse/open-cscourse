// 4.2.2 套接字读写缓冲区用户态与内核边界及长度前缀分帧。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左区：用户态与内核套接字读写缓冲区边界 (0 .. 8.8)
  rect((0, 0), (8.8, 7.1), radius: 0.16, fill: grey.lighten(60%), stroke: 0.75pt + ink.lighten(45%))
  content((4.4, 6.64), anchor: "center", [*用户态与内核缓冲区边界*])

  // 用户态 / 内核态分界虚线
  line((3.55, 6.15), (3.55, 1.80), stroke: (paint: ink.lighten(25%), thickness: 0.85pt, dash: "dashed"))
  content((1.80, 6.08), anchor: "center", tiny[*用户态*])
  content((6.10, 6.08), anchor: "center", tiny[*内核协议栈*])

  // 发送缓冲通路
  boxnode(draw, (0.35, 4.15), (3.15, 5.65),
    tiny[应用发送区\ `send(cfd)`],
    bg: white, c: accent)
  line((3.15, 4.90), (3.95, 4.90), stroke: 0.9pt + accent, mark: arrow(accent))
  boxnode(draw, (3.95, 4.05), (8.45, 5.75),
    tiny[发送缓冲 `SO_SNDBUF`\ 满则阻塞或回 `EAGAIN`],
    bg: accent.lighten(90%), c: accent)

  // 接收缓冲通路
  boxnode(draw, (0.35, 2.05), (3.15, 3.55),
    tiny[应用接收区\ `recv(cfd)`],
    bg: white, c: okcol)
  line((3.95, 2.80), (3.15, 2.80), stroke: 0.9pt + okcol, mark: arrow(okcol))
  boxnode(draw, (3.95, 1.95), (8.45, 3.65),
    tiny[接收缓冲 `SO_RCVBUF`\ 空则阻塞，收 `FIN` 回空串],
    bg: okcol.lighten(90%), c: okcol)

  boxnode(draw, (0.35, 0.35), (8.45, 1.60),
    tiny[`send` 返回仅代表拷入本机内核缓冲\ 绝不代表对端已收妥数据],
    bg: bad.lighten(92%), c: bad)

  // 右区：字节流拆包合并与定长长度前缀分帧 (9.2 .. 17.2)
  rect((9.2, 0), (17.2, 7.1), radius: 0.16, fill: grey.lighten(60%), stroke: 0.75pt + ink.lighten(45%))
  content((13.2, 6.64), anchor: "center", [*字节流粘连切分与长度前缀分帧*])

  boxnode(draw, (9.55, 5.00), (13.05, 6.05),
    tiny[消息 A (300 B)],
    bg: accent.lighten(90%), c: accent)
  boxnode(draw, (13.25, 5.00), (16.85, 6.05),
    tiny[消息 B (500 B)],
    bg: purple.lighten(92%), c: purple)

  line((11.6, 5.00), (11.6, 4.35), stroke: 0.85pt + bad, mark: arrow(bad))
  content((12.0, 4.68), anchor: "west", tiny(text(fill: bad)[按 MSS 合并切分]))

  boxnode(draw, (9.55, 3.25), (14.25, 4.28),
    tiny[首读 `A(300B)+B头(140B)`],
    bg: bad.lighten(90%), c: bad)
  boxnode(draw, (14.40, 3.25), (16.85, 4.28),
    tiny[次读 `B尾`],
    bg: bad.lighten(90%), c: bad)

  // 分帧结构
  boxnode(draw, (9.55, 1.85), (12.35, 2.90),
    tiny[4 B 大端头 `N`],
    bg: okcol.lighten(90%), c: okcol)
  boxnode(draw, (12.35, 1.85), (16.85, 2.90),
    tiny[`N` B 载荷 (`recv_exact`)],
    bg: white, c: okcol)

  boxnode(draw, (9.55, 0.35), (16.85, 1.60),
    tiny[用户态合包写入加 `TCP_NODELAY`\ 破除 Nagle 与延迟确认互锁],
    bg: accent.lighten(90%), c: accent)
})
