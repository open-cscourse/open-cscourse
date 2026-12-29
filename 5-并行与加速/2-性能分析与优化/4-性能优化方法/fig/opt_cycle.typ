#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  unit(draw, (0.0, 4.1), (3.4, 5.7),
    [1. 基准建账\ #tiny[定目标与等价测试]],
    bg: accent.lighten(90%), c: accent, w: 0.85pt)

  line((3.4, 4.9), (4.2, 4.9), stroke: 0.85pt + accent, mark: arrow(accent))

  unit(draw, (4.2, 4.1), (7.8, 5.7),
    [2. 剖析定位\ #tiny[稳态预热锁首瓶颈]],
    bg: white, c: accent, w: 0.85pt)

  line((7.8, 4.9), (8.6, 4.9), stroke: 0.85pt + accent, mark: arrow(accent))

  unit(draw, (8.6, 4.1), (12.4, 5.7),
    [3. 物理下界对比\ #tiny[阿姆达尔与屋顶线上界]],
    bg: white, c: accent, w: 0.85pt)

  line((12.4, 4.9), (13.2, 4.9), stroke: 0.85pt + gold, mark: arrow(gold))

  unit(draw, (13.2, 4.1), (17.0, 5.7),
    [4. 单变量实验\ #tiny[逐项改造验数值误差]],
    bg: gold.lighten(90%), c: gold, w: 0.85pt)

  line((15.1, 4.1), (15.1, 2.7), (12.4, 2.7), stroke: 0.85pt + okcol, mark: arrow(okcol))

  unit(draw, (6.0, 1.9), (12.4, 3.5),
    [5. 复测与回归守护\ #tiny[核查瓶颈接力迁移或固化门禁]],
    bg: okcol.lighten(90%), c: okcol, w: 0.85pt)

  line((6.0, 2.7), (6.0, 4.1), stroke: (paint: accent, thickness: 0.85pt, dash: "dashed"), mark: arrow(accent))
  content((5.75, 3.4), anchor: "east", tiny(text(fill: accent)[次席升为新瓶颈]))

  line((9.2, 1.9), (9.2, 1.15), stroke: 0.85pt + okcol, mark: arrow(okcol))
  unit(draw, (6.7, 0.25), (11.7, 1.15),
    tiny(text(fill: okcol)[达标或触顶即入库守护]),
    bg: white, c: okcol, w: 0.8pt)

  // 左下瓶颈迁移定量示意
  content((0.0, 2.15), anchor: "west", tiny[初态])
  rect((1.0, 1.9), (3.1, 2.4), fill: bad.lighten(55%), stroke: 0.65pt + bad)
  content((2.05, 2.15), anchor: "center", micro[热点甲 65%])
  rect((3.1, 1.9), (4.1, 2.4), fill: gold.lighten(60%), stroke: 0.65pt + gold)
  content((3.6, 2.15), anchor: "center", micro[乙])
  rect((4.1, 1.9), (4.6, 2.4), fill: grey, stroke: 0.65pt + ink)

  content((0.0, 1.25), anchor: "west", tiny[首轮])
  rect((1.0, 1.0), (1.55, 1.5), fill: bad.lighten(55%), stroke: 0.65pt + bad)
  rect((1.55, 1.0), (3.05, 1.5), fill: gold.lighten(60%), stroke: 0.65pt + gold)
  content((2.3, 1.25), anchor: "center", micro[新瓶颈乙])
  rect((3.05, 1.0), (3.55, 1.5), fill: grey, stroke: 0.65pt + ink)
})
