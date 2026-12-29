#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (8.0, 7.2), radius: 0.14, fill: panel, stroke: 0.75pt + accent)
  content((4.0, 6.72), anchor: "center", text(fill: accent, weight: "medium")[悲观两阶段封锁与防死锁])

  rect((0.35, 3.65), (7.65, 6.22), radius: 0.10, fill: white, stroke: 0.7pt + ink.lighten(45%))
  line((0.95, 4.18), (7.10, 4.18), stroke: 0.75pt + ink, mark: arrow(ink))
  line((0.95, 4.18), (0.95, 5.75), stroke: 0.75pt + ink, mark: arrow(ink))
  content((0.62, 5.55), anchor: "center", small[锁数])
  line((1.10, 4.22), (2.75, 5.38), (5.35, 5.38), (5.35, 4.22), stroke: 1.35pt + accent)
  circle((5.35, 5.38), radius: 0.09, fill: bad, stroke: none)
  content((1.95, 5.66), anchor: "center", small(text(fill: accent)[生长加锁]))
  content((4.05, 5.72), anchor: "center", small[持锁执行])
  content((6.45, 4.96), anchor: "center", small(text(fill: bad)[提交点\ 统一放锁]))

  boxnode(draw, (0.35, 1.55), (3.45, 3.25),
    small[老事务 `ts=10`\ 申请写锁], bg: accent.lighten(90%), stroke_col: accent)
  line((3.50, 2.40), (4.50, 2.40), stroke: 0.9pt + bad, mark: arrow(bad))
  content((4.00, 2.82), anchor: "center", small(text(fill: bad)[抢占]))
  boxnode(draw, (4.55, 1.55), (7.65, 3.25),
    small[年轻事务 `ts=20`\ 回滚放锁], bg: bad.lighten(92%), stroke_col: bad)

  content((4.0, 0.78), anchor: "center", small[单向抢占消除等待环死锁])

  rect((8.5, 0), (16.6, 7.2), radius: 0.14, fill: panel, stroke: 0.75pt + okcol)
  content((12.55, 6.72), anchor: "center", text(fill: okcol, weight: "medium")[乐观并发控制三阶段验证])

  boxnode(draw, (8.82, 3.30), (11.12, 5.75),
    small[读取阶段\ \ 无锁读快照\ 写私有区], bg: white, stroke_col: accent)
  line((11.16, 4.52), (11.46, 4.52), stroke: 0.85pt + accent, mark: arrow(accent))

  boxnode(draw, (11.50, 3.30), (13.78, 5.75),
    small[校验阶段\ \ 核验读集\ 有无被改], bg: bad.lighten(92%), stroke_col: bad)
  line((13.82, 4.52), (14.12, 4.52), stroke: 0.85pt + okcol, mark: arrow(okcol))

  boxnode(draw, (14.16, 3.30), (16.32, 5.75),
    small[写入阶段\ \ 通过落盘\ 冲突重试], bg: okcol.lighten(90%), stroke_col: okcol)

  boxnode(draw, (8.82, 1.25), (16.32, 2.75),
    small[低争用免锁开销，高热点易校验冲突重试],
    bg: white, stroke_col: okcol)
})
