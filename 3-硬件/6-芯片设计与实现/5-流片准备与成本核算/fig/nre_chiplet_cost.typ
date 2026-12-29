#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0.0, 0.3), (8.6, 6.2), radius: 0.14, fill: panel, stroke: 0.75pt + muted)
  content((4.3, 5.78), anchor: "center", bold[掩膜 NRE 摊销与出货量拐点])

  rect((0.4, 1.2), (8.2, 5.25), radius: 0.10, fill: white, stroke: 0.65pt + muted)

  line((1.3, 1.75), (7.8, 1.75), stroke: 0.8pt + ink, mark: arrow(ink))
  line((1.3, 1.75), (1.3, 4.90), stroke: 0.8pt + ink, mark: arrow(ink))
  content((4.5, 0.72), anchor: "center", small[出货量对数轴（10³ 至 10⁶ 颗）])
  content((1.55, 4.96), anchor: "west", tiny[单颗总成本])

  line((1.6, 3.30), (3.55, 3.22), (5.6, 3.20), (7.5, 3.19), stroke: 1.15pt + accent)
  content((5.65, 3.58), anchor: "center", tiny(text(fill: accent)[MPW 拼车 (420 美元/颗)]))

  line((1.6, 4.65), (3.55, 3.22), (4.95, 2.12), (7.5, 1.95), stroke: 1.2pt + warm)
  content((6.25, 2.48), anchor: "center", tiny(text(fill: warm)[专用掩膜 (百万颗 28.2 美元)]))

  circle((3.55, 3.22), radius: 0.11, fill: bad, stroke: white + 0.6pt)
  content((4.05, 4.18), anchor: "center", small(text(fill: bad)[8013 颗平衡拐点]))
  line((3.85, 3.92), (3.60, 3.35), stroke: 0.7pt + bad, mark: arrow(bad))

  rect((9.0, 0.3), (17.8, 6.2), radius: 0.14, fill: panel, stroke: 0.75pt + muted)
  content((13.4, 5.78), anchor: "center", bold[大芯片拆分为四芯粒的成本拐点])

  boxnode(draw, (9.35, 3.72), (17.45, 5.32),
    [#bold[600 mm² 单颗巨型芯片]\ #small[良率 57.87%，单颗良片硅成本 321.49 美元]],
    bg: bad.lighten(91%), c: bad)

  line((13.4, 3.72), (13.4, 3.00), stroke: 0.95pt + okcol, mark: arrow(okcol))
  content((13.6, 3.36), anchor: "west", tiny(text(fill: okcol)[含 8% 互连开销]))

  boxnode(draw, (9.35, 0.65), (17.45, 3.00),
    [#bold[4 × 162 mm² 计算芯粒合封]\ #small[良率升至 85.40%，单颗芯粒 51.05 美元\ 4 颗硅片加 28 美元封装共 232.20 美元（净省 27.8%）]],
    bg: okcol.lighten(90%), c: okcol)
})
