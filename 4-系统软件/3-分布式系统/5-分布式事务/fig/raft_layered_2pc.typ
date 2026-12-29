#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (16.6, 7.0), radius: 0.14, fill: panel, stroke: 0.75pt + ink.lighten(45%))

  rect((3.10, 4.30), (13.50, 6.65), radius: 0.12, fill: white, stroke: 0.85pt + accent)
  content((8.30, 6.28), anchor: "center", text(fill: accent, weight: "medium")[协调者 Raft 复制组（多数派复制裁决日志）])

  boxnode(draw, (3.55, 4.65), (6.45, 5.75), small[主节点 C1\ 发起跨分片投票], bg: accent.lighten(90%), stroke_col: accent)
  line((6.50, 5.20), (6.95, 5.20), stroke: 0.8pt + accent, mark: arrow(accent))
  boxnode(draw, (7.00, 4.65), (9.75, 5.75), small[跟随副本 C2\ 复制 `COMMIT`], bg: white, stroke_col: accent)
  line((9.80, 5.20), (10.25, 5.20), stroke: 0.8pt + accent, mark: arrow(accent))
  boxnode(draw, (10.30, 4.65), (13.05, 5.75), small[跟随副本 C3\ 主宕机接管续跑], bg: white, stroke_col: accent)

  line((4.40, 4.28), (3.85, 3.05), stroke: 1.0pt + okcol, mark: arrow(okcol))
  line((12.20, 4.28), (12.75, 3.05), stroke: 1.0pt + okcol, mark: arrow(okcol))
  boxnode(draw, (4.95, 3.22), (11.65, 4.06),
    small(text(fill: okcol)[跨异构分片两阶段提交（全票赞成制）]), bg: okcol.lighten(92%), stroke_col: okcol)

  rect((0.35, 0.45), (7.95, 3.00), radius: 0.12, fill: white, stroke: 0.8pt + ink)
  content((4.15, 2.62), anchor: "center", small[账户 A 分片 Raft 复制组])
  boxnode(draw, (0.70, 0.80), (3.00, 2.15), small[分片主 A1\ 持锁投票], bg: accent.lighten(92%), stroke_col: accent)
  boxnode(draw, (3.25, 0.80), (5.40, 2.15), small[副本 A2\ `PREPARED`], bg: panel, stroke_col: ink.lighten(35%))
  boxnode(draw, (5.65, 0.80), (7.65, 2.15), small[副本 A3\ `PREPARED`], bg: panel, stroke_col: ink.lighten(35%))

  rect((8.65, 0.45), (16.25, 3.00), radius: 0.12, fill: white, stroke: 0.8pt + ink)
  content((12.45, 2.62), anchor: "center", small[账户 B 分片 Raft 复制组])
  boxnode(draw, (9.00, 0.80), (11.30, 2.15), small[分片主 B1\ 持锁投票], bg: accent.lighten(92%), stroke_col: accent)
  boxnode(draw, (11.55, 0.80), (13.70, 2.15), small[副本 B2\ `PREPARED`], bg: panel, stroke_col: ink.lighten(35%))
  boxnode(draw, (13.95, 0.80), (15.95, 2.15), small[副本 B3\ `PREPARED`], bg: panel, stroke_col: ink.lighten(35%))
})
