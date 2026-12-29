#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0.30, 0.35), (8.35, 5.95), radius: 0.14, fill: panel, stroke: 0.85pt + ink)
  content((4.32, 5.56), anchor: "center", [用户态应用模拟（系统调用转发）])

  card(draw, (0.85, 4.10), (7.80, 5.10),
    [目标架构用户态应用程序],
    bg: white, c: ink)

  card(draw, (0.85, 2.15), (7.80, 3.60),
    [系统调用代理层拦截 ecall\ #small(text(fill: muted)[提取 a7 服务号与 a0..a2 参数转换])],
    bg: accent.lighten(91%), c: accent)

  card(draw, (0.85, 0.60), (7.80, 1.65),
    [宿主机操作系统内核直接代办],
    bg: ok_c.lighten(92%), c: ok_c)

  line((4.32, 4.10), (4.32, 3.60), stroke: 0.85pt + accent, mark: arrow(accent))
  line((4.32, 2.15), (4.32, 1.65), stroke: 0.85pt + ok_c, mark: arrow(ok_c))

  rect((9.10, 0.35), (17.45, 5.95), radius: 0.14, fill: panel, stroke: 0.85pt + accent)
  content((13.28, 5.56), anchor: "center", text(fill: accent)[全系统硬件虚拟化模拟])

  card(draw, (9.65, 4.15), (16.90, 5.12),
    [目标用户进程与目标操作系统内核],
    bg: white, c: ink)

  card(draw, (9.65, 2.95), (16.90, 3.82),
    [虚拟内存管理 MMU 与软快表地址转换],
    bg: accent.lighten(91%), c: accent)

  card(draw, (9.65, 1.78), (16.90, 2.65),
    [外设物理地址窗口 MMIO 状态机回调],
    bg: white, c: accent)

  card(draw, (9.65, 0.60), (16.90, 1.48),
    [虚拟中断控制器定时注入与陷入 mtvec],
    bg: bad.lighten(93%), c: bad)

  line((13.28, 4.15), (13.28, 3.82), stroke: 0.85pt + accent, mark: biarrow(accent))
})
