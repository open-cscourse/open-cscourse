#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0.0, 0.25), (8.6, 5.55), radius: 0.14, fill: white, stroke: 0.75pt + ink.lighten(35%))
  content((4.3, 5.20), anchor: "center", [*单核 CPU 周期占用随事件率演变*])

  line((1.15, 1.15), (8.15, 1.15), stroke: 0.85pt + ink, mark: arrow(ink))
  line((1.15, 1.15), (1.15, 4.82), stroke: 0.85pt + ink, mark: arrow(ink))
  content((4.65, 0.65), anchor: "center", tiny[外设每秒事件率（100 Hz 至 2.5 MHz 对数尺度）])
  content((2.40, 4.62), anchor: "center", tiny[100% 单核算力上限])

  line((1.15, 4.32), (7.95, 4.32), stroke: (paint: bad.lighten(25%), thickness: 0.75pt, dash: "dashed"))

  line((1.25, 1.28), (3.50, 1.95), (5.65, 4.32), (6.25, 4.78), stroke: 1.15pt + bad)
  content((4.55, 3.82), anchor: "center", tiny(text(fill: bad)[逐事件中断（活锁）]))

  line((1.25, 1.26), (3.50, 1.95), (4.65, 2.15), (7.85, 2.30), stroke: 1.15pt + accent)
  content((6.35, 2.62), anchor: "center", tiny(text(fill: accent)[NAPI 中断转轮询]))

  line((1.25, 1.22), (4.80, 1.48), (7.85, 1.82), stroke: 1.15pt + okcol)
  content((6.45, 1.42), anchor: "center", tiny(text(fill: okcol)[FIFO 水位批处理]))

  box-node(draw, (9.0, 3.95), (16.8, 5.50),
    [*低速外设（100 Hz 键盘）*\ #small[忙等空转耗尽整核，中断仅占 0.006%]],
    bg: okcol.lighten(90%), c: okcol)

  box-node(draw, (9.0, 2.12), (16.8, 3.68),
    [*高频网络包（> 1.67 MHz）*\ #small[每次 1200 周期切换引发中断活锁塌陷]],
    bg: bad.lighten(92%), c: bad)

  box-node(draw, (9.0, 0.30), (16.8, 1.85),
    [*NAPI 混合与 FIFO 水位线*\ #small[低速中断唤醒，高速关中断切定额轮询]],
    bg: accent.lighten(90%), c: accent)
})
