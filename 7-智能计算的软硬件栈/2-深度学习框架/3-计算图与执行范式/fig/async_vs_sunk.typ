// 小算子序列下动态异步发射气泡与整图下沉连续发射时序对比
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  content((1.65, 4.45), [*动态图主机*])
  card(draw, (3.4, 3.95), (6.6, 4.95), [#small[分派 1 (12μs)]], fill: grey-f, stroke-c: grey-s)
  card(draw, (6.6, 3.95), (9.8, 4.95), [#small[分派 2 (12μs)]], fill: grey-f, stroke-c: grey-s)
  card(draw, (9.8, 3.95), (13.0, 4.95), [#small[分派 3 (12μs)]], fill: grey-f, stroke-c: grey-s)
  card(draw, (13.0, 3.95), (16.2, 4.95), [#small[分派 4 (12μs)]], fill: grey-f, stroke-c: grey-s)

  content((1.65, 2.95), [*动态图设备*])
  card(draw, (6.6, 2.45), (7.8, 3.45), [#small[核1]], fill: blue-f, stroke-c: blue-s)
  card(draw, (7.8, 2.45), (9.8, 3.45), text(fill: orange-s)[#small[气泡]], fill: orange-f, stroke-c: orange-s, dash: "dashed")
  card(draw, (9.8, 2.45), (11.0, 3.45), [#small[核2]], fill: blue-f, stroke-c: blue-s)
  card(draw, (11.0, 2.45), (13.0, 3.45), text(fill: orange-s)[#small[气泡]], fill: orange-f, stroke-c: orange-s, dash: "dashed")
  card(draw, (13.0, 2.45), (14.2, 3.45), [#small[核3]], fill: blue-f, stroke-c: blue-s)
  card(draw, (14.2, 2.45), (16.2, 3.45), text(fill: orange-s)[#small[气泡]], fill: orange-f, stroke-c: orange-s, dash: "dashed")
  card(draw, (16.2, 2.45), (17.4, 3.45), [#small[核4]], fill: blue-f, stroke-c: blue-s)

  line((0.2, 1.95), (17.6, 1.95), stroke: (paint: grey-s, thickness: 0.6pt, dash: "dashed"))

  content((1.65, 0.95), [*整图下沉*])
  card(draw, (3.4, 0.45), (5.5, 1.45), [#small[触发 5μs]], fill: green-f, stroke-c: green-s)
  card(draw, (5.5, 0.45), (6.7, 1.45), [#small[核1]], fill: blue-f, stroke-c: blue-s)
  card(draw, (6.7, 0.45), (7.9, 1.45), [#small[核2]], fill: blue-f, stroke-c: blue-s)
  card(draw, (7.9, 0.45), (9.1, 1.45), [#small[核3]], fill: blue-f, stroke-c: blue-s)
  card(draw, (9.1, 0.45), (10.3, 1.45), [#small[核4]], fill: blue-f, stroke-c: blue-s)

  card(draw, (10.9, 0.3), (17.6, 1.6),
    [#small[消除主机发射气泡（8 核降至 29μs）]\ #small[独立核间仍需读写片外 HBM]],
    fill: green-f, stroke-c: green-s)
})
