#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  rect((0.0, 0.0), (8.3, 6.8), radius: 0.16, fill: soft, stroke: 0.7pt + ink.lighten(45%))
  content((4.15, 6.35), small[流言反熵：推送对比推拉收敛])

  box-node(draw, (0.45, 4.35), (7.85, 5.75),
    [#tiny[单纯推送 Push：尾期易撞已感染点]\ #tiny[$s_(t+1) approx s_t / e$ 线性拖尾，$O(ln N)$ 轮]],
    fill-c: bad.lighten(92%), stroke-c: bad)

  box-node(draw, (0.45, 2.45), (7.85, 3.95),
    [#tiny[拉取与双向推拉：未感染点主动索取]\ #tiny[$s_(t+1) = s_t^2$ 平方坍缩，$O(log log N)$ 轮]],
    fill-c: okc.lighten(90%), stroke-c: okc)

  box-node(draw, (0.45, 0.45), (7.85, 1.95),
    [#tiny[256 节点实测：推送均值 14.6 轮]\ #tiny[双向推拉降至 7.6 轮即全网收敛]],
    fill-c: accent.lighten(90%), stroke-c: accent)

  rect((8.9, 0.0), (17.4, 6.8), radius: 0.16, fill: soft, stroke: 0.7pt + ink.lighten(45%))
  content((13.15, 6.35), small[Bayou 双区日志与冲突合并])

  box-node(draw, (9.35, 4.60), (13.00, 5.75),
    [#tiny[已提交前缀]\ #tiny[主节点赋 CSN]],
    fill-c: okc.lighten(90%), stroke-c: okc)

  box-node(draw, (13.30, 4.60), (16.95, 5.75),
    [#tiny[暂定后缀]\ #tiny[逻辑时钟序]],
    fill-c: amb.lighten(90%), stroke-c: amb)

  box-node(draw, (9.35, 2.80), (12.95, 4.05),
    [#tiny[副本 A (Alice)]\ #tiny[约 14:00 备 15:00]],
    fill-c: white)

  box-node(draw, (13.35, 2.80), (16.95, 4.05),
    [#tiny[副本 B (Bob)]\ #tiny[约 14:00 备 16:00]],
    fill-c: white)

  line((11.15, 2.80), (12.55, 1.95), stroke: 0.9pt + accent, mark: arrow(accent))
  line((15.15, 2.80), (13.75, 1.95), stroke: 0.9pt + accent, mark: arrow(accent))

  box-node(draw, (9.35, 0.45), (16.95, 1.95),
    [#tiny[回滚重放：Alice 占 R101 14:00]\ #tiny[Bob 依赖失配自动退避至 16:00]],
    fill-c: accent.lighten(90%), stroke-c: accent)
})
