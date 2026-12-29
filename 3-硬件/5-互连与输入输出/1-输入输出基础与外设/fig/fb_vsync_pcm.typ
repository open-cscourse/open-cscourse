#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0.0, 2.95), (16.8, 5.45), radius: 0.14, fill: panel, stroke: 0.75pt + ink.lighten(40%))
  content((8.4, 5.12), anchor: "center", [*光栅帧缓冲扫描与双缓冲垂直同步（VSync）页翻转*])

  box-node(draw, (0.35, 3.22), (5.35, 4.78),
    [*单缓冲中途覆写撕裂*\ #small[上下半屏错位拼出新旧帧]],
    bg: bad.lighten(92%), c: bad)

  box-node(draw, (5.85, 3.22), (11.35, 4.78),
    [*前台送显与后台渲染*\ #small[行步长按 64 字节缓存行对齐]],
    bg: accent.lighten(90%), c: accent)

  line((11.35, 4.00), (12.05, 4.00), stroke: 0.9pt + okcol, mark: arrow(okcol))

  box-node(draw, (12.05, 3.22), (16.45, 4.78),
    [*垂直消隐期页翻转*\ #small[原子互换指针零拷贝]],
    bg: okcol.lighten(90%), c: okcol)

  rect((0.0, 0.20), (16.8, 2.70), radius: 0.14, fill: panel, stroke: 0.75pt + ink.lighten(40%))
  content((8.4, 2.37), anchor: "center", [*数字音频 PCM 环形乒乓双缓冲与半满水位中断*])

  box-node(draw, (0.35, 0.47), (4.65, 2.03),
    [*PCM 采样量化流*\ #small[48 kHz 立体声 192 kB/s]],
    bg: white, c: ink)

  line((4.65, 1.25), (5.35, 1.25), stroke: 0.9pt + accent, mark: arrow(accent))

  box-node(draw, (5.35, 0.47), (11.75, 2.03),
    [*环形乒乓双缓冲（A 区 | B 区）*\ #small[读完半区发中断，5.33 ms 内须回填]],
    bg: okcol.lighten(90%), c: okcol)

  line((11.75, 1.25), (12.45, 1.25), stroke: 0.9pt + okcol, mark: arrow(okcol))

  box-node(draw, (12.45, 0.47), (16.45, 2.03),
    [*I2S 总线与 DAC*\ #small[等时转换防欠载断音]],
    bg: white, c: ink)
})
