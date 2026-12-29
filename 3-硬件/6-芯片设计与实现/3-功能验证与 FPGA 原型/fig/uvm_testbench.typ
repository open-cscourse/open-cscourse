// Constrained-random layered UVM testbench closed loop
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // Transaction domain
  rect((0, 2.90), (17.2, 7.50), radius: 0.14, fill: accent.lighten(95%), stroke: 0.8pt + accent)
  content((1.65, 7.12), anchor: "center", small(text(fill: accent)[*高层事务验证域*]))

  boxnode(draw, (0.45, 4.35), (4.65, 6.05),
    small[*序列激励器*\ Sequencer\ 求解协议约束产出事务], bg: white, c: accent)

  boxnode(draw, (6.05, 5.68), (11.15, 6.58),
    small[*黄金参考模型*（标准队列预测）], bg: okcol.lighten(90%), c: okcol)

  boxnode(draw, (6.05, 3.95), (11.15, 5.22),
    small[*事务记分板* Scoreboard\ 逐笔比对预测与实测输出], bg: white, c: okcol)

  boxnode(draw, (12.55, 4.35), (16.75, 6.05),
    small[*覆盖率收集器*\ 统计代码与交叉状态仓], bg: white, c: warm)

  // Feedback loop at top
  line((14.65, 6.05), (14.65, 6.88), (3.55, 6.88), (3.55, 6.05),
    stroke: (paint: warm, thickness: 0.9pt, dash: "dashed"), mark: arrow(warm))
  content((9.10, 7.18), anchor: "center", tiny(text(fill: warm)[未命中盲区反馈调节随机权重]))

  line((8.60, 5.68), (8.60, 5.22), stroke: 0.85pt + okcol, mark: arrow(okcol))

  // Signal pin domain
  rect((0, 0), (17.2, 2.50), radius: 0.14, fill: grey.lighten(55%), stroke: 0.8pt + ink.lighten(30%))
  content((1.65, 2.18), anchor: "center", small[*周期引脚信号域*])

  boxnode(draw, (0.45, 0.38), (4.65, 1.82),
    small[*驱动器* Driver\ 事务转逐拍引脚电平], bg: white, c: accent)

  boxnode(draw, (6.25, 0.38), (10.95, 1.82),
    small[*待测硬件设计* DUT\ 可综合 RTL 时钟推进], bg: bad.lighten(92%), c: bad, w: 0.95pt)

  boxnode(draw, (12.55, 0.38), (16.75, 1.82),
    small[*监视器* Monitor\ 非侵入采样还原事务], bg: white, c: accent)

  // Arrows between components
  line((2.55, 4.35), (2.55, 1.82), stroke: 0.9pt + accent, mark: arrow(accent))
  line((4.65, 1.10), (6.25, 1.10), stroke: 0.9pt + ink, mark: arrow(ink))
  content((5.55, 0.75), anchor: "center", tiny[输入拍])

  line((10.95, 1.10), (12.55, 1.10), stroke: 0.9pt + ink, mark: arrow(ink))
  content((11.75, 0.75), anchor: "center", tiny[输出拍])

  // Input tap to golden model
  line((5.15, 1.10), (5.15, 6.13), (6.05, 6.13),
    stroke: (paint: okcol, thickness: 0.75pt, dash: "dashed"), mark: arrow(okcol))

  // Monitor uploads to Scoreboard & Coverage
  line((13.65, 1.82), (13.65, 3.32), (8.60, 3.32), (8.60, 3.95),
    stroke: 0.85pt + okcol, mark: arrow(okcol))
  line((15.25, 1.82), (15.25, 4.35), stroke: 0.85pt + warm, mark: arrow(warm))
})
