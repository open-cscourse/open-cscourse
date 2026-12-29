#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (17.0, 7.0), radius: 0.14, fill: panel, stroke: 0.75pt + ink.lighten(45%))
  content((8.5, 6.52), anchor: "center", text(weight: "medium")[多版本快照读无锁隔离与写偏斜异常拦截])

  boxnode(draw, (0.35, 2.05), (4.05, 5.25),
    small[初始快照 `ts=10`\ \ `Alice`: 在岗\ `Bob`: 在岗\ \ 约束至少 1 人在岗],
    bg: white, stroke_col: ink)

  line((4.10, 4.35), (4.75, 4.85), stroke: 0.85pt + accent, mark: arrow(accent))
  line((4.10, 2.95), (4.75, 2.35), stroke: 0.85pt + accent, mark: arrow(accent))

  boxnode(draw, (4.80, 4.05), (10.65, 5.95),
    small[事务 T1（`start_ts=10`）\ 读见 2 人在岗，改 `Alice` 休假],
    bg: accent.lighten(90%), stroke_col: accent)

  boxnode(draw, (4.80, 1.25), (10.65, 3.15),
    small[事务 T2（`start_ts=10`）\ 读见 2 人在岗，改 `Bob` 休假],
    bg: accent.lighten(90%), stroke_col: accent)

  line((7.15, 4.00), (7.15, 3.20), stroke: 0.9pt + bad, mark: arrow(bad))
  line((8.25, 3.20), (8.25, 4.00), stroke: 0.9pt + bad, mark: arrow(bad))
  content((9.52, 3.60), anchor: "center", small(text(fill: bad)[双向 `rw` 反依赖环]))

  line((10.70, 5.00), (11.35, 5.00), stroke: 0.85pt + bad, mark: arrow(bad))
  line((10.70, 2.20), (11.35, 2.20), stroke: 0.85pt + okcol, mark: arrow(okcol))

  boxnode(draw, (11.40, 4.05), (16.65, 5.95),
    small(text(fill: bad)[标准快照隔离放行\ 写集不相交，剩 0 人在岗]),
    bg: bad.lighten(92%), stroke_col: bad)

  boxnode(draw, (11.40, 1.25), (16.65, 3.15),
    small(text(fill: okcol)[可串行化快照拦截\ 检出读集失效，中止 T2]),
    bg: okcol.lighten(90%), stroke_col: okcol)

  content((8.5, 0.52), anchor: "center", small[读历史版本链不阻塞并发写入，追踪读集反依赖即可根除写偏斜])
})
