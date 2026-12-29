#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // Lane 1: Linearizable (H1)
  content((0.7, 6.25), anchor: "center", small[C1])
  card(draw, (1.4, 5.85), (4.8, 6.65), small[$W(x, 1)$], bg: accent.lighten(92%), c: accent)
  circle((3.3, 6.65), radius: 0.09, fill: bad, stroke: none)

  content((0.7, 5.25), anchor: "center", small[C2])
  card(draw, (3.2, 4.85), (6.8, 5.65), small[$R(x) -> 1$], bg: ok.lighten(91%), c: ok)
  circle((5.2, 5.65), radius: 0.09, fill: bad, stroke: none)

  line((4.8, 6.72), (4.8, 4.75), stroke: (paint: bad, thickness: 0.75pt, dash: "dashed"))

  content((7.4, 5.25), anchor: "center", small[C3])
  card(draw, (8.0, 4.85), (11.6, 5.65), small[$R(x) -> 1$], bg: ok.lighten(91%), c: ok)
  circle((9.6, 5.65), radius: 0.09, fill: bad, stroke: none)

  card(draw, (12.3, 4.85), (17.9, 6.65),
    small[满足线性一致性\
      红点为区间内生效点\
      写返回后新读必见新值],
    bg: ok.lighten(91%), c: ok)

  line((0.3, 4.45), (17.9, 4.45), stroke: (paint: muted.lighten(35%), thickness: 0.7pt, dash: "dashed"))

  // Lane 2: Sequential only (H2)
  content((0.7, 3.75), anchor: "center", small[C1])
  card(draw, (1.4, 3.35), (4.8, 4.15), small[$W(x, 1)$ 已返回], bg: accent.lighten(92%), c: accent)

  line((5.6, 4.2), (5.6, 2.3), stroke: (paint: bad, thickness: 0.75pt, dash: "dashed"))

  content((0.7, 2.75), anchor: "center", small[C2])
  card(draw, (6.5, 2.35), (11.4, 3.15), small[$R(x) -> 0$ 读到旧值], bg: bad.lighten(92%), c: bad)

  card(draw, (12.3, 2.35), (17.9, 4.15),
    small[仅满足顺序一致性\
      违背跨进程实时新鲜度\
      重排 C2 读在 C1 写前合法],
    bg: accent.lighten(92%), c: accent)

  line((0.3, 2.02), (17.9, 2.02), stroke: (paint: muted.lighten(35%), thickness: 0.7pt, dash: "dashed"))

  // Lane 3: Causal only (H3)
  card(draw, (0.4, 1.05), (4.7, 1.80), small[C1 并发写 $W(x, 1)$], bg: soft, c: ink)
  card(draw, (0.4, 0.10), (4.7, 0.85), small[C2 并发写 $W(x, 2)$], bg: soft, c: ink)

  card(draw, (5.4, 1.05), (11.6, 1.80), small[C3 依次读到 $1, 2$], bg: purple.lighten(92%), c: purple)
  card(draw, (5.4, 0.10), (11.6, 0.85), small[C4 依次读到 $2, 1$], bg: purple.lighten(92%), c: purple)

  card(draw, (12.3, 0.10), (17.9, 1.80),
    small[仅满足因果一致性\
      并发写入观察次序相反\
      无统一全局操作全序],
    bg: bad.lighten(92%), c: bad)
})
