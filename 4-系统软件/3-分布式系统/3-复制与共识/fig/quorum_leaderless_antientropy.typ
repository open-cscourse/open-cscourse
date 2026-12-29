#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((3.5, 3.65), (13.3, 6.95), radius: 0.16, fill: accent.lighten(92%), stroke: 0.85pt + accent)
  rect((3.5, 2.35), (13.3, 5.55), radius: 0.16, fill: purple.lighten(93%), stroke: (paint: purple, thickness: 0.85pt, dash: "dashed"))

  boxnode(draw, (0.0, 4.8), (3.0, 6.7),
    small[并发写入\ 法定人数\ $W = 2$],
    bg: accent.lighten(90%), c: accent)

  boxnode(draw, (4.2, 5.75), (12.6, 6.75),
    small[可用区 1 副本 R1：收到新写 `(v=2, "beta")`],
    bg: white, c: accent)

  boxnode(draw, (4.2, 4.10), (12.6, 5.20),
    small[可用区 2 交集副本 R2：持有最新 `(v=2, "beta")`],
    bg: okcol.lighten(88%), c: okcol, w: 1.0pt)

  boxnode(draw, (4.2, 2.55), (12.6, 3.55),
    small(text(fill: bad)[可用区 3 副本 R3：网络抖动漏写，暂留旧值 `v=1`]),
    bg: white, c: bad)

  boxnode(draw, (13.8, 2.6), (16.8, 4.6),
    small[并发读取\ 法定人数\ $R = 2$],
    bg: purple.lighten(92%), c: purple)

  line((3.0, 5.95), (4.2, 6.25), stroke: 0.85pt + accent, mark: arrow(accent))
  line((3.0, 5.45), (4.2, 4.65), stroke: 0.85pt + accent, mark: arrow(accent))
  line((12.6, 4.65), (13.8, 3.85), stroke: 0.85pt + purple, mark: arrow(purple))
  line((12.6, 3.05), (13.8, 3.35), stroke: 0.85pt + purple, mark: arrow(purple))

  boxnode(draw, (0.0, 0.2), (8.1, 1.9),
    small[抽屉原理 $W + R > N$：读写集合必共享交集副本\ 读端按最高版本号取新值并触发读修复回写 R3],
    bg: okcol.lighten(90%), c: okcol)

  boxnode(draw, (8.7, 0.2), (16.8, 1.9),
    small[后台反熵同步：副本定期比对哈希摘要树\ 异步修复冷数据差异，但缺乏并发写严格全序],
    bg: muted, c: ink)
})
