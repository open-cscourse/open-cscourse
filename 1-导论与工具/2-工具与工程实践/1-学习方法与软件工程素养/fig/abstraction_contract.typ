#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  boxnode(draw, (1.8, 5.40), (15.2, 6.50),
    [*外部调用方* #small[仅依赖公开窄接口，不触碰私有字段]],
    bg: white, c: ink)

  line((5.6, 5.40), (5.6, 4.70), stroke: 0.9pt + accent, mark: arrow(accent))
  content((5.3, 5.05), anchor: "east", small(text(fill: accent)[前置条件]))

  line((11.4, 4.70), (11.4, 5.40), stroke: 0.9pt + okcol, mark: arrow(okcol))
  content((11.7, 5.05), anchor: "west", small(text(fill: okcol)[后置条件]))

  boxnode(draw, (0.3, 3.35), (16.7, 4.70),
    [*窄接口规格契约（表示独立性防火墙）*\ #small[前置条件（入队未满） -> 后置条件（更新先进先出序列）]],
    bg: accent.lighten(91%), c: accent, w: 1.0pt)

  boxnode(draw, (0.5, 1.65), (7.6, 2.95),
    [*原型表示（动态列表）*\ #small[变长列表存储，头部出队 O(n)]],
    bg: grey, c: ink)

  line((7.6, 2.30), (9.4, 2.30), stroke: 0.9pt + accent, mark: arrow(accent))
  content((8.5, 2.68), anchor: "center", small(text(fill: accent)[平滑演进]))

  boxnode(draw, (9.4, 1.65), (16.5, 2.95),
    [*优化表示（环形数组）*\ #small[定长数组加游标，出入队 O(1)]],
    bg: accent.lighten(92%), c: accent)

  boxnode(draw, (0.5, 0.20), (16.5, 1.30),
    [*表示不变量与 `check_rep()` 断言* #small[核验游标范围、空闲槽置空与副本隔离]],
    bg: okcol.lighten(91%), c: okcol)
})
