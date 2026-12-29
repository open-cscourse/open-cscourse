#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  box-node(draw, (0.0, 3.35), (4.7, 5.05),
    [*总线时钟与预分频*\ #small[`PSC` 整数分频降速]],
    bg: white, c: ink)

  line((4.7, 4.20), (5.5, 4.20), stroke: 0.9pt + accent, mark: arrow(accent))

  box-node(draw, (5.5, 3.35), (11.1, 5.05),
    [*计数器 `CNT` 与 `ARR`*\ #small[达上限归零并报周期节拍中断]],
    bg: accent.lighten(90%), c: accent)

  line((11.1, 4.20), (11.9, 4.20), stroke: 0.9pt + okcol, mark: arrow(okcol))

  box-node(draw, (11.9, 3.35), (16.8, 5.05),
    [*比较寄存器 `CCR`*\ #small[`CNT < CCR` 输出高电平]],
    bg: okcol.lighten(90%), c: okcol)

  rect((0.0, 0.25), (11.1, 2.98), radius: 0.14, fill: white, stroke: 0.75pt + ink.lighten(35%))
  content((5.55, 2.66), anchor: "center", small[*锯齿计数波与脉宽调制 PWM 输出（占空比 = `CCR / ARR`）*])

  line((0.6, 2.25), (10.3, 2.25), stroke: (paint: ink.lighten(35%), thickness: 0.7pt, dash: "dashed"))
  content((10.85, 2.25), anchor: "east", tiny[`ARR`])

  line((0.6, 1.85), (10.3, 1.85), stroke: (paint: bad, thickness: 0.75pt, dash: "dashed"))
  content((10.85, 1.85), anchor: "east", tiny(text(fill: bad)[`CCR`]))

  line((0.7, 1.32), (4.7, 2.25), (4.7, 1.32), (8.7, 2.25), (8.7, 1.32), stroke: 1.05pt + accent)

  line((0.7, 0.98), (3.0, 0.98), (3.0, 0.52), (4.7, 0.52), (4.7, 0.98), (7.0, 0.98), (7.0, 0.52), (8.7, 0.52), stroke: 1.15pt + okcol)
  content((9.85, 0.75), anchor: "center", tiny(text(fill: okcol)[PWM 方波]))

  box-node(draw, (11.9, 0.25), (16.8, 2.98),
    [*看门狗定时器 WDT*\ #small[独立低频振荡器倒计时\ 软件死锁逾期未清零\ 直拉全芯片硬复位引脚]],
    bg: bad.lighten(92%), c: bad)
})
