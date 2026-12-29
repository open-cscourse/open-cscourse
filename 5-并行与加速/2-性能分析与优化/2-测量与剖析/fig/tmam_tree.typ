// Top-Down Microarchitecture Analysis Method (TMAM) four L1 slots and L2 backend breakdown.
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  box_node(draw, (3.60, 5.55), (12.80, 6.75),
    small[超标量总发射槽位 $N = W times C_"total"$（示例 4000 槽位）],
    bg: panel, c: ink, w: 0.85pt)

  let cards = (
    (0.15, 3.85, [提交槽位 25%\ Retiring\ 有效退休微指令], ok.lighten(90%), ok),
    (4.25, 7.95, [错误推测 10%\ Bad Speculation\ 分支冲刷与恢复], bad.lighten(91%), bad),
    (8.35, 12.05, [前端受限 10%\ Frontend Bound\ 取指缺失或译码饥饿], white, ink),
    (12.45, 16.25, [后端受限 55%\ Backend Bound\ 访存或执行队列满], accent.lighten(86%), accent),
  )

  for (x1, x2, txt, bgc, stc) in cards {
    line((8.20, 5.55), ((x1 + x2) / 2, 4.72), stroke: 0.8pt + ink, mark: arrow(ink))
    box_node(draw, (x1, 2.95), (x2, 4.70), tiny[#txt], bg: bgc, c: stc, w: 0.85pt)
  }

  line((14.35, 2.95), (9.30, 2.02), stroke: 0.9pt + accent, mark: arrow(accent))
  line((14.35, 2.95), (14.10, 2.02), stroke: 0.9pt + accent, mark: arrow(accent))

  box_node(draw, (6.80, 0.35), (11.65, 2.00),
    tiny(text(fill: bad)[访存受限 Memory 42%\ 缓存缺失与主存停顿\ 首要优化瓶颈]),
    bg: bad.lighten(92%), c: bad, w: 0.95pt)

  box_node(draw, (12.05, 0.35), (16.25, 2.00),
    tiny[核心受限 Core 13%\ 运算端口争用\ 长指令依赖链],
    bg: accent.lighten(93%), c: accent, w: 0.85pt)

  box_node(draw, (0.15, 0.55), (6.15, 1.85),
    tiny[一级四项槽位严格守恒求和 100%\ 沿最高占比分支逐层下钻定位],
    bg: panel, c: ink.lighten(25%))
})
