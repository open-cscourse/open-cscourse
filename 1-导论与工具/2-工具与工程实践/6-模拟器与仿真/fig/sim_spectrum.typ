#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  line((0.95, 0.45), (0.95, 5.90), stroke: 1.0pt + accent, mark: biarrow(accent))
  content((0.42, 5.72), anchor: "center", small(text(fill: accent)[高速]))
  content((0.42, 0.62), anchor: "center", small(text(fill: bad)[高精]))

  let tiers = (
    (4.99, accent.lighten(88%), accent, [动态二进制翻译（QEMU）：100 至 1000 MIPS，仅维护架构状态]),
    (3.83, accent.lighten(94%), accent, [解释器与离散事件仿真（Spike / GVSoC）：5 至 50 MIPS]),
    (2.67, white, ink, [执行驱动微架构模拟（gem5 O3）：0.05 至 0.5 MIPS，逐拍乱序流水]),
    (1.51, bad.lighten(93%), bad, [寄存器传输级软件仿真（Verilator）：0.1 至 10 kHz，门级翻转]),
    (0.35, ok_c.lighten(92%), ok_c, [现场可编程门阵列原型（FPGA）：5 至 100 MHz，真实综合电路]),
  )

  for (y, bg_c, st_c, label) in tiers {
    card(draw, (1.40, y), (13.00, y + 0.98), label, bg: bg_c, c: st_c)
  }

  card(draw, (13.70, 4.35), (17.80, 5.97),
    [研发周期左移\ #small(text(fill: muted)[流片前并行联调软件])],
    bg: accent.lighten(92%), c: accent)

  card(draw, (13.70, 2.35), (17.80, 3.97),
    [零侵入全状态观测\ #small(text(fill: muted)[消除物理探针扰动])],
    bg: accent.lighten(92%), c: accent)

  card(draw, (13.70, 0.35), (17.80, 1.97),
    [确定性重放与预言\ #small(text(fill: muted)[精确复现并发异常])],
    bg: bad.lighten(93%), c: bad)

  line((13.00, 5.48), (13.70, 5.16), stroke: 0.8pt + accent, mark: arrow(accent))
  line((13.00, 3.16), (13.70, 3.16), stroke: 0.8pt + accent, mark: arrow(accent))
  line((13.00, 4.32), (13.70, 1.16), stroke: 0.8pt + bad, mark: arrow(bad))
})
