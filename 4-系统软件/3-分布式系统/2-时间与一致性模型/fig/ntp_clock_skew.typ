#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  content((0.9, 6.2), anchor: "center", [时间源 S])
  line((1.9, 6.2), (10.3, 6.2), stroke: 0.9pt + ink, mark: arrow(ink))
  content((0.9, 4.1), anchor: "center", [节点 B])
  line((1.9, 4.1), (10.3, 4.1), stroke: 0.9pt + ink, mark: arrow(ink))

  circle((2.7, 4.1), radius: 0.09, fill: accent, stroke: none)
  content((2.7, 3.68), anchor: "center", small[$t_1$])
  circle((3.6, 6.2), radius: 0.09, fill: accent, stroke: none)
  content((3.6, 6.62), anchor: "center", small[$t_2$])
  line((2.76, 4.22), (3.54, 6.08), stroke: 0.9pt + ok, mark: arrow(ok))
  content((2.35, 5.2), anchor: "center", small(text(fill: ok)[去程 1 ms]))

  circle((4.9, 6.2), radius: 0.09, fill: bad, stroke: none)
  content((4.9, 6.62), anchor: "center", small[$t_3$])
  circle((9.2, 4.1), radius: 0.09, fill: bad, stroke: none)
  content((9.2, 3.68), anchor: "center", small[$t_4$])
  line((5.0, 6.12), (9.1, 4.18), stroke: 0.95pt + bad, mark: arrow(bad))
  content((7.55, 5.5), anchor: "center", small(text(fill: bad)[回程排队 35 ms]))

  card(draw, (10.9, 3.75), (17.2, 6.65),
    small[NTP 对称延迟假设偏斜误差\
      往返总延迟 $delta = 36$ ms\
      校准残余偏斜达 17 ms\
      理论误差界 $plus.minus delta / 2$],
    bg: accent.lighten(92%), c: accent)

  line((0.3, 3.15), (17.2, 3.15), stroke: (paint: muted.lighten(35%), thickness: 0.7pt, dash: "dashed"))

  card(draw, (0.3, 0.4), (5.3, 2.65),
    small[节点 A（晶振偏快）\
      本地 105 ms 写入原帖],
    bg: accent.lighten(92%), c: accent)

  line((5.35, 1.52), (6.55, 1.52), stroke: 0.9pt + ink, mark: arrow(ink))
  content((5.95, 2.02), anchor: "center", small[4 ms])

  card(draw, (6.6, 0.4), (11.8, 2.65),
    small[节点 B（墙钟慢 15 ms）\
      本地 94 ms 追加回帖],
    bg: soft, c: ink)

  line((11.85, 1.52), (12.65, 1.52), stroke: 0.9pt + bad, mark: arrow(bad))

  card(draw, (12.7, 0.4), (17.2, 2.65),
    small[按本地墙钟升序回放\
      94 ms 早于 105 ms\
      回帖颠倒排在原帖前],
    bg: bad.lighten(92%), c: bad)
})
