#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  rect((0.0, 0.0), (7.1, 6.2), radius: 0.14, fill: soft, stroke: 0.7pt + ink.lighten(50%))
  content((3.55, 5.75), title_txt[热数据三副本（额外开销 200%）])

  box_node(draw, (1.25, 4.15), (5.85, 5.15),
    [#small[热数据块 D1（64 MiB）]],
    bg: white, c: accent)

  box_node(draw, (0.30, 1.80), (2.25, 3.25),
    [#small[机架 1]\ #tiny[副本 D1]],
    bg: accent.lighten(91%), c: accent)

  box_node(draw, (2.55, 1.80), (4.55, 3.25),
    [#small[机架 2]\ #tiny[副本 D1]],
    bg: accent.lighten(91%), c: accent)

  box_node(draw, (4.85, 1.80), (6.80, 3.25),
    [#small[机架 3]\ #tiny[副本 D1]],
    bg: accent.lighten(91%), c: accent)

  line((2.45, 4.15), (1.28, 3.25), stroke: 0.9pt + accent, mark: arrow(accent))
  line((3.55, 4.15), (3.55, 3.25), stroke: 0.9pt + accent, mark: arrow(accent))
  line((4.65, 4.15), (5.82, 3.25), stroke: 0.9pt + accent, mark: arrow(accent))

  box_node(draw, (0.30, 0.35), (6.80, 1.25),
    [#tiny[单跳直读低延迟，总占 3 倍物理空间]],
    bg: white, c: amb, w: 0.7pt)

  line((7.20, 3.10), (8.70, 3.10), stroke: 1.2pt + okc, mark: arrow(okc))
  content((7.95, 3.55), [#tiny[转冷编码]])

  rect((8.8, 0.0), (17.1, 6.2), radius: 0.14, fill: soft, stroke: 0.7pt + ink.lighten(50%))
  content((12.95, 5.75), title_txt[冷数据 RS(6, 3) 纠删码（额外开销 50%）])

  box_node(draw, (9.10, 3.85), (13.05, 5.20),
    [#small[6 个数据块 D1..D6]\ #tiny[原始有效容量 1.0x]],
    bg: white, c: accent)

  box_node(draw, (13.35, 3.85), (16.80, 5.20),
    [#small[3 个校验块 P1..P3]\ #tiny[冗余开销仅 0.5x]],
    bg: okc.lighten(91%), c: okc)

  box_node(draw, (9.10, 1.80), (16.80, 3.25),
    [#small[Ceph CRUSH 伪随机拓扑计算（免中心表）]\ #tiny[按故障域规则打散至 9 个独立机架]],
    bg: amb.lighten(92%), c: amb)

  line((11.08, 3.85), (11.75, 3.25), stroke: 0.9pt + accent, mark: arrow(accent))
  line((15.08, 3.85), (14.30, 3.25), stroke: 0.9pt + okc, mark: arrow(okc))

  box_node(draw, (9.10, 0.35), (16.80, 1.25),
    [#tiny[容忍任意 3 块同时损毁，省去一半总容量]],
    bg: white, c: okc, w: 0.7pt)
})
