// 4.2.2 接收通告窗口流控对比拥塞控制 AIMD 锯齿及 BBR 带宽延迟积探测。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左区：双窗口约束与接收端通告流控 (0 .. 8.3)
  rect((0, 0), (8.3, 7.0), radius: 0.16, fill: grey.lighten(60%), stroke: 0.75pt + ink.lighten(45%))
  content((4.15, 6.54), anchor: "center", [*通告流控与拥塞窗口双重约束*])

  boxnode(draw, (0.30, 4.40), (3.30, 5.95),
    tiny[发送在途上限\ `min(cwnd,rwnd)`],
    bg: accent.lighten(90%), c: accent)

  line((3.30, 5.18), (3.65, 5.18), stroke: 0.85pt + ink, mark: arrow(ink))

  boxnode(draw, (3.65, 4.40), (5.80, 5.95),
    tiny[路由器队列\ 拥塞窗 `cwnd`],
    bg: bad.lighten(90%), c: bad)

  line((5.80, 5.18), (6.15, 5.18), stroke: 0.85pt + ink, mark: arrow(ink))

  boxnode(draw, (6.15, 4.40), (8.00, 5.95),
    tiny[接收缓冲\ 通告 `rwnd`],
    bg: okcol.lighten(90%), c: okcol)

  line((7.08, 4.40), (7.08, 3.85), (1.80, 3.85), (1.80, 4.40),
    stroke: (paint: okcol, thickness: 0.8pt, dash: "dashed"), mark: arrow(okcol))
  content((4.25, 3.55), anchor: "center", tiny(text(fill: okcol)[首部回告 `rwnd`（零窗口发 1 B 探测）]))

  // 接收缓冲区划分
  boxnode(draw, (0.35, 1.95), (4.10, 3.05),
    tiny[未读积压 $B_"unread"$\ 待 `recv` 取走],
    bg: purple.lighten(92%), c: purple)
  boxnode(draw, (4.10, 1.95), (7.95, 3.05),
    tiny[空闲通告 `rwnd`\ $R_"buf" - B_"unread"$],
    bg: okcol.lighten(90%), c: okcol)

  boxnode(draw, (0.35, 0.35), (7.95, 1.65),
    tiny[流控防单接收端缓冲溢出\ 拥塞控制防多流挤垮共享队列],
    bg: white, c: ink)

  // 右区：AIMD 锯齿缓冲膨胀对比 BBR 锚定 BDP (8.7 .. 17.2)
  rect((8.7, 0), (17.2, 7.0), radius: 0.16, fill: grey.lighten(60%), stroke: 0.75pt + ink.lighten(45%))
  content((12.95, 6.54), anchor: "center", [*AIMD 锯齿对比 BBR 探测*])

  let ox = 9.75
  let oy = 2.45
  line((ox, oy), (16.75, oy), stroke: 0.85pt + ink, mark: arrow(ink))
  line((ox, oy), (ox, 5.95), stroke: 0.85pt + ink, mark: arrow(ink))
  content((16.65, 2.15), anchor: "east", tiny[轮次 (RTT)])
  content((9.60, 5.80), anchor: "east", tiny[在途])

  // 1 BDP 线与深队列满线
  line((ox, 3.70), (16.10, 3.70), stroke: (paint: okcol, thickness: 0.85pt, dash: "dashed"))
  content((16.85, 3.70), anchor: "east", tiny(text(fill: okcol)[`1 BDP`]))

  line((ox, 5.45), (16.50, 5.45), stroke: (paint: bad, thickness: 0.8pt, dash: "dotted"))
  content((16.70, 5.72), anchor: "east", tiny(text(fill: bad)[深队列满丢包]))

  // AIMD 锯齿曲线
  line((ox, 2.65), (10.3, 3.00), (10.8, 3.75), (11.9, 5.45), (12.1, 3.95),
    (13.9, 5.45), (14.1, 3.95), (15.8, 5.45), (16.0, 3.95),
    stroke: 1.1pt + bad)
  content((10.0, 5.12), anchor: "west", tiny(text(fill: bad)[AIMD 锯齿]))

  // BBR 探测曲线
  line((ox, 2.68), (10.5, 3.85), (10.9, 3.65), (13.1, 3.70), (13.45, 4.10), (13.8, 3.62), (16.0, 3.70),
    stroke: 1.2pt + accent)
  content((13.3, 3.12), anchor: "center", tiny(text(fill: accent)[*BBR 探测锚定 `1 BDP`*]))

  boxnode(draw, (9.05, 0.35), (16.85, 1.75),
    tiny[AIMD 靠溢出丢包减速诱发高排队延迟\ BBR 测带宽与最小往返，兼得高吞吐低延迟],
    bg: accent.lighten(90%), c: accent)
})
