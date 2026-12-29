#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左栏：投递写与非投递读切分事务（0 .. 8.2）
  rect((0, 0), (8.2, 7.6), radius: 0.16, fill: grey, stroke: 0.75pt + ink.lighten(40%))
  content((4.1, 7.18), anchor: "center", [*投递写与非投递切分读*])

  boxnode(draw, (0.45, 5.75), (3.05, 6.70), [请求端\ #tiny[Requester]], bg: white, c: ink)
  boxnode(draw, (5.15, 5.75), (7.75, 6.70), [完成端\ #tiny[Completer]], bg: white, c: ink)

  line((1.75, 5.75), (1.75, 0.45), stroke: 0.85pt + ink)
  line((6.45, 5.75), (6.45, 0.45), stroke: 0.85pt + ink)

  line((1.75, 5.10), (6.45, 4.60), stroke: 0.95pt + accent, mark: arrow(accent))
  content((4.10, 5.22), anchor: "center", tiny(text(fill: accent)[投递写 `MemWr`（免事务回执）]))

  line((0.40, 4.05), (7.80, 4.05), stroke: (paint: ink.lighten(45%), thickness: 0.65pt, dash: "dashed"))

  line((1.75, 3.55), (6.45, 3.05), stroke: 0.95pt + bad, mark: arrow(bad))
  content((4.10, 3.66), anchor: "center", tiny(text(fill: bad)[1. 读请求 `MemRd`（携 `Tag`）]))

  content((4.10, 2.40), anchor: "center", tiny[访存期间链路自由复用])

  line((6.45, 1.85), (1.75, 1.35), stroke: 0.95pt + okcol, mark: arrow(okcol))
  content((4.10, 1.15), anchor: "center", tiny(text(fill: okcol)[2. 完成包 `CplD`（按 `Tag` 归位）]))

  // 右栏：基于信用的无丢包流控与链路重传（8.7 .. 17.5）
  rect((8.7, 0), (17.5, 7.6), radius: 0.16, fill: grey, stroke: 0.75pt + ink.lighten(40%))
  content((13.1, 7.18), anchor: "center", [*信用流控与链路层重传*])

  boxnode(draw, (9.05, 3.35), (11.85, 6.60),
    [发送端\ #tiny[信用计数器\ 够额方发包\ \ 重传缓冲\ `Replay`]],
    bg: white, c: accent)

  rect((13.95, 3.35), (17.15, 6.60), radius: 0.12, fill: white, stroke: 0.8pt + okcol)
  content((15.55, 6.28), anchor: "center", tiny(text(fill: okcol)[*接收端隔离信用池*]))
  boxnode(draw, (14.20, 5.30), (16.90, 5.95), tiny[投递池 `P`], bg: accent.lighten(90%), c: accent)
  boxnode(draw, (14.20, 4.45), (16.90, 5.10), tiny[非投递池 `NP`], bg: bad.lighten(92%), c: bad)
  boxnode(draw, (14.20, 3.60), (16.90, 4.25), tiny[完成池 `Cpl`], bg: okcol.lighten(90%), c: okcol)

  line((11.85, 5.65), (13.95, 5.65), stroke: 0.9pt + accent, mark: arrow(accent))
  content((12.90, 5.95), anchor: "center", tiny(text(fill: accent)[扣信用发包]))

  line((13.95, 4.35), (11.85, 4.35), stroke: 0.9pt + okcol, mark: arrow(okcol))
  content((12.90, 4.70), anchor: "center", tiny(text(fill: okcol)[回告信用]))
  content((12.90, 4.02), anchor: "center", tiny(text(fill: bad)[`ACK` / `NAK`]))

  boxnode(draw, (9.05, 1.75), (17.15, 2.95),
    [三池隔离防写洪峰阻塞完成包死锁\ #tiny[缺信用源头暂缓零溢出；误码由 `NAK` 重传]],
    bg: white, c: ink)

  boxnode(draw, (9.05, 0.35), (17.15, 1.40),
    small[`CplD` 信用池须覆盖链路带宽延迟积], bg: okcol.lighten(92%), c: okcol)
})
