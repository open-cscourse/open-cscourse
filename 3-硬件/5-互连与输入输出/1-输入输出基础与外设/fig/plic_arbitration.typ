#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0.0, 0.20), (16.8, 5.65), radius: 0.14, fill: panel, stroke: 0.75pt + ink.lighten(40%))
  content((8.4, 5.30), anchor: "center", [*RISC-V PLIC 中断仲裁认领闭环与 MSI 门铃机制*])

  box-node(draw, (0.35, 4.08), (4.25, 4.95),
    [*源 1 定时器（优先级 2）*],
    bg: white, c: ink)
  box-node(draw, (0.35, 3.04), (4.25, 3.91),
    [*源 2 串口（优先级 5）*],
    bg: white, c: ink)
  box-node(draw, (0.35, 2.00), (4.25, 2.87),
    [*源 3 键盘（优先级 5）*],
    bg: white, c: ink)

  line((4.25, 4.51), (4.95, 4.51), stroke: 0.85pt + accent, mark: arrow(accent))
  line((4.25, 3.47), (4.95, 3.47), stroke: 0.85pt + accent, mark: arrow(accent))
  line((4.25, 2.43), (4.95, 2.43), stroke: 0.85pt + accent, mark: arrow(accent))

  box-node(draw, (4.95, 2.00), (9.05, 4.95),
    [*网关与待决使能*\ #small[锁存待决位图 IP\ 上下文使能矩阵 IE\ 同级小源号优先]],
    bg: accent.lighten(90%), c: accent)

  line((9.05, 3.47), (9.75, 3.47), stroke: 0.9pt + accent, mark: arrow(accent))

  box-node(draw, (9.75, 2.25), (13.35, 4.70),
    [*优先级阈值过滤*\ #small[最高优先级严格\ 大于 `Threshold`]],
    bg: bad.lighten(92%), c: bad)

  line((13.35, 3.47), (14.05, 3.47), stroke: 0.9pt + bad, mark: arrow(bad))

  box-node(draw, (14.05, 2.25), (16.45, 4.70),
    [*Hart 0*\ #small[保存现场\ 执行 ISR]],
    bg: white, c: ink)

  box-node(draw, (4.95, 0.42), (11.25, 1.72),
    [*`Claim` 原子认领与 `Complete` 完成*\ #small[读源号关网关防重入，写回重开网关]],
    bg: okcol.lighten(90%), c: okcol)

  line((15.25, 2.25), (15.25, 1.92), (8.10, 1.92), (8.10, 1.72), stroke: 0.85pt + okcol, mark: arrow(okcol))
  line((4.95, 1.07), (2.30, 1.07), (2.30, 2.00), stroke: 0.85pt + okcol, mark: arrow(okcol))

  box-node(draw, (11.65, 0.42), (16.45, 1.72),
    [*MSI 门铃内存写演进*\ #small[免物理线直投多核独立向量]],
    bg: white, c: accent)
})
