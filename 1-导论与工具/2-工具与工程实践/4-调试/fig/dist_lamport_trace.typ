#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // Entry span S1
  box_node(draw, (0.0, 2.05), (4.6, 4.35),
    [*入口网关 `S1`* \ #small[`Trace T-9`  $L = 1$] \ #small[物理时钟 1000 ms]],
    bg: bad.lighten(92%), c: bad)

  // Branch up to healthy span S4
  line((4.65, 3.65), (6.15, 4.75), stroke: 0.85pt + ok_col, mark: arrow(ok_col))
  content((5.25, 4.55), anchor: "south", small(text(fill: ok_col)[派生]))

  box_node(draw, (6.2, 3.85), (11.1, 5.95),
    [*鉴权缓存 `S4`* \ #small[`Parent S1`  $L = 3$] \ #small[物理 1001 ms 状态正常]],
    bg: ok_col.lighten(90%), c: ok_col)

  // Branch down to cascading error span S2
  line((4.65, 2.75), (6.15, 1.65), stroke: 0.85pt + bad, mark: arrow(bad))
  content((5.25, 1.80), anchor: "north", small(text(fill: bad)[透传]))

  box_node(draw, (6.2, 0.45), (11.1, 2.55),
    [*调度节点 `S2`* \ #small[`Parent S1`  $L = 5$] \ #small[物理 1004 ms 级联超时]],
    bg: rgb("#FFF3BF"), c: warn)

  // Arrow right to root cause leaf error span S3
  line((11.15, 1.50), (12.55, 1.50), stroke: 0.95pt + bad, mark: arrow(bad))
  content((11.85, 1.80), anchor: "south", small(text(fill: bad)[调用]))

  box_node(draw, (12.6, 0.45), (17.6, 2.55),
    [*核函数 `S3` 首发根因* \ #small[`Parent S2`  $L = 12$] \ #small[物理 950 ms 时钟偏慢]],
    bg: bad.lighten(86%), c: bad, w: 1.1pt)

  // Top-right rule callout
  box_node(draw, (12.6, 3.85), (17.6, 5.95),
    [*兰波特逻辑时钟溯源* \ #small[按单调 $L$ 消除时钟偏斜] \ #small[检索无报错子跨度的 `S3`]],
    bg: accent.lighten(90%), c: accent)
})
