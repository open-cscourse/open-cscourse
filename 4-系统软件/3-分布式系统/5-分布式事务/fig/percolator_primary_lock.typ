#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (16.6, 6.8), radius: 0.14, fill: panel, stroke: 0.75pt + ink.lighten(45%))
  content((8.3, 6.32), anchor: "center", text(weight: "medium")[Percolator 主锁原子提交与崩溃残留锁自愈])

  rect((0.35, 0.55), (5.35, 5.75), radius: 0.12, fill: white, stroke: 0.8pt + accent)
  content((2.85, 5.32), anchor: "center", small(text(fill: accent, weight: "medium")[阶段一 `Prewrite`]))

  boxnode(draw, (0.68, 3.35), (5.02, 4.82),
    small[主锁行 `k1`\ 写 `data@start_ts` 立主锁],
    bg: accent.lighten(90%), stroke_col: accent)

  boxnode(draw, (0.68, 1.15), (5.02, 2.62),
    small[从锁行 `k2`\ 写数据记 `primary=k1`],
    bg: panel, stroke_col: ink)
  line((2.85, 2.64), (2.85, 3.32), stroke: (paint: accent, thickness: 0.8pt, dash: "dashed"), mark: arrow(accent))

  line((5.40, 3.15), (5.85, 3.15), stroke: 0.95pt + okcol, mark: arrow(okcol))

  rect((5.90, 0.55), (10.75, 5.75), radius: 0.12, fill: white, stroke: 0.8pt + okcol)
  content((8.32, 5.32), anchor: "center", small(text(fill: okcol, weight: "medium")[阶段二主锁翻转]))

  boxnode(draw, (6.22, 3.05), (10.42, 4.82),
    small(text(fill: okcol)[单行原子写主锁 `k1`\ 摘主锁并记 `write` 列\ 全局唯一原子生效点]),
    bg: okcol.lighten(90%), stroke_col: okcol)

  boxnode(draw, (6.22, 1.15), (10.42, 2.52),
    small[异步清理各从锁\ 客户端崩溃不阻塞],
    bg: panel, stroke_col: okcol)

  line((10.80, 3.15), (11.25, 3.15), stroke: 0.95pt + bad, mark: arrow(bad))

  rect((11.30, 0.55), (16.25, 5.75), radius: 0.12, fill: white, stroke: 0.8pt + bad)
  content((13.78, 5.32), anchor: "center", small(text(fill: bad, weight: "medium")[残留从锁读者自愈]))

  boxnode(draw, (11.62, 3.35), (15.92, 4.82),
    small[读者访 `k2` 遇残留锁\ 顺指针查主锁 `k1`],
    bg: bad.lighten(92%), stroke_col: bad)

  line((13.78, 3.32), (13.78, 2.75), stroke: 0.85pt + ink, mark: arrow(ink))

  boxnode(draw, (11.62, 1.15), (15.92, 2.72),
    small[已提交则代为前滚\ 未提交则抹锁回滚],
    bg: okcol.lighten(92%), stroke_col: okcol)
})
