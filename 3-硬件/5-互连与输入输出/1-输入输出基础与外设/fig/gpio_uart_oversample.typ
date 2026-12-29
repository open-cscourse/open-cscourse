#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0.0, 0.20), (7.5, 5.25), radius: 0.14, fill: panel, stroke: 0.75pt + ink.lighten(40%))
  content((3.75, 4.92), anchor: "center", [*GPIO 引脚驱动与硬件消抖*])

  box-node(draw, (0.35, 2.78), (7.15, 4.48),
    [*推挽开漏输出与原子翻转*\ #small[推挽高低强驱动，开漏配电阻实现线与\ `OUT_SET` / `OUT_CLR` 消除改写竞态]],
    bg: accent.lighten(90%), c: accent)

  box-node(draw, (0.35, 0.50), (7.15, 2.25),
    [*上下拉电阻与施密特迟滞消抖*\ #small[锚定悬空电平，迟滞双阈值配合\ 毫秒级定时采样滤除簧片弹跳]],
    bg: okcol.lighten(90%), c: okcol)

  rect((7.9, 0.20), (16.8, 5.25), radius: 0.14, fill: panel, stroke: 0.85pt + accent)
  content((12.35, 4.92), anchor: "center", text(fill: accent)[*UART 异步帧与 16 倍过采样*])

  rect((8.25, 2.22), (16.45, 4.52), radius: 0.10, fill: white, stroke: 0.7pt + ink.lighten(35%))
  line((8.50, 4.00), (9.35, 4.00), (9.35, 3.16), (10.55, 3.16), stroke: 1.1pt + bad)
  line((10.55, 3.16), (10.55, 4.00), (13.35, 4.00), stroke: 1.05pt + accent)
  line((10.55, 3.16), (13.35, 3.16), stroke: 1.05pt + accent)
  line((13.35, 3.16), (13.35, 4.00), (14.55, 4.00), (14.55, 3.16), (13.35, 3.16), stroke: 0.95pt + okcol)
  line((14.55, 4.00), (16.15, 4.00), stroke: 1.1pt + ink)

  content((8.92, 4.25), anchor: "center", tiny[空闲 1])
  content((9.95, 4.25), anchor: "center", tiny(text(fill: bad)[起始 0]))
  content((11.95, 3.58), anchor: "center", tiny(text(fill: accent)[低位先行 D0..D7]))
  content((13.95, 3.58), anchor: "center", tiny(text(fill: okcol)[校验]))
  content((15.35, 4.25), anchor: "center", tiny[停止 1])

  line((9.95, 2.75), (9.95, 3.10), stroke: 0.8pt + bad, mark: arrow(bad))
  content((9.95, 2.50), anchor: "center", tiny(text(fill: bad)[+8 拍]))
  line((11.95, 2.75), (11.95, 3.10), stroke: 0.8pt + accent, mark: arrow(accent))
  content((11.95, 2.50), anchor: "center", tiny(text(fill: accent)[+16 拍]))

  box-node(draw, (8.25, 0.50), (16.45, 1.98),
    [*起始下降沿后计 8 拍锁定码元中心*\ #small[此后每 16 拍居中判决，配 FIFO 水位与超时中断]],
    bg: white, c: ink)
})
