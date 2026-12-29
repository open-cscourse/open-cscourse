// 控制流图上百分百语句覆盖漏检隐式假分支与零窗口除零反例图。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0.2), (17.3, 6.8), radius: 0.14, stroke: 0.85pt + ink, fill: grey.lighten(60%))
  content((8.65, 6.36), anchor: "center", [`compute_batch_quota` 控制流图与百分百语句覆盖盲区])

  // CFG 节点
  unit(draw, (3.1, 4.85), (8.5, 5.88),
    tiny[语句 1 与判定 1\ `requests > limit`],
    new: true)

  unit(draw, (0.45, 3.35), (5.35, 4.38),
    tiny[真分支 (已执行)\ 语句 2 `requests = limit`],
    bg: okcol.lighten(92%), c: okcol)

  unit(draw, (6.25, 3.35), (11.15, 4.38),
    tiny[隐式假分支 (未覆盖)\ 无 `else` 语句，行统计不报警],
    bg: bad.lighten(92%), c: bad)

  unit(draw, (3.1, 1.85), (8.5, 2.88),
    tiny[语句 3 与判定 2\ `bonus and win > 0`],
    new: true)

  unit(draw, (0.45, 0.45), (5.35, 1.48),
    tiny[真分支 (已执行)\ 语句 4 累加后语句 5 整除 `4`],
    bg: okcol.lighten(92%), c: okcol)

  unit(draw, (6.25, 0.45), (11.15, 1.48),
    tiny[隐式假分支 (`win == 0`)\ 直落语句 5 `requests // 0` 崩溃],
    bg: bad.lighten(92%), c: bad)

  // 连线
  line((4.6, 4.85), (2.9, 4.40), stroke: 0.9pt + okcol, mark: arrow(okcol))
  line((7.0, 4.85), (8.7, 4.40), stroke: (paint: bad, thickness: 0.85pt, dash: "dashed"), mark: arrow(bad))
  line((2.9, 3.35), (4.6, 2.90), stroke: 0.9pt + okcol, mark: arrow(okcol))
  line((8.7, 3.35), (7.0, 2.90), stroke: (paint: bad, thickness: 0.85pt, dash: "dashed"), mark: arrow(bad))
  line((4.6, 1.85), (2.9, 1.50), stroke: 0.9pt + okcol, mark: arrow(okcol))
  line((7.0, 1.85), (8.7, 1.50), stroke: (paint: bad, thickness: 0.85pt, dash: "dashed"), mark: arrow(bad))

  // 右侧定量账本面板
  unit(draw, (11.85, 3.35), (16.85, 5.65),
    tiny[常规用例 `(12, 10, True, 4)`\ 跑完语句 `1..5` 共 5 条\ 语句覆盖率 = 100%],
    bg: okcol.lighten(93%), c: okcol)

  unit(draw, (11.85, 0.75), (16.85, 3.05),
    tiny[两条虚线假分支均未触达\ 分支覆盖率仅 2/4 = 50%\ 漏检 `win = 0` 除零异常],
    bg: bad.lighten(93%), c: bad)
})
