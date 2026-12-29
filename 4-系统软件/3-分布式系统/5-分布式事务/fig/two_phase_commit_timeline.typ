#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (16.6, 7.6), radius: 0.14, fill: panel, stroke: 0.75pt + ink.lighten(45%))

  let xc = 1.85
  let xp1 = 5.75
  let xp2 = 9.55

  boxnode(draw, (0.55, 6.45), (3.15, 7.25), small[协调者 C], bg: accent.lighten(90%), stroke_col: accent)
  boxnode(draw, (4.45, 6.45), (7.05, 7.25), small[分片参与者 P1], bg: white, stroke_col: ink)
  boxnode(draw, (8.25, 6.45), (10.85, 7.25), small[分片参与者 P2], bg: white, stroke_col: ink)

  line((xc, 6.45), (xc, 0.65), stroke: 0.85pt + ink)
  line((xp1, 6.45), (xp1, 0.65), stroke: 0.85pt + ink)
  line((xp2, 6.45), (xp2, 0.65), stroke: 0.85pt + ink)

  // Phase 1: Prepare
  line((xc, 6.00), (xp1, 5.55), stroke: 0.85pt + accent, mark: arrow(accent))
  line((xc, 6.00), (xp2, 5.55), stroke: 0.85pt + accent, mark: arrow(accent))
  content((3.55, 6.05), anchor: "center", small(text(fill: accent)[`1. Prepare`]))

  // Barrier 1: Participant WAL PREPARED
  boxnode(draw, (4.35, 4.65), (7.15, 5.42), small(text(fill: bad)[刷盘 `PREPARED`]), bg: bad.lighten(92%), stroke_col: bad)
  boxnode(draw, (8.15, 4.65), (10.95, 5.42), small(text(fill: bad)[刷盘 `PREPARED`]), bg: bad.lighten(92%), stroke_col: bad)

  // In-Doubt blocking window bars on P1 and P2
  rect((xp1 - 0.16, 2.05), (xp1 + 0.16, 4.65), radius: 0.04, fill: bad.lighten(72%), stroke: 0.8pt + bad)
  rect((xp2 - 0.16, 2.05), (xp2 + 0.16, 4.65), radius: 0.04, fill: bad.lighten(72%), stroke: 0.8pt + bad)

  // Vote Yes
  line((xp1, 4.45), (xc, 4.00), stroke: 0.85pt + okcol, mark: arrow(okcol))
  line((xp2, 4.45), (xc, 4.00), stroke: 0.85pt + okcol, mark: arrow(okcol))
  content((3.55, 4.48), anchor: "center", small(text(fill: okcol)[`2. Vote Yes`]))

  // Barrier 2: Coordinator WAL COMMIT
  boxnode(draw, (0.35, 2.85), (3.35, 3.85),
    small(text(fill: okcol)[刷盘 `COMMIT`\ 全局原子生效点]), bg: okcol.lighten(90%), stroke_col: okcol)

  // Phase 2: Commit
  line((xc, 2.60), (xp1, 2.15), stroke: 0.85pt + okcol, mark: arrow(okcol))
  line((xc, 2.60), (xp2, 2.15), stroke: 0.85pt + okcol, mark: arrow(okcol))
  content((3.55, 2.62), anchor: "center", small(text(fill: okcol)[`3. Commit`]))

  boxnode(draw, (4.35, 1.05), (7.15, 1.85), small[落盘并释放锁], bg: white, stroke_col: okcol)
  boxnode(draw, (8.15, 1.05), (10.95, 1.85), small[落盘并释放锁], bg: white, stroke_col: okcol)

  // Right hazard box pointing to blocking window
  line((11.65, 3.35), (9.80, 3.35), stroke: (paint: bad, thickness: 0.85pt, dash: "dashed"), mark: arrow(bad))
  boxnode(draw, (11.70, 1.45), (16.25, 5.45),
    small(text(fill: bad)[不确定等待阻塞窗口\ \ 投赞成票后不可悔票\ 若协调者断电失联\ 参与者不敢单方裁决\ 只能持排他锁阻塞]),
    bg: white, stroke_col: bad)
})
