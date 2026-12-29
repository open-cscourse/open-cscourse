// FPGA vs custom ASIC same-node PPA gap and NRE volume crossover
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // Left panel: Same-process PPA overhead multipliers
  rect((0, 0), (7.65, 7.10), radius: 0.14, fill: grey.lighten(60%), stroke: 0.75pt + ink.lighten(35%))
  content((3.82, 6.68), anchor: "center", small[*同工艺纯软逻辑 FPGA 物理代价*])

  let metrics = (
    ([*硅片面积开销*], [20 至 35 倍], [开关盒与配置存储占大头], bad),
    ([*关键路径延迟*], [3 至 4 倍], [信号经多级可编程开关], warm),
    ([*动态翻转功耗*], [10 至 14 倍], [分段走线寄生电容显著], accent),
  )

  for i in range(3) {
    let yt = 6.15 - i * 1.52
    let yb = yt - 1.24
    let (nm, mul, rsn, col) = metrics.at(i)
    boxnode(draw, (0.35, yb), (7.30, yt),
      small[#text(fill: col)[#nm]：*#mul*\ #tiny[#rsn]],
      bg: white, c: col, w: 0.8pt)
  }

  boxnode(draw, (0.35, 0.35), (7.30, 1.38),
    tiny[*重度调用硬化 BRAM 与 DSP 后*\ 综合差距可收窄至 4 至 10 倍],
    bg: okcol.lighten(90%), c: okcol)

  // Right panel: NRE amortization & 30,000-unit breakeven chart
  rect((8.05, 0), (17.20, 7.10), radius: 0.14, fill: grey.lighten(60%), stroke: 0.75pt + ink.lighten(35%))
  content((12.62, 6.68), anchor: "center", small[*千万美元掩膜摊薄与量产盈亏交点*])

  rect((8.35, 0.35), (16.90, 6.15), radius: 0.10, fill: white, stroke: 0.75pt + ink.lighten(40%))

  // Axes
  line((9.25, 1.35), (16.45, 1.35), stroke: 0.85pt + ink, mark: arrow(ink))
  line((9.25, 1.35), (9.25, 5.75), stroke: 0.85pt + ink, mark: arrow(ink))
  content((16.35, 0.82), anchor: "east", tiny[出货量（颗）])
  content((9.42, 5.62), anchor: "west", tiny[累计总成本])

  // FPGA line: origin (9.25, 1.35) -> (15.85, 5.56)
  line((9.25, 1.35), (15.85, 5.56), stroke: 1.25pt + accent)
  content((14.85, 5.66), anchor: "east", tiny(text(fill: accent)[*FPGA（零掩膜，单颗 435 美元）*]))

  // ASIC line: high NRE intercept (9.25, 3.02) -> (16.15, 3.82)
  line((9.25, 3.02), (16.15, 3.82), stroke: 1.25pt + bad)
  content((16.65, 3.02), anchor: "east", align(right, tiny(text(fill: bad)[*定制 ASIC*\ 掩膜 1200 万，单颗 35 美元])))

  circle((12.45, 3.39), radius: 0.11, fill: okcol, stroke: 0.75pt + okcol)
  line((12.45, 3.39), (12.45, 1.35), stroke: (paint: okcol, thickness: 0.8pt, dash: "dashed"))
  content((12.45, 0.82), anchor: "center", tiny(text(fill: okcol)[*盈亏点 30,000 颗*]))

  content((10.75, 1.95), anchor: "center", tiny(text(fill: accent)[小批量选 FPGA]))
  content((14.75, 1.95), anchor: "center", tiny(text(fill: bad)[大量产选 ASIC]))
})
