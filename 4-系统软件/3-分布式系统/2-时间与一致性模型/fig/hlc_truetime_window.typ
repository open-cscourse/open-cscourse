#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  card(draw, (0.3, 4.15), (5.3, 6.65),
    small[A 发包（墙钟 105 ms）\
      $l = max(0, 105) = 105$\
      发出 `HLC = (105, 0)`],
    bg: accent.lighten(92%), c: accent)

  line((5.35, 5.4), (6.25, 5.4), stroke: 0.9pt + accent, mark: arrow(accent))

  card(draw, (6.3, 4.15), (11.7, 6.65),
    small[B 收包（慢钟 94 ms）\
      $l = max(94, 105) = 105$\
      推进 `HLC = (105, 1)`],
    bg: accent.lighten(92%), c: accent)

  card(draw, (12.2, 4.15), (17.3, 6.65),
    small[混合逻辑时钟 64 位编码\
      高位紧贴物理墙钟读数\
      低位吸收偏斜保因果单调],
    bg: ok.lighten(91%), c: ok)

  line((0.3, 3.65), (17.3, 3.65), stroke: (paint: muted.lighten(35%), thickness: 0.7pt, dash: "dashed"))

  line((0.7, 1.15), (11.6, 1.15), stroke: 0.9pt + ink, mark: arrow(ink))
  content((11.1, 0.65), anchor: "center", small[物理时间 $t$])

  rect((1.1, 1.80), (6.1, 2.80), radius: 0.08, fill: bad.lighten(92%), stroke: 0.8pt + bad)
  content((3.6, 2.30), anchor: "center", small[不确定区间 $[s_1 - epsilon, s_1 + epsilon]$])

  rect((3.6, 1.0), (7.6, 1.3), fill: accent.lighten(75%), stroke: 0.8pt + accent)
  content((5.6, 3.18), anchor: "center", small(text(fill: accent)[T1 提交等待 $2 epsilon$ 后才返回]))
  line((7.6, 2.9), (7.6, 1.15), stroke: (paint: accent, thickness: 0.8pt, dash: "dashed"))

  circle((8.8, 1.15), radius: 0.10, fill: ok, stroke: none)
  content((9.7, 2.15), anchor: "center", small(text(fill: ok)[后发事务 T2\ 必获 $s_2 > s_1$]))

  card(draw, (12.2, 0.4), (17.3, 3.25),
    small[Spanner TrueTime 窗口\
      GPS 与原子钟控误差 $epsilon$\
      提交等待 $2 epsilon$ 免跨机协调\
      兑现全局外部实时顺序],
    bg: purple.lighten(92%), c: purple)
})
