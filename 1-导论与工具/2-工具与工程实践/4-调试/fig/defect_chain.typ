#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // Top: forward fault propagation chain
  box_node(draw, (0.0, 4.4), (5.0, 6.2),
    [*根因静态缺陷* \ #small[$t_1$ 尾部越界写 4 B]],
    bg: bad.lighten(90%), c: bad)

  line((5.05, 5.3), (6.35, 5.3), stroke: 0.85pt + bad, mark: arrow(bad))
  content((5.70, 5.62), anchor: "south", small(text(fill: bad)[触发污染]))

  box_node(draw, (6.4, 4.4), (11.5, 6.2),
    [*潜伏受污状态* \ #small[相邻空闲链表指针失真]],
    bg: rgb("#FFF3BF"), c: warn)

  line((11.55, 5.3), (12.85, 5.3), stroke: 0.85pt + bad, mark: arrow(bad))
  content((12.20, 5.62), anchor: "south", small(text(fill: bad)[静默扩散]))

  box_node(draw, (12.9, 4.4), (17.6, 6.2),
    [*下游崩溃症状* \ #small[$t_n$ 解引用脏指针段错误]],
    bg: bad.lighten(86%), c: bad)

  // Middle: trajectory snapshots S0..S7
  let bw = 1.88
  let gap = 0.365
  let states = (
    (0, [$S_0$], [干净], ok_col),
    (1, [$S_1$], [干净], ok_col),
    (2, [$S_2$], [干净], ok_col),
    (3, [$S_3$], [干净], ok_col),
    (4, [$S_4$], [首染], bad),
    (5, [$S_5$], [受污], bad),
    (6, [$S_6$], [受污], bad),
    (7, [$S_7$], [崩溃], bad),
  )

  for (idx, tag, st, col) in states {
    let x0 = idx * (bw + gap)
    box_node(draw, (x0, 2.35), (x0 + bw, 3.65),
      [*#tag* #small(text(fill: col)[#st])],
      bg: if idx < 4 { ok_col.lighten(90%) } else if idx == 4 { bad.lighten(82%) } else { bad.lighten(92%) },
      c: col, w: if idx == 4 { 1.15pt } else { 0.8pt })
    if idx < 7 {
      line((x0 + bw + 0.03, 3.0), (x0 + bw + gap - 0.03, 3.0),
        stroke: 0.75pt + ink, mark: arrow(ink))
    }
  }

  let cx(i) = i * (bw + gap) + bw / 2

  // Bottom: 3 binary search probes
  line((2.75, 1.55), (cx(3), 2.30), stroke: 0.85pt + ok_col, mark: arrow(ok_col))
  line((8.80, 1.55), (cx(5), 2.30), stroke: 0.85pt + bad, mark: arrow(bad))
  line((14.85, 1.55), (cx(4), 2.30), stroke: 0.95pt + accent, mark: arrow(accent))

  box_node(draw, (0.0, 0.0), (5.5, 1.50),
    [*探针 1 测中点 $S_3$* \ #small[不变量成立，向右搜]],
    bg: ok_col.lighten(92%), c: ok_col)

  box_node(draw, (6.05, 0.0), (11.55, 1.50),
    [*探针 2 测中点 $S_5$* \ #small[不变量破损，向左缩]],
    bg: bad.lighten(92%), c: bad)

  box_node(draw, (12.1, 0.0), (17.6, 1.50),
    [*探针 3 测中点 $S_4$* \ #small[锁定 $S_3$ 至 $S_4$ 根因步]],
    bg: accent.lighten(90%), c: accent, w: 1.0pt)
})
