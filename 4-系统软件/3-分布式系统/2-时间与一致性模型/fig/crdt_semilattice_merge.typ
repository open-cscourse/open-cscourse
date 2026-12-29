#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // Top contrast: LWW silent overwrite
  card(draw, (0.2, 4.95), (5.3, 6.65),
    small[R1 102 ms 写 `{"Book"}`],
    bg: soft, c: ink)

  card(draw, (5.8, 4.95), (11.1, 6.65),
    small[R2 快钟 106 ms 写 `{"Pen"}`],
    bg: soft, c: ink)

  line((11.15, 5.8), (11.95, 5.8), stroke: 0.9pt + bad, mark: arrow(bad))

  card(draw, (12.0, 4.95), (17.3, 6.65),
    small[LWW 仅留 106 ms\
      `"Book"` 被静默丢弃],
    bg: bad.lighten(92%), c: bad)

  line((0.2, 4.5), (17.3, 4.5), stroke: (paint: muted.lighten(35%), thickness: 0.7pt, dash: "dashed"))

  // Bottom diamond: Semilattice CRDT divergence and join
  card(draw, (0.2, 1.35), (4.2, 3.35),
    small[分区前共同初态\
      集合含 `(Book, t1)`\
      计数 `P=[10,0]`],
    bg: soft, c: ink)

  line((4.25, 2.75), (5.15, 3.35), stroke: 0.9pt + accent, mark: arrow(accent))
  line((4.25, 1.95), (5.15, 1.35), stroke: 0.9pt + purple, mark: arrow(purple))

  card(draw, (5.2, 2.55), (10.9, 4.15),
    small[R1 新增新唯一标签\
      加 `(Book, t2)` 与 `(Pen, t3)`],
    bg: accent.lighten(92%), c: accent)

  card(draw, (5.2, 0.45), (10.9, 2.05),
    small[R2 移除仅墓碑化已见 `{t1}`\
      槽 1 更新 `P=[0,5] N=[0,2]`],
    bg: purple.lighten(92%), c: purple)

  line((10.95, 3.35), (11.95, 2.75), stroke: 0.9pt + ok, mark: arrow(ok))
  line((10.95, 1.35), (11.95, 1.95), stroke: 0.9pt + ok, mark: arrow(ok))

  card(draw, (12.0, 0.75), (17.3, 3.95),
    small[并半格汇合 $A union.sq B$\
      交换、结合、幂等免协调\
      注销 `t1` 保留 `t2, t3`\
      逐槽 `max` 收敛净值 13],
    bg: ok.lighten(91%), c: ok)
})
