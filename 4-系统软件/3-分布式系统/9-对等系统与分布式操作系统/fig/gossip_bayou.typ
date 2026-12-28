// 4.3.9 图 2 流行病反熵推拉收敛对比与 Bayou 乐观复制双区写日志机制。
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 左栏外框 0.0 .. 6.75, 高 6.50
  rect((0.0, 0.0), (6.75, 6.50), radius: 0.12, fill: soft, stroke: 0.7pt + ink.lighten(45%))
  content((3.37, 6.20), [#small[*A. 流行病传播与反熵推拉尾部收敛*]])

  unit(draw, (0.22, 4.76), (3.25, 5.90),
    [#tiny[*谣言传播 Rumor*]\ #tiny[遇已感染者按 $1 / k$ 停传]\ #tiny[残留 $e^(-k)$ 盲区待兜底]],
    bg: white)

  unit(draw, (3.48, 4.76), (6.53, 5.90),
    [#tiny[*周期反熵对账*]\ #tiny[随机挑同伴交换状态]\ #tiny[未感染比例单调归零]],
    new: true)

  unit(draw, (0.22, 3.28), (6.53, 4.54),
    [#tiny[*单纯推送 Push*（已感染节点随机外推）]\ #tiny[后期多命中已感染同伴，$s_(t+1) approx s_t e^(-(1 - s_t)) approx s_t / e$]\ #tiny[尾部呈线性指数衰减，需 $O(log N)$ 轮收尾]],
    bg: warn.lighten(92%), c: warn)

  unit(draw, (0.22, 1.76), (6.53, 3.06),
    [#tiny[*拉取 Pull / 双向推拉 Push-Pull*]\ #tiny[未感染者主动索取，高概率命中已感染源]\ #tiny[$s_(t+1) = s_t^2$ 呈平方坍缩，尾部仅 $O(log log N)$ 轮]],
    bg: okc.lighten(90%), c: okc)

  unit(draw, (0.22, 0.22), (6.53, 1.54),
    [#tiny[*256 节点单源更新实测对比*]\ #tiny[`Push` 第 10 轮残余 `12.1%`，全网收敛均值 `14.60` 轮]\ #tiny[`Push-Pull` 残余 $2.46 times 10^(-23)$，收敛均值 `7.55` 轮]],
    bg: white, c: accent)

  // 右栏外框 7.05 .. 14.00, 高 6.50
  rect((7.05, 0.0), (14.00, 6.50), radius: 0.12, fill: soft, stroke: 0.7pt + ink.lighten(45%))
  content((10.52, 6.20), [#small[*B. Bayou 弱连接双区写日志与冲突合并*]])

  unit(draw, (7.28, 4.76), (10.42, 5.90),
    [#tiny[*已提交前缀 Committed*]\ #tiny[主节点赋单调序号 `CSN`]\ #tiny[次序永久固定不再回滚]],
    bg: okc.lighten(90%), c: okc)

  unit(draw, (10.62, 4.76), (13.77, 5.90),
    [#tiny[*暂定后缀 Tentative*]\ #tiny[按逻辑时钟与副本号排序]\ #tiny[反熵收新项可回滚重放]],
    bg: amb.lighten(90%), c: amb)

  unit(draw, (7.28, 3.22), (10.35, 4.46),
    [#tiny[*离线副本 A（Alice）*]\ #tiny[预约 `R101 @ 14_00`]\ #tiny[附带备选合并槽 `15_00`]],
    bg: white)

  unit(draw, (10.70, 3.22), (13.77, 4.46),
    [#tiny[*离线副本 B（Bob）*]\ #tiny[并发约 `R101 @ 14_00`]\ #tiny[附带备选合并槽 `16_00`]],
    bg: white)

  line((8.81, 3.22), (10.15, 2.02), stroke: 0.9pt + accent, mark: arrow(accent))
  line((12.23, 3.22), (10.90, 2.02), stroke: 0.9pt + accent, mark: arrow(accent))

  unit(draw, (7.28, 0.22), (13.77, 2.00),
    [#tiny[*成对反熵回滚重放 + 依赖检查与合并过程*]\ #tiny[按确定性次序先排 Alice 占用 `R101 @ 14_00`]\ #tiny[Bob 依赖检查未过，自动执行合并退避至 `16_00`]\ #tiny[主副本最终固化 `CSN 1..2`，零预约静默丢失]],
    new: true)
})
