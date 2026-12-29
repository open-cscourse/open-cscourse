// 7.3.3 多分支有向无环图非法成环死锁反例与基于后支配树的合法菱形尾声融合
#import "common.typ": *
#show: page-setup

#canvas(length: 0.78cm, {
  import draw: *
  let pw = 8.4
  let gap = 0.7

  // (a) 左栏：跨越外部密集核心强行融合导致有向环死锁
  let x0 = 0.0
  rect((x0, 0.0), (x0 + pw, 8.8), radius: 0.18, fill: orange-bg, stroke: 0.85pt + red-s)
  content((x0 + pw / 2, 8.28), anchor: "center", text(fill: red-s, weight: "medium")[（a）跨外部算子误融导致商图死锁环])

  // 左侧原分支
  box-node(draw, (x0 + 0.45, 6.45), (x0 + 3.65, 7.55), [0 `ReLU`（单射）], fill-c: white, stroke-c: grey-s)
  box-node(draw, (x0 + 1.15, 4.35), (x0 + 4.15, 5.65), [1 `Conv2d` \ #sm[外部密集核心]], fill-c: orange-f, stroke-c: orange-s)
  box-node(draw, (x0 + 0.45, 2.35), (x0 + 3.65, 3.45), [2 `Add`（汇合点）], fill-c: white, stroke-c: grey-s)

  line((x0 + 2.45, 6.45), (x0 + 2.65, 5.65), stroke: 0.85pt + ink, mark: arr(ink))
  line((x0 + 2.65, 4.35), (x0 + 2.45, 3.45), stroke: 0.85pt + ink, mark: arr(ink))
  line((x0 + 0.95, 6.45), (x0 + 0.95, 3.45), stroke: 0.9pt + red-s, mark: arr(red-s))

  // 右侧死锁商图
  box-node(draw, (x0 + 4.65, 5.55), (x0 + 7.95, 7.25),
    text(fill: red-s)[误融核 `{0, 2}` \ #sm[产出 0 又等待 1]], fill-c: red-f, stroke-c: red-s)
  box-node(draw, (x0 + 4.65, 2.65), (x0 + 7.95, 4.35),
    [外部核 `1 Conv2d` \ #sm[等待 0 输出]], fill-c: orange-f, stroke-c: orange-s)

  line((x0 + 5.75, 5.55), (x0 + 5.75, 4.35), stroke: 1.0pt + red-s, mark: arr(red-s))
  line((x0 + 6.85, 4.35), (x0 + 6.85, 5.55), stroke: 1.0pt + red-s, mark: arr(red-s))
  content((x0 + 6.30, 4.95), anchor: "center", sm(text(fill: red-s)[死锁]))

  box-node(draw, (x0 + 0.45, 0.40), (x0 + pw - 0.45, 1.85),
    [路径含密集核心 1，拦截跨路合并 \ #sm[合法无环分组保持 `[0]` 与 `[1, 2]`]],
    fill-c: white, stroke-c: red-s)

  // (b) 右栏：后支配树全路径兼容下的合法菱形融合
  let x1 = pw + gap
  rect((x1, 0.0), (x1 + pw, 8.8), radius: 0.18, fill: blue-bg, stroke: 0.85pt + blue-s)
  content((x1 + pw / 2, 8.28), anchor: "center", text(fill: blue-s, weight: "medium")[（b）后支配树检验放行的合法菱形融合])

  rect((x1 + 0.45, 2.15), (x1 + pw - 0.45, 7.75), radius: 0.16, fill: blue-f,
    stroke: (paint: blue-s, thickness: 0.95pt, dash: "dashed"))

  box-node(draw, (x1 + 1.55, 6.55), (x1 + pw - 1.55, 7.50),
    [0 `MatMul`（唯一密集入口）], fill-c: white, stroke-c: blue-s)
  line((x1 + pw / 2, 6.55), (x1 + pw / 2, 6.00), stroke: 0.85pt + blue-s, mark: arr(blue-s))

  box-node(draw, (x1 + 1.55, 5.05), (x1 + pw - 1.55, 6.00),
    [1 `BiasAdd`（`ipdom(1) = 4`）], fill-c: white, stroke-c: blue-s)

  box-node(draw, (x1 + 0.75, 3.65), (x1 + 3.95, 4.55), [2 `Mul`（单射）], fill-c: white, stroke-c: blue-s)
  box-node(draw, (x1 + 4.45, 3.65), (x1 + 7.65, 4.55), [3 `GELU`（单射）], fill-c: white, stroke-c: blue-s)
  line((x1 + 3.2, 5.05), (x1 + 2.35, 4.55), stroke: 0.85pt + blue-s, mark: arr(blue-s))
  line((x1 + 5.2, 5.05), (x1 + 6.05, 4.55), stroke: 0.85pt + blue-s, mark: arr(blue-s))

  box-node(draw, (x1 + 1.55, 2.35), (x1 + pw - 1.55, 3.25),
    [4 `Add`（直接后支配汇合点）], fill-c: green-f, stroke-c: green-s)
  line((x1 + 2.35, 3.65), (x1 + 3.2, 3.25), stroke: 0.85pt + blue-s, mark: arr(blue-s))
  line((x1 + 6.05, 3.65), (x1 + 5.2, 3.25), stroke: 0.85pt + blue-s, mark: arr(blue-s))

  box-node(draw, (x1 + 0.45, 0.40), (x1 + pw - 0.45, 1.85),
    [中间支路 `{2, 3}` 全单射且无外逃旁路 \ #sm(text(fill: blue-s)[单次融合核 `{0, 1, 2, 3, 4}` 严格无环])],
    fill-c: white, stroke-c: blue-s)
})
