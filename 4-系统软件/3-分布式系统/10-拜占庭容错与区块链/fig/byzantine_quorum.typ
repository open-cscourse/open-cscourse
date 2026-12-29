#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  // 左面板：三节点一叛徒不可解反例
  rect((0.0, 0.0), (8.1, 7.0), radius: 0.16, fill: soft, stroke: 0.7pt + grey)
  content((4.05, 6.52), [三节点一叛徒反例（$N = 3, f = 1$）])

  card(draw, (2.55, 4.90), (5.55, 5.95), [叛徒 $R_2$\ #tiny[两面派双面发包]], bg: bad.lighten(90%), c: bad)
  card(draw, (0.45, 2.35), (3.35, 3.45), [诚实 $R_0$\ #tiny[收齐 2 票提交甲]], bg: white, c: accent)
  card(draw, (4.75, 2.35), (7.65, 3.45), [诚实 $R_1$\ #tiny[收齐 2 票提交乙]], bg: white, c: accent)

  line((3.35, 4.90), (2.05, 3.45), stroke: 0.85pt + bad, mark: arrow(bad))
  line((4.75, 4.90), (6.05, 3.45), stroke: 0.85pt + bad, mark: arrow(bad))
  line((3.35, 2.90), (4.75, 2.90), stroke: (paint: ink.lighten(35%), thickness: 0.7pt, dash: "dashed"))

  content((1.55, 4.30), [#tiny[#text(fill: bad)[伪造投甲]]])
  content((6.55, 4.30), [#tiny[#text(fill: bad)[伪造投乙]]])

  card(draw, (0.40, 0.35), (7.70, 1.85),
    [#small[法定人数 $Q = 2$，交集 $|Q_1 inter Q_2| = 1$ 恰为 $R_2$]\ #tiny[两套多数派被叛徒分裂，状态机发生分叉]],
    bg: bad.lighten(93%), c: bad)

  // 右面板：四节点容错下界推导
  rect((8.6, 0.0), (17.8, 7.0), radius: 0.16, fill: soft, stroke: 0.7pt + grey)
  content((13.20, 6.52), [四节点双法定人数交集（$N = 4, f = 1$）])

  // 两个交叠的 3 节点法定人数框
  rect((8.95, 2.25), (14.85, 5.95), radius: 0.16, fill: accent.lighten(93%), stroke: 0.85pt + accent)
  rect((11.55, 2.25), (17.45, 5.95), radius: 0.16, fill: none, stroke: (paint: purp, thickness: 0.85pt, dash: "dashed"))

  content((10.25, 5.55), [#tiny[#text(fill: accent)[法定人数 $Q_1 = 3$]]])
  content((16.15, 5.55), [#tiny[#text(fill: purp)[法定人数 $Q_2 = 3$]]])

  card(draw, (9.20, 3.35), (11.20, 4.55), [诚实 $R_0$], bg: white, c: accent)
  card(draw, (11.85, 4.20), (14.55, 5.20), [诚实见证 $R_1$], bg: okc.lighten(88%), c: okc)
  card(draw, (11.85, 2.65), (14.55, 3.65), [叛徒 $R_3$], bg: bad.lighten(90%), c: bad)
  card(draw, (15.20, 3.35), (17.20, 4.55), [诚实 $R_2$], bg: white, c: purp)

  card(draw, (8.95, 0.35), (17.45, 1.85),
    [#small[活性上限 $Q = N - f$，交集 $|Q_1 inter Q_2| >= N - 2f$]\ #tiny[扣除 $f$ 名叛徒仍余 $>= 1$ 名诚实节点 $=>$ $N >= 3f + 1$]],
    bg: okc.lighten(91%), c: okc)
})
