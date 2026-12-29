// 4.2.2 单 TCP 字节流丢包队头阻塞对比用户态 QUIC 独立流与 1-RTT/0-RTT 握手。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左区：单 TCP 队头阻塞对比 QUIC 多流独立交付 (0 .. 9.3)
  rect((0, 0), (9.3, 7.0), radius: 0.16, fill: grey.lighten(60%), stroke: 0.75pt + ink.lighten(45%))
  content((4.65, 6.54), anchor: "center", [*队头阻塞对比 QUIC 多流复用*])

  // 上半：单条 TCP 连接队头阻塞
  content((4.65, 5.95), anchor: "center", tiny(text(fill: bad)[单条 TCP 字节流（首包丢失阻塞后续所有流）]))
  boxnode(draw, (0.35, 4.50), (3.15, 5.60),
    tiny[流 1 丢失\ 卡住 `rcv_nxt`],
    bg: bad.lighten(90%), c: bad)
  boxnode(draw, (3.25, 4.50), (6.05, 5.60),
    tiny[流 2 已达\ 被迫排队],
    bg: bad.lighten(94%), c: bad)
  boxnode(draw, (6.15, 4.50), (8.95, 5.60),
    tiny[流 3 已达\ 被迫排队],
    bg: bad.lighten(94%), c: bad)

  // 下半：UDP 承载用户态 QUIC 独立流
  content((4.65, 3.85), anchor: "center", tiny(text(fill: okcol)[用户态 QUIC（每流独立偏移，互不阻塞）]))
  boxnode(draw, (0.35, 2.55), (8.95, 3.50),
    tiny[流 1 丢失，仅流 1 等待重传],
    bg: bad.lighten(90%), c: bad)
  boxnode(draw, (0.35, 1.45), (8.95, 2.40),
    tiny[流 2 已达，立即交付应用],
    bg: okcol.lighten(90%), c: okcol)
  boxnode(draw, (0.35, 0.35), (8.95, 1.30),
    tiny[流 3 已达，立即交付应用],
    bg: okcol.lighten(90%), c: okcol)

  // 右区：TCP+TLS 串行握手对比 QUIC 1-RTT/0-RTT 加密握手 (9.7 .. 17.2)
  rect((9.7, 0), (17.2, 7.0), radius: 0.16, fill: grey.lighten(60%), stroke: 0.75pt + ink.lighten(45%))
  content((13.45, 6.54), anchor: "center", [*加密建连往返对比*])

  // 左小列：TCP + TLS
  boxnode(draw, (10.05, 4.55), (13.30, 5.85),
    tiny[TCP 握手\ `1 RTT`],
    bg: bad.lighten(92%), c: bad)
  line((11.67, 4.55), (11.67, 4.00), stroke: 0.8pt + bad, mark: arrow(bad))
  boxnode(draw, (10.05, 2.55), (13.30, 3.95),
    tiny[TLS 协商\ `1~2 RTT`],
    bg: bad.lighten(92%), c: bad)
  line((11.67, 2.55), (11.67, 2.00), stroke: 0.8pt + ink, mark: arrow(ink))
  boxnode(draw, (10.05, 0.40), (13.30, 1.95),
    tiny[共耗 `2~3 RTT`\ 才发业务数据],
    bg: white, c: ink)

  // 右小列：QUIC 合并 TLS 1.3
  boxnode(draw, (13.60, 3.55), (16.85, 5.85),
    tiny[QUIC 融合 TLS 1.3\ 首连 `1-RTT`\ 同包完成协商],
    bg: accent.lighten(90%), c: accent)
  line((15.22, 3.55), (15.22, 2.95), stroke: 0.85pt + okcol, mark: arrow(okcol))
  boxnode(draw, (13.60, 0.40), (16.85, 2.90),
    tiny[复用会话票据\ 达 `0-RTT` 恢复\ 首包捎带数据],
    bg: okcol.lighten(90%), c: okcol)
})
