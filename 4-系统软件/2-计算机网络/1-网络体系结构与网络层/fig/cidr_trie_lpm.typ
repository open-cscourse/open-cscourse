#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0.1, 0.2), (7.9, 7.2), radius: 0.12, fill: grey.lighten(60%), stroke: 0.8pt + ink)
  content((4.0, 6.80), anchor: "center", [CIDR 前缀聚合与迁移子网例外])

  box(draw, (0.4, 4.45), (3.8, 6.20), small[连续子网群\ `203.0.0.0/24` ..])
  box(draw, (4.3, 4.45), (7.6, 6.20), small[运营商 A 聚合\ `203.0.0.0/16`], hi: true)
  line((3.82, 5.32), (4.28, 5.32), stroke: 0.85pt + accent, mark: arrow(accent))

  box(draw, (0.4, 2.15), (3.8, 3.90), small[携号迁移子网\ `203.0.113.0/24`], err: true)
  box(draw, (4.3, 2.15), (7.6, 3.90), small[运营商 B 明细\ `203.0.113.0/24`], err: true)
  line((3.82, 3.02), (4.28, 3.02), stroke: 0.85pt + bad, mark: arrow(bad))

  box(draw, (0.4, 0.55), (7.6, 1.70), small[聚合大幅压缩骨干表项，明细前缀保留独立出口])

  rect((8.3, 0.2), (17.3, 7.2), radius: 0.12, fill: accent.lighten(95%), stroke: 0.8pt + accent)
  content((12.8, 6.80), anchor: "center", text(fill: accent)[前缀树最长前缀匹配（查 203.0.113.45）])

  box(draw, (10.2, 5.35), (15.4, 6.35), small[根节点 `0.0.0.0/0` -> 默认口], muted: true)
  box(draw, (8.7, 3.45), (13.7, 4.65), small[第 16 层命中 `/16` -> 口 A], hi: true)
  box(draw, (11.1, 1.80), (16.9, 3.00), small[第 24 层命中 `/24` -> 选口 B], err: true, w: 0.95pt)

  line((12.2, 5.33), (11.2, 4.67), stroke: 0.85pt + ink, mark: arrow(ink))
  content((10.6, 5.05), anchor: "east", tiny[高 16 位])
  line((11.8, 3.43), (13.4, 3.02), stroke: 0.9pt + bad, mark: arrow(bad))
  content((14.6, 3.30), anchor: "west", tiny(text(fill: bad)[第 17..24 位]))

  box(draw, (8.7, 0.55), (16.9, 1.50), small[多步长前缀树每次查 4 至 8 位以减少访存次数])
})
