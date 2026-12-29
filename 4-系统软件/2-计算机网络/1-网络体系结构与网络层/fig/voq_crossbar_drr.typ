#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0.1, 0.2), (5.5, 7.1), radius: 0.12, fill: bad.lighten(95%), stroke: 0.8pt + bad)
  content((2.8, 6.72), anchor: "center", text(fill: bad)[单 FIFO 队头阻塞])

  box(draw, (0.4, 4.35), (3.3, 6.10), small[入端口 1 队列\ 队头去出 1（受阻）\ 后包去出 2（被挡）], err: true)
  box(draw, (0.4, 2.25), (3.3, 3.85), small[入端口 2 队列\ 队头抢占出 1])
  box(draw, (3.8, 4.65), (5.2, 5.85), small[出 1])
  box(draw, (3.8, 2.55), (5.2, 3.75), small[出 2\ 闲置], muted: true)

  line((3.32, 3.15), (3.78, 5.10), stroke: 0.85pt + ink, mark: arrow(ink))
  line((3.32, 5.25), (3.78, 5.40), stroke: (paint: bad, thickness: 0.8pt, dash: "dashed"), mark: arrow(bad))
  box(draw, (0.4, 0.55), (5.2, 1.70), small[均匀流吞吐上限 58.6%], err: true)

  rect((5.8, 0.2), (11.6, 7.1), radius: 0.12, fill: accent.lighten(95%), stroke: 0.8pt + accent)
  content((8.7, 6.72), anchor: "center", text(fill: accent)[虚拟输出队列 VOQ])

  box(draw, (6.1, 4.95), (9.1, 6.05), small[入 1：VOQ -> 出 1])
  box(draw, (6.1, 3.65), (9.1, 4.75), small[入 1：VOQ -> 出 2], hi: true)
  box(draw, (6.1, 2.25), (9.1, 3.35), small[入 2：VOQ -> 出 1], hi: true)
  box(draw, (9.7, 4.65), (11.3, 5.85), small[出 1], hi: true)
  box(draw, (9.7, 2.55), (11.3, 3.75), small[出 2], hi: true)

  line((9.12, 4.20), (9.68, 3.25), stroke: 0.9pt + accent, mark: arrow(accent))
  line((9.12, 2.80), (9.68, 5.15), stroke: 0.9pt + accent, mark: arrow(accent))
  box(draw, (6.1, 0.55), (11.3, 1.70), small[交叉开关并行匹配近 100%], hi: true)

  rect((11.9, 0.2), (17.3, 7.1), radius: 0.12, fill: grey.lighten(60%), stroke: 0.8pt + ink)
  content((14.6, 6.72), anchor: "center", [赤字轮询调度 DRR])

  box(draw, (12.2, 4.45), (15.3, 6.05), small[流 1 短控制包\ 赤字计数 `DC1`], hi: true)
  box(draw, (12.2, 2.35), (15.3, 3.95), small[流 2 长数据帧\ 赤字计数 `DC2`])
  box(draw, (15.8, 3.45), (17.0, 5.05), small[出\ 口])

  line((15.32, 5.20), (15.78, 4.50), stroke: 0.85pt + accent, mark: arrow(accent))
  line((15.32, 3.20), (15.78, 4.00), stroke: 0.85pt + ink, mark: arrow(ink))
  box(draw, (12.2, 0.55), (17.0, 1.70), small[每轮加配额 Q 按字节公平发送])
})
