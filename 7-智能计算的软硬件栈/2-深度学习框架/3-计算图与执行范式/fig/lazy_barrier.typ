// 惰性求值待求值闭包累积与物化屏障活跃子图裁剪
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  card(draw, (0.0, 2.0), (3.5, 3.6),
    [*叶子输入*\ #small[`lx, lb` 持有初值]],
    fill: grey-f, stroke-c: grey-s)

  card(draw, (4.3, 2.0), (8.0, 3.6),
    [*闭包* `l_hidden`\ #small[记录 `add` 暂不执行]],
    fill: blue-f, stroke-c: blue-s)

  card(draw, (8.8, 3.5), (12.5, 5.1),
    [*闭包* `l_out`\ #small[记录 `relu` 待求值]],
    fill: blue-f, stroke-c: blue-s)

  card(draw, (13.3, 3.3), (17.8, 5.3),
    [*物化屏障*\ #small[`materialize(l_out)`]\ #small[仅执行 2 次活跃核函数]],
    fill: green-f, stroke-c: green-s)

  card(draw, (8.8, 0.4), (12.5, 2.0),
    [旁路闭包\ #small[`add` 与 `relu`]],
    fill: grey-f, stroke-c: grey-s, dash: "dashed")

  card(draw, (13.3, 0.4), (17.8, 2.0),
    [未引用死分支\ #small[屏障不可达，跳过 2 核]],
    fill: orange-f, stroke-c: orange-s, dash: "dashed")

  line((3.5, 2.8), (4.3, 2.8), stroke: 0.95pt + blue-s, mark: arrow(blue-s))
  line((8.0, 3.1), (8.8, 4.3), stroke: 0.95pt + blue-s, mark: arrow(blue-s))
  line((12.5, 4.3), (13.3, 4.3), stroke: 1.0pt + green-s, mark: arrow(green-s))
  line((8.0, 2.5), (8.8, 1.2), stroke: (paint: grey-s, thickness: 0.9pt, dash: "dashed"), mark: arrow(grey-s))
  line((12.5, 1.2), (13.3, 1.2), stroke: (paint: orange-s, thickness: 0.9pt, dash: "dashed"), mark: arrow(orange-s))
})
