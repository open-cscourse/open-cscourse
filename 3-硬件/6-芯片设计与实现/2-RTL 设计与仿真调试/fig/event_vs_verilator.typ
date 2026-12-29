#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 4.20), (17.2, 7.95), radius: 0.14, fill: bad.lighten(95%), stroke: 0.8pt + bad)
  content((8.6, 7.52), anchor: "center", text(fill: bad)[四值事件驱动引擎（VCS / Xcelium / Icarus）])

  boxnode(draw, (0.45, 4.65), (5.55, 6.95),
    [四值与门延迟\ #small[表征 0、1、X、Z\ 核算皮秒级时序]],
    bg: white, c: bad)

  boxnode(draw, (6.15, 4.65), (11.25, 6.95),
    [动态时间轮\ #small[翻转时唤醒扇出\ 队列跳转开销大]],
    bg: white, c: ink)

  boxnode(draw, (11.85, 4.65), (16.75, 6.95),
    [签核高保真\ #small[捕捉毛刺与 X 态\ 吞吐约千赫兹级]],
    bg: okcol.lighten(92%), c: okcol)

  line((5.55, 5.80), (6.15, 5.80), stroke: 0.85pt + bad, mark: arrow(bad))
  line((11.25, 5.80), (11.85, 5.80), stroke: 0.85pt + ink, mark: arrow(ink))

  rect((0, 0.15), (17.2, 3.85), radius: 0.14, fill: accent.lighten(94%), stroke: 0.8pt + accent)
  content((8.6, 3.42), anchor: "center", text(fill: accent)[二值周期编译引擎（Verilator）])

  boxnode(draw, (0.45, 0.60), (5.55, 2.90),
    [静态拓扑排序\ #small[编译期排定求值序\ 废除动态事件队列]],
    bg: white, c: accent)

  boxnode(draw, (6.15, 0.60), (11.25, 2.90),
    [直译双值 C++\ #small[折叠为 0 与 1 整数\ 随机初值查漏复位]],
    bg: white, c: accent)

  boxnode(draw, (11.85, 0.60), (16.75, 2.90),
    [多线程快跑\ #small[提速一至两数量级\ 达兆赫兹跑系统]],
    bg: okcol.lighten(92%), c: okcol)

  line((5.55, 1.75), (6.15, 1.75), stroke: 0.85pt + accent, mark: arrow(accent))
  line((11.25, 1.75), (11.85, 1.75), stroke: 0.85pt + accent, mark: arrow(accent))
})
