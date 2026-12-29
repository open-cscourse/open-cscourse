#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (16.6, 6.6), radius: 0.14, fill: panel, stroke: 0.75pt + ink.lighten(45%))
  content((8.3, 6.12), anchor: "center", text(weight: "medium")[跨微服务 Saga 正向步骤链与幂等逆向补偿冲正])

  boxnode(draw, (0.45, 3.70), (5.05, 5.35),
    small[正向 $T_1$\ 库存预扣并本地提交\ （立即释放本地锁）],
    bg: accent.lighten(90%), stroke_col: accent)

  line((5.10, 4.52), (5.95, 4.52), stroke: 0.9pt + accent, mark: arrow(accent))

  boxnode(draw, (6.00, 3.70), (10.60, 5.35),
    small[正向 $T_2$\ 账户冻结并本地提交\ （中间态对外可见）],
    bg: accent.lighten(90%), stroke_col: accent)

  line((10.65, 4.52), (11.50, 4.52), stroke: 0.9pt + bad, mark: arrow(bad))

  boxnode(draw, (11.55, 3.70), (16.15, 5.35),
    small(text(fill: bad)[正向 $T_3$ 失败\ 外部支付风控拒付\ 触发逆序补偿]),
    bg: bad.lighten(92%), stroke_col: bad)

  // Clean turnaround path through y=3.08 corridor into top of C2
  line((13.85, 3.68), (13.85, 3.08), (8.30, 3.08), (8.30, 2.50), stroke: 0.95pt + bad, mark: arrow(bad))

  boxnode(draw, (11.55, 0.85), (16.15, 2.45),
    small[放弃跨服务隔离性\ 靠流水号幂等去重],
    bg: white, stroke_col: ink.lighten(30%))

  boxnode(draw, (6.00, 0.85), (10.60, 2.45),
    small(text(fill: okcol)[逆向补偿 $C_2$\ 幂等解冻账户资金]),
    bg: okcol.lighten(90%), stroke_col: okcol)

  line((5.95, 1.65), (5.10, 1.65), stroke: 0.95pt + okcol, mark: arrow(okcol))

  boxnode(draw, (0.45, 0.85), (5.05, 2.45),
    small(text(fill: okcol)[逆向补偿 $C_1$\ 幂等归还预扣库存]),
    bg: okcol.lighten(90%), stroke_col: okcol)
})
